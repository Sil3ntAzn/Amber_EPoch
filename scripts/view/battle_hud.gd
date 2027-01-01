class_name BattleHUD
extends CanvasLayer

## Battle HUD displaying move action buttons (disabled whenever player_battler.can_use_move()
## returns false), top Field Status Strip (Player/Enemy Entry Hazards + Weather & Terrain
## countdown badges), and live per-battler Status & Held Item badge rows.

signal move_selected(move_data: MoveVFXData)
signal primal_awaken_requested
signal swap_wheel_requested
signal orb_selected_for_throw(orb_id: String)
signal field_rules_toggled(is_open: bool)
signal ball_wheel_toggled(is_open: bool)
signal encounter_banner_fade_requested(duration_sec: float)

const ITEM_GLYPHS: Dictionary = {
	"assault_vest": "🛡",
	"focus_sash": "🎗",
	"weakness_policy": "⚡",
	"eviolite": "◆",
	"heavy_duty_boots": "👢",
	"amulet_coin": "◎",
	"lucky_egg": "🥚",
	"everstone": "●",
	"leftovers": "✦",
	"lum_berry": "✿",
	"sitrus_berry": "✿",
	"oran_sap_berry": "✿",
	"amber_sitrus_berry": "✿",
	"cinder_pecha_berry": "✿",
	"frost_cheri_berry": "✿",
	"lum_amber_berry": "✿",
	"swift_salac_berry": "✿",
	"heat_rock": "☀",
	"damp_rock": "☂",
	"smooth_rock": "◈",
	"terrain_extender": "❖",
	"macho_brace": "⚓",
	"clear_amulet": "✧",
	"scope_lens": "◎",
	"razor_claw": "✦",
	"shed_shell": "🐚",
	"primal_fang": "▲",
	"amber_heart": "♥",
	"chrono_capacitor": "⏱",
	"apex_scarf": "⚡",
	"geyser_feather": "≋",
	"resonance_amp": "♪",
}

const STAGE_SHORT_LABELS: Dictionary = {
	"atk": "ATK",
	"def": "DEF",
	"sp_atk": "SPA",
	"sp_def": "SPD",
	"spd": "SPE",
}

const COMPACT_TYPE_TAGS: Dictionary = {
	"normal": "NRM",
	"fire": "FIR",
	"water": "WAT",
	"grass": "GRS",
	"electric": "ELE",
	"ice": "ICE",
	"fighting": "FGT",
	"poison": "PSN",
	"ground": "GRD",
	"flying": "FLY",
	"psychic": "PSY",
	"bug": "BUG",
	"rock": "RCK",
	"ghost": "GHO",
	"dragon": "DRG",
	"dark": "DRK",
	"steel": "STL",
	"fairy": "FRY",
}

const DISPLAY_FONT_PATH: String = "res://assets/fonts/pb_esports_display.ttf"
static var _cached_display_font: Font = null


static func get_display_font() -> Font:
	if _cached_display_font != null:
		return _cached_display_font
	if ResourceLoader.exists(DISPLAY_FONT_PATH):
		var base_f := ResourceLoader.load(DISPLAY_FONT_PATH) as Font
		if base_f != null:
			if base_f is FontFile:
				var ff := base_f as FontFile
				ff.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
				ff.hinting = TextServer.HINTING_LIGHT
				ff.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
				ff.oversampling = 0.0
			var fv := FontVariation.new()
			fv.base_font = base_f
			fv.variation_embolden = 0.0
			fv.variation_opentype = { "wght": 640, "wdth": 100 }
			fv.spacing_glyph = 0
			fv.spacing_space = 1
			_cached_display_font = fv
			return _cached_display_font
	return ThemeDB.fallback_font


@export var player_battler_path: NodePath
@export var pixel_font: Font
@export var hud_font: Font

var player_battler: ArenaBattler = null
var _player_battler: ArenaBattler = null
var _enemy_battler: ArenaBattler = null
var switch_button: Button = null

var _root: Control
var _move_buttons: Array[Dictionary] = [] # { "button": Button, "move": MoveVFXData }
var _moves_bar: HBoxContainer

var _weather_panel: PanelContainer
var _weather_label: Label
var _weather_time_left: float = 0.0

var _terrain_panel: PanelContainer
var _terrain_label: Label
var _terrain_time_left: float = 0.0

var _player_hazards_box: HBoxContainer
var _enemy_hazards_box: HBoxContainer

var _player_status_badge: PanelContainer
var _player_status_label: Label
var _player_item_badge: PanelContainer
var _player_item_label: Label
var _player_trapped_badge: PanelContainer
var _player_trapped_label: Label
var _player_perish_pill: PanelContainer
var _player_perish_label: Label
var _player_protect_pill: PanelContainer
var _player_taunt_pill: PanelContainer
var _player_sub_pill: PanelContainer
var _player_sub_label: Label

var _enemy_status_badge: PanelContainer
var _enemy_status_label: Label
var _enemy_item_badge: PanelContainer
var _enemy_item_label: Label
var _enemy_perish_pill: PanelContainer
var _enemy_perish_label: Label
var _enemy_protect_pill: PanelContainer
var _enemy_taunt_pill: PanelContainer
var _enemy_sub_pill: PanelContainer
var _enemy_sub_label: Label

var _player_stages_box: HBoxContainer
var _enemy_stages_box: HBoxContainer
var _player_types_box: HBoxContainer
var _enemy_types_box: HBoxContainer
var _player_focus_pill: PanelContainer
var _enemy_focus_pill: PanelContainer

var _default_player_badge_holder: VBoxContainer
var _default_enemy_badge_holder: VBoxContainer
var _extinction_notice_panel: PanelContainer = null
var _extinction_notice_label: Label = null
var _primal_bar_panel: PanelContainer = null
var _primal_progress: ProgressBar = null
var _primal_btn: Button = null
var _primal_label: Label = null
var _hud_swap_btn: Button = null
var _primal_prompt_pill: InputPromptPill = null
var _swap_prompt_pill: InputPromptPill = null
var _pb_engine: PBRankedArenaEngine = null
var _timer_panel: PanelContainer = null
var _timer_label: Label = null
var _medallion_center: CenterContainer = null
var _center_medallion: PanelContainer = null
var _medallion_trim: Control = null
var _medallion_sd_active: bool = false
var _player_prml_badge: PanelContainer = null
var _enemy_prml_badge: PanelContainer = null
var _player_shadow_badge: PanelContainer = null
var _enemy_shadow_badge: PanelContainer = null
var _sd_banner_panel: PanelContainer = null
var _sd_banner_label: Label = null
var _sd_pulse_t: float = 0.0
var _medallion_divider: ColorRect = null
var _side_mode_host: Control = null
var _side_mode_panel: PanelContainer = null
var _side_mode_lbl: Label = null
var _orb_key_badge: PanelContainer = null
var _orb_key_label: Label = null
var _weather_icon_rect: TextureRect = null
var _ow_weather_icon_rect: TextureRect = null
var _field_effect_center: Control = null
var _field_rules_center: Control = null
var _top_banner_stack_center: Control = null
var _top_banner_stack: VBoxContainer = null
var _weather_banner_panel: PanelContainer = null
var _weather_banner_icon: TextureRect = null
var _weather_banner_lbl: Label = null
var _weather_banner_tween: Tween = null
var _battle_toast_slot: CenterContainer = null
var _field_effect_btn: Button = null
var _field_rules_panel: PanelContainer = null
var _field_rules_title: Label = null
var _field_rules_body: Label = null
var _active_field_id: String = ""
var _primal_charge_cached: float = 0.0
var _primal_awakened_cached: bool = false
var combat_paused: bool = false
var catch_chance_provider: Callable = Callable()
static var _elem_icon_cache: Dictionary = {}
static var _cat_icon_cache: Dictionary = {}
static var _weather_icon_cache: Dictionary = {}
static var _field_icon_cache: Dictionary = {}
var _orb_wheel_center: CenterContainer = null
var _orb_wheel_panel: PanelContainer = null
var _orb_wheel_row: VBoxContainer = null
var _inspect_strip_center: CenterContainer = null
var _inspect_strip_panel: PanelContainer = null
var _inspect_strip_icon: TextureRect = null
var _inspect_strip_rich: RichTextLabel = null
var _inspect_strip_label: Label = null
var _dock_ornament_trim: Control = null
var _last_dock_hover_sfx_msec: int = 0
var _badges_margin: MarginContainer = null
var _bottom_margin: MarginContainer = null
var _bottom_center: CenterContainer = null
var _console_vbox: VBoxContainer = null
var _upper_wings_row: HBoxContainer = null
var _bench_tray_panel: PanelContainer = null
var _quick_belt_panel: PanelContainer = null
var _quick_belt_dock: HBoxContainer = null
var _bottom_dock_panel: PanelContainer = null
var _dock_hbox: HBoxContainer = null
var _bench_dock: HBoxContainer = null
var _bench_divider: ColorRect = null
var _auto_collapsed_pill: PanelContainer = null
var _auto_collapsed_label: Label = null
var _dock_divider: ColorRect = null
var _utility_dock: HBoxContainer = null
var _bench_key_badge: PanelContainer = null
var _bench_key_label: Label = null
var _auto_key_badge: PanelContainer = null
var _auto_key_label: Label = null
var _primal_key_badge: PanelContainer = null
var _primal_key_label: Label = null
var _dodge_key_badge: PanelContainer = null
var _dodge_key_label: Label = null
var _guard_key_badge: PanelContainer = null
var _guard_key_label: Label = null
const BOTTOM_CENTER_BASE_OFFSET_TOP: float = -62.0
const BOTTOM_CENTER_BASE_OFFSET_BOTTOM: float = -3.0
const CATCH_CELEBRATION_SLIDE_Y: float = 68.0

var _moves_collapsed: bool = false
var _collapse_tween: Tween = null
var _bottom_bar_tween: Tween = null
var _bottom_bar_hidden_for_catch: bool = false
var _ow_weather_panel: PanelContainer = null
var _ow_weather_label: Label = null
var _ow_weather_id: String = "clear"
var _broadcast_header_active: bool = false
var turn_based_mode_active: bool = false
var turn_based_turn_number: int = 1
var _tb_weather_turns: int = 0
var _tb_terrain_turns: int = 0


func _ready() -> void:
	layer = 30
	_build_ui()
	_build_field_status_strip()
	_attach_battler_badges(_default_player_badge_holder, _default_enemy_badge_holder)

	if not GameState.weather_changed.is_connected(_on_weather_changed):
		GameState.weather_changed.connect(_on_weather_changed)
	if not GameState.terrain_changed.is_connected(_on_terrain_changed):
		GameState.terrain_changed.connect(_on_terrain_changed)
	if not GameState.hazards_changed.is_connected(_on_hazards_changed):
		GameState.hazards_changed.connect(_on_hazards_changed)
	if TrainerSettings != null and not TrainerSettings.controls_changed.is_connected(_on_controls_changed):
		TrainerSettings.controls_changed.connect(_on_controls_changed)

	if not player_battler_path.is_empty():
		var node := get_node_or_null(player_battler_path)
		if node is ArenaBattler:
			bind_player_battler(node)

	# Initial sync in case weather, terrain, or hazards are already active
	_on_weather_changed(GameState.active_weather, GameState._weather_time_left)
	_on_terrain_changed(GameState.active_terrain, GameState._terrain_time_left)
	_on_hazards_changed("player", GameState.get_side_hazards("player"))
	_on_hazards_changed("enemy", GameState.get_side_hazards("enemy"))
	refresh_move_buttons()


func _exit_tree() -> void:
	if GameState.weather_changed.is_connected(_on_weather_changed):
		GameState.weather_changed.disconnect(_on_weather_changed)
	if GameState.terrain_changed.is_connected(_on_terrain_changed):
		GameState.terrain_changed.disconnect(_on_terrain_changed)
	if GameState.hazards_changed.is_connected(_on_hazards_changed):
		GameState.hazards_changed.disconnect(_on_hazards_changed)
	if TrainerSettings != null and TrainerSettings.controls_changed.is_connected(_on_controls_changed):
		TrainerSettings.controls_changed.disconnect(_on_controls_changed)
	_unbind_battler(_player_battler, true)
	_unbind_battler(_enemy_battler, false)


func bind_pb_engine(engine: PBRankedArenaEngine) -> void:
	_pb_engine = engine
	_refresh_match_timer()
	refresh_move_buttons()


func set_turn_based_mode(enabled: bool, turn_num: int = 1) -> void:
	turn_based_mode_active = enabled
	turn_based_turn_number = maxi(1, turn_num)
	if is_instance_valid(_bottom_center):
		_bottom_center.visible = (not enabled) and (not _bottom_bar_hidden_for_catch)
	if is_instance_valid(_inspect_strip_center) and enabled:
		_inspect_strip_center.visible = false
	if is_instance_valid(_sd_banner_panel) and enabled:
		_sd_banner_panel.visible = false
	_refresh_match_timer()


func set_turn_based_turn_number(turn_num: int) -> void:
	turn_based_turn_number = maxi(1, turn_num)
	if turn_based_mode_active:
		_refresh_match_timer()


func set_turn_based_field_turns(weather_turns: int, terrain_turns: int) -> void:
	_tb_weather_turns = maxi(0, weather_turns)
	_tb_terrain_turns = maxi(0, terrain_turns)
	if turn_based_mode_active:
		if GameState.active_weather != GameState.Weather.NONE:
			_update_weather_label_text(GameState.active_weather)
		if GameState.active_terrain != GameState.Terrain.NONE:
			_update_terrain_label_text(GameState.active_terrain)


func set_side_mode_banner(banner_text: String, accent: Color = Color("#F4A236")) -> void:
	if not is_instance_valid(_side_mode_panel) or not is_instance_valid(_side_mode_lbl):
		return
	var clean := banner_text.strip_edges()
	if clean.is_empty():
		clear_side_mode_banner()
		return
	var is_dbl := _pb_engine != null and is_instance_valid(_pb_engine) and _pb_engine.is_doubles()
	if is_instance_valid(_side_mode_host):
		_side_mode_host.offset_top = 48.0 if is_dbl else 30.0
		_side_mode_host.offset_bottom = 62.0 if is_dbl else 44.0
	_side_mode_lbl.text = clean
	_side_mode_panel.add_theme_stylebox_override("panel", _make_weather_tray_style(accent))
	_side_mode_lbl.add_theme_color_override("font_color", accent.lightened(0.45))
	_side_mode_panel.visible = true


# The player stat chips and defense meter vary in height throughout a match.
# Reserve space for the mode pill before positioning ability and move notices.
func place_side_mode_banner(below_y: float) -> float:
	if not is_instance_valid(_side_mode_panel) or not _side_mode_panel.visible:
		return below_y
	var top := ceilf(maxf(30.0, below_y + 1.5))
	var size := _side_mode_panel.get_combined_minimum_size()
	var height := maxf(10.0, size.y)
	# A long trainer name can push the centered send-out notice into the streak.
	top = ceilf(get_center_banner_clearance(Rect2(_side_mode_host.offset_left, top, size.x, height)))
	_side_mode_host.offset_top = top
	_side_mode_host.offset_bottom = top + height
	return top + height


func clear_side_mode_banner() -> void:
	if is_instance_valid(_side_mode_panel):
		_side_mode_panel.visible = false
	if is_instance_valid(_side_mode_lbl):
		_side_mode_lbl.text = ""


func get_side_mode_banner_text() -> String:
	if is_instance_valid(_side_mode_panel) and _side_mode_panel.visible and is_instance_valid(_side_mode_lbl):
		return _side_mode_lbl.text
	return ""


func _build_primal_hud_badge(label_txt: String, align: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = "PrimalAwakenedHudBadge"
	p.visible = false
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if align == HORIZONTAL_ALIGNMENT_LEFT else Control.SIZE_SHRINK_END
	p.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 9.0, 2.0, 9.0, 2.0))
	var lbl := Label.new()
	lbl.text = label_txt
	lbl.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	lbl.add_theme_font_size_override("font_size", 5)
	lbl.add_theme_color_override("font_color", Color("#FFF8D4"))
	p.add_child(lbl)
	return p


func _build_shadow_aura_hud_badge(align: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = "ShadowAuraHudBadge"
	p.visible = false
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if align == HORIZONTAL_ALIGNMENT_LEFT else Control.SIZE_SHRINK_END
	p.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 8.0, 2.0, 8.0, 2.0))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 3)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(hb)

	var flame_img := Image.create(5, 6, false, Image.FORMAT_RGBA8)
	flame_img.fill(Color(0, 0, 0, 0))
	var violet := Color("#4A0E4E")
	var crimson := Color("#E63946")
	var hot := Color("#FF9EA8")
	for pt in [[2, 0], [1, 1], [3, 1], [0, 3], [4, 3], [0, 4], [4, 4], [1, 5], [2, 5], [3, 5]]:
		flame_img.set_pixel(int(pt[0]), int(pt[1]), violet)
	for pt in [[2, 1], [1, 2], [2, 2], [3, 2], [1, 3], [3, 3], [1, 4], [2, 4], [3, 4]]:
		flame_img.set_pixel(int(pt[0]), int(pt[1]), crimson)
	flame_img.set_pixel(2, 3, hot)
	var ico := TextureRect.new()
	ico.texture = ImageTexture.create_from_image(flame_img)
	ico.custom_minimum_size = Vector2(5.0, 6.0)
	ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(ico)

	var lbl := Label.new()
	lbl.name = "ShadowAuraBadgeLabel"
	lbl.text = "[SHADOW AURA]"
	lbl.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	lbl.add_theme_font_size_override("font_size", 5)
	lbl.add_theme_color_override("font_color", Color("#FF8CA0"))
	lbl.add_theme_color_override("font_shadow_color", Color("#26062C"))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	hb.add_child(lbl)
	return p


func _refresh_match_timer() -> void:
	if not is_instance_valid(_timer_panel) or not is_instance_valid(_timer_label):
		return
	if turn_based_mode_active:
		_timer_panel.visible = true
		if is_instance_valid(_medallion_divider):
			_medallion_divider.visible = false
		if is_instance_valid(_sd_banner_panel):
			_sd_banner_panel.visible = false
		_medallion_sd_active = false
		var fmt_tb := "2v2 · " if (is_instance_valid(_pb_engine) and _pb_engine.is_doubles()) else ("1v3 · " if (is_instance_valid(_pb_engine) and _pb_engine.is_story_trio_boss()) else "")
		_timer_label.text = "%sTURN %d" % [fmt_tb, maxi(1, turn_based_turn_number)]
		_timer_label.add_theme_color_override("font_color", Color("#FFE28A"))
		return
	if _pb_engine == null or not is_instance_valid(_pb_engine) or _pb_engine.match_duration_sec <= 0.0:
		_timer_panel.visible = false
		if is_instance_valid(_medallion_divider):
			_medallion_divider.visible = false
		return
	_timer_panel.visible = true
	if is_instance_valid(_medallion_divider):
		_medallion_divider.visible = false
	if is_instance_valid(_badges_margin):
		_badges_margin.offset_top = 46 if _pb_engine.is_multi_enemy_format() else 28
	var rem: float = maxf(0.0, _pb_engine.match_time_left)
	var mins: int = int(rem) / 60
	var secs: int = int(rem) % 60
	var fmt_tag := "2v2 · " if _pb_engine.is_doubles() else ("1v3 · " if _pb_engine.is_story_trio_boss() else "")
	var prev_sd := _medallion_sd_active
	if _pb_engine.is_sudden_death:
		_medallion_sd_active = true
		var sd_mult := _pb_engine.get_sudden_death_multiplier()
		var pct_bonus := int(round((sd_mult - 1.0) * 100.0))
		_timer_label.text = "SD %s%02d:%02d +%.0f%%" % [fmt_tag, mins, secs, float(pct_bonus)]
		var pulse := 0.5 + 0.5 * sin(_sd_pulse_t * 9.0)
		_timer_label.add_theme_color_override("font_color", Color("#FF5444").lerp(Color("#FFD874"), pulse))
		if is_instance_valid(_sd_banner_panel):
			_sd_banner_panel.visible = true
			_sd_banner_panel.modulate = Color(1.0, 0.90 + 0.10 * pulse, 0.90 + 0.10 * pulse, 1.0)
		if is_instance_valid(_sd_banner_label):
			_sd_banner_label.text = "⚡ SUDDEN DEATH — +%d%% DAMAGE" % maxi(50, pct_bonus)
		if is_instance_valid(_medallion_trim):
			_medallion_trim.queue_redraw()
	else:
		_medallion_sd_active = false
		if is_instance_valid(_sd_banner_panel):
			_sd_banner_panel.visible = false
		var next_txt := "%s%02d:%02d" % [fmt_tag, mins, secs]
		if _timer_label.text != next_txt:
			_timer_label.text = next_txt
		if prev_sd:
			_timer_label.add_theme_color_override("font_color", Color("#F4EBD6"))
			if is_instance_valid(_medallion_trim):
				_medallion_trim.queue_redraw()


func _process(delta: float) -> void:
	_sd_pulse_t += delta
	_refresh_match_timer()
	if is_instance_valid(_player_prml_badge) and _player_prml_badge.visible:
		var g := 0.88 + 0.12 * sin(_sd_pulse_t * 8.0)
		_player_prml_badge.modulate = Color(1.0, g, 0.72 + 0.28 * g, 1.0)
	if is_instance_valid(_enemy_prml_badge) and _enemy_prml_badge.visible:
		var ge := 0.88 + 0.12 * sin(_sd_pulse_t * 8.0 + 1.4)
		_enemy_prml_badge.modulate = Color(1.0, ge, 0.72 + 0.28 * ge, 1.0)
	refresh_move_buttons()
	for entry in _move_buttons:
		var det := entry.get("detail_overlay") as Control
		if is_instance_valid(det) and (bool(entry.get("is_super_effective", false)) or bool(entry.get("was_on_cd", false)) or str(entry.get("visual_state_key", "")) == "queued"):
			det.queue_redraw()
	if combat_paused:
		return
	if not turn_based_mode_active:
		if _weather_time_left > 0.0 and _weather_panel != null and _weather_panel.visible:
			_weather_time_left = maxf(0.0, _weather_time_left - delta)
			_update_weather_label_text(GameState.active_weather)
		if _terrain_time_left > 0.0 and _terrain_panel != null and _terrain_panel.visible:
			_terrain_time_left = maxf(0.0, _terrain_time_left - delta)
			_update_terrain_label_text(GameState.active_terrain)


func trigger_move_slot(slot_idx: int) -> bool:
	if player_battler == null or not is_instance_valid(player_battler):
		return false
	if slot_idx < 0 or slot_idx >= 4:
		return false
	if slot_idx == 0 and player_battler.should_use_struggle():
		var strg := player_battler.get_struggle_move()
		if strg != null and player_battler.can_use_move(strg):
			flash_move_slot(0)
			move_selected.emit(strg)
			return true
		return false
	if slot_idx < _move_buttons.size():
		var mv: MoveVFXData = _move_buttons[slot_idx]["move"] as MoveVFXData
		if mv != null and player_battler.can_use_move(mv):
			flash_move_slot(slot_idx)
			move_selected.emit(mv)
			return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if turn_based_mode_active:
		return
	if _bottom_bar_hidden_for_catch:
		return
	if BugReporter != null and BugReporter.is_open():
		return
	if player_battler == null or not is_instance_valid(player_battler) or player_battler.combat_paused:
		return
	var primal_pressed := (InputMap.has_action("primal_awaken") and event.is_action_pressed("primal_awaken"))
	if not primal_pressed and event is InputEventKey:
		var k := event as InputEventKey
		var r_claimed := TrainerSettings != null and TrainerSettings.is_keycode_bound_to_battle_action(KEY_R, "primal_awaken")
		if k.pressed and not k.echo and k.keycode == KEY_R and not r_claimed:
			primal_pressed = true
	if primal_pressed and player_battler.can_primal_awaken():
		get_viewport().set_input_as_handled()
		primal_awaken_requested.emit()
		return
	if event is InputEventKey:
		var fk := event as InputEventKey
		var f_claimed := TrainerSettings != null and TrainerSettings.is_keycode_bound_to_battle_action(KEY_F)
		if fk.pressed and not fk.echo and fk.keycode == KEY_F and not f_claimed and not _active_field_id.is_empty():
			get_viewport().set_input_as_handled()
			toggle_field_rules_drawer()
			return
		var o_claimed := TrainerSettings != null and TrainerSettings.is_keycode_bound_to_battle_action(KEY_O)
		if fk.pressed and not fk.echo and ((fk.keycode == KEY_O and not o_claimed) or ((fk.keycode == KEY_T or fk.keycode == KEY_C) and fk.shift_pressed)):
			if is_instance_valid(_quick_belt_panel) and _quick_belt_panel.visible:
				get_viewport().set_input_as_handled()
				toggle_orb_wheel()
			return

	# Moves 1-4 (via active InputMap preset + direct digit/numpad + Gamepad Y/X/A/RT)
	# work in BOTH MANUAL and AUTO (instant manual override while AUTO is ON without disabling AUTO).
	if event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if jm.axis == JOY_AXIS_TRIGGER_RIGHT and jm.axis_value >= 0.55:
			if trigger_move_slot(3):
				get_viewport().set_input_as_handled()
			return
	var move_actions: Array[String] = ["move_1", "move_2", "move_3", "move_4"]
	for i in range(move_actions.size()):
		var act := move_actions[i]
		if InputMap.has_action(act) and event.is_action_pressed(act):
			if trigger_move_slot(i):
				get_viewport().set_input_as_handled()
			return

	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			var digit_slot := -1
			match k.keycode:
				KEY_1, KEY_KP_1:
					digit_slot = 0
				KEY_2, KEY_KP_2:
					digit_slot = 1
				KEY_3, KEY_KP_3:
					digit_slot = 2
				KEY_4, KEY_KP_4:
					digit_slot = 3
			if digit_slot >= 0:
				if trigger_move_slot(digit_slot):
					get_viewport().set_input_as_handled()
				return

			# Optional Q / W / E / R instant move override while in 1v1 AUTO mode under Standard preset
			# (never collides with WASD steering in MANUAL or Q/E focus/target in 2v2 Doubles).
			var in_auto_1v1 := (_pb_engine != null and is_instance_valid(_pb_engine) and _pb_engine.control_mode == PBRankedArenaEngine.ControlMode.AUTO and not _pb_engine.is_doubles())
			var is_std_preset := TrainerSettings == null or TrainerSettings.control_preset == TrainerSettings.PRESET_STANDARD
			if in_auto_1v1 and is_std_preset:
				var qwer_slot := -1
				match k.keycode:
					KEY_Q:
						qwer_slot = 0
					KEY_W:
						qwer_slot = 1
					KEY_E:
						qwer_slot = 2
					KEY_R:
						qwer_slot = 3
				if qwer_slot >= 0:
					if trigger_move_slot(qwer_slot):
						get_viewport().set_input_as_handled()
					return


func _active_font() -> Font:
	if hud_font != null:
		return hud_font
	if pixel_font != null:
		return pixel_font
	return get_display_font()


func bind_player_battler(battler: ArenaBattler) -> void:
	bind_battlers(battler, _enemy_battler)


func bind_battlers(player: ArenaBattler, enemy: ArenaBattler) -> void:
	_unbind_battler(_player_battler, true)
	_unbind_battler(_enemy_battler, false)

	_player_battler = player
	player_battler = player
	_enemy_battler = enemy

	_bind_battler(_player_battler, true)
	_bind_battler(_enemy_battler, false)
	_rebuild_move_buttons()
	refresh_type_effectiveness_badges()
	refresh_move_buttons()
	if is_instance_valid(_moves_bar):
		_moves_bar.reset_size()
		_moves_bar.queue_sort()
	if is_instance_valid(_dock_hbox):
		_dock_hbox.reset_size()
		_dock_hbox.queue_sort()
	if is_instance_valid(_bottom_dock_panel):
		_bottom_dock_panel.reset_size()
		_bottom_dock_panel.queue_sort()
	if is_instance_valid(_bottom_center):
		_bottom_center.queue_sort()
	refresh_trapped_state()


func _bind_battler(battler: ArenaBattler, is_player: bool) -> void:
	if not is_instance_valid(battler):
		_update_type_pills(is_player, [])
		_update_status_badge(is_player, 0)
		_update_item_badge(is_player, "")
		_update_stage_pills(is_player, {})
		_update_focus_energy_pill(is_player, false)
		_update_perish_pill(is_player, 0)
		_update_protect_pill(is_player, false)
		_update_taunt_pill(is_player, false)
		_update_sub_pill(is_player, 0, 0)
		set_shadow_aura_badge(is_player, false)
		return

	var on_status := _on_player_status_changed if is_player else _on_enemy_status_changed
	var on_item := _on_player_item_changed if is_player else _on_enemy_item_changed
	var on_stages := _on_player_stages_changed if is_player else _on_enemy_stages_changed
	var on_focus := _on_player_focus_energy_changed if is_player else _on_enemy_focus_energy_changed
	var on_perish := _on_player_perish_changed if is_player else _on_enemy_perish_changed
	var on_protect := _on_player_protect_changed if is_player else _on_enemy_protect_changed
	var on_taunt := _on_player_taunt_changed if is_player else _on_enemy_taunt_changed
	var on_sub := _on_player_sub_changed if is_player else _on_enemy_sub_changed

	if not battler.status_changed.is_connected(on_status):
		battler.status_changed.connect(on_status)
	if not battler.held_item_changed.is_connected(on_item):
		battler.held_item_changed.connect(on_item)
	if not battler.stat_stages_changed.is_connected(on_stages):
		battler.stat_stages_changed.connect(on_stages)
	if not battler.focus_energy_changed.is_connected(on_focus):
		battler.focus_energy_changed.connect(on_focus)
	if not battler.perish_count_changed.is_connected(on_perish):
		battler.perish_count_changed.connect(on_perish)
	if battler.has_signal("protect_state_changed") and not battler.protect_state_changed.is_connected(on_protect):
		battler.protect_state_changed.connect(on_protect)
	if battler.has_signal("taunt_state_changed") and not battler.taunt_state_changed.is_connected(on_taunt):
		battler.taunt_state_changed.connect(on_taunt)
	if battler.has_signal("substitute_hp_changed") and not battler.substitute_hp_changed.is_connected(on_sub):
		battler.substitute_hp_changed.connect(on_sub)

	if is_player:
		if not battler.hp_changed.is_connected(_on_battler_hp_changed):
			battler.hp_changed.connect(_on_battler_hp_changed)
		if battler.has_signal("trapped_state_changed") and not battler.trapped_state_changed.is_connected(refresh_trapped_state):
			battler.trapped_state_changed.connect(refresh_trapped_state)
		if battler.has_signal("primal_charge_changed") and not battler.primal_charge_changed.is_connected(_on_player_primal_charge_changed):
			battler.primal_charge_changed.connect(_on_player_primal_charge_changed)
		if battler.has_signal("choice_lock_changed") and not battler.choice_lock_changed.is_connected(_on_player_choice_lock_changed):
			battler.choice_lock_changed.connect(_on_player_choice_lock_changed)
		_update_primal_meter(battler.primal_charge, battler.is_primal_awakened)
	else:
		if battler.has_signal("fainted") and not battler.fainted.is_connected(_on_enemy_fainted_refresh_trap):
			battler.fainted.connect(_on_enemy_fainted_refresh_trap)

	# Immediate initial sync
	_update_type_pills(is_player, battler.types)
	_update_status_badge(is_player, battler.status)
	_update_item_badge(is_player, battler.get_held_item_id())
	_update_stage_pills(is_player, battler.stat_stages)
	_update_focus_energy_pill(is_player, battler.is_focus_energy_active())
	_update_perish_pill(is_player, battler.get_perish_count())
	_update_protect_pill(is_player, battler.is_protected())
	_update_taunt_pill(is_player, battler.is_taunted())
	_update_sub_pill(is_player, battler.get_substitute_hp(), battler.get_substitute_max_hp())
	set_shadow_aura_badge(is_player, battler.is_shadow)


func _unbind_battler(battler: ArenaBattler, is_player: bool) -> void:
	if not is_instance_valid(battler):
		return
	var on_status := _on_player_status_changed if is_player else _on_enemy_status_changed
	var on_item := _on_player_item_changed if is_player else _on_enemy_item_changed
	var on_stages := _on_player_stages_changed if is_player else _on_enemy_stages_changed
	var on_focus := _on_player_focus_energy_changed if is_player else _on_enemy_focus_energy_changed
	var on_perish := _on_player_perish_changed if is_player else _on_enemy_perish_changed
	var on_protect := _on_player_protect_changed if is_player else _on_enemy_protect_changed
	var on_taunt := _on_player_taunt_changed if is_player else _on_enemy_taunt_changed
	var on_sub := _on_player_sub_changed if is_player else _on_enemy_sub_changed

	if battler.status_changed.is_connected(on_status):
		battler.status_changed.disconnect(on_status)
	if battler.held_item_changed.is_connected(on_item):
		battler.held_item_changed.disconnect(on_item)
	if battler.stat_stages_changed.is_connected(on_stages):
		battler.stat_stages_changed.disconnect(on_stages)
	if battler.focus_energy_changed.is_connected(on_focus):
		battler.focus_energy_changed.disconnect(on_focus)
	if battler.perish_count_changed.is_connected(on_perish):
		battler.perish_count_changed.disconnect(on_perish)
	if battler.has_signal("protect_state_changed") and battler.protect_state_changed.is_connected(on_protect):
		battler.protect_state_changed.disconnect(on_protect)
	if battler.has_signal("taunt_state_changed") and battler.taunt_state_changed.is_connected(on_taunt):
		battler.taunt_state_changed.disconnect(on_taunt)
	if battler.has_signal("substitute_hp_changed") and battler.substitute_hp_changed.is_connected(on_sub):
		battler.substitute_hp_changed.disconnect(on_sub)

	if is_player:
		if battler.hp_changed.is_connected(_on_battler_hp_changed):
			battler.hp_changed.disconnect(_on_battler_hp_changed)
		if battler.has_signal("trapped_state_changed") and battler.trapped_state_changed.is_connected(refresh_trapped_state):
			battler.trapped_state_changed.disconnect(refresh_trapped_state)
		if battler.has_signal("primal_charge_changed") and battler.primal_charge_changed.is_connected(_on_player_primal_charge_changed):
			battler.primal_charge_changed.disconnect(_on_player_primal_charge_changed)
		if battler.has_signal("choice_lock_changed") and battler.choice_lock_changed.is_connected(_on_player_choice_lock_changed):
			battler.choice_lock_changed.disconnect(_on_player_choice_lock_changed)
	else:
		if battler.has_signal("fainted") and battler.fainted.is_connected(_on_enemy_fainted_refresh_trap):
			battler.fainted.disconnect(_on_enemy_fainted_refresh_trap)


func _on_battler_hp_changed(_cur: int, _max: int) -> void:
	refresh_move_buttons()


func _on_player_choice_lock_changed(_locked_move_id: String) -> void:
	refresh_move_buttons()


func _on_player_status_changed(new_status: int) -> void:
	_update_status_badge(true, new_status)


func _on_enemy_status_changed(new_status: int) -> void:
	_update_status_badge(false, new_status)


func _on_player_item_changed(new_item_id: String) -> void:
	_update_item_badge(true, new_item_id)
	refresh_move_buttons()
	refresh_trapped_state()


func _on_enemy_item_changed(new_item_id: String) -> void:
	_update_item_badge(false, new_item_id)


func _on_player_stages_changed(stages: Dictionary) -> void:
	_update_stage_pills(true, stages)


func _on_enemy_stages_changed(stages: Dictionary) -> void:
	_update_stage_pills(false, stages)


func _on_player_focus_energy_changed(is_active: bool) -> void:
	_update_focus_energy_pill(true, is_active)


func _on_enemy_focus_energy_changed(is_active: bool) -> void:
	_update_focus_energy_pill(false, is_active)


func _update_focus_energy_pill(is_player: bool, is_active: bool) -> void:
	var pill := _player_focus_pill if is_player else _enemy_focus_pill
	if is_instance_valid(pill):
		pill.visible = is_active


func _on_enemy_fainted_refresh_trap(_battler: ArenaBattler) -> void:
	refresh_trapped_state()


func refresh_trapped_state() -> void:
	var trap_source := ""
	if is_instance_valid(_player_battler) and _player_battler.hp > 0:
		trap_source = _player_battler.get_trapping_ability_name()

	var is_trapped := trap_source != ""

	if is_instance_valid(_player_trapped_badge):
		_player_trapped_badge.visible = is_trapped
		if is_trapped and is_instance_valid(_player_trapped_label):
			_player_trapped_label.text = "⛓ TRAPPED"
			_player_trapped_badge.tooltip_text = "Cannot switch out (%s)" % trap_source

	if is_instance_valid(switch_button):
		switch_button.disabled = is_trapped
		switch_button.modulate = Color(0.75, 0.45, 0.48, 0.85) if is_trapped else Color.WHITE
		switch_button.tooltip_text = "Trapped by %s!" % trap_source if is_trapped else "Switch active creature"
	if is_instance_valid(_hud_swap_btn):
		_hud_swap_btn.disabled = is_trapped
		_hud_swap_btn.tooltip_text = "Trapped by %s!" % trap_source if is_trapped else "Hold [TAB] or click for Tactical Bench Swap"


func _on_player_perish_changed(count: int) -> void:
	_update_perish_pill(true, count)


func _on_enemy_perish_changed(count: int) -> void:
	_update_perish_pill(false, count)


func _update_perish_pill(is_player: bool, count: int) -> void:
	var panel := _player_perish_pill if is_player else _enemy_perish_pill
	var lbl := _player_perish_label if is_player else _enemy_perish_label
	if not is_instance_valid(panel) or not is_instance_valid(lbl):
		return

	if count <= 0:
		panel.visible = false
		return

	var accent := Color(1.0, 0.28, 0.30) if count == 1 else Color(0.84, 0.45, 1.0)
	panel.add_theme_stylebox_override("panel", _make_badge_style(accent.darkened(0.72), accent))
	lbl.text = "♪ PERISH %d" % count
	lbl.add_theme_color_override("font_color", accent.lightened(0.25))
	panel.visible = true


func _on_player_protect_changed(is_active: bool) -> void:
	_update_protect_pill(true, is_active)


func _on_enemy_protect_changed(is_active: bool) -> void:
	_update_protect_pill(false, is_active)


func _update_protect_pill(is_player: bool, is_active: bool) -> void:
	var pill := _player_protect_pill if is_player else _enemy_protect_pill
	if is_instance_valid(pill):
		pill.visible = is_active


func _on_player_taunt_changed(is_active: bool) -> void:
	_update_taunt_pill(true, is_active)
	refresh_move_buttons()


func _on_enemy_taunt_changed(is_active: bool) -> void:
	_update_taunt_pill(false, is_active)


func _update_taunt_pill(is_player: bool, is_active: bool) -> void:
	var pill := _player_taunt_pill if is_player else _enemy_taunt_pill
	if is_instance_valid(pill):
		pill.visible = is_active


func _on_player_sub_changed(cur_hp: int, max_hp: int) -> void:
	_update_sub_pill(true, cur_hp, max_hp)


func _on_enemy_sub_changed(cur_hp: int, max_hp: int) -> void:
	_update_sub_pill(false, cur_hp, max_hp)


func _update_sub_pill(is_player: bool, cur_hp: int, _max_hp: int) -> void:
	var panel := _player_sub_pill if is_player else _enemy_sub_pill
	var lbl := _player_sub_label if is_player else _enemy_sub_label
	if not is_instance_valid(panel) or not is_instance_valid(lbl):
		return
	if cur_hp <= 0:
		panel.visible = false
		return
	lbl.text = "◎ SUB %d" % cur_hp
	panel.visible = true


func _on_player_primal_charge_changed(charge: float, is_awakened: bool) -> void:
	_update_primal_meter(charge, is_awakened)


func _update_primal_meter(charge: float, is_awakened: bool) -> void:
	var mega_ready := is_instance_valid(_player_battler) and _player_battler.can_mega_evolve()
	var mega_active := is_awakened and is_instance_valid(_player_battler) and (_player_battler.current_form_id.ends_with("_mega") or _player_battler.current_form_id.contains("_mega_") or _player_battler.current_form_id == "necrozma_ultra")
	var clamped: float = 100.0 if (mega_ready or is_awakened) else clampf(charge, 0.0, 100.0)
	_primal_charge_cached = clamped
	_primal_awakened_cached = is_awakened
	if is_instance_valid(_primal_progress):
		_primal_progress.value = clamped
	if is_instance_valid(_primal_label):
		if mega_active:
			_primal_label.text = "MEGA ACTIVE"
			_primal_label.add_theme_color_override("font_color", Color(0.42, 1.0, 0.72))
		elif is_awakened:
			_primal_label.text = "PRIMAL ACTIVE"
			_primal_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.34))
		elif mega_ready:
			_primal_label.text = "MEGA READY"
			_primal_label.add_theme_color_override("font_color", Color(0.42, 1.0, 0.72))
		elif clamped >= 100.0:
			_primal_label.text = "PRIMAL READY"
			_primal_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
		else:
			_primal_label.text = "PRIMAL %d%%" % int(round(clamped))
			_primal_label.add_theme_color_override("font_color", Color(0.76, 0.82, 0.92))
	if is_instance_valid(_primal_btn):
		var ready_now: bool = (not is_awakened) and (clamped >= 100.0 or mega_ready)
		_primal_btn.disabled = not ready_now
		_primal_btn.text = "MEGA" if (mega_ready or mega_active) else ("APEX" if is_awakened else "PRML")
		_primal_btn.set_meta("primal_charge_pct", clamped)
		_primal_btn.set_meta("primal_awakened", is_awakened)
		var hex_overlay := _primal_btn.get_node_or_null("PrimalHexGauge") as Control
		if is_instance_valid(hex_overlay):
			hex_overlay.queue_redraw()
		if is_instance_valid(_primal_prompt_pill):
			_primal_prompt_pill.visible = false


	if is_instance_valid(_player_prml_badge):
		_player_prml_badge.visible = is_awakened


func has_active_form_badge(player_side: bool) -> bool:
	var form := _player_prml_badge if player_side else _enemy_prml_badge
	var aura := _player_shadow_badge if player_side else _enemy_shadow_badge
	return (is_instance_valid(form) and form.is_visible_in_tree()) or (is_instance_valid(aura) and aura.is_visible_in_tree())


func set_primal_awakened_badge(is_player_side: bool, active: bool) -> void:
	var badge := _player_prml_badge if is_player_side else _enemy_prml_badge
	if is_instance_valid(badge):
		badge.visible = active
		var b_ref: ArenaBattler = _player_battler if is_player_side else _enemy_battler
		var is_mega := is_instance_valid(b_ref) and (b_ref.current_form_id.ends_with("_mega") or b_ref.current_form_id.contains("_mega_"))
		for ch in badge.get_children():
			if ch is Label:
				(ch as Label).text = "★ MEGA EVOLVED" if is_mega else "⚡ PRML AWAKENED"
				(ch as Label).add_theme_color_override("font_color", Color("#A8FFD0") if is_mega else Color("#FFE87A"))


func set_shadow_aura_badge(is_player_side: bool, active: bool) -> void:
	var badge := _player_shadow_badge if is_player_side else _enemy_shadow_badge
	if is_instance_valid(badge):
		badge.visible = active


func is_shadow_aura_badge_visible(is_player_side: bool) -> bool:
	var badge := _player_shadow_badge if is_player_side else _enemy_shadow_badge
	return is_instance_valid(badge) and badge.visible


func get_primal_button() -> Button:
	return _primal_btn


func get_primal_prompt_pill() -> InputPromptPill:
	return _primal_prompt_pill


func get_swap_prompt_pill() -> InputPromptPill:
	return _swap_prompt_pill


func get_primal_meter_value() -> float:
	return _primal_progress.value if is_instance_valid(_primal_progress) else 0.0


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.apply_theme(_root)
	add_child(_root)

	# Default status/item/stage badge holders tucked cleanly below the slim beveled top HP bars
	_badges_margin = MarginContainer.new()
	_badges_margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_badges_margin.offset_top = 32
	_badges_margin.offset_bottom = 72
	_badges_margin.add_theme_constant_override("margin_left", 8)
	_badges_margin.add_theme_constant_override("margin_right", 8)
	_badges_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_badges_margin)

	var badges_row := HBoxContainer.new()
	badges_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badges_margin.add_child(badges_row)

	_default_player_badge_holder = VBoxContainer.new()
	_default_player_badge_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_default_player_badge_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_default_player_badge_holder.add_theme_constant_override("separation", 2)
	badges_row.add_child(_default_player_badge_holder)

	_default_enemy_badge_holder = VBoxContainer.new()
	_default_enemy_badge_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_default_enemy_badge_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_default_enemy_badge_holder.add_theme_constant_override("separation", 2)
	badges_row.add_child(_default_enemy_badge_holder)

	# Dedicated persistent Player PRML/Shadow HUD badge row (below top-left HP plate)
	var prml_margin := MarginContainer.new()
	prml_margin.name = "PrimalBadgeMarginHost"
	prml_margin.set_anchors_preset(Control.PRESET_TOP_LEFT)
	prml_margin.offset_left = 10
	prml_margin.offset_right = 198
	prml_margin.offset_top = 34
	prml_margin.offset_bottom = 54
	prml_margin.z_index = 12
	prml_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(prml_margin)

	var prml_left_box := HBoxContainer.new()
	prml_left_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	prml_left_box.add_theme_constant_override("separation", 3)
	prml_left_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prml_margin.add_child(prml_left_box)
	_player_prml_badge = _build_primal_hud_badge("⚡ PRML AWAKENED", HORIZONTAL_ALIGNMENT_LEFT)
	prml_left_box.add_child(_player_prml_badge)
	_player_shadow_badge = _build_shadow_aura_hud_badge(HORIZONTAL_ALIGNMENT_LEFT)
	prml_left_box.add_child(_player_shadow_badge)

	# Dedicated persistent Enemy PRML/Shadow HUD badge row (anchored cleanly BELOW the top-right utility bar at y=32..44!)
	var prml_enemy_margin := MarginContainer.new()
	prml_enemy_margin.name = "EnemyPersistentBadgeHost"
	prml_enemy_margin.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	prml_enemy_margin.offset_left = -176
	prml_enemy_margin.offset_right = -4
	prml_enemy_margin.offset_top = 47
	prml_enemy_margin.offset_bottom = 64
	prml_enemy_margin.z_index = 12
	prml_enemy_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(prml_enemy_margin)

	var prml_right_box := HBoxContainer.new()
	prml_right_box.alignment = BoxContainer.ALIGNMENT_END
	prml_right_box.add_theme_constant_override("separation", 3)
	prml_right_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prml_enemy_margin.add_child(prml_right_box)
	_enemy_shadow_badge = _build_shadow_aura_hud_badge(HORIZONTAL_ALIGNMENT_RIGHT)
	prml_right_box.add_child(_enemy_shadow_badge)
	_enemy_prml_badge = _build_primal_hud_badge("⚡ APEX PRML", HORIZONTAL_ALIGNMENT_RIGHT)
	prml_right_box.add_child(_enemy_prml_badge)

	# Unified Carved-Bronze Circular Crest Center Medallion (Timer inside sculpted bronze circular crest + wide weather pill underneath!)
	_medallion_center = CenterContainer.new()
	_medallion_center.name = "CenterMedallionHost"
	_medallion_center.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_medallion_center.offset_top = 0
	_medallion_center.offset_bottom = 37
	_medallion_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_medallion_center)

	_center_medallion = PanelContainer.new()
	_center_medallion.name = "UnifiedCenterMedallion"
	_center_medallion.custom_minimum_size = Vector2(72.0, 34.0)
	_center_medallion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var med_empty := StyleBoxEmpty.new()
	med_empty.content_margin_left = 2.0
	med_empty.content_margin_right = 2.0
	med_empty.content_margin_top = 1.0
	med_empty.content_margin_bottom = 1.0
	_center_medallion.add_theme_stylebox_override("panel", med_empty)
	_medallion_center.add_child(_center_medallion)

	# Carved-bronze circular crest bezel & cardinal studs drawn cleanly behind timer & weather pill!
	var med_trim := Control.new()
	med_trim.name = "CenterMedallionTrim"
	med_trim.set_anchors_preset(Control.PRESET_FULL_RECT)
	med_trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	med_trim.draw.connect(_draw_center_medallion_trim.bind(med_trim))
	_medallion_trim = med_trim
	_center_medallion.add_child(med_trim)

	var med_vb := VBoxContainer.new()
	med_vb.name = "CenterMedallionStack"
	med_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	med_vb.add_theme_constant_override("separation", 2)
	med_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center_medallion.add_child(med_vb)

	_timer_panel = PanelContainer.new()
	_timer_panel.name = "MatchTimerPanel"
	_timer_panel.visible = false
	_timer_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var init_tm_sb := StyleBoxEmpty.new()
	init_tm_sb.content_margin_left = 4.0
	init_tm_sb.content_margin_right = 4.0
	init_tm_sb.content_margin_top = 6.2
	init_tm_sb.content_margin_bottom = 1.5
	_timer_panel.add_theme_stylebox_override("panel", init_tm_sb)
	med_vb.add_child(_timer_panel)

	_timer_label = Label.new()
	_timer_label.text = "01:30"
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_hud_label(_timer_label, 6, Color("#F4EBD6"))
	_timer_label.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	_timer_panel.add_child(_timer_label)

	_medallion_divider = ColorRect.new()
	_medallion_divider.name = "MedallionBronzeDivider"
	_medallion_divider.visible = false
	_medallion_divider.color = Color("#8C6239")
	_medallion_divider.custom_minimum_size = Vector2(44.0, 1.0)
	_medallion_divider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_medallion_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	med_vb.add_child(_medallion_divider)

	var med_weather_row := HBoxContainer.new()
	med_weather_row.name = "MedallionWeatherRow"
	med_weather_row.alignment = BoxContainer.ALIGNMENT_CENTER
	med_weather_row.add_theme_constant_override("separation", 3)
	med_weather_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	med_vb.add_child(med_weather_row)

	_weather_panel = PanelContainer.new()
	_weather_panel.name = "BattleWeatherBadge"
	_weather_panel.visible = false
	_weather_panel.custom_minimum_size = Vector2(62.0, 12.5)
	_weather_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weather_panel.add_theme_stylebox_override("panel", _make_weather_tray_style(Color("#8C6239")))
	_weather_panel.draw.connect(_draw_weather_pill_rivets.bind(_weather_panel))
	med_weather_row.add_child(_weather_panel)

	var w_hb := HBoxContainer.new()
	w_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	w_hb.add_theme_constant_override("separation", 3)
	w_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weather_panel.add_child(w_hb)

	_weather_icon_rect = TextureRect.new()
	_weather_icon_rect.name = "BattleWeatherIcon"
	_weather_icon_rect.custom_minimum_size = Vector2(8.0, 8.0)
	_weather_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_weather_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_weather_icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_weather_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w_hb.add_child(_weather_icon_rect)

	_weather_label = Label.new()
	_weather_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_hud_label(_weather_label, 5, Color("#F4EBD6"))
	w_hb.add_child(_weather_label)

	_ow_weather_panel = PanelContainer.new()
	_ow_weather_panel.name = "BroadcastWeatherBadge"
	_ow_weather_panel.visible = true
	_ow_weather_panel.custom_minimum_size = Vector2(62.0, 12.5)
	_ow_weather_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ow_weather_panel.add_theme_stylebox_override("panel", _make_weather_tray_style(Color("#8C6239")))
	_ow_weather_panel.draw.connect(_draw_weather_pill_rivets.bind(_ow_weather_panel))
	med_weather_row.add_child(_ow_weather_panel)

	var ow_hb := HBoxContainer.new()
	ow_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	ow_hb.add_theme_constant_override("separation", 3)
	ow_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ow_weather_panel.add_child(ow_hb)

	_ow_weather_icon_rect = TextureRect.new()
	_ow_weather_icon_rect.name = "OverworldWeatherIcon"
	_ow_weather_icon_rect.custom_minimum_size = Vector2(8.0, 8.0)
	_ow_weather_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_ow_weather_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ow_weather_icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ow_weather_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ow_hb.add_child(_ow_weather_icon_rect)

	_ow_weather_label = Label.new()
	_ow_weather_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_hud_label(_ow_weather_label, 5, Color("#F4A236").lightened(0.24))
	ow_hb.add_child(_ow_weather_label)

	_terrain_panel = PanelContainer.new()
	_terrain_panel.visible = false
	_terrain_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	med_weather_row.add_child(_terrain_panel)

	_terrain_label = Label.new()
	_terrain_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_hud_label(_terrain_label, 5, Color.WHITE)
	_terrain_panel.add_child(_terrain_label)
	set_overworld_weather_badge("clear")

	# Side-Mode Carved-Basalt Header Pill (anchored cleanly under top-left HP plate, mirroring top-right utility buttons!)
	_side_mode_host = Control.new()
	_side_mode_host.name = "SideModeBannerHost"
	_side_mode_host.anchor_left = 0.0
	_side_mode_host.anchor_right = 0.0
	_side_mode_host.offset_left = 10.0
	_side_mode_host.offset_top = 30.0
	_side_mode_host.offset_right = 200.0
	_side_mode_host.offset_bottom = 44.0
	_side_mode_host.z_index = 8
	_side_mode_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_side_mode_host)

	_side_mode_panel = PanelContainer.new()
	_side_mode_panel.name = "SideModeHeaderPill"
	_side_mode_panel.visible = false
	_side_mode_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side_mode_panel.add_theme_stylebox_override("panel", _make_weather_tray_style(Color("#F4A236")))
	_side_mode_panel.draw.connect(_draw_weather_pill_rivets.bind(_side_mode_panel))
	_side_mode_host.add_child(_side_mode_panel)

	_side_mode_lbl = Label.new()
	_side_mode_lbl.name = "SideModeHeaderLabel"
	_side_mode_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_side_mode_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_hud_label(_side_mode_lbl, 5, Color("#FFE699"))
	_side_mode_panel.add_child(_side_mode_lbl)

	# Unified Top-Center Banner Stack VBoxContainer (TOP-ALIGNED directly below Center Medallion!):
	#   1. Arena Field Badge (GRASSY ARENA [F])
	#   2. Expandable Field Rules Drawer (when [F] toggled)
	#   3. Extinction Rule Notice (when triggered)
	#   4. Active Weather Banner (TROPICAL RAIN: Water +20% / Fire -15%...)
	#   5. Encounter / Banter Toast (Wild Microrapt (Lv.8) appeared!)
	# Single top-anchored VBoxContainer with 3px logical (9px display) separation guarantees ZERO overlap!
	_top_banner_stack = VBoxContainer.new()
	_top_banner_stack.name = "TopBannerStackVBox"
	_top_banner_stack.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_banner_stack.offset_left = 10.0
	_top_banner_stack.offset_right = -10.0
	_top_banner_stack.offset_top = 38.0
	_top_banner_stack.offset_bottom = 160.0
	_top_banner_stack.z_index = 9
	_top_banner_stack.alignment = BoxContainer.ALIGNMENT_BEGIN
	_top_banner_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_banner_stack.add_theme_constant_override("separation", 3)
	_root.add_child(_top_banner_stack)
	_top_banner_stack_center = _top_banner_stack
	_field_effect_center = _top_banner_stack

	_field_effect_btn = Button.new()
	_field_effect_btn.name = "FieldEffectBadge"
	_field_effect_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	_field_effect_btn.visible = false
	_field_effect_btn.focus_mode = Control.FOCUS_NONE
	_field_effect_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_field_effect_btn.text = "FIELD [F]"
	_field_effect_btn.custom_minimum_size = Vector2(0.0, 12.0)
	_field_effect_btn.expand_icon = false
	_field_effect_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_field_effect_btn.add_theme_constant_override("h_separation", 3)
	_field_effect_btn.add_theme_font_size_override("font_size", 6)
	if _active_font() != null:
		_field_effect_btn.add_theme_font_override("font", _active_font())
	_field_effect_btn.add_theme_color_override("font_color", Color(0.99, 0.96, 0.88))
	_field_effect_btn.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.05, 0.90))
	_field_effect_btn.add_theme_constant_override("outline_size", 1)
	_field_effect_btn.pressed.connect(func() -> void: toggle_field_rules_drawer())
	_top_banner_stack.add_child(_field_effect_btn)

	_field_rules_panel = PanelContainer.new()
	_field_rules_panel.name = "FieldEffectRulesPanel"
	_field_rules_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	_field_rules_panel.visible = false
	_field_rules_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_field_rules_panel.custom_minimum_size = Vector2(206.0, 0.0)
	_field_rules_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_field_rules_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_card_9slice(Color("#16171E"), Color("#D8A64A"), 7, 4, 4, false))
	_top_banner_stack.add_child(_field_rules_panel)

	var fr_vb := VBoxContainer.new()
	fr_vb.add_theme_constant_override("separation", 2)
	_field_rules_panel.add_child(fr_vb)

	_field_rules_title = Label.new()
	_field_rules_title.text = "ACTIVE FIELD RULES"
	_field_rules_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_hud_label(_field_rules_title, 6, Color("#FFD278"))
	fr_vb.add_child(_field_rules_title)

	_field_rules_body = Label.new()
	_field_rules_body.text = ""
	_field_rules_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_hud_label(_field_rules_body, 6, Color(0.95, 0.93, 0.87))
	fr_vb.add_child(_field_rules_body)

	# Extinction Mode First-Encounter-Per-Zone Notice Banner (stacks cleanly in VBox!)
	_extinction_notice_panel = PanelContainer.new()
	_extinction_notice_panel.visible = false
	_extinction_notice_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_extinction_notice_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_extinction_notice_panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.make_chamfered_card_9slice(Color("#2A1315"), Color("#C94A3E"), 6, 2, 1, false)
	)
	_top_banner_stack.add_child(_extinction_notice_panel)

	_extinction_notice_label = Label.new()
	_extinction_notice_label.text = "EXTINCTION RULE: ZONE ENCOUNTER USED"
	_extinction_notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_hud_label(_extinction_notice_label, 6, Color(1.0, 0.84, 0.78))
	_extinction_notice_panel.add_child(_extinction_notice_label)

	# Active Weather Banner (e.g. TROPICAL RAIN: Water +20% / Fire -15%...) — stacks cleanly below Field Badge!
	_weather_banner_panel = PanelContainer.new()
	_weather_banner_panel.name = "BattleWeatherBanner"
	_weather_banner_panel.visible = false
	_weather_banner_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_weather_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weather_banner_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_weather_banner_panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.make_chamfered_card_9slice(Color("#1A1B20"), Color("#8C6239"), 7, 3, 2, false)
	)
	_top_banner_stack.add_child(_weather_banner_panel)

	var wb_hb := HBoxContainer.new()
	wb_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wb_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	wb_hb.add_theme_constant_override("separation", 4)
	_weather_banner_panel.add_child(wb_hb)

	_weather_banner_icon = TextureRect.new()
	_weather_banner_icon.name = "BattleWeatherBannerIcon"
	_weather_banner_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_weather_banner_icon.custom_minimum_size = Vector2(9.0, 9.0)
	_weather_banner_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_weather_banner_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_weather_banner_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_weather_banner_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wb_hb.add_child(_weather_banner_icon)

	_weather_banner_lbl = Label.new()
	_weather_banner_lbl.name = "BattleWeatherBannerLabel"
	_weather_banner_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_weather_banner_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_hud_label(_weather_banner_lbl, 5, Color("#F5EFE6"))
	wb_hb.add_child(_weather_banner_lbl)

	# Carved-bronze Crimson Sudden Death Alert Banner stacked cleanly inside _top_banner_stack (zero overlap!)
	_sd_banner_panel = PanelContainer.new()
	_sd_banner_panel.name = "SuddenDeathBanner"
	_sd_banner_panel.visible = false
	_sd_banner_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_sd_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sd_banner_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sd_banner_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 8.0, 2.0, 8.0, 2.0))
	_top_banner_stack.add_child(_sd_banner_panel)

	_sd_banner_label = Label.new()
	_sd_banner_label.text = "⚡ SUDDEN DEATH — +50% DAMAGE"
	_sd_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sd_banner_label.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	_sd_banner_label.add_theme_font_size_override("font_size", 6)
	_sd_banner_label.add_theme_color_override("font_color", Color("#FFF2B8"))
	_sd_banner_panel.add_child(_sd_banner_label)

	# Encounter / Banter Toast Slot — mounts ArenaBattleScene._toast_panel cleanly below Weather & Sudden Death Banner!
	_battle_toast_slot = CenterContainer.new()
	_battle_toast_slot.name = "BattleToastStackSlot"
	_battle_toast_slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_battle_toast_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_banner_stack.add_child(_battle_toast_slot)

	# Capture Ball Quick-Select Bar (toggled by [O] / Right-click — sits cleanly above 2-tier command console!)
	_orb_wheel_center = CenterContainer.new()
	_orb_wheel_center.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_orb_wheel_center.offset_top = -92
	_orb_wheel_center.offset_bottom = -64
	_orb_wheel_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_orb_wheel_center)

	_orb_wheel_panel = PanelContainer.new()
	_orb_wheel_panel.name = "CaptureOrbQuickBar"
	_orb_wheel_panel.visible = false
	_orb_wheel_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_basalt_9slice(5, 3, false))
	_orb_wheel_center.add_child(_orb_wheel_panel)

	_orb_wheel_row = VBoxContainer.new()
	_orb_wheel_row.add_theme_constant_override("separation", 3)
	_orb_wheel_panel.add_child(_orb_wheel_row)

	# Floating Carved-Bronze Tactical Telemetry Inspect Strip (color-coded BBCode + leading icon cleanly above 2-tier console!)
	_inspect_strip_center = CenterContainer.new()
	_inspect_strip_center.name = "DockInspectStripCenter"
	_inspect_strip_center.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_inspect_strip_center.offset_top = -80.0
	_inspect_strip_center.offset_bottom = -64.0
	_inspect_strip_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_inspect_strip_center)

	_inspect_strip_panel = PanelContainer.new()
	_inspect_strip_panel.name = "DockInspectStrip"
	_inspect_strip_panel.visible = false
	_inspect_strip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_strip_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_inspect_strip_panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.make_chamfered_card_9slice(Color("#12141B"), Color("#C89448"), 7, 3, 2, false)
	)
	_inspect_strip_panel.draw.connect(_draw_inspect_strip_trim.bind(_inspect_strip_panel))
	_inspect_strip_center.add_child(_inspect_strip_panel)

	var insp_hb := HBoxContainer.new()
	insp_hb.name = "DockInspectRow"
	insp_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	insp_hb.add_theme_constant_override("separation", 4)
	insp_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_strip_panel.add_child(insp_hb)

	_inspect_strip_icon = TextureRect.new()
	_inspect_strip_icon.name = "DockInspectIcon"
	_inspect_strip_icon.custom_minimum_size = Vector2(8.0, 8.0)
	_inspect_strip_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_inspect_strip_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_inspect_strip_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_inspect_strip_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_inspect_strip_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_strip_icon.visible = false
	insp_hb.add_child(_inspect_strip_icon)

	_inspect_strip_rich = RichTextLabel.new()
	_inspect_strip_rich.name = "DockInspectStripRich"
	_inspect_strip_rich.bbcode_enabled = true
	_inspect_strip_rich.fit_content = true
	_inspect_strip_rich.scroll_active = false
	_inspect_strip_rich.autowrap_mode = TextServer.AUTOWRAP_OFF
	_inspect_strip_rich.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_inspect_strip_rich.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var insp_f := _active_font()
	if insp_f != null:
		_inspect_strip_rich.add_theme_font_override("normal_font", insp_f)
		_inspect_strip_rich.add_theme_font_override("bold_font", MesozoicUIStyle.get_title_font())
	_inspect_strip_rich.add_theme_font_size_override("normal_font_size", 6)
	_inspect_strip_rich.add_theme_font_size_override("bold_font_size", 6)
	_inspect_strip_rich.add_theme_color_override("default_color", Color("#F7EED8"))
	_inspect_strip_rich.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.05, 0.72))
	_inspect_strip_rich.add_theme_constant_override("shadow_offset_x", 1)
	_inspect_strip_rich.add_theme_constant_override("shadow_offset_y", 1)
	insp_hb.add_child(_inspect_strip_rich)

	# Keep hidden plain Label synced so get_dock_inspect_text() preserves clean plain-text API
	_inspect_strip_label = Label.new()
	_inspect_strip_label.name = "DockInspectStripLabel"
	_inspect_strip_label.visible = false
	_inspect_strip_label.text = ""
	_inspect_strip_panel.add_child(_inspect_strip_label)

	# Hidden backing containers preserving Primal/Swap widget APIs cleanly (mounted directly into Action Row!)
	_primal_bar_panel = PanelContainer.new()
	_primal_bar_panel.name = "PrimalChargeStrip"
	_primal_bar_panel.visible = false
	_root.add_child(_primal_bar_panel)

	_primal_label = Label.new()
	_primal_label.text = "PRIMAL 0%"
	_primal_bar_panel.add_child(_primal_label)

	_primal_prompt_pill = InputPromptPill.new()
	_primal_prompt_pill.name = "PrimalPromptPill"
	_primal_prompt_pill.visible = false
	_primal_prompt_pill.configure("primal_awaken", "", Color(1.0, 0.80, 0.24), "R", "RT", true, _active_font())
	_primal_bar_panel.add_child(_primal_prompt_pill)

	_swap_prompt_pill = InputPromptPill.new()
	_swap_prompt_pill.name = "SwapPromptPill"
	_swap_prompt_pill.visible = false
	_swap_prompt_pill.configure("battle_switch", "", Color(0.24, 0.94, 1.0), "TAB", "LB", true, _active_font())
	_primal_bar_panel.add_child(_swap_prompt_pill)

	_primal_btn = Button.new()
	_primal_btn.name = "PrimalAwakenButton"
	_primal_btn.text = "⚡ 0%"
	_primal_btn.disabled = true
	_primal_btn.custom_minimum_size = Vector2(0.0, 11.5)
	_primal_btn.add_theme_font_size_override("font_size", 5)
	if _active_font() != null:
		_primal_btn.add_theme_font_override("font", _active_font())
	_primal_btn.add_theme_color_override("font_color", Color(1.0, 0.95, 0.76))
	_primal_btn.add_theme_color_override("font_disabled_color", Color(0.72, 0.78, 0.88))
	_primal_btn.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06, 0.85))
	_primal_btn.add_theme_constant_override("outline_size", 1)
	_primal_btn.add_theme_stylebox_override("normal", _make_carved_basalt_style(Color("#1A1B20"), Color("#8C6239"), 3, 3, 0))
	_primal_btn.add_theme_stylebox_override("disabled", _make_carved_basalt_style(Color("#14151A"), Color("#5C4630"), 3, 3, 0))
	_primal_btn.pressed.connect(func() -> void:
		if is_instance_valid(player_battler) and player_battler.can_primal_awaken():
			primal_awaken_requested.emit()
	)
	# Subtle 2px golden charge hairline tucked cleanly along the bottom of the Primal pill
	_primal_progress = ProgressBar.new()
	_primal_progress.min_value = 0.0
	_primal_progress.max_value = 100.0
	_primal_progress.value = 0.0
	_primal_progress.show_percentage = false
	_primal_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_primal_progress.anchor_left = 0.06
	_primal_progress.anchor_right = 0.94
	_primal_progress.anchor_top = 1.0
	_primal_progress.anchor_bottom = 1.0
	_primal_progress.offset_top = -2.0
	_primal_progress.offset_bottom = -0.5
	var pb_bg := StyleBoxFlat.new()
	pb_bg.bg_color = Color(0.16, 0.20, 0.28, 0.75)
	pb_bg.set_corner_radius_all(1)
	var pb_fill := StyleBoxFlat.new()
	pb_fill.bg_color = Color(0.98, 0.74, 0.22, 0.95)
	pb_fill.set_corner_radius_all(1)
	_primal_progress.add_theme_stylebox_override("background", pb_bg)
	_primal_progress.add_theme_stylebox_override("fill", pb_fill)
	_primal_btn.add_child(_primal_progress)
	_primal_bar_panel.add_child(_primal_btn)

	_hud_swap_btn = Button.new()
	_hud_swap_btn.name = "PartySwapButton"
	_hud_swap_btn.text = "SWAP"
	_hud_swap_btn.visible = false
	_hud_swap_btn.pressed.connect(func() -> void:
		swap_wheel_requested.emit()
	)
	_primal_bar_panel.add_child(_hud_swap_btn)

	# Spacious Two-Tier Carved-Basalt & Aged-Bronze Battle Command Console (59px total — zero squishing!):
	#   Upper Floating Wings (20px): Left Party Bench Tray ([TAB] + roomy 24x16 portraits) | Open Center | Right Quick Belt (HEAL + CATCH)
	#   Main Command Dock (37px):    Spacious 57x34 Move Cards [1-4] | Sculpted Bronze Pillar | Spacious 25.5x34 Tactical Tiles (PRML / DDG / GRD / AUTO)
	_bottom_center = CenterContainer.new()
	_bottom_center.name = "BottomCommandCenter"
	_bottom_center.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom_center.offset_top = BOTTOM_CENTER_BASE_OFFSET_TOP
	_bottom_center.offset_bottom = BOTTOM_CENTER_BASE_OFFSET_BOTTOM
	_bottom_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bottom_center)

	_console_vbox = VBoxContainer.new()
	_console_vbox.name = "BottomConsoleStack"
	_console_vbox.alignment = BoxContainer.ALIGNMENT_END
	_console_vbox.add_theme_constant_override("separation", 2)
	_console_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_center.add_child(_console_vbox)

	# Upper Wing Strip: Left Party Bench Tray + Open Arena Center + Right Quick-Heal/Catch Belt
	_upper_wings_row = HBoxContainer.new()
	_upper_wings_row.name = "UpperCommandWings"
	_upper_wings_row.custom_minimum_size = Vector2(364.0, 20.0)
	_upper_wings_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_upper_wings_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_upper_wings_row.add_theme_constant_override("separation", 4)
	_upper_wings_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_console_vbox.add_child(_upper_wings_row)

	_bench_tray_panel = PanelContainer.new()
	_bench_tray_panel.name = "UpperBenchTray"
	_bench_tray_panel.visible = false
	_bench_tray_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_bench_tray_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bench_tray_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_basalt_9slice(3, 2, false))
	_upper_wings_row.add_child(_bench_tray_panel)

	var bench_tray_hb := HBoxContainer.new()
	bench_tray_hb.name = "BenchTrayRow"
	bench_tray_hb.alignment = BoxContainer.ALIGNMENT_BEGIN
	bench_tray_hb.add_theme_constant_override("separation", 3)
	_bench_tray_panel.add_child(bench_tray_hb)

	var b_badge := _create_hotkey_micro_badge("BenchSwitchKeyBadge", "TAB")
	_bench_key_badge = b_badge["panel"] as PanelContainer
	_bench_key_label = b_badge["label"] as Label
	_bench_key_badge.custom_minimum_size = Vector2(18.0, 14.0)
	_bench_key_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bench_key_badge.visible = false
	_bench_key_badge.mouse_filter = Control.MOUSE_FILTER_STOP
	_bench_key_badge.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_bench_key_badge.tooltip_text = "Click or hold [TAB] to pause & switch Partner"
	_bench_key_badge.mouse_entered.connect(func() -> void:
		show_dock_inspect("[TAB] PARTY SWITCH  •  CLICK A BENCH PARTNER OR PRESS [TAB] TO SWAP", Color("#F4A236"))
	)
	_bench_key_badge.mouse_exited.connect(clear_dock_inspect)
	_bench_key_badge.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				swap_wheel_requested.emit()
	)
	bench_tray_hb.add_child(_bench_key_badge)

	# Zone 1: Party [TAB] Bench Switch Strip host (spacious 24x16 portraits!)
	_bench_dock = HBoxContainer.new()
	_bench_dock.name = "BottomBenchDock"
	_bench_dock.alignment = BoxContainer.ALIGNMENT_BEGIN
	_bench_dock.add_theme_constant_override("separation", 2)
	bench_tray_hb.add_child(_bench_dock)

	var wings_spacer := Control.new()
	wings_spacer.name = "WingsOpenArenaSpacer"
	wings_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wings_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_upper_wings_row.add_child(wings_spacer)

	_quick_belt_panel = PanelContainer.new()
	_quick_belt_panel.name = "UpperQuickBeltTray"
	_quick_belt_panel.visible = true
	_quick_belt_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_quick_belt_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_quick_belt_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_basalt_9slice(3, 2, false))
	_upper_wings_row.add_child(_quick_belt_panel)

	_quick_belt_dock = HBoxContainer.new()
	_quick_belt_dock.name = "QuickBeltDock"
	_quick_belt_dock.alignment = BoxContainer.ALIGNMENT_END
	_quick_belt_dock.add_theme_constant_override("separation", 3)
	_quick_belt_panel.add_child(_quick_belt_dock)

	# Main Bottom Command Dock: Moves [1-4] | Divider | Tactics (PRML / DDG / GRD / AUTO)
	_bottom_dock_panel = PanelContainer.new()
	_bottom_dock_panel.name = "BottomCommandDock"
	_bottom_dock_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_bottom_dock_panel.clip_contents = false
	_bottom_dock_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_bottom_dock_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bottom_dock_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_basalt_9slice(4, 3, false))
	_console_vbox.add_child(_bottom_dock_panel)

	_dock_hbox = HBoxContainer.new()
	_dock_hbox.name = "BottomCommandRow"
	_dock_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_dock_hbox.add_theme_constant_override("separation", 3)
	_bottom_dock_panel.add_child(_dock_hbox)

	_bench_divider = ColorRect.new()
	_bench_divider.name = "BenchDivider"
	_bench_divider.visible = false
	_bench_divider.color = Color(0.0, 0.0, 0.0, 0.0)
	_bench_divider.custom_minimum_size = Vector2(2.0, 30.0)
	_bench_divider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bench_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dock_hbox.add_child(_bench_divider)

	# Zone 2: Moves [1-4]
	_moves_bar = HBoxContainer.new()
	_moves_bar.name = "MovesBar"
	_moves_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_moves_bar.add_theme_constant_override("separation", 3)
	_dock_hbox.add_child(_moves_bar)

	# Lightweight centered AUTO indicator shown when AUTO collapses the 4 move pills
	_auto_collapsed_pill = PanelContainer.new()
	_auto_collapsed_pill.name = "AutoCollapsedPill"
	_auto_collapsed_pill.visible = false
	_auto_collapsed_pill.custom_minimum_size = Vector2(0.0, 34.0)
	_auto_collapsed_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_auto_collapsed_pill.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.make_chamfered_card_9slice(Color("#221B11"), Color("#D8A23C"), 8, 3, 2, false)
	)
	_dock_hbox.add_child(_auto_collapsed_pill)

	_auto_collapsed_label = Label.new()
	_auto_collapsed_label.name = "AutoCollapsedLabel"
	_auto_collapsed_label.text = "AUTO  •  [1-4] CALL MOVE  •  [M] MANUAL"
	_auto_collapsed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_auto_collapsed_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_auto_collapsed_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_hud_label(_auto_collapsed_label, 7, Color(0.98, 0.90, 0.66))
	_auto_collapsed_pill.add_child(_auto_collapsed_label)

	_dock_divider = ColorRect.new()
	_dock_divider.name = "DockDivider"
	_dock_divider.color = Color(0.0, 0.0, 0.0, 0.0)
	_dock_divider.custom_minimum_size = Vector2(2.0, 30.0)
	_dock_divider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dock_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dock_divider.draw.connect(_draw_bronze_pillar_divider.bind(_dock_divider))
	_dock_hbox.add_child(_dock_divider)

	# Zone 3: Tactical Action Cluster (PRML | DDG | GRD | AUTO)
	_utility_dock = HBoxContainer.new()
	_utility_dock.name = "BottomUtilityDock"
	_utility_dock.alignment = BoxContainer.ALIGNMENT_END
	_utility_dock.add_theme_constant_override("separation", 2)
	_dock_hbox.add_child(_utility_dock)

	# Ornate carved-bronze filigree corner L-brackets, specular top rail & amber rivets around the dock!
	_dock_ornament_trim = Control.new()
	_dock_ornament_trim.name = "BottomDockOrnamentTrim"
	_dock_ornament_trim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dock_ornament_trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dock_ornament_trim.z_index = 4
	_dock_ornament_trim.draw.connect(_draw_bottom_dock_trim.bind(_dock_ornament_trim))
	_bottom_dock_panel.add_child(_dock_ornament_trim)
	refresh_keybind_badges()


func _create_hotkey_micro_badge(node_name: String, key_txt: String) -> Dictionary:
	var badge := PanelContainer.new()
	badge.name = node_name
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var kb_sb := StyleBoxFlat.new()
	kb_sb.bg_color = Color("#141210")
	kb_sb.border_color = Color("#E8A63E")
	kb_sb.set_border_width_all(1)
	kb_sb.set_corner_radius_all(1)
	kb_sb.anti_aliasing = false
	kb_sb.content_margin_left = 1.6
	kb_sb.content_margin_right = 1.6
	kb_sb.content_margin_top = 0.0
	kb_sb.content_margin_bottom = 0.3
	badge.add_theme_stylebox_override("panel", kb_sb)

	var lbl := Label.new()
	lbl.name = node_name + "Label"
	lbl.text = key_txt
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_hud_label(lbl, 5, Color("#FFE69A"))
	badge.add_child(lbl)
	return { "panel": badge, "label": lbl }


func attach_tactical_keybind_badge(target_btn: Button, node_name: String, key_txt: String) -> PanelContainer:
	## Attaches a uniform carved-bronze/amber hotkey badge cleanly inset in the top-right corner of any tactical button.
	if not is_instance_valid(target_btn):
		return null
	var existing := target_btn.get_node_or_null(node_name) as PanelContainer
	if is_instance_valid(existing):
		var ex_lbl := existing.get_node_or_null(node_name + "Label") as Label
		if is_instance_valid(ex_lbl):
			ex_lbl.text = key_txt
		return existing
	var res := _create_hotkey_micro_badge(node_name, key_txt)
	var badge := res["panel"] as PanelContainer
	badge.z_index = 4
	badge.anchor_left = 1.0
	badge.anchor_right = 1.0
	badge.anchor_top = 0.0
	badge.anchor_bottom = 0.0
	var bw := 13.5 if key_txt.length() >= 3 else (10.5 if key_txt.length() == 2 else 8.5)
	var right_inset := 2.2
	badge.offset_left = -(bw + right_inset)
	badge.offset_right = -right_inset
	var is_belt_pill := node_name in ["OrbKeyBadge", "QuickHealKeyBadge"]
	badge.offset_top = 3.0 if is_belt_pill else 2.0
	badge.offset_bottom = 12.5 if is_belt_pill else 9.0
	target_btn.add_child(badge)
	if node_name == "PrimalKeyBadge":
		_primal_key_badge = badge
		_primal_key_label = res["label"] as Label
	elif node_name == "DodgeKeyBadge":
		_dodge_key_badge = badge
		_dodge_key_label = res["label"] as Label
	elif node_name == "GuardKeyBadge":
		_guard_key_badge = badge
		_guard_key_label = res["label"] as Label
	return badge


func show_dock_inspect(text: String, accent: Color = Color("#F4A236"), icon_tex: Texture2D = null, bbcode_override: String = "") -> void:
	## Shows an instant carved-bronze tactical telemetry readout (with optional icon & color-coded BBCode) cleanly above the dock.
	if not is_instance_valid(_inspect_strip_panel) or not is_instance_valid(_inspect_strip_label):
		return
	if _bottom_bar_hidden_for_catch or (is_instance_valid(_orb_wheel_panel) and _orb_wheel_panel.visible):
		_inspect_strip_panel.visible = false
		return
	var clean := text.strip_edges()
	if clean.is_empty():
		_inspect_strip_panel.visible = false
		return
	var bd := Color("#8C6239").lerp(accent, 0.62)
	_inspect_strip_panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.make_chamfered_card_9slice(Color("#12141B"), bd, 7, 2, 2, false)
	)
	_inspect_strip_label.text = clean
	if is_instance_valid(_inspect_strip_icon):
		_inspect_strip_icon.texture = icon_tex
		_inspect_strip_icon.visible = (icon_tex != null)
	if is_instance_valid(_inspect_strip_rich):
		_inspect_strip_rich.text = bbcode_override if not bbcode_override.is_empty() else _format_inspect_bbcode_auto(clean, accent)
	_inspect_strip_panel.visible = true
	_inspect_strip_panel.queue_redraw()
	_play_dock_hover_sfx()


func _format_inspect_bbcode_auto(plain: String, accent: Color) -> String:
	var acc_hex := "#" + accent.lightened(0.24).to_html(false)
	var parts := plain.split("  •  ")
	var out: PackedStringArray = []
	for idx in range(parts.size()):
		var seg := parts[idx].strip_edges()
		if idx == 0:
			var rb := seg.find("]")
			if seg.begins_with("[") and rb > 0:
				var k_part := seg.substr(0, rb + 1)
				var rest := seg.substr(rb + 1).strip_edges()
				out.append("[color=#FFE28A]%s[/color] [color=%s]%s[/color]" % [k_part, acc_hex, rest])
			else:
				out.append("[color=%s]%s[/color]" % [acc_hex, seg])
		elif seg.contains("SUPER") or seg.contains("READY") or seg.contains("ACTIVE"):
			out.append("[color=#68F296]%s[/color]" % seg)
		elif seg.contains("IMMUNE") or seg.contains("FAINTED") or seg.contains("FATIGUED"):
			out.append("[color=#FF7468]%s[/color]" % seg)
		elif seg.contains("RES"):
			out.append("[color=#D6C4A4]%s[/color]" % seg)
		else:
			out.append("[color=#F4EAD4]%s[/color]" % seg)
	return "  [color=#8C6239]◆[/color]  ".join(out)


func _draw_inspect_strip_trim(ctrl: Control) -> void:
	if not is_instance_valid(ctrl):
		return
	var s := ctrl.size
	if s.x < 16.0 or s.y < 8.0:
		return
	ctrl.draw_line(Vector2(4.0, 1.4), Vector2(s.x - 4.0, 1.4), Color(1.0, 0.92, 0.70, 0.24), 0.8)
	var stud_c := Color("#FFE28A")
	ctrl.draw_rect(Rect2(2.2, s.y * 0.5 - 0.8, 1.6, 1.6), stud_c)
	ctrl.draw_rect(Rect2(s.x - 3.8, s.y * 0.5 - 0.8, 1.6, 1.6), stud_c)


func _draw_bronze_pillar_divider(ctrl: Control) -> void:
	## Sculpted carved-bronze vertical separator pillar with dark groove, bright highlight & top/bottom amber diamonds!
	if not is_instance_valid(ctrl):
		return
	var s := ctrl.size
	var cx := s.x * 0.5
	ctrl.draw_line(Vector2(cx - 0.6, 3.0), Vector2(cx - 0.6, s.y - 3.0), Color("#0A0B10"), 1.0)
	ctrl.draw_line(Vector2(cx, 3.0), Vector2(cx, s.y - 3.0), Color("#A67842"), 1.0)
	ctrl.draw_line(Vector2(cx + 0.6, 4.0), Vector2(cx + 0.6, s.y - 4.0), Color(1.0, 0.88, 0.56, 0.35), 0.7)
	# Top & bottom diamond finials
	for fy: float in [2.2, s.y - 2.2]:
		var dpts := PackedVector2Array([
			Vector2(cx, fy - 1.5),
			Vector2(cx + 1.4, fy),
			Vector2(cx, fy + 1.5),
			Vector2(cx - 1.4, fy),
		])
		ctrl.draw_colored_polygon(dpts, Color("#F4A236"))
		ctrl.draw_rect(Rect2(cx - 0.4, fy - 0.4, 0.8, 0.8), Color("#FFF4C2"))


func clear_dock_inspect() -> void:
	if is_instance_valid(_inspect_strip_panel):
		_inspect_strip_panel.visible = false


func is_dock_inspect_visible() -> bool:
	return is_instance_valid(_inspect_strip_panel) and _inspect_strip_panel.visible


func get_dock_inspect_text() -> String:
	return _inspect_strip_label.text if is_instance_valid(_inspect_strip_label) else ""


func _play_dock_hover_sfx() -> void:
	var now_ms := Time.get_ticks_msec()
	if now_ms - _last_dock_hover_sfx_msec < 80:
		return
	_last_dock_hover_sfx_msec = now_ms
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.08, -12.0)


func flash_move_slot(slot_idx: int, gleam_only: bool = false) -> void:
	## Crisp tactile amber press-punch or ready-gleam flash directly on Move Card [1-4].
	if slot_idx < 0 or slot_idx >= _move_buttons.size() or not is_inside_tree():
		return
	var flash_rect := _move_buttons[slot_idx].get("press_flash") as ColorRect
	if not is_instance_valid(flash_rect):
		return
	var old_tw: Tween = _move_buttons[slot_idx].get("flash_tween") as Tween
	if old_tw != null and old_tw.is_valid():
		old_tw.kill()
	var col := Color(1.0, 0.94, 0.72, 0.28) if gleam_only else Color(1.0, 0.84, 0.38, 0.44)
	flash_rect.color = col
	flash_rect.visible = true
	var tw := flash_rect.create_tween()
	tw.tween_property(flash_rect, "color:a", 0.0, 0.24 if gleam_only else 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(flash_rect.hide)
	_move_buttons[slot_idx]["flash_tween"] = tw


func set_compact_dock_spacing(_compact: bool) -> void:
	## Bench & Quick-Belt now sit in dedicated upper floating wings, so all 4 Move Cards & 4 Tactical Tiles
	## ALWAYS keep full spacious 57x34 / 25.5x34 proportions with zero squishing!
	if is_instance_valid(_moves_bar):
		_moves_bar.add_theme_constant_override("separation", 3)
		for ch in _moves_bar.get_children():
			if ch is Button:
				(ch as Button).custom_minimum_size = Vector2(57.0, 34.0)
			elif ch is PanelContainer and ch.name.begins_with("EmptyMoveSlot_"):
				(ch as PanelContainer).custom_minimum_size = Vector2(44.0, 34.0)
	if is_instance_valid(_utility_dock):
		_utility_dock.add_theme_constant_override("separation", 2)


func attach_auto_mode_keybind_badge(mode_btn: Button) -> PanelContainer:
	var badge := attach_tactical_keybind_badge(mode_btn, "AutoModeKeyBadge", "M")
	_auto_key_badge = badge
	if is_instance_valid(badge):
		_auto_key_label = badge.get_node_or_null("AutoModeKeyBadgeLabel") as Label
	refresh_keybind_badges()
	return badge


func attach_orb_keybind_badge(orb_btn: Button) -> PanelContainer:
	## Attaches the crisp carved-bronze [T] Throw Ball hotkey badge cleanly inset at top-right of the Catch Ball button!
	var badge := attach_tactical_keybind_badge(orb_btn, "OrbKeyBadge", "T")
	_orb_key_badge = badge
	_orb_key_label = badge.get_node_or_null("OrbKeyBadgeLabel") as Label
	if is_instance_valid(_orb_key_label):
		_update_badge_width_and_text(_orb_key_badge, _orb_key_label, _resolve_short_action_key("throw_ball", "T"))
	return badge


func get_top_banner_stack() -> VBoxContainer:
	return _top_banner_stack


func set_top_banner_offset_top(y_px: float) -> void:
	if is_instance_valid(_top_banner_stack_center):
		_top_banner_stack_center.offset_top = y_px


func set_triple_boss_hud_mode(active: bool) -> void:
	## Clears the top-center timer medallion and top badge margins when BossHeadHUD
	## occupies the top-center crown during 3-Head Triple Fusion Boss battles.
	_triple_boss_hud_active = active
	# The boss crown replaces the regular HP plates. Primal stays visible on the action gauge.
	for host_name in ["PrimalBadgeMarginHost", "EnemyPersistentBadgeHost"]:
		var host := _root.get_node_or_null(host_name) as Control
		if is_instance_valid(host):
			host.visible = not active
	if is_instance_valid(_medallion_center):
		_medallion_center.visible = not active
	if is_instance_valid(_badges_margin):
		_badges_margin.visible = not active
	if is_instance_valid(_top_banner_stack_center):
		_top_banner_stack_center.offset_top = 68.0 if active else 33.0
	if active:
		for p_raw in _ability_toast_panels.values():
			var p := p_raw as Control
			if is_instance_valid(p):
				p.position.y = maxf(p.position.y, 74.0)


func mount_battle_toast(toast_panel: Control) -> CenterContainer:
	## Mounts ArenaBattleScene._toast_panel directly into the unified TopBannerStackVBox so it NEVER overlaps
	## GRASSY ARENA [F] or the TROPICAL RAIN weather banner!
	if not is_instance_valid(_battle_toast_slot) or not is_instance_valid(toast_panel):
		return _battle_toast_slot
	if toast_panel.get_parent() != _battle_toast_slot:
		if toast_panel.get_parent() != null:
			toast_panel.get_parent().remove_child(toast_panel)
		toast_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_battle_toast_slot.add_child(toast_panel)
	return _battle_toast_slot


func show_weather_banner(weather_id: String, msg: String, accent: Color, icon_tex: Texture2D, duration_sec: float = 3.2, on_finished: Callable = Callable()) -> PanelContainer:
	## Displays the active weather effect banner cleanly inside TopBannerStackVBox (zero overlap!).
	if not is_instance_valid(_weather_banner_panel) or not is_instance_valid(_weather_banner_lbl):
		return null
	if _weather_banner_tween != null and _weather_banner_tween.is_valid():
		_weather_banner_tween.kill()
	if msg.strip_edges().is_empty():
		_weather_banner_panel.visible = false
		return _weather_banner_panel
	var bd := Color("#8C6239").lerp(accent, 0.48)
	_weather_banner_panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.make_chamfered_card_9slice(Color("#1A1B20"), bd, 7, 3, 2, false)
	)
	if is_instance_valid(_weather_banner_icon):
		_weather_banner_icon.texture = icon_tex
		_weather_banner_icon.visible = (icon_tex != null)
	_weather_banner_lbl.text = msg
	_weather_banner_panel.visible = true
	_weather_banner_panel.modulate.a = 1.0
	if duration_sec > 0.0 and is_inside_tree():
		_weather_banner_tween = create_tween()
		_weather_banner_tween.tween_interval(duration_sec)
		_weather_banner_tween.tween_property(_weather_banner_panel, "modulate:a", 0.0, 0.45)
		_weather_banner_tween.tween_callback(func() -> void:
			if is_instance_valid(_weather_banner_panel):
				_weather_banner_panel.visible = false
				_weather_banner_panel.modulate.a = 1.0
			if on_finished.is_valid():
				on_finished.call()
		)
	return _weather_banner_panel


func clear_weather_banner() -> void:
	if _weather_banner_tween != null and _weather_banner_tween.is_valid():
		_weather_banner_tween.kill()
	if is_instance_valid(_weather_banner_panel):
		_weather_banner_panel.visible = false
		_weather_banner_panel.modulate.a = 1.0


func _resolve_short_action_key(action_name: String, fallback: String) -> String:
	if TrainerSettings != null:
		var info := TrainerSettings.get_action_prompt_info(action_name, "keyboard")
		var lbl := str(info.get("label", "")).strip_edges().to_upper()
		if not lbl.is_empty() and lbl != "?":
			return lbl.left(3)
	return fallback


func _update_badge_width_and_text(badge: PanelContainer, lbl: Label, key_txt: String) -> void:
	if is_instance_valid(lbl):
		lbl.text = key_txt
	if is_instance_valid(badge):
		var bw := 13.5 if key_txt.length() >= 3 else (10.5 if key_txt.length() == 2 else 8.5)
		var right_inset := 2.2
		badge.offset_left = -(bw + right_inset)
		badge.offset_right = -right_inset


func refresh_keybind_badges() -> void:
	var sw_key := _resolve_short_action_key("battle_switch", "TAB")
	var auto_key := _resolve_short_action_key("battle_toggle_auto", "M")
	var prml_key := _resolve_short_action_key("primal_awaken", "R")
	var ddg_key := _resolve_short_action_key("dodge", "SPC")
	var grd_key := _resolve_short_action_key("guard", "SHF")
	var orb_key := _resolve_short_action_key("throw_ball", "T")
	if is_instance_valid(_bench_key_label):
		_bench_key_label.text = sw_key
	_update_badge_width_and_text(_auto_key_badge, _auto_key_label, auto_key)
	_update_badge_width_and_text(_primal_key_badge, _primal_key_label, prml_key)
	_update_badge_width_and_text(_dodge_key_badge, _dodge_key_label, ddg_key)
	_update_badge_width_and_text(_guard_key_badge, _guard_key_label, grd_key)
	_update_badge_width_and_text(_orb_key_badge, _orb_key_label, orb_key)
	for i in range(_move_buttons.size()):
		var kb := _move_buttons[i].get("key_badge") as PanelContainer
		if is_instance_valid(kb):
			var kl := kb.get_node_or_null("MoveKeyHint") as Label
			if is_instance_valid(kl):
				var mk := _resolve_short_action_key("move_%d" % (i + 1), str(i + 1))
				kl.text = "[%s]" % mk.left(2)
	if is_instance_valid(_auto_collapsed_label):
		var m1 := _resolve_short_action_key("move_1", "1")
		var m4 := _resolve_short_action_key("move_4", "4")
		_auto_collapsed_label.text = "AUTO  •  [%s-%s] CALL MOVE  •  [%s] MANUAL" % [m1, m4, auto_key]


func _on_controls_changed(_action_name: String) -> void:
	refresh_keybind_badges()


func get_bench_keybind_badge() -> PanelContainer:
	return _bench_key_badge


func get_auto_keybind_badge() -> PanelContainer:
	return _auto_key_badge


func get_bench_dock() -> HBoxContainer:
	return _bench_dock


func get_quick_belt_dock() -> HBoxContainer:
	return _quick_belt_dock


func set_quick_belt_visible(vis: bool) -> void:
	if is_instance_valid(_quick_belt_panel):
		_quick_belt_panel.visible = vis


func set_bench_dock_visible(vis: bool) -> void:
	if is_instance_valid(_bench_tray_panel):
		_bench_tray_panel.visible = vis
	if is_instance_valid(_bench_dock):
		_bench_dock.visible = vis
	if is_instance_valid(_bench_divider):
		_bench_divider.visible = false
	if is_instance_valid(_bench_key_badge):
		_bench_key_badge.visible = vis


func get_utility_dock() -> HBoxContainer:
	return _utility_dock


func get_bottom_command_dock() -> PanelContainer:
	return _bottom_dock_panel


func set_broadcast_header_active(active: bool) -> void:
	_broadcast_header_active = active
	if is_instance_valid(_badges_margin):
		# Broadcast corner headers render Type pills, Status badges (BRN/PAR), Pokéball pips & Stat Stages (ATK+1) cleanly;
		# keep BattleHUD badge holders logically active for QA getters while preventing visual duplication or overlap with Top-Right icons!
		_badges_margin.modulate.a = 0.0 if active else 1.0


func set_moves_collapsed(collapsed: bool, instant: bool = false) -> void:
	_moves_collapsed = collapsed
	if is_instance_valid(_moves_bar):
		_moves_bar.visible = not collapsed
	if is_instance_valid(_auto_collapsed_pill):
		_auto_collapsed_pill.visible = collapsed
	if not is_instance_valid(_bottom_dock_panel) or _bottom_bar_hidden_for_catch:
		return
	if is_instance_valid(_collapse_tween):
		_collapse_tween.kill()
		_collapse_tween = null
	if instant or not is_inside_tree():
		_bottom_dock_panel.modulate.a = 1.0
		return
	_bottom_dock_panel.modulate.a = 0.86
	_collapse_tween = create_tween()
	_collapse_tween.tween_property(_bottom_dock_panel, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func is_moves_collapsed() -> bool:
	return _moves_collapsed


func _attach_battler_badges(player_hp_container: BoxContainer, enemy_hp_container: BoxContainer) -> void:
	_player_types_box = _create_type_pill_row(true)
	player_hp_container.add_child(_player_types_box)
	player_hp_container.add_child(_create_battler_badge_row(true))
	player_hp_container.add_child(_create_stages_and_focus_row(true))

	_enemy_types_box = _create_type_pill_row(false)
	enemy_hp_container.add_child(_enemy_types_box)
	enemy_hp_container.add_child(_create_battler_badge_row(false))
	enemy_hp_container.add_child(_create_stages_and_focus_row(false))


func _create_type_pill_row(is_player: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "PlayerTypePillsRow" if is_player else "EnemyTypePillsRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 2)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN if is_player else BoxContainer.ALIGNMENT_END
	return row


func _update_type_pills(is_player: bool, battler_types: Array) -> void:
	var container := _player_types_box if is_player else _enemy_types_box
	if not is_instance_valid(container):
		return
	for ch in container.get_children():
		container.remove_child(ch)
		ch.queue_free()

	var clean_types: Array[String] = []
	for raw_t in battler_types:
		var ts := str(raw_t).strip_edges()
		if not ts.is_empty() and not clean_types.has(ts) and clean_types.size() < 4:
			clean_types.append(ts)
	if clean_types.is_empty():
		return

	var compact := clean_types.size() >= 3
	# 1-2 type creatures show their sleek inline Type pill inside the slim top HP bar;
	# reveal this overflow strip only for 3-4 type Triple Fusions (keeping child count intact for QA!)
	container.visible = compact
	for t_str in clean_types:
		var t_col: Color = MoveDatabase.TYPE_COLORS.get(t_str, Color(0.75, 0.78, 0.84)) as Color
		var pill := PanelContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.10, 0.15, 0.88)
		sb.border_color = Color(t_col.r, t_col.g, t_col.b, 0.65)
		sb.anti_aliasing = true
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(4)
		sb.content_margin_left = 4 if compact else 5
		sb.content_margin_right = 4 if compact else 5
		sb.content_margin_top = 0
		sb.content_margin_bottom = 0
		pill.add_theme_stylebox_override("panel", sb)

		var lbl := Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Always show FULL uppercase type name (ROCK, STEEL, ELECTRIC, etc.) — never 3-letter truncation!
		lbl.text = t_str.to_upper()
		_style_hud_label(lbl, 4 if compact else 5, t_col.lightened(0.24))
		pill.add_child(lbl)
		container.add_child(pill)


func get_type_pill_count(is_player: bool) -> int:
	var container := _player_types_box if is_player else _enemy_types_box
	if not is_instance_valid(container):
		return 0
	var cnt := 0
	for ch in container.get_children():
		if not ch.is_queued_for_deletion():
			cnt += 1
	return cnt


func _create_battler_badge_row(is_player: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 4)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN if is_player else BoxContainer.ALIGNMENT_END

	var status_panel := PanelContainer.new()
	status_panel.visible = false
	status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var status_lbl := Label.new()
	_style_hud_label(status_lbl, 7, Color.WHITE)
	status_panel.add_child(status_lbl)

	var item_panel := PanelContainer.new()
	item_panel.visible = false
	item_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var item_lbl := Label.new()
	_style_hud_label(item_lbl, 7, Color(0.88, 0.92, 1.0))
	item_panel.add_child(item_lbl)

	row.add_child(status_panel)
	row.add_child(item_panel)

	if is_player:
		var trapped_panel := PanelContainer.new()
		trapped_panel.visible = false
		trapped_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var trap_accent := Color(0.96, 0.34, 0.42)
		trapped_panel.add_theme_stylebox_override("panel", _make_badge_style(trap_accent.darkened(0.72), trap_accent))

		var trapped_lbl := Label.new()
		trapped_lbl.text = "⛓ TRAPPED"
		_style_hud_label(trapped_lbl, 7, trap_accent.lightened(0.28))
		trapped_panel.add_child(trapped_lbl)

		row.add_child(trapped_panel)
		_player_trapped_badge = trapped_panel
		_player_trapped_label = trapped_lbl

	var perish_panel := PanelContainer.new()
	perish_panel.visible = false
	perish_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var perish_lbl := Label.new()
	_style_hud_label(perish_lbl, 7, Color.WHITE)
	perish_panel.add_child(perish_lbl)
	row.add_child(perish_panel)

	var protect_pill := _make_protect_pill()
	row.add_child(protect_pill)

	var taunt_pill := _make_taunt_pill()
	row.add_child(taunt_pill)

	var sub_panel := PanelContainer.new()
	sub_panel.visible = false
	sub_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sub_accent := Color(0.45, 0.94, 0.64)
	sub_panel.add_theme_stylebox_override("panel", _make_badge_style(sub_accent.darkened(0.72), sub_accent))
	var sub_lbl := Label.new()
	sub_lbl.text = "◎ SUB"
	_style_hud_label(sub_lbl, 7, sub_accent.lightened(0.22))
	sub_panel.add_child(sub_lbl)
	row.add_child(sub_panel)

	if is_player:
		_player_status_badge = status_panel
		_player_status_label = status_lbl
		_player_item_badge = item_panel
		_player_item_label = item_lbl
		_player_perish_pill = perish_panel
		_player_perish_label = perish_lbl
		_player_protect_pill = protect_pill
		_player_taunt_pill = taunt_pill
		_player_sub_pill = sub_panel
		_player_sub_label = sub_lbl
	else:
		_enemy_status_badge = status_panel
		_enemy_status_label = status_lbl
		_enemy_item_badge = item_panel
		_enemy_item_label = item_lbl
		_enemy_perish_pill = perish_panel
		_enemy_perish_label = perish_lbl
		_enemy_protect_pill = protect_pill
		_enemy_taunt_pill = taunt_pill
		_enemy_sub_pill = sub_panel
		_enemy_sub_label = sub_lbl

	return row


func _make_protect_pill() -> PanelContainer:
	var accent := Color(0.35, 0.94, 0.96)
	var pill := PanelContainer.new()
	pill.visible = false
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", _make_badge_style(accent.darkened(0.72), accent))

	var lbl := Label.new()
	lbl.text = "🛡 SHIELDED"
	_style_hud_label(lbl, 7, accent.lightened(0.25))
	pill.add_child(lbl)
	return pill


func _make_taunt_pill() -> PanelContainer:
	var accent := Color(1.0, 0.38, 0.42)
	var pill := PanelContainer.new()
	pill.visible = false
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", _make_badge_style(accent.darkened(0.72), accent))

	var lbl := Label.new()
	lbl.text = "💢 TAUNT"
	_style_hud_label(lbl, 7, accent.lightened(0.25))
	pill.add_child(lbl)
	return pill


func _create_stages_and_focus_row(is_player: bool) -> HBoxContainer:
	var wrapper := HBoxContainer.new()
	wrapper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrapper.add_theme_constant_override("separation", 4)
	wrapper.alignment = BoxContainer.ALIGNMENT_BEGIN if is_player else BoxContainer.ALIGNMENT_END

	var stages_box := _create_stage_pill_row(is_player)
	var focus_pill := _make_focus_energy_pill()

	if is_player:
		_player_stages_box = stages_box
		_player_focus_pill = focus_pill
		wrapper.add_child(stages_box)
		wrapper.add_child(focus_pill)
	else:
		_enemy_stages_box = stages_box
		_enemy_focus_pill = focus_pill
		wrapper.add_child(focus_pill)
		wrapper.add_child(stages_box)

	return wrapper


func _create_stage_pill_row(is_player: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 3)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN if is_player else BoxContainer.ALIGNMENT_END
	return row


func _make_focus_energy_pill() -> PanelContainer:
	var accent := Color(1.0, 0.76, 0.24)
	var pill := PanelContainer.new()
	pill.visible = false
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", _make_badge_style(accent.darkened(0.72), accent))

	var lbl := Label.new()
	lbl.text = "★ CRIT +2"
	_style_hud_label(lbl, 7, accent.lightened(0.25))
	pill.add_child(lbl)
	return pill


func _update_status_badge(is_player: bool, status_val: int) -> void:
	var panel := _player_status_badge if is_player else _enemy_status_badge
	var lbl := _player_status_label if is_player else _enemy_status_label
	if not is_instance_valid(panel) or not is_instance_valid(lbl):
		return

	var code := ""
	var accent := Color.WHITE
	match status_val:
		ArenaBattler.StatusCondition.BURN:
			code = "BRN"
			accent = Color(1.0, 0.42, 0.25)
		ArenaBattler.StatusCondition.POISON:
			code = "PSN"
			accent = Color(0.76, 0.40, 0.95)
		ArenaBattler.StatusCondition.BADLY_POISONED:
			code = "TOX"
			accent = Color(0.62, 0.22, 0.88)
		ArenaBattler.StatusCondition.PARALYSIS:
			code = "PAR"
			accent = Color(1.0, 0.86, 0.22)
		ArenaBattler.StatusCondition.SLEEP:
			code = "SLP"
			accent = Color(0.62, 0.72, 0.88)
		ArenaBattler.StatusCondition.FREEZE:
			code = "FRZ"
			accent = Color(0.42, 0.88, 1.0)
		_:
			panel.visible = false
			return

	panel.add_theme_stylebox_override("panel", _make_badge_style(accent.darkened(0.68), accent))
	lbl.text = code
	lbl.add_theme_color_override("font_color", accent.lightened(0.25))
	panel.visible = true


func _update_item_badge(is_player: bool, item_id: String) -> void:
	var panel := _player_item_badge if is_player else _enemy_item_badge
	var lbl := _player_item_label if is_player else _enemy_item_label
	if not is_instance_valid(panel) or not is_instance_valid(lbl):
		return

	var key := item_id.strip_edges().to_lower()
	if key == "":
		panel.visible = false
		return

	var glyph := str(ITEM_GLYPHS.get(key, "◆"))
	var display_name := key.replace("_", " ").to_upper()
	var accent := Color(0.72, 0.84, 1.0)

	panel.add_theme_stylebox_override("panel", _make_badge_style(Color(0.08, 0.10, 0.15, 0.90), accent))
	lbl.text = "%s %s" % [glyph, display_name]
	lbl.add_theme_color_override("font_color", Color(0.90, 0.94, 1.0))
	panel.visible = true


func _update_stage_pills(is_player: bool, stages: Dictionary) -> void:
	var container := _player_stages_box if is_player else _enemy_stages_box
	if not is_instance_valid(container):
		return

	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()

	var b := _player_battler if is_player else _enemy_battler
	var mods: Array[Dictionary] = []
	if is_instance_valid(b) and b.has_method("get_active_hud_stat_modifiers"):
		mods = b.get_active_hud_stat_modifiers()
	else:
		for key in ArenaBattler.STAT_STAGE_KEYS:
			var stg: int = int(stages.get(key, 0))
			if stg == 0:
				continue
			var is_pos := stg > 0
			mods.append({
				"kind": "stage",
				"stage": stg,
				"is_positive": is_pos,
				"label": "%s %s%d" % [str(STAGE_SHORT_LABELS.get(key, key.to_upper())), "+" if is_pos else "", stg],
			})

	for m in mods:
		var kind := str(m.get("kind", "stage"))
		if kind == "crit":
			continue # Focus Energy already renders its dedicated Focus pill beside the stages row
		var is_boost := bool(m.get("is_positive", true))
		var stg: int = int(m.get("stage", 0))
		var accent: Color
		if kind == "paradox":
			accent = Color(1.0, 0.78, 0.28)
		elif kind == "beast":
			accent = Color(0.88, 0.42, 1.0)
		elif kind == "timed_debuff":
			accent = Color(1.0, 0.56, 0.28)
		elif is_boost and stg >= 4:
			accent = Color(1.0, 0.86, 0.30)
		else:
			accent = Color(0.35, 0.92, 0.68) if is_boost else Color(0.96, 0.42, 0.40)

		var glyph := "◆" if (kind == "paradox" or kind == "beast") else ("▲" if is_boost else "▼")
		var label_text := "%s %s" % [glyph, str(m.get("label", ""))]

		var pill := PanelContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_theme_stylebox_override("panel", _make_badge_style(accent.darkened(0.72), accent))

		var lbl := Label.new()
		lbl.text = label_text
		_style_hud_label(lbl, 7, accent.lightened(0.25))
		pill.add_child(lbl)

		container.add_child(pill)


func _build_field_status_strip() -> void:
	_player_hazards_box = HBoxContainer.new()
	_enemy_hazards_box = HBoxContainer.new()
	for box in [_player_hazards_box, _enemy_hazards_box]:
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_theme_constant_override("separation", 2)
		_root.add_child(box)


func place_hazard_badges(player_side: bool, below_y: float) -> float:
	var box := _player_hazards_box if player_side else _enemy_hazards_box
	if not is_instance_valid(box) or box.get_child_count() == 0:
		return below_y
	# Let each side grow independently of the other side's stats and controls.
	var extent := box.get_combined_minimum_size()
	var x := 10.0 if player_side else 374.0 - extent.x
	var y := maxf(29.0, ceilf(below_y + 2.0))
	box.size = extent
	box.position = Vector2(x, ceilf(get_center_banner_clearance(Rect2(Vector2(x, y), extent))))
	return box.position.y + extent.y


func _make_weather_tray_style(border_col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#1A1B20")
	sb.border_color = border_col.lerp(Color("#8C6239"), 0.55)
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 2
	sb.set_corner_radius_all(3)
	sb.anti_aliasing = true
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sb.shadow_size = 2
	sb.shadow_offset = Vector2(0.0, 1.0)
	sb.content_margin_left = 6.5
	sb.content_margin_right = 6.5
	sb.content_margin_top = 1.5
	sb.content_margin_bottom = 1.5
	return sb


func set_trio_boss_layout_mode(_is_trio_1v3: bool) -> void:
	## Keeps the Carved-Bronze Center Medallion (x=159..225) & Field Tab dead-center at x=192
	## with symmetrical 3px clearance from Left Player Plate (x=3..156) & Right Boss Triad Plate (x=228..381)!
	if is_instance_valid(_medallion_center):
		_medallion_center.offset_left = 0.0
		_medallion_center.offset_right = 0.0
	if is_instance_valid(_field_effect_center):
		_field_effect_center.offset_left = 0.0
		_field_effect_center.offset_right = 0.0


func get_center_medallion_rect() -> Rect2:
	return _center_medallion.get_global_rect() if is_instance_valid(_center_medallion) else Rect2()


func get_active_weather_pill_rect() -> Rect2:
	if is_instance_valid(_weather_panel) and _weather_panel.visible:
		return _weather_panel.get_global_rect()
	if is_instance_valid(_ow_weather_panel) and _ow_weather_panel.visible:
		return _ow_weather_panel.get_global_rect()
	return Rect2()


func set_overworld_weather_badge(weather_id: String) -> void:
	_ow_weather_id = weather_id.strip_edges().to_lower()
	if not is_instance_valid(_ow_weather_panel) or not is_instance_valid(_ow_weather_label):
		return
	var title := "CLEAR"
	var accent := Color(0.95, 0.80, 0.42)
	var icon_key := "clear"
	match _ow_weather_id:
		"volcanic_ashfall":
			title = "ASHFALL"
			accent = Color(0.98, 0.56, 0.28)
			icon_key = "ashfall"
		"tropical_rain":
			title = "RAIN"
			accent = Color(0.42, 0.82, 1.0)
			icon_key = "rain"
		"amber_storm":
			title = "STORM"
			accent = Color(1.0, 0.82, 0.28)
			icon_key = "amber_storm"
		_:
			title = "CLEAR"
			accent = Color(0.95, 0.80, 0.42)
			icon_key = "clear"
	_ow_weather_label.text = title
	_ow_weather_label.add_theme_color_override("font_color", accent.lightened(0.22))
	_ow_weather_panel.add_theme_stylebox_override("panel", _make_weather_tray_style(Color(accent.r, accent.g, accent.b, 0.62)))
	if is_instance_valid(_ow_weather_icon_rect):
		_ow_weather_icon_rect.texture = get_weather_mini_icon(icon_key)
	_ow_weather_panel.visible = (GameState.active_weather == GameState.Weather.NONE)


func _on_weather_changed(new_weather: int, duration: float) -> void:
	_weather_time_left = maxf(0.0, duration)

	if new_weather == GameState.Weather.NONE:
		_weather_panel.visible = false
		if is_instance_valid(_ow_weather_panel):
			_ow_weather_panel.visible = true
		return

	if is_instance_valid(_ow_weather_panel):
		_ow_weather_panel.visible = false
	var accent := Color(0.85, 0.85, 0.90)
	var icon_key := "clear"
	match new_weather:
		GameState.Weather.SUN:
			accent = Color(1.0, 0.72, 0.24)
			icon_key = "sun"
		GameState.Weather.RAIN:
			accent = Color(0.38, 0.78, 1.0)
			icon_key = "rain"
		GameState.Weather.SANDSTORM:
			accent = Color(0.88, 0.74, 0.44)
			icon_key = "sand"
		GameState.Weather.SNOW:
			accent = Color(0.74, 0.94, 1.0)
			icon_key = "snow"

	if is_instance_valid(_weather_icon_rect):
		_weather_icon_rect.texture = get_weather_mini_icon(icon_key)
	_weather_panel.add_theme_stylebox_override("panel", _make_weather_tray_style(Color(accent.r, accent.g, accent.b, 0.78)))
	_weather_label.add_theme_color_override("font_color", accent.lightened(0.20))
	_update_weather_label_text(new_weather)
	_weather_panel.visible = true


func _update_weather_label_text(weather: int) -> void:
	var title := ""
	match weather:
		GameState.Weather.SUN:
			title = "SUN"
		GameState.Weather.RAIN:
			title = "RAIN"
		GameState.Weather.SANDSTORM:
			title = "SAND"
		GameState.Weather.SNOW:
			title = "SNOW"
		_:
			return

	if turn_based_mode_active:
		_weather_label.text = ("%s (%dT)" % [title, _tb_weather_turns]) if _tb_weather_turns > 0 else title
	elif _weather_time_left > 0.1 and _weather_time_left < 900.0:
		_weather_label.text = "%s (%ds)" % [title, int(ceil(_weather_time_left))]
	else:
		_weather_label.text = title


func _on_terrain_changed(new_terrain: int, duration: float) -> void:
	_terrain_time_left = maxf(0.0, duration)

	if new_terrain == GameState.Terrain.NONE:
		_terrain_panel.visible = false
		return

	var accent := Color(0.85, 0.85, 0.90)
	match new_terrain:
		GameState.Terrain.ELECTRIC:
			accent = Color(1.0, 0.92, 0.30)
		GameState.Terrain.GRASSY:
			accent = Color(0.45, 0.95, 0.50)
		GameState.Terrain.PSYCHIC:
			accent = Color(0.95, 0.45, 0.85)
		GameState.Terrain.MISTY:
			accent = Color(0.98, 0.72, 0.90)

	_terrain_panel.add_theme_stylebox_override("panel", _make_weather_tray_style(accent))
	_terrain_label.add_theme_color_override("font_color", accent.lightened(0.18))
	_update_terrain_label_text(new_terrain)
	_terrain_panel.visible = true


func _update_terrain_label_text(terrain: int) -> void:
	var title := ""
	match terrain:
		GameState.Terrain.ELECTRIC:
			title = "⚡ ELECTRIC"
		GameState.Terrain.GRASSY:
			title = "✿ GRASSY"
		GameState.Terrain.PSYCHIC:
			title = "✦ PSYCHIC"
		GameState.Terrain.MISTY:
			title = "☁ MISTY"
		_:
			return

	if turn_based_mode_active:
		_terrain_label.text = ("%s (%dT)" % [title, _tb_terrain_turns]) if _tb_terrain_turns > 0 else title
	elif _terrain_time_left > 0.1:
		_terrain_label.text = "%s (%ds)" % [title, int(ceil(_terrain_time_left))]
	else:
		_terrain_label.text = title


func _on_hazards_changed(side: String, hazards: Dictionary) -> void:
	var container := _player_hazards_box if side == "player" else _enemy_hazards_box
	if not is_instance_valid(container):
		return

	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()

	if bool(hazards.get("stealth_rock", false)):
		container.add_child(_make_hazard_badge("◆ SR", Color(0.88, 0.72, 0.42)))

	var spikes := int(hazards.get("spikes", 0))
	if spikes > 0:
		container.add_child(_make_hazard_badge("▲ SPK x%d" % spikes, Color(0.80, 0.82, 0.88)))

	var toxic := int(hazards.get("toxic_spikes", 0))
	if toxic > 0:
		container.add_child(_make_hazard_badge("☣ TSP x%d" % toxic, Color(0.78, 0.42, 0.96)))

	if bool(hazards.get("sticky_web", false)):
		container.add_child(_make_hazard_badge("🕸 WEB", Color(0.78, 0.96, 0.54)))
	place_hazard_badges(side == "player", 27.0)


func _make_hazard_badge(text: String, accent: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _make_badge_style(Color(0.08, 0.10, 0.15, 0.90), accent))

	var lbl := Label.new()
	lbl.text = text
	_style_hud_label(lbl, 5, accent)
	panel.add_child(lbl)
	return panel


func _draw_weather_pill_rivets(ctrl: Control) -> void:
	if not is_instance_valid(ctrl):
		return
	var s := ctrl.size
	if s.x < 12.0 or s.y < 6.0:
		return
	var rcol := Color("#F4A236")
	rcol.a = 0.80
	ctrl.draw_rect(Rect2(2.0, 2.0, 1.1, 1.1), rcol)
	ctrl.draw_rect(Rect2(s.x - 3.1, 2.0, 1.1, 1.1), rcol)
	ctrl.draw_rect(Rect2(2.0, s.y - 3.5, 1.1, 1.1), Color("#B8894F"))
	ctrl.draw_rect(Rect2(s.x - 3.1, s.y - 3.5, 1.1, 1.1), Color("#B8894F"))


func _draw_center_medallion_trim(ctrl: Control) -> void:
	## Draws the sculpted Carved-Bronze Circular Crest framing the match mode/timer ("03:59" / "2v2 03:59")
	## with prominent double bronze ring, radial notches, amber apex jewel, and crisp socket bridge
	## directly into the wide bronze weather pill underneath!
	if not is_instance_valid(ctrl):
		return
	var s := ctrl.size
	if s.x < 16.0 or s.y < 16.0:
		return
	var cx := s.x * 0.5
	var cy := 11.4
	var r := 11.4
	var is_sd := _medallion_sd_active
	var pulse := (0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.010)) if is_sd else 0.0
	var fill_c := Color(0.24 + pulse * 0.12, 0.06, 0.07, 0.97) if is_sd else Color("#1A1B20")
	var outer_bd := Color(1.0, 0.34 + pulse * 0.24, 0.24, 0.98) if is_sd else Color("#8C6239")
	var inner_bd := Color(1.0, 0.72, 0.34, 0.88) if is_sd else Color("#C8944A")
	var rivet_c := Color("#FFE28A") if is_sd else Color("#F4A236")
	var is_multi_txt := is_instance_valid(_timer_label) and (_timer_label.text.contains("2v2") or _timer_label.text.contains("1v3"))

	# 1. Grounded drop shadow under circular crest & timer wing-scroll
	var pill_w := minf(s.x - 4.0, 56.0 if is_multi_txt else 39.0)
	var pill_rect := Rect2(cx - pill_w * 0.5, cy - 5.2, pill_w, 10.4)
	ctrl.draw_circle(Vector2(cx, cy + 1.3), r + 1.2, Color(0.0, 0.0, 0.0, 0.52))
	var sh_sb := StyleBoxFlat.new()
	sh_sb.bg_color = Color(0.0, 0.0, 0.0, 0.44)
	sh_sb.set_corner_radius_all(4)
	sh_sb.draw(ctrl.get_canvas_item(), Rect2(pill_rect.position + Vector2(0.0, 1.2), pill_rect.size))

	# 2. Central Carved-Bronze Circular Crest Ring (clearly visible circular bronze medallion top & bottom!)
	ctrl.draw_circle(Vector2(cx, cy), r + 0.6, Color("#0E0F13"))
	ctrl.draw_circle(Vector2(cx, cy), r - 0.2, fill_c)
	ctrl.draw_arc(Vector2(cx, cy), r, 0.0, TAU, 40, outer_bd, 1.65, true)
	ctrl.draw_arc(Vector2(cx, cy), r - 1.7, 0.0, TAU, 36, Color(inner_bd.r, inner_bd.g, inner_bd.b, 0.66), 0.85, true)
	# Subtle radial carved notches along upper & lower circular bronze crown
	for ang_deg in [-135.0, -90.0, -45.0, 45.0, 90.0, 135.0]:
		var rad := deg_to_rad(ang_deg)
		var p_in := Vector2(cx, cy) + Vector2(cos(rad), sin(rad)) * (r - 2.4)
		var p_out := Vector2(cx, cy) + Vector2(cos(rad), sin(rad)) * (r + 0.1)
		ctrl.draw_line(p_in, p_out, rivet_c, 0.9)

	# 3. Seamless Horizontal Beveled Bronze Timer Scroll fused across the circular crest equator
	var scroll_sb := StyleBoxFlat.new()
	scroll_sb.bg_color = fill_c
	scroll_sb.border_color = outer_bd
	scroll_sb.border_width_left = 1
	scroll_sb.border_width_right = 1
	scroll_sb.border_width_top = 1
	scroll_sb.border_width_bottom = 2
	scroll_sb.set_corner_radius_all(4)
	scroll_sb.anti_aliasing = true
	scroll_sb.draw(ctrl.get_canvas_item(), pill_rect)
	ctrl.draw_line(Vector2(pill_rect.position.x + 3.5, pill_rect.position.y + 1.2), Vector2(pill_rect.end.x - 3.5, pill_rect.position.y + 1.2), Color(1.0, 0.92, 0.70, 0.28), 0.85)

	# 4. Sculpted Bronze Crown Studs (faceted 12 o'clock amber crest gem + ornate wing brackets & scroll rivets!)
	ctrl.draw_circle(Vector2(cx, cy - r + 0.4), 1.65, Color("#5E3410"))
	ctrl.draw_circle(Vector2(cx, cy - r + 0.4), 1.25, rivet_c)
	ctrl.draw_rect(Rect2(cx - 0.45, cy - r - 0.1, 0.9, 0.9), Color("#FFF8D4"))
	# Decorative side wing filigree notches flanking timer scroll
	ctrl.draw_line(Vector2(pill_rect.position.x - 2.6, cy), Vector2(pill_rect.position.x, cy), outer_bd, 1.2)
	ctrl.draw_line(Vector2(pill_rect.end.x, cy), Vector2(pill_rect.end.x + 2.6, cy), outer_bd, 1.2)
	ctrl.draw_rect(Rect2(pill_rect.position.x - 3.0, cy - 0.7, 1.4, 1.4), rivet_c)
	ctrl.draw_rect(Rect2(pill_rect.end.x + 1.6, cy - 0.7, 1.4, 1.4), rivet_c)
	# Inner scroll rivets
	ctrl.draw_rect(Rect2(pill_rect.position.x + 2.0, cy - 0.8, 1.5, 1.5), rivet_c)
	ctrl.draw_rect(Rect2(pill_rect.end.x - 3.5, cy - 0.8, 1.5, 1.5), rivet_c)
	# Vertical bronze bridge strut connecting circular crest neatly into the wide weather pill underneath
	ctrl.draw_rect(Rect2(cx - 4.4, cy + 5.2, 8.8, 4.2), Color("#8C6239"))
	ctrl.draw_rect(Rect2(cx - 2.8, cy + 5.4, 5.6, 3.8), Color("#1A1B20"))
	ctrl.draw_rect(Rect2(cx - 0.7, cy + 6.4, 1.4, 1.4), rivet_c)


func _draw_bottom_dock_trim(ctrl: Control) -> void:
	## Ornate carved-bronze outer filigree L-brackets, specular top bevel highlight, and faceted amber corner rivets!
	if not is_instance_valid(ctrl):
		return
	var s := ctrl.size
	if s.x < 16.0 or s.y < 10.0:
		return
	var hi_line := Color(1.0, 0.92, 0.68, 0.24)
	var lo_line := Color(0.02, 0.02, 0.04, 0.56)
	var br_col := Color("#D8A656")
	var gem_hi := Color("#FFF4C2")
	var gem_mid := Color("#F4A236")
	# Top metallic specular rail & bottom groove shadow
	ctrl.draw_line(Vector2(7.0, 2.0), Vector2(s.x - 7.0, 2.0), hi_line, 0.9)
	ctrl.draw_line(Vector2(7.0, s.y - 2.2), Vector2(s.x - 7.0, s.y - 2.2), lo_line, 0.9)
	# Four ornate corner bronze filigree L-brackets
	var bl := 6.0
	ctrl.draw_line(Vector2(2.0, 2.0), Vector2(2.0 + bl, 2.0), br_col, 1.0)
	ctrl.draw_line(Vector2(2.0, 2.0), Vector2(2.0, 2.0 + bl), br_col, 1.0)
	ctrl.draw_line(Vector2(s.x - 2.0, 2.0), Vector2(s.x - 2.0 - bl, 2.0), br_col, 1.0)
	ctrl.draw_line(Vector2(s.x - 2.0, 2.0), Vector2(s.x - 2.0, 2.0 + bl), br_col, 1.0)
	ctrl.draw_line(Vector2(2.0, s.y - 2.0), Vector2(2.0 + bl, s.y - 2.0), br_col, 1.0)
	ctrl.draw_line(Vector2(2.0, s.y - 2.0), Vector2(2.0, s.y - 2.0 - bl), br_col, 1.0)
	ctrl.draw_line(Vector2(s.x - 2.0, s.y - 2.0), Vector2(s.x - 2.0 - bl, s.y - 2.0), br_col, 1.0)
	ctrl.draw_line(Vector2(s.x - 2.0, s.y - 2.0), Vector2(s.x - 2.0, s.y - 2.0 - bl), br_col, 1.0)
	# Faceted amber corner studs
	for pt: Vector2 in [
		Vector2(2.2, 2.2),
		Vector2(s.x - 4.0, 2.2),
		Vector2(2.2, s.y - 4.0),
		Vector2(s.x - 4.0, s.y - 4.0),
	]:
		ctrl.draw_rect(Rect2(pt, Vector2(1.8, 1.8)), gem_mid)
		ctrl.draw_rect(Rect2(pt, Vector2(0.9, 0.9)), gem_hi)


func _draw_move_card_detail(ctrl: Control, btn: Button, type_col: Color) -> void:
	## Handcrafted 3D beveled keycap shading, recessed bottom-right icon socket, Super-Effective metallic shimmer sweep,
	## and queued/cooldown mechanical polish inside every Move Card!
	if not is_instance_valid(ctrl) or not is_instance_valid(btn):
		return
	var s := ctrl.size
	if s.x < 20.0 or s.y < 16.0:
		return
	# 1. Subtle 3D keycap top inner specular sheen & lower carved shadow groove
	ctrl.draw_line(Vector2(5.2, 1.6), Vector2(s.x - 2.4, 1.6), Color(1.0, 0.94, 0.78, 0.16), 0.8)
	ctrl.draw_line(Vector2(5.2, s.y - 1.8), Vector2(s.x - 2.4, s.y - 1.8), Color(0.01, 0.01, 0.03, 0.45), 0.9)
	# 2. Subtle carved diagonal masonry micro-ribs along upper-right background
	for ri in range(3):
		var rx := s.x - 12.0 + float(ri) * 3.5
		ctrl.draw_line(Vector2(rx, 8.6), Vector2(rx + 4.5, 19.6), Color(type_col.r, type_col.g, type_col.b, 0.055), 0.8)
	# 3. Recessed obsidian mini-socket cleanly framing the bottom-right Category + Type icon pair!
	var sock := Rect2(s.x - 16.2, s.y - 9.6, 14.4, 7.2)
	ctrl.draw_rect(sock, Color(0.04, 0.045, 0.068, 0.74), true)
	ctrl.draw_rect(sock, Color(type_col.r, type_col.g, type_col.b, 0.36).lerp(Color("#8C6239"), 0.45), false, 0.7)
	# 4. Crisp corner micro-dots on right edge matching forged bronze motif
	var dot_c := Color(0.86, 0.68, 0.36, 0.48)
	ctrl.draw_rect(Rect2(s.x - 2.6, s.y - 2.6, 1.0, 1.0), dot_c)
	# 5. Live subtle amber-gold diagonal glint sweep on ready Super-Effective moves!
	var is_se := bool(btn.get_meta("card_is_se", false))
	var is_cd := bool(btn.get_meta("card_on_cd", false))
	var is_queued := bool(btn.get_meta("card_is_queued", false))
	if is_se and not is_cd and not btn.disabled:
		var t_cyc := fmod(_sd_pulse_t * 0.55, 2.4)
		if t_cyc < 0.85:
			var prog := t_cyc / 0.85
			var gx := lerpf(-8.0, s.x + 8.0, prog)
			var pts := PackedVector2Array([
				Vector2(clampf(gx, 5.0, s.x - 2.0), 2.0),
				Vector2(clampf(gx + 5.0, 5.0, s.x - 2.0), 2.0),
				Vector2(clampf(gx - 2.0, 5.0, s.x - 2.0), s.y - 2.0),
				Vector2(clampf(gx - 7.0, 5.0, s.x - 2.0), s.y - 2.0),
			])
			ctrl.draw_colored_polygon(pts, Color(1.0, 0.90, 0.52, 0.14))
	# 6. Queued (auto-approaching) animated amber border pulse!
	if is_queued:
		var qp := 0.45 + 0.55 * sin(_sd_pulse_t * 10.0)
		ctrl.draw_rect(Rect2(1.4, 1.4, s.x - 2.8, s.y - 2.8), Color(1.0, 0.86, 0.38, 0.38 + 0.38 * qp), false, 1.0)
	# 7. Subtle mechanical diagonal hatch lines across active Cooldown curtain!
	if is_cd:
		var cd_r := clampf(float(btn.get_meta("card_cd_ratio", 0.0)), 0.0, 1.0)
		if cd_r > 0.04:
			var top_y := lerpf(s.y - 2.0, 2.0, cd_r)
			var hx := 5.0
			while hx < s.x + 16.0:
				var y0 := maxf(top_y, 2.0)
				var y1 := minf(s.y - 2.0, y0 + 18.0)
				ctrl.draw_line(
					Vector2(clampf(hx, 2.0, s.x - 2.0), y0),
					Vector2(clampf(hx - (y1 - y0) * 0.55, 2.0, s.x - 2.0), y1),
					Color(1.0, 0.86, 0.54, 0.07),
					0.8
				)
				hx += 5.5


func _make_carved_basalt_style(bg: Color, border: Color, radius: int = 4, pad_x: int = 5, pad_y: int = 2) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.anti_aliasing = true
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 2
	style.set_corner_radius_all(radius)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
	style.shadow_size = 3
	style.shadow_offset = Vector2(0.0, 1.2)
	style.content_margin_left = pad_x
	style.content_margin_right = pad_x
	style.content_margin_top = pad_y
	style.content_margin_bottom = pad_y
	return style


static func get_element_mini_icon(elem: String) -> ImageTexture:
	## Crisp 6x6 pixel-art elemental type glyph (TEXTURE_FILTER_NEAREST) for bottom move cards.
	var key := elem.strip_edges().to_lower()
	if _elem_icon_cache.has(key):
		return _elem_icon_cache[key] as ImageTexture
	var img := Image.create(6, 6, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hi := Color(1.0, 0.96, 0.86, 1.0)
	var mid := Color(0.86, 0.88, 0.94, 1.0)
	var dark := Color(0.28, 0.30, 0.38, 1.0)
	var pts_hi: Array[Vector2i] = []
	var pts_mid: Array[Vector2i] = []
	var pts_dk: Array[Vector2i] = []
	match key:
		"fire":
			hi = Color(1.0, 0.92, 0.44); mid = Color(1.0, 0.44, 0.16); dark = Color(0.66, 0.16, 0.08)
			pts_dk = [Vector2i(1, 3), Vector2i(1, 4), Vector2i(4, 3), Vector2i(4, 4), Vector2i(2, 5), Vector2i(3, 5)]
			pts_mid = [Vector2i(3, 0), Vector2i(2, 1), Vector2i(3, 1), Vector2i(1, 2), Vector2i(2, 2), Vector2i(4, 2), Vector2i(2, 3), Vector2i(3, 3)]
			pts_hi = [Vector2i(2, 4), Vector2i(3, 4), Vector2i(3, 2)]
		"water":
			hi = Color(0.76, 0.96, 1.0); mid = Color(0.24, 0.68, 0.98); dark = Color(0.10, 0.36, 0.72)
			pts_dk = [Vector2i(1, 4), Vector2i(2, 5), Vector2i(3, 5), Vector2i(4, 4), Vector2i(4, 3)]
			pts_mid = [Vector2i(2, 0), Vector2i(3, 0), Vector2i(2, 1), Vector2i(3, 1), Vector2i(1, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(1, 3), Vector2i(3, 3), Vector2i(3, 4)]
			pts_hi = [Vector2i(2, 2), Vector2i(2, 3), Vector2i(2, 4)]
		"grass":
			hi = Color(0.74, 1.0, 0.54); mid = Color(0.26, 0.80, 0.36); dark = Color(0.12, 0.46, 0.20)
			pts_dk = [Vector2i(0, 5), Vector2i(1, 4), Vector2i(2, 4), Vector2i(3, 4), Vector2i(4, 3)]
			pts_mid = [Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1), Vector2i(1, 2), Vector2i(4, 2), Vector2i(1, 3), Vector2i(3, 3), Vector2i(5, 0), Vector2i(4, 0)]
			pts_hi = [Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3)]
		"electric":
			hi = Color(1.0, 0.99, 0.72); mid = Color(1.0, 0.82, 0.16); dark = Color(0.74, 0.46, 0.06)
			pts_dk = [Vector2i(4, 0), Vector2i(3, 1), Vector2i(4, 3), Vector2i(2, 5)]
			pts_mid = [Vector2i(3, 0), Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(3, 3), Vector2i(2, 4), Vector2i(1, 5)]
			pts_hi = [Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3)]
		"dragon":
			hi = Color(0.84, 0.78, 1.0); mid = Color(0.50, 0.40, 0.96); dark = Color(0.26, 0.18, 0.62)
			pts_dk = [Vector2i(1, 1), Vector2i(4, 1), Vector2i(0, 3), Vector2i(5, 3), Vector2i(2, 5), Vector2i(3, 5)]
			pts_mid = [Vector2i(0, 0), Vector2i(5, 0), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(1, 3), Vector2i(4, 3), Vector2i(2, 4), Vector2i(3, 4)]
			pts_hi = [Vector2i(2, 3), Vector2i(3, 3), Vector2i(2, 1), Vector2i(3, 1)]
		"ground":
			hi = Color(0.98, 0.84, 0.54); mid = Color(0.82, 0.62, 0.30); dark = Color(0.46, 0.30, 0.12)
			pts_dk = [Vector2i(0, 5), Vector2i(1, 5), Vector2i(2, 5), Vector2i(3, 5), Vector2i(4, 5), Vector2i(5, 5)]
			pts_mid = [Vector2i(1, 2), Vector2i(2, 2), Vector2i(4, 2), Vector2i(0, 3), Vector2i(1, 3), Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3), Vector2i(0, 4), Vector2i(2, 4), Vector2i(3, 4), Vector2i(5, 4)]
			pts_hi = [Vector2i(2, 1), Vector2i(3, 1), Vector2i(3, 2)]
		"rock":
			hi = Color(0.94, 0.86, 0.68); mid = Color(0.72, 0.60, 0.38); dark = Color(0.38, 0.30, 0.18)
			pts_dk = [Vector2i(1, 5), Vector2i(2, 5), Vector2i(3, 5), Vector2i(4, 5), Vector2i(5, 3), Vector2i(5, 4)]
			pts_mid = [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(0, 2), Vector2i(4, 2), Vector2i(0, 3), Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3), Vector2i(0, 4), Vector2i(1, 4), Vector2i(3, 4), Vector2i(4, 4)]
			pts_hi = [Vector2i(2, 2), Vector2i(3, 2), Vector2i(1, 2), Vector2i(1, 3)]
		"steel":
			hi = Color(0.92, 0.96, 1.0); mid = Color(0.62, 0.72, 0.84); dark = Color(0.30, 0.38, 0.48)
			pts_dk = [Vector2i(2, 5), Vector2i(3, 5), Vector2i(5, 2), Vector2i(5, 3), Vector2i(4, 4)]
			pts_mid = [Vector2i(2, 0), Vector2i(3, 0), Vector2i(1, 1), Vector2i(4, 1), Vector2i(0, 2), Vector2i(0, 3), Vector2i(1, 4), Vector2i(4, 2), Vector2i(4, 3)]
			pts_hi = [Vector2i(2, 1), Vector2i(3, 1), Vector2i(1, 2), Vector2i(2, 2)]
		"ice":
			hi = Color(0.92, 1.0, 1.0); mid = Color(0.46, 0.88, 0.98); dark = Color(0.18, 0.56, 0.76)
			pts_dk = [Vector2i(0, 0), Vector2i(5, 0), Vector2i(0, 5), Vector2i(5, 5)]
			pts_mid = [Vector2i(2, 0), Vector2i(3, 0), Vector2i(0, 2), Vector2i(5, 2), Vector2i(0, 3), Vector2i(5, 3), Vector2i(2, 5), Vector2i(3, 5), Vector2i(1, 1), Vector2i(4, 1), Vector2i(1, 4), Vector2i(4, 4)]
			pts_hi = [Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3), Vector2i(3, 3)]
		"fighting":
			hi = Color(1.0, 0.74, 0.62); mid = Color(0.88, 0.30, 0.24); dark = Color(0.52, 0.14, 0.12)
			pts_dk = [Vector2i(1, 5), Vector2i(2, 5), Vector2i(3, 5), Vector2i(4, 5)]
			pts_mid = [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1), Vector2i(1, 2), Vector2i(4, 2), Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3), Vector2i(1, 4), Vector2i(2, 4), Vector2i(3, 4), Vector2i(4, 4)]
			pts_hi = [Vector2i(2, 2), Vector2i(3, 2)]
		"poison":
			hi = Color(0.94, 0.72, 1.0); mid = Color(0.72, 0.32, 0.88); dark = Color(0.40, 0.14, 0.56)
			pts_dk = [Vector2i(1, 5), Vector2i(2, 5), Vector2i(3, 5), Vector2i(4, 5)]
			pts_mid = [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1), Vector2i(0, 2), Vector2i(5, 2), Vector2i(0, 3), Vector2i(2, 3), Vector2i(3, 3), Vector2i(5, 3), Vector2i(1, 4), Vector2i(2, 4), Vector2i(3, 4), Vector2i(4, 4)]
			pts_hi = [Vector2i(1, 2), Vector2i(4, 2)]
		"flying":
			hi = Color(0.90, 0.96, 1.0); mid = Color(0.54, 0.74, 0.98); dark = Color(0.28, 0.44, 0.74)
			pts_dk = [Vector2i(1, 4), Vector2i(2, 4), Vector2i(3, 4), Vector2i(0, 5)]
			pts_mid = [Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0), Vector2i(2, 1), Vector2i(4, 1), Vector2i(1, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(0, 3), Vector2i(2, 3), Vector2i(3, 3)]
			pts_hi = [Vector2i(3, 1), Vector2i(2, 2), Vector2i(1, 3)]
		"bug":
			hi = Color(0.90, 1.0, 0.56); mid = Color(0.64, 0.80, 0.24); dark = Color(0.34, 0.46, 0.12)
			pts_dk = [Vector2i(1, 0), Vector2i(4, 0), Vector2i(0, 2), Vector2i(5, 2), Vector2i(0, 4), Vector2i(5, 4)]
			pts_mid = [Vector2i(2, 1), Vector2i(3, 1), Vector2i(1, 2), Vector2i(4, 2), Vector2i(1, 3), Vector2i(4, 3), Vector2i(2, 4), Vector2i(3, 4), Vector2i(2, 5), Vector2i(3, 5)]
			pts_hi = [Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3), Vector2i(3, 3)]
		"psychic":
			hi = Color(1.0, 0.82, 0.92); mid = Color(0.96, 0.38, 0.64); dark = Color(0.58, 0.16, 0.36)
			pts_dk = [Vector2i(0, 2), Vector2i(0, 3), Vector2i(5, 2), Vector2i(5, 3)]
			pts_mid = [Vector2i(2, 1), Vector2i(3, 1), Vector2i(1, 2), Vector2i(4, 2), Vector2i(1, 3), Vector2i(4, 3), Vector2i(2, 4), Vector2i(3, 4)]
			pts_hi = [Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3), Vector2i(3, 3)]
		"ghost":
			hi = Color(0.84, 0.78, 1.0); mid = Color(0.54, 0.42, 0.80); dark = Color(0.28, 0.20, 0.48)
			pts_dk = [Vector2i(1, 5), Vector2i(3, 5), Vector2i(5, 5)]
			pts_mid = [Vector2i(2, 0), Vector2i(3, 0), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1), Vector2i(1, 2), Vector2i(4, 2), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3), Vector2i(1, 4), Vector2i(2, 4), Vector2i(4, 4)]
			pts_hi = [Vector2i(2, 2), Vector2i(3, 2)]
		"dark":
			hi = Color(0.86, 0.82, 0.96); mid = Color(0.48, 0.42, 0.58); dark = Color(0.22, 0.18, 0.30)
			pts_dk = [Vector2i(2, 5), Vector2i(3, 5), Vector2i(4, 4)]
			pts_mid = [Vector2i(2, 0), Vector2i(3, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 3), Vector2i(1, 4), Vector2i(2, 4), Vector2i(3, 4)]
			pts_hi = [Vector2i(2, 1), Vector2i(2, 2), Vector2i(2, 3)]
		"fairy":
			hi = Color(1.0, 0.92, 0.98); mid = Color(0.96, 0.56, 0.78); dark = Color(0.64, 0.28, 0.48)
			pts_dk = [Vector2i(1, 1), Vector2i(4, 1), Vector2i(1, 4), Vector2i(4, 4)]
			pts_mid = [Vector2i(2, 0), Vector2i(3, 0), Vector2i(0, 2), Vector2i(0, 3), Vector2i(5, 2), Vector2i(5, 3), Vector2i(2, 5), Vector2i(3, 5)]
			pts_hi = [Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3), Vector2i(3, 3)]
		_:
			hi = Color(0.96, 0.96, 0.98); mid = Color(0.70, 0.74, 0.82); dark = Color(0.36, 0.40, 0.48)
			pts_dk = [Vector2i(2, 0), Vector2i(3, 0), Vector2i(0, 2), Vector2i(5, 2), Vector2i(0, 3), Vector2i(5, 3), Vector2i(2, 5), Vector2i(3, 5)]
			pts_mid = [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1), Vector2i(1, 2), Vector2i(4, 2), Vector2i(1, 3), Vector2i(4, 3), Vector2i(1, 4), Vector2i(2, 4), Vector2i(3, 4), Vector2i(4, 4)]
			pts_hi = [Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3), Vector2i(3, 3)]
	for p in pts_dk:
		img.set_pixel(p.x, p.y, dark)
	for p in pts_mid:
		img.set_pixel(p.x, p.y, mid)
	for p in pts_hi:
		img.set_pixel(p.x, p.y, hi)
	var tex := ImageTexture.create_from_image(img)
	_elem_icon_cache[key] = tex
	return tex


static func get_category_mini_icon(cat: int) -> ImageTexture:
	## Crisp 6x6 pixel-art Move Category icon (Physical burst / Special rings / Status shield-diamond).
	if _cat_icon_cache.has(cat):
		return _cat_icon_cache[cat] as ImageTexture
	var img := Image.create(6, 6, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	if cat == MoveVFXData.Category.PHYSICAL:
		# Orange/gold spiky impact starburst
		var rim := Color(0.96, 0.34, 0.14, 1.0)
		var core := Color(1.0, 0.88, 0.34, 1.0)
		for p in [Vector2i(0, 0), Vector2i(5, 0), Vector2i(0, 5), Vector2i(5, 5), Vector2i(2, 0), Vector2i(3, 0), Vector2i(0, 2), Vector2i(5, 2), Vector2i(0, 3), Vector2i(5, 3), Vector2i(2, 5), Vector2i(3, 5), Vector2i(1, 1), Vector2i(4, 1), Vector2i(1, 4), Vector2i(4, 4)]:
			img.set_pixel(p.x, p.y, rim)
		for p in [Vector2i(2, 1), Vector2i(3, 1), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3), Vector2i(2, 4), Vector2i(3, 4)]:
			img.set_pixel(p.x, p.y, core)
	elif cat == MoveVFXData.Category.SPECIAL:
		# Indigo-cyan concentric energy rings
		var outer := Color(0.32, 0.62, 0.98, 1.0)
		var inner := Color(0.76, 0.96, 1.0, 1.0)
		for p in [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0), Vector2i(0, 1), Vector2i(5, 1), Vector2i(0, 2), Vector2i(5, 2), Vector2i(0, 3), Vector2i(5, 3), Vector2i(0, 4), Vector2i(5, 4), Vector2i(1, 5), Vector2i(2, 5), Vector2i(3, 5), Vector2i(4, 5)]:
			img.set_pixel(p.x, p.y, outer)
		for p in [Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3), Vector2i(3, 3)]:
			img.set_pixel(p.x, p.y, inner)
	else:
		# STATUS: Silver-teal carved shield-diamond
		var rim := Color(0.46, 0.84, 0.78, 1.0)
		var hi := Color(0.90, 0.98, 0.96, 1.0)
		for p in [Vector2i(2, 0), Vector2i(3, 0), Vector2i(1, 1), Vector2i(4, 1), Vector2i(0, 2), Vector2i(5, 2), Vector2i(0, 3), Vector2i(5, 3), Vector2i(1, 4), Vector2i(4, 4), Vector2i(2, 5), Vector2i(3, 5)]:
			img.set_pixel(p.x, p.y, rim)
		for p in [Vector2i(2, 1), Vector2i(3, 1), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3), Vector2i(3, 3)]:
			img.set_pixel(p.x, p.y, hi)
	var tex := ImageTexture.create_from_image(img)
	_cat_icon_cache[cat] = tex
	return tex


static func get_weather_mini_icon(weather_key: String) -> ImageTexture:
	## Crisp 7x7 pixel-art weather emblem for the Unified Center Medallion.
	var key := weather_key.strip_edges().to_lower()
	if _weather_icon_cache.has(key):
		return _weather_icon_cache[key] as ImageTexture
	var img := Image.create(7, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	match key:
		"rain":
			var c1 := Color(0.40, 0.82, 1.0, 1.0)
			var c2 := Color(0.80, 0.96, 1.0, 1.0)
			for p in [Vector2i(2, 1), Vector2i(1, 2), Vector2i(1, 3), Vector2i(5, 1), Vector2i(4, 2), Vector2i(4, 3), Vector2i(3, 4), Vector2i(2, 5), Vector2i(2, 6)]:
				img.set_pixel(p.x, p.y, c1)
			for p in [Vector2i(2, 2), Vector2i(5, 2), Vector2i(3, 5)]:
				img.set_pixel(p.x, p.y, c2)
		"ashfall":
			var ash := Color(0.98, 0.46, 0.20, 1.0)
			var hot := Color(1.0, 0.86, 0.44, 1.0)
			for p in [Vector2i(1, 1), Vector2i(4, 1), Vector2i(2, 3), Vector2i(5, 3), Vector2i(1, 5), Vector2i(4, 5), Vector2i(3, 2)]:
				img.set_pixel(p.x, p.y, ash)
			for p in [Vector2i(2, 2), Vector2i(5, 2), Vector2i(3, 4)]:
				img.set_pixel(p.x, p.y, hot)
		"amber_storm":
			var gold := Color(1.0, 0.78, 0.22, 1.0)
			var hi := Color(1.0, 0.98, 0.74, 1.0)
			for p in [Vector2i(4, 0), Vector2i(3, 1), Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(3, 3), Vector2i(2, 4), Vector2i(3, 4), Vector2i(2, 5), Vector2i(1, 6)]:
				img.set_pixel(p.x, p.y, gold)
			for p in [Vector2i(3, 2), Vector2i(2, 3), Vector2i(2, 4)]:
				img.set_pixel(p.x, p.y, hi)
		"sand":
			var sd := Color(0.92, 0.76, 0.42, 1.0)
			for p in [Vector2i(1, 1), Vector2i(2, 1), Vector2i(4, 2), Vector2i(5, 2), Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 4), Vector2i(4, 4), Vector2i(1, 5), Vector2i(2, 5), Vector2i(5, 5)]:
				img.set_pixel(p.x, p.y, sd)
		"snow":
			var sn := Color(0.82, 0.96, 1.0, 1.0)
			for p in [Vector2i(3, 0), Vector2i(3, 1), Vector2i(3, 2), Vector2i(3, 3), Vector2i(3, 4), Vector2i(3, 5), Vector2i(3, 6), Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3), Vector2i(4, 3), Vector2i(5, 3), Vector2i(6, 3), Vector2i(1, 1), Vector2i(5, 1), Vector2i(1, 5), Vector2i(5, 5)]:
				img.set_pixel(p.x, p.y, sn)
		_:
			# CLEAR / SUN radiant warm amber sun disc
			var ray := Color(0.98, 0.72, 0.24, 1.0)
			var core := Color(1.0, 0.94, 0.62, 1.0)
			for p in [Vector2i(3, 0), Vector2i(3, 6), Vector2i(0, 3), Vector2i(6, 3), Vector2i(1, 1), Vector2i(5, 1), Vector2i(1, 5), Vector2i(5, 5)]:
				img.set_pixel(p.x, p.y, ray)
			for y in range(2, 5):
				for x in range(2, 5):
					img.set_pixel(x, y, core if (x == 3 and y == 3) else ray.lightened(0.18))
	var tex := ImageTexture.create_from_image(img)
	_weather_icon_cache[key] = tex
	return tex


static func get_field_mini_icon(field_id: String, accent: Color) -> ImageTexture:
	## Crisp 8x8 pixel-art field emblem for the tucked Field Effect Tab beneath the Center Medallion.
	var key := "%s_%s" % [field_id, accent.to_html(false)]
	if _field_icon_cache.has(key):
		return _field_icon_cache[key] as ImageTexture
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var out_c := Color("#161210")
	var hi := accent.lightened(0.42)
	var mid := accent
	var dk := accent.darkened(0.36)
	var rows: PackedStringArray
	if "basalt" in field_id or "cavern" in field_id or "quarry" in field_id or "rock" in field_id:
		# Jagged Basalt Mountain / Rock Peak emblem with warm sunlit ridge
		rows = PackedStringArray([
			"....O...",
			"...OHO..",
			"..OHMO..",
			".OHMMDO.",
			"OHMHMDD.",
			"OMMMMDD.",
			"OMDDDMDO",
			"OOOOOOOO",
		])
	elif "grass" in field_id or "cycad" in field_id:
		# Crisp prehistoric leaf/sprout crest
		rows = PackedStringArray([
			"....OOO.",
			"..OOHHMO",
			".OHHMMMO",
			".OMHMMDD",
			".OMMMDD.",
			"..OMMD..",
			".OOD....",
			"OO......",
		])
	elif "burn" in field_id or "volcan" in field_id or "magma" in field_id:
		# Surging volcanic flame
		rows = PackedStringArray([
			"...OO...",
			"..OHMO..",
			".OMHHMO.",
			"OMHHHMD.",
			"OMHHMMD.",
			"OMMMMDD.",
			".OMDDD..",
			"..OOO...",
		])
	elif "glaci" in field_id or "ice" in field_id or "snow" in field_id:
		# 6-point frost crystal
		rows = PackedStringArray([
			"...H....",
			".M.H.M..",
			"..MHM...",
			"HHMHMHH.",
			"..MHM...",
			".M.H.M..",
			"...H....",
			"........",
		])
	elif "water" in field_id:
		# Curled tidal wave
		rows = PackedStringArray([
			"..OOOO..",
			".OHHHMO.",
			"OHM..OMO",
			"OM....O.",
			"OMMMHMO.",
			"ODMMMMDO",
			".OOOOOO.",
			"........",
		])
	else:
		# Faceted resonance crystal / volt crest
		rows = PackedStringArray([
			"...OO...",
			"..OHMO..",
			".OHHHMO.",
			"OHMHHMDO",
			".OMMMMDO",
			"..OMMDO.",
			"...ODO..",
			"....O...",
		])
	for y in range(mini(8, rows.size())):
		var r := rows[y]
		for x in range(mini(8, r.length())):
			var ch := r[x]
			if ch == "O":
				img.set_pixel(x, y, out_c)
			elif ch == "D":
				img.set_pixel(x, y, dk)
			elif ch == "M":
				img.set_pixel(x, y, mid)
			elif ch == "H":
				img.set_pixel(x, y, hi)
	var tex := ImageTexture.create_from_image(img)
	_field_icon_cache[key] = tex
	return tex


func _make_badge_style(bg: Color, border: Color) -> StyleBoxFlat:
	return _make_carved_basalt_style(bg.lerp(Color("#1A1B20"), 0.55), border.lerp(Color("#8C6239"), 0.35), 3, 5, 1)


func _make_pill_style(bg: Color, border: Color, radius: int = 3, pad_x: int = 6, pad_y: int = 2) -> StyleBoxFlat:
	return _make_carved_basalt_style(bg.lerp(Color("#1A1B20"), 0.45), border.lerp(Color("#8C6239"), 0.35), mini(radius, 3), pad_x, pad_y)


func _resolve_clean_type_color(elem: String) -> Color:
	match elem.strip_edges().to_lower():
		"fire": return Color(0.92, 0.35, 0.18)
		"water": return Color(0.20, 0.56, 0.92)
		"grass": return Color(0.24, 0.72, 0.36)
		"electric": return Color(0.92, 0.74, 0.16)
		"ice": return Color(0.36, 0.82, 0.92)
		"fighting": return Color(0.80, 0.26, 0.24)
		"poison": return Color(0.66, 0.30, 0.78)
		"ground": return Color(0.78, 0.60, 0.30)
		"flying": return Color(0.48, 0.66, 0.92)
		"psychic": return Color(0.92, 0.36, 0.58)
		"bug": return Color(0.58, 0.72, 0.22)
		"rock": return Color(0.68, 0.56, 0.34)
		"ghost": return Color(0.46, 0.36, 0.68)
		"dragon": return Color(0.44, 0.34, 0.88)
		"dark": return Color(0.38, 0.34, 0.44)
		"steel": return Color(0.56, 0.64, 0.74)
		"fairy": return Color(0.90, 0.54, 0.74)
		_: return Color(0.54, 0.60, 0.70)


func _style_hud_label(lbl: Label, size: int, color: Color) -> void:
	var f := _active_font()
	if f:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.06, 0.68))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)


func _rebuild_move_buttons() -> void:
	_move_buttons.clear()
	if _moves_bar == null:
		return
	for child in _moves_bar.get_children():
		_moves_bar.remove_child(child)
		child.queue_free()
	_moves_bar.reset_size()
	if is_instance_valid(_dock_hbox):
		_dock_hbox.reset_size()
	if is_instance_valid(_bottom_dock_panel):
		_bottom_dock_panel.reset_size()

	if player_battler == null:
		return

	var f := _active_font()
	var active_count := mini(4, player_battler.moves.size())
	for i in range(4):
		if i >= active_count or player_battler.moves[i] == null:
			# Carved recessed empty stone slot for unused move slots (e.g. Lv. 5 starter slots 3 & 4)
			var empty_slot := PanelContainer.new()
			empty_slot.name = "EmptyMoveSlot_%d" % (i + 1)
			empty_slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			empty_slot.custom_minimum_size = Vector2(44.0, 34.0)
			empty_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			empty_slot.add_theme_stylebox_override(
				"panel",
				MesozoicUIStyle.make_chamfered_card_9slice(Color("#121318"), Color("#4B3B2B"), 2, 2, 2, true)
			)
			var dash := Label.new()
			dash.text = "—"
			dash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			dash.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			dash.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_style_hud_label(dash, 7, Color(0.56, 0.52, 0.44, 0.42))
			empty_slot.add_child(dash)
			_moves_bar.add_child(empty_slot)
			continue
		var mv: MoveVFXData = player_battler.moves[i]
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		btn.custom_minimum_size = Vector2(57.0, 34.0)
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.clip_text = true
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var title := mv.display_name if not mv.display_name.is_empty() else mv.move_id.replace("_", " ").capitalize()
		var eff_elem := _get_player_effective_move_type(mv)
		var type_name := eff_elem.to_upper()
		var type_col := _resolve_clean_type_color(eff_elem)
		btn.text = title
		btn.add_theme_font_size_override("font_size", 6)
		if f != null:
			btn.add_theme_font_override("font", f)
		var base_card_bg := Color("#1A1B20").lerp(type_col.darkened(0.58), 0.28)
		btn.add_theme_stylebox_override("normal", _make_btn_style(base_card_bg, Color("#9E7142")))
		btn.add_theme_stylebox_override("hover", _make_btn_style(base_card_bg.lightened(0.16), Color("#FFE28A")))
		btn.add_theme_stylebox_override("pressed", _make_btn_style(base_card_bg.darkened(0.08).lerp(Color("#4A3418"), 0.34), Color("#FFE28A"), true))
		btn.add_theme_stylebox_override("disabled", _make_btn_style(Color(0.105, 0.110, 0.132, 0.94), Color("#52402E")))
		# Keep btn.text populated for QA getters while MoveTitleLabel renders crisply above the cooldown sweep!
		btn.add_theme_color_override("font_color", Color(0.0, 0.0, 0.0, 0.0))
		btn.add_theme_color_override("font_hover_color", Color(0.0, 0.0, 0.0, 0.0))
		btn.add_theme_color_override("font_pressed_color", Color(0.0, 0.0, 0.0, 0.0))
		btn.add_theme_color_override("font_disabled_color", Color(0.0, 0.0, 0.0, 0.0))
		btn.add_theme_constant_override("outline_size", 0)

		# Tactile elemental vertical inner gradient sheen inside the carved 32px skill card
		var grad := Gradient.new()
		grad.colors = PackedColorArray([
			Color(type_col.r, type_col.g, type_col.b, 0.25),
			Color(type_col.r * 0.42, type_col.g * 0.42, type_col.b * 0.42, 0.09),
			Color(0.02, 0.03, 0.05, 0.04),
		])
		grad.offsets = PackedFloat32Array([0.0, 0.56, 1.0])
		var gtex := GradientTexture2D.new()
		gtex.gradient = grad
		gtex.width = 4
		gtex.height = 32
		gtex.fill_from = Vector2(0.5, 0.0)
		gtex.fill_to = Vector2(0.5, 1.0)
		var sheen := TextureRect.new()
		sheen.name = "TypeInnerGradient"
		sheen.texture = gtex
		sheen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sheen.stretch_mode = TextureRect.STRETCH_SCALE
		sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sheen.anchor_left = 0.0
		sheen.anchor_right = 1.0
		sheen.anchor_top = 0.0
		sheen.anchor_bottom = 1.0
		sheen.offset_left = 4.6
		sheen.offset_right = -1.6
		sheen.offset_top = 2.0
		sheen.offset_bottom = -2.0
		sheen.show_behind_parent = false
		btn.add_child(sheen)

		# Handcrafted card bevel highlight, recessed icon socket, SE shimmer & mechanical cooldown hatch
		var detail_ov := Control.new()
		detail_ov.name = "MoveCardDetailOverlay"
		detail_ov.set_anchors_preset(Control.PRESET_FULL_RECT)
		detail_ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
		detail_ov.draw.connect(_draw_move_card_detail.bind(detail_ov, btn, type_col))
		btn.add_child(detail_ov)

		# Bold 3.2px Left-Edge Elemental Color Bar cleanly inset inside the top/bottom card borders
		var accent_bar := Panel.new()
		accent_bar.name = "TypeAccentBar"
		accent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		accent_bar.anchor_left = 0.0
		accent_bar.anchor_right = 0.0
		accent_bar.anchor_top = 0.0
		accent_bar.anchor_bottom = 1.0
		accent_bar.offset_left = 1.4
		accent_bar.offset_right = 4.6
		accent_bar.offset_top = 2.0
		accent_bar.offset_bottom = -2.0
		var ab_sb := StyleBoxFlat.new()
		ab_sb.bg_color = type_col
		ab_sb.border_color = type_col.lightened(0.42)
		ab_sb.border_width_top = 1
		ab_sb.border_width_left = 1
		ab_sb.set_corner_radius_all(1)
		ab_sb.anti_aliasing = false
		accent_bar.add_theme_stylebox_override("panel", ab_sb)
		btn.add_child(accent_bar)

		# Compact Elemental Type Pill cleanly lifted 2.2px above bottom card border (zero border clipping!)
		var type_pill := PanelContainer.new()
		type_pill.name = "MoveTypePill"
		type_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		type_pill.grow_horizontal = Control.GROW_DIRECTION_END
		type_pill.anchor_left = 0.0
		type_pill.anchor_right = 0.0
		type_pill.anchor_top = 1.0
		type_pill.anchor_bottom = 1.0
		type_pill.offset_left = 5.5
		type_pill.offset_right = 5.5
		type_pill.offset_top = -10.8
		type_pill.offset_bottom = -2.0
		var tp_sb := StyleBoxFlat.new()
		tp_sb.bg_color = type_col.darkened(0.26)
		tp_sb.border_color = type_col.lightened(0.32)
		tp_sb.set_border_width_all(1)
		tp_sb.set_corner_radius_all(2)
		tp_sb.anti_aliasing = false
		tp_sb.content_margin_left = 3.0
		tp_sb.content_margin_right = 3.0
		tp_sb.content_margin_top = 0.6
		tp_sb.content_margin_bottom = 0.2
		type_pill.add_theme_stylebox_override("panel", tp_sb)
		btn.add_child(type_pill)

		var type_pill_lbl := Label.new()
		type_pill_lbl.name = "MoveTypePillLabel"
		type_pill_lbl.text = type_name
		type_pill_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		type_pill_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		type_pill_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_hud_label(type_pill_lbl, 5, Color("#FFF9EE"))
		type_pill.add_child(type_pill_lbl)

		# Crisp Pixel-Art Category (Physical/Special/Status) + Type Icons cleanly aligned bottom-right!
		var icons_row := HBoxContainer.new()
		icons_row.name = "MoveMetaIcons"
		icons_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icons_row.alignment = BoxContainer.ALIGNMENT_END
		icons_row.add_theme_constant_override("separation", 2)
		icons_row.anchor_left = 1.0
		icons_row.anchor_right = 1.0
		icons_row.anchor_top = 1.0
		icons_row.anchor_bottom = 1.0
		icons_row.offset_left = -16.0
		icons_row.offset_right = -2.4
		icons_row.offset_top = -9.6
		icons_row.offset_bottom = -2.8
		btn.add_child(icons_row)

		var cat_icon_r := TextureRect.new()
		cat_icon_r.name = "MoveCategoryIcon"
		cat_icon_r.texture = get_category_mini_icon(mv.category)
		cat_icon_r.custom_minimum_size = Vector2(6.0, 6.0)
		cat_icon_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cat_icon_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cat_icon_r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cat_icon_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icons_row.add_child(cat_icon_r)

		var type_icon_r := TextureRect.new()
		type_icon_r.name = "MoveTypeIcon"
		type_icon_r.texture = get_element_mini_icon(eff_elem)
		type_icon_r.custom_minimum_size = Vector2(6.0, 6.0)
		type_icon_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		type_icon_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		type_icon_r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		type_icon_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icons_row.add_child(type_icon_r)

		# Vertical Dark Cooldown Sweep Curtain (drains top-to-bottom as move recharges) + Bright Leading Edge!
		var cd_overlay := Panel.new()
		cd_overlay.name = "CooldownSweep"
		cd_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cd_sb := StyleBoxFlat.new()
		cd_sb.bg_color = Color(0.018, 0.022, 0.042, 0.50)
		cd_sb.border_color = Color(0.98, 0.76, 0.30, 0.94).lerp(type_col.lightened(0.24), 0.35)
		cd_sb.border_width_top = 1
		cd_sb.corner_radius_bottom_left = 2
		cd_sb.corner_radius_bottom_right = 2
		cd_sb.anti_aliasing = false
		cd_overlay.add_theme_stylebox_override("panel", cd_sb)
		cd_overlay.anchor_left = 0.0
		cd_overlay.anchor_right = 1.0
		cd_overlay.anchor_top = 1.0
		cd_overlay.anchor_bottom = 1.0
		cd_overlay.offset_left = 1.4
		cd_overlay.offset_right = -1.4
		cd_overlay.offset_bottom = -2.0
		cd_overlay.visible = false
		btn.add_child(cd_overlay)

		var cd_bar := ColorRect.new()
		cd_bar.name = "CooldownFillBar"
		cd_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cd_bar.color = Color(0.98, 0.78, 0.30, 0.96).lerp(type_col.lightened(0.28), 0.5)
		cd_bar.anchor_left = 0.07
		cd_bar.anchor_top = 1.0
		cd_bar.anchor_bottom = 1.0
		cd_bar.anchor_right = 0.07
		cd_bar.offset_top = -2.4
		cd_bar.offset_bottom = -1.4
		cd_bar.visible = false
		btn.add_child(cd_bar)

		# Bold Move Title centered-left in spacious middle band (y = 10.5..22.0 — crisp 7px native-DPI!)
		var title_lbl := Label.new()
		title_lbl.name = "MoveTitleLabel"
		title_lbl.text = title
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_lbl.clip_text = true
		title_lbl.anchor_left = 0.0
		title_lbl.anchor_right = 1.0
		title_lbl.anchor_top = 0.0
		title_lbl.anchor_bottom = 0.0
		title_lbl.offset_left = 6.0
		title_lbl.offset_right = -2.4
		title_lbl.offset_top = 11.4
		title_lbl.offset_bottom = 22.6
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var title_f := MesozoicUIStyle.get_title_font()
		title_lbl.add_theme_font_override("font", title_f if title_f != null else f)
		title_lbl.add_theme_font_size_override("font_size", 7)
		title_lbl.add_theme_color_override("font_color", Color(0.99, 0.98, 0.94, 1.0))
		title_lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.05, 0.72))
		title_lbl.add_theme_constant_override("shadow_offset_x", 1)
		title_lbl.add_theme_constant_override("shadow_offset_y", 1)
		btn.add_child(title_lbl)

		# Inset Dark-Backed Cooldown Countdown Pill cleanly inside top-right strip
		var cd_center_pill := PanelContainer.new()
		cd_center_pill.name = "CooldownCenterPill"
		cd_center_pill.visible = false
		cd_center_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cd_center_pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		cd_center_pill.anchor_left = 1.0
		cd_center_pill.anchor_right = 1.0
		cd_center_pill.anchor_top = 0.0
		cd_center_pill.anchor_bottom = 0.0
		cd_center_pill.offset_left = -2.2
		cd_center_pill.offset_right = -2.2
		cd_center_pill.offset_top = 3.2
		cd_center_pill.offset_bottom = 11.4
		var cdcp_sb := StyleBoxFlat.new()
		cdcp_sb.bg_color = Color("#101218")
		cdcp_sb.border_color = Color("#F4A236")
		cdcp_sb.set_border_width_all(1)
		cdcp_sb.set_corner_radius_all(1)
		cdcp_sb.anti_aliasing = false
		cdcp_sb.content_margin_left = 2.4
		cdcp_sb.content_margin_right = 2.4
		cdcp_sb.content_margin_top = 0.4
		cdcp_sb.content_margin_bottom = 0.2
		cd_center_pill.add_theme_stylebox_override("panel", cdcp_sb)
		btn.add_child(cd_center_pill)

		var cd_center_lbl := Label.new()
		cd_center_lbl.name = "CooldownCenterLabel"
		cd_center_lbl.text = ""
		cd_center_lbl.visible = false
		cd_center_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cd_center_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd_center_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_style_hud_label(cd_center_lbl, 5, Color("#FFE8A0"))
		cd_center_pill.add_child(cd_center_lbl)

		var captured_mv := mv
		var captured_slot_idx := i
		btn.pressed.connect(func() -> void:
			if player_battler == null:
				return
			if captured_slot_idx == 0 and player_battler.should_use_struggle():
				var strg := player_battler.get_struggle_move()
				if strg != null and player_battler.can_use_move(strg):
					flash_move_slot(0)
					move_selected.emit(strg)
					return
			if player_battler.can_use_move(captured_mv):
				flash_move_slot(captured_slot_idx)
				move_selected.emit(captured_mv)
		)
		btn.mouse_entered.connect(func() -> void:
			var live_t := _resolve_live_effectiveness_target()
			var cap_elem := _get_player_effective_move_type(captured_mv)
			var plain_line := _build_move_inspect_line(captured_mv, captured_slot_idx + 1, live_t)
			var bb_line := _build_move_inspect_bbcode(captured_mv, captured_slot_idx + 1, live_t)
			show_dock_inspect(plain_line, _resolve_clean_type_color(cap_elem), get_element_mini_icon(cap_elem), bb_line)
		)
		btn.mouse_exited.connect(clear_dock_inspect)

		# Crisp High-Contrast [1]-[4] Keybind Badge cleanly inset top-left
		var key_badge := PanelContainer.new()
		key_badge.name = "MoveKeyBadge"
		key_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key_badge.anchor_left = 0.0
		key_badge.anchor_right = 0.0
		key_badge.anchor_top = 0.0
		key_badge.anchor_bottom = 0.0
		key_badge.offset_left = 5.6
		key_badge.offset_right = 18.0
		key_badge.offset_top = 3.2
		key_badge.offset_bottom = 11.4
		var kb_sb := StyleBoxFlat.new()
		kb_sb.bg_color = Color("#1B1712")
		kb_sb.border_color = Color("#F4A236")
		kb_sb.set_border_width_all(1)
		kb_sb.set_corner_radius_all(1)
		kb_sb.anti_aliasing = false
		kb_sb.content_margin_left = 1.6
		kb_sb.content_margin_right = 1.6
		kb_sb.content_margin_top = 0.4
		kb_sb.content_margin_bottom = 0.2
		key_badge.add_theme_stylebox_override("panel", kb_sb)
		btn.add_child(key_badge)

		var key_lbl := Label.new()
		key_lbl.name = "MoveKeyHint"
		var mk_init := _resolve_short_action_key("move_%d" % (i + 1), str(i + 1))
		key_lbl.text = "[%s]" % mk_init.left(2)
		key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_style_hud_label(key_lbl, 5, Color("#FFE28A"))
		key_badge.add_child(key_lbl)

		# Inset Status / Queued Badge (GO! / NEXT / TAUNT) cleanly right-aligned in top strip
		var cd_badge := PanelContainer.new()
		cd_badge.name = "CooldownTimerBadge"
		cd_badge.visible = false
		cd_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cd_badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		cd_badge.anchor_left = 1.0
		cd_badge.anchor_right = 1.0
		cd_badge.anchor_top = 0.0
		cd_badge.anchor_bottom = 0.0
		cd_badge.offset_left = -2.2
		cd_badge.offset_right = -2.2
		cd_badge.offset_top = 3.2
		cd_badge.offset_bottom = 11.4
		var cdb_sb := StyleBoxFlat.new()
		cdb_sb.bg_color = Color("#121318")
		cdb_sb.border_color = Color("#8C6239")
		cdb_sb.set_border_width_all(1)
		cdb_sb.set_corner_radius_all(1)
		cdb_sb.anti_aliasing = false
		cdb_sb.content_margin_left = 2.4
		cdb_sb.content_margin_right = 2.4
		cdb_sb.content_margin_top = 0.4
		cdb_sb.content_margin_bottom = 0.2
		cd_badge.add_theme_stylebox_override("panel", cdb_sb)
		btn.add_child(cd_badge)

		var cd_lbl := Label.new()
		cd_lbl.name = "CooldownTimerLabel"
		cd_lbl.text = ""
		cd_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_style_hud_label(cd_lbl, 5, Color("#F4E5C2"))
		cd_badge.add_child(cd_lbl)

		# High-Contrast Effectiveness Corner Pill (4× SUPER, 2× SUPER, ½× RES, ¼× RES, 0× IMMUNE) cleanly inset top-right!
		var eff_panel := PanelContainer.new()
		eff_panel.name = "EffectivenessPill"
		eff_panel.visible = false
		eff_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		eff_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		eff_panel.anchor_left = 1.0
		eff_panel.anchor_right = 1.0
		eff_panel.anchor_top = 0.0
		eff_panel.anchor_bottom = 0.0
		eff_panel.offset_left = -2.2
		eff_panel.offset_right = -2.2
		eff_panel.offset_top = 3.2
		eff_panel.offset_bottom = 11.4
		btn.add_child(eff_panel)

		var eff_lbl := Label.new()
		eff_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		eff_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		eff_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_hud_label(eff_lbl, 5, Color.WHITE)
		eff_panel.add_child(eff_lbl)

		# Tactile Press-Punch & Ready-Gleam overlay
		var press_flash := ColorRect.new()
		press_flash.name = "PressFlashRect"
		press_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		press_flash.visible = false
		press_flash.z_index = 5
		press_flash.color = Color(1.0, 0.84, 0.38, 0.0)
		press_flash.anchor_left = 0.0
		press_flash.anchor_right = 1.0
		press_flash.anchor_top = 0.0
		press_flash.anchor_bottom = 1.0
		press_flash.offset_left = 1.5
		press_flash.offset_right = -1.5
		press_flash.offset_top = 1.5
		press_flash.offset_bottom = -1.5
		btn.add_child(press_flash)

		# Hidden InputPromptPill keeping existing helper API intact without cluttering cards
		var slot_action := "move_%d" % (i + 1)
		var fallback_pads := ["Y", "X", "LB", "RB"]
		var prompt_pill := InputPromptPill.new()
		prompt_pill.name = "MovePromptPill"
		prompt_pill.visible = false
		prompt_pill.configure(slot_action, "", Color(0.24, 0.94, 1.0), str(i + 1), fallback_pads[i % 4], true, f)
		btn.add_child(prompt_pill)

		# Choice-Lock badge overlay
		var lock_panel := PanelContainer.new()
		lock_panel.name = "ChoiceLockBadge"
		lock_panel.visible = false
		lock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lock_panel.add_theme_stylebox_override("panel", _make_carved_basalt_style(Color("#1A1B20"), Color("#8C6239"), 3, 4, 1))
		lock_panel.anchor_left = 0.5
		lock_panel.anchor_right = 0.5
		lock_panel.anchor_top = 0.5
		lock_panel.anchor_bottom = 0.5
		lock_panel.offset_left = -22.0
		lock_panel.offset_right = 22.0
		lock_panel.offset_top = -6.0
		lock_panel.offset_bottom = 6.0
		btn.add_child(lock_panel)

		var lock_lbl := Label.new()
		lock_lbl.text = "LOCKED"
		lock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lock_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lock_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_hud_label(lock_lbl, 5, Color(0.76, 0.92, 1.0))
		lock_panel.add_child(lock_lbl)

		_moves_bar.add_child(btn)
		_move_buttons.append({
			"button": btn,
			"move": mv,
			"title": title,
			"title_label": title_lbl,
			"type_pill": type_pill,
			"type_name": type_name,
			"type_col": type_col,
			"default_text": btn.text,
			"icons_row": icons_row,
			"type_icon": type_icon_r,
			"cat_icon": cat_icon_r,
			"eff_panel": eff_panel,
			"eff_label": eff_lbl,
			"is_super_effective": false,
			"key_badge": key_badge,
			"cd_badge": cd_badge,
			"cd_label": cd_lbl,
			"cd_center_pill": cd_center_pill,
			"cd_center_label": cd_center_lbl,
			"was_on_cd": false,
			"press_flash": press_flash,
			"detail_overlay": detail_ov,
			"flash_tween": null,
			"prompt_pill": prompt_pill,
			"lock_panel": lock_panel,
			"cd_overlay": cd_overlay,
			"cd_bar": cd_bar,
		})
	refresh_type_effectiveness_badges()
	refresh_move_buttons()
	if is_instance_valid(_moves_bar):
		_moves_bar.reset_size()
		_moves_bar.queue_sort()
	if is_instance_valid(_dock_hbox):
		_dock_hbox.reset_size()
		_dock_hbox.queue_sort()
	if is_instance_valid(_bottom_dock_panel):
		_bottom_dock_panel.reset_size()
		_bottom_dock_panel.queue_sort()
	if is_instance_valid(_bottom_center):
		_bottom_center.queue_sort()


# Share the damage engine's non-mutating ability check with the badges and
# expanded move panel. An immunity can override even a double weakness.
static func _preview_multiplier(mv: MoveVFXData, target: ArenaBattler, attacker: ArenaBattler) -> float:
	if not is_instance_valid(attacker):
		return target.get_type_effectiveness(mv.element_type, target, mv.move_id)
	var element := attacker.get_effective_move_type(mv)
	var eff := attacker.get_type_effectiveness(element, target, mv.move_id)
	if eff > 0.0 and mv.category != MoveVFXData.Category.STATUS:
		var hit := AbilityManager.on_before_hit(attacker, target, mv, {"preview_only": true, "effectiveness": eff})
		if hit.cancelled:
			return 0.0
	return eff


static func evaluate_move_effectiveness_badge(mv: MoveVFXData, target: ArenaBattler, attacker: ArenaBattler = null) -> Dictionary:
	if mv == null:
		return { "visible": false, "tag": "", "bg": Color.BLACK, "border": Color.WHITE, "fg": Color.WHITE }

	if mv.category == MoveVFXData.Category.STATUS:
		var is_buff: bool = (not mv.self_stat_changes.is_empty()) or mv.heal_percent > 0.0 or mv.grants_focus_energy
		if is_buff:
			return {
				"visible": true,
				"tag": "BUFF",
				"bg": Color(0.06, 0.24, 0.22, 0.96),
				"border": Color(0.28, 0.96, 0.78),
				"fg": Color(0.78, 1.0, 0.94),
			}
		return {
			"visible": true,
			"tag": "TECH",
			"bg": Color(0.06, 0.18, 0.28, 0.96),
			"border": Color(0.24, 0.92, 1.0),
			"fg": Color(0.76, 0.98, 1.0),
		}

	var eff: float = 1.0
	if is_instance_valid(target):
		eff = _preview_multiplier(mv, target, attacker)

	if eff <= 0.0:
		return {
			"visible": true,
			"tag": "IMMUNE",
			"mult": 0.0,
			"bg": Color(0.24, 0.06, 0.08, 0.96),
			"border": Color(0.96, 0.28, 0.32),
			"fg": Color(1.0, 0.74, 0.76),
		}
	if eff >= 4.0:
		return {
			"visible": true,
			"tag": "8x!" if eff >= 8.0 else "4x!",
			"mult": eff,
			"bg": Color(0.14, 0.28, 0.12, 0.98),
			"border": Color("#F4D046"),
			"fg": Color("#FFF58C"),
		}
	if eff >= 2.0:
		return {
			"visible": true,
			"tag": "SUPER",
			"mult": eff,
			"bg": Color(0.08, 0.24, 0.14, 0.98),
			"border": Color("#5CE880"),
			"fg": Color("#D8FFA6"),
		}
	if eff < 1.0:
		return {
			"visible": true,
			"tag": "RESIST",
			"mult": eff,
			"bg": Color(0.16, 0.16, 0.20, 0.96),
			"border": Color("#C2A87A"),
			"fg": Color("#F5EAD6"),
		}
	return { "visible": false, "tag": "", "mult": 1.0, "bg": Color.BLACK, "border": Color.WHITE, "fg": Color.WHITE }


func _get_player_effective_move_type(mv: MoveVFXData) -> String:
	if mv == null:
		return "Normal"
	if is_instance_valid(player_battler):
		return player_battler.get_effective_move_type(mv)
	return mv.element_type


func _evaluate_move_effectiveness_mult(mv: MoveVFXData, target: ArenaBattler) -> float:
	if mv == null or not is_instance_valid(target):
		return 1.0
	return _preview_multiplier(mv, target, player_battler)


func _resolve_live_effectiveness_target() -> ArenaBattler:
	if _pb_engine != null and is_instance_valid(_pb_engine):
		var tgt_f := _pb_engine.get_targeted_enemy_fighter()
		if is_instance_valid(tgt_f) and is_instance_valid(tgt_f.battler):
			return tgt_f.battler
	return _enemy_battler


func refresh_type_effectiveness_badges() -> void:
	var live_target := _resolve_live_effectiveness_target()
	for entry in _move_buttons:
		var mv: MoveVFXData = entry.get("move") as MoveVFXData
		var eff_panel: PanelContainer = entry.get("eff_panel") as PanelContainer
		var eff_lbl: Label = entry.get("eff_label") as Label
		if not is_instance_valid(eff_panel) or not is_instance_valid(eff_lbl):
			continue
		var info := evaluate_move_effectiveness_badge(mv, live_target, player_battler)
		var tag_str: String = str(info.get("tag", ""))
		var eff_mult: float = float(info.get("mult", 1.0))
		# Crisp effectiveness corner tags: 4x SUPER, 2x SUPER, 0.5x RES, 0.25x RES, 0x IMMUNE (neutral stays clean)
		var show_pill: bool = bool(info.get("visible", false)) and (tag_str in ["SUPER", "4x!", "8x!", "IMMUNE", "RESIST"])
		entry["is_super_effective"] = tag_str in ["SUPER", "4x!", "8x!"]
		eff_panel.visible = show_pill
		if show_pill:
			var display_tag := ""
			if tag_str == "8x!":
				display_tag = "8× SUPER"
			elif tag_str == "4x!":
				display_tag = "4× SUPER"
			elif tag_str == "SUPER":
				display_tag = "2× SUPER"
			elif tag_str == "IMMUNE":
				display_tag = "0× IMMUNE"
			elif tag_str == "RESIST":
				display_tag = "¼× RES" if eff_mult <= 0.26 else "½× RES"
			var sb := StyleBoxFlat.new()
			sb.bg_color = (info["bg"] as Color).darkened(0.08)
			sb.border_color = Color((info["border"] as Color).r, (info["border"] as Color).g, (info["border"] as Color).b, 1.0)
			sb.anti_aliasing = false
			sb.set_border_width_all(1)
			sb.set_corner_radius_all(1)
			sb.content_margin_left = 2.8
			sb.content_margin_right = 2.8
			sb.content_margin_top = 0.4
			sb.content_margin_bottom = 0.2
			eff_panel.add_theme_stylebox_override("panel", sb)
			eff_lbl.text = display_tag
			eff_lbl.add_theme_color_override("font_color", (info["fg"] as Color).lightened(0.18))
		var btn_tt: Button = entry.get("button") as Button
		if is_instance_valid(btn_tt) and mv != null:
			var slot_n := _move_buttons.find(entry) + 1
			btn_tt.tooltip_text = _build_move_tooltip_text(mv, slot_n, live_target)
		_apply_auto_fit_move_font(entry)


func _build_move_inspect_bbcode(mv: MoveVFXData, slot_num: int, live_target: ArenaBattler) -> String:
	if mv == null:
		return ""
	var title := (mv.display_name if not mv.display_name.is_empty() else mv.move_id.replace("_", " ").capitalize()).to_upper()
	var eff_elem := _get_player_effective_move_type(mv)
	var t_hex := "#" + _resolve_clean_type_color(eff_elem).lightened(0.28).to_html(false)
	var cat_str := "PHYS"
	if mv.category == MoveVFXData.Category.SPECIAL:
		cat_str = "SPEC"
	elif mv.category == MoveVFXData.Category.STATUS:
		cat_str = "STAT"
	var pwr_str := "PWR [color=#FFF2B0]%d[/color]" % mv.power if mv.power > 0 else "[color=#8CE8FF]STATUS[/color]"
	var acc_str := "ACC [color=#8CE8FF]%d%%[/color]" % int(round(mv.accuracy * 100.0)) if mv.accuracy > 0.0 else "[color=#8CE8FF]SURE-HIT[/color]"
	var cd_val: float = float(player_battler.get_effective_move_cooldown(mv.cooldown, mv)) if is_instance_valid(player_battler) else mv.cooldown
	var parts: PackedStringArray = [
		"[color=#FFE28A][%d][/color] [color=#FFF8E4]%s[/color]" % [slot_num, title],
		"[color=%s]%s %s[/color]" % [t_hex, eff_elem.to_upper(), cat_str],
		pwr_str,
		acc_str,
		"CD [color=#FFE28A]%.1fs[/color]" % cd_val,
	]
	if mv.category != MoveVFXData.Category.STATUS and is_instance_valid(live_target):
		var eff := _evaluate_move_effectiveness_mult(mv, live_target)
		if eff <= 0.0:
			parts.append("[color=#FF6860]0× IMMUNE[/color]")
		elif eff >= 4.0:
			parts.append("[color=#FFF06A]4× SUPER![/color]")
		elif eff >= 2.0:
			parts.append("[color=#68F296]2× SUPER![/color]")
		elif eff < 1.0:
			parts.append("[color=#D6C4A4]%s RES[/color]" % ("¼×" if eff <= 0.26 else "½×"))
	return "  [color=#8C6239]◆[/color]  ".join(parts)


func _build_move_inspect_line(mv: MoveVFXData, slot_num: int, live_target: ArenaBattler) -> String:
	if mv == null:
		return ""
	var title := (mv.display_name if not mv.display_name.is_empty() else mv.move_id.replace("_", " ").capitalize()).to_upper()
	var eff_elem := _get_player_effective_move_type(mv)
	var cat_str := "PHYS"
	if mv.category == MoveVFXData.Category.SPECIAL:
		cat_str = "SPEC"
	elif mv.category == MoveVFXData.Category.STATUS:
		cat_str = "STAT"
	var pwr_str := "PWR %d" % mv.power if mv.power > 0 else "STATUS"
	var acc_str := "ACC %d%%" % int(round(mv.accuracy * 100.0)) if mv.accuracy > 0.0 else "SURE-HIT"
	var cd_val: float = float(player_battler.get_effective_move_cooldown(mv.cooldown, mv)) if is_instance_valid(player_battler) else mv.cooldown
	var parts: PackedStringArray = [
		"[%d] %s" % [slot_num, title],
		"%s %s" % [eff_elem.to_upper(), cat_str],
		pwr_str,
		acc_str,
		"CD %.1fs" % cd_val,
	]
	if mv.category != MoveVFXData.Category.STATUS and is_instance_valid(live_target):
		var eff := _evaluate_move_effectiveness_mult(mv, live_target)
		if eff <= 0.0:
			parts.append("0× IMMUNE")
		elif eff >= 4.0:
			parts.append("4× SUPER!")
		elif eff >= 2.0:
			parts.append("2× SUPER!")
		elif eff < 1.0:
			parts.append("¼× RES" if eff <= 0.26 else "½× RES")
	return "  •  ".join(parts)


func _build_move_tooltip_text(mv: MoveVFXData, slot_num: int, live_target: ArenaBattler) -> String:
	if mv == null:
		return ""
	var title := mv.display_name if not mv.display_name.is_empty() else mv.move_id.replace("_", " ").capitalize()
	var eff_elem := _get_player_effective_move_type(mv)
	var cat_str := "Physical"
	if mv.category == MoveVFXData.Category.SPECIAL:
		cat_str = "Special"
	elif mv.category == MoveVFXData.Category.STATUS:
		cat_str = "Status"
	var pwr_str := str(mv.power) if mv.power > 0 else "—"
	var acc_str := ("%d%%" % int(round(mv.accuracy * 100.0))) if mv.accuracy > 0.0 else "Always"
	var reach_str := ArenaBattler.get_move_reach_band(mv)
	var cd_val: float = float(player_battler.get_effective_move_cooldown(mv.cooldown, mv)) if is_instance_valid(player_battler) else mv.cooldown
	var lines: PackedStringArray = [
		"%s [%d]  •  %s (%s)" % [title, slot_num, eff_elem.to_upper(), cat_str],
		"Power: %s  |  Acc: %s  |  CD: %.1fs  |  Reach: %s" % [pwr_str, acc_str, cd_val, reach_str],
	]
	if mv.category != MoveVFXData.Category.STATUS and is_instance_valid(live_target):
		var eff := _evaluate_move_effectiveness_mult(mv, live_target)
		var tgt_nm := live_target.display_name if not live_target.display_name.is_empty() else "Target"
		if eff <= 0.0:
			lines.append("Matchup: 0× NO EFFECT vs %s" % tgt_nm)
		elif eff >= 4.0:
			lines.append("Matchup: 4× SUPER EFFECTIVE vs %s!" % tgt_nm)
		elif eff >= 2.0:
			lines.append("Matchup: 2× SUPER EFFECTIVE vs %s!" % tgt_nm)
		elif eff < 1.0:
			var res_str := "¼×" if eff <= 0.26 else "½×"
			lines.append("Matchup: Resisted (%s) vs %s" % [res_str, tgt_nm])
	var desc := mv.description.strip_edges()
	if not desc.is_empty():
		lines.append(desc)
	lines.append("Click or press [%d] to use (auto-approaches if out of reach)" % slot_num)
	return "\n".join(lines)


func get_move_effectiveness_badge_text(index: int) -> String:
	if index < 0 or index >= _move_buttons.size():
		return ""
	var eff_panel: PanelContainer = _move_buttons[index].get("eff_panel") as PanelContainer
	var eff_lbl: Label = _move_buttons[index].get("eff_label") as Label
	if not is_instance_valid(eff_panel) or not eff_panel.visible or not is_instance_valid(eff_lbl):
		return ""
	return eff_lbl.text


func get_party_swap_button() -> Button:
	return _hud_swap_btn


func refresh_move_buttons() -> void:
	var has_player := player_battler != null and is_instance_valid(player_battler)
	var locked_id: String = player_battler.get_choice_locked_move_id() if has_player else ""
	var struggle_mode: bool = has_player and player_battler.should_use_struggle()
	var strg_mv: MoveVFXData = player_battler.get_struggle_move() if struggle_mode else null

	for idx in range(_move_buttons.size()):
		var entry: Dictionary = _move_buttons[idx]
		var btn: Button = entry["button"]
		var mv: MoveVFXData = entry["move"]
		var lock_panel: PanelContainer = entry.get("lock_panel") as PanelContainer
		if not is_instance_valid(btn):
			continue
		if not has_player:
			btn.disabled = true
			if is_instance_valid(lock_panel):
				lock_panel.visible = false
			continue
		if struggle_mode and idx == 0 and strg_mv != null:
			btn.text = "STRUGGLE [50]"
			var s_tl: Label = entry.get("title_label") as Label
			if is_instance_valid(s_tl):
				s_tl.text = "STRUGGLE [50]"
				s_tl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.76, 1.0))
			btn.disabled = not player_battler.can_use_move(strg_mv)
			btn.modulate = Color(1.0, 0.86, 0.76, 1.0)
			if is_instance_valid(lock_panel):
				lock_panel.visible = false
			continue
		var def_txt := str(entry.get("default_text", ""))
		var title_txt := str(entry.get("title", ""))
		var type_name := str(entry.get("type_name", "NORMAL"))
		var t_col: Color = entry.get("type_col", _resolve_clean_type_color(mv.element_type if mv != null else "Normal")) as Color
		var cd_overlay: Control = entry.get("cd_overlay") as Control
		var cd_bar: ColorRect = entry.get("cd_bar") as ColorRect
		var is_choice_locked_out: bool = (not locked_id.is_empty()) and mv != null and mv.move_id != locked_id
		var cd_rem: float = player_battler.get_move_cooldown_remaining(mv.move_id) if mv != null else 0.0
		var cd_ratio: float = player_battler.get_move_cooldown_ratio(mv.move_id) if mv != null else 0.0
		var block_reason: String = player_battler.get_pb_ranked_block_reason(mv) if mv != null else ""
		var in_reach: bool = true
		var is_queued: bool = false
		if _pb_engine != null and is_instance_valid(_pb_engine) and _pb_engine.battle_active and mv != null:
			in_reach = _pb_engine.is_move_in_reach(true, mv)
			is_queued = (_pb_engine.queued_player_move != null and _pb_engine.queued_player_move.move_id == mv.move_id)

		if is_instance_valid(cd_overlay):
			cd_overlay.visible = cd_ratio > 0.005
			cd_overlay.anchor_left = 0.0
			cd_overlay.anchor_right = 1.0
			cd_overlay.anchor_top = clampf(1.0 - cd_ratio, 0.04, 0.96)
			cd_overlay.anchor_bottom = 1.0
		if is_instance_valid(cd_bar):
			cd_bar.visible = false

		# Always preserve the full, unobstructed move name in btn.text & MoveTitleLabel
		var clean_title := title_txt if not title_txt.is_empty() else def_txt
		if btn.text != clean_title:
			btn.text = clean_title
		var title_lbl: Label = entry.get("title_label") as Label
		var type_pill: Control = entry.get("type_pill") as Control
		if is_instance_valid(title_lbl) and title_lbl.text != clean_title:
			title_lbl.text = clean_title

		# Numeric cooldowns render inside a crisp inset top-right pill (never clipping the card border!)
		var cd_badge: PanelContainer = entry.get("cd_badge") as PanelContainer
		var cd_lbl: Label = entry.get("cd_label") as Label
		var cd_center_pill: PanelContainer = entry.get("cd_center_pill") as PanelContainer
		var cd_center_lbl: Label = entry.get("cd_center_label") as Label
		var icons_row: Control = entry.get("icons_row") as Control
		var on_numeric_cd := cd_rem > 0.05
		var prev_on_cd := bool(entry.get("was_on_cd", false))
		entry["was_on_cd"] = on_numeric_cd
		if prev_on_cd and not on_numeric_cd:
			flash_move_slot(idx, true)
		if is_instance_valid(cd_center_pill):
			cd_center_pill.visible = on_numeric_cd
		if is_instance_valid(cd_center_lbl):
			cd_center_lbl.visible = on_numeric_cd
			if on_numeric_cd:
				cd_center_lbl.text = "%.1fs" % cd_rem
			else:
				cd_center_lbl.text = ""
		if is_instance_valid(title_lbl):
			if on_numeric_cd:
				# Clearly legible ~54% opacity behind the cooldown sweep so recharging moves stay identifiable!
				title_lbl.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88, 0.54))
			elif is_choice_locked_out:
				title_lbl.add_theme_color_override("font_color", Color(0.76, 0.78, 0.84, 0.55))
			else:
				title_lbl.add_theme_color_override("font_color", Color(0.99, 0.98, 0.94, 1.0))
		if is_instance_valid(type_pill):
			type_pill.modulate.a = 0.55 if on_numeric_cd else 1.0
		var eff_panel_cd := entry.get("eff_panel") as Control
		var has_top_badge_status := (not block_reason.is_empty() and block_reason != "COOLDOWN") or is_queued
		if is_instance_valid(eff_panel_cd):
			# Keep effectiveness pill crisp when ready; hide cleanly during cooldown or GO!/NEXT badge so pills never collide!
			eff_panel_cd.modulate.a = 0.0 if (on_numeric_cd or has_top_badge_status) else 1.0
		if is_instance_valid(cd_badge) and is_instance_valid(cd_lbl):
			if on_numeric_cd:
				cd_badge.visible = false
				cd_lbl.text = "%.1fs" % cd_rem
			elif not block_reason.is_empty() and block_reason != "COOLDOWN":
				cd_badge.visible = true
				cd_lbl.text = block_reason.left(5).to_upper()
				cd_lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.56, 0.98))
			elif is_queued:
				cd_badge.visible = true
				cd_lbl.text = "GO!" if not in_reach else "NEXT"
				cd_lbl.add_theme_color_override("font_color", Color("#FFE28A") if not in_reach else Color(0.42, 0.96, 1.0, 0.98))
			else:
				cd_badge.visible = false
				cd_lbl.text = ""
		if is_instance_valid(icons_row):
			# Category & Type icons live permanently on the bottom-right edge (always visible even on cooldown!)
			icons_row.visible = true
		_apply_auto_fit_move_font(entry)

		var usable_base := player_battler.can_use_move(mv)
		var is_se := bool(entry.get("is_super_effective", false))
		btn.set_meta("card_is_se", is_se)
		btn.set_meta("card_on_cd", on_numeric_cd)
		btn.set_meta("card_cd_ratio", cd_ratio)
		btn.set_meta("card_is_queued", is_queued)
		btn.disabled = not usable_base
		entry["ready_glow_active"] = false
		var visual_state_key := ""
		if is_choice_locked_out:
			visual_state_key = "locked"
		elif not usable_base:
			visual_state_key = "disabled"
		elif is_queued:
			visual_state_key = "queued"
		elif not in_reach:
			visual_state_key = "oor"
		else:
			entry["ready_glow_active"] = true
			visual_state_key = "ready_se" if is_se else "ready"
		# Only re-apply carved-basalt stylebox when visual state actually changes (zero per-frame legacy overrides!)
		if str(entry.get("visual_state_key", "")) != visual_state_key:
			entry["visual_state_key"] = visual_state_key
			match visual_state_key:
				"locked":
					btn.modulate = Color(0.68, 0.70, 0.76, 0.88)
					btn.add_theme_stylebox_override("normal", _make_btn_style(Color("#15161B"), Color("#4E3C2A")))
				"disabled":
					btn.modulate = Color.WHITE
					btn.add_theme_stylebox_override("normal", _make_btn_style(Color("#15161B"), Color("#5C4630")))
				"queued":
					btn.modulate = Color.WHITE
					btn.add_theme_stylebox_override("normal", _make_btn_style(Color("#1A1B20").lerp(Color("#244252"), 0.25), Color("#F4A236")))
				"oor":
					btn.modulate = Color(0.82, 0.84, 0.88, 0.90)
					btn.add_theme_stylebox_override("normal", _make_btn_style(Color("#17181D"), Color("#684E34")))
				_:
					btn.modulate = Color.WHITE
					var ready_bg := Color("#1A1B20").lerp(t_col.darkened(0.66), 0.20)
					var ready_border := Color("#F4A236") if is_se else Color("#8C6239").lerp(Color("#D49B46"), 0.34)
					var ready_sb := _make_btn_style(ready_bg, ready_border)
					btn.add_theme_stylebox_override("normal", ready_sb)
		if is_instance_valid(lock_panel):
			lock_panel.visible = is_choice_locked_out


func is_move_ready_and_in_reach(index: int) -> bool:
	if index < 0 or index >= _move_buttons.size():
		return false
	return bool(_move_buttons[index].get("ready_glow_active", false))


func is_move_cooldown_fill_visible(index: int) -> bool:
	if index < 0 or index >= _move_buttons.size():
		return false
	var cd_ov: Control = _move_buttons[index].get("cd_overlay") as Control
	return is_instance_valid(cd_ov) and cd_ov.visible


func is_move_choice_locked(index: int) -> bool:
	if index < 0 or index >= _move_buttons.size():
		return false
	var lp: PanelContainer = _move_buttons[index].get("lock_panel") as PanelContainer
	return is_instance_valid(lp) and lp.visible


func get_move_prompt_pill(index: int) -> InputPromptPill:
	if index < 0 or index >= _move_buttons.size():
		return null
	return _move_buttons[index].get("prompt_pill") as InputPromptPill


func set_extinction_catch_notice(active: bool, text: String = "EXTINCTION RULE: ZONE ENCOUNTER USED") -> void:
	if not is_instance_valid(_extinction_notice_panel) or not is_instance_valid(_extinction_notice_label):
		return
	_extinction_notice_panel.visible = active
	if active:
		_extinction_notice_label.text = text if not text.is_empty() else "EXTINCTION RULE: ZONE ENCOUNTER USED"


func is_extinction_notice_visible() -> bool:
	return is_instance_valid(_extinction_notice_panel) and _extinction_notice_panel.visible


func get_extinction_notice_text() -> String:
	return _extinction_notice_label.text if is_instance_valid(_extinction_notice_label) else ""


func is_weather_badge_visible() -> bool:
	return _weather_panel != null and _weather_panel.visible


func is_terrain_badge_visible() -> bool:
	return _terrain_panel != null and _terrain_panel.visible


func is_side_hazards_badge_visible(side: String) -> bool:
	var box: HBoxContainer = _player_hazards_box if side == "player" else _enemy_hazards_box
	if not is_instance_valid(box):
		return false
	for child in box.get_children():
		if not child.is_queued_for_deletion():
			return true
	return false


func get_move_button(index: int) -> Button:
	if index < 0 or index >= _move_buttons.size():
		return null
	return _move_buttons[index]["button"]


func get_active_battle_format() -> int:
	if is_instance_valid(_pb_engine):
		return _pb_engine.battle_format
	return BattleConfig.BattleFormat.SINGLES_1V1


func get_trio_boss_segment_count() -> int:
	if is_instance_valid(_pb_engine) and _pb_engine.is_story_trio_boss():
		return _pb_engine.enemy_fighters.size()
	return 0


func _apply_auto_fit_move_font(entry: Dictionary) -> void:
	## Auto-fits move card label font (7 -> 6 -> 5px) across the full spacious 57px middle row!
	var btn := entry.get("button") as Button
	if not is_instance_valid(btn):
		return
	var f := MesozoicUIStyle.get_title_font()
	if f == null:
		f = _active_font()
	if f == null:
		return
	var btn_w := maxf(btn.custom_minimum_size.x, btn.size.x)
	var avail_w := maxf(46.0, btn_w - 8.6)
	var chosen_fs := 5
	for fs in [7, 6, 5]:
		var tw := f.get_string_size(btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if tw <= avail_w:
			chosen_fs = fs
			break
	btn.add_theme_font_size_override("font_size", chosen_fs)
	var title_lbl := entry.get("title_label") as Label
	if is_instance_valid(title_lbl):
		title_lbl.add_theme_font_size_override("font_size", chosen_fs)
	entry["fitted_font_size"] = chosen_fs
	entry["label_fits_unclipped"] = f.get_string_size(btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, chosen_fs).x <= avail_w + 0.5


func get_move_cooldown_timer_text(index: int) -> String:
	if index < 0 or index >= _move_buttons.size():
		return ""
	var c_lbl_entry := _move_buttons[index].get("cd_center_label") as Label
	if is_instance_valid(c_lbl_entry) and c_lbl_entry.visible and not c_lbl_entry.text.is_empty():
		return c_lbl_entry.text
	var btn := _move_buttons[index].get("button") as Button
	if is_instance_valid(btn):
		var c_lbl := btn.find_child("CooldownCenterLabel", true, false) as Label
		if is_instance_valid(c_lbl) and c_lbl.visible and not c_lbl.text.is_empty():
			return c_lbl.text
	var cd_badge := _move_buttons[index].get("cd_badge") as PanelContainer
	var cd_lbl := _move_buttons[index].get("cd_label") as Label
	if not is_instance_valid(cd_badge) or not cd_badge.visible or not is_instance_valid(cd_lbl):
		return ""
	return cd_lbl.text


func is_move_badge_clear_of_title(index: int) -> bool:
	if index < 0 or index >= _move_buttons.size():
		return false
	var entry: Dictionary = _move_buttons[index]
	var eff_p := entry.get("eff_panel") as Control
	var key_b := entry.get("key_badge") as Control
	var cd_b := entry.get("cd_badge") as Control
	var eff_ok := (not is_instance_valid(eff_p)) or (not eff_p.visible) or (eff_p.offset_top >= 1.5 and eff_p.offset_bottom <= 8.0)
	var key_ok := (not is_instance_valid(key_b)) or (key_b.offset_top >= 1.5 and key_b.offset_bottom <= 8.0)
	var cd_ok := (not is_instance_valid(cd_b)) or (not cd_b.visible) or (cd_b.offset_top >= 1.5 and cd_b.offset_bottom <= 8.0)
	return eff_ok and key_ok and cd_ok


func is_move_label_fitting(index: int) -> bool:
	if index < 0 or index >= _move_buttons.size():
		return false
	return bool(_move_buttons[index].get("label_fits_unclipped", false))


func get_move_button_font_size(index: int) -> int:
	if index < 0 or index >= _move_buttons.size():
		return 0
	return int(_move_buttons[index].get("fitted_font_size", 5))


func _make_btn_style(bg: Color, border: Color, recessed: bool = false) -> StyleBox:
	return MesozoicUIStyle.make_chamfered_card_9slice(bg, border, 3, 1, 1, recessed)


func get_center_medallion() -> PanelContainer:
	return _center_medallion


func get_field_effect_button() -> Button:
	return _field_effect_btn


func is_field_effect_tab_visible() -> bool:
	return is_instance_valid(_field_effect_btn) and _field_effect_btn.visible


func has_move_card_icons(index: int) -> bool:
	if index < 0 or index >= _move_buttons.size():
		return false
	var ti := _move_buttons[index].get("type_icon") as TextureRect
	var ci := _move_buttons[index].get("cat_icon") as TextureRect
	return is_instance_valid(ti) and ti.texture != null and is_instance_valid(ci) and ci.texture != null


func set_field_effect(field_id: String, show_rules: bool = false) -> void:
	_active_field_id = field_id.strip_edges().to_lower()
	var meta := FieldEffectManager.get_field_meta(_active_field_id)
	if not is_instance_valid(_field_effect_btn):
		return
	if meta.is_empty():
		_field_effect_btn.visible = false
		if is_instance_valid(_field_rules_panel):
			_field_rules_panel.visible = false
		return

	var badge_txt := "%s [F]" % str(meta.get("badge_text", _active_field_id.to_upper()))
	_field_effect_btn.text = badge_txt
	var bg_col: Color = (meta.get("bg", Color(0.11, 0.08, 0.07, 0.95)) as Color).lerp(Color(0.085, 0.092, 0.125, 0.96), 0.35)
	var acc_col: Color = meta.get("accent", Color("#E4A846")) as Color
	_field_effect_btn.icon = get_field_mini_icon(_active_field_id, acc_col)
	# Badge starts as a text button. Keep the pixel icon crisp once assigned.
	_field_effect_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tab_sb := StyleBoxFlat.new()
	tab_sb.bg_color = bg_col
	tab_sb.border_color = acc_col.lerp(Color(0.84, 0.66, 0.34), 0.35)
	tab_sb.border_width_left = 1
	tab_sb.border_width_right = 1
	tab_sb.border_width_top = 0
	tab_sb.border_width_bottom = 2
	tab_sb.corner_radius_top_left = 0
	tab_sb.corner_radius_top_right = 0
	tab_sb.corner_radius_bottom_left = 4
	tab_sb.corner_radius_bottom_right = 4
	tab_sb.anti_aliasing = true
	tab_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.44)
	tab_sb.shadow_size = 3
	tab_sb.shadow_offset = Vector2(0.0, 1.0)
	tab_sb.content_margin_left = 5
	tab_sb.content_margin_right = 5
	tab_sb.content_margin_top = 1
	tab_sb.content_margin_bottom = 1
	var tab_hover := tab_sb.duplicate() as StyleBoxFlat
	tab_hover.bg_color = bg_col.lightened(0.14)
	tab_hover.border_color = acc_col.lightened(0.24)
	var tab_press := tab_sb.duplicate() as StyleBoxFlat
	tab_press.bg_color = bg_col.darkened(0.10)
	_field_effect_btn.add_theme_stylebox_override("normal", tab_sb)
	_field_effect_btn.add_theme_stylebox_override("hover", tab_hover)
	_field_effect_btn.add_theme_stylebox_override("pressed", tab_press)
	_field_effect_btn.visible = true

	if is_instance_valid(_field_rules_title) and is_instance_valid(_field_rules_body) and is_instance_valid(_field_rules_panel):
		_field_rules_title.text = "%s — ACTIVE FIELD RULES" % str(meta.get("name", _active_field_id.to_upper()))
		_field_rules_title.add_theme_color_override("font_color", acc_col.lightened(0.24))
		var lines: Array = meta.get("rules", []) as Array
		_field_rules_body.text = "\n".join(PackedStringArray(lines))
		_field_rules_panel.add_theme_stylebox_override("panel", _make_carved_basalt_style(Color(0.072, 0.080, 0.110, 0.96), acc_col.lerp(Color(0.84, 0.66, 0.34), 0.30), 4, 8, 4))
		_field_rules_panel.visible = show_rules


func toggle_field_rules_drawer(force_state: int = -1) -> bool:
	if not is_instance_valid(_field_rules_panel) or _active_field_id.is_empty():
		return false
	var prev_vis := _field_rules_panel.visible
	if force_state == 0:
		_field_rules_panel.visible = false
	elif force_state == 1:
		_field_rules_panel.visible = true
	else:
		_field_rules_panel.visible = not _field_rules_panel.visible
	if _field_rules_panel.visible != prev_vis:
		field_rules_toggled.emit(_field_rules_panel.visible)
	return _field_rules_panel.visible


func fade_out_encounter_banner(duration_sec: float = 0.20) -> void:
	## Cleanly fades out the upper "Wild [Species] (Lv.X) appeared!" encounter banner on Poké Ball throw
	## so it never lingers behind the "Gotcha!" catch confirmation celebration.
	encounter_banner_fade_requested.emit(duration_sec)


func reset_bottom_bar() -> void:
	## Restores the bottom command/move bar cleanly to its default anchored position,
	## full opacity, visibility, and interactive state (used at battle start or failed throw).
	_bottom_bar_hidden_for_catch = false
	if is_instance_valid(_bottom_bar_tween):
		_bottom_bar_tween.kill()
		_bottom_bar_tween = null
	if is_instance_valid(_collapse_tween):
		_collapse_tween.kill()
		_collapse_tween = null
	if is_instance_valid(_bottom_center):
		_bottom_center.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		_bottom_center.offset_top = BOTTOM_CENTER_BASE_OFFSET_TOP
		_bottom_center.offset_bottom = BOTTOM_CENTER_BASE_OFFSET_BOTTOM
		_bottom_center.modulate = Color.WHITE
		_bottom_center.visible = not turn_based_mode_active
	if is_instance_valid(_bottom_dock_panel):
		_bottom_dock_panel.modulate = Color.WHITE
		_bottom_dock_panel.visible = true
		_bottom_dock_panel.mouse_filter = Control.MOUSE_FILTER_STOP


func hide_bottom_bar_for_catch_celebration(duration_sec: float = 0.20) -> void:
	## Tweens the bottom command/move bar cleanly out of frame when "Gotcha! <Species> was caught!"
	## triggers: fade modulate:a -> 0.0 and slide position.y down by 40px over 0.2s (QUAD / EASE_OUT),
	## disabling interaction immediately and hiding on finish.
	if _bottom_bar_hidden_for_catch and (not is_instance_valid(_bottom_center) or not _bottom_center.visible):
		return
	_bottom_bar_hidden_for_catch = true
	clear_dock_inspect()
	toggle_orb_wheel(0)
	if is_instance_valid(_collapse_tween):
		_collapse_tween.kill()
		_collapse_tween = null
	if is_instance_valid(_bottom_bar_tween):
		_bottom_bar_tween.kill()
		_bottom_bar_tween = null
	if is_instance_valid(_bottom_dock_panel):
		_bottom_dock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not is_instance_valid(_bottom_center):
		return
	var base_y: float = _bottom_center.position.y
	if _bottom_center.offset_top != BOTTOM_CENTER_BASE_OFFSET_TOP:
		# Ensure slide target is always anchored cleanly relative to resting position
		var parent_ctrl := _bottom_center.get_parent() as Control
		if is_instance_valid(parent_ctrl):
			base_y = parent_ctrl.size.y + BOTTOM_CENTER_BASE_OFFSET_TOP
	var target_y: float = base_y + CATCH_CELEBRATION_SLIDE_Y
	if duration_sec <= 0.0 or not is_inside_tree():
		_bottom_center.position.y = target_y
		_bottom_center.modulate.a = 0.0
		_bottom_center.visible = false
		return
	_bottom_bar_tween = create_tween()
	_bottom_bar_tween.set_parallel(true)
	_bottom_bar_tween.tween_property(_bottom_center, "modulate:a", 0.0, duration_sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_bottom_bar_tween.tween_property(_bottom_center, "position:y", target_y, duration_sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_bottom_bar_tween.chain().tween_callback(func() -> void:
		if _bottom_bar_hidden_for_catch and is_instance_valid(_bottom_center):
			_bottom_center.visible = false
	)


func is_bottom_bar_hidden_for_catch() -> bool:
	return _bottom_bar_hidden_for_catch


func get_bottom_command_center() -> CenterContainer:
	return _bottom_center


func set_capture_sequence_active(active: bool) -> void:
	## Cleanly dims & disables the bottom command dock during active CaptureSequence throw/shakes
	## so catch narration never clashes visually with move cards or PRML/DDG/GRD buttons!
	## Restores default bar position, alpha, and visibility cleanly when active becomes false.
	if active:
		fade_out_encounter_banner(0.20)
		clear_dock_inspect()
		toggle_orb_wheel(0)
		if is_instance_valid(_bottom_dock_panel):
			_bottom_dock_panel.modulate = Color(0.48, 0.50, 0.56, 0.42)
			_bottom_dock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		reset_bottom_bar()


func toggle_orb_wheel(force_state: int = -1) -> bool:
	if not is_instance_valid(_orb_wheel_panel) or not is_instance_valid(_orb_wheel_row):
		return false
	_orb_wheel_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	var prev_vis := _orb_wheel_panel.visible
	var show_it: bool = (force_state == 1) if force_state >= 0 else (not _orb_wheel_panel.visible)
	if show_it:
		clear_dock_inspect()
		for ch in _orb_wheel_row.get_children():
			_orb_wheel_row.remove_child(ch)
			ch.queue_free()
		var orbs := CaptureSystem.get_available_orbs()
		if orbs.is_empty():
			var empty_l := Label.new()
			empty_l.text = "NO POKEBALLS IN BAG"
			_style_hud_label(empty_l, 5, Color("#E89A8A"))
			_orb_wheel_row.add_child(empty_l)
			if is_instance_valid(_orb_wheel_center):
				_orb_wheel_center.offset_top = -66
				_orb_wheel_center.offset_bottom = -44
		else:
			var max_per_row: int = 5 if orbs.size() <= 5 else (6 if orbs.size() <= 12 else 7)
			var row_count: int = int(ceil(float(orbs.size()) / float(max_per_row)))
			if is_instance_valid(_orb_wheel_center):
				var tray_h: float = 24.0 + float(maxi(0, row_count - 1)) * 18.0
				_orb_wheel_center.offset_bottom = -44
				_orb_wheel_center.offset_top = -44.0 - tray_h
			var cur_hb: HBoxContainer = null
			for i in range(orbs.size()):
				if i % max_per_row == 0:
					cur_hb = HBoxContainer.new()
					cur_hb.alignment = BoxContainer.ALIGNMENT_CENTER
					cur_hb.add_theme_constant_override("separation", 3)
					_orb_wheel_row.add_child(cur_hb)
				var od: Dictionary = orbs[i]
				var oid := str(od["orb_id"])
				var b := Button.new()
				b.name = "BallBtn_%s" % PokeBallDatabase.normalize_ball_id(oid)
				b.process_mode = Node.PROCESS_MODE_ALWAYS
				b.focus_mode = Control.FOCUS_NONE
				b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
				var short_ball := str(od.get("short_name", PokeBallDatabase.get_short_name(oid)))
				var c_pct: int = int(catch_chance_provider.call(oid)) if catch_chance_provider.is_valid() else -1
				b.text = "%s x%d  %d%%" % [short_ball, int(od["count"]), c_pct] if c_pct >= 0 else ("%s x%d" % [short_ball, int(od["count"])])
				b.icon = PokeBallDatabase.get_ball_icon(oid, 10, false)
				b.expand_icon = false
				b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				b.add_theme_constant_override("h_separation", 2)
				b.add_theme_font_size_override("font_size", 5)
				if _active_font() != null:
					b.add_theme_font_override("font", _active_font())
				var col: Color = od["color"] as Color
				var rate_col: Color = CaptureSystem.get_catch_chance_color(c_pct) if c_pct >= 0 else Color(0.98, 0.96, 0.90)
				b.add_theme_stylebox_override("normal", _make_carved_basalt_style(Color("#1A1B20"), col.lerp(Color("#8C6239"), 0.45), 3, 4, 2))
				b.add_theme_stylebox_override("hover", _make_carved_basalt_style(Color("#252730"), Color("#FFE28A"), 3, 4, 2))
				b.add_theme_stylebox_override("pressed", _make_carved_basalt_style(Color("#362816"), Color("#F4A236"), 3, 4, 2))
				b.add_theme_color_override("font_color", rate_col)
				var cap_id := oid
				b.pressed.connect(func() -> void:
					_orb_wheel_panel.visible = false
					ball_wheel_toggled.emit(false)
					orb_selected_for_throw.emit(cap_id)
				)
				cur_hb.add_child(b)
	_orb_wheel_panel.visible = show_it
	if show_it != prev_vis:
		ball_wheel_toggled.emit(show_it)
	return _orb_wheel_panel.visible


# ==============================================================================
# Carved-Bronze Ability Activation Toast ([ABILITY NAME] on creature's side!)
# ==============================================================================
var _ability_toast_panels: Dictionary = {}
var _ability_toast_tweens: Dictionary = {}
var _triple_boss_hud_active: bool = false
var _player_toast_min_y: float = 30.0
var _enemy_toast_min_y: float = 45.0


func set_side_toast_clearance_y(player_y: float, enemy_y: float) -> void:
	_player_toast_min_y = maxf(30.0, player_y)
	_enemy_toast_min_y = maxf(45.0, enemy_y)
	var prml_host := _root.get_node_or_null("PrimalBadgeMarginHost") as MarginContainer if is_instance_valid(_root) else null
	if is_instance_valid(prml_host):
		var p_toast := _ability_toast_panels.get("player", null) as PanelContainer
		var p_toast_vis := is_instance_valid(p_toast) and p_toast.visible
		var target_top := maxf(44.0, p_toast.position.y + p_toast.size.y + 3.0) if p_toast_vis else maxf(34.0, _player_toast_min_y + 1.0)
		prml_host.offset_top = target_top
		prml_host.offset_bottom = target_top + 16.0
	if not _triple_boss_hud_active:
		var pp: PanelContainer = _ability_toast_panels.get("player", null) as PanelContainer
		if is_instance_valid(pp) and pp.visible:
			pp.position.y = get_center_banner_clearance(Rect2(10.0, _player_toast_min_y, pp.size.x, pp.size.y))
		var ep: PanelContainer = _ability_toast_panels.get("enemy", null) as PanelContainer
		if is_instance_valid(ep) and ep.visible:
			ep.position.y = get_center_banner_clearance(Rect2(374.0 - maxf(68.0, ep.size.x), _enemy_toast_min_y, ep.size.x, ep.size.y))


func get_center_banner_clearance(rect: Rect2) -> float:
	if not is_instance_valid(_top_banner_stack) or not is_instance_valid(_root):
		return rect.position.y
	var root_origin := _root.get_global_rect().position
	for child in _top_banner_stack.get_children():
		var banner := child as Control
		if banner == null or not banner.visible or banner.size.x <= 0.0 or banner.size.y <= 0.0:
			continue
		if banner == _battle_toast_slot and not banner.get_children().any(func(node: Node) -> bool:
			return node is Control and (node as Control).visible
		):
			continue
		var bounds := banner.get_global_rect()
		bounds.position -= root_origin
		if bounds.grow(2.0).intersects(rect):
			rect.position.y = bounds.end.y + 2.0
	return rect.position.y


func show_ability_proc_toast(is_player_side: bool, ability_name: String, accent_color: Color = Color("#F4A236"), detail_text: String = "") -> PanelContainer:
	## Displays a compact carved-bronze [ABILITY NAME] proc toast on the creature's side of the HUD
	## with a subtle elemental glint pip and clean slide-in / fade-out animation (0 StyleBoxFlat).
	var clean_name := ability_name.strip_edges().to_upper()
	if clean_name.is_empty():
		return null
	var side_key := "player" if is_player_side else "enemy"
	var panel: PanelContainer = _ability_toast_panels.get(side_key, null) as PanelContainer
	if not is_instance_valid(panel):
		panel = PanelContainer.new()
		panel.name = "PlayerAbilityProcToast" if is_player_side else "EnemyAbilityProcToast"
		panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.z_index = 42
		panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5, 2))
		var hb := HBoxContainer.new()
		hb.name = "ToastRow"
		hb.add_theme_constant_override("separation", 3)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(hb)

		var pip := ColorRect.new()
		pip.name = "GlintPip"
		pip.custom_minimum_size = Vector2(4.0, 4.0)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(pip)

		var lbl := Label.new()
		lbl.name = "AbilityNameLabel"
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_hud_label(lbl, 6, Color("#FFE28A"))
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.max_lines_visible = 2
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		hb.add_child(lbl)

		var host_parent: Node = _top_banner_stack.get_parent() if is_instance_valid(_top_banner_stack) else self
		host_parent.add_child(panel)
		_ability_toast_panels[side_key] = panel

	var pip_node := panel.get_node_or_null("ToastRow/GlintPip") as ColorRect
	if is_instance_valid(pip_node):
		pip_node.color = accent_color.lightened(0.22)
	var lbl_node := panel.get_node_or_null("ToastRow/AbilityNameLabel") as Label
	if is_instance_valid(lbl_node):
		var clean_detail := detail_text.strip_edges().to_upper()
		# Deduplicate redundant ability detail prefixes (e.g. "SAND STREAM · SAND STREAM!" or "DROUGHT · DROUGHT: HARSH SUN!")
		if clean_detail.begins_with(clean_name + ":"):
			clean_detail = clean_detail.substr(clean_name.length() + 1).strip_edges()
		elif clean_detail == clean_name or clean_detail == (clean_name + "!"):
			clean_detail = ""
		lbl_node.text = "[%s]" % clean_name if clean_detail.is_empty() else "[%s · %s]" % [clean_name, clean_detail]
		var label_width := lbl_node.get_theme_font("font").get_string_size(lbl_node.text, HORIZONTAL_ALIGNMENT_LEFT, -1, lbl_node.get_theme_font_size("font_size")).x
		lbl_node.custom_minimum_size.x = minf(148.0, ceilf(label_width) + 1.0)
		lbl_node.add_theme_color_override("font_color", accent_color.lerp(Color("#FFF6DC"), 0.72))

	# Anchor cleanly below the creature's HP plate (left for player, right below utility buttons for enemy)
	panel.reset_size()
	var base_x := 10.0 if is_player_side else (374.0 - maxf(68.0, panel.get_combined_minimum_size().x))
	var base_y := (90.0 if turn_based_mode_active else 61.0) if _triple_boss_hud_active else (_player_toast_min_y if is_player_side else _enemy_toast_min_y)
	base_y = get_center_banner_clearance(Rect2(base_x, base_y, panel.size.x, panel.size.y))
	var slide_from_x := base_x
	if TrainerSettings == null or not TrainerSettings.calm_camera:
		slide_from_x += -10.0 if is_player_side else 10.0
	panel.position = Vector2(slide_from_x, base_y)
	panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	panel.visible = true

	var old_tw: Tween = _ability_toast_tweens.get(side_key, null) as Tween
	if is_instance_valid(old_tw):
		old_tw.kill()
	if is_inside_tree():
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(panel, "position:x", base_x, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(panel, "modulate:a", 1.0, 0.14)
		tw.chain().tween_interval(1.55)
		tw.chain().tween_property(panel, "modulate:a", 0.0, 0.22)
		tw.chain().tween_callback(func() -> void:
			if is_instance_valid(panel):
				panel.visible = false
		)
		_ability_toast_tweens[side_key] = tw
	else:
		panel.position.x = base_x
		panel.modulate.a = 1.0
	return panel


func get_visible_ability_toast_rect(is_player_side: bool) -> Rect2:
	var side_key := "player" if is_player_side else "enemy"
	var panel := _ability_toast_panels.get(side_key) as PanelContainer
	if is_instance_valid(panel) and panel.visible and panel.modulate.a > 0.05:
		return panel.get_rect()
	return Rect2()


func is_ability_proc_toast_visible(is_player_side: bool) -> bool:
	var side_key := "player" if is_player_side else "enemy"
	var p: PanelContainer = _ability_toast_panels.get(side_key, null) as PanelContainer
	return is_instance_valid(p) and p.visible


func clear_ability_proc_toasts() -> void:
	for k in _ability_toast_tweens.keys():
		var tw: Tween = _ability_toast_tweens.get(k, null) as Tween
		if is_instance_valid(tw):
			tw.kill()
	_ability_toast_tweens.clear()
	for k2 in _ability_toast_panels.keys():
		var p: PanelContainer = _ability_toast_panels.get(k2, null) as PanelContainer
		if is_instance_valid(p):
			p.visible = false
			p.modulate.a = 0.0

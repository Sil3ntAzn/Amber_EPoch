class_name BattleHUD
extends CanvasLayer

## Battle HUD displaying move action buttons (disabled whenever player_battler.can_use_move()
## returns false), top Field Status Strip (Player/Enemy Entry Hazards + Weather & Terrain
## countdown badges), and live per-battler Status & Held Item badge rows.

signal move_selected(move_data: MoveVFXData)
signal primal_awaken_requested
signal swap_wheel_requested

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
var _badges_margin: MarginContainer = null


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
	_unbind_battler(_player_battler, true)
	_unbind_battler(_enemy_battler, false)


func bind_pb_engine(engine: PBRankedArenaEngine) -> void:
	_pb_engine = engine
	_refresh_match_timer()
	refresh_move_buttons()


func _refresh_match_timer() -> void:
	if not is_instance_valid(_timer_panel) or not is_instance_valid(_timer_label):
		return
	if _pb_engine == null or not is_instance_valid(_pb_engine) or not _pb_engine.battle_active:
		_timer_panel.visible = false
		return
	_timer_panel.visible = true
	if is_instance_valid(_badges_margin):
		_badges_margin.offset_top = 63 if _pb_engine.is_doubles() else 51
	var rem: float = maxf(0.0, _pb_engine.match_time_left)
	var mins: int = int(rem) / 60
	var secs: int = int(rem) % 60
	var fmt_tag := "2v2 " if _pb_engine.is_doubles() else ""
	if _pb_engine.is_sudden_death:
		_timer_label.text = "⚡ %sSD %02d:%02d x%.1f" % [fmt_tag, mins, secs, _pb_engine.sudden_death_multiplier]
		_timer_panel.add_theme_stylebox_override("panel", _make_badge_style(Color(0.32, 0.05, 0.07, 0.96), Color(1.0, 0.34, 0.24)))
		_timer_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.44))
	else:
		_timer_label.text = "%s⏱ %02d:%02d" % [fmt_tag, mins, secs]
		_timer_panel.add_theme_stylebox_override("panel", _make_badge_style(Color(0.05, 0.08, 0.14, 0.94), Color(1.0, 0.78, 0.22) if _pb_engine.is_doubles() else Color(0.24, 0.86, 0.98)))
		_timer_label.add_theme_color_override("font_color", Color(0.98, 0.94, 0.82) if _pb_engine.is_doubles() else Color(0.86, 0.96, 1.0))


func _process(delta: float) -> void:
	_refresh_match_timer()
	refresh_move_buttons()
	if _weather_time_left > 0.0 and _weather_panel != null and _weather_panel.visible:
		_weather_time_left = maxf(0.0, _weather_time_left - delta)
		_update_weather_label_text(GameState.active_weather)
	if _terrain_time_left > 0.0 and _terrain_panel != null and _terrain_panel.visible:
		_terrain_time_left = maxf(0.0, _terrain_time_left - delta)
		_update_terrain_label_text(GameState.active_terrain)


func _unhandled_input(event: InputEvent) -> void:
	if player_battler == null or not is_instance_valid(player_battler):
		return
	var primal_pressed := (InputMap.has_action("primal_awaken") and event.is_action_pressed("primal_awaken"))
	if not primal_pressed and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_R:
			primal_pressed = true
	if primal_pressed and player_battler.can_primal_awaken():
		get_viewport().set_input_as_handled()
		primal_awaken_requested.emit()
		return
	var move_actions: Array[String] = ["move_1", "move_2", "move_3", "move_4"]
	for i in range(move_actions.size()):
		var act := move_actions[i]
		if InputMap.has_action(act) and event.is_action_pressed(act):
			if i == 0 and player_battler.should_use_struggle():
				var strg := player_battler.get_struggle_move()
				if strg != null and player_battler.can_use_move(strg):
					get_viewport().set_input_as_handled()
					move_selected.emit(strg)
					return
			if i < _move_buttons.size():
				var mv: MoveVFXData = _move_buttons[i]["move"] as MoveVFXData
				if mv != null and player_battler.can_use_move(mv):
					get_viewport().set_input_as_handled()
					move_selected.emit(mv)
					return


func _active_font() -> Font:
	return hud_font if hud_font != null else pixel_font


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
	var clamped: float = clampf(charge, 0.0, 100.0)
	if is_instance_valid(_primal_progress):
		_primal_progress.value = clamped
	if is_instance_valid(_primal_label):
		if is_awakened:
			_primal_label.text = "⚡ PRIMAL OVERCLOCK ACTIVE (1.25x)"
			_primal_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.30))
		elif clamped >= 100.0:
			_primal_label.text = "⚡ PRIMAL READY! 100%"
			_primal_label.add_theme_color_override("font_color", Color(0.32, 0.98, 1.0))
		else:
			_primal_label.text = "PRIMAL CHARGE %d%%" % int(round(clamped))
			_primal_label.add_theme_color_override("font_color", Color(0.84, 0.90, 0.98))
	if is_instance_valid(_primal_btn):
		var ready_now: bool = (not is_awakened) and clamped >= 100.0
		_primal_btn.disabled = not ready_now
		_primal_btn.text = "★ AWAKENED" if is_awakened else ("AWAKEN!" if ready_now else "PRIMAL")
		var border := Color(1.0, 0.82, 0.24) if (ready_now or is_awakened) else Color(0.35, 0.44, 0.56)
		var bg := Color(0.34, 0.20, 0.06) if ready_now else (Color(0.24, 0.16, 0.06) if is_awakened else Color(0.10, 0.13, 0.18))
		_primal_btn.add_theme_stylebox_override("normal", _make_badge_style(bg, border))
		if is_instance_valid(_primal_prompt_pill):
			_primal_prompt_pill.visible = not is_awakened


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
	add_child(_root)

	# Default status/item/stage badge holders below the left & right HP bars
	_badges_margin = MarginContainer.new()
	_badges_margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_badges_margin.offset_top = 51
	_badges_margin.offset_bottom = 96
	_badges_margin.add_theme_constant_override("margin_left", 6)
	_badges_margin.add_theme_constant_override("margin_right", 6)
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

	# Top-center PB Ranked Match Timer & Sudden Death Banner (sits cleanly left of top-right toggles)
	var timer_center := CenterContainer.new()
	timer_center.set_anchors_preset(Control.PRESET_TOP_WIDE)
	timer_center.offset_top = 2
	timer_center.offset_bottom = 14
	timer_center.offset_left = 72
	timer_center.offset_right = -132
	timer_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(timer_center)

	_timer_panel = PanelContainer.new()
	_timer_panel.name = "MatchTimerPanel"
	_timer_panel.visible = false
	_timer_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer_panel.add_theme_stylebox_override("panel", _make_badge_style(Color(0.05, 0.08, 0.14, 0.94), Color(0.24, 0.86, 0.98)))
	timer_center.add_child(_timer_panel)

	_timer_label = Label.new()
	_timer_label.text = "⏱ 01:30"
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_hud_label(_timer_label, 6, Color(0.86, 0.96, 1.0))
	_timer_panel.add_child(_timer_label)

	# Extinction Mode First-Encounter-Per-Zone Notice Banner
	var ext_center := CenterContainer.new()
	ext_center.set_anchors_preset(Control.PRESET_TOP_WIDE)
	ext_center.offset_top = 24
	ext_center.offset_bottom = 40
	ext_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(ext_center)

	_extinction_notice_panel = PanelContainer.new()
	_extinction_notice_panel.visible = false
	_extinction_notice_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_extinction_notice_panel.add_theme_stylebox_override(
		"panel",
		_make_badge_style(Color(0.24, 0.05, 0.07, 0.94), Color(1.0, 0.34, 0.28))
	)
	ext_center.add_child(_extinction_notice_panel)

	_extinction_notice_label = Label.new()
	_extinction_notice_label.text = "EXTINCTION RULE: ZONE ENCOUNTER USED"
	_extinction_notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_hud_label(_extinction_notice_label, 7, Color(1.0, 0.80, 0.72))
	_extinction_notice_panel.add_child(_extinction_notice_label)

	# Primal Awakening Charge Strip (sits cleanly between Utility Row and Move Bar with zero overlap)
	var primal_margin := MarginContainer.new()
	primal_margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	primal_margin.offset_top = -57
	primal_margin.offset_bottom = -42
	primal_margin.add_theme_constant_override("margin_left", 8)
	primal_margin.add_theme_constant_override("margin_right", 8)
	primal_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(primal_margin)

	_primal_bar_panel = PanelContainer.new()
	_primal_bar_panel.name = "PrimalChargeStrip"
	_primal_bar_panel.add_theme_stylebox_override("panel", _make_badge_style(Color(0.06, 0.08, 0.14, 0.92), Color(0.24, 0.78, 0.96)))
	primal_margin.add_child(_primal_bar_panel)

	var p_row := HBoxContainer.new()
	p_row.add_theme_constant_override("separation", 6)
	_primal_bar_panel.add_child(p_row)

	_primal_label = Label.new()
	_primal_label.text = "PRIMAL CHARGE 0%"
	_primal_label.custom_minimum_size = Vector2(120, 0)
	_style_hud_label(_primal_label, 6, Color(0.84, 0.90, 0.98))
	p_row.add_child(_primal_label)

	_primal_progress = ProgressBar.new()
	_primal_progress.min_value = 0.0
	_primal_progress.max_value = 100.0
	_primal_progress.value = 0.0
	_primal_progress.show_percentage = false
	_primal_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_primal_progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_primal_progress.custom_minimum_size = Vector2(80, 7)
	var pb_bg := StyleBoxFlat.new()
	pb_bg.bg_color = Color(0.12, 0.14, 0.20)
	pb_bg.border_color = Color(0.24, 0.42, 0.56)
	pb_bg.set_border_width_all(1)
	pb_bg.anti_aliasing = false
	var pb_fill := StyleBoxFlat.new()
	pb_fill.bg_color = Color(1.0, 0.72, 0.18)
	pb_fill.anti_aliasing = false
	_primal_progress.add_theme_stylebox_override("background", pb_bg)
	_primal_progress.add_theme_stylebox_override("fill", pb_fill)
	p_row.add_child(_primal_progress)

	_primal_prompt_pill = InputPromptPill.new()
	_primal_prompt_pill.name = "PrimalPromptPill"
	_primal_prompt_pill.configure("primal_awaken", "", Color(1.0, 0.80, 0.24), "R", "RT", true, _active_font())
	p_row.add_child(_primal_prompt_pill)

	_primal_btn = Button.new()
	_primal_btn.name = "PrimalAwakenButton"
	_primal_btn.text = "PRIMAL"
	_primal_btn.disabled = true
	_primal_btn.add_theme_font_size_override("font_size", 6)
	if _active_font() != null:
		_primal_btn.add_theme_font_override("font", _active_font())
	_primal_btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72))
	_primal_btn.add_theme_stylebox_override("normal", _make_badge_style(Color(0.10, 0.13, 0.18), Color(0.35, 0.44, 0.56)))
	_primal_btn.pressed.connect(func() -> void:
		if is_instance_valid(player_battler) and player_battler.can_primal_awaken():
			primal_awaken_requested.emit()
	)
	p_row.add_child(_primal_btn)

	_swap_prompt_pill = InputPromptPill.new()
	_swap_prompt_pill.name = "SwapPromptPill"
	_swap_prompt_pill.configure("tactical_swap", "", Color(0.24, 0.94, 1.0), "TAB", "LB", true, _active_font())
	p_row.add_child(_swap_prompt_pill)

	_hud_swap_btn = Button.new()
	_hud_swap_btn.name = "PartySwapButton"
	_hud_swap_btn.text = "SWAP"
	_hud_swap_btn.add_theme_font_size_override("font_size", 6)
	if _active_font() != null:
		_hud_swap_btn.add_theme_font_override("font", _active_font())
	_hud_swap_btn.add_theme_color_override("font_color", Color(0.72, 0.96, 1.0))
	_hud_swap_btn.add_theme_stylebox_override("normal", _make_badge_style(Color(0.08, 0.18, 0.26), Color(0.24, 0.90, 1.0)))
	_hud_swap_btn.pressed.connect(func() -> void:
		swap_wheel_requested.emit()
	)
	p_row.add_child(_hud_swap_btn)

	# Bottom Move Bar (4 moves cleanly fit across 384px viewport)
	var bottom_margin := MarginContainer.new()
	bottom_margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_margin.offset_top = -39
	bottom_margin.add_theme_constant_override("margin_left", 6)
	bottom_margin.add_theme_constant_override("margin_right", 6)
	bottom_margin.add_theme_constant_override("margin_bottom", 4)
	_root.add_child(bottom_margin)

	_moves_bar = HBoxContainer.new()
	_moves_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_moves_bar.add_theme_constant_override("separation", 4)
	bottom_margin.add_child(_moves_bar)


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
	for t_str in clean_types:
		var t_col: Color = MoveDatabase.TYPE_COLORS.get(t_str, Color(0.75, 0.78, 0.84)) as Color
		var pill := PanelContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var sb := StyleBoxFlat.new()
		sb.bg_color = t_col.darkened(0.68)
		sb.border_color = t_col
		sb.anti_aliasing = false
		sb.set_border_width_all(1)
		sb.content_margin_left = 3 if compact else 4
		sb.content_margin_right = 3 if compact else 4
		sb.content_margin_top = 0
		sb.content_margin_bottom = 0
		pill.add_theme_stylebox_override("panel", sb)

		var lbl := Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.text = str(COMPACT_TYPE_TAGS.get(t_str.to_lower(), t_str.left(3).to_upper())) if compact else t_str.to_upper()
		_style_hud_label(lbl, 5 if compact else 6, t_col.lightened(0.28))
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

	for key in ArenaBattler.STAT_STAGE_KEYS:
		var stage: int = int(stages.get(key, 0))
		if stage == 0:
			continue

		var is_boost := stage > 0
		var accent := Color(0.35, 0.92, 0.68) if is_boost else Color(0.96, 0.42, 0.40)
		var sign_str := "+" if is_boost else ""
		var label_text := "%s%d %s" % [sign_str, stage, str(STAGE_SHORT_LABELS.get(key, key.to_upper()))]

		var pill := PanelContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_theme_stylebox_override("panel", _make_badge_style(accent.darkened(0.72), accent))

		var lbl := Label.new()
		lbl.text = label_text
		_style_hud_label(lbl, 7, accent.lightened(0.25))
		pill.add_child(lbl)

		container.add_child(pill)


func _build_field_status_strip() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 19)
	add_child(margin)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	margin.add_child(row)

	# Left: Player-side entry hazards
	_player_hazards_box = HBoxContainer.new()
	_player_hazards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_player_hazards_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_player_hazards_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player_hazards_box.add_theme_constant_override("separation", 4)
	row.add_child(_player_hazards_box)

	# Center: Active Weather + Terrain badges
	var center_holder := CenterContainer.new()
	center_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(center_holder)

	var center_badges := HBoxContainer.new()
	center_badges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_badges.add_theme_constant_override("separation", 6)
	center_holder.add_child(center_badges)

	_weather_panel = PanelContainer.new()
	_weather_panel.visible = false
	_weather_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_badges.add_child(_weather_panel)

	_weather_label = Label.new()
	_weather_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_hud_label(_weather_label, 8, Color.WHITE)
	_weather_panel.add_child(_weather_label)

	_terrain_panel = PanelContainer.new()
	_terrain_panel.visible = false
	_terrain_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_badges.add_child(_terrain_panel)

	_terrain_label = Label.new()
	_terrain_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_hud_label(_terrain_label, 8, Color.WHITE)
	_terrain_panel.add_child(_terrain_label)

	# Right: Enemy-side entry hazards
	_enemy_hazards_box = HBoxContainer.new()
	_enemy_hazards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_enemy_hazards_box.alignment = BoxContainer.ALIGNMENT_END
	_enemy_hazards_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enemy_hazards_box.add_theme_constant_override("separation", 4)
	row.add_child(_enemy_hazards_box)


func _on_weather_changed(new_weather: int, duration: float) -> void:
	_weather_time_left = maxf(0.0, duration)

	if new_weather == GameState.Weather.NONE:
		_weather_panel.visible = false
		return

	var accent := Color(0.85, 0.85, 0.90)
	match new_weather:
		GameState.Weather.SUN:
			accent = Color(1.0, 0.68, 0.22)
		GameState.Weather.RAIN:
			accent = Color(0.35, 0.72, 1.0)
		GameState.Weather.SANDSTORM:
			accent = Color(0.86, 0.74, 0.44)
		GameState.Weather.SNOW:
			accent = Color(0.72, 0.94, 1.0)

	_weather_panel.add_theme_stylebox_override("panel", _make_badge_style(Color(0.08, 0.10, 0.15, 0.92), accent))
	_weather_label.add_theme_color_override("font_color", accent)
	_update_weather_label_text(new_weather)
	_weather_panel.visible = true


func _update_weather_label_text(weather: int) -> void:
	var title := ""
	match weather:
		GameState.Weather.SUN:
			title = "☀ SUN"
		GameState.Weather.RAIN:
			title = "☂ RAIN"
		GameState.Weather.SANDSTORM:
			title = "◈ SANDSTORM"
		GameState.Weather.SNOW:
			title = "❄ SNOW"
		_:
			return

	if _weather_time_left > 0.1 and _weather_time_left < 900.0:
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

	_terrain_panel.add_theme_stylebox_override("panel", _make_badge_style(Color(0.08, 0.10, 0.15, 0.92), accent))
	_terrain_label.add_theme_color_override("font_color", accent)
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

	if _terrain_time_left > 0.1:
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


func _make_hazard_badge(text: String, accent: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _make_badge_style(Color(0.08, 0.10, 0.15, 0.90), accent))

	var lbl := Label.new()
	lbl.text = text
	_style_hud_label(lbl, 7, accent)
	panel.add_child(lbl)
	return panel


func _make_badge_style(bg: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.anti_aliasing = false
	style.set_border_width_all(1)
	style.set_content_margin_all(3)
	style.content_margin_left = 5
	style.content_margin_right = 5
	return style


func _style_hud_label(lbl: Label, size: int, color: Color) -> void:
	var f := _active_font()
	if f:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)


func _rebuild_move_buttons() -> void:
	_move_buttons.clear()
	if _moves_bar == null:
		return
	for child in _moves_bar.get_children():
		child.queue_free()

	if player_battler == null:
		return

	var f := _active_font()
	for i in range(player_battler.moves.size()):
		var mv: MoveVFXData = player_battler.moves[i]
		if mv == null:
			continue
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 34.0)
		btn.clip_text = true
		var title := mv.display_name if not mv.display_name.is_empty() else mv.move_id.replace("_", " ").capitalize()
		var reach_band := ArenaBattler.get_move_reach_band(mv)
		btn.text = "%s\n[%s • %s]" % [title, mv.element_type.to_upper(), reach_band]
		btn.add_theme_font_size_override("font_size", 6)
		if f != null:
			btn.add_theme_font_override("font", f)
		btn.add_theme_stylebox_override("normal", _make_btn_style(Color(0.13, 0.16, 0.22, 0.95), Color(0.76, 0.62, 0.26)))
		btn.add_theme_stylebox_override("hover", _make_btn_style(Color(0.20, 0.24, 0.32, 0.98), Color(1.0, 0.84, 0.34)))
		btn.add_theme_stylebox_override("disabled", _make_btn_style(Color(0.08, 0.09, 0.12, 0.80), Color(0.28, 0.30, 0.35)))
		btn.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))
		btn.add_theme_color_override("font_disabled_color", Color(0.76, 0.86, 0.96))

		# Live PB Ranked cooldown sweep overlay + subtle progress bar at bottom edge
		var cd_overlay := ColorRect.new()
		cd_overlay.name = "CooldownSweep"
		cd_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cd_overlay.color = Color(0.04, 0.06, 0.11, 0.62)
		cd_overlay.anchor_left = 0.0
		cd_overlay.anchor_top = 0.0
		cd_overlay.anchor_bottom = 1.0
		cd_overlay.anchor_right = 0.0
		cd_overlay.visible = false
		btn.add_child(cd_overlay)

		var cd_bar := ColorRect.new()
		cd_bar.name = "CooldownFillBar"
		cd_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cd_bar.color = Color(0.22, 0.92, 1.0, 0.92)
		cd_bar.anchor_left = 0.0
		cd_bar.anchor_top = 1.0
		cd_bar.anchor_bottom = 1.0
		cd_bar.anchor_right = 0.0
		cd_bar.offset_top = -2.5
		cd_bar.offset_bottom = 0.0
		cd_bar.visible = false
		btn.add_child(cd_bar)
		var captured_mv := mv
		var captured_slot_idx := i
		btn.pressed.connect(func() -> void:
			if player_battler == null:
				return
			if captured_slot_idx == 0 and player_battler.should_use_struggle():
				var strg := player_battler.get_struggle_move()
				if strg != null and player_battler.can_use_move(strg):
					move_selected.emit(strg)
					return
			if player_battler.can_use_move(captured_mv):
				move_selected.emit(captured_mv)
		)

		# Live Type-Effectiveness / Tech / Buff compact pixel badge pill
		var eff_panel := PanelContainer.new()
		eff_panel.name = "EffectivenessPill"
		eff_panel.visible = false
		eff_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		eff_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		eff_panel.anchor_left = 1.0
		eff_panel.anchor_right = 1.0
		eff_panel.anchor_top = 0.0
		eff_panel.anchor_bottom = 0.0
		eff_panel.offset_left = -36.0
		eff_panel.offset_right = -2.0
		eff_panel.offset_top = 1.0
		eff_panel.offset_bottom = 11.0
		btn.add_child(eff_panel)

		var eff_lbl := Label.new()
		eff_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		eff_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		eff_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_hud_label(eff_lbl, 5, Color.WHITE)
		eff_panel.add_child(eff_lbl)

		# Dynamic InputPromptPill keycap / gamepad badge (move_1 .. move_4)
		var slot_action := "move_%d" % (i + 1)
		var fallback_pads := ["Y", "X", "LB", "RB"]
		var prompt_pill := InputPromptPill.new()
		prompt_pill.name = "MovePromptPill"
		prompt_pill.configure(slot_action, "", Color(0.24, 0.94, 1.0), str(i + 1), fallback_pads[i % 4], true, f)
		prompt_pill.position = Vector2(2.0, 1.0)
		btn.add_child(prompt_pill)

		# Cyan Choice-Lock badge overlay (visible when dimmed by Choice Band / Specs / Scarf)
		var lock_panel := PanelContainer.new()
		lock_panel.name = "ChoiceLockBadge"
		lock_panel.visible = false
		lock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lock_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		lock_panel.add_theme_stylebox_override("panel", _make_badge_style(Color(0.05, 0.14, 0.22, 0.95), Color(0.24, 0.94, 1.0)))
		lock_panel.anchor_left = 0.5
		lock_panel.anchor_right = 0.5
		lock_panel.anchor_top = 0.5
		lock_panel.anchor_bottom = 0.5
		lock_panel.offset_left = -24.0
		lock_panel.offset_right = 24.0
		lock_panel.offset_top = -7.0
		lock_panel.offset_bottom = 7.0
		btn.add_child(lock_panel)

		var lock_lbl := Label.new()
		lock_lbl.text = "🔒 LOCKED"
		lock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lock_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lock_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_hud_label(lock_lbl, 5, Color(0.32, 0.96, 1.0))
		lock_panel.add_child(lock_lbl)

		_moves_bar.add_child(btn)
		_move_buttons.append({
			"button": btn,
			"move": mv,
			"title": title,
			"reach_band": reach_band,
			"default_text": btn.text,
			"eff_panel": eff_panel,
			"eff_label": eff_lbl,
			"prompt_pill": prompt_pill,
			"lock_panel": lock_panel,
			"cd_overlay": cd_overlay,
			"cd_bar": cd_bar,
		})
	refresh_type_effectiveness_badges()
	refresh_move_buttons()


static func evaluate_move_effectiveness_badge(mv: MoveVFXData, target: ArenaBattler) -> Dictionary:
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
		eff = target.get_type_effectiveness(mv.element_type, target.types)

	if eff <= 0.0:
		return {
			"visible": true,
			"tag": "IMMUNE",
			"bg": Color(0.24, 0.06, 0.08, 0.96),
			"border": Color(0.96, 0.28, 0.32),
			"fg": Color(1.0, 0.74, 0.76),
		}
	if eff >= 4.0:
		return {
			"visible": true,
			"tag": "8x!" if eff >= 8.0 else "4x!",
			"bg": Color(0.38, 0.16, 0.04, 0.98),
			"border": Color(1.0, 0.62, 0.18),
			"fg": Color(1.0, 0.96, 0.56),
		}
	if eff >= 2.0:
		return {
			"visible": true,
			"tag": "SUPER",
			"bg": Color(0.32, 0.22, 0.04, 0.98),
			"border": Color(1.0, 0.84, 0.22),
			"fg": Color(1.0, 0.94, 0.56),
		}
	if eff < 1.0:
		return {
			"visible": true,
			"tag": "RESIST",
			"bg": Color(0.14, 0.16, 0.22, 0.95),
			"border": Color(0.50, 0.56, 0.66),
			"fg": Color(0.76, 0.80, 0.88),
		}
	return { "visible": false, "tag": "", "bg": Color.BLACK, "border": Color.WHITE, "fg": Color.WHITE }


func refresh_type_effectiveness_badges() -> void:
	for entry in _move_buttons:
		var mv: MoveVFXData = entry.get("move") as MoveVFXData
		var eff_panel: PanelContainer = entry.get("eff_panel") as PanelContainer
		var eff_lbl: Label = entry.get("eff_label") as Label
		if not is_instance_valid(eff_panel) or not is_instance_valid(eff_lbl):
			continue
		var info := evaluate_move_effectiveness_badge(mv, _enemy_battler)
		var show_pill: bool = bool(info.get("visible", false))
		eff_panel.visible = show_pill
		if show_pill:
			var sb := StyleBoxFlat.new()
			sb.bg_color = info["bg"] as Color
			sb.border_color = info["border"] as Color
			sb.anti_aliasing = false
			sb.set_border_width_all(1)
			sb.content_margin_left = 2
			sb.content_margin_right = 2
			sb.content_margin_top = 0
			sb.content_margin_bottom = 0
			eff_panel.add_theme_stylebox_override("panel", sb)
			eff_lbl.text = str(info["tag"])
			eff_lbl.add_theme_color_override("font_color", info["fg"] as Color)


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
			btn.text = "STRUGGLE\n[50 BP]"
			btn.disabled = not player_battler.can_use_move(strg_mv)
			btn.modulate = Color(1.0, 0.86, 0.76, 1.0)
			if is_instance_valid(lock_panel):
				lock_panel.visible = false
			continue
		var def_txt := str(entry.get("default_text", ""))
		var title_txt := str(entry.get("title", ""))
		var reach_band := str(entry.get("reach_band", "MID"))
		var cd_overlay: ColorRect = entry.get("cd_overlay") as ColorRect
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
			cd_overlay.anchor_right = cd_ratio
		if is_instance_valid(cd_bar):
			cd_bar.visible = cd_ratio > 0.005
			cd_bar.anchor_right = 1.0 - cd_ratio

		if cd_rem > 0.05:
			btn.text = "%s\n[%.1fs]" % [title_txt, cd_rem]
		elif not block_reason.is_empty() and block_reason != "COOLDOWN":
			btn.text = "%s\n[%s]" % [title_txt, block_reason]
		elif is_queued:
			btn.text = "%s\n[QUEUED]" % title_txt
		elif not in_reach:
			btn.text = "%s\n[%s • FAR]" % [title_txt, reach_band]
		elif not def_txt.is_empty() and btn.text != def_txt:
			btn.text = def_txt

		var usable_base := player_battler.can_use_move(mv)
		btn.disabled = not usable_base
		if is_choice_locked_out:
			btn.modulate = Color(0.58, 0.78, 0.88, 0.85)
		elif not usable_base:
			btn.modulate = Color(0.62, 0.66, 0.74, 0.88)
		elif is_queued:
			btn.modulate = Color(0.75, 1.0, 1.0, 1.0)
			btn.add_theme_stylebox_override("normal", _make_btn_style(Color(0.08, 0.24, 0.30, 0.98), Color(0.22, 0.96, 1.0)))
		elif not in_reach:
			# Dimmed when opponent is outside CLOSE/MID/LONG reach
			btn.modulate = Color(0.68, 0.72, 0.80, 0.82)
			btn.add_theme_stylebox_override("normal", _make_btn_style(Color(0.09, 0.11, 0.16, 0.92), Color(0.36, 0.40, 0.48)))
		else:
			# Glows ready ONLY when off cooldown AND opponent is inside reach!
			btn.modulate = Color.WHITE
			btn.add_theme_stylebox_override("normal", _make_btn_style(Color(0.14, 0.19, 0.27, 0.96), Color(1.0, 0.82, 0.28)))
		if is_instance_valid(lock_panel):
			lock_panel.visible = is_choice_locked_out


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


func _make_btn_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(0)
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.content_margin_top = 11
	sb.content_margin_bottom = 2
	return sb

class_name TacticalSwapWheel
extends CanvasLayer

## Modernized Pokémon B2W2 Switch Partner Overlay (res://ui/tactical_swap_wheel.gd).
## Carved-basalt (#1A1B20), aged-bronze (#8C6239), and warm amber (#F4A236) beveled 9-slice StyleBoxTexture
## 3x2 partner card drawer with animated bouncing mini creature sprites inside circular basalt medallions,
## full species names, Lv.X, Type pills, segmented HP bars + numeric readouts, matchup badges,
## and recessed Pokéball-silhouette stone sockets for empty slots.

signal opened
signal closed
signal swap_selected(party_index: int)
signal quick_cycle_requested
signal inspect_requested(party_index: int)

const SLOW_MO_TIME_SCALE: float = 0.25
const TIME_EASE_SPEED: float = 12.0
const QUICK_TAP_CYCLE_MS: int = 280
const FONT_SZ_TITLE: int = 8
const FONT_SZ_BODY: int = 6

static var _empty_ball_tex: ImageTexture = null
static var _egg_icon_tex: ImageTexture = null

@export var pixel_font: Font
@export var pause_battle_while_open: bool = true

var is_open: bool = false
var is_faint_switch: bool = false
var disable_tab_hotkey: bool = false
var can_open_check: Callable = Callable()
var pause_handler: Callable = Callable()
var _font: Font = null
var _title_font: Font = null
var _active_party_index: int = 0
var _active_party_indices: Array[int] = []
var _enemy_battler: ArenaBattler = null
var _player_battler: ArenaBattler = null
var _hold_tab_active: bool = false
var _hold_tab_started_msec: int = 0
var _slot_selected_during_hold: bool = false
var _vignette_alpha: float = 0.0
var _bounce_t: float = 0.0

var _root: Control = null
var _vignette: _SwapVignetteDrawer = null
var _strip_panel: PanelContainer = null
var _slots_grid: GridContainer = null
var _header_lbl: Label = null
var _cancel_btn: Button = null
var _slot_buttons: Array[Button] = []
var _animated_sprites: Array[Dictionary] = [] # [{ "node": TextureRect, "phase": float, "amp": float }]
var _selected_cursor_idx: int = 0


func _ready() -> void:
	layer = 70
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = MesozoicUIStyle.get_pixel_font()
	_title_font = MesozoicUIStyle.get_title_font()
	pixel_font = _font
	_build_ui()
	_root.visible = false


func _set_swap_paused(paused: bool) -> void:
	if not pause_battle_while_open:
		return
	if pause_handler.is_valid():
		pause_handler.call(paused)
	elif is_inside_tree() and get_tree() != null:
		get_tree().paused = paused


func _exit_tree() -> void:
	var base_scale: float = TrainerSettings.get_base_time_scale() if TrainerSettings != null else 1.0
	if is_open:
		_set_swap_paused(false)
	if is_open or absf(Engine.time_scale - base_scale) > 0.01:
		Engine.time_scale = base_scale
	is_open = false
	is_faint_switch = false


func set_active_party_indices(indices: Array[int]) -> void:
	_active_party_indices.clear()
	for idx in indices:
		if idx >= 0 and not _active_party_indices.has(idx):
			_active_party_indices.append(idx)
	if is_open:
		_refresh_slots()


func _is_party_index_active(idx: int) -> bool:
	if idx == _active_party_index:
		return true
	return _active_party_indices.has(idx)


func bind_context(player: ArenaBattler, enemy: ArenaBattler, active_idx: int) -> void:
	_player_battler = player
	_enemy_battler = enemy
	_active_party_index = active_idx
	if not _active_party_indices.has(active_idx) and active_idx >= 0:
		_active_party_indices = [active_idx]
	if is_open:
		_refresh_slots()


func open_wheel(active_idx: int = -1, enemy: ArenaBattler = null, faint_switch: bool = false) -> void:
	if active_idx >= 0:
		_active_party_index = active_idx
	if enemy != null:
		_enemy_battler = enemy
	is_faint_switch = faint_switch
	if is_instance_valid(_header_lbl):
		_header_lbl.text = (
			"CHOOSE NEXT PARTNER — CLICK OR PRESS [1-6]"
			if is_faint_switch else
			"SWITCH PARTNER — CLICK OR PRESS [1-6]"
		)
	if is_instance_valid(_cancel_btn):
		_cancel_btn.visible = not is_faint_switch
	if is_open:
		_refresh_slots()
		return
	if not is_faint_switch and is_instance_valid(_player_battler) and not _player_battler.can_manually_switch():
		var trap_src := _player_battler.get_trapping_ability_name()
		_player_battler.show_callout("TRAPPED BY %s!" % trap_src, Color(0.95, 0.40, 0.45))
		return

	is_open = true
	_root.visible = true
	_set_swap_paused(true)
	_selected_cursor_idx = _find_first_selectable_slot()
	_refresh_slots()
	_focus_cursor_slot()
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -3.0)
	opened.emit()


func _find_first_selectable_slot() -> int:
	for i in range(GameState.party.size()):
		if _is_party_index_active(i):
			continue
		var m := GameState.party[i] as Dictionary
		if not bool(m.get("is_egg", false)) and int(m.get("hp", 0)) > 0:
			return i
	return clampi(_active_party_index, 0, maxi(0, GameState.party.size() - 1))


func _focus_cursor_slot() -> void:
	if _selected_cursor_idx >= 0 and _selected_cursor_idx < _slot_buttons.size():
		var btn := _slot_buttons[_selected_cursor_idx]
		if is_instance_valid(btn) and btn.visible and not btn.disabled and btn.focus_mode != Control.FOCUS_NONE:
			btn.grab_focus()


func _step_cursor_slot(delta: int) -> void:
	var n := mini(GameState.party.size(), _slot_buttons.size())
	if n <= 0:
		return
	_selected_cursor_idx = (_selected_cursor_idx + delta + n) % n
	_focus_cursor_slot()
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)


func close_wheel(immediate_restore: bool = true) -> void:
	if not is_open:
		return
	is_open = false
	is_faint_switch = false
	_hold_tab_active = false
	_set_swap_paused(false)
	if immediate_restore:
		Engine.time_scale = TrainerSettings.get_base_time_scale() if TrainerSettings != null else 1.0
		_vignette_alpha = 0.0
	if is_instance_valid(_root):
		_root.visible = false
	closed.emit()


func select_party_slot(party_index: int) -> bool:
	if party_index < 0 or party_index >= GameState.party.size():
		return false
	if _is_party_index_active(party_index):
		return false
	if bool(GameState.party[party_index].get("is_egg", false)):
		return false
	if int(GameState.party[party_index].get("hp", 0)) <= 0:
		return false
	_slot_selected_during_hold = true
	close_wheel(true)
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -1.0)
	swap_selected.emit(party_index)
	return true


static func evaluate_party_matchup(member: Dictionary, enemy: ArenaBattler) -> Dictionary:
	if enemy == null or not is_instance_valid(enemy):
		return { "label": "· EVEN", "color": Color("#B5A78C"), "bg": Color("#21222A") }

	var best_offense: float = 1.0
	var moves_raw: Variant = member.get("moves", [])
	if moves_raw is Array:
		for raw_m in (moves_raw as Array):
			var mv := MoveDatabase.get_move(str(raw_m))
			if mv != null and mv.category != MoveVFXData.Category.STATUS and mv.power > 0:
				var eff := enemy.get_type_effectiveness(mv.element_type, enemy.types)
				best_offense = maxf(best_offense, eff)

	var mem_types: Array[String] = []
	for t in member.get("types", ["Normal"]):
		mem_types.append(str(t))
	var worst_defense: float = 1.0
	for et in enemy.types:
		var incoming_eff := enemy.get_type_effectiveness(str(et), mem_types)
		worst_defense = maxf(worst_defense, incoming_eff)

	if best_offense >= 2.0 and worst_defense <= 1.0:
		return { "label": "▲ ADV", "color": Color("#64EC92"), "bg": Color("#142C1C") }
	if worst_defense >= 2.0 and best_offense < 2.0:
		return { "label": "▼ WEAK", "color": Color("#F46E64"), "bg": Color("#321618") }
	if best_offense >= 2.0 and worst_defense >= 2.0:
		return { "label": "◆ DUEL", "color": Color("#F4B844"), "bg": Color("#2E2212") }
	if worst_defense <= 0.5:
		return { "label": "▲ WALL", "color": Color("#5EE4BA"), "bg": Color("#132A24") }
	return { "label": "· EVEN", "color": Color("#C2B8A6"), "bg": Color("#1E2028") }


func _is_switch_action_event(event: InputEvent) -> bool:
	if InputMap.has_action("battle_switch"):
		if event.is_action("battle_switch"):
			return true
		var has_kb := false
		for ev in InputMap.action_get_events("battle_switch"):
			if ev is InputEventKey:
				has_kb = true
				break
		if has_kb:
			return false
	return event is InputEventKey and (event as InputEventKey).keycode == KEY_TAB


func _unhandled_input(event: InputEvent) -> void:
	if _is_switch_action_event(event):
		if disable_tab_hotkey and not is_open:
			return
		var is_pressed := event.is_pressed()
		var is_echo := (event is InputEventKey and (event as InputEventKey).echo)
		if is_pressed and not is_echo:
			if is_open and is_faint_switch:
				get_viewport().set_input_as_handled()
				return
			if can_open_check.is_valid() and not bool(can_open_check.call()):
				get_viewport().set_input_as_handled()
				return
			_hold_tab_active = true
			_hold_tab_started_msec = Time.get_ticks_msec()
			_slot_selected_during_hold = false
			get_viewport().set_input_as_handled()
			open_wheel(_active_party_index, _enemy_battler)
			return
		elif not is_pressed and _hold_tab_active:
			if is_faint_switch:
				_hold_tab_active = false
				get_viewport().set_input_as_handled()
				return
			var held_ms := Time.get_ticks_msec() - _hold_tab_started_msec
			var picked_slot := _slot_selected_during_hold
			_hold_tab_active = false
			get_viewport().set_input_as_handled()
			close_wheel(true)
			if not picked_slot and held_ms <= QUICK_TAP_CYCLE_MS:
				quick_cycle_requested.emit()
			return

	if event is InputEventKey:
		var k := event as InputEventKey
		if is_open and k.pressed and not k.echo:
			if k.keycode >= KEY_1 and k.keycode <= KEY_6:
				var slot_idx: int = k.keycode - KEY_1
				get_viewport().set_input_as_handled()
				select_party_slot(slot_idx)
				return
			match k.keycode:
				KEY_LEFT, KEY_UP, KEY_A, KEY_W:
					get_viewport().set_input_as_handled()
					_step_cursor_slot(-1)
					return
				KEY_RIGHT, KEY_DOWN, KEY_D, KEY_S:
					get_viewport().set_input_as_handled()
					_step_cursor_slot(1)
					return
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E:
					get_viewport().set_input_as_handled()
					var target_slot := _selected_cursor_idx
					if not select_party_slot(target_slot):
						var fallback_slot := _find_first_selectable_slot()
						if fallback_slot != target_slot:
							_selected_cursor_idx = fallback_slot
							select_party_slot(fallback_slot)
					return
				KEY_I:
					get_viewport().set_input_as_handled()
					if is_faint_switch:
						return
					var inspect_i := _selected_cursor_idx if (_selected_cursor_idx >= 0 and _selected_cursor_idx < GameState.party.size()) else _active_party_index
					close_wheel(true)
					inspect_requested.emit(inspect_i)
					return
				KEY_ESCAPE:
					get_viewport().set_input_as_handled()
					if not is_faint_switch:
						close_wheel(true)
					return

	if is_open and event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			match jb.button_index:
				JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP:
					get_viewport().set_input_as_handled()
					_step_cursor_slot(-1)
					return
				JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN:
					get_viewport().set_input_as_handled()
					_step_cursor_slot(1)
					return
				JOY_BUTTON_A:
					get_viewport().set_input_as_handled()
					select_party_slot(_selected_cursor_idx)
					return
				JOY_BUTTON_BACK, JOY_BUTTON_Y:
					get_viewport().set_input_as_handled()
					if is_faint_switch:
						return
					var target_i := _selected_cursor_idx if (_selected_cursor_idx >= 0 and _selected_cursor_idx < GameState.party.size()) else _active_party_index
					close_wheel(true)
					inspect_requested.emit(target_i)
					return
				JOY_BUTTON_B:
					get_viewport().set_input_as_handled()
					if not is_faint_switch:
						close_wheel(true)
					return

	if is_open and not is_faint_switch and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_wheel(true)


func _process(delta: float) -> void:
	if not is_open:
		return
	var unscaled_dt: float = delta / maxf(0.05, Engine.time_scale)
	if not pause_battle_while_open:
		Engine.time_scale = lerpf(Engine.time_scale, SLOW_MO_TIME_SCALE, clampf(unscaled_dt * TIME_EASE_SPEED, 0.0, 1.0))
	_vignette_alpha = move_toward(_vignette_alpha, 1.0, unscaled_dt * 5.0)
	if is_instance_valid(_vignette):
		_vignette.vignette_alpha = _vignette_alpha
		_vignette.queue_redraw()
	# Gentle B2W2 pixel-snapped bounce on healthy partner sprites inside medallions
	_bounce_t += unscaled_dt
	for entry in _animated_sprites:
		var spr := entry["node"] as TextureRect
		if is_instance_valid(spr):
			var ph := float(entry["phase"])
			var amp := float(entry["amp"])
			var dy := -roundf(absf(sin(_bounce_t * 4.4 + ph)) * amp)
			spr.offset_top = 2.0 + dy
			spr.offset_bottom = -2.0 + dy


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "TacticalSwapWheelRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	MesozoicUIStyle.apply_theme(_root)
	add_child(_root)

	_vignette = _SwapVignetteDrawer.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.add_child(_vignette)

	# Centered between top HUD plates and bottom move dock (y=68..194)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	margin.offset_top = -170.0
	margin.offset_bottom = -44.0
	margin.add_theme_constant_override("margin_left", 7)
	margin.add_theme_constant_override("margin_right", 7)
	_root.add_child(margin)

	_strip_panel = PanelContainer.new()
	_strip_panel.name = "SwitchPartnerBasaltFrame"
	_strip_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_strip_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_basalt_9slice(7, 6, false))
	margin.add_child(_strip_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	_strip_panel.add_child(vbox)

	# Header Row: PAUSED pill + SWITCH PARTNER — CLICK OR PRESS [1-6] + SUMMARY [I] + CLOSE [ESC]
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 4)
	vbox.add_child(top_row)

	var paused_pill := PanelContainer.new()
	paused_pill.name = "SwitchPausedPill"
	paused_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	paused_pill.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.make_chamfered_card_9slice(Color("#271D11"), MesozoicUIStyle.COL_AMBER_GOLD, 4, 2, 1, false)
	)
	top_row.add_child(paused_pill)

	var p_lbl := Label.new()
	p_lbl.text = "PAUSED"
	p_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(p_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	paused_pill.add_child(p_lbl)

	_header_lbl = Label.new()
	_header_lbl.name = "SwitchPartnerHeaderLabel"
	_header_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_header_lbl.text = "SWITCH PARTNER — CLICK OR PRESS [1-6]"
	_style_label(_header_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_GOLD, true)
	top_row.add_child(_header_lbl)

	var inspect_btn := _make_header_btn("SUMMARY [I]", Color("#242019"), MesozoicUIStyle.COL_BRONZE_BORDER, MesozoicUIStyle.COL_AMBER_BRIGHT)
	inspect_btn.name = "SwapInspectSummaryBtn"
	inspect_btn.pressed.connect(func() -> void:
		inspect_requested.emit(_active_party_index)
	)
	top_row.add_child(inspect_btn)

	_cancel_btn = _make_header_btn("CLOSE [ESC]", Color("#30181A"), Color("#B84A42"), Color("#F8E6E0"))
	_cancel_btn.name = "SwapCloseBtn"
	_cancel_btn.pressed.connect(func() -> void: close_wheel(true))
	top_row.add_child(_cancel_btn)

	# 3x2 B2W2 Party Card Grid (116x44 per card -> full untruncated names, medallions, type & matchup pills!)
	_slots_grid = GridContainer.new()
	_slots_grid.name = "SwitchPartnerCardGrid"
	_slots_grid.columns = 3
	_slots_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slots_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_slots_grid.add_theme_constant_override("h_separation", 4)
	_slots_grid.add_theme_constant_override("v_separation", 4)
	vbox.add_child(_slots_grid)


func _refresh_slots() -> void:
	_slot_buttons.clear()
	_animated_sprites.clear()
	if _slots_grid == null:
		return
	for ch in _slots_grid.get_children():
		ch.queue_free()

	for i in range(GameState.MAX_PARTY_SIZE):
		var slot_btn := Button.new()
		slot_btn.name = "PartnerSlotCard_%d" % (i + 1)
		slot_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		slot_btn.custom_minimum_size = Vector2(108.0, 44.0)
		slot_btn.text = ""
		slot_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

		if i < GameState.party.size():
			var mon: Dictionary = GameState.party[i]
			var is_egg := bool(mon.get("is_egg", false))
			if is_egg:
				_populate_egg_card(slot_btn, mon, i)
			else:
				_populate_partner_card(slot_btn, mon, i)
		else:
			_populate_empty_socket(slot_btn, i)

		_slots_grid.add_child(slot_btn)
		_slot_buttons.append(slot_btn)


func _populate_partner_card(slot_btn: Button, mon: Dictionary, idx: int) -> void:
	if is_instance_valid(_player_battler) and _player_battler.exhibition_level > 0:
		mon = _player_battler.exhibition_member(mon)
		if idx == _player_battler.party_index:
			mon.hp = _player_battler.hp
			mon.max_hp = _player_battler.max_hp
	var sp_id := str(mon.get("species_id", "kindlony")).strip_edges().to_lower()
	var full_name := str(mon.get("display_name", sp_id.capitalize())).strip_edges().to_upper()
	var lv: int = int(mon.get("level", 1))
	var hp_v: int = int(mon.get("hp", 0))
	var max_hp_v: int = maxi(1, int(mon.get("max_hp", 1)))
	var hp_ratio := clampf(float(hp_v) / float(max_hp_v), 0.0, 1.0)
	var parsed_st := ArenaBattler.parse_status_value(mon.get("status", 0))
	var st := ""
	match parsed_st:
		ArenaBattler.StatusCondition.BURN: st = "BRN"
		ArenaBattler.StatusCondition.POISON: st = "PSN"
		ArenaBattler.StatusCondition.BADLY_POISONED: st = "TOX"
		ArenaBattler.StatusCondition.PARALYSIS: st = "PAR"
		ArenaBattler.StatusCondition.SLEEP: st = "SLP"
		ArenaBattler.StatusCondition.FREEZE: st = "FRZ"
	var is_fainted := (hp_v <= 0)
	var is_active := not is_fainted and _is_party_index_active(idx)
	var matchup := evaluate_party_matchup(mon, _enemy_battler)

	var raw_types: Array = mon.get("types", ["Normal"]) as Array
	var primary_type := str(raw_types[0]).strip_edges() if not raw_types.is_empty() else "Normal"
	var type_col: Color = MoveDatabase.TYPE_COLORS.get(primary_type, MoveDatabase.TYPE_COLORS.get(primary_type.capitalize(), MesozoicUIStyle.COL_BRONZE_BORDER)) as Color

	slot_btn.disabled = is_active or is_fainted
	var bg_col := Color("#251F14") if is_active else (Color("#161418") if is_fainted else Color("#181A22"))
	var bd_col := MesozoicUIStyle.COL_AMBER_GOLD if is_active else (Color("#4A2D2F") if is_fainted else MesozoicUIStyle.COL_BRONZE_LIGHT)
	var hov_bg := Color("#2A241C")
	var hov_bd := MesozoicUIStyle.COL_AMBER_BRIGHT

	slot_btn.add_theme_stylebox_override("normal", MesozoicUIStyle.make_chamfered_card_9slice(bg_col, bd_col, 4, 3, 3, false))
	slot_btn.add_theme_stylebox_override("hover", MesozoicUIStyle.make_chamfered_card_9slice(hov_bg, hov_bd, 4, 3, 3, false))
	slot_btn.add_theme_stylebox_override("focus", MesozoicUIStyle.make_chamfered_card_9slice(hov_bg, MesozoicUIStyle.COL_AMBER_GOLD, 4, 3, 3, false))
	slot_btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.make_chamfered_card_9slice(Color("#342818"), hov_bd, 4, 3, 3, true))
	slot_btn.add_theme_stylebox_override("disabled", MesozoicUIStyle.make_chamfered_card_9slice(bg_col, bd_col if is_active else bd_col.darkened(0.20), 4, 3, 3, is_fainted))

	if not slot_btn.disabled:
		var target_idx := idx
		slot_btn.pressed.connect(func() -> void: select_party_slot(target_idx))

	# Tactile inner B2W2 horizontal layout (non-blocking so button handles all clicks/focus cleanly)
	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 4)
	pad.add_theme_constant_override("margin_right", 4)
	pad.add_theme_constant_override("margin_top", 3)
	pad.add_theme_constant_override("margin_bottom", 3)
	slot_btn.add_child(pad)

	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 4)
	pad.add_child(hb)

	# Left: Circular dark-basalt medallion + bouncing mini sprite + [1]-[6] keybind badge
	var med_host := Control.new()
	med_host.custom_minimum_size = Vector2(30.0, 34.0)
	med_host.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	med_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(med_host)

	var medallion := _PartnerMedallion.new()
	medallion.position = Vector2(1.0, 4.0)
	medallion.size = Vector2(28.0, 28.0)
	medallion.rim_color = MesozoicUIStyle.COL_AMBER_GOLD if is_active else (Color("#523638") if is_fainted else MesozoicUIStyle.COL_BRONZE_LIGHT)
	medallion.glow_color = type_col
	medallion.dimmed = is_fainted
	medallion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	med_host.add_child(medallion)

	var spr := TextureRect.new()
	spr.name = "PartnerMiniSprite_%d" % (idx + 1)
	spr.set_anchors_preset(Control.PRESET_FULL_RECT)
	spr.offset_left = 2.0
	spr.offset_right = -2.0
	spr.offset_top = 2.0
	spr.offset_bottom = -2.0
	spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FusionSpriteBuilder.apply_creature_visual(spr, mon)
	if is_fainted:
		spr.modulate = Color(0.45, 0.44, 0.48, 0.72)
	medallion.add_child(spr)
	if not is_fainted:
		_animated_sprites.append({
			"node": spr,
			"phase": float(idx) * 1.15,
			"amp": 2.0 if is_active else 1.2,
		})

	# Keybind badge ([1]..[6]) tucked in top-left corner of medallion
	var key_badge := PanelContainer.new()
	key_badge.position = Vector2(-1.0, -1.0)
	key_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_badge.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.make_chamfered_card_9slice(
			Color("#332310") if is_active else Color("#1D1B18"),
			MesozoicUIStyle.COL_AMBER_GOLD if is_active else MesozoicUIStyle.COL_BRONZE_BORDER,
			2, 1, 0, false
		)
	)
	med_host.add_child(key_badge)

	var key_lbl := Label.new()
	key_lbl.text = "%d" % (idx + 1)
	key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(key_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_BRIGHT if is_active else MesozoicUIStyle.COL_CREAM_TEXT, true)
	key_badge.add_child(key_lbl)

	# Right: 3 clean rows (Name + Lv.X | Type pill + Matchup pill | Segmented HP bar + 20/20)
	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rv.add_theme_constant_override("separation", 2)
	hb.add_child(rv)

	# Row 1: Full untruncated Species Name + Lv.X
	var row1 := HBoxContainer.new()
	row1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row1.add_theme_constant_override("separation", 2)
	rv.add_child(row1)

	var is_mon_shiny := bool(mon.get("is_shiny", mon.get("shiny", false)))
	var name_lbl := Label.new()
	name_lbl.name = "PartnerNameLabel_%d" % (idx + 1)
	name_lbl.text = ("✦ " + full_name) if is_mon_shiny else full_name
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.clip_text = true
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(name_lbl, FONT_SZ_BODY, Color("#FFE47A") if (is_mon_shiny and not is_fainted) else (MesozoicUIStyle.COL_AMBER_BRIGHT if is_active else (Color("#8C8482") if is_fainted else MesozoicUIStyle.COL_CREAM_TEXT)), true)
	row1.add_child(name_lbl)

	var lv_lbl := Label.new()
	lv_lbl.text = "Lv.%d" % lv
	lv_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lv_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(lv_lbl, FONT_SZ_BODY, Color("#BFA986") if not is_fainted else Color("#6E6664"), false)
	row1.add_child(lv_lbl)

	# Row 2: Compact Elemental Type Pill + Matchup Indicator Pill (ACTIVE / ▲ ADV / · EVEN / ▼ WEAK)
	var row2 := HBoxContainer.new()
	row2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row2.add_theme_constant_override("separation", 3)
	rv.add_child(row2)

	var t_pill := _make_micro_pill(primary_type.to_upper(), type_col.darkened(0.46), type_col.lightened(0.22), Color("#FFF9EE"))
	row2.add_child(t_pill)

	var r2_sp := Control.new()
	r2_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r2_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row2.add_child(r2_sp)

	var badge_txt: String
	var badge_bg: Color
	var badge_bd: Color
	var badge_tc: Color
	if is_active:
		badge_txt = "ACTIVE"
		badge_bg = Color("#34240F")
		badge_bd = MesozoicUIStyle.COL_AMBER_GOLD
		badge_tc = MesozoicUIStyle.COL_AMBER_BRIGHT
	elif is_fainted:
		badge_txt = "FNT"
		badge_bg = Color("#2C1416")
		badge_bd = Color("#8E3A3E")
		badge_tc = Color("#E88682")
	elif not st.is_empty():
		badge_txt = st
		badge_bg = Color("#281D2C")
		badge_bd = Color("#B87AE0")
		badge_tc = Color("#F0D8FF")
	else:
		badge_txt = str(matchup["label"])
		badge_tc = matchup["color"] as Color
		badge_bg = matchup.get("bg", Color("#1D1F28")) as Color
		badge_bd = badge_tc.darkened(0.18)
	row2.add_child(_make_micro_pill(badge_txt, badge_bg, badge_bd, badge_tc))

	# Row 3: Crisp Segmented HP bar + Numeric 20/20 readout
	var row3 := HBoxContainer.new()
	row3.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row3.add_theme_constant_override("separation", 3)
	rv.add_child(row3)

	var hp_col := Color("#4CE07A") if hp_ratio > 0.50 else (Color("#F4B642") if hp_ratio > 0.22 else Color("#E84C42"))
	var hp_bar := _PartnerSegmentedHpBar.new()
	hp_bar.ratio = hp_ratio
	hp_bar.fill_color = hp_col
	hp_bar.segments = 8
	hp_bar.custom_minimum_size = Vector2(36.0, 5.0)
	hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row3.add_child(hp_bar)

	var hp_lbl := Label.new()
	hp_lbl.text = "%d/%d" % [hp_v, max_hp_v]
	hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(hp_lbl, FONT_SZ_BODY, hp_col.lightened(0.22) if not is_fainted else Color("#7A6A6C"), true)
	row3.add_child(hp_lbl)


func _populate_egg_card(slot_btn: Button, mon: Dictionary, idx: int) -> void:
	var steps_left: int = maxi(0, int(mon.get("hatch_steps_remaining", 0)))
	slot_btn.disabled = true
	slot_btn.add_theme_stylebox_override(
		"disabled",
		MesozoicUIStyle.make_chamfered_card_9slice(Color("#1A1711"), Color("#785828"), 4, 3, 3, false)
	)
	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 5)
	pad.add_theme_constant_override("margin_right", 5)
	pad.add_theme_constant_override("margin_top", 3)
	pad.add_theme_constant_override("margin_bottom", 3)
	slot_btn.add_child(pad)

	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 5)
	pad.add_child(hb)

	var ico := TextureRect.new()
	ico.texture = _get_egg_icon()
	ico.custom_minimum_size = Vector2(18.0, 18.0)
	ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(ico)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 2)
	hb.add_child(vb)

	var t := Label.new()
	t.text = "[%d] FOSSIL EGG" % (idx + 1)
	_style_label(t, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	vb.add_child(t)

	var s := Label.new()
	s.text = "%d STEPS LEFT" % steps_left
	_style_label(s, FONT_SZ_BODY, MesozoicUIStyle.COL_MUTED_SAND, false)
	vb.add_child(s)


func _populate_empty_socket(slot_btn: Button, idx: int) -> void:
	## Recessed, low-contrast stone socket with faint Pokéball silhouette (replaces blocky [4] EMPTY dev box).
	slot_btn.disabled = true
	slot_btn.focus_mode = Control.FOCUS_NONE
	slot_btn.add_theme_stylebox_override(
		"disabled",
		MesozoicUIStyle.make_chamfered_card_9slice(Color("#111216"), Color("#2E2822"), 4, 3, 3, true)
	)

	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 7)
	pad.add_theme_constant_override("margin_right", 6)
	pad.add_theme_constant_override("margin_top", 3)
	pad.add_theme_constant_override("margin_bottom", 3)
	slot_btn.add_child(pad)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 6)
	pad.add_child(hb)

	var ball_sil := TextureRect.new()
	ball_sil.name = "EmptySocketBallSilhouette_%d" % (idx + 1)
	ball_sil.texture = _get_empty_pokeball_silhouette()
	ball_sil.custom_minimum_size = Vector2(18.0, 18.0)
	ball_sil.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ball_sil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ball_sil.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ball_sil.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ball_sil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(ball_sil)

	var vb := VBoxContainer.new()
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 1)
	hb.add_child(vb)

	var slot_lbl := Label.new()
	slot_lbl.text = "SLOT [%d]" % (idx + 1)
	slot_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(slot_lbl, FONT_SZ_BODY, Color("#4D463D"), true)
	vb.add_child(slot_lbl)

	var emp_lbl := Label.new()
	emp_lbl.text = "OPEN SOCKET"
	emp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(emp_lbl, FONT_SZ_BODY, Color("#3A3631"), false)
	vb.add_child(emp_lbl)


func get_slot_button(index: int) -> Button:
	if index < 0 or index >= _slot_buttons.size():
		return null
	return _slot_buttons[index]


func _make_header_btn(txt: String, bg: Color, bd: Color, tc: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _title_font != null:
		b.add_theme_font_override("font", _title_font)
	b.add_theme_font_size_override("font_size", FONT_SZ_BODY)
	b.add_theme_stylebox_override("normal", MesozoicUIStyle.make_chamfered_card_9slice(bg, bd, 5, 2, 1, false))
	b.add_theme_stylebox_override("hover", MesozoicUIStyle.make_chamfered_card_9slice(bg.lightened(0.14), MesozoicUIStyle.COL_AMBER_GOLD, 5, 2, 1, false))
	b.add_theme_stylebox_override("focus", MesozoicUIStyle.make_chamfered_card_9slice(bg.lightened(0.14), MesozoicUIStyle.COL_AMBER_BRIGHT, 5, 2, 1, false))
	b.add_theme_stylebox_override("pressed", MesozoicUIStyle.make_chamfered_card_9slice(bg.darkened(0.12), MesozoicUIStyle.COL_AMBER_BRIGHT, 5, 2, 1, true))
	b.add_theme_color_override("font_color", tc)
	b.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
	return b


func _make_micro_pill(txt: String, bg: Color, bd: Color, tc: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.custom_minimum_size = Vector2(0.0, 10.0)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_card_9slice(bg, bd, 3, 2, 1, false))
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(l, FONT_SZ_BODY, tc, true)
	p.add_child(l)
	return p


func _style_label(lbl: Label, sz: int, color: Color, bold: bool = false) -> void:
	var f: Font = _title_font if (bold and _title_font != null) else _font
	if f != null:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", color)


static func _get_empty_pokeball_silhouette() -> ImageTexture:
	## Low-contrast 18x18 recessed Pokéball silhouette etched into stone sockets [4]-[6].
	if _empty_ball_tex != null:
		return _empty_ball_tex
	var img := Image.create(18, 18, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c_ring := Color("#2D2926")
	var c_fill := Color("#19181C")
	var c_band := Color("#0E0E12")
	var c_btn := Color("#39332D")
	for y in range(18):
		for x in range(18):
			var dx := float(x) - 8.5
			var dy := float(y) - 8.5
			var d := sqrt(dx * dx + dy * dy)
			if d > 8.2:
				continue
			if d >= 6.8:
				img.set_pixel(x, y, c_ring)
			elif d <= 1.8:
				img.set_pixel(x, y, c_btn)
			elif d <= 3.0:
				img.set_pixel(x, y, c_band)
			elif y == 8 or y == 9:
				img.set_pixel(x, y, c_band)
			else:
				img.set_pixel(x, y, c_fill)
	_empty_ball_tex = ImageTexture.create_from_image(img)
	return _empty_ball_tex


static func _get_egg_icon() -> ImageTexture:
	if _egg_icon_tex != null:
		return _egg_icon_tex
	var rows := PackedStringArray([
		"....1111....",
		"...123321...",
		"..123WW321..",
		".123W222321.",
		".1222233221.",
		"122322222221",
		"123322232221",
		"122222332221",
		".1222222221.",
		"..12222221..",
		"...111111...",
	])
	var pal := {
		"1": Color("#4A3418"),
		"2": Color("#B88B4A"),
		"3": Color("#E4B65E"),
		"W": Color("#FFF2C2"),
	}
	var img := Image.create(12, 11, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(rows.size()):
		for x in range(rows[y].length()):
			var ch := rows[y].substr(x, 1)
			if pal.has(ch):
				img.set_pixel(x, y, pal[ch] as Color)
	_egg_icon_tex = ImageTexture.create_from_image(img)
	return _egg_icon_tex


class _PartnerMedallion extends Control:
	## Circular dark-basalt medallion with metallic bronze/amber bezel and subtle elemental backlight.
	var rim_color: Color = Color("#B8894F")
	var glow_color: Color = Color("#F4A236")
	var dimmed: bool = false

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		draw_circle(c, r, Color("#0A0B0F"))
		draw_circle(c, r - 0.8, rim_color)
		draw_circle(c, r - 2.0, Color("#121318"))
		if not dimmed:
			draw_circle(c, r - 4.0, Color(glow_color.r, glow_color.g, glow_color.b, 0.16))
			draw_circle(c, r - 7.5, Color(glow_color.r, glow_color.g, glow_color.b, 0.18))


class _PartnerSegmentedHpBar extends Control:
	var ratio: float = 1.0
	var fill_color: Color = Color("#4CE07A")
	var segments: int = 8

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 6.0 or h < 2.0:
			return
		var gap := 1.0
		var seg_w := (w - gap * float(segments - 1)) / float(segments)
		var filled_f := clampf(ratio, 0.0, 1.0) * float(segments)
		var full_segs := int(floor(filled_f))
		var partial := filled_f - float(full_segs)
		for i in range(segments):
			var x := float(i) * (seg_w + gap)
			draw_rect(Rect2(x, 0.0, seg_w, h), Color("#111216"), true)
			draw_rect(Rect2(x, 0.0, seg_w, h), Color("#382D22"), false, 0.6)
			if i < full_segs:
				draw_rect(Rect2(x + 0.5, 0.5, maxf(1.0, seg_w - 1.0), h - 1.0), fill_color, true)
				draw_line(Vector2(x + 0.5, 1.0), Vector2(x + seg_w - 0.5, 1.0), fill_color.lightened(0.32), 1.0)
			elif i == full_segs and partial > 0.12:
				var pw := maxf(1.0, (seg_w - 1.0) * partial)
				draw_rect(Rect2(x + 0.5, 0.5, pw, h - 1.0), fill_color, true)


class _SwapVignetteDrawer extends Control:
	## Subtle warm carved-bronze & amber pause vignette (zero harsh cyan border).
	var vignette_alpha: float = 0.0

	func _draw() -> void:
		if vignette_alpha <= 0.01:
			return
		var a := vignette_alpha
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.028, 0.036, 0.34 * a))
		draw_rect(Rect2(Vector2(2.0, 2.0), size - Vector2(4.0, 4.0)), Color(Color("#8C6239"), 0.58 * a), false, 2.0)
		draw_rect(Rect2(Vector2(4.5, 4.5), size - Vector2(9.0, 9.0)), Color(Color("#F4A236"), 0.24 * a), false, 1.0)

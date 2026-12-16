class_name TacticalSwapWheel
extends CanvasLayer

## Gen 5 Paleo-Tech Tactical Slow-Mo Bench Swapping Strip (res://ui/tactical_swap_wheel.gd).
## Holding [TAB] (or clicking the BattleHUD Swap button) smoothly eases Engine.time_scale to 0.25
## with a subtle cyan storm-glass vignette border and opens a 6-slot strip displaying each party
## member's HP bar, status icon, and live matchup indicator against the active enemy.
## Selecting a healthy member (or pressing hotkeys 1-6) restores Engine.time_scale = 1.0 and emits
## swap_selected(party_index).

signal opened
signal closed
signal swap_selected(party_index: int)

const SLOW_MO_TIME_SCALE: float = 0.25
const TIME_EASE_SPEED: float = 12.0

@export var pixel_font: Font

var is_open: bool = false
var _active_party_index: int = 0
var _enemy_battler: ArenaBattler = null
var _player_battler: ArenaBattler = null
var _hold_tab_active: bool = false
var _vignette_alpha: float = 0.0

var _root: Control = null
var _vignette: _SwapVignetteDrawer = null
var _strip_panel: PanelContainer = null
var _slots_row: HBoxContainer = null
var _header_lbl: Label = null
var _slot_buttons: Array[Button] = []


func _ready() -> void:
	layer = 70
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_root.visible = false


func _exit_tree() -> void:
	var base_scale: float = TrainerSettings.get_base_time_scale() if TrainerSettings != null else 1.0
	if is_open or absf(Engine.time_scale - base_scale) > 0.01:
		Engine.time_scale = base_scale
	is_open = false


func bind_context(player: ArenaBattler, enemy: ArenaBattler, active_idx: int) -> void:
	_player_battler = player
	_enemy_battler = enemy
	_active_party_index = active_idx
	if is_open:
		_refresh_slots()


func open_wheel(active_idx: int = -1, enemy: ArenaBattler = null) -> void:
	if active_idx >= 0:
		_active_party_index = active_idx
	if enemy != null:
		_enemy_battler = enemy
	if is_open:
		_refresh_slots()
		return
	if is_instance_valid(_player_battler) and not _player_battler.can_manually_switch():
		var trap_src := _player_battler.get_trapping_ability_name()
		_player_battler.show_callout("TRAPPED BY %s!" % trap_src, Color(0.95, 0.40, 0.45))
		return

	is_open = true
	_root.visible = true
	_refresh_slots()
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -3.0)
	opened.emit()


func close_wheel(immediate_restore: bool = true) -> void:
	if not is_open:
		return
	is_open = false
	_hold_tab_active = false
	if immediate_restore:
		Engine.time_scale = TrainerSettings.get_base_time_scale() if TrainerSettings != null else 1.0
		_vignette_alpha = 0.0
	if is_instance_valid(_root):
		_root.visible = false
	closed.emit()


func select_party_slot(party_index: int) -> bool:
	if party_index < 0 or party_index >= GameState.party.size():
		return false
	if party_index == _active_party_index:
		return false
	if bool(GameState.party[party_index].get("is_egg", false)):
		return false
	if int(GameState.party[party_index].get("hp", 0)) <= 0:
		return false
	close_wheel(true)
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -1.0)
	swap_selected.emit(party_index)
	return true


static func evaluate_party_matchup(member: Dictionary, enemy: ArenaBattler) -> Dictionary:
	if enemy == null or not is_instance_valid(enemy):
		return { "label": "NEUTRAL", "color": Color(0.68, 0.80, 0.90) }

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
		return { "label": "▲ ADV", "color": Color(1.0, 0.84, 0.26) }
	if worst_defense >= 2.0 and best_offense < 2.0:
		return { "label": "▼ RISK", "color": Color(1.0, 0.40, 0.42) }
	if best_offense >= 2.0 and worst_defense >= 2.0:
		return { "label": "◆ DUEL", "color": Color(0.32, 0.94, 1.0) }
	if worst_defense <= 0.5:
		return { "label": "🛡 WALL", "color": Color(0.42, 0.96, 0.68) }
	return { "label": "• EVEN", "color": Color(0.70, 0.82, 0.92) }


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.keycode == KEY_TAB:
			if k.pressed and not k.echo:
				_hold_tab_active = true
				get_viewport().set_input_as_handled()
				open_wheel(_active_party_index, _enemy_battler)
				return
			elif not k.pressed and _hold_tab_active:
				_hold_tab_active = false
				get_viewport().set_input_as_handled()
				close_wheel(true)
				return

		if is_open and k.pressed and not k.echo:
			if k.keycode >= KEY_1 and k.keycode <= KEY_6:
				var slot_idx: int = k.keycode - KEY_1
				get_viewport().set_input_as_handled()
				select_party_slot(slot_idx)
				return

	if is_open and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_wheel(true)


func _process(delta: float) -> void:
	if not is_open:
		return
	var unscaled_dt: float = delta / maxf(0.05, Engine.time_scale)
	Engine.time_scale = lerpf(Engine.time_scale, SLOW_MO_TIME_SCALE, clampf(unscaled_dt * TIME_EASE_SPEED, 0.0, 1.0))
	_vignette_alpha = move_toward(_vignette_alpha, 1.0, unscaled_dt * 5.0)
	if is_instance_valid(_vignette):
		_vignette.vignette_alpha = _vignette_alpha
		_vignette.queue_redraw()


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "TacticalSwapWheelRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_vignette = _SwapVignetteDrawer.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.add_child(_vignette)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	margin.offset_top = -126
	margin.offset_bottom = -64
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_right", 6)
	_root.add_child(margin)

	_strip_panel = PanelContainer.new()
	_strip_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.05, 0.08, 0.14, 0.96), Color(0.22, 0.94, 1.0), 2, 4))
	margin.add_child(_strip_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	_strip_panel.add_child(vbox)

	var top_row := HBoxContainer.new()
	vbox.add_child(top_row)

	_header_lbl = Label.new()
	_header_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_lbl.text = "⚡ TACTICAL BENCH SWAP (0.25x SLOW-MO) — CLICK OR PRESS [1-6]"
	_style_label(_header_lbl, 6, Color(0.32, 0.96, 1.0))
	top_row.add_child(_header_lbl)

	var cancel_btn := Button.new()
	cancel_btn.text = "CLOSE [ESC]"
	if pixel_font != null:
		cancel_btn.add_theme_font_override("font", pixel_font)
	cancel_btn.add_theme_font_size_override("font_size", 6)
	cancel_btn.add_theme_stylebox_override("normal", _make_box_style(Color(0.26, 0.12, 0.14), Color(0.92, 0.38, 0.42), 1, 2))
	cancel_btn.add_theme_color_override("font_color", Color(0.98, 0.94, 0.90))
	cancel_btn.pressed.connect(func() -> void: close_wheel(true))
	top_row.add_child(cancel_btn)

	_slots_row = HBoxContainer.new()
	_slots_row.add_theme_constant_override("separation", 3)
	vbox.add_child(_slots_row)


func _refresh_slots() -> void:
	_slot_buttons.clear()
	if _slots_row == null:
		return
	for ch in _slots_row.get_children():
		ch.queue_free()

	for i in range(GameState.MAX_PARTY_SIZE):
		var slot_btn := Button.new()
		slot_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_btn.custom_minimum_size = Vector2(54.0, 38.0)
		slot_btn.clip_text = true
		if pixel_font != null:
			slot_btn.add_theme_font_override("font", pixel_font)
		slot_btn.add_theme_font_size_override("font_size", 6)

		if i < GameState.party.size():
			var mon: Dictionary = GameState.party[i]
			var is_egg := bool(mon.get("is_egg", false))
			if is_egg:
				var steps_left: int = maxi(0, int(mon.get("hatch_steps_remaining", 0)))
				slot_btn.text = "[%d] EGG\n%d STEPS" % [i + 1, steps_left]
				slot_btn.disabled = true
				slot_btn.add_theme_stylebox_override("disabled", _make_box_style(Color(0.11, 0.10, 0.07), Color(0.96, 0.72, 0.24), 1, 2))
				slot_btn.add_theme_color_override("font_disabled_color", Color(0.98, 0.84, 0.42))
				_slots_row.add_child(slot_btn)
				_slot_buttons.append(slot_btn)
				continue
			var nm := str(mon.get("display_name", "?")).substr(0, 7).to_upper()
			var hp_v: int = int(mon.get("hp", 0))
			var max_hp_v: int = maxi(1, int(mon.get("max_hp", 1)))
			var st := str(mon.get("status", "")).strip_edges().to_upper().substr(0, 3)
			var is_active := (i == _active_party_index)
			var is_fainted := (hp_v <= 0)
			var matchup := evaluate_party_matchup(mon, _enemy_battler)

			var state_tag: String = "FNT" if is_fainted else (st if not st.is_empty() else str(matchup["label"]))
			if is_active:
				state_tag = "ACTIVE"
			slot_btn.text = "[%d] %s\n%d/%d %s" % [i + 1, nm, hp_v, max_hp_v, state_tag]
			slot_btn.disabled = is_active or is_fainted

			var border_col: Color = Color(1.0, 0.84, 0.28) if is_active else (Color(0.40, 0.24, 0.26) if is_fainted else (matchup["color"] as Color))
			var bg_col: Color = Color(0.18, 0.16, 0.08) if is_active else (Color(0.08, 0.08, 0.10) if is_fainted else Color(0.09, 0.13, 0.20))
			slot_btn.add_theme_stylebox_override("normal", _make_box_style(bg_col, border_col, 1, 2))
			slot_btn.add_theme_stylebox_override("hover", _make_box_style(bg_col.lightened(0.16), Color(0.32, 0.98, 1.0), 2, 2))
			slot_btn.add_theme_stylebox_override("disabled", _make_box_style(bg_col, border_col.darkened(0.35), 1, 2))
			slot_btn.add_theme_color_override("font_color", Color(0.98, 0.96, 0.92))
			slot_btn.add_theme_color_override("font_disabled_color", Color(0.56, 0.60, 0.66))

			# Embedded miniature HP bar along bottom edge of slot button
			var hp_ratio := clampf(float(hp_v) / float(max_hp_v), 0.0, 1.0)
			var hp_col := Color(0.22, 0.88, 0.44) if hp_ratio > 0.5 else (Color(1.0, 0.68, 0.16) if hp_ratio > 0.22 else Color(0.96, 0.28, 0.28))
			var bar := ColorRect.new()
			bar.color = hp_col
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bar.anchor_left = 0.05
			bar.anchor_right = 0.05 + 0.90 * hp_ratio
			bar.anchor_top = 0.88
			bar.anchor_bottom = 0.96
			slot_btn.add_child(bar)

			var target_idx := i
			slot_btn.pressed.connect(func() -> void: select_party_slot(target_idx))
		else:
			slot_btn.text = "[%d]\nEMPTY" % (i + 1)
			slot_btn.disabled = true
			slot_btn.add_theme_stylebox_override("disabled", _make_box_style(Color(0.06, 0.07, 0.10), Color(0.20, 0.24, 0.30), 1, 2))
			slot_btn.add_theme_color_override("font_disabled_color", Color(0.38, 0.42, 0.48))

		_slots_row.add_child(slot_btn)
		_slot_buttons.append(slot_btn)


func get_slot_button(index: int) -> Button:
	if index < 0 or index >= _slot_buttons.size():
		return null
	return _slot_buttons[index]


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


class _SwapVignetteDrawer extends Control:
	var vignette_alpha: float = 0.0

	func _draw() -> void:
		if vignette_alpha <= 0.01:
			return
		var a := vignette_alpha
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.16, 0.24, 0.22 * a))
		# Crisp cyan storm-glass vignette border
		draw_rect(Rect2(Vector2(2.0, 2.0), size - Vector2(4.0, 4.0)), Color(0.22, 0.94, 1.0, 0.72 * a), false, 3.0)
		draw_rect(Rect2(Vector2(6.0, 6.0), size - Vector2(12.0, 12.0)), Color(0.22, 0.94, 1.0, 0.28 * a), false, 1.0)

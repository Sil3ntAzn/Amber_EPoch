class_name BattleTutorialController
extends CanvasLayer

## Lightweight, non-intrusive First-Battle Onboarding Tutorial (res://battle/battle_tutorial_controller.gd).
## Activates ONLY during the player's first battle against Rival Vex when:
##   not GameState.get_flag("battle_tutorial_completed", false) and TrainerSettings.battle_tutorial_prompts
## Displays 4 contextual storm-glass micro-callouts while slowing Engine.time_scale = 0.15:
##   1. Cooldown Combat (on battle start)
##   2. Telegraph Dodging (first telegraphed enemy strike)
##   3. Tactical Bench Swap (active HP < 60% or resisted matchup)
##   4. Primal Awakening (Primal Charge reaches 100%)
## Dismissed via ui_accept or the highlighted hotkey; supports SKIP TUTORIAL [ESC].

signal callout_shown(step_id: String)
signal callout_dismissed(step_id: String)
signal tutorial_completed(skipped: bool)

const TUTORIAL_FLAG_KEY: String = "battle_tutorial_completed"
const SLOW_TIME_SCALE: float = 0.15

const CALLOUT_SPECS: Dictionary = {
	"cooldown_combat": {
		"index": 1,
		"title": "1/4  REAL-TIME COOLDOWN COMBAT",
		"body": "Moves recharge in real time—weave basic strikes while heavy cooldowns recover.",
		"hint": "[ENTER / 1-4] CONTINUE",
		"highlight_rect": Rect2(6.0, 196.0, 372.0, 40.0),
		"card_pos": Vector2(22.0, 106.0),
		"accent": Color(0.24, 0.94, 1.0),
	},
	"telegraph_dodging": {
		"index": 2,
		"title": "2/4  TELEGRAPH DODGING & GUARD",
		"body": "Red/amber ground shapes warn of incoming strikes—move or use Protect to evade!",
		"hint": "[ENTER / SPACE] CONTINUE",
		"highlight_rect": Rect2(44.0, 82.0, 296.0, 96.0),
		"card_pos": Vector2(22.0, 12.0),
		"accent": Color(1.0, 0.44, 0.24),
	},
	"tactical_bench_swap": {
		"index": 3,
		"title": "3/4  TACTICAL BENCH SWAP",
		"body": "Hold [TAB] or press [1-6] to slow time and swap party members mid-fight.",
		"hint": "[ENTER / TAB] CONTINUE",
		"highlight_rect": Rect2(6.0, 178.0, 120.0, 20.0),
		"card_pos": Vector2(22.0, 96.0),
		"accent": Color(0.42, 0.90, 1.0),
	},
	"primal_awakening": {
		"index": 4,
		"title": "4/4  PRIMAL AWAKENING READY",
		"body": "Primal Charge full! Press [R] to trigger Primal Awakening.",
		"hint": "[ENTER / R] CONTINUE",
		"highlight_rect": Rect2(6.0, 178.0, 372.0, 20.0),
		"card_pos": Vector2(22.0, 96.0),
		"accent": Color(1.0, 0.80, 0.24),
	},
}

const STEP_ORDER: Array[String] = [
	"cooldown_combat",
	"telegraph_dodging",
	"tactical_bench_swap",
	"primal_awakening",
]

@export var pixel_font: Font

var is_active: bool = false
var current_step_id: String = ""
var completed_steps: PackedStringArray = PackedStringArray()

var _player_battler: ArenaBattler = null
var _enemy_battler: ArenaBattler = null
var _battle_hud: BattleHUD = null
var _arena_env: ArenaEnvironment = null
var _pending_queue: Array[String] = []
var _is_showing_callout: bool = false
var _saved_time_scale: float = 1.0
var _anim_t: float = 0.0

var _root: Control = null
var _highlight_layer: _TutorialHighlightDrawer = null
var _card: PanelContainer = null
var _title_lbl: Label = null
var _body_lbl: Label = null
var _hint_lbl: Label = null
var _ok_btn: Button = null
var _skip_btn: Button = null


static func should_activate_for_battle(battle_context: Dictionary) -> bool:
	if bool(GameState.get_flag(TUTORIAL_FLAG_KEY, false)):
		return false
	if not TrainerSettings.battle_tutorial_prompts:
		return false
	if bool(battle_context.get("is_first_rival_battle", false)):
		return true
	var t_id := str(battle_context.get("trainer_id", "")).strip_edges().to_lower()
	var t_name := str(battle_context.get("trainer_name", "")).strip_edges().to_lower()
	return t_id.contains("rival_vex") or t_id.contains("vex_lab") or t_name.contains("rival vex") or t_name == "vex"


func _ready() -> void:
	layer = 82
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_root.visible = false


func _exit_tree() -> void:
	_disconnect_battlers()
	if _is_showing_callout:
		Engine.time_scale = TrainerSettings.get_base_time_scale() if TrainerSettings != null else 1.0
		_is_showing_callout = false


func attach_to_battle(
	battle_context: Dictionary,
	player: ArenaBattler,
	enemy: ArenaBattler,
	hud: BattleHUD,
	env: ArenaEnvironment = null
) -> bool:
	if not should_activate_for_battle(battle_context):
		is_active = false
		return false

	_disconnect_battlers()
	_player_battler = player
	_enemy_battler = enemy
	_battle_hud = hud
	_arena_env = env
	is_active = true
	completed_steps = PackedStringArray()
	_pending_queue.clear()

	if is_instance_valid(_player_battler):
		if not _player_battler.hp_changed.is_connected(_on_player_hp_changed):
			_player_battler.hp_changed.connect(_on_player_hp_changed)
		if _player_battler.has_signal("primal_charge_changed") and not _player_battler.primal_charge_changed.is_connected(_on_player_primal_changed):
			_player_battler.primal_charge_changed.connect(_on_player_primal_changed)

	if is_instance_valid(_arena_env):
		if not _arena_env.hazard_telegraph_spawned.is_connected(_on_hazard_telegraph_spawned):
			_arena_env.hazard_telegraph_spawned.connect(_on_hazard_telegraph_spawned)

	# Beat 1 triggers immediately on battle start
	_trigger_step("cooldown_combat")
	_check_resisted_matchup_trigger()
	return true


func _disconnect_battlers() -> void:
	if is_instance_valid(_player_battler):
		if _player_battler.hp_changed.is_connected(_on_player_hp_changed):
			_player_battler.hp_changed.disconnect(_on_player_hp_changed)
		if _player_battler.has_signal("primal_charge_changed") and _player_battler.primal_charge_changed.is_connected(_on_player_primal_changed):
			_player_battler.primal_charge_changed.disconnect(_on_player_primal_changed)
	if is_instance_valid(_arena_env):
		if _arena_env.hazard_telegraph_spawned.is_connected(_on_hazard_telegraph_spawned):
			_arena_env.hazard_telegraph_spawned.disconnect(_on_hazard_telegraph_spawned)


func notify_enemy_telegraph() -> void:
	if is_active:
		_trigger_step("telegraph_dodging")


func _on_hazard_telegraph_spawned(_preset_id: String, _center: Vector2) -> void:
	notify_enemy_telegraph()


func _on_player_hp_changed(cur_hp: int, max_hp_v: int) -> void:
	if not is_active or max_hp_v <= 0 or cur_hp <= 0:
		return
	if float(cur_hp) / float(max_hp_v) < 0.60:
		_trigger_step("tactical_bench_swap")


func _check_resisted_matchup_trigger() -> void:
	if not is_active or not is_instance_valid(_player_battler) or not is_instance_valid(_enemy_battler):
		return
	var has_attack := false
	var any_neutral_or_better := false
	for mv in _player_battler.moves:
		if mv == null or mv.category == MoveVFXData.Category.STATUS or mv.power <= 0:
			continue
		has_attack = true
		var eff := _enemy_battler.get_type_effectiveness(mv.element_type, _enemy_battler.types)
		if eff >= 1.0:
			any_neutral_or_better = true
			break
	if has_attack and not any_neutral_or_better:
		_trigger_step("tactical_bench_swap")


func _on_player_primal_changed(charge: float, is_awakened: bool) -> void:
	if not is_active:
		return
	if not is_awakened and charge >= ArenaBattler.PRIMAL_MAX_CHARGE:
		_trigger_step("primal_awakening")


func _trigger_step(step_id: String) -> void:
	if not is_active or not CALLOUT_SPECS.has(step_id):
		return
	if completed_steps.has(step_id) or current_step_id == step_id or _pending_queue.has(step_id):
		return
	if _is_showing_callout:
		_pending_queue.append(step_id)
		return
	_present_step(step_id)


func _present_step(step_id: String) -> void:
	var spec: Dictionary = CALLOUT_SPECS[step_id] as Dictionary
	current_step_id = step_id
	_is_showing_callout = true
	_saved_time_scale = Engine.time_scale
	Engine.time_scale = SLOW_TIME_SCALE

	var accent: Color = spec["accent"] as Color
	if is_instance_valid(_card):
		_card.position = spec["card_pos"] as Vector2
		_card.add_theme_stylebox_override("panel", _make_box_style(Color(0.05, 0.08, 0.14, 0.96), accent, 2, 6))
	if is_instance_valid(_title_lbl):
		_title_lbl.text = str(spec["title"])
		_title_lbl.add_theme_color_override("font_color", accent)
	if is_instance_valid(_body_lbl):
		_body_lbl.text = str(spec["body"])
	if is_instance_valid(_hint_lbl):
		_hint_lbl.text = str(spec["hint"])
	if is_instance_valid(_highlight_layer):
		_highlight_layer.highlight_rect = spec["highlight_rect"] as Rect2
		_highlight_layer.accent_color = accent
		_highlight_layer.queue_redraw()

	if is_instance_valid(_root):
		_root.visible = true
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -3.0)
	callout_shown.emit(step_id)


func dismiss_current_callout() -> void:
	if not _is_showing_callout:
		return
	var finished_id := current_step_id
	if not finished_id.is_empty() and not completed_steps.has(finished_id):
		completed_steps.append(finished_id)

	current_step_id = ""
	_is_showing_callout = false
	Engine.time_scale = TrainerSettings.get_base_time_scale() if TrainerSettings != null else 1.0
	if is_instance_valid(_root):
		_root.visible = false
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
	callout_dismissed.emit(finished_id)

	if not _pending_queue.is_empty():
		var next_step: String = _pending_queue.pop_front()
		_present_step(next_step)
		return

	if completed_steps.size() >= STEP_ORDER.size():
		_finish_tutorial(false)


func skip_tutorial() -> void:
	if not is_active:
		return
	_pending_queue.clear()
	current_step_id = ""
	_is_showing_callout = false
	Engine.time_scale = TrainerSettings.get_base_time_scale() if TrainerSettings != null else 1.0
	if is_instance_valid(_root):
		_root.visible = false
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
	_finish_tutorial(true)


func _finish_tutorial(skipped: bool) -> void:
	is_active = false
	_disconnect_battlers()
	GameState.set_flag(TUTORIAL_FLAG_KEY, true, false)
	GameState.set_flag("battle_tutorial_complete", true, true)
	tutorial_completed.emit(skipped)


func _unhandled_input(event: InputEvent) -> void:
	if not _is_showing_callout:
		return

	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		skip_tutorial()
		return

	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		dismiss_current_callout()
		return

	# Allow highlighted step hotkey to dismiss seamlessly
	match current_step_id:
		"cooldown_combat":
			for act in ["move_1", "move_2", "move_3", "move_4"]:
				if InputMap.has_action(act) and event.is_action_pressed(act):
					dismiss_current_callout()
					return
		"telegraph_dodging":
			if (InputMap.has_action("guard") and event.is_action_pressed("guard")) or (InputMap.has_action("dodge") and event.is_action_pressed("dodge")):
				dismiss_current_callout()
				return
		"tactical_bench_swap":
			if event is InputEventKey:
				var k := event as InputEventKey
				if k.pressed and not k.echo and (k.keycode == KEY_TAB or (k.keycode >= KEY_1 and k.keycode <= KEY_6)):
					dismiss_current_callout()
					return
		"primal_awakening":
			var r_hit := InputMap.has_action("primal_awaken") and event.is_action_pressed("primal_awaken")
			if not r_hit and event is InputEventKey:
				var rk := event as InputEventKey
				r_hit = rk.pressed and not rk.echo and rk.keycode == KEY_R
			if r_hit:
				dismiss_current_callout()
				return


func _process(delta: float) -> void:
	if not _is_showing_callout:
		return
	var unscaled_dt: float = delta / maxf(0.05, Engine.time_scale)
	_anim_t += unscaled_dt
	if is_instance_valid(_highlight_layer):
		_highlight_layer.pulse_t = _anim_t
		_highlight_layer.queue_redraw()


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "BattleTutorialRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_highlight_layer = _TutorialHighlightDrawer.new()
	_highlight_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_highlight_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_highlight_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.add_child(_highlight_layer)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(340.0, 0.0)
	_card.position = Vector2(22.0, 102.0)
	_card.add_theme_stylebox_override("panel", _make_box_style(Color(0.05, 0.08, 0.14, 0.96), Color(0.24, 0.94, 1.0), 2, 6))
	_root.add_child(_card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	_card.add_child(vbox)

	_title_lbl = Label.new()
	_style_label(_title_lbl, 8, Color(0.28, 0.96, 1.0))
	vbox.add_child(_title_lbl)

	_body_lbl = Label.new()
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_body_lbl, 7, Color(0.96, 0.96, 0.92))
	vbox.add_child(_body_lbl)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 6)
	vbox.add_child(footer)

	_hint_lbl = Label.new()
	_hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(_hint_lbl, 6, Color(1.0, 0.86, 0.36))
	footer.add_child(_hint_lbl)

	_ok_btn = _make_btn("GOT IT", Color(0.10, 0.24, 0.28), Color(0.24, 0.94, 1.0))
	_ok_btn.pressed.connect(dismiss_current_callout)
	footer.add_child(_ok_btn)

	_skip_btn = _make_btn("SKIP TUTORIAL [ESC]", Color(0.26, 0.12, 0.14), Color(0.92, 0.40, 0.44))
	_skip_btn.pressed.connect(skip_tutorial)
	footer.add_child(_skip_btn)


func _make_btn(label_txt: String, bg: Color, border: Color) -> Button:
	var btn := Button.new()
	btn.text = label_txt
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 6)
	btn.add_theme_stylebox_override("normal", _make_box_style(bg, border.darkened(0.25), 1, 3))
	btn.add_theme_stylebox_override("hover", _make_box_style(bg.lightened(0.16), border, 1, 3))
	btn.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))
	return btn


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


class _TutorialHighlightDrawer extends Control:
	var highlight_rect: Rect2 = Rect2()
	var accent_color: Color = Color(0.24, 0.94, 1.0)
	var pulse_t: float = 0.0

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.04, 0.08, 0.36))
		if highlight_rect.size.x > 1.0 and highlight_rect.size.y > 1.0:
			var pad: float = 1.5 + sin(pulse_t * 6.0) * 1.5
			var r := highlight_rect.grow(pad)
			draw_rect(r, Color(accent_color.r, accent_color.g, accent_color.b, 0.14))
			draw_rect(r, accent_color, false, 2.0)

class_name BattleTutorialController
extends CanvasLayer

## Prof. Ginkgo's First-Battle Field Guide Tutorial (res://battle/battle_tutorial_controller.gd).
## Carved-basalt (#1A1B20), aged-bronze (#8C6239), and warm amber (#F4A236) beveled 9-slice StyleBoxTexture
## overlay with Prof. Ginkgo's portrait badge, progress pips (● ○ ○ ○), and pulsing amber spotlight + arrow.
##
## Activates ONLY during the player's first battle against Rival Vex when:
##   not GameState.get_flag("battle_tutorial_completed", false) and TrainerSettings.battle_tutorial_prompts
## Displays 4 contextual field-guide tips while PAUSING the battle:
##   1. Real-Time Cooldown Combat (on battle start)
##   2. Telegraph Dodging & Shielding (first telegraphed enemy strike)
##   3. Tactical Bench Swap (active HP < 60% or resisted matchup)
##   4. Primal Awakening Ready (Primal Charge reaches 100%)

signal callout_shown(step_id: String)
signal callout_dismissed(step_id: String)
signal tutorial_completed(skipped: bool)

const TUTORIAL_FLAG_KEY: String = "battle_tutorial_completed"
const SLOW_TIME_SCALE: float = 0.15
const PROF_PORTRAIT_PATH: String = "res://assets/characters/main_characters/portraits/professor.png"
const FONT_SZ_TITLE: int = 8
const FONT_SZ_BODY: int = 6

const CALLOUT_SPECS: Dictionary = {
	"cooldown_combat": {
		"index": 1,
		"title": "REAL-TIME COOLDOWN COMBAT",
		"body": "Moves recharge in real time—weave quick strikes while heavy cooldowns recover.",
		"hint": "[ENTER / 1-4] CONTINUE",
		"highlight_rect": Rect2(30.0, 209.0, 324.0, 27.0),
		"card_pos": Vector2(18.0, 98.0),
		"arrow_dir": "down",
		"arrow_target_x": 156.0,
	},
	"telegraph_dodging": {
		"index": 2,
		"title": "TELEGRAPH DODGING & SHIELDING",
		"body": "Warm ground rings warn of heavy strikes—dash [SPACE] or Guard [SHIFT / G] to evade cleanly!",
		"hint": "[ENTER / SPACE] CONTINUE",
		"highlight_rect": Rect2(44.0, 96.0, 296.0, 88.0),
		"card_pos": Vector2(18.0, 12.0),
		"arrow_dir": "down",
		"arrow_target_x": 192.0,
	},
	"tactical_bench_swap": {
		"index": 3,
		"title": "TACTICAL PARTNER SWITCH",
		"body": "Press [Z / X / C] for instant bench swaps, or [TAB] / click a partner to open the Switch Wheel.",
		"hint": "[ENTER / TAB] CONTINUE",
		"highlight_rect": Rect2(30.0, 198.0, 44.0, 40.0),
		"card_pos": Vector2(18.0, 96.0),
		"arrow_dir": "down",
		"arrow_target_x": 52.0,
	},
	"primal_awakening": {
		"index": 4,
		"title": "PRIMAL AWAKENING READY",
		"body": "Your Primal gauge is charged! Press [R] to unleash Primal Awakening.",
		"hint": "[ENTER / R] CONTINUE",
		"highlight_rect": Rect2(256.0, 209.0, 30.0, 29.0),
		"card_pos": Vector2(18.0, 102.0),
		"arrow_dir": "down",
		"arrow_target_x": 271.0,
	},
}

const STEP_ORDER: Array[String] = [
	"cooldown_combat",
	"telegraph_dodging",
	"tactical_bench_swap",
	"primal_awakening",
]

@export var pixel_font: Font
@export var pause_battle_during_callout: bool = true

var is_active: bool = false
var current_step_id: String = ""
var completed_steps: PackedStringArray = PackedStringArray()
var pause_handler: Callable = Callable()

var _font: Font = null
var _title_font: Font = null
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
var _portrait_tex: TextureRect = null
var _pips_ctrl: _TutorialProgressPips = null
var _step_counter_lbl: Label = null
var _title_lbl: Label = null
var _paused_pill: PanelContainer = null
var _paused_badge: Label = null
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
	_font = MesozoicUIStyle.get_pixel_font()
	_title_font = MesozoicUIStyle.get_title_font()
	pixel_font = _font
	_build_ui()
	_root.visible = false


func _set_tutorial_paused(paused: bool) -> void:
	if not pause_battle_during_callout:
		return
	if pause_handler.is_valid():
		pause_handler.call(paused)
	elif is_inside_tree() and get_tree() != null:
		get_tree().paused = paused


func _exit_tree() -> void:
	_disconnect_battlers()
	if _is_showing_callout:
		_set_tutorial_paused(false)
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
	var step_idx: int = int(spec.get("index", 1))
	current_step_id = step_id
	_is_showing_callout = true
	_saved_time_scale = Engine.time_scale
	_set_tutorial_paused(true)

	if is_instance_valid(_card):
		_card.position = spec["card_pos"] as Vector2
		_card.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_basalt_9slice(8, 7, false))
	if is_instance_valid(_pips_ctrl):
		_pips_ctrl.current_step = step_idx
		_pips_ctrl.total_steps = STEP_ORDER.size()
		_pips_ctrl.queue_redraw()
	if is_instance_valid(_step_counter_lbl):
		_step_counter_lbl.text = "%d/%d" % [step_idx, STEP_ORDER.size()]
	if is_instance_valid(_title_lbl):
		_title_lbl.text = str(spec["title"])
	if is_instance_valid(_paused_pill):
		_paused_pill.visible = pause_battle_during_callout
	if is_instance_valid(_paused_badge):
		_paused_badge.visible = pause_battle_during_callout
	if is_instance_valid(_body_lbl):
		_body_lbl.text = str(spec["body"])
	if is_instance_valid(_hint_lbl):
		_hint_lbl.text = str(spec["hint"])
	if is_instance_valid(_highlight_layer):
		_highlight_layer.highlight_rect = spec["highlight_rect"] as Rect2
		_highlight_layer.arrow_dir = str(spec.get("arrow_dir", "down"))
		_highlight_layer.arrow_target_x = float(spec.get("arrow_target_x", 192.0))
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
	_set_tutorial_paused(false)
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
	_set_tutorial_paused(false)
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
	if event is InputEventKey:
		var ck := event as InputEventKey
		if ck.pressed and not ck.echo and ck.keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			get_viewport().set_input_as_handled()
			dismiss_current_callout()
			return

	# Allow highlighted step hotkey to dismiss seamlessly and trigger its corresponding battle action
	match current_step_id:
		"cooldown_combat":
			var move_acts := ["move_1", "move_2", "move_3", "move_4"]
			for mi in range(move_acts.size()):
				var act: String = move_acts[mi]
				if InputMap.has_action(act) and event.is_action_pressed(act):
					dismiss_current_callout()
					if is_instance_valid(_battle_hud):
						_battle_hud.trigger_move_slot(mi)
					get_viewport().set_input_as_handled()
					return
		"telegraph_dodging":
			if InputMap.has_action("dodge") and event.is_action_pressed("dodge"):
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
				if is_instance_valid(_battle_hud) and is_instance_valid(_player_battler) and _player_battler.can_primal_awaken():
					_battle_hud.primal_awaken_requested.emit()
				get_viewport().set_input_as_handled()
				return


func _process(delta: float) -> void:
	if not _is_showing_callout:
		return
	var unscaled_dt: float = delta / maxf(0.05, Engine.time_scale)
	_anim_t += unscaled_dt
	if is_instance_valid(_highlight_layer):
		_highlight_layer.pulse_t = _anim_t
		if is_instance_valid(_card):
			_highlight_layer.card_rect = Rect2(_card.position, _card.size)
		_highlight_layer.queue_redraw()


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "BattleTutorialRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	MesozoicUIStyle.apply_theme(_root)
	add_child(_root)

	_highlight_layer = _TutorialHighlightDrawer.new()
	_highlight_layer.name = "TutorialAmberHighlightLayer"
	_highlight_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_highlight_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_highlight_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.add_child(_highlight_layer)

	# Chamfered carved-basalt & aged-bronze 9-slice Field Guide Banner
	_card = PanelContainer.new()
	_card.name = "GinkgoFieldGuideCard"
	_card.custom_minimum_size = Vector2(348.0, 0.0)
	_card.size = Vector2(348.0, 74.0)
	_card.position = Vector2(18.0, 102.0)
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_card.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_basalt_9slice(8, 7, false))
	_root.add_child(_card)

	var outer_hb := HBoxContainer.new()
	outer_hb.add_theme_constant_override("separation", 7)
	_card.add_child(outer_hb)

	# Left Column: Prof. Ginkgo Framed Portrait Badge + Nameplate
	var port_vb := VBoxContainer.new()
	port_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	port_vb.add_theme_constant_override("separation", 2)
	outer_hb.add_child(port_vb)

	var port_frame := PanelContainer.new()
	port_frame.name = "ProfGinkgoPortraitBadge"
	port_frame.custom_minimum_size = Vector2(46.0, 46.0)
	port_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	port_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	port_frame.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.make_chamfered_card_9slice(Color("#121318"), MesozoicUIStyle.COL_BRONZE_BORDER, 2, 2, 2, true)
	)
	port_vb.add_child(port_frame)

	var port_stack := Control.new()
	port_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	port_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	port_stack.clip_contents = true
	port_stack.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	port_frame.add_child(port_stack)

	var port_bg := _PortraitWarmGlowBackdrop.new()
	port_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	port_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	port_stack.add_child(port_bg)

	_portrait_tex = TextureRect.new()
	_portrait_tex.name = "ProfGinkgoPortraitTex"
	_portrait_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	_portrait_tex.offset_left = 1.0
	_portrait_tex.offset_right = -1.0
	_portrait_tex.offset_top = 1.0
	_portrait_tex.offset_bottom = 0.0
	_portrait_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists(PROF_PORTRAIT_PATH):
		_portrait_tex.texture = ResourceLoader.load(PROF_PORTRAIT_PATH) as Texture2D
	port_stack.add_child(_portrait_tex)

	var ginkgo_tag := PanelContainer.new()
	ginkgo_tag.name = "ProfGinkgoNameplate"
	ginkgo_tag.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.make_chamfered_card_9slice(Color("#241B11"), MesozoicUIStyle.COL_BRONZE_DIM, 3, 2, 1, false)
	)
	port_vb.add_child(ginkgo_tag)

	var ginkgo_lbl := Label.new()
	ginkgo_lbl.text = "PROF. GINKGO"
	ginkgo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ginkgo_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(ginkgo_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	ginkgo_tag.add_child(ginkgo_lbl)

	# Right Column: Header (Title + Progress Pips + PAUSED) | Body Copy | Footer (Hint + Beveled Buttons)
	var content_vb := VBoxContainer.new()
	content_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_vb.add_theme_constant_override("separation", 4)
	outer_hb.add_child(content_vb)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 5)
	content_vb.add_child(header_row)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 2)
	header_row.add_child(title_vb)

	_title_lbl = Label.new()
	_title_lbl.name = "TutorialTitleLabel"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.clip_text = true
	_style_label(_title_lbl, FONT_SZ_TITLE, MesozoicUIStyle.COL_AMBER_GOLD, true)
	title_vb.add_child(_title_lbl)

	var pip_row := HBoxContainer.new()
	pip_row.name = "TutorialProgressRow"
	pip_row.add_theme_constant_override("separation", 4)
	title_vb.add_child(pip_row)

	_pips_ctrl = _TutorialProgressPips.new()
	_pips_ctrl.name = "TutorialProgressPips"
	_pips_ctrl.custom_minimum_size = Vector2(34.0, 7.0)
	_pips_ctrl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pip_row.add_child(_pips_ctrl)

	_step_counter_lbl = Label.new()
	_step_counter_lbl.name = "TutorialStepCounterLabel"
	_step_counter_lbl.text = "1/4"
	_step_counter_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_step_counter_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_MUTED_SAND, false)
	pip_row.add_child(_step_counter_lbl)

	_paused_pill = PanelContainer.new()
	_paused_pill.name = "TutorialPausedPill"
	_paused_pill.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_paused_pill.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.make_chamfered_card_9slice(Color("#271D11"), MesozoicUIStyle.COL_AMBER_GOLD, 5, 2, 1, false)
	)
	header_row.add_child(_paused_pill)

	_paused_badge = Label.new()
	_paused_badge.name = "TutorialPausedBadge"
	_paused_badge.text = "PAUSED"
	_paused_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_paused_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_paused_badge, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	_paused_pill.add_child(_paused_badge)

	var div_line := ColorRect.new()
	div_line.custom_minimum_size = Vector2(0.0, 1.0)
	div_line.color = Color("#34291E")
	content_vb.add_child(div_line)

	_body_lbl = Label.new()
	_body_lbl.name = "TutorialBodyLabel"
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_label(_body_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_CREAM_TEXT, false)
	content_vb.add_child(_body_lbl)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 5)
	content_vb.add_child(footer)

	_hint_lbl = Label.new()
	_hint_lbl.name = "TutorialHintLabel"
	_hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_hint_lbl, FONT_SZ_BODY, Color("#D8B872"), false)
	footer.add_child(_hint_lbl)

	_ok_btn = _make_beveled_btn("GOT IT", true)
	_ok_btn.name = "TutorialGotItBtn"
	_ok_btn.pressed.connect(dismiss_current_callout)
	footer.add_child(_ok_btn)

	_skip_btn = _make_beveled_btn("SKIP [ESC]", false)
	_skip_btn.name = "TutorialSkipBtn"
	_skip_btn.pressed.connect(skip_tutorial)
	footer.add_child(_skip_btn)


func _make_beveled_btn(label_txt: String, is_primary: bool) -> Button:
	var btn := Button.new()
	btn.text = label_txt
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var f: Font = _title_font if (is_primary and _title_font != null) else _font
	if f != null:
		btn.add_theme_font_override("font", f)
	btn.add_theme_font_size_override("font_size", FONT_SZ_BODY)
	var bg := Color("#3E2810") if is_primary else Color("#201D1A")
	var bd := MesozoicUIStyle.COL_AMBER_GOLD if is_primary else Color("#735638")
	var bg_h := Color("#523616") if is_primary else Color("#2E2720")
	var bd_h := MesozoicUIStyle.COL_AMBER_BRIGHT if is_primary else MesozoicUIStyle.COL_BRONZE_LIGHT
	var ph := 7 if is_primary else 6
	btn.add_theme_stylebox_override("normal", MesozoicUIStyle.make_chamfered_card_9slice(bg, bd, ph, 3, 2, false))
	btn.add_theme_stylebox_override("hover", MesozoicUIStyle.make_chamfered_card_9slice(bg_h, bd_h, ph, 3, 2, false))
	btn.add_theme_stylebox_override("focus", MesozoicUIStyle.make_chamfered_card_9slice(bg_h, MesozoicUIStyle.COL_AMBER_BRIGHT, ph, 3, 2, false))
	btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.make_chamfered_card_9slice(bg.darkened(0.18), MesozoicUIStyle.COL_AMBER_BRIGHT, ph, 3, 2, true))
	btn.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT if is_primary else Color("#CFC2A8"))
	btn.add_theme_color_override("font_hover_color", Color("#FFF6D2"))
	btn.add_theme_color_override("font_focus_color", Color("#FFF6D2"))
	return btn


func _style_label(lbl: Label, sz: int, color: Color, bold: bool = false) -> void:
	var f: Font = _title_font if (bold and _title_font != null) else _font
	if f != null:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", color)


class _PortraitWarmGlowBackdrop extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(0.0, 0.0, w, h), Color("#111015"))
		draw_rect(Rect2(0.0, h * 0.45, w, h * 0.55), Color("#1D1610"))
		var c := Vector2(w * 0.5, h * 0.52)
		draw_circle(c, w * 0.44, Color(Color("#F4A236"), 0.14))
		draw_circle(c, w * 0.28, Color(Color("#FFE28A"), 0.16))


class _TutorialProgressPips extends Control:
	## Compact amber progress pips (● ○ ○ ○) drawn pixel-crisp for steps 1..4.
	var current_step: int = 1
	var total_steps: int = 4

	func _draw() -> void:
		var step_w := 8.0
		var cy := floorf(size.y * 0.5)
		for i in range(total_steps):
			var cx := 3.0 + float(i) * step_w
			var idx := i + 1
			if idx == current_step:
				# Bright gleaming amber active pip (5x5 beveled diamond/dot)
				draw_rect(Rect2(cx - 2.0, cy - 2.0, 5.0, 5.0), Color("#7D4B12"))
				draw_rect(Rect2(cx - 1.0, cy - 2.0, 3.0, 5.0), Color("#F4A236"))
				draw_rect(Rect2(cx - 2.0, cy - 1.0, 5.0, 3.0), Color("#F4A236"))
				draw_rect(Rect2(cx - 1.0, cy - 1.0, 2.0, 2.0), Color("#FFE694"))
			elif idx < current_step:
				# Completed warm bronze-amber pip
				draw_rect(Rect2(cx - 1.0, cy - 1.0, 3.0, 3.0), Color("#C98330"))
			else:
				# Upcoming dim carved hollow socket (○)
				draw_rect(Rect2(cx - 2.0, cy - 1.0, 5.0, 3.0), Color("#5E4B38"))
				draw_rect(Rect2(cx - 1.0, cy - 2.0, 3.0, 5.0), Color("#5E4B38"))
				draw_rect(Rect2(cx - 1.0, cy - 1.0, 3.0, 3.0), Color("#18161B"))


class _TutorialHighlightDrawer extends Control:
	## Soft warm pulsing amber (#F4A236) target outline + bobbing pixel-art directional arrow pointer.
	var highlight_rect: Rect2 = Rect2()
	var card_rect: Rect2 = Rect2()
	var arrow_dir: String = "down"
	var arrow_target_x: float = 192.0
	var pulse_t: float = 0.0

	func _draw() -> void:
		# Subtle dark-basalt scrim over the paused battlefield
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.028, 0.038, 0.34))
		if highlight_rect.size.x <= 1.0 or highlight_rect.size.y <= 1.0:
			return

		var wave := 0.5 + 0.5 * sin(pulse_t * 4.2)
		var grow_px := 1.0 + wave * 1.5
		var r := highlight_rect.grow(grow_px)
		var amber := Color("#F4A236")
		var glow_hi := Color("#FFE28A")

		# Soft warm outer halo (3 layered low-alpha rings) + crisp warm amber border
		draw_rect(r.grow(2.0), Color(amber.r, amber.g, amber.b, 0.12 + 0.08 * wave), false, 2.0)
		draw_rect(r, Color(amber.r, amber.g, amber.b, 0.10 + 0.06 * wave), true)
		draw_rect(r, Color(amber.r, amber.g, amber.b, 0.78 + 0.22 * wave), false, 2.0)

		# Crisp hammered-gold corner accent brackets
		var arm := 6.0
		var ccol := Color(glow_hi.r, glow_hi.g, glow_hi.b, 0.85 + 0.15 * wave)
		var tl := r.position
		var tr := Vector2(r.end.x, r.position.y)
		var bl := Vector2(r.position.x, r.end.y)
		var br := r.end
		draw_line(tl, tl + Vector2(arm, 0.0), ccol, 1.5)
		draw_line(tl, tl + Vector2(0.0, arm), ccol, 1.5)
		draw_line(tr, tr + Vector2(-arm, 0.0), ccol, 1.5)
		draw_line(tr, tr + Vector2(0.0, arm), ccol, 1.5)
		draw_line(bl, bl + Vector2(arm, 0.0), ccol, 1.5)
		draw_line(bl, bl + Vector2(0.0, -arm), ccol, 1.5)
		draw_line(br, br + Vector2(-arm, 0.0), ccol, 1.5)
		draw_line(br, br + Vector2(0.0, -arm), ccol, 1.5)

		# Subtle bobbing amber directional arrow pointer aimed at the highlighted dock/target
		if arrow_dir == "down":
			var bob := floorf(sin(pulse_t * 5.0) * 2.0)
			var ax := clampf(arrow_target_x, r.position.x + 12.0, r.end.x - 12.0)
			var tip_y := r.position.y - 4.0 + bob
			# Dark outline chevron + warm amber fill + bright gold top edge
			var outline_pts := PackedVector2Array([
				Vector2(ax, tip_y + 2.0),
				Vector2(ax - 7.0, tip_y - 6.0),
				Vector2(ax - 3.0, tip_y - 6.0),
				Vector2(ax - 3.0, tip_y - 11.0),
				Vector2(ax + 3.0, tip_y - 11.0),
				Vector2(ax + 3.0, tip_y - 6.0),
				Vector2(ax + 7.0, tip_y - 6.0),
			])
			draw_colored_polygon(outline_pts, Color("#1A120A"))
			var fill_pts := PackedVector2Array([
				Vector2(ax, tip_y),
				Vector2(ax - 5.0, tip_y - 5.0),
				Vector2(ax - 2.0, tip_y - 5.0),
				Vector2(ax - 2.0, tip_y - 10.0),
				Vector2(ax + 2.0, tip_y - 10.0),
				Vector2(ax + 2.0, tip_y - 5.0),
				Vector2(ax + 5.0, tip_y - 5.0),
			])
			draw_colored_polygon(fill_pts, amber)
			draw_line(Vector2(ax - 2.0, tip_y - 9.5), Vector2(ax + 2.0, tip_y - 9.5), glow_hi, 1.0)

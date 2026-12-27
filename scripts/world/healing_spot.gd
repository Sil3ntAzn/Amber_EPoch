class_name HealingSpot
extends StaticBody2D

## Interactable healing campfire, prehistoric hot spring, or Med-Bay Nurse counter.
## In the Amber-Core Med-Bay, drives the streamlined 1-click prompt ("Restore your party?" [Yes / No])
## and fast ~1.8s MedBayHealer / HealingTray orb sequence with zero multi-box outro lock-in.

signal party_healed_at_spot(spot_name: String)
signal pokerus_nurse_alert_triggered(dialogue_lines: PackedStringArray)

const POKERUS_NURSE_LINES: PackedStringArray = [
	"Wait a moment—our Amber-Core scanners detected something remarkable! Your partner is carrying Pokérus, a rare symbiotic Amber-Strain microbe!",
	"Don't worry—it's completely harmless! Any partner touched by it gains 2x EV training stats permanently, even after the active strain subsides.",
	"While active, it can spread to adjacent party slots after battle—and storing an infected partner in the AmberBox PC preserves the strain indefinitely!",
]

@export var spot_name: String = "CAMPFIRE"
@export_enum("campfire", "spring") var spot_kind: String = "campfire"
@export var respawn_offset: Vector2 = Vector2(0, 20)
@export var callout_font: Font
@export var use_medbay_nurse_dialogue: bool = false

var _nurse_modal_layer: CanvasLayer = null
var _nurse_busy: bool = false
var _active_player: OverworldPlayer = null
var _pending_pokerus_alert_this_heal: bool = false
var _medbay_healer: MedBayHealer = null
var _nurse_modal_opened_msec: int = 0
var _nurse_yes_btn: Button = null
var _nurse_no_btn: Button = null
var _nurse_pokerus_next_btn: Button = null
var _heal_guard_node: Node = null


func _ready() -> void:
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("healing_spots"):
		add_to_group("healing_spots")
	if use_medbay_nurse_dialogue:
		_ensure_healer()


func _exit_tree() -> void:
	_close_nurse_modal()
	_clear_heal_guard()
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)
		_active_player = null
	_nurse_busy = false


func _ensure_healer() -> MedBayHealer:
	if not is_instance_valid(_medbay_healer):
		_medbay_healer = MedBayHealer.new()
		_medbay_healer.name = "MedBayHealerCoordinator"
		add_child(_medbay_healer)
	return _medbay_healer


func get_medbay_healer() -> MedBayHealer:
	return _ensure_healer()


func interact(player: OverworldPlayer = null) -> void:
	if _nurse_busy:
		return
	if use_medbay_nurse_dialogue and DisplayServer.get_name() != "headless" and is_inside_tree():
		_open_medbay_nurse_prompt(player)
		return
	_execute_instant_heal()


func _execute_instant_heal() -> void:
	var scene_path := ""
	if is_inside_tree() and get_tree() != null and get_tree().current_scene != null:
		scene_path = get_tree().current_scene.scene_file_path

	MedBayHealer.restore_party_preserving_pokerus(scene_path, global_position + respawn_offset, spot_name, true)
	_pending_pokerus_alert_this_heal = false
	if use_medbay_nurse_dialogue and GameState != null:
		if GameState.check_and_trigger_medbay_pokerus_alert():
			_pending_pokerus_alert_this_heal = true
			pokerus_nurse_alert_triggered.emit(POKERUS_NURSE_LINES)

	_spawn_heal_vfx()
	_spawn_callout("ALL HEALED UP!", Color(0.65, 0.98, 0.62))
	if AudioManager != null:
		AudioManager.play_jingle("heal_party")
	else:
		BattleSFX.play_heal_chime(self)
	party_healed_at_spot.emit(spot_name)


func _open_medbay_nurse_prompt(player: OverworldPlayer) -> void:
	## Streamlined carved-bronze Pokémon Med-Bay prompt (ZERO StyleBoxFlat!):
	## Nurse portrait bezel + "Welcome to the Med-Bay! Restore your party?" + [YES] / [NO]
	## Full keyboard ([A/D], [E/Enter], [Esc]) & Gamepad support!
	_nurse_busy = true
	_active_player = player
	_nurse_modal_opened_msec = Time.get_ticks_msec()
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)

	var party_count := MedBayHealer.get_active_party_count()
	var already_healthy := MedBayHealer.is_party_already_healthy()
	_close_nurse_modal()
	_nurse_modal_layer = CanvasLayer.new()
	_nurse_modal_layer.name = "MedBayNurseDialogueLayer"
	_nurse_modal_layer.layer = 66
	add_child(_nurse_modal_layer)
	MesozoicUIStyle.push_modal_overlay(_nurse_modal_layer)

	var panel := PanelContainer.new()
	panel.name = "MedBayQuickPromptPanel"
	panel.position = Vector2(46.0, 162.0)
	panel.size = Vector2(292.0, 64.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 7.0, 10.0, 7.0))
	_nurse_modal_layer.add_child(panel)

	var root_hb := HBoxContainer.new()
	root_hb.add_theme_constant_override("separation", 8)
	panel.add_child(root_hb)

	var nurse_tex := BW2SpriteAtlas.load_tex("res://assets/portraits/nurse_joy.png")
	if nurse_tex != null:
		var por_bezel := PanelContainer.new()
		por_bezel.name = "NurseJoyPortraitBezel"
		por_bezel.custom_minimum_size = Vector2(44.0, 44.0)
		por_bezel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		por_bezel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		por_bezel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_bronze", 4.0, 4.0, 4.0, 4.0))
		root_hb.add_child(por_bezel)
		var por := TextureRect.new()
		por.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		por.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		por.custom_minimum_size = Vector2(36.0, 36.0)
		por.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		por.texture = nurse_tex
		por_bezel.add_child(por)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 4)
	root_hb.add_child(vb)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 4)
	vb.add_child(header_row)

	var spark_ico := TextureRect.new()
	spark_ico.texture = MesozoicUIStyle.make_amber_spark4_icon(7)
	spark_ico.custom_minimum_size = Vector2(7.0, 7.0)
	spark_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spark_ico.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	spark_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	header_row.add_child(spark_ico)

	var fnt: Font = callout_font if callout_font != null else MesozoicUIStyle.get_pixel_font()
	var sp_lbl := Label.new()
	sp_lbl.text = "MED-BAY NURSE"
	if fnt != null:
		sp_lbl.add_theme_font_override("font", fnt)
	sp_lbl.add_theme_font_size_override("font_size", 6)
	sp_lbl.add_theme_color_override("font_color", Color("#FFE28A"))
	header_row.add_child(sp_lbl)

	var prompt_lbl := Label.new()
	prompt_lbl.name = "NursePromptLabel"
	if party_count == 0:
		prompt_lbl.text = "Welcome! Visit Prof. Von Valencius at his Lab for your first partner—bring your team back anytime for a free heal!"
	elif already_healthy:
		prompt_lbl.text = "Welcome! Restore your party? (Already in top shape!)"
	else:
		prompt_lbl.text = "Welcome! Shall I restore your tired partners to full health?"
	prompt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if fnt != null:
		prompt_lbl.add_theme_font_override("font", fnt)
	prompt_lbl.add_theme_font_size_override("font_size", 5)
	prompt_lbl.add_theme_color_override("font_color", Color("#F5EFE6"))
	vb.add_child(prompt_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	vb.add_child(btn_row)

	if party_count == 0:
		var ok_btn := _make_nurse_btn("GOT IT! [E]", true)
		ok_btn.name = "HealNoButton"
		btn_row.add_child(ok_btn)
		_nurse_yes_btn = null
		_nurse_no_btn = ok_btn
		if AudioManager != null:
			AudioManager.play_ui_sfx("dialogue")
		ok_btn.call_deferred("grab_focus")
		ok_btn.pressed.connect(func() -> void:
			if AudioManager != null:
				AudioManager.play_ui_sfx("confirm")
			_finish_nurse_session()
		)
		return

	var yes_btn := _make_nurse_btn("YES — HEAL", true)
	yes_btn.name = "HealYesButton"
	var no_btn := _make_nurse_btn("NO [ESC]", false)
	no_btn.name = "HealNoButton"
	btn_row.add_child(yes_btn)
	btn_row.add_child(no_btn)
	_nurse_yes_btn = yes_btn
	_nurse_no_btn = no_btn

	var nav_row: Array[Control] = [yes_btn, no_btn]
	UIFocusHelper.ensure_focus_mode_all(nav_row)
	UIFocusHelper.wire_horizontal_row(nav_row, true)

	if AudioManager != null:
		AudioManager.play_ui_sfx("dialogue")
	yes_btn.call_deferred("grab_focus")

	yes_btn.pressed.connect(func() -> void:
		if AudioManager != null:
			AudioManager.play_ui_sfx("confirm")
		_close_nurse_modal()
		_clear_heal_guard()
		_heal_guard_node = Node.new()
		_heal_guard_node.name = "MedBayHealSequenceGuard"
		add_child(_heal_guard_node)
		MesozoicUIStyle.push_modal_overlay(_heal_guard_node)
		var healer := _ensure_healer()
		var stage := MedBayHealer.find_interior_stage(self)
		var res := await healer.run_fast_heal_sequence(
			self,
			stage,
			_active_player,
			spot_name,
			global_position + respawn_offset,
			callout_font,
			false
		)
		_clear_heal_guard()
		if not is_inside_tree():
			return
		if bool(res.get("pokerus_alert", false)):
			pokerus_nurse_alert_triggered.emit(POKERUS_NURSE_LINES)
			_show_one_time_pokerus_notice()
		else:
			_active_player = null
			_nurse_busy = false
		party_healed_at_spot.emit(spot_name)
	)
	no_btn.pressed.connect(func() -> void:
		if AudioManager != null:
			AudioManager.play_ui_sfx("cancel")
		_finish_nurse_session()
	)


func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(_nurse_modal_layer):
		return
	if Time.get_ticks_msec() - _nurse_modal_opened_msec < 120:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if is_instance_valid(_nurse_no_btn):
			_nurse_no_btn.pressed.emit()
		elif is_instance_valid(_nurse_pokerus_next_btn):
			_nurse_pokerus_next_btn.pressed.emit()
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode in [KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT]:
				if is_instance_valid(_nurse_yes_btn) and is_instance_valid(_nurse_no_btn):
					get_viewport().set_input_as_handled()
					if AudioManager != null:
						AudioManager.play_sfx("ui_cursor", 0.02, -5.0)
					if _nurse_yes_btn.has_focus():
						_nurse_no_btn.grab_focus()
					else:
						_nurse_yes_btn.grab_focus()
			elif k.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				get_viewport().set_input_as_handled()
				if is_instance_valid(_nurse_pokerus_next_btn):
					_nurse_pokerus_next_btn.pressed.emit()
				elif is_instance_valid(_nurse_no_btn) and _nurse_no_btn.has_focus():
					_nurse_no_btn.pressed.emit()
				elif is_instance_valid(_nurse_yes_btn):
					_nurse_yes_btn.pressed.emit()
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			if jb.button_index == JOY_BUTTON_B:
				get_viewport().set_input_as_handled()
				if is_instance_valid(_nurse_no_btn):
					_nurse_no_btn.pressed.emit()
				elif is_instance_valid(_nurse_pokerus_next_btn):
					_nurse_pokerus_next_btn.pressed.emit()
			elif jb.button_index == JOY_BUTTON_A:
				get_viewport().set_input_as_handled()
				if is_instance_valid(_nurse_pokerus_next_btn):
					_nurse_pokerus_next_btn.pressed.emit()
				elif is_instance_valid(_nurse_no_btn) and _nurse_no_btn.has_focus():
					_nurse_no_btn.pressed.emit()
				elif is_instance_valid(_nurse_yes_btn):
					_nurse_yes_btn.pressed.emit()


func _show_one_time_pokerus_notice() -> void:
	## Rare one-time Amber-Strain Pokérus briefing after the quick heal completes (Carved-Bronze 9-slice!).
	_close_nurse_modal()
	_nurse_modal_opened_msec = Time.get_ticks_msec()
	_nurse_modal_layer = CanvasLayer.new()
	_nurse_modal_layer.name = "MedBayPokerusAlertLayer"
	_nurse_modal_layer.layer = 66
	add_child(_nurse_modal_layer)
	MesozoicUIStyle.push_modal_overlay(_nurse_modal_layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(16.0, 152.0)
	panel.size = Vector2(352.0, 76.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 7.0, 10.0, 7.0))
	_nurse_modal_layer.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)

	var fnt: Font = callout_font if callout_font != null else MesozoicUIStyle.get_pixel_font()
	var sp_lbl := Label.new()
	sp_lbl.text = "MED-BAY NURSE • POKÉRUS SCAN"
	if fnt != null:
		sp_lbl.add_theme_font_override("font", fnt)
	sp_lbl.add_theme_font_size_override("font_size", 6)
	sp_lbl.add_theme_color_override("font_color", Color("#DC96FF"))
	vb.add_child(sp_lbl)

	var body_lbl := Label.new()
	body_lbl.text = POKERUS_NURSE_LINES[0]
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if fnt != null:
		body_lbl.add_theme_font_override("font", fnt)
	body_lbl.add_theme_font_size_override("font_size", 5)
	body_lbl.add_theme_color_override("font_color", Color("#F5EFE6"))
	vb.add_child(body_lbl)

	var pkrs_idx: Array[int] = [0]
	var next_btn := _make_nurse_btn("CONTINUE [E / ENTER]", true)
	_nurse_pokerus_next_btn = next_btn
	vb.add_child(next_btn)
	next_btn.call_deferred("grab_focus")
	next_btn.pressed.connect(func() -> void:
		pkrs_idx[0] += 1
		if AudioManager != null:
			AudioManager.play_ui_sfx("dialogue" if pkrs_idx[0] < POKERUS_NURSE_LINES.size() else "confirm")
		if pkrs_idx[0] < POKERUS_NURSE_LINES.size():
			body_lbl.text = POKERUS_NURSE_LINES[pkrs_idx[0]]
			next_btn.text = "CONTINUE [E / ENTER]" if pkrs_idx[0] < POKERUS_NURSE_LINES.size() - 1 else "GOT IT! [E]"
		else:
			_finish_nurse_session()
	)


func _make_nurse_btn(label_txt: String, is_primary: bool = false) -> Button:
	var b := Button.new()
	b.text = label_txt
	b.custom_minimum_size = Vector2(0.0, 17.0)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var fnt: Font = callout_font if callout_font != null else MesozoicUIStyle.get_pixel_font()
	MesozoicUIStyle.style_bronze_button(b, fnt, 5, is_primary, false)
	return b


func _close_nurse_modal() -> void:
	_nurse_yes_btn = null
	_nurse_no_btn = null
	_nurse_pokerus_next_btn = null
	if is_instance_valid(_nurse_modal_layer):
		MesozoicUIStyle.pop_modal_overlay(_nurse_modal_layer)
		_nurse_modal_layer.queue_free()
		_nurse_modal_layer = null


func _clear_heal_guard() -> void:
	if is_instance_valid(_heal_guard_node):
		MesozoicUIStyle.pop_modal_overlay(_heal_guard_node)
		_heal_guard_node.queue_free()
		_heal_guard_node = null


func _finish_nurse_session() -> void:
	_close_nurse_modal()
	_clear_heal_guard()
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)
		_active_player = null
	_nurse_busy = false


func _spawn_heal_vfx() -> void:
	if not is_inside_tree():
		return
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = 22
	p.lifetime = 0.75
	p.direction = Vector2(0.0, -1.0)
	p.spread = 65.0
	p.gravity = Vector2(0.0, -18.0)
	p.initial_velocity_min = 24.0
	p.initial_velocity_max = 58.0
	p.scale_amount_min = 2.0
	p.scale_amount_max = 3.5
	p.color = Color(1.0, 0.74, 0.30, 0.95) if spot_kind == "campfire" else Color(0.62, 0.98, 0.56, 0.95)
	add_child(p)
	p.emitting = true
	if get_tree() != null:
		get_tree().create_timer(p.lifetime + 0.15).timeout.connect(p.queue_free, CONNECT_ONE_SHOT)


func _spawn_callout(text: String, color: Color) -> void:
	if not is_inside_tree():
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(-72, -32)
	lbl.custom_minimum_size = Vector2(144, 0)
	lbl.z_index = 40
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.07))
	lbl.add_theme_constant_override("outline_size", 2)
	if callout_font != null:
		lbl.add_theme_font_override("font", callout_font)
	add_child(lbl)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(lbl, "position:y", lbl.position.y - 20.0, 0.90)
	tween.tween_property(lbl, "modulate:a", 0.0, 0.90)
	tween.chain().tween_callback(lbl.queue_free)

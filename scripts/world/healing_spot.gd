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


func _ready() -> void:
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("healing_spots"):
		add_to_group("healing_spots")
	if use_medbay_nurse_dialogue:
		_ensure_healer()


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
	## Streamlined 1-click prompt: "Restore your party?" with [Yes] pre-selected / [No].
	## Clicking [Yes] immediately hides the box, plays the snappy ~1.8s orb sequence, bows,
	## shows a single crisp toast ("All healed up!" / "Your partners are already in top shape!"),
	## and releases movement with zero extra outro lock-in box!
	_nurse_busy = true
	_active_player = player
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)

	var already_healthy := MedBayHealer.is_party_already_healthy()
	_close_nurse_modal()
	_nurse_modal_layer = CanvasLayer.new()
	_nurse_modal_layer.name = "MedBayNurseDialogueLayer"
	_nurse_modal_layer.layer = 66
	add_child(_nurse_modal_layer)

	var panel := PanelContainer.new()
	panel.name = "MedBayQuickPromptPanel"
	panel.position = Vector2(72.0, 166.0)
	panel.size = Vector2(240.0, 58.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.09, 0.12, 0.94)
	sb.border_color = Color("#C89B4B")
	sb.anti_aliasing = false
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(7)
	panel.add_theme_stylebox_override("panel", sb)
	_nurse_modal_layer.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 6)
	vb.add_child(header_row)

	var sp_lbl := Label.new()
	sp_lbl.text = "MED-BAY NURSE"
	if callout_font != null:
		sp_lbl.add_theme_font_override("font", callout_font)
	sp_lbl.add_theme_font_size_override("font_size", 7)
	sp_lbl.add_theme_color_override("font_color", Color("#FFB84D"))
	header_row.add_child(sp_lbl)

	var prompt_lbl := Label.new()
	prompt_lbl.name = "NursePromptLabel"
	if already_healthy:
		prompt_lbl.text = "Restore your party? (Already in top shape!)"
	else:
		prompt_lbl.text = "Restore your party?"
	prompt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if callout_font != null:
		prompt_lbl.add_theme_font_override("font", callout_font)
	prompt_lbl.add_theme_font_size_override("font_size", 7)
	prompt_lbl.add_theme_color_override("font_color", Color("#F5EFE6"))
	vb.add_child(prompt_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	vb.add_child(btn_row)

	var yes_btn := _make_nurse_btn("YES", Color("#A8FF72"))
	yes_btn.name = "HealYesButton"
	var no_btn := _make_nurse_btn("NO", Color(0.62, 0.66, 0.72))
	no_btn.name = "HealNoButton"
	btn_row.add_child(yes_btn)
	btn_row.add_child(no_btn)

	if AudioManager != null:
		AudioManager.play_ui_sfx("dialogue")
	yes_btn.call_deferred("grab_focus")

	yes_btn.pressed.connect(func() -> void:
		if AudioManager != null:
			AudioManager.play_ui_sfx("confirm")
		_close_nurse_modal()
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


func _show_one_time_pokerus_notice() -> void:
	## Rare one-time Amber-Strain Pokérus briefing after the quick heal completes.
	_close_nurse_modal()
	_nurse_modal_layer = CanvasLayer.new()
	_nurse_modal_layer.name = "MedBayPokerusAlertLayer"
	_nurse_modal_layer.layer = 66
	add_child(_nurse_modal_layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(16.0, 152.0)
	panel.size = Vector2(352.0, 76.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.09, 0.13, 0.96)
	sb.border_color = Color("#DC96FF")
	sb.anti_aliasing = false
	sb.set_border_width_all(2)
	sb.set_content_margin_all(7)
	panel.add_theme_stylebox_override("panel", sb)
	_nurse_modal_layer.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)

	var sp_lbl := Label.new()
	sp_lbl.text = "MED-BAY NURSE • POKÉRUS SCAN"
	if callout_font != null:
		sp_lbl.add_theme_font_override("font", callout_font)
	sp_lbl.add_theme_font_size_override("font_size", 7)
	sp_lbl.add_theme_color_override("font_color", Color("#DC96FF"))
	vb.add_child(sp_lbl)

	var body_lbl := Label.new()
	body_lbl.text = POKERUS_NURSE_LINES[0]
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if callout_font != null:
		body_lbl.add_theme_font_override("font", callout_font)
	body_lbl.add_theme_font_size_override("font_size", 6)
	body_lbl.add_theme_color_override("font_color", Color("#F5EFE6"))
	vb.add_child(body_lbl)

	var pkrs_idx: Array[int] = [0]
	var next_btn := _make_nurse_btn("CONTINUE [E / ENTER]", Color("#DC96FF"))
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


func _make_nurse_btn(label_txt: String, border_col: Color) -> Button:
	var b := Button.new()
	b.text = label_txt
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if callout_font != null:
		b.add_theme_font_override("font", callout_font)
	b.add_theme_font_size_override("font_size", 7)
	var nsb := StyleBoxFlat.new()
	nsb.bg_color = Color(0.11, 0.13, 0.18, 0.96)
	nsb.border_color = border_col.darkened(0.28)
	nsb.set_border_width_all(1)
	nsb.set_content_margin_all(4)
	nsb.anti_aliasing = false
	var fsb := nsb.duplicate() as StyleBoxFlat
	fsb.bg_color = Color(0.16, 0.19, 0.14, 0.98)
	fsb.border_color = border_col
	b.add_theme_stylebox_override("normal", nsb)
	b.add_theme_stylebox_override("hover", fsb)
	b.add_theme_stylebox_override("focus", fsb)
	b.add_theme_color_override("font_color", Color("#F5EFE6"))
	return b


func _close_nurse_modal() -> void:
	if is_instance_valid(_nurse_modal_layer):
		_nurse_modal_layer.queue_free()
		_nurse_modal_layer = null


func _finish_nurse_session() -> void:
	_close_nurse_modal()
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

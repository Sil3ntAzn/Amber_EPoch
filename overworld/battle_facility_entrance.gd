class_name BattleFacilityEntrance
extends StaticBody2D

## Interactable Paleo-Tech Overworld Portal for Battle Tower, Battle Dojo, and
## Endgame Superboss Rematch Hubs (Drakeperch Summit & Fusion Apex Sanctum).
## Launches live simulated ArenaBattle bouts powered by BattleTowerManager & BattleDojo.

signal facility_opened(facility_mode: String)
signal bout_launched(battle_context: Dictionary)
signal facility_closed

@export_enum("battle_tower", "battle_dojo", "apex_rematch") var facility_mode: String = "battle_tower"
@export var facility_title: String = "PALEO BATTLE TOWER"
@export var accent_color: Color = Color(1.0, 0.69, 0.13)
@export var secondary_color: Color = Color(0.0, 0.90, 1.0)
@export_file("*.tscn") var battle_scene_path: String = "res://scenes/arena_battle.tscn"
@export var perform_scene_change: bool = true
@export var pixel_font: Font

var _active_player: OverworldPlayer = null
var _overlay: CanvasLayer = null
var _anim_t: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("battle_facilities"):
		add_to_group("battle_facilities")
	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var shape := RectangleShape2D.new()
		shape.size = Vector2(36.0, 20.0)
		col.shape = shape
		add_child(col)


func _process(delta: float) -> void:
	_anim_t += delta
	queue_redraw()


func get_interact_prompt() -> String:
	return facility_title


func interact(player: OverworldPlayer = null) -> CanvasLayer:
	if is_instance_valid(_overlay):
		return _overlay
	_active_player = player
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -1.0)

	_overlay = _build_launcher_overlay()
	if is_inside_tree() and get_tree() != null and get_tree().current_scene != null:
		get_tree().current_scene.add_child(_overlay)
	else:
		add_child(_overlay)
	facility_opened.emit(facility_mode)
	return _overlay


func close_overlay() -> void:
	if is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = null
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)
	_active_player = null
	facility_closed.emit()


func _build_launcher_overlay() -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 82
	layer.process_mode = Node.PROCESS_MODE_ALWAYS

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.72)
	root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(280.0, 152.0)
	panel.add_theme_stylebox_override("panel", _make_box(Color(0.05, 0.07, 0.11, 0.98), accent_color, 2, 8))
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	var title := Label.new()
	title.text = facility_title.to_upper()
	_style_lbl(title, 9, accent_color)
	vb.add_child(title)

	var desc := Label.new()
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if facility_mode == "battle_tower":
		desc.text = "Non-destructive Lv.50 3v3 streak gauntlet. Earn Battle Points (BP) every win & Frontier Boss bonus every 7th bout!"
	elif facility_mode == "apex_rematch":
		desc.text = "Challenge Lv.90+ Sovereign Rematches (Epoch Council, Champion Valeria & Apex Wardens) for high BP payouts."
	else:
		desc.text = "Spar against any unlocked Apex Warden or run repeatable EV/EXP training drills safely (non-lethal)."
	_style_lbl(desc, 6, Color(0.86, 0.92, 0.98))
	vb.add_child(desc)

	var start_btn := Button.new()
	start_btn.text = "LAUNCH BOUT"
	_style_btn(start_btn, Color(0.10, 0.24, 0.28), secondary_color)
	start_btn.pressed.connect(_launch_primary_bout)
	vb.add_child(start_btn)

	var close_btn := Button.new()
	close_btn.text = "EXIT [ESC]"
	_style_btn(close_btn, Color(0.20, 0.10, 0.14), Color(0.92, 0.40, 0.44))
	close_btn.pressed.connect(close_overlay)
	vb.add_child(close_btn)

	start_btn.grab_focus()
	return layer


func _launch_primary_bout() -> void:
	var ctx: Dictionary = {}
	if facility_mode == "battle_tower":
		var btm := BattleTowerManager.new()
		add_child(btm)
		btm.start_tower_run([], false)
		ctx = btm.prepare_next_round()
		btm.queue_free()
	else:
		var dojo := BattleDojo.new()
		add_child(dojo)
		var opp_id := "council_champion_valeria" if facility_mode == "apex_rematch" else "dojo_trial_01_taro"
		ctx = dojo.build_rematch_context(opp_id)
		dojo.queue_free()

	var p := _active_player
	close_overlay()
	bout_launched.emit(ctx)
	if perform_scene_change and not ctx.is_empty():
		GameState.launch_battle(ctx, p, battle_scene_path)


func _make_box(bg: Color, border: Color, bw: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(bw)
	sb.set_content_margin_all(pad)
	return sb


func _style_lbl(lbl: Label, sz: int, col: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)


func _style_btn(btn: Button, bg: Color, border: Color) -> void:
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 7)
	btn.add_theme_stylebox_override("normal", _make_box(bg, border, 1, 4))
	btn.add_theme_stylebox_override("hover", _make_box(bg.lightened(0.14), border.lightened(0.18), 1, 4))
	btn.add_theme_stylebox_override("focus", _make_box(bg.lightened(0.16), Color(1.0, 0.88, 0.30), 2, 4))
	btn.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))


func _draw() -> void:
	var pulse := 0.55 + 0.45 * sin(_anim_t * 4.0)
	draw_rect(Rect2(-20.0, -28.0, 40.0, 32.0), Color(0.08, 0.11, 0.18, 0.98), true)
	draw_rect(Rect2(-20.0, -28.0, 40.0, 32.0), accent_color, false, 1.5)
	draw_rect(Rect2(-12.0, -14.0, 24.0, 18.0), Color(secondary_color.r, secondary_color.g, secondary_color.b, 0.25 + 0.20 * pulse), true)
	draw_rect(Rect2(-12.0, -14.0, 24.0, 18.0), secondary_color, false, 1.0)
	draw_rect(Rect2(-16.0, -25.0, 32.0, 5.0), accent_color.darkened(0.15), true)

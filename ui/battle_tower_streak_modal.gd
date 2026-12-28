class_name BattleTowerStreakModal
extends CanvasLayer

## Carved-Bronze Battle Tower Win-Streak & BP / Relic Shard Payout Modal
## (res://ui/BattleTowerStreakModal.tscn & res://ui/battle_tower_streak_modal.gd).
## Strictly uses res://assets/ui/paleo_tech/ 9-slice StyleBoxTexture assets (ZERO StyleBoxFlat).

signal next_floor_requested
signal retire_requested
signal closed

var _payload: Dictionary = {}
var _panel: PanelContainer = null


func _init() -> void:
	layer = 94
	process_mode = Node.PROCESS_MODE_ALWAYS


func show_streak_reward(payload: Dictionary) -> void:
	MesozoicUIStyle.push_modal_overlay(self)
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
		HUDToastManager.dismiss_all()
	_payload = payload.duplicate(true)
	_build_ui()
	if AudioManager != null:
		AudioManager.play_jingle("badge_get" if bool(_payload.get("was_boss", false)) else "item_get")


func _build_ui() -> void:
	for ch in get_children():
		ch.queue_free()

	var fnt := MesozoicUIStyle.get_pixel_font()
	var title_fnt := MesozoicUIStyle.get_title_font()

	var floor_num := int(_payload.get("floor", _payload.get("streak", 1)))
	var streak := int(_payload.get("streak", floor_num))
	var best_streak := int(_payload.get("best_streak", streak))
	var bp_awarded := int(_payload.get("bp_awarded", 15))
	var shards_awarded := int(_payload.get("relic_shards_awarded", 2))
	var total_bp := int(_payload.get("total_bp", GameState.battle_points if GameState != null else bp_awarded))
	var total_shards := int(_payload.get("total_relic_shards", GameState.get_relic_shards() if (GameState != null and GameState.has_method("get_relic_shards")) else shards_awarded))
	var ai_tier_lbl := str(_payload.get("ai_tier_label", "SUPERBOSS_APEX" if floor_num >= 21 else "WARDEN_TACTICAL"))
	var mode_lbl := str(_payload.get("mode_label", "SUDDEN DEATH")).to_upper()
	var was_boss := bool(_payload.get("was_boss", false))
	var ranked_rp := int(_payload.get("ranked_rating", 0))
	var ranked_delta := int(_payload.get("ranked_delta", 0))
	var ranked_tier := str(_payload.get("ranked_tier", "")).to_upper()
	var ranked_col_hex := str(_payload.get("ranked_tier_color", "#FFE06A"))
	if ranked_rp > 0 and ranked_tier.is_empty():
		var tinfo := BattleTowerManager.get_ranked_tier_info(ranked_rp)
		ranked_tier = str(tinfo.get("name", "GOLD II"))
		ranked_col_hex = str(tinfo.get("color", "#FFE06A"))
	var telemetry: Dictionary = _payload.get("telemetry", {}) as Dictionary if (_payload.get("telemetry", null) is Dictionary) else {}

	var root := Control.new()
	root.name = "BattleTowerStreakModalRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.03, 0.03, 0.05, 0.68)
	root.add_child(scrim)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)

	_panel = PanelContainer.new()
	_panel.name = "TowerStreakPanel"
	_panel.custom_minimum_size = Vector2(332.0, 0.0)
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 7.0, 10.0, 7.0))
	cc.add_child(_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	_panel.add_child(vb)

	# Header Plaque
	var hdr_bar := PanelContainer.new()
	hdr_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr_bar.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("header_bronze_bar", 6.0, 3.0, 6.0, 3.0))
	vb.add_child(hdr_bar)

	var hdr_hb := HBoxContainer.new()
	hdr_hb.add_theme_constant_override("separation", 6)
	hdr_bar.add_child(hdr_hb)

	var title := Label.new()
	title.text = ("★ TYCOON FLOOR %d CLEARED!" % floor_num) if was_boss else ("BATTLE TOWER · FLOOR %d CLEARED" % floor_num)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font", title_fnt)
	title.add_theme_font_size_override("font_size", 7)
	title.add_theme_color_override("font_color", Color("#FFE28A"))
	hdr_hb.add_child(title)

	var mode_pill := PanelContainer.new()
	mode_pill.size_flags_horizontal = Control.SIZE_SHRINK_END
	mode_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mode_pill.custom_minimum_size = Vector2(0.0, 14.0)
	mode_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mode_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", 12.0, 3.0, 12.0, 3.0))
	var mode_l := Label.new()
	mode_l.text = mode_lbl
	mode_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mode_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mode_l.add_theme_font_override("font", title_fnt)
	mode_l.add_theme_font_size_override("font_size", 5)
	mode_l.add_theme_color_override("font_color", Color("#FFF0D4"))
	mode_pill.add_child(mode_l)
	hdr_hb.add_child(mode_pill)

	# Streak, Ranked Tier & AI Tier Row
	var stat_row := HBoxContainer.new()
	stat_row.add_theme_constant_override("separation", 4)
	vb.add_child(stat_row)

	var ai_tier_display := ai_tier_lbl.replace("_", " ")
	var stat_specs: Array[Dictionary] = [
		{ "k": "WIN STREAK", "v": "%d (BEST %d)" % [streak, best_streak], "col": Color("#FFE28A") },
		{ "k": "OPPONENT AI", "v": ai_tier_display, "col": Color("#FF946C") if ai_tier_lbl == "SUPERBOSS_APEX" else Color("#7EE8FF") },
	]
	if ranked_rp > 0:
		var sign_s := "+%d" % ranked_delta if ranked_delta >= 0 else "%d" % ranked_delta
		stat_specs.insert(1, {
			"k": "PB RANKED · %s" % ranked_tier,
			"v": "%d RP (%s)" % [ranked_rp, sign_s],
			"col": Color(ranked_col_hex),
		})
	for spec in stat_specs:
		var cell := PanelContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cell.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 3.0, 6.0, 3.0))
		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 1)
		cell.add_child(cvb)
		var kl := Label.new()
		kl.text = str(spec["k"])
		kl.add_theme_font_override("font", fnt)
		kl.add_theme_font_size_override("font_size", 5)
		kl.add_theme_color_override("font_color", Color("#B4A890"))
		cvb.add_child(kl)
		var vl := Label.new()
		vl.text = str(spec["v"])
		vl.add_theme_font_override("font", title_fnt)
		vl.add_theme_font_size_override("font_size", 6)
		vl.add_theme_color_override("font_color", spec["col"] as Color)
		cvb.add_child(vl)
		stat_row.add_child(cell)

	# Match Combat Telemetry Strip (Damage Dealt, Parries, Dodges, Tag-Ins, MVP)
	if not telemetry.is_empty():
		var telem_card := PanelContainer.new()
		telem_card.name = "TowerMatchTelemetryCard"
		telem_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		telem_card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 7.0, 3.0, 7.0, 3.0))
		vb.add_child(telem_card)

		var t_hb := HBoxContainer.new()
		t_hb.add_theme_constant_override("separation", 6)
		telem_card.add_child(t_hb)

		var dmg_v := int(telemetry.get("total_damage", 0))
		var par_v := int(telemetry.get("parries_landed", 0))
		var ddg_v := int(telemetry.get("dodges_evaded", 0))
		var tag_v := int(telemetry.get("tag_ins", 0))
		var mvp_nm := str(telemetry.get("mvp_name", "")).strip_edges().to_upper()

		var t_metrics := Label.new()
		t_metrics.text = "DMG %d  ·  PARRIES %d  ·  DODGES %d  ·  TAG-INS %d" % [dmg_v, par_v, ddg_v, tag_v]
		t_metrics.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_metrics.add_theme_font_override("font", fnt)
		t_metrics.add_theme_font_size_override("font_size", 5)
		t_metrics.add_theme_color_override("font_color", Color("#DCE4F0"))
		t_hb.add_child(t_metrics)

		if not mvp_nm.is_empty():
			var mvp_lbl := Label.new()
			mvp_lbl.text = "★ MVP: %s" % mvp_nm.left(12)
			mvp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			mvp_lbl.add_theme_font_override("font", title_fnt)
			mvp_lbl.add_theme_font_size_override("font_size", 5)
			mvp_lbl.add_theme_color_override("font_color", Color("#FFE28A"))
			t_hb.add_child(mvp_lbl)

	# Payout Banner (BP + Relic Shards)
	var pay_card := PanelContainer.new()
	pay_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pay_card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 8.0, 5.0, 8.0, 5.0))
	vb.add_child(pay_card)

	var pay_hb := HBoxContainer.new()
	pay_hb.add_theme_constant_override("separation", 8)
	pay_card.add_child(pay_hb)

	var bp_lbl := Label.new()
	bp_lbl.text = "✦ +%d BP  (TOTAL: %d)" % [bp_awarded, total_bp]
	bp_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bp_lbl.add_theme_font_override("font", title_fnt)
	bp_lbl.add_theme_font_size_override("font_size", 7)
	bp_lbl.add_theme_color_override("font_color", Color("#FFF8D4"))
	pay_hb.add_child(bp_lbl)

	var shard_lbl := Label.new()
	shard_lbl.text = "◆ +%d RELIC SHARDS  (%d)" % [shards_awarded, total_shards]
	shard_lbl.add_theme_font_override("font", title_fnt)
	shard_lbl.add_theme_font_size_override("font_size", 7)
	shard_lbl.add_theme_color_override("font_color", Color("#98F4C4"))
	pay_hb.add_child(shard_lbl)

	# Next Floor / Retire Buttons
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 6)
	vb.add_child(btn_row)

	var next_btn := Button.new()
	next_btn.name = "TowerNextFloorBtn"
	next_btn.text = "ASCEND TO FLOOR %d [E / A]" % (floor_num + 1)
	next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next_btn.custom_minimum_size = Vector2(0.0, 18.0)
	next_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(next_btn, fnt, 6, true, false)
	next_btn.pressed.connect(func() -> void:
		next_floor_requested.emit()
		closed.emit()
		queue_free()
	)
	btn_row.add_child(next_btn)

	var ret_btn := Button.new()
	ret_btn.name = "TowerRetireBtn"
	ret_btn.text = "RETIRE & CASH OUT [ESC / B]"
	ret_btn.custom_minimum_size = Vector2(118.0, 18.0)
	ret_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(ret_btn, fnt, 6, false, true)
	ret_btn.pressed.connect(func() -> void:
		retire_requested.emit()
		closed.emit()
		queue_free()
	)
	btn_row.add_child(ret_btn)
	next_btn.call_deferred("grab_focus")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		retire_requested.emit()
		closed.emit()
		queue_free()
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				get_viewport().set_input_as_handled()
				next_floor_requested.emit()
				closed.emit()
				queue_free()
			elif k.keycode == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				retire_requested.emit()
				closed.emit()
				queue_free()
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			if jb.button_index == JOY_BUTTON_A:
				get_viewport().set_input_as_handled()
				next_floor_requested.emit()
				closed.emit()
				queue_free()
			elif jb.button_index == JOY_BUTTON_B:
				get_viewport().set_input_as_handled()
				retire_requested.emit()
				closed.emit()
				queue_free()

class_name WardenRewardModal
extends CanvasLayer

## Carved Bronze-and-Basalt Elemental Warden Crest Victory Modal
## (res://ui/WardenRewardModal.tscn & res://ui/warden_reward_modal.gd)
##
## Showcases the newly earned Elemental Crest with golden gleam VFX,
## Level-Cap raise ticker, TM/Move Manual reward, currency payout, and
## Paleodex/Outpost unlock notice using strictly carved-bronze 9-slice
## StyleBoxTexture assets (ZERO StyleBoxFlat, TEXTURE_FILTER_NEAREST).

signal dismissed

const _CrestArt = preload("res://ui/trophy_crest_art.gd")

var _payload: Dictionary = {}
var _panel: PanelContainer = null
var _cap_lbl: Label = null
var _dismiss_btn: Button = null
var _is_open: bool = false


func _init() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS


func show_trial_victory(reward_payload: Dictionary) -> void:
	MesozoicUIStyle.push_modal_overlay(self)
	_payload = reward_payload.duplicate(true)
	_is_open = true
	_build_ui()
	_animate_level_cap()
	if AudioManager != null:
		AudioManager.play_jingle("badge_get")


func _build_ui() -> void:
	for ch in get_children():
		ch.queue_free()

	var tid := str(_payload.get("trial_id", "trial_01_taro"))
	var prof := WardenIntroDirector.get_warden_profile(tid)
	var trial_num := int(_payload.get("trial_number", prof.get("trial_num", 1)))
	var emblem_name := str(_payload.get("emblem_name", prof.get("emblem_name", "Basalt Emblem"))).to_upper()
	var warden_name := str(_payload.get("warden_name", prof.get("warden_name", "Warden Monty"))).to_upper()
	var accent := Color(str(prof.get("accent_hex", "#F4A236")))
	var prev_cap := int(_payload.get("prev_level_cap", GameState.BASE_LEVEL_CAP))
	var new_cap := int(_payload.get("new_level_cap", GameState.get_current_level_cap()))
	var curr := int(_payload.get("reward_currency", 1200))
	var tm_id := str(_payload.get("reward_item_id", "tm_rock_slide")).replace("_", " ").to_upper()
	var unlock_note := str(_payload.get("outpost_unlock_note", prof.get("outpost_unlock_note", "Crest recorded in Trophy Room & Basalt Haven Outpost!")))

	var fnt := MesozoicUIStyle.get_pixel_font()
	var root := Control.new()
	root.name = "WardenRewardModalRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.04, 0.04, 0.06, 0.68)
	root.add_child(scrim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "WardenRewardPanel"
	_panel.custom_minimum_size = Vector2(324.0, 148.0)
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 12.0, 9.0, 12.0, 9.0)
	)
	center.add_child(_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	_panel.add_child(vb)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 5)
	vb.add_child(hdr)

	var spark := TextureRect.new()
	spark.texture = MesozoicUIStyle.make_amber_spark4_icon(9)
	spark.custom_minimum_size = Vector2(9.0, 9.0)
	spark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr.add_child(spark)

	var title := Label.new()
	title.text = "TRIAL %d CLEARED — %s" % [trial_num, warden_name]
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font", fnt)
	title.add_theme_font_size_override("font_size", 7)
	title.add_theme_color_override("font_color", Color("#FFD872"))
	hdr.add_child(title)

	var pill := PanelContainer.new()
	pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 2.0, 6.0, 2.0))
	hdr.add_child(pill)

	var pl := Label.new()
	pl.text = "+₽%s" % GameState.format_gold(curr)
	pl.add_theme_font_override("font", fnt)
	pl.add_theme_font_size_override("font_size", 6)
	pl.add_theme_color_override("font_color", Color("#FFE26A"))
	pill.add_child(pl)

	# Featured Elemental Crest Showcase with Animated Golden Gleam
	var crest_card := PanelContainer.new()
	crest_card.name = "ElementalCrestShowcaseCard"
	crest_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	crest_card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 8.0, 5.0, 8.0, 5.0))
	vb.add_child(crest_card)

	var chb := HBoxContainer.new()
	chb.add_theme_constant_override("separation", 8)
	crest_card.add_child(chb)

	var bezel := PanelContainer.new()
	bezel.custom_minimum_size = Vector2(44.0, 44.0)
	bezel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bezel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bezel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_amber", 3.0, 3.0, 3.0, 3.0))
	chb.add_child(bezel)

	var gleam := _CrestGleamStage.new()
	gleam.crest_tex = _CrestArt.get_crest_texture(trial_num, true)
	gleam.accent_color = accent
	gleam.custom_minimum_size = Vector2(36.0, 36.0)
	bezel.add_child(gleam)

	var cvb := VBoxContainer.new()
	cvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cvb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cvb.add_theme_constant_override("separation", 2)
	chb.add_child(cvb)

	var emb_lbl := Label.new()
	emb_lbl.text = "%s EARNED!" % emblem_name
	emb_lbl.add_theme_font_override("font", fnt)
	emb_lbl.add_theme_font_size_override("font_size", 7)
	emb_lbl.add_theme_color_override("font_color", Color("#FFF4D2"))
	cvb.add_child(emb_lbl)

	_cap_lbl = Label.new()
	_cap_lbl.text = "LEVEL CAP RAISED: LV. %d -> LV. %d" % [prev_cap, new_cap]
	_cap_lbl.add_theme_font_override("font", fnt)
	_cap_lbl.add_theme_font_size_override("font_size", 5)
	_cap_lbl.add_theme_color_override("font_color", Color("#FFE87A"))
	cvb.add_child(_cap_lbl)

	# TM / Move Manual & Outpost / Paleodex Notice
	var rew_row := PanelContainer.new()
	rew_row.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rew_row.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 11.0, 5.0, 11.0, 5.0))
	vb.add_child(rew_row)

	var rvb := VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 2)
	rew_row.add_child(rvb)

	var tm_lbl := Label.new()
	tm_lbl.text = "MOVE MANUAL REWARD: %s" % tm_id
	tm_lbl.add_theme_font_override("font", fnt)
	tm_lbl.add_theme_font_size_override("font_size", 6)
	tm_lbl.add_theme_color_override("font_color", Color("#9AE6FF"))
	rvb.add_child(tm_lbl)

	var out_lbl := Label.new()
	out_lbl.text = unlock_note
	out_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	out_lbl.add_theme_font_override("font", fnt)
	out_lbl.add_theme_font_size_override("font_size", 5)
	out_lbl.add_theme_color_override("font_color", Color("#F0E6D2"))
	rvb.add_child(out_lbl)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(foot)

	_dismiss_btn = Button.new()
	_dismiss_btn.text = "[E / ENTER] CONTINUE"
	_dismiss_btn.custom_minimum_size = Vector2(138.0, 18.0)
	_dismiss_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_dismiss_btn.add_theme_font_override("font", fnt)
	_dismiss_btn.add_theme_font_size_override("font_size", 6)
	_dismiss_btn.add_theme_color_override("font_color", Color("#FFF6E0"))
	_dismiss_btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 8.0, 3.0, 8.0, 3.0))
	_dismiss_btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 8.0, 3.0, 8.0, 3.0))
	_dismiss_btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 8.0, 3.0, 8.0, 3.0))
	_dismiss_btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", 8.0, 3.0, 8.0, 3.0))
	_dismiss_btn.pressed.connect(dismiss)
	foot.add_child(_dismiss_btn)
	_dismiss_btn.call_deferred("grab_focus")


func _animate_level_cap() -> void:
	var prev_cap := int(_payload.get("prev_level_cap", GameState.BASE_LEVEL_CAP))
	var new_cap := int(_payload.get("new_level_cap", GameState.get_current_level_cap()))
	if not is_inside_tree():
		return
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_method(func(v: float) -> void:
		if is_instance_valid(_cap_lbl):
			_cap_lbl.text = "LEVEL CAP RAISED: LV. %d -> LV. %d" % [prev_cap, int(round(v))]
	, float(prev_cap), float(new_cap), 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func dismiss() -> void:
	if not _is_open:
		return
	_is_open = false
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.0, -2.0, "SFX_UI")
	dismissed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open:
		return
	var confirm := event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")
	if not confirm and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and (k.keycode == KEY_E or k.keycode == KEY_ENTER or k.keycode == KEY_SPACE):
			confirm = true
	if confirm:
		get_viewport().set_input_as_handled()
		dismiss()


class _CrestGleamStage extends Control:
	var crest_tex: Texture2D = null
	var accent_color: Color = Color("#F4A236")
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 16.0, Color(accent_color.r, accent_color.g, accent_color.b, 0.18))
		if crest_tex != null:
			var sz := Vector2(28.0, 28.0)
			draw_texture_rect(crest_tex, Rect2(c - sz * 0.5, sz), false, Color.WHITE)
		# Crisp golden diagonal metallic gleam sweep
		var phase := fmod(_t * 0.9, 1.0)
		if phase < 0.45:
			var sx := lerpf(2.0, size.x - 2.0, phase / 0.45)
			draw_line(Vector2(sx - 5.0, size.y - 3.0), Vector2(sx + 5.0, 3.0), Color(1.0, 0.96, 0.78, 0.70), 2.0)

class_name CutsceneDirector
extends CanvasLayer

## Reusable Octopath × Pokémon BW2 HD-2D Cutscene Director (res://systems/cutscene_director.gd).
## Drives smooth 2.35:1 letterbox bars, scripted Camera3D pans/zooms, pixel-art emote bubbles
## ('!', '?', '...', 'heart') above Sprite3D heads, screen-shake + lighting shifts for Syndicate
## tremors, and dramatic boss-name title cards before Apex Trials & Legendary Fossil encounters!

signal letterbox_changed(active: bool)
signal boss_card_shown(boss_name: String, subtitle: String)
signal emote_shown(emote_kind: String)

const LETTERBOX_BAR_HEIGHT: float = 28.0 # 2.35:1 cinematic aspect framing on 384x240 UI canvas!

var _top_bar: ColorRect = null
var _bot_bar: ColorRect = null
var _flash_rect: ColorRect = null
var _boss_card_root: Control = null
var _boss_title_lbl: Label = null
var _boss_sub_lbl: Label = null
var _letterbox_active: bool = false
var is_letterboxed: bool:
	get:
		return _letterbox_active


func _ready() -> void:
	layer = 84
	_build_layers()


func _build_layers() -> void:
	var root := Control.new()
	root.name = "CutsceneRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	_top_bar = ColorRect.new()
	_top_bar.name = "LetterboxTop"
	_top_bar.color = Color(0.02, 0.02, 0.03, 0.98)
	_top_bar.anchor_left = 0.0
	_top_bar.anchor_right = 1.0
	_top_bar.anchor_top = 0.0
	_top_bar.anchor_bottom = 0.0
	_top_bar.offset_top = -LETTERBOX_BAR_HEIGHT
	_top_bar.offset_bottom = 0.0
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_top_bar)

	_bot_bar = ColorRect.new()
	_bot_bar.name = "LetterboxBottom"
	_bot_bar.color = Color(0.02, 0.02, 0.03, 0.98)
	_bot_bar.anchor_left = 0.0
	_bot_bar.anchor_right = 1.0
	_bot_bar.anchor_top = 1.0
	_bot_bar.anchor_bottom = 1.0
	_bot_bar.offset_top = 0.0
	_bot_bar.offset_bottom = LETTERBOX_BAR_HEIGHT
	_bot_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_bot_bar)

	_flash_rect = ColorRect.new()
	_flash_rect.name = "TremorFlashOverlay"
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(1.0, 0.36, 0.14, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash_rect)

	# Dramatic Boss / Apex Trial Title Card (center-horizontal obsidian gradient band + antique gold hairlines)
	_boss_card_root = Control.new()
	_boss_card_root.name = "BossTitleCard"
	_boss_card_root.visible = false
	_boss_card_root.anchor_left = 0.0
	_boss_card_root.anchor_right = 1.0
	_boss_card_root.anchor_top = 0.36
	_boss_card_root.anchor_bottom = 0.64
	_boss_card_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_boss_card_root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.05, 0.08, 0.86)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_card_root.add_child(bg)

	var line_top := ColorRect.new()
	line_top.anchor_left = 0.08
	line_top.anchor_right = 0.92
	line_top.offset_top = 2.0
	line_top.offset_bottom = 3.5
	line_top.color = Color(0.94, 0.74, 0.32, 0.95)
	_boss_card_root.add_child(line_top)

	var line_bot := ColorRect.new()
	line_bot.anchor_left = 0.08
	line_bot.anchor_right = 0.92
	line_bot.anchor_top = 1.0
	line_bot.anchor_bottom = 1.0
	line_bot.offset_top = -3.5
	line_bot.offset_bottom = -2.0
	line_bot.color = Color(0.94, 0.74, 0.32, 0.95)
	_boss_card_root.add_child(line_bot)

	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 2)
	_boss_card_root.add_child(vb)

	_boss_sub_lbl = Label.new()
	_boss_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_sub_lbl.add_theme_font_override("font", ZoneBannerRibbon.get_subtitle_font())
	_boss_sub_lbl.add_theme_font_size_override("font_size", 6)
	_boss_sub_lbl.add_theme_color_override("font_color", Color(0.92, 0.76, 0.42))
	vb.add_child(_boss_sub_lbl)

	_boss_title_lbl = Label.new()
	_boss_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_title_lbl.add_theme_font_override("font", ZoneBannerRibbon.get_title_font())
	_boss_title_lbl.add_theme_font_size_override("font_size", 14)
	_boss_title_lbl.add_theme_color_override("font_color", Color(0.97, 0.95, 0.90))
	_boss_title_lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.04, 0.92))
	_boss_title_lbl.add_theme_constant_override("shadow_offset_x", 2)
	_boss_title_lbl.add_theme_constant_override("shadow_offset_y", 2)
	vb.add_child(_boss_title_lbl)


func set_letterbox(enabled: bool, duration: float = 0.38) -> void:
	_letterbox_active = enabled
	letterbox_changed.emit(enabled)
	if not is_instance_valid(_top_bar) or not is_instance_valid(_bot_bar):
		return
	var top_end := 0.0 if enabled else -LETTERBOX_BAR_HEIGHT
	var bot_end := LETTERBOX_BAR_HEIGHT if enabled else 0.0
	if is_inside_tree() and duration > 0.01:
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_top_bar, "offset_top", top_end, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(_top_bar, "offset_bottom", top_end + LETTERBOX_BAR_HEIGHT, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(_bot_bar, "offset_top", -bot_end, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(_bot_bar, "offset_bottom", -bot_end + LETTERBOX_BAR_HEIGHT, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_top_bar.offset_top = top_end
		_top_bar.offset_bottom = top_end + LETTERBOX_BAR_HEIGHT
		_bot_bar.offset_top = -bot_end
		_bot_bar.offset_bottom = -bot_end + LETTERBOX_BAR_HEIGHT


func pan_camera_3d(cam: Camera3D, target_pos: Vector3, target_fov: float = -1.0, duration: float = 0.85) -> void:
	if not is_instance_valid(cam) or not is_inside_tree():
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(cam, "position", target_pos, maxf(0.05, duration)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if target_fov > 10.0:
		tw.tween_property(cam, "fov", target_fov, maxf(0.05, duration)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tw.finished


func trigger_syndicate_tremor(cam: Camera3D = null, flash_col: Color = Color(1.0, 0.34, 0.14, 0.26), duration: float = 0.55) -> void:
	if AudioManager != null:
		AudioManager.play_sfx("glitch", 0.0, -2.0)
	if is_instance_valid(_flash_rect) and is_inside_tree():
		var ftw := create_tween()
		ftw.tween_property(_flash_rect, "color", flash_col, 0.12)
		ftw.tween_property(_flash_rect, "color", Color(flash_col.r, flash_col.g, flash_col.b, 0.0), maxf(0.15, duration - 0.12))
	if is_instance_valid(cam) and is_inside_tree():
		var orig := cam.position
		var steps := 8
		var step_d := duration / float(steps)
		var stw := create_tween()
		for i in range(steps):
			var decay := 1.0 - float(i) / float(steps)
			var off := Vector3(randf_range(-0.18, 0.18) * decay, randf_range(-0.10, 0.10) * decay, 0.0)
			stw.tween_property(cam, "position", orig + off, step_d)
		stw.tween_property(cam, "position", orig, 0.06)


func spawn_emote_above_3d(target_3d: Node3D, emote_kind: String = "!", duration: float = 1.4, height_y: float = 1.88) -> Sprite3D:
	## Spawns a crisp pixel-art emote bubble ('!', '?', '...', 'heart') above any 3D Sprite3D actor!
	if not is_instance_valid(target_3d):
		return null
	var col := Color(1.0, 0.34, 0.22) if emote_kind == "!" else (Color(0.96, 0.36, 0.56) if emote_kind == "heart" else Color(1.0, 0.80, 0.24))
	var glyph := "!" if emote_kind == "!" else ("?" if emote_kind == "?" else ("♥" if emote_kind == "heart" else "..."))
	var sp := HD2DEnvironment.make_floating_glyph_bubble_3d(glyph, col)
	sp.position = Vector3(0.0, height_y, 0.0)
	target_3d.add_child(sp)
	emote_shown.emit(emote_kind)
	if is_inside_tree() and duration > 0.0:
		var tw := create_tween()
		tw.tween_property(sp, "position:y", height_y + 0.18, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(maxf(0.1, duration - 0.32))
		tw.tween_property(sp, "modulate:a", 0.0, 0.18)
		tw.tween_callback(func() -> void:
			if is_instance_valid(sp):
				sp.queue_free()
		)
	return sp


func show_boss_title_card(boss_name: String, subtitle: String, hold_sec: float = 1.8) -> void:
	if not is_instance_valid(_boss_card_root):
		return
	_boss_title_lbl.text = boss_name.strip_edges().to_upper()
	_boss_sub_lbl.text = subtitle.strip_edges().to_upper()
	_boss_card_root.visible = true
	_boss_card_root.modulate.a = 0.0
	boss_card_shown.emit(_boss_title_lbl.text, _boss_sub_lbl.text)
	if AudioManager != null:
		AudioManager.play_sfx("intensity_stinger", 0.0, -2.0)
	if is_inside_tree():
		var tw := create_tween()
		tw.tween_property(_boss_card_root, "modulate:a", 1.0, 0.25).set_trans(Tween.TRANS_CUBIC)
		tw.tween_interval(maxf(0.2, hold_sec))
		tw.tween_property(_boss_card_root, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func() -> void:
			if is_instance_valid(_boss_card_root):
				_boss_card_root.visible = false
		)

extends Node

## Global Carved Aged-Bronze & Dark-Basalt HUD Toast & Zone Location Banner Autoload
## (res://scripts/autoload/HUDToastManager.gd).
## - Enforces TEXTURE_FILTER_NEAREST globally with zero StyleBoxFlat regressions.
## - Uses the shared 9-slice carved-bronze frame (`res://assets/ui/paleo_tech/frame_bronze_outer.png`).
## - `show_zone_banner(zone_title, habitat_subtitle)` slides a compact top-left carved-bronze
##   Location Banner in on zone entry for 2.2s, then slides/fades cleanly out.

signal zone_banner_shown(zone_title: String, habitat_subtitle: String)
signal zone_banner_hidden(zone_title: String)

const DEFAULT_HOLD_SEC: float = 2.20
const SLIDE_IN_SEC: float = 0.20
const FADE_OUT_SEC: float = 0.32
const TARGET_POS: Vector2 = Vector2(8.0, 8.0)
const DEFAULT_ACCENT: Color = Color("#FFBE3B")

var _canvas_layer: CanvasLayer = null
var _root: Control = null
var _zone_banner: PanelContainer = null
var _zone_title_lbl: Label = null
var _zone_sub_lbl: Label = null
var _accent_rect: TextureRect = null
var _divider_rect: TextureRect = null
var _zone_tween: Tween = null
var _last_zone_title: String = ""
var _last_zone_subtitle: String = ""

var _toast_panel: PanelContainer = null
var _toast_title_lbl: Label = null
var _toast_sub_lbl: Label = null
var _toast_tween: Tween = null

var _item_banner_panel: PanelContainer = null
var _item_banner_icon: TextureRect = null
var _item_banner_title_lbl: Label = null
var _item_banner_sub_lbl: Label = null
var _item_banner_tween: Tween = null
var _item_banner_queue: Array[Dictionary] = []
var _item_banner_showing: bool = false


func _ready() -> void:
	_ensure_ui_root()


func _ensure_ui_root() -> void:
	if is_instance_valid(_canvas_layer) and is_instance_valid(_root):
		return
	_canvas_layer = CanvasLayer.new()
	_canvas_layer.name = "HUDToastManagerLayer"
	_canvas_layer.layer = 96
	add_child(_canvas_layer)

	_root = Control.new()
	_root.name = "HUDToastRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_canvas_layer.add_child(_root)


func _make_solid_pixel_texture(w: int, h: int, col: Color) -> ImageTexture:
	var img := Image.create(maxi(1, w), maxi(1, h), false, Image.FORMAT_RGBA8)
	img.fill(col)
	return ImageTexture.create_from_image(img)


func _sanitize_diegetic_subtitle(raw: String) -> String:
	var text := raw.strip_edges().to_upper()
	if text.is_empty():
		return ""
	var rx := RegEx.new()
	if rx.compile("^(?:(?:ACT\\s*[123I]+|CLIMAX|SIDE\\s*POI|MAIN\\s*POI|SIDE\\s*QUEST|SIDE\\s*STORY|POST-?GAME)(?:\\s+CLIMAX)?\\s*[·•\\-—:|]+\\s*)+") == OK:
		text = rx.sub(text, "", false).strip_edges()
	return text


func _ensure_zone_banner_nodes() -> void:
	_ensure_ui_root()
	if is_instance_valid(_zone_banner):
		return

	_zone_banner = PanelContainer.new()
	_zone_banner.name = "CarvedBronzeZoneBanner"
	_zone_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zone_banner.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_zone_banner.visible = false
	_zone_banner.position = TARGET_POS
	_zone_banner.custom_minimum_size = Vector2(138.0, 28.0)

	var frame_sb := MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 7.0, 4.0, 8.0, 4.0)
	_zone_banner.add_theme_stylebox_override("panel", frame_sb)
	_root.add_child(_zone_banner)

	var hbox := HBoxContainer.new()
	hbox.name = "BannerRow"
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hbox.add_theme_constant_override("separation", 5)
	_zone_banner.add_child(hbox)

	_accent_rect = TextureRect.new()
	_accent_rect.name = "HabitatAccentBar"
	_accent_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_accent_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_accent_rect.custom_minimum_size = Vector2(2.0, 18.0)
	_accent_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_accent_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_accent_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_accent_rect.texture = _make_solid_pixel_texture(2, 18, DEFAULT_ACCENT)
	hbox.add_child(_accent_rect)

	var vbox := VBoxContainer.new()
	vbox.name = "TextStack"
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vbox.add_theme_constant_override("separation", 1)
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(vbox)

	_zone_title_lbl = Label.new()
	_zone_title_lbl.name = "ZoneTitleLabel"
	_zone_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zone_title_lbl.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	_zone_title_lbl.add_theme_font_size_override("font_size", 8)
	_zone_title_lbl.add_theme_color_override("font_color", Color("#FFF0C2"))
	_zone_title_lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.025, 0.04, 0.72))
	_zone_title_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_zone_title_lbl.add_theme_constant_override("shadow_offset_y", 1)
	vbox.add_child(_zone_title_lbl)

	_divider_rect = TextureRect.new()
	_divider_rect.name = "BronzeHairline"
	_divider_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_divider_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_divider_rect.custom_minimum_size = Vector2(96.0, 1.0)
	_divider_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_divider_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_divider_rect.texture = _make_solid_pixel_texture(64, 1, Color("#B88944"))
	vbox.add_child(_divider_rect)

	_zone_sub_lbl = Label.new()
	_zone_sub_lbl.name = "HabitatSubtitleLabel"
	_zone_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zone_sub_lbl.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
	_zone_sub_lbl.add_theme_font_size_override("font_size", 6)
	_zone_sub_lbl.add_theme_color_override("font_color", Color("#EAD8B5"))
	_zone_sub_lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.025, 0.04, 0.70))
	_zone_sub_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_zone_sub_lbl.add_theme_constant_override("shadow_offset_y", 1)
	vbox.add_child(_zone_sub_lbl)


func show_zone_banner(
	zone_title: String,
	habitat_subtitle: String,
	accent_color: Color = DEFAULT_ACCENT,
	hold_sec: float = DEFAULT_HOLD_SEC
) -> Control:
	## Slides in a compact carved aged-bronze Location Banner in the top-left corner for `hold_sec` (default 2.2s).
	_ensure_zone_banner_nodes()
	if is_instance_valid(_zone_tween):
		_zone_tween.kill()

	var clean_title := zone_title.strip_edges().to_upper()
	if clean_title.is_empty():
		clean_title = "KINDLE ISLES"
	var clean_sub := _sanitize_diegetic_subtitle(habitat_subtitle)
	if clean_sub.is_empty():
		clean_sub = "KINDLE ISLES"

	_last_zone_title = clean_title
	_last_zone_subtitle = clean_sub
	_zone_title_lbl.text = clean_title
	_zone_sub_lbl.text = clean_sub
	_accent_rect.texture = _make_solid_pixel_texture(2, 18, accent_color)
	_divider_rect.texture = _make_solid_pixel_texture(64, 1, accent_color.lerp(Color("#8C6239"), 0.45))

	_zone_title_lbl.clip_text = false
	_zone_sub_lbl.clip_text = false
	_zone_banner.custom_minimum_size = Vector2(138.0, 28.0)
	_zone_banner.reset_size()
	var title_font := MesozoicUIStyle.get_title_font()
	var body_font := MesozoicUIStyle.get_pixel_font()
	var title_w: float = title_font.get_string_size(clean_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x if title_font != null else 0.0
	if title_w <= 0.1:
		title_w = float(clean_title.length()) * 5.8
	var sub_w: float = body_font.get_string_size(clean_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 6).x if body_font != null else 0.0
	if sub_w <= 0.1:
		sub_w = float(clean_sub.length()) * 4.6
	var measured_txt_w: float = maxf(title_w, sub_w) + 28.0
	var snapped_w: float = clampf(ceilf(maxf(_zone_banner.get_combined_minimum_size().x, measured_txt_w)), 138.0, 214.0)
	var snapped_h: float = maxf(28.0, ceilf(_zone_banner.get_combined_minimum_size().y))
	_zone_title_lbl.clip_text = true
	_zone_sub_lbl.clip_text = true
	_zone_banner.custom_minimum_size = Vector2(snapped_w, snapped_h)
	_zone_banner.size = Vector2(snapped_w, snapped_h)
	_zone_banner.visible = true
	_zone_banner.modulate = Color(1.0, 1.0, 1.0, 0.0)
	var start_pos := Vector2(-snapped_w - 8.0, TARGET_POS.y).round()
	_zone_banner.position = start_pos

	zone_banner_shown.emit(clean_title, clean_sub)

	if is_inside_tree():
		_zone_tween = create_tween()
		_zone_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		# Step 1: Crisp slide-in to top-left (8, 8) + fade to full opacity (0.20s)
		_zone_tween.tween_property(_zone_banner, "position", TARGET_POS.round(), SLIDE_IN_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_zone_tween.parallel().tween_property(_zone_banner, "modulate:a", 1.0, SLIDE_IN_SEC * 0.85)
		# Step 2: Hold completely steady at full opacity for hold_sec (2.2s)
		_zone_tween.tween_interval(maxf(0.25, hold_sec))
		# Step 3: Smooth slide-left & fade-out (0.32s)
		_zone_tween.tween_property(_zone_banner, "position", Vector2(-snapped_w * 0.45, TARGET_POS.y).round(), FADE_OUT_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_zone_tween.parallel().tween_property(_zone_banner, "modulate:a", 0.0, FADE_OUT_SEC)
		_zone_tween.tween_callback(func() -> void:
			if is_instance_valid(_zone_banner):
				_zone_banner.visible = false
			zone_banner_hidden.emit(clean_title)
		)

	return _zone_banner


func dismiss_zone_banner() -> void:
	if is_instance_valid(_zone_tween):
		_zone_tween.kill()
	if is_instance_valid(_zone_banner):
		_zone_banner.visible = false
		_zone_banner.modulate.a = 0.0


func get_active_zone_banner() -> Control:
	return _zone_banner


func is_zone_banner_visible() -> bool:
	return is_instance_valid(_zone_banner) and _zone_banner.visible


func get_last_zone_banner_info() -> Dictionary:
	return {
		"title": _last_zone_title,
		"subtitle": _last_zone_subtitle,
		"visible": is_zone_banner_visible(),
	}


func show_banner(
	title: String,
	subtitle: String = "",
	accent_color: Color = DEFAULT_ACCENT,
	hold_sec: float = 2.8
) -> Control:
	## General-purpose top-right carved-bronze milestone/reward banner (Shiny Charm, Story Updates, etc.).
	if SideStoryManager != null and SideStoryManager.has_method("dismiss_side_story_banner"):
		SideStoryManager.dismiss_side_story_banner()
	EpochMedalManager.dismiss_active_toast()
	_ensure_ui_root()
	if not is_instance_valid(_toast_panel):
		_toast_panel = PanelContainer.new()
		_toast_panel.name = "CarvedBronzeGlobalToast"
		_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_toast_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		# Anchor cleanly to TOP-RIGHT so it NEVER collides with top-left ZoneBannerRibbon (max right=212px)!
		_toast_panel.anchor_left = 1.0
		_toast_panel.anchor_right = 1.0
		_toast_panel.anchor_top = 0.0
		_toast_panel.anchor_bottom = 0.0
		_toast_panel.offset_left = -176.0
		_toast_panel.offset_right = -6.0
		_toast_panel.offset_top = 6.0
		_toast_panel.offset_bottom = 38.0
		_toast_panel.custom_minimum_size = Vector2(170.0, 30.0)
		_toast_panel.visible = false
		_toast_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 8.0, 7.0, 8.0, 6.0))
		_root.add_child(_toast_panel)

		var vb := VBoxContainer.new()
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 1)
		_toast_panel.add_child(vb)

		_toast_title_lbl = Label.new()
		_toast_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_toast_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_toast_title_lbl.max_lines_visible = 4
		_toast_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_toast_title_lbl.custom_minimum_size = Vector2(154.0, 0.0)
		_toast_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_toast_title_lbl.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
		_toast_title_lbl.add_theme_font_size_override("font_size", 6)
		_toast_title_lbl.add_theme_color_override("font_color", Color("#FFF0C2"))
		vb.add_child(_toast_title_lbl)

		_toast_sub_lbl = Label.new()
		_toast_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_toast_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_toast_sub_lbl.max_lines_visible = 3
		_toast_sub_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_toast_sub_lbl.custom_minimum_size = Vector2(154.0, 0.0)
		_toast_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_toast_sub_lbl.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
		_toast_sub_lbl.add_theme_font_size_override("font_size", 5)
		_toast_sub_lbl.add_theme_color_override("font_color", Color("#EAD8B5"))
		vb.add_child(_toast_sub_lbl)

	if is_instance_valid(_toast_tween):
		_toast_tween.kill()
	_toast_title_lbl.text = title.strip_edges()
	_toast_title_lbl.add_theme_color_override("font_color", accent_color.lerp(Color("#FFF6D8"), 0.55))
	_toast_sub_lbl.text = subtitle.strip_edges()
	_toast_sub_lbl.visible = not _toast_sub_lbl.text.is_empty()
	_toast_panel.reset_size()
	_toast_panel.offset_left = -176.0
	_toast_panel.offset_right = -6.0
	_toast_panel.offset_top = 6.0
	_toast_panel.visible = true
	_toast_panel.modulate.a = 0.0
	if is_inside_tree():
		_toast_tween = create_tween()
		_toast_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.18)
		_toast_tween.tween_interval(maxf(0.4, hold_sec))
		_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.30)
		_toast_tween.tween_callback(func() -> void:
			if is_instance_valid(_toast_panel):
				_toast_panel.visible = false
		)
	return _toast_panel


func show_toast(
	message: String,
	subtitle: String = "",
	accent_color: Color = DEFAULT_ACCENT,
	hold_sec: float = 2.4
) -> Control:
	return show_banner(message, subtitle, accent_color, hold_sec)


func dismiss_toast() -> void:
	if is_instance_valid(_toast_tween):
		_toast_tween.kill()
	if is_instance_valid(_toast_panel):
		_toast_panel.visible = false
		_toast_panel.modulate.a = 0.0


func _ensure_item_obtained_nodes() -> void:
	_ensure_ui_root()
	if is_instance_valid(_item_banner_panel):
		return
	_item_banner_panel = PanelContainer.new()
	_item_banner_panel.name = "PokemonItemObtainedBanner"
	_item_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_item_banner_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_item_banner_panel.visible = false
	_item_banner_panel.position = Vector2(44.0, 166.0)
	_item_banner_panel.size = Vector2(296.0, 44.0)
	_item_banner_panel.custom_minimum_size = Vector2(296.0, 44.0)
	_item_banner_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 9.0, 6.0, 9.0, 6.0))
	_root.add_child(_item_banner_panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 7)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_item_banner_panel.add_child(hb)

	var ico_wrap := PanelContainer.new()
	ico_wrap.name = "ItemObtainedIconPedestal"
	ico_wrap.custom_minimum_size = Vector2(26.0, 26.0)
	ico_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ico_wrap.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ico_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico_wrap.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 3.0, 3.0, 3.0, 3.0))
	hb.add_child(ico_wrap)

	_item_banner_icon = TextureRect.new()
	_item_banner_icon.name = "ItemObtainedIcon"
	_item_banner_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_item_banner_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_item_banner_icon.custom_minimum_size = Vector2(18.0, 18.0)
	_item_banner_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_item_banner_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico_wrap.add_child(_item_banner_icon)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(vb)

	var fnt: Font = MesozoicUIStyle.get_pixel_font()
	_item_banner_title_lbl = Label.new()
	_item_banner_title_lbl.name = "ItemObtainedHeadline"
	_item_banner_title_lbl.clip_text = true
	_item_banner_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if fnt != null:
		_item_banner_title_lbl.add_theme_font_override("font", fnt)
	_item_banner_title_lbl.add_theme_font_size_override("font_size", 6)
	_item_banner_title_lbl.add_theme_color_override("font_color", Color("#FFE47C"))
	_item_banner_title_lbl.add_theme_color_override("font_shadow_color", Color(0.03, 0.03, 0.05, 0.95))
	_item_banner_title_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_item_banner_title_lbl.add_theme_constant_override("shadow_offset_y", 1)
	vb.add_child(_item_banner_title_lbl)

	_item_banner_sub_lbl = Label.new()
	_item_banner_sub_lbl.name = "ItemObtainedPocketLine"
	_item_banner_sub_lbl.clip_text = true
	_item_banner_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if fnt != null:
		_item_banner_sub_lbl.add_theme_font_override("font", fnt)
	_item_banner_sub_lbl.add_theme_font_size_override("font_size", 5)
	_item_banner_sub_lbl.add_theme_color_override("font_color", Color("#EFE6D2"))
	_item_banner_sub_lbl.add_theme_color_override("font_shadow_color", Color(0.03, 0.03, 0.05, 0.95))
	_item_banner_sub_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_item_banner_sub_lbl.add_theme_constant_override("shadow_offset_y", 1)
	vb.add_child(_item_banner_sub_lbl)


func show_item_obtained(
	item_id: String,
	quantity: int = 1,
	verb: String = "obtained",
	play_sfx: bool = true,
	custom_name: String = ""
) -> Control:
	## Authentic Pokémon-style "SCOUT obtained [Item]!" carved-bronze banner with HD-2D item sprite icon & pocket name.
	var key := item_id.strip_edges().to_lower()
	if key.is_empty():
		return null
	_ensure_item_obtained_nodes()
	# Merge duplicate queued entries for the same item_id so rapid multi-grants stay clean
	for idx in range(_item_banner_queue.size()):
		var q: Dictionary = _item_banner_queue[idx]
		if str(q.get("item_id", "")) == key:
			q["quantity"] = int(q.get("quantity", 1)) + maxi(1, quantity)
			_item_banner_queue[idx] = q
			return _item_banner_panel
	_item_banner_queue.append({
		"item_id": key,
		"quantity": maxi(1, quantity),
		"verb": verb.strip_edges() if not verb.strip_edges().is_empty() else "obtained",
		"play_sfx": play_sfx,
		"custom_name": custom_name.strip_edges(),
	})
	if not _item_banner_showing:
		_show_next_item_obtained()
	return _item_banner_panel


func _show_next_item_obtained() -> void:
	if _item_banner_queue.is_empty():
		_item_banner_showing = false
		return
	_ensure_item_obtained_nodes()
	_item_banner_showing = true
	var req: Dictionary = _item_banner_queue.pop_front() as Dictionary
	var iid: String = str(req.get("item_id", ""))
	var qty: int = maxi(1, int(req.get("quantity", 1)))
	var verb: String = str(req.get("verb", "obtained"))
	var play_sfx: bool = bool(req.get("play_sfx", true))
	var custom_nm: String = str(req.get("custom_name", ""))

	var trainer_nm := GameState.trainer_name.strip_edges().to_upper() if (GameState != null and not GameState.trainer_name.strip_edges().is_empty()) else "SCOUT"
	var disp_name := custom_nm.to_upper()
	if disp_name.is_empty():
		if PokeBallDatabase.is_ball_item(iid):
			disp_name = PokeBallDatabase.get_display_name(iid).to_upper()
		elif GameState != null and GameState.has_method("get_item_display_name"):
			disp_name = str(GameState.get_item_display_name(iid)).to_upper()
		else:
			disp_name = iid.replace("_", " ").to_upper()
	var pocket_nm := GameState.get_item_bag_pocket_name(iid) if (GameState != null and GameState.has_method("get_item_bag_pocket_name")) else "BAG"

	_item_banner_icon.texture = HD2DMenuIcons.get_item_preview_icon(iid, pocket_nm, MesozoicUIStyle.COL_AMBER_GOLD)
	var qty_prefix := ("%dx " % qty) if qty > 1 else ""
	_item_banner_title_lbl.text = "%s %s %s%s!" % [trainer_nm, verb, qty_prefix, disp_name]
	_item_banner_sub_lbl.text = "Put %s in the %s pocket." % [disp_name, pocket_nm]

	if play_sfx and DisplayServer.get_name() != "headless" and AudioManager != null:
		AudioManager.play_jingle("item_get")

	if is_instance_valid(_item_banner_tween):
		_item_banner_tween.kill()
	_item_banner_panel.visible = true
	_item_banner_panel.position = Vector2(44.0, 174.0)
	_item_banner_panel.modulate.a = 0.0
	if is_inside_tree():
		_item_banner_tween = create_tween()
		_item_banner_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_item_banner_tween.set_parallel(true)
		_item_banner_tween.tween_property(_item_banner_panel, "modulate:a", 1.0, 0.14)
		_item_banner_tween.tween_property(_item_banner_panel, "position:y", 166.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_item_banner_tween.chain().tween_interval(2.25)
		_item_banner_tween.chain().tween_property(_item_banner_panel, "modulate:a", 0.0, 0.26)
		_item_banner_tween.chain().tween_callback(func() -> void:
			if is_instance_valid(_item_banner_panel):
				_item_banner_panel.visible = false
			_show_next_item_obtained()
		)


func dismiss_item_obtained_banner() -> void:
	_item_banner_queue.clear()
	_item_banner_showing = false
	if is_instance_valid(_item_banner_tween):
		_item_banner_tween.kill()
	if is_instance_valid(_item_banner_panel):
		_item_banner_panel.visible = false
		_item_banner_panel.modulate.a = 0.0


func dismiss_all() -> void:
	dismiss_zone_banner()
	dismiss_toast()
	dismiss_item_obtained_banner()
	if SideStoryManager != null and SideStoryManager.has_method("dismiss_side_story_banner"):
		SideStoryManager.dismiss_side_story_banner()
	EpochMedalManager.dismiss_active_toast()

class_name PaleodexRadarUI
extends PanelContainer

## Sleek Obsidian & Hammered-Gold Paleodex Radar Preview Pill.
## Floats cleanly above a nearby Shaking Grass patch or a roaming creature being sneaked up on,
## previewing its Species Silhouette, Potential Stars (★-★★★ IVs), Hidden Ability (HA),
## Rare Egg Move, Alpha, and Shiny alerts!

var _silhouette_rect: TextureRect = null
var _header_lbl: Label = null
var _stars_lbl: Label = null
var _tags_lbl: Label = null
var _pixel_font: Font = null
var _active_data: Dictionary = {}
var _bob_t: float = 0.0


func _init(p_font: Font = null) -> void:
	_pixel_font = p_font
	name = "PaleodexRadarUI"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build_ui()


func _build_ui() -> void:
	custom_minimum_size = Vector2(114.0, 32.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.068, 0.078, 0.112, 0.92)
	sb.border_color = Color(0.84, 0.66, 0.30, 0.96)
	sb.anti_aliasing = false
	sb.set_border_width_all(1)
	sb.border_width_left = 2
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 4.0
	sb.content_margin_right = 5.0
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 3.0
	add_theme_stylebox_override("panel", sb)

	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 4)
	add_child(hb)

	# Framed Species Silhouette slot
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(24.0, 24.0)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = Color(0.14, 0.16, 0.22, 0.94)
	fsb.border_color = Color(0.784, 0.608, 0.294, 0.78)
	fsb.anti_aliasing = false
	fsb.set_border_width_all(1)
	fsb.set_corner_radius_all(2)
	fsb.set_content_margin_all(1)
	frame.add_theme_stylebox_override("panel", fsb)
	hb.add_child(frame)

	_silhouette_rect = TextureRect.new()
	_silhouette_rect.name = "RadarSilhouette"
	_silhouette_rect.custom_minimum_size = Vector2(20.0, 20.0)
	_silhouette_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_silhouette_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_silhouette_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_silhouette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Crisp dark silhouette tint so species shape pops cleanly against warm slate backdrop
	_silhouette_rect.modulate = Color(0.05, 0.06, 0.10, 0.96)
	frame.add_child(_silhouette_rect)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 1)
	hb.add_child(vb)

	var top_r := HBoxContainer.new()
	top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_r.add_theme_constant_override("separation", 3)
	vb.add_child(top_r)

	_header_lbl = Label.new()
	_header_lbl.name = "RadarHeaderLabel"
	_header_lbl.text = "RADAR"
	_header_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_lbl(_header_lbl, 5, Color(0.96, 0.92, 0.82))
	top_r.add_child(_header_lbl)

	_stars_lbl = Label.new()
	_stars_lbl.name = "RadarStarsLabel"
	_stars_lbl.text = "★"
	_stars_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_lbl(_stars_lbl, 5, Color(1.0, 0.84, 0.28))
	top_r.add_child(_stars_lbl)

	_tags_lbl = Label.new()
	_tags_lbl.name = "RadarTagsLabel"
	_tags_lbl.text = "SHAKING GRASS"
	_tags_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_lbl(_tags_lbl, 5, Color(0.46, 0.92, 0.78))
	vb.add_child(_tags_lbl)


func _style_lbl(lbl: Label, sz: int, col: Color) -> void:
	if _pixel_font != null:
		lbl.add_theme_font_override("font", _pixel_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.80))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)


func show_radar_preview(data: Dictionary, screen_pos: Vector2) -> void:
	if data.is_empty():
		hide_radar()
		return
	_active_data = data.duplicate(true)
	var sp_id := str(data.get("species_id", "microrapt")).strip_edges().to_lower()
	var stars := clampi(int(data.get("potential_stars", 1)), 1, 3)
	var has_ha := bool(data.get("has_hidden_ability", false))
	var egg_mv := str(data.get("rare_egg_move", "")).strip_edges()
	var is_alpha := bool(data.get("is_alpha", false))
	var is_shiny := bool(data.get("is_shiny", false))
	var src_type := str(data.get("source_type", "shaking_grass"))

	var tex := FusionSpriteBuilder._resolve_base_texture(sp_id)
	if tex == null:
		tex = BW2SpriteAtlas.get_species_texture(sp_id)
	if is_instance_valid(_silhouette_rect):
		_silhouette_rect.texture = tex
		_silhouette_rect.modulate = Color(0.06, 0.08, 0.14, 0.98)

	if is_instance_valid(_header_lbl):
		var hdr := "RADAR • PHENOMENON" if src_type == "shaking_grass" else ("RADAR • APEX" if is_alpha else "RADAR • WILD")
		if is_shiny:
			hdr = "✦ " + hdr
		_header_lbl.text = hdr
		_header_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.30) if is_shiny else (Color(1.0, 0.42, 0.28) if is_alpha else Color(0.96, 0.92, 0.82)))

	if is_instance_valid(_stars_lbl):
		_stars_lbl.text = "★".repeat(stars)

	if is_instance_valid(_tags_lbl):
		var tags: Array[String] = []
		if has_ha:
			tags.append("HIDDEN ABIL")
		if not egg_mv.is_empty():
			tags.append("EGG: %s" % egg_mv.replace("_", " ").to_upper().left(10))
		if tags.is_empty():
			tags.append("POTENTIAL %d/3" % stars)
		_tags_lbl.text = " • ".join(tags)
		_tags_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.34) if (has_ha or not egg_mv.is_empty()) else Color(0.56, 0.90, 0.78))

	visible = true
	var vp_sz := get_viewport_rect().size
	var pill_sz := get_combined_minimum_size()
	var bob := sin(_bob_t * 4.5) * 1.5
	var target_x := clampf(screen_pos.x - pill_sz.x * 0.5, 6.0, maxf(6.0, vp_sz.x - pill_sz.x - 6.0))
	var target_y := clampf(screen_pos.y - pill_sz.y - 10.0 + bob, 6.0, maxf(6.0, vp_sz.y - pill_sz.y - 6.0))
	position = Vector2(target_x, target_y)


func hide_radar() -> void:
	visible = false
	_active_data.clear()


func get_active_preview_data() -> Dictionary:
	return _active_data.duplicate(true)


func _process(delta: float) -> void:
	if visible:
		_bob_t += delta

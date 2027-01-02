class_name SpriteGalleryStrip
extends CanvasLayer

## Gen 5 Paleo-Tech Interactive "Choose Your Sprite" Gallery Strip (res://ui/sprite_gallery_strip.gd).
## Opened via [S] CHANGE SPRITE from CreatureSummaryPopup (per-creature sprite selection) or
## PaleodexPopup (species/fusion default favorite sprite). Cycles live pixel-art previews
## (CanvasItem.TEXTURE_FILTER_NEAREST) with Left/Right arrows, displaying category tags
## (BADASS / REFERENCE / ALT / PROCEDURAL) and artist credits from fusion_manifest.json.

signal sprite_selected(sprite_key: String, option: Dictionary, set_as_default: bool)
signal closed

const CATEGORY_COLORS: Dictionary = {
	"APEX":       Color("#F4A236"),
	"CLASSIC":    Color("#C89B4B"),
	"ALT":        Color("#66C8A8"),
	"PROCEDURAL": Color("#A884E0"),
	# Legacy aliases mapped cleanly
	"BADASS":     Color("#F4A236"),
	"REFERENCE":  Color("#C89B4B"),
}

const CATEGORY_DISPLAY_NAMES: Dictionary = {
	"BADASS":     "APEX",
	"REFERENCE":  "TRIBUTE",
}

@export var pixel_font: Font

var _creature: Dictionary = {}
var _options: Array[Dictionary] = []
var _selected_idx: int = 0
var _default_mode: bool = false # true when launched from Paleodex (sets preferred_species_sprites)
var _title_text: String = "CHOOSE YOUR SPRITE"

var _title_lbl: Label = null
var _counter_lbl: Label = null
var _prev_sprite: TextureRect = null
var _curr_sprite: TextureRect = null
var _next_sprite: TextureRect = null
var _tag_pill: PanelContainer = null
var _tag_lbl: Label = null
var _label_lbl: Label = null
var _artist_lbl: Label = null
var _select_btn: Button = null
var _default_btn: Button = null


# Match a caught individual, even if a signal handler reordered the party.
# The Dex can also cycle through the owned individuals for this exact form.
var _targets: Array[Dictionary] = []
var _dex_preview: Dictionary = {}
var _target_index := -1
var _target_btn: Button
var _caught := false

static func group_key(m: Dictionary) -> String:
	if m.get("is_triple_fused", false):
		return ".".join(m.get("triple_species_ids", []))
	if m.get("is_fused",false):
		return "%s.%s" % [m.get("head_species_id",m.get("head_id","")), m.get("body_species_id",m.get("body_id",""))]
	return str(m.get("species_id",""))

static func apply_individual(mon: Dictionary, key: String, as_default: bool) -> bool:
	for pool in [GameState.party,GameState.storage_box]:
		for i in pool.size():
			if not is_same(pool[i],mon):
				continue
			if as_default:
				GameState.set_preferred_species_sprite(group_key(mon),key,false)
			if is_same(pool,GameState.party):
				GameState.set_party_member_sprite(i,key)
			else:
				GameState.set_box_member_sprite(i,key)
			return true
	return false

static func offer_catch(host: Node, mon: Dictionary) -> SpriteGalleryStrip:
	if mon.is_empty() or mon.get("is_egg",false):
		return null
	var strip := SpriteGalleryStrip.new()
	strip.setup(mon,false,"MAIN SPRITE  /  " + str(mon.get("display_name",mon.species_id)).to_upper())
	if strip._options.size() < 2:
		strip.free()
		return null
	strip._caught = true
	strip.sprite_selected.connect(func(key: String, _opt: Dictionary, as_default: bool):
		apply_individual(mon,key,as_default)
	)
	host.add_child(strip)
	strip.layer = maxi(96,host.layer + 1 if host is CanvasLayer else 96)
	return strip

func include_owned() -> void:
	_dex_preview = _creature
	var ident := group_key(_creature)
	for pool in [GameState.party,GameState.storage_box]:
		for i in pool.size():
			var mon: Dictionary = pool[i]
			if mon.get("is_egg",false) or group_key(mon) != ident:
				continue
			var slot := "PARTY %d" % (i+1) if is_same(pool,GameState.party) else "BOX %d · %d" % [int(mon.get("pc_box",0))+1,int(mon.get("pc_slot",i))+1]
			_targets.append({"mon":mon, "label":slot + "  /  " + str(mon.get("display_name",ident)).to_upper()})

func step_target(delta: int) -> void:
	if _targets.is_empty():
		return
	_target_index = posmod(_target_index+1+delta,_targets.size()+1)-1
	_default_mode = _target_index == -1
	_creature = _dex_preview if _default_mode else _targets[_target_index].mon.duplicate(true)
	_options = FusionSpriteBuilder.get_available_sprites(_creature)
	_selected_idx = FusionSpriteBuilder.option_index(_creature,_options)
	_title_lbl.text = _title_text if _default_mode else "INDIVIDUAL SPRITE"
	_target_btn.text = "SPECIES  [TAB]" if _default_mode else _targets[_target_index].label.left(24) + "  [TAB]"
	_select_btn.text = "SET DEFAULT SPRITE" if _default_mode else "USE SPRITE [ENTER]"
	_refresh_strip()


func setup(
	creature: Dictionary,
	default_mode: bool = false,
	p_title: String = "",
	p_font: Font = null
) -> void:
	_creature = creature.duplicate(true)
	_default_mode = default_mode
	if not p_title.is_empty():
		_title_text = p_title
	if p_font != null:
		pixel_font = p_font

	_options = FusionSpriteBuilder.get_available_sprites(_creature)
	_selected_idx = FusionSpriteBuilder.option_index(_creature, _options)


func _ready() -> void:
	layer = 94
	EpochMedalManager.dismiss_active_toast()
	process_mode = Node.PROCESS_MODE_ALWAYS
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	MesozoicUIStyle.push_modal_overlay(self)
	if _options.is_empty():
		_options = FusionSpriteBuilder.get_available_sprites(_creature)
	_build_ui()
	_refresh_strip()


func _input(event: InputEvent) -> void:
	if not visible or is_queued_for_deletion():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB and not _targets.is_empty():
		get_viewport().set_input_as_handled()
		step_target(-1 if event.shift_pressed else 1)
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_strip()
		return
	if event.is_action_pressed("ui_left"):
		get_viewport().set_input_as_handled()
		step_selection(-1)
		return
	if event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		step_selection(1)
		return
	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		confirm_selection(_default_mode)
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_D:
			get_viewport().set_input_as_handled()
			confirm_selection(true)


func get_options() -> Array[Dictionary]:
	return _options.duplicate(true)


func get_selected_index() -> int:
	return _selected_idx


func get_selected_option() -> Dictionary:
	if _options.is_empty():
		return {}
	return _options[clampi(_selected_idx, 0, _options.size() - 1)].duplicate(true)


func step_selection(delta: int) -> Dictionary:
	if _options.is_empty():
		return {}
	_selected_idx = posmod(_selected_idx + delta, _options.size())
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.03, -3.0)
	_refresh_strip()
	return get_selected_option()


func select_by_key(sprite_key: String) -> bool:
	var needle := sprite_key.strip_edges().to_lower()
	for i in range(_options.size()):
		if str(_options[i].get("key", "")) == needle:
			_selected_idx = i
			_refresh_strip()
			return true
	return false


func confirm_selection(set_as_default: bool = false) -> Dictionary:
	var opt := get_selected_option()
	if opt.is_empty():
		close_strip()
		return {}
	var key := str(opt.get("key", ""))
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -1.0)
	if _target_index >= 0:
		apply_individual(_targets[_target_index].mon,key,false)
	else:
		sprite_selected.emit(key, opt, set_as_default or _default_mode)
	close_strip()
	return opt


func close_strip() -> void:
	if is_queued_for_deletion():
		return
	queue_free()
	closed.emit()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.72)
	root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "SpriteGalleryPanel"
	panel.custom_minimum_size = Vector2(336.0, 152.0)
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(9, 7, true))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	panel.add_child(vbox)

	# Header
	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)

	_title_lbl = Label.new()
	_title_lbl.text = _title_text
	_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(_title_lbl, 8, Color("#F4A236"))
	hdr.add_child(_title_lbl)
	if not _targets.is_empty():
		_target_btn = _make_btn("SPECIES  [TAB]", Color("#221E1A"), Color("#8C6239"))
		_target_btn.pressed.connect(step_target.bind(1))
		hdr.add_child(_target_btn)

	_counter_lbl = Label.new()
	_style_label(_counter_lbl, 7, Color("#E5D6B8"))
	hdr.add_child(_counter_lbl)

	# 3-Slot Gallery Strip: [<] [Prev] [ACTIVE CENTER] [Next] [>]
	var strip := HBoxContainer.new()
	strip.alignment = BoxContainer.ALIGNMENT_CENTER
	strip.add_theme_constant_override("separation", 6)
	vbox.add_child(strip)

	var left_btn := _make_btn("<", Color("#1D1E24"), Color("#8C6239"))
	left_btn.custom_minimum_size = Vector2(22.0, 56.0)
	left_btn.pressed.connect(func() -> void: step_selection(-1))
	strip.add_child(left_btn)

	_prev_sprite = _make_preview_slot(strip, Vector2(44.0, 44.0), Color("#6E5030"), 1, 0.55)
	_curr_sprite = _make_preview_slot(strip, Vector2(66.0, 66.0), Color("#F4A236"), 2, 1.0)
	_next_sprite = _make_preview_slot(strip, Vector2(44.0, 44.0), Color("#6E5030"), 1, 0.55)

	for slot: TextureRect in [_prev_sprite, _next_sprite]:
		slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		slot.gui_input.connect(_thumbnail_input.bind(slot))
	var right_btn := _make_btn(">", Color("#1D1E24"), Color("#8C6239"))
	right_btn.custom_minimum_size = Vector2(22.0, 56.0)
	right_btn.pressed.connect(func() -> void: step_selection(1))
	strip.add_child(right_btn)

	# Metadata Row: Category Pill + Sprite Label + Artist Credit
	var meta_row := HBoxContainer.new()
	meta_row.alignment = BoxContainer.ALIGNMENT_CENTER
	meta_row.add_theme_constant_override("separation", 6)
	vbox.add_child(meta_row)

	_tag_pill = PanelContainer.new()
	_tag_lbl = Label.new()
	_style_label(_tag_lbl, 6, Color.WHITE)
	_tag_pill.add_child(_tag_lbl)
	meta_row.add_child(_tag_pill)

	_label_lbl = Label.new()
	_label_lbl.custom_minimum_size.x = 126
	_label_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_label(_label_lbl, 7, Color("#F5EFE6"))
	meta_row.add_child(_label_lbl)

	_artist_lbl = Label.new()
	_artist_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_artist_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_artist_lbl, 6, Color("#C4B295"))
	vbox.add_child(_artist_lbl)

	# Action Buttons
	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 5)
	vbox.add_child(act_row)

	_select_btn = _make_btn("SET DEFAULT SPRITE" if _default_mode else "USE SPRITE [ENTER]", Color("#2E2314"), Color("#F4A236"))
	_select_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_select_btn.pressed.connect(func() -> void: confirm_selection(_default_mode))
	act_row.add_child(_select_btn)

	if not _default_mode:
		_default_btn = _make_btn("SET DEFAULT [D]", Color("#221E1A"), Color("#8C6239"))
		_default_btn.pressed.connect(func() -> void: confirm_selection(true))
		act_row.add_child(_default_btn)

	var cancel_btn := _make_btn("KEEP" if _caught else "CANCEL", Color("#361B1D"), Color("#A84E4E"))
	cancel_btn.pressed.connect(close_strip)
	act_row.add_child(cancel_btn)


func _make_preview_slot(parent: Control, min_sz: Vector2, border: Color, _bw: int, alpha: float) -> TextureRect:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = min_sz
	frame.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(3, 3, border))
	frame.modulate.a = alpha
	parent.add_child(frame)

	var tr := TextureRect.new()
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_child(tr)
	return tr


func _thumbnail_input(event: InputEvent, slot: TextureRect) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		slot.accept_event()
		step_selection(-1 if slot == _prev_sprite else 1)


func _refresh_strip() -> void:
	if _options.is_empty() or _curr_sprite == null:
		return

	var count := _options.size()
	_selected_idx = clampi(_selected_idx, 0, count - 1)
	var opt: Dictionary = _options[_selected_idx]
	_counter_lbl.text = "%d / %d" % [_selected_idx + 1, count]

	FusionSpriteBuilder.apply_sprite_option(_curr_sprite, _creature, opt)

	if count > 1:
		var prev_opt: Dictionary = _options[posmod(_selected_idx - 1, count)]
		var next_opt: Dictionary = _options[posmod(_selected_idx + 1, count)]
		# With two options, show each once and keep the selected one in gold.
		_prev_sprite.get_parent().visible = count > 2
		if count == 2:
			_next_sprite.get_parent().custom_minimum_size = Vector2(70, 70)
			_curr_sprite.get_parent().custom_minimum_size = Vector2(80, 80)
			_next_sprite.get_parent().modulate.a = 0.76
		_next_sprite.get_parent().visible = true
		if count > 2:
			FusionSpriteBuilder.apply_sprite_option(_prev_sprite, _creature, prev_opt)
		FusionSpriteBuilder.apply_sprite_option(_next_sprite, _creature, next_opt)
	else:
		_prev_sprite.get_parent().visible = false
		_next_sprite.get_parent().visible = false

	var raw_cat := str(opt.get("category", "APEX")).to_upper()
	var cat := str(CATEGORY_DISPLAY_NAMES.get(raw_cat, raw_cat))
	var cat_col: Color = CATEGORY_COLORS.get(cat, Color("#F4A236")) as Color
	_tag_pill.add_theme_stylebox_override("panel", _make_style(cat_col.darkened(0.68), cat_col, 1, 2))
	_tag_lbl.text = " %s " % cat
	_tag_lbl.add_theme_color_override("font_color", cat_col.lightened(0.26))
	_label_lbl.text = str(opt.get("label", opt.get("key", ""))).to_upper()

	var artist := str(opt.get("artist", "")).strip_edges()
	_artist_lbl.text = "Art · %s" % artist if not artist.is_empty() else "Left / Right to browse     Enter to select"
	_artist_lbl.tooltip_text = artist
	_label_lbl.tooltip_text = str(opt.get("label",""))


func _make_btn(text: String, bg: Color, border: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 6)
	btn.add_theme_stylebox_override("normal", _make_style(bg, border.darkened(0.24), 1, 3))
	btn.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.16), border, 1, 3))
	btn.add_theme_stylebox_override("focus", _make_style(bg.lightened(0.18), border, 2, 3))
	btn.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	return btn


func _make_style(bg: Color, border: Color, bw: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(bw)
	sb.set_content_margin_all(pad)
	return sb


func _style_label(lbl: Label, size: int, color: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)

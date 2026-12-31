class_name RestBedDialog
extends CanvasLayer

## Unified HD-2D Bronze-and-Navy Bed Rest Dialog (res://ui/rest_bed_dialog.tscn).
## - Dark navy-blue panel with ornate gold-and-bronze pixel 9-patch border.
## - Header: `Rest in bed? (10:00 - DAY)` (live TimeOfDayManager clock & phase).
## - Options:
##     [ Rest until Morning (08:00) ]  (Default active, glowing gold outline)
##     [ Rest until Night (20:30) ]    (Muted gold border)
##     [ Cancel ]                      (Coral-red outline)
## - Bottom bar: `[WASD] Move · [E] Interact · [STAIRS ->] 1F · [ESC] Menu`

signal morning_selected
signal night_selected
signal cancelled

const SCENE_PATH: String = "res://ui/rest_bed_dialog.tscn"
const PANEL_TEX_PATH: String = "res://assets/ui/frames/rest_dialog_bronze_navy_9p.png"
const BTN_ACTIVE_TEX_PATH: String = "res://assets/ui/frames/rest_btn_gold_active_9p.png"
const BTN_MUTED_TEX_PATH: String = "res://assets/ui/frames/rest_btn_gold_muted_9p.png"
const BTN_CORAL_TEX_PATH: String = "res://assets/ui/frames/rest_btn_coral_cancel_9p.png"

@export var pixel_font: Font
@export var bottom_hint_text: String = "[WASD] Move · [E] Interact · [STAIRS ->] 1F · [ESC] Menu"

@onready var scrim: ColorRect = get_node_or_null("Root/Scrim") as ColorRect
@onready var dialog_panel: PanelContainer = get_node_or_null("Root/CenterWrap/DialogPanel") as PanelContainer
@onready var header_label: Label = get_node_or_null("Root/CenterWrap/DialogPanel/VBox/HeaderLabel") as Label
@onready var morning_btn: Button = get_node_or_null("Root/CenterWrap/DialogPanel/VBox/MorningButton") as Button
@onready var night_btn: Button = get_node_or_null("Root/CenterWrap/DialogPanel/VBox/NightButton") as Button
@onready var cancel_btn: Button = get_node_or_null("Root/CenterWrap/DialogPanel/VBox/CancelButton") as Button
@onready var bottom_bar_panel: PanelContainer = get_node_or_null("Root/BottomBarWrap/BottomBarPanel") as PanelContainer
@onready var bottom_bar_label: Label = get_node_or_null("Root/BottomBarWrap/BottomBarPanel/BottomBarLabel") as Label

var _style_active_gold: StyleBox = null
var _style_muted_gold: StyleBox = null
var _style_coral_normal: StyleBox = null
var _style_coral_focus: StyleBox = null


var rest_prompt := "Rest in bed?"


func _ready() -> void:
	layer = 84
	if MesozoicUIStyle != null:
		MesozoicUIStyle.register_active_dialogue(self)
	_apply_hd2d_bronze_navy_styling()
	refresh_header_clock()
	_wire_signals_and_focus()


func _exit_tree() -> void:
	if MesozoicUIStyle != null:
		MesozoicUIStyle.unregister_active_dialogue(self)


func refresh_header_clock(override_clock: String = "", override_phase: String = "") -> void:
	var clock_str := override_clock
	var phase_str := override_phase
	if clock_str.is_empty():
		clock_str = TimeOfDayManager.get_formatted_clock() if TimeOfDayManager != null else "10:00"
	if phase_str.is_empty():
		phase_str = TimeOfDayManager.get_phase_display_label() if TimeOfDayManager != null else "DAY"
	if is_instance_valid(header_label):
		header_label.text = "%s (%s - %s)" % [rest_prompt, clock_str, phase_str.to_upper()]
	if is_instance_valid(bottom_bar_label):
		bottom_bar_label.text = bottom_hint_text


func _apply_hd2d_bronze_navy_styling() -> void:
	var fnt := pixel_font if pixel_font != null else (MesozoicUIStyle.get_pixel_font() if MesozoicUIStyle != null else null)

	if is_instance_valid(dialog_panel):
		dialog_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		dialog_panel.add_theme_stylebox_override("panel", _make_9patch_style(PANEL_TEX_PATH, 12, 14, 10, Color("#101A33"), Color("#D6A24C")))

	if is_instance_valid(header_label):
		header_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if fnt != null:
			header_label.add_theme_font_override("font", fnt)
		header_label.add_theme_font_size_override("font_size", 8)
		header_label.add_theme_color_override("font_color", Color("#FFF3D0"))
		header_label.add_theme_color_override("font_shadow_color", Color("#080C18"))
		header_label.add_theme_constant_override("shadow_offset_x", 1)
		header_label.add_theme_constant_override("shadow_offset_y", 1)

	_style_active_gold = _make_9patch_style(BTN_ACTIVE_TEX_PATH, 6, 10, 4, Color("#1E2C4E"), Color("#FFE272"))
	_style_muted_gold = _make_9patch_style(BTN_MUTED_TEX_PATH, 6, 10, 4, Color("#131D36"), Color("#9E7D3F"))
	_style_coral_normal = _make_9patch_style(BTN_CORAL_TEX_PATH, 6, 10, 4, Color("#2A1824"), Color("#E86A5E"))
	_style_coral_focus = _make_9patch_style(BTN_CORAL_TEX_PATH, 6, 10, 4, Color("#3B1E2E"), Color("#FF8C7E"))
	if _style_coral_focus is StyleBoxTexture:
		(_style_coral_focus as StyleBoxTexture).modulate_color = Color(1.16, 1.10, 1.08, 1.0)

	# Morning: Default active with glowing gold outline
	_style_option_btn(morning_btn, fnt, "[ Rest until Morning (08:00) ]", Color("#FFF6D4"), _style_active_gold, _style_active_gold)
	# Night: Muted gold border (lights to glowing gold when hovered/focused)
	_style_option_btn(night_btn, fnt, "[ Rest until Night (20:30) ]", Color("#E6DCB8"), _style_muted_gold, _style_active_gold)
	# Cancel: Coral-red outline button
	_style_option_btn(cancel_btn, fnt, "[ Cancel ]", Color("#FFD6D0"), _style_coral_normal, _style_coral_focus)

	if is_instance_valid(bottom_bar_panel):
		bottom_bar_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var bsb := StyleBoxFlat.new()
		bsb.bg_color = Color(0.06, 0.09, 0.16, 0.94)
		bsb.border_color = Color("#9E6E35")
		bsb.anti_aliasing = false
		bsb.border_width_top = 1
		bsb.border_width_bottom = 1
		bsb.border_width_left = 1
		bsb.border_width_right = 1
		bsb.content_margin_left = 8.0
		bsb.content_margin_right = 8.0
		bsb.content_margin_top = 3.0
		bsb.content_margin_bottom = 3.0
		bottom_bar_panel.add_theme_stylebox_override("panel", bsb)

	if is_instance_valid(bottom_bar_label):
		bottom_bar_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if fnt != null:
			bottom_bar_label.add_theme_font_override("font", fnt)
		bottom_bar_label.add_theme_font_size_override("font_size", 7)
		bottom_bar_label.add_theme_color_override("font_color", Color("#F2E6C8"))


func _style_option_btn(btn: Button, fnt: Font, txt: String, text_col: Color, normal_sb: StyleBox, focus_sb: StyleBox) -> void:
	if not is_instance_valid(btn):
		return
	btn.text = txt
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.focus_mode = Control.FOCUS_ALL
	if fnt != null:
		btn.add_theme_font_override("font", fnt)
	btn.add_theme_font_size_override("font_size", 7)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
	btn.add_theme_color_override("font_focus_color", Color("#FFFFFF"))
	btn.add_theme_color_override("font_pressed_color", Color("#FFE894"))
	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", focus_sb)
	btn.add_theme_stylebox_override("focus", focus_sb)
	btn.add_theme_stylebox_override("pressed", focus_sb)


func _wire_signals_and_focus() -> void:
	if is_instance_valid(morning_btn):
		morning_btn.pressed.connect(func() -> void: morning_selected.emit())
		morning_btn.focus_entered.connect(_on_option_focus_changed)
	if is_instance_valid(night_btn):
		night_btn.pressed.connect(func() -> void: night_selected.emit())
		night_btn.focus_entered.connect(_on_option_focus_changed)
	if is_instance_valid(cancel_btn):
		cancel_btn.pressed.connect(func() -> void: cancelled.emit())
		cancel_btn.focus_entered.connect(_on_option_focus_changed)

	var btns: Array[Button] = []
	for b in [morning_btn, night_btn, cancel_btn]:
		if is_instance_valid(b):
			btns.append(b)
	if not btns.is_empty():
		UIFocusHelper.ensure_focus_mode_all(btns)
		UIFocusHelper.wire_vertical_list(btns, true)
		UIFocusHelper.focus_first_valid(btns, 0)


func _on_option_focus_changed() -> void:
	# Keep glowing gold border exclusively on the active/focused option (Morning defaults glowing gold)
	if is_instance_valid(morning_btn) and _style_active_gold != null and _style_muted_gold != null:
		var m_active := morning_btn.has_focus() or (not night_btn.has_focus() and not cancel_btn.has_focus())
		morning_btn.add_theme_stylebox_override("normal", _style_active_gold if m_active else _style_muted_gold)
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.0, -6.0)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancelled.emit()


static func _make_9patch_style(
	tex_path: String,
	patch_margin: int,
	pad_x: int,
	pad_y: int,
	fallback_bg: Color,
	fallback_border: Color
) -> StyleBox:
	if ResourceLoader.exists(tex_path):
		var tex := load(tex_path) as Texture2D
		if tex != null:
			var sbt := StyleBoxTexture.new()
			sbt.texture = tex
			sbt.texture_margin_left = float(patch_margin)
			sbt.texture_margin_right = float(patch_margin)
			sbt.texture_margin_top = float(patch_margin)
			sbt.texture_margin_bottom = float(patch_margin)
			sbt.content_margin_left = float(pad_x)
			sbt.content_margin_right = float(pad_x)
			sbt.content_margin_top = float(pad_y)
			sbt.content_margin_bottom = float(pad_y)
			sbt.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
			sbt.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
			return sbt
	var sb := StyleBoxFlat.new()
	sb.bg_color = fallback_bg
	sb.border_color = fallback_border
	sb.anti_aliasing = false
	sb.set_border_width_all(2)
	sb.content_margin_left = float(pad_x)
	sb.content_margin_right = float(pad_x)
	sb.content_margin_top = float(pad_y)
	sb.content_margin_bottom = float(pad_y)
	return sb


static func instantiate_in(host: Node, font_override: Font = null) -> RestBedDialog:
	var inst: RestBedDialog = null
	if ResourceLoader.exists(SCENE_PATH):
		var ps := load(SCENE_PATH) as PackedScene
		if ps != null:
			inst = ps.instantiate() as RestBedDialog
	if inst == null:
		inst = RestBedDialog.new()
	if font_override != null:
		inst.pixel_font = font_override
	if host != null:
		host.add_child(inst)
	return inst

class_name BattleManualPopup
extends CanvasLayer

## Permanent Gen 5 (Black 2 & White 2) Paleo-Tech Tactical Field Guide.
## Accessible anytime from OverworldPauseMenu, TitleScreen (HOW TO PLAY), and
## Professor von Valencius's Lab Info Terminal.
## 5 scannable tabs with live animated procedural _draw() tactical diagrams and
## full keyboard/gamepad (ui_left/ui_right, ui_cancel) + mouse navigation.

signal tab_changed(tab_index: int)
signal closed

const PAGES: Array[Dictionary] = [
	{
		"short": "1. ARENA",
		"title": "REAL-TIME ARENA BASICS",
		"accent": Color("#F4A236"),
		"diagram": "arena",
		"bullets": [
			"• REAL-TIME & CLASSIC MODES: Switch anytime in Trainer Settings between fast cooldown Real-Time combat and authentic Classic Turn-Based battles (PP, Speed order, Priority).",
			"• CONTROLS: Auto-Battle AI runs live, or steer manually (WASD/Arrows). Fire moves with keys 1-4; swap bench allies anytime.",
			"• RANGE & POSITIONING: Stay inside a move's range ring to trigger strikes cleanly while dodging telegraphed bursts.",
		],
	},
	{
		"short": "2. SHIELD",
		"title": "PROTECT, SCREENS & SUBSTITUTES",
		"accent": Color("#66C8A8"),
		"diagram": "guard",
		"bullets": [
			"• PROTECT / DETECT / SPIKY SHIELD / ENDURE: Cast real defensive moves to block attacks or endure lethal blows. Consecutive uses decay: 100% -> 33% -> 11%.",
			"• REFLECT & LIGHT SCREEN: Defensive screens cut incoming damage and can trigger shielding abilities like Amber Conduit.",
			"• SUBSTITUTE DECOY: Spends 25% Max HP to deploy a physical decoy in front of you; Sound & Multi-Hit moves counterplay decoys!",
		],
	},
	{
		"short": "3. SWITCH",
		"title": "SWITCHING, PIVOTS & TRAPPING",
		"accent": Color("#E8A442"),
		"diagram": "switch",
		"bullets": [
			"• BENCH SWAPS & PIVOTS: Swap healthy allies mid-fight. U-turn / Volt Switch deal damage then pivot out safely.",
			"• BATON PASS: Passes active stat stages, Focus Energy (+2 Crit), and any surviving Substitute Decoy HP to your incoming ally.",
			"• TRAPPING & PERISH: Mean Look, Arena Trap & Shadow Tag lock swaps (TRAPPED pill; Ghosts & Shed Shell escape). Switch before PERISH hits 0!",
		],
	},
	{
		"short": "4. STATUS",
		"title": "STATUS, DISRUPTION & FIELD CONTROL",
		"accent": Color("#B87CE0"),
		"diagram": "status",
		"bullets": [
			"• STATUS BADGES: BRN (-ATK + DoT), PSN/TOX (DoT), PAR (Slow/Stun), SLP, FRZ. TAUNT locks all Status moves; HAZE resets all stat stages.",
			"• WEATHER & TERRAIN: Sun, Rain & Sandstorm shift elemental damage & speed; Terrains buff grounded creatures.",
			"• HAZARDS & RELICS: Stealth Rock & Spikes punish switch-ins (blocked by Heavy-Duty Boots; cleared by Rapid Spin / Defog).",
		],
	},
	{
		"short": "5. GROWTH",
		"title": "PROGRESSION & PRIMAL AWAKENING",
		"accent": Color("#62C87E"),
		"diagram": "growth",
		"bullets": [
			"• EV TRAINING: Use Vitamins (+10 EV, max 252/stat, 510 total) and EV-Reducing Berries (-10 EV) to optimize spreads.",
			"• MOVE REMINDER: Restore any previously learned move anytime from the Party Summary tab or Specialist Workshop terminal.",
			"• AMBERBOX & PRIMAL POWER: AmberBox preserves EVs, Relics, Moves & Shiny status. Conquer 8 Warden Trials to raise Level Caps & awaken Primal forms!",
		],
	},
]

@export var initial_tab: int = 0
@export var pixel_font: Font

var _active_tab: int = 0
var _main_panel: PanelContainer = null
var _tab_buttons: Array[Button] = []
var _page_title_lbl: Label = null
var _body_box: VBoxContainer = null
var _diagram_view: _TacticalDiagramView = null
var _page_footer_lbl: Label = null
var _close_btn: Button = null


func _init(start_tab: int = 0, font: Font = null) -> void:
	initial_tab = clampi(start_tab, 0, PAGES.size() - 1)
	pixel_font = font
	layer = 91
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	MesozoicUIStyle.push_modal_overlay(self)
	_active_tab = clampi(initial_tab, 0, PAGES.size() - 1)
	_build_ui()
	select_tab(_active_tab, false)
	if is_instance_valid(_close_btn):
		_close_btn.grab_focus()


func get_active_tab() -> int:
	return _active_tab


func get_tab_count() -> int:
	return PAGES.size()


func cycle_tab(delta_idx: int) -> void:
	select_tab(posmod(_active_tab + delta_idx, PAGES.size()), true)


func select_tab(tab_index: int, play_sfx: bool = true) -> void:
	_active_tab = clampi(tab_index, 0, PAGES.size() - 1)
	var page: Dictionary = PAGES[_active_tab]
	var accent: Color = page["accent"] as Color

	if is_instance_valid(_main_panel):
		_main_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(10, 8, true))
	if is_instance_valid(_page_title_lbl):
		_page_title_lbl.text = str(page["title"])
		_page_title_lbl.add_theme_color_override("font_color", accent.lightened(0.18))
	if is_instance_valid(_page_footer_lbl):
		_page_footer_lbl.text = "PAGE %d / %d   |   [◀ / ▶] SWITCH TAB   |   [ESC] CLOSE" % [_active_tab + 1, PAGES.size()]

	for i in range(_tab_buttons.size()):
		var btn: Button = _tab_buttons[i]
		var is_sel := (i == _active_tab)
		MesozoicUIStyle.style_bronze_button(btn, pixel_font, 6, is_sel)

	if is_instance_valid(_body_box):
		for child in _body_box.get_children():
			child.queue_free()
		var bullets: Array = page["bullets"] as Array
		for raw_line in bullets:
			var card := PanelContainer.new()
			card.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(6, 4, Color("#8C6239")))
			_body_box.add_child(card)
			var lbl := Label.new()
			lbl.text = str(raw_line)
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_style_label(lbl, 6, Color("#EFE8DA"))
			card.add_child(lbl)

	if is_instance_valid(_diagram_view):
		_diagram_view.set_diagram(str(page["diagram"]), accent)

	if play_sfx:
		BattleSFX.play_cue("confirm", self)
	tab_changed.emit(_active_tab)


func close() -> void:
	BattleSFX.play_cue("cancel", self)
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left"):
		get_viewport().set_input_as_handled()
		cycle_tab(-1)
	elif event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		cycle_tab(1)
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _build_ui() -> void:
	var root := Control.new()
	root.name = "ManualRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	var dim := ColorRect.new()
	dim.name = "BackdropDim"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.80)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	root.add_child(margin)

	_main_panel = PanelContainer.new()
	_main_panel.name = "FieldGuidePanel"
	_main_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(_main_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	_main_panel.add_child(vbox)

	# Header Row
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	vbox.add_child(header)

	var guide_tag := Label.new()
	guide_tag.text = "TACTICAL FIELD GUIDE"
	guide_tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(guide_tag, 9, Color(1.0, 0.88, 0.38))
	header.add_child(guide_tag)

	_close_btn = _make_button("CLOSE [ESC]")
	_close_btn.custom_minimum_size = Vector2(72.0, 16.0)
	MesozoicUIStyle.style_bronze_button(_close_btn, pixel_font, 6, false, true)
	_close_btn.pressed.connect(close)
	header.add_child(_close_btn)

	# 5 Tab Pills Row
	var tabs_row := HBoxContainer.new()
	tabs_row.name = "TabPillsRow"
	tabs_row.add_theme_constant_override("separation", 3)
	vbox.add_child(tabs_row)

	_tab_buttons.clear()
	for i in range(PAGES.size()):
		var tab_btn := _make_button(str(PAGES[i]["short"]))
		tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab_btn.custom_minimum_size = Vector2(0.0, 16.0)
		tab_btn.pressed.connect(select_tab.bind(i, true))
		tabs_row.add_child(tab_btn)
		_tab_buttons.append(tab_btn)

	# Active Page Subtitle
	_page_title_lbl = Label.new()
	_page_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_page_title_lbl, 8, Color(0.32, 0.94, 1.0))
	vbox.add_child(_page_title_lbl)

	# Main Split: Left Animated Procedural Diagram + Right Scannable Tactical Cards
	var body_hbox := HBoxContainer.new()
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 6)
	vbox.add_child(body_hbox)

	var diag_panel := PanelContainer.new()
	diag_panel.custom_minimum_size = Vector2(114.0, 0.0)
	diag_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	diag_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(4, 4, Color("#8C6239")))
	body_hbox.add_child(diag_panel)

	_diagram_view = _TacticalDiagramView.new()
	_diagram_view.name = "TacticalDiagramView"
	_diagram_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_diagram_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	diag_panel.add_child(_diagram_view)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(scroll)
	body_hbox.add_child(scroll)

	var body_pad := MarginContainer.new()
	body_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_pad.add_theme_constant_override("margin_right", 4)
	scroll.add_child(body_pad)

	_body_box = VBoxContainer.new()
	_body_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_box.add_theme_constant_override("separation", 3)
	body_pad.add_child(_body_box)

	# Footer Hint Bar
	_page_footer_lbl = Label.new()
	_page_footer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_page_footer_lbl, 6, Color("#C4B295"))
	vbox.add_child(_page_footer_lbl)


func _make_button(text: String) -> Button:
	var btn := Button.new()
	btn.text = text
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 6)
	btn.add_theme_stylebox_override("normal", _make_style(Color("#1B1C22"), Color("#8C6239"), 1, 2))
	btn.add_theme_stylebox_override("hover", _make_style(Color("#2D251A"), Color("#F4A236"), 1, 2))
	btn.add_theme_stylebox_override("focus", _make_style(Color("#322719"), Color("#F4A236"), 1, 2))
	btn.add_theme_color_override("font_color", Color("#F5EFE6"))
	return btn


func _make_style(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.anti_aliasing = false
	s.set_border_width_all(border_w)
	s.set_content_margin_all(pad)
	return s


func _style_label(lbl: Label, size: int, color: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)


# ==============================================================================
# Live Animated Procedural Mini-Diagrams for All 5 Guide Tabs
# ==============================================================================

class _TacticalDiagramView extends Control:
	var _kind: String = "arena"
	var _accent: Color = Color("#F4A236")
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_diagram(kind: String, accent: Color) -> void:
		_kind = kind
		_accent = accent
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var center := Vector2(w * 0.5, h * 0.44)
		var pulse := 0.65 + 0.35 * sin(_t * 4.0)
		var amber := Color(1.0, 0.74, 0.22)

		# Subtle tactical grid backdrop
		for gx in range(8, int(w), 16):
			draw_line(Vector2(float(gx), 2.0), Vector2(float(gx), h - 2.0), Color(_accent.r, _accent.g, _accent.b, 0.08), 1.0)
		for gy in range(8, int(h), 16):
			draw_line(Vector2(2.0, float(gy)), Vector2(w - 2.0, float(gy)), Color(_accent.r, _accent.g, _accent.b, 0.08), 1.0)

		match _kind:
			"arena":
				# Range rings + active battler + foe + 4 live filling cooldown bars
				var p_pos := Vector2(w * 0.34, h * 0.36)
				var e_pos := Vector2(w * 0.74, h * 0.28)
				draw_arc(p_pos, 26.0, 0.0, TAU, 28, Color(_accent.r, _accent.g, _accent.b, 0.45 * pulse), 1.2)
				draw_arc(p_pos, 15.0, _t * 1.6, _t * 1.6 + PI * 1.4, 20, amber, 1.2)
				draw_circle(p_pos, 6.0, _accent)
				draw_circle(e_pos, 6.0, Color(1.0, 0.38, 0.32))
				# Animated projectile bolt traveling between battlers
				var bolt_t := fmod(_t * 1.2, 1.0)
				draw_circle(p_pos.lerp(e_pos, bolt_t), 2.5, amber)
				# 4 Move Cooldown Bars at bottom
				for i in range(4):
					var bx := 8.0
					var by := h - 42.0 + float(i) * 9.0
					var bw := w - 16.0
					var fill_ratio := fmod(_t * (0.45 + float(i) * 0.14) + float(i) * 0.25, 1.0)
					draw_rect(Rect2(bx, by, bw, 5.0), Color(0.14, 0.17, 0.24))
					var bar_col := Color(0.42, 0.96, 0.64) if fill_ratio > 0.85 else _accent
					draw_rect(Rect2(bx, by, bw * fill_ratio, 5.0), bar_col)
			"guard":
				# Protect shield ring + Substitute decoy + expanding soundwave bypassing decoy
				var caster := Vector2(w * 0.30, h * 0.44)
				var decoy := Vector2(w * 0.56, h * 0.44)
				var foe := Vector2(w * 0.84, h * 0.44)
				# Cyan Protect shield halo around caster
				draw_circle(caster, 14.0, Color(0.28, 0.92, 0.98, 0.18 * pulse))
				draw_arc(caster, 14.0, 0.0, TAU, 24, Color(0.45, 0.98, 1.0, 0.88), 1.8)
				draw_circle(caster, 5.5, _accent)
				# Green Substitute decoy doll between caster & foe
				draw_circle(decoy, 6.5, Color(0.46, 0.84, 0.54))
				draw_rect(Rect2(decoy.x - 8.0, decoy.y - 12.0, 16.0, 2.5), Color(0.46, 0.92, 0.56))
				# Foe emitting expanding Soundwave ring passing through decoy
				draw_circle(foe, 5.5, Color(1.0, 0.40, 0.34))
				var sw_t := fmod(_t * 0.95, 1.0)
				var sw_r := lerpf(6.0, 62.0, sw_t)
				draw_arc(foe, sw_r, PI * 0.65, PI * 1.35, 20, Color(1.0, 0.80, 0.28, 1.0 - sw_t), 2.0)
				# Decay ladder indicator (100% -> 33% -> 11%)
				var pcts: Array[float] = [1.0, 0.33, 0.11]
				for i in range(3):
					var rx := 10.0 + float(i) * 30.0
					var ry := h - 18.0
					draw_rect(Rect2(rx, ry, 24.0, 6.0), Color(0.14, 0.17, 0.24))
					draw_rect(Rect2(rx, ry, 24.0 * pcts[i], 6.0), Color(0.35, 0.94, 0.96))
			"switch":
				# Baton Pass arc transferring boost orb + Perish countdown ring
				var out_pos := Vector2(w * 0.28, h * 0.38)
				var in_pos := Vector2(w * 0.72, h * 0.38)
				draw_circle(out_pos, 7.0, Color(0.42, 0.84, 1.0))
				draw_circle(in_pos, 7.0, amber)
				var pass_t := fmod(_t * 0.9, 1.0)
				var mid := out_pos.lerp(in_pos, pass_t)
				mid.y -= sin(pass_t * PI) * 20.0
				draw_circle(mid, 3.5, Color(0.45, 0.98, 1.0))
				draw_arc(Vector2(w * 0.5, h * 0.72), 15.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - fmod(_t * 0.33, 1.0)), 24, Color(0.92, 0.42, 1.0), 2.2)
				draw_circle(Vector2(w * 0.5, h * 0.72), 4.0, Color(1.0, 0.32, 0.36, pulse))
			"status":
				# Color-coded status pill grid + field terrain aura
				var badge_cols: Array[Color] = [
					Color(1.0, 0.42, 0.20), Color(0.76, 0.34, 0.92), Color(1.0, 0.84, 0.22),
					Color(0.55, 0.68, 0.96), Color(0.42, 0.90, 1.0), Color(1.0, 0.34, 0.42),
				]
				for i in range(6):
					var col_idx := i % 2
					var row_idx := i / 2
					var bx := 12.0 + float(col_idx) * 44.0
					var by := 14.0 + float(row_idx) * 18.0
					var c: Color = badge_cols[i]
					draw_rect(Rect2(bx, by, 38.0, 12.0), c.darkened(0.62))
					draw_rect(Rect2(bx, by, 38.0, 12.0), c, false, 1.5)
				# Bottom Terrain / Hazard zone ring
				draw_arc(Vector2(w * 0.5, h - 24.0), 24.0, 0.0, TAU, 24, Color(0.36, 0.94, 0.54, 0.60 * pulse), 1.5)
				for spike in range(3):
					var sx := w * 0.32 + float(spike) * 18.0
					draw_colored_polygon(PackedVector2Array([
						Vector2(sx, h - 18.0), Vector2(sx - 4.0, h - 10.0), Vector2(sx + 4.0, h - 10.0)
					]), amber)
			"growth":
				# 6 Animated EV bars + glowing Primal Awakening resonance crest
				var ev_cols: Array[Color] = [
					Color(0.35, 0.88, 0.45), Color(0.95, 0.45, 0.35), Color(0.95, 0.75, 0.30),
					Color(0.45, 0.72, 1.0), Color(0.65, 0.55, 0.95), Color(0.35, 0.92, 0.85),
				]
				for i in range(6):
					var by := 10.0 + float(i) * 9.0
					var ratio := 0.35 + 0.55 * absf(sin(_t * 1.1 + float(i) * 0.6))
					draw_rect(Rect2(10.0, by, w - 20.0, 5.0), Color(0.14, 0.17, 0.24))
					draw_rect(Rect2(10.0, by, (w - 20.0) * ratio, 5.0), ev_cols[i])
				var crest := Vector2(w * 0.5, h - 28.0)
				draw_arc(crest, 16.0, _t * 1.2, _t * 1.2 + PI * 1.5, 24, amber, 2.0)
				draw_arc(crest, 10.0, -_t * 1.8, -_t * 1.8 + PI * 1.4, 20, _accent, 1.5)
				draw_circle(crest, 4.5, Color(1.0, 0.90, 0.45, pulse))

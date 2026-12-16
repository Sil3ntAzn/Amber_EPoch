class_name ArcadeTokenDeskPopup
extends CanvasLayer

## Gen 5 Paleo-Tech Token Exchange Desk UI (res://ui/arcade_token_desk_popup.gd).
## Allows players to purchase Amber Arcade Tokens using GameState.currency:
##   - 50 Tokens  =  1,000 Credits
##   - 500 Tokens = 10,000 Credits
## Styled with obsidian storm-glass panels, glowing amber/cyan borders, procedural
## rotating token emblem, purchase particle burst, UIFocusHelper, and InputPromptPill.

signal tokens_purchased(tokens_added: int, credits_spent: int, new_token_total: int)
signal purchase_failed(reason: String)
signal closed

const VIEW_W: float = 384.0
const VIEW_H: float = 240.0

const COLOR_OBSIDIAN: Color = Color(0.051, 0.067, 0.090, 0.94)
const COLOR_CARD: Color = Color(0.075, 0.098, 0.135, 0.96)
const COLOR_AMBER: Color = Color(1.0, 0.690, 0.125, 1.0)     # #FFB020
const COLOR_CYAN: Color = Color(0.0, 0.898, 1.0, 1.0)        # #00E5FF
const COLOR_RED: Color = Color(0.98, 0.34, 0.38, 1.0)
const COLOR_EMERALD: Color = Color(0.32, 0.94, 0.60, 1.0)

const TOKEN_PACKAGES: Array[Dictionary] = [
	{
		"id": "pack_50",
		"tokens": 50,
		"credits": 1000,
		"label": "50 TOKENS",
		"price_text": "1,000 CREDITS",
		"subtext": "Starter Token Cell — ideal for Amber Flip & Conduit Slots.",
	},
	{
		"id": "pack_500",
		"tokens": 500,
		"credits": 10000,
		"label": "500 TOKENS",
		"price_text": "10,000 CREDITS",
		"subtext": "High-Roller Amber Vault — fast-track Prize Exchange rewards.",
	},
]

@export var pixel_font: Font
@export var auto_save_on_purchase: bool = true

var _root: Control = null
var _panel: PanelContainer = null
var _credits_lbl: Label = null
var _tokens_lbl: Label = null
var _status_lbl: Label = null
var _emblem_view: _AmberTokenEmblem = null
var _spark_particles: CPUParticles2D = null
var _pack_buttons: Array[Button] = []
var _close_btn: Button = null


func _init(font: Font = null) -> void:
	pixel_font = font
	layer = 88
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_build_ui()
	_connect_signals()
	_refresh_balances()
	_wire_focus()
	_play_open_tween()


func _exit_tree() -> void:
	if GameState != null:
		if GameState.wallet_changed.is_connected(_on_wallet_changed):
			GameState.wallet_changed.disconnect(_on_wallet_changed)
		if GameState.tokens_changed.is_connected(_on_tokens_changed):
			GameState.tokens_changed.disconnect(_on_tokens_changed)


func _connect_signals() -> void:
	if GameState == null:
		return
	if not GameState.wallet_changed.is_connected(_on_wallet_changed):
		GameState.wallet_changed.connect(_on_wallet_changed)
	if not GameState.tokens_changed.is_connected(_on_tokens_changed):
		GameState.tokens_changed.connect(_on_tokens_changed)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func purchase_package(index: int) -> Dictionary:
	if index < 0 or index >= TOKEN_PACKAGES.size():
		return { "ok": false, "reason": "invalid_index" }
	var pkg: Dictionary = TOKEN_PACKAGES[index]
	var t_amt: int = int(pkg["tokens"])
	var c_cost: int = int(pkg["credits"])

	var res: Dictionary = GameState.buy_arcade_tokens(t_amt, c_cost, auto_save_on_purchase)
	if bool(res.get("ok", false)):
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.0, 1.15)
		_set_status("EXCHANGED %d CREDITS -> +%d TOKENS!" % [c_cost, t_amt], COLOR_EMERALD)
		_trigger_purchase_fx()
		_refresh_balances()
		tokens_purchased.emit(t_amt, c_cost, GameState.game_tokens)
	else:
		var reason: String = str(res.get("reason", "failed"))
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel")
		match reason:
			"insufficient_credits":
				_set_status("INSUFFICIENT CREDITS! Need %d Credits." % c_cost, COLOR_RED)
			"token_case_full", "would_exceed_cap":
				_set_status("TOKEN CASE FULL! Max capacity is %d Tokens." % GameState.MAX_GAME_TOKENS, COLOR_AMBER)
			_:
				_set_status("Exchange unavailable.", COLOR_RED)
		purchase_failed.emit(reason)
	return res


func close() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel")
	closed.emit()
	queue_free()


func _on_wallet_changed(_new_balance: int) -> void:
	_refresh_balances()


func _on_tokens_changed(_new_total: int) -> void:
	_refresh_balances()


func _refresh_balances() -> void:
	if is_instance_valid(_credits_lbl):
		_credits_lbl.text = "CREDITS: %d" % GameState.currency
	if is_instance_valid(_tokens_lbl):
		_tokens_lbl.text = "TOKEN CASE: %d / %d" % [GameState.game_tokens, GameState.MAX_GAME_TOKENS]
	for i in range(mini(_pack_buttons.size(), TOKEN_PACKAGES.size())):
		var btn: Button = _pack_buttons[i]
		if not is_instance_valid(btn):
			continue
		var pkg: Dictionary = TOKEN_PACKAGES[i]
		var can_afford: bool = GameState.currency >= int(pkg["credits"]) and (GameState.game_tokens + int(pkg["tokens"]) <= GameState.MAX_GAME_TOKENS)
		btn.modulate = Color.WHITE if can_afford else Color(0.74, 0.76, 0.82, 0.85)


func _set_status(msg: String, col: Color) -> void:
	if is_instance_valid(_status_lbl):
		_status_lbl.text = msg
		_status_lbl.add_theme_color_override("font_color", col)


func _trigger_purchase_fx() -> void:
	if is_instance_valid(_emblem_view):
		_emblem_view.trigger_pulse()
	if is_instance_valid(_spark_particles):
		_spark_particles.restart()
		_spark_particles.emitting = true


func _play_open_tween() -> void:
	if not is_instance_valid(_panel):
		return
	_panel.modulate.a = 0.0
	_panel.scale = Vector2(0.95, 0.95)
	_panel.pivot_offset = Vector2(142.0, 92.0)
	var tw := create_tween().set_parallel(true)
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_panel, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _wire_focus() -> void:
	var nav_list: Array[Control] = []
	for b in _pack_buttons:
		nav_list.append(b)
	if is_instance_valid(_close_btn):
		nav_list.append(_close_btn)
	UIFocusHelper.ensure_focus_mode_all(nav_list)
	UIFocusHelper.wire_vertical_list(nav_list, true)
	UIFocusHelper.focus_first_valid(nav_list, 0)


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "TokenDeskRoot"
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dimmer := ColorRect.new()
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.02, 0.03, 0.05, 0.72)
	_root.add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "TokenDeskPanel"
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.custom_minimum_size = Vector2(288.0, 184.0)
	_panel.add_theme_stylebox_override("panel", _make_box(COLOR_OBSIDIAN, COLOR_AMBER, 2, 10))
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_panel.add_child(vbox)

	# Header Row with procedural Amber Token Emblem
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)

	_emblem_view = _AmberTokenEmblem.new()
	_emblem_view.custom_minimum_size = Vector2(26.0, 26.0)
	header.add_child(_emblem_view)

	_spark_particles = CPUParticles2D.new()
	_spark_particles.position = Vector2(13.0, 13.0)
	_spark_particles.one_shot = true
	_spark_particles.explosiveness = 0.85
	_spark_particles.emitting = false
	_spark_particles.amount = 18
	_spark_particles.lifetime = 0.45
	_spark_particles.direction = Vector2(0.0, -1.0)
	_spark_particles.spread = 180.0
	_spark_particles.gravity = Vector2(0.0, 90.0)
	_spark_particles.initial_velocity_min = 28.0
	_spark_particles.initial_velocity_max = 68.0
	_spark_particles.scale_amount_min = 1.5
	_spark_particles.scale_amount_max = 3.0
	_spark_particles.color = COLOR_AMBER
	_emblem_view.add_child(_spark_particles)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 1)
	header.add_child(title_box)

	var title_lbl := Label.new()
	title_lbl.text = "AMBER ARCADE — TOKEN EXCHANGE DESK"
	_style_label(title_lbl, 8, COLOR_AMBER)
	title_box.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "Convert Basin Credits into Paleo-Tech Game Tokens."
	_style_label(sub_lbl, 6, Color(0.76, 0.86, 0.94))
	title_box.add_child(sub_lbl)

	# Balance Strip
	var bal_panel := PanelContainer.new()
	bal_panel.add_theme_stylebox_override("panel", _make_box(COLOR_CARD, COLOR_CYAN, 1, 5))
	vbox.add_child(bal_panel)

	var bal_row := HBoxContainer.new()
	bal_row.add_theme_constant_override("separation", 10)
	bal_panel.add_child(bal_row)

	_credits_lbl = Label.new()
	_credits_lbl.name = "CreditsLabel"
	_credits_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(_credits_lbl, 7, Color(0.95, 0.96, 1.0))
	bal_row.add_child(_credits_lbl)

	_tokens_lbl = Label.new()
	_tokens_lbl.name = "TokensLabel"
	_tokens_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label(_tokens_lbl, 7, COLOR_AMBER)
	bal_row.add_child(_tokens_lbl)

	# Package Buttons
	_pack_buttons.clear()
	for i in range(TOKEN_PACKAGES.size()):
		var pkg: Dictionary = TOKEN_PACKAGES[i]
		var btn := _make_package_button(pkg, i)
		vbox.add_child(btn)
		_pack_buttons.append(btn)

	# Status Feedback Line
	_status_lbl = Label.new()
	_status_lbl.name = "StatusLabel"
	_status_lbl.text = "Select a Token Cell package to load your Token Case."
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_status_lbl, 6, Color(0.68, 0.90, 1.0))
	vbox.add_child(_status_lbl)

	# Footer Row (InputPromptPills + Close Button)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 6)
	vbox.add_child(footer)

	var buy_pill := InputPromptPill.new()
	buy_pill.configure("ui_accept", "BUY", COLOR_AMBER, "ENTER", "A", true, pixel_font)
	footer.add_child(buy_pill)

	var back_pill := InputPromptPill.new()
	back_pill.configure("ui_cancel", "BACK", COLOR_CYAN, "ESC", "B", true, pixel_font)
	footer.add_child(back_pill)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)

	_close_btn = Button.new()
	_close_btn.name = "CloseButton"
	_close_btn.text = "LEAVE DESK"
	_close_btn.custom_minimum_size = Vector2(78.0, 18.0)
	_style_button(_close_btn, Color(0.14, 0.12, 0.16), COLOR_CYAN)
	_close_btn.pressed.connect(close)
	footer.add_child(_close_btn)


func _make_package_button(pkg: Dictionary, idx: int) -> Button:
	var btn := Button.new()
	btn.name = "PackageBtn_%d" % idx
	btn.custom_minimum_size = Vector2(0.0, 30.0)
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.text = "  ◆ %s   —   %s\n    %s" % [str(pkg["label"]), str(pkg["price_text"]), str(pkg["subtext"])]
	_style_button(btn, COLOR_CARD, COLOR_AMBER if idx == 1 else COLOR_CYAN)
	btn.pressed.connect(func() -> void: purchase_package(idx))
	btn.focus_entered.connect(func() -> void:
		if AudioManager != null:
			AudioManager.play_sfx("ui_cursor", 0.0, 1.05)
	)
	return btn


func _style_label(lbl: Label, size: int, col: Color) -> void:
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", col)
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)


func _style_button(btn: Button, bg: Color, border: Color) -> void:
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.add_theme_font_size_override("font_size", 6)
	btn.add_theme_color_override("font_color", Color(0.96, 0.97, 1.0))
	btn.add_theme_color_override("font_hover_color", COLOR_AMBER)
	btn.add_theme_color_override("font_focus_color", COLOR_AMBER)
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_stylebox_override("normal", _make_box(bg, border.darkened(0.25), 1, 4))
	btn.add_theme_stylebox_override("hover", _make_box(bg.lightened(0.10), COLOR_AMBER, 2, 4))
	btn.add_theme_stylebox_override("focus", _make_box(bg.lightened(0.14), COLOR_CYAN, 2, 4))
	btn.add_theme_stylebox_override("pressed", _make_box(bg.darkened(0.15), COLOR_AMBER, 2, 4))


func _make_box(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = false
	return sb


class _AmberTokenEmblem extends Control:
	var _t: float = 0.0
	var _pulse: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func trigger_pulse() -> void:
		_pulse = 1.0

	func _process(delta: float) -> void:
		_t += delta * 3.4
		if _pulse > 0.0:
			_pulse = maxf(0.0, _pulse - delta * 2.8)
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.44 + _pulse * 2.0
		var spin_x := maxf(0.32, absf(cos(_t)))
		# Outer cyan holo halo
		draw_arc(c, r + 2.0, _t, _t + PI * 1.4, 18, Color(0.0, 0.90, 1.0, 0.70), 1.0)
		# Procedural octagon amber token coin
		var pts := PackedVector2Array()
		for i in range(8):
			var a := float(i) * TAU / 8.0 + PI * 0.125
			pts.append(c + Vector2(cos(a) * r * spin_x, sin(a) * r))
		draw_colored_polygon(pts, Color(1.0, 0.69, 0.125, 0.95))
		draw_polyline(pts + PackedVector2Array([pts[0]]), Color(1.0, 0.92, 0.58, 1.0), 1.0)
		# Inner fossil diamond facet
		var inner := PackedVector2Array([
			c + Vector2(0.0, -r * 0.48),
			c + Vector2(r * 0.40 * spin_x, 0.0),
			c + Vector2(0.0, r * 0.48),
			c + Vector2(-r * 0.40 * spin_x, 0.0),
		])
		draw_colored_polygon(inner, Color(0.06, 0.10, 0.16, 0.85))

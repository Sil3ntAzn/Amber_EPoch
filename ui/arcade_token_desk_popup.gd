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
		"price_text": "₽1,000",
		"subtext": "Starter Token Cell — ideal for Amber Flip & Conduit Slots.",
	},
	{
		"id": "pack_500",
		"tokens": 500,
		"credits": 10000,
		"label": "500 TOKENS",
		"price_text": "₽10,000",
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
var _pack_arrows: Array[TextureRect] = []
var _pack_titles: Array[Label] = []
var _pack_subs: Array[Label] = []
var _close_btn: Button = null


func _init(font: Font = null) -> void:
	pixel_font = font
	layer = 88
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	MesozoicUIStyle.push_modal_overlay(self)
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
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_W or kc == KEY_S:
			var nav: Array[Control] = []
			for b in _pack_buttons:
				if is_instance_valid(b):
					nav.append(b)
			if is_instance_valid(_close_btn):
				nav.append(_close_btn)
			if not nav.is_empty():
				var cur := get_viewport().gui_get_focus_owner() if get_viewport() != null else null
				var idx := nav.find(cur)
				if idx < 0:
					idx = 0
				var delta_i := -1 if kc == KEY_W else 1
				var nxt := posmod(idx + delta_i, nav.size())
				nav[nxt].grab_focus()
				get_viewport().set_input_as_handled()
		elif kc == KEY_E:
			# Focused Button already handles KEY_ENTER / ui_accept natively; only KEY_E needs manual activation!
			var cur := get_viewport().gui_get_focus_owner() if get_viewport() != null else null
			if cur is Button:
				(cur as Button).emit_signal("pressed")
				get_viewport().set_input_as_handled()


func purchase_package(index: int) -> Dictionary:
	if index < 0 or index >= TOKEN_PACKAGES.size():
		return { "ok": false, "reason": "invalid_index" }
	var pkg: Dictionary = TOKEN_PACKAGES[index]
	var t_amt: int = int(pkg["tokens"])
	var c_cost: int = int(pkg["credits"])

	var res: Dictionary = GameState.buy_arcade_tokens(t_amt, c_cost, auto_save_on_purchase)
	if bool(res.get("ok", false)):
		if AudioManager != null:
			AudioManager.play_ui_sfx("confirm", -1.5)
		_set_status("EXCHANGED %s -> +%d TOKENS!" % [GameState.format_pokedollars(c_cost), t_amt], COLOR_EMERALD)
		_trigger_purchase_fx()
		_refresh_balances()
		tokens_purchased.emit(t_amt, c_cost, GameState.game_tokens)
	else:
		var reason: String = str(res.get("reason", "failed"))
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel")
		match reason:
			"insufficient_credits":
				_set_status("INSUFFICIENT FUNDS! Need %s." % GameState.format_pokedollars(c_cost), COLOR_RED)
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
		_credits_lbl.text = "WALLET: %s" % GameState.format_pokedollars(GameState.currency)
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
	_update_package_focus_visuals(0)


func _update_package_focus_visuals(active_idx: int) -> void:
	for i in range(_pack_arrows.size()):
		var is_act := (i == active_idx)
		if is_instance_valid(_pack_arrows[i]):
			_pack_arrows[i].modulate.a = 1.0 if is_act else 0.0
		if i < _pack_titles.size() and is_instance_valid(_pack_titles[i]):
			_pack_titles[i].add_theme_color_override("font_color", Color("#FFE692") if is_act else Color("#EAE2D0"))
		if i < _pack_subs.size() and is_instance_valid(_pack_subs[i]):
			_pack_subs[i].add_theme_color_override("font_color", Color("#F2EAD6") if is_act else Color("#B5AE9E"))


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "TokenDeskRoot"
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	# Crisp dimmed backdrop (zero blur/DOF so live HD-2D overworld stays sharp around the modal)
	var dimmer := ColorRect.new()
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.02, 0.03, 0.05, 0.58)
	_root.add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	# Thick Carved Aged-Bronze & Dark-Basalt Outer Frame with Riveted Corners & Amber Diamonds
	_panel = PanelContainer.new()
	_panel.name = "TokenDeskPanel"
	_panel.clip_contents = false
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.custom_minimum_size = Vector2(304.0, 190.0)
	_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_carved_bronze_outer_frame_9slice(11, 9))
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_panel.add_child(vbox)

	# 1. Warm Carved-Bronze Header Banner + Overlapping Paleo-Tech Token Medallion Host
	var hdr_holder := Control.new()
	hdr_holder.name = "HeaderBannerHost"
	hdr_holder.custom_minimum_size = Vector2(0.0, 30.0)
	hdr_holder.clip_contents = false
	hdr_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(hdr_holder)

	var hdr_banner := PanelContainer.new()
	hdr_banner.name = "CarvedBronzeHeaderBanner"
	hdr_banner.set_anchors_preset(Control.PRESET_FULL_RECT)
	hdr_banner.offset_left = 10.0
	hdr_banner.offset_top = 2.0
	hdr_banner.offset_bottom = 0.0
	hdr_banner.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr_banner.add_theme_stylebox_override("panel", MesozoicUIStyle.make_beveled_stone_plaque_9slice("bronze_banner", 8, 4, 4))
	hdr_holder.add_child(hdr_banner)

	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 4)
	hdr_banner.add_child(hdr_row)

	# Clean left indent clearing the overlapping top-left Paleo-Tech Token Medallion
	var med_spacer := Control.new()
	med_spacer.custom_minimum_size = Vector2(20.0, 0.0)
	med_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr_row.add_child(med_spacer)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_box.add_theme_constant_override("separation", 1)
	hdr_row.add_child(title_box)

	var title_lbl := Label.new()
	title_lbl.name = "ExchangeTitleLabel"
	title_lbl.text = "AMBER ARCADE — TOKEN EXCHANGE DESK"
	_style_label(title_lbl, 7, Color("#FFE282"))
	title_lbl.add_theme_color_override("font_shadow_color", Color(0.08, 0.04, 0.02, 0.92))
	title_lbl.add_theme_constant_override("shadow_offset_x", 1)
	title_lbl.add_theme_constant_override("shadow_offset_y", 1)
	title_box.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.name = "ExchangeSubtitleLabel"
	sub_lbl.text = "Convert Pokédollars into Paleo-Tech Game Tokens."
	_style_label(sub_lbl, 6, Color("#F4EEE0"))
	title_box.add_child(sub_lbl)

	# Ornate Glowing Amber Hexagonal Token inside Bronze-and-Cyan Gear Medallion Bezel overlapping top-left!
	_emblem_view = _AmberTokenEmblem.new()
	_emblem_view.name = "PaleoTechTokenMedallion"
	_emblem_view.position = Vector2(-4.0, -4.0)
	_emblem_view.custom_minimum_size = Vector2(36.0, 36.0)
	_emblem_view.size = Vector2(36.0, 36.0)
	_emblem_view.z_index = 8
	hdr_holder.add_child(_emblem_view)

	_spark_particles = CPUParticles2D.new()
	_spark_particles.position = Vector2(18.0, 18.0)
	_spark_particles.one_shot = true
	_spark_particles.explosiveness = 0.85
	_spark_particles.emitting = false
	_spark_particles.amount = 20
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

	# 2. Recessed Beveled Dark-Slate Status Strip (WALLET / TOKEN CASE)
	var bal_panel := PanelContainer.new()
	bal_panel.name = "BalanceStatusStrip"
	bal_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bal_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_beveled_stone_plaque_9slice("empty", 8, 4, 4))
	vbox.add_child(bal_panel)

	var bal_row := HBoxContainer.new()
	bal_row.add_theme_constant_override("separation", 10)
	bal_panel.add_child(bal_row)

	_credits_lbl = Label.new()
	_credits_lbl.name = "CreditsLabel"
	_credits_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(_credits_lbl, 7, Color("#F6F2E8"))
	bal_row.add_child(_credits_lbl)

	_tokens_lbl = Label.new()
	_tokens_lbl.name = "TokensLabel"
	_tokens_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label(_tokens_lbl, 7, Color("#FFD666"))
	bal_row.add_child(_tokens_lbl)

	# 3. Tactile Beveled Stone & Bronze Token Package Cards
	_pack_buttons.clear()
	_pack_arrows.clear()
	_pack_titles.clear()
	_pack_subs.clear()
	for i in range(TOKEN_PACKAGES.size()):
		var pkg: Dictionary = TOKEN_PACKAGES[i]
		var btn := _make_package_button(pkg, i)
		vbox.add_child(btn)
		_pack_buttons.append(btn)

	# 4. Centered Status Feedback Line
	_status_lbl = Label.new()
	_status_lbl.name = "StatusLabel"
	_status_lbl.text = "Select a Token Cell package to load your Token Case."
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_status_lbl, 6, Color("#C8C4BA"))
	vbox.add_child(_status_lbl)

	# 5. Footer Row (Raised Beveled Bronze Keycap Badges + Tactile Crimson/Bronze LEAVE DESK Button)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(footer)

	var buy_pill := InputPromptPill.new()
	buy_pill.name = "BuyPromptPill"
	buy_pill.configure("ui_accept", "BUY", Color("#C9974A"), "ENT", "A", false, pixel_font)
	buy_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(buy_pill)

	var back_pill := InputPromptPill.new()
	back_pill.name = "BackPromptPill"
	back_pill.configure("ui_cancel", "BACK", Color("#9A7042"), "ESC", "B", false, pixel_font)
	back_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(back_pill)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)

	_close_btn = Button.new()
	_close_btn.name = "CloseButton"
	_close_btn.text = "LEAVE DESK"
	_close_btn.custom_minimum_size = Vector2(84.0, 20.0)
	_close_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var f_close := MesozoicUIStyle.get_pixel_font(pixel_font)
	if f_close != null:
		_close_btn.add_theme_font_override("font", f_close)
	_close_btn.add_theme_font_size_override("font_size", 6)
	_close_btn.add_theme_stylebox_override("normal", MesozoicUIStyle.make_beveled_stone_plaque_9slice("crimson", 10, 4, 4))
	_close_btn.add_theme_stylebox_override("hover", MesozoicUIStyle.make_beveled_stone_plaque_9slice("crimson_focus", 10, 4, 4))
	_close_btn.add_theme_stylebox_override("focus", MesozoicUIStyle.make_beveled_stone_plaque_9slice("crimson_focus", 10, 4, 4))
	_close_btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.make_beveled_stone_plaque_9slice("crimson_pressed", 10, 4, 4))
	_close_btn.add_theme_color_override("font_color", Color("#F8ECE4"))
	_close_btn.add_theme_color_override("font_hover_color", Color("#FFF6D4"))
	_close_btn.add_theme_color_override("font_focus_color", Color("#FFF6D4"))
	_close_btn.add_theme_color_override("font_pressed_color", Color("#FFE0A0"))
	_close_btn.focus_entered.connect(func() -> void:
		_update_package_focus_visuals(-1)
		if AudioManager != null:
			AudioManager.play_ui_sfx("cursor", -2.0)
	)
	_close_btn.pressed.connect(close)
	footer.add_child(_close_btn)


func _make_package_button(pkg: Dictionary, idx: int) -> Button:
	var btn := Button.new()
	btn.name = "PackageBtn_%d" % idx
	btn.custom_minimum_size = Vector2(0.0, 32.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.text = ""
	btn.add_theme_stylebox_override("normal", MesozoicUIStyle.make_beveled_stone_plaque_9slice("normal", 6, 4, 4))
	btn.add_theme_stylebox_override("hover", MesozoicUIStyle.make_beveled_stone_plaque_9slice("hover", 6, 4, 4))
	btn.add_theme_stylebox_override("focus", MesozoicUIStyle.make_beveled_stone_plaque_9slice("selected", 6, 4, 4))
	btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.make_beveled_stone_plaque_9slice("pressed", 6, 4, 4))

	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 7.0
	row.offset_right = -7.0
	row.offset_top = 4.0
	row.offset_bottom = -4.0
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 5)
	btn.add_child(row)

	var arrow := TextureRect.new()
	arrow.name = "SelectionArrow"
	arrow.texture = MesozoicUIStyle.make_pixel_arrow_icon(7)
	arrow.custom_minimum_size = Vector2(7.0, 7.0)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arrow.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	arrow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.modulate.a = 0.0
	row.add_child(arrow)
	_pack_arrows.append(arrow)

	var txt_vb := VBoxContainer.new()
	txt_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	txt_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	txt_vb.add_theme_constant_override("separation", 2)
	row.add_child(txt_vb)

	var top_lbl := Label.new()
	top_lbl.name = "PackageTitle"
	top_lbl.text = "◆ %s  —  %s" % [str(pkg["label"]), str(pkg["price_text"])]
	top_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(top_lbl, 7, Color("#EAE2D0"))
	txt_vb.add_child(top_lbl)
	_pack_titles.append(top_lbl)

	var sub_lbl := Label.new()
	sub_lbl.name = "PackageSubtext"
	sub_lbl.text = str(pkg["subtext"])
	sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(sub_lbl, 6, Color("#B5AE9E"))
	txt_vb.add_child(sub_lbl)
	_pack_subs.append(sub_lbl)

	btn.pressed.connect(func() -> void: purchase_package(idx))
	btn.focus_entered.connect(func() -> void:
		_update_package_focus_visuals(idx)
		if AudioManager != null:
			AudioManager.play_ui_sfx("cursor", -2.0)
	)
	btn.mouse_entered.connect(func() -> void:
		_update_package_focus_visuals(idx)
	)
	return btn


func _style_label(lbl: Label, size: int, col: Color) -> void:
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", col)
	var f := MesozoicUIStyle.get_pixel_font(pixel_font)
	if f != null:
		lbl.add_theme_font_override("font", f)


class _AmberTokenEmblem extends Control:
	## Detailed glowing amber hexagonal game token mounted inside an ornate
	## bronze-and-cyan paleo-tech gear/medallion bezel (TEXTURE_FILTER_NEAREST).
	static var _cached_medallion_tex: ImageTexture = null
	var _t: float = 0.0
	var _pulse: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _cached_medallion_tex == null:
			_cached_medallion_tex = _build_medallion_texture()

	func trigger_pulse() -> void:
		_pulse = 1.0

	func _process(delta: float) -> void:
		_t += delta * 2.8
		if _pulse > 0.0:
			_pulse = maxf(0.0, _pulse - delta * 2.6)
		queue_redraw()

	static func _build_medallion_texture() -> ImageTexture:
		const SZ := 36
		var img := Image.create(SZ, SZ, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var c := Vector2(17.5, 17.5)

		for y in range(SZ):
			for x in range(SZ):
				var p := Vector2(float(x), float(y)) - c
				var r := p.length()
				var ang := atan2(p.y, p.x)
				# 8 notched paleo-tech bronze gear teeth around outer perimeter
				var tooth_wave := cos(ang * 8.0)
				var outer_r := 16.9 if tooth_wave > 0.25 else 14.9

				if r <= outer_r:
					if r >= outer_r - 1.1:
						img.set_pixel(x, y, Color("#0A090B")) # crisp 1px dark outer ink
					elif r >= 12.2:
						# Beveled metallic aged-bronze gear bezel (directional top-left specular)
						var lit := (-p.x * 0.55 - p.y * 0.72) / maxf(1.0, r)
						var col := Color("#8F6338")
						if lit > 0.35:
							col = Color("#E5BC74")
						elif lit > 0.05:
							col = Color("#B8864D")
						elif lit < -0.35:
							col = Color("#4D3117")
						if r <= 13.1:
							col = col.darkened(0.32)
						img.set_pixel(x, y, col)
					elif r >= 10.6:
						# Recessed glowing cyan paleo-tech energy circuit ring
						var dash := int(floor((ang + PI) * 8.0 / TAU)) % 2 == 0
						img.set_pixel(x, y, Color("#34E8FF") if dash else Color("#12394A"))
					elif r >= 9.4:
						img.set_pixel(x, y, Color("#0C1018")) # dark recessed well
					else:
						# Recessed dark-obsidian medallion well behind hexagonal amber token
						img.set_pixel(x, y, Color("#12151E"))

		# 4 cardinal glowing cyan paleo-tech nodes embedded into the bronze gear bezel
		for n_pt: Vector2i in [Vector2i(17, 3), Vector2i(17, 32), Vector2i(3, 17), Vector2i(32, 17)]:
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var px := n_pt.x + dx
					var py := n_pt.y + dy
					if absi(dx) + absi(dy) == 0:
						img.set_pixel(px, py, Color("#D6FFFF"))
					elif absi(dx) + absi(dy) == 1:
						img.set_pixel(px, py, Color("#24E2FF"))
					else:
						img.set_pixel(px, py, Color("#123B4C"))

		# Detailed Glowing Amber Hexagonal Game Token (centered, point-top hexagon r = 8.4)
		var hex_r := 8.4
		for y in range(SZ):
			for x in range(SZ):
				var p := Vector2(float(x), float(y)) - c
				# Point-top regular hexagon distance metric: max(|x|*sqrt(3)/2 + |y|*0.5, |x|*... wait: point-top has vertical left/right sides!)
				var ax := absf(p.x)
				var ay := absf(p.y)
				var hex_d := maxf(ax * 1.1547, ax * 0.57735 + ay)
				if hex_d <= hex_r:
					if hex_d >= hex_r - 1.05:
						img.set_pixel(x, y, Color("#4D290A")) # deep bronze-amber outline
					elif hex_d >= hex_r - 2.2:
						# Faceted gold chamfer bevel
						if p.y < -1.0 or p.x < -1.0:
							img.set_pixel(x, y, Color("#FFF0A6"))
						else:
							img.set_pixel(x, y, Color("#C46E14"))
					else:
						# Glowing faceted amber crystal interior + inner carved fossil diamond
						var dia_d := ax * 1.25 + ay * 0.85
						if dia_d <= 3.1:
							if dia_d >= 2.2:
								img.set_pixel(x, y, Color("#FFE68A"))
							else:
								img.set_pixel(x, y, Color("#1A1412") if p.x > -0.5 else Color("#302218"))
						else:
							var top_lit := p.y < -0.5
							var left_lit := p.x < 0.0
							if top_lit and left_lit:
								img.set_pixel(x, y, Color("#FFD85C"))
							elif top_lit or left_lit:
								img.set_pixel(x, y, Color("#F6A82E"))
							else:
								img.set_pixel(x, y, Color("#DC841C"))
		# Specular amber sparkle on top-left crystal facet
		img.set_pixel(14, 13, Color("#FFFCE0"))
		img.set_pixel(15, 13, Color("#FFF2AE"))
		img.set_pixel(14, 14, Color("#FFF2AE"))
		return ImageTexture.create_from_image(img)

	func _draw() -> void:
		if _cached_medallion_tex != null:
			var sc := 1.0 + _pulse * 0.10
			var draw_sz := size * sc
			var off := (size - draw_sz) * 0.5
			draw_texture_rect(_cached_medallion_tex, Rect2(off, draw_sz), false)
		# Subtle animated cyan paleo-tech energy glint sweeping around the inner circuit channel
		var c := size * 0.5
		var glow_a := 0.52 + 0.25 * sin(_t * 1.6) + _pulse * 0.28
		draw_arc(c, 11.4, _t, _t + PI * 0.65, 14, Color(0.24, 0.96, 1.0, clampf(glow_a, 0.0, 1.0)), 1.0, false)
		draw_arc(c, 11.4, _t + PI, _t + PI * 1.65, 14, Color(0.24, 0.96, 1.0, clampf(glow_a * 0.72, 0.0, 1.0)), 1.0, false)

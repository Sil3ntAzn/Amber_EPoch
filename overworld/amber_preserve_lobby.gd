class_name AmberPreserveLobby
extends BuildingInterior

## Gen 5 Paleo-Tech Entrance Hall for The Amber Preserve (Safari Zone).
## Features:
##  - Expedition Gate Clerk: sells Expedition Pass (500 Credits -> 20 Preserve Orbs + 5:00 timer),
##    opens glowing northern storm-glass airlock doors, and warps into amber_preserve_dome.tscn.
##  - Biome Console Terminal: rotates active Bio-Dome Era (Triassic / Jurassic / Cretaceous)
##    and toggles Weather Override (Clear / Harsh Sun / Storm Rain / Sandstorm) with 1.5x shiny odds.
##  - Expedition Debrief: displays caught creatures (Party/AmberBox) & unearthed fossils upon recall.

signal pass_dialog_opened
signal expedition_started(era: String, weather: String)
signal expedition_denied_funds(required_fee: int, current_wallet: int)
signal biome_console_opened
signal biome_updated(era: String, weather: String)
signal debrief_opened(debrief_data: Dictionary)

const EXPEDITION_FEE: int = 500
const EXPEDITION_ORBS: int = 20
const RESULTS_PER_PAGE: int = 6
const EXPEDITION_DURATION: float = 300.0

const ERA_SPECS: Array[Dictionary] = [
	{
		"era": "Triassic",
		"title": "TRIASSIC DOME",
		"color": Color(1.0, 0.46, 0.18),
		"desc": "Volcanic Ember caldera species + rare Amber Claw & Tectonic Fossils.",
	},
	{
		"era": "Jurassic",
		"title": "JURASSIC DOME",
		"color": Color(0.28, 0.92, 0.48),
		"desc": "Emerald Canopy overgrowth species + rare Basalt Crest & Storm Fossils.",
	},
	{
		"era": "Cretaceous",
		"title": "CRETACEOUS DOME",
		"color": Color(0.20, 0.90, 1.0),
		"desc": "Storm-Slate conduit species + rare Storm Wing & Tectonic Fossils.",
	},
]

const WEATHER_SPECS: Array[Dictionary] = [
	{ "id": "clear",     "label": "CLEAR" },
	{ "id": "sun",       "label": "HARSH SUN" },
	{ "id": "rain",      "label": "STORM RAIN" },
	{ "id": "sandstorm", "label": "SANDSTORM" },
]

@export_file("*.tscn") var dome_scene_path: String = "res://overworld/amber_preserve_dome.tscn"
@export var perform_scene_change: bool = true

var gate_clerk: _PreserveClerkActor = null
var biome_console: _BiomeConsoleActor = null
var airlock_doors: _AirlockDoorVisual = null

var _active_overlay: CanvasLayer = null
var _console_era_lbl: Label = null
var _console_desc_lbl: Label = null
var _console_weather_lbl: Label = null
var _pass_feedback_lbl: Label = null
var _is_entering_dome: bool = false


func _ready() -> void:
	interior_preset = "custom"
	hd2d_room_kind_override = "amber_preserve_lobby"
	if room_size.x <= 16.0 or room_size.y <= 16.0:
		room_size = Vector2(336.0, 224.0)
	if accent_color.a <= 0.01:
		accent_color = Color(1.0, 0.72, 0.22)
	if secondary_accent.a <= 0.01:
		secondary_accent = Color(0.20, 0.92, 1.0)
	override_follower_policy = true
	allow_follower = true
	_title_text = "THE AMBER PRESERVE LOBBY"

	super._ready()
	call_deferred("check_pending_debrief")


func _get_extra_diorama_refs() -> Dictionary:
	var npcs: Array[Node] = []
	if is_instance_valid(gate_clerk):
		var c_anchor := Node2D.new()
		c_anchor.name = "PreserveGateClerkAnchor"
		c_anchor.position = gate_clerk.position + Vector2(0.0, -18.0)
		c_anchor.set_meta("character_role", "ruin_maniac")
		c_anchor.set_meta("base_facing", Vector2.DOWN)
		c_anchor.set_meta("hd2d_y_offset", 0.32)
		entities_layer.add_child(c_anchor)
		npcs.append(c_anchor)
	return { "assistants": npcs }


func _populate_preset_contents() -> void:
	if entities_layer.get_node_or_null("PreserveLobbyProps") != null:
		return
	var props := Node2D.new()
	props.name = "PreserveLobbyProps"
	props.y_sort_enabled = true
	props.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	entities_layer.add_child(props)

	# 1. Northern Storm-Glass Airlock Doors leading into the Bio-Dome
	airlock_doors = _AirlockDoorVisual.new()
	airlock_doors.name = "AirlockDoors"
	airlock_doors.position = Vector2(0.0, get_room_rect().position.y + wall_thickness - 2.0)
	props.add_child(airlock_doors)

	# 2. Expedition Gate Clerk Desk (Center-Left)
	gate_clerk = _PreserveClerkActor.new()
	gate_clerk.name = "ExpeditionGateClerk"
	gate_clerk.owner_lobby = self
	gate_clerk.position = Vector2(-54.0, -34.0)
	props.add_child(gate_clerk)

	# 3. Biome Console Terminal (Center-Right)
	biome_console = _BiomeConsoleActor.new()
	biome_console.name = "BiomeConsoleTerminal"
	biome_console.owner_lobby = self
	biome_console.position = Vector2(72.0, -34.0)
	props.add_child(biome_console)

	# 4. AmberBox Terminal (Far Right) for inspecting caught Preserve creatures
	var box_term := AmberBoxTerminal.new()
	box_term.name = "PreserveAmberBoxTerminal"
	box_term.terminal_name = "PRESERVE AMBERBOX TERMINAL"
	box_term.pixel_font = pixel_font
	box_term.position = Vector2(146.0, -54.0)
	_attach_box_collider(box_term, Vector2(24.0, 18.0))
	_attach_terminal_visual(box_term, secondary_accent, accent_color, "BOX")
	props.add_child(box_term)


func _exit_tree() -> void:
	if is_instance_valid(_active_overlay):
		MesozoicUIStyle.pop_modal_overlay(_active_overlay)
		_active_overlay.queue_free()
		_active_overlay = null
	if is_instance_valid(player):
		player.set_movement_locked(false)


func has_open_overlay() -> bool:
	return is_instance_valid(_active_overlay)


func close_active_overlay() -> void:
	if is_instance_valid(_active_overlay):
		MesozoicUIStyle.pop_modal_overlay(_active_overlay)
		_active_overlay.queue_free()
	_active_overlay = null
	if is_instance_valid(player) and not _is_entering_dome:
		player.set_movement_locked(false)


# ==============================================================================
# 1. Expedition Gate Clerk & Airlock Entry
# ==============================================================================

func open_expedition_pass_dialog(interacting_player: OverworldPlayer = null) -> void:
	if has_open_overlay() or _is_entering_dome:
		return
	var actor := interacting_player if is_instance_valid(interacting_player) else player
	if is_instance_valid(actor):
		actor.set_movement_locked(true)

	_active_overlay = CanvasLayer.new()
	_active_overlay.name = "ExpeditionPassDialog"
	_active_overlay.layer = 88
	_active_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_active_overlay)
	MesozoicUIStyle.push_modal_overlay(_active_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_active_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_active_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(296.0, 0.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(8, 7, true))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "THE AMBER PRESERVE — EXPEDITION PASS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 8, Color(1.0, 0.90, 0.38))
	vbox.add_child(title)

	var info := Label.new()
	info.text = "PASS FEE: %s  |  WALLET: %s\nINCLUDES: %d PRESERVE BALLS + 05:00 TIMER\nACTIVE BIO-DOME: %s (%s)  |  ✦ PRISMATIC RESONANCE" % [
		GameState.format_pokedollars(EXPEDITION_FEE),
		GameState.format_pokedollars(GameState.wallet),
		EXPEDITION_ORBS,
		GameState.preserve_active_era.to_upper(),
		GameState.preserve_active_weather.to_upper(),
	]
	if GameState.is_prime_sovereign:
		var trails: String = {
			"Triassic": "W  Basalt beds     E  Nectar pools",
			"Jurassic": "W  Canopy ridge     E  Resin marsh",
			"Cretaceous": "W  Ice shelf     E  Storm inlet",
		}.get(GameState.preserve_active_era, "")
		info.text += "\n" + trails + "\nSouth clearing · Starter survey"
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(info, 7, Color(0.86, 0.94, 1.0))
	vbox.add_child(info)

	_pass_feedback_lbl = Label.new()
	_pass_feedback_lbl.visible = false
	_pass_feedback_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_pass_feedback_lbl, 7, Color(1.0, 0.44, 0.36))
	vbox.add_child(_pass_feedback_lbl)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vbox.add_child(row)

	var buy_btn := _make_btn("BUY PASS (%s)" % GameState.format_pokedollars(EXPEDITION_FEE), Color("#2B1F11"), MesozoicUIStyle.COL_AMBER_GOLD)
	buy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_btn.pressed.connect(confirm_expedition_pass)
	row.add_child(buy_btn)

	var cancel_btn := _make_btn("CANCEL", Color(0.22, 0.12, 0.14), Color(0.92, 0.40, 0.40))
	cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_btn.pressed.connect(close_active_overlay)
	row.add_child(cancel_btn)

	buy_btn.grab_focus()
	BattleSFX.play_cue("confirm", self)
	pass_dialog_opened.emit()


func confirm_expedition_pass() -> bool:
	if _is_entering_dome:
		return false
	if not GameState.start_preserve_expedition(EXPEDITION_FEE, EXPEDITION_ORBS, EXPEDITION_DURATION):
		BattleSFX.play_cue("cancel", self)
		if is_instance_valid(_pass_feedback_lbl):
			_pass_feedback_lbl.text = "INSUFFICIENT FUNDS! NEED %s." % GameState.format_pokedollars(EXPEDITION_FEE)
			_pass_feedback_lbl.visible = true
		expedition_denied_funds.emit(EXPEDITION_FEE, GameState.wallet)
		return false

	_is_entering_dome = true
	if is_instance_valid(_active_overlay):
		MesozoicUIStyle.pop_modal_overlay(_active_overlay)
		_active_overlay.queue_free()
	_active_overlay = null

	BattleSFX.play_cue("buy", self)
	BattleSFX.play_cue("door_slide", self)
	if is_instance_valid(airlock_doors):
		await airlock_doors.open_doors()

	expedition_started.emit(GameState.preserve_active_era, GameState.preserve_active_weather)
	if perform_scene_change and not dome_scene_path.is_empty():
		await GameState.transition_to_scene(dome_scene_path, "", fade_duration)
	else:
		_is_entering_dome = false
		if is_instance_valid(player):
			player.set_movement_locked(false)
	return true


# ==============================================================================
# 2. Biome Console Terminal (Era Rotation + Weather Override)
# ==============================================================================

func open_biome_console(interacting_player: OverworldPlayer = null) -> void:
	if has_open_overlay() or _is_entering_dome:
		return
	var actor := interacting_player if is_instance_valid(interacting_player) else player
	if is_instance_valid(actor):
		actor.set_movement_locked(true)

	_active_overlay = CanvasLayer.new()
	_active_overlay.name = "BiomeConsoleOverlay"
	_active_overlay.layer = 88
	_active_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_active_overlay)
	MesozoicUIStyle.push_modal_overlay(_active_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.035, 0.05, 0.76)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_active_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_active_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(316.0, 0.0)
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(8, 7, true))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	panel.add_child(vbox)

	var hdr := Label.new()
	hdr.text = "BIO-DOME CLIMATE & ERA CONSOLE"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(hdr, 8, Color("#F4A236"))
	vbox.add_child(hdr)

	var era_row := HBoxContainer.new()
	era_row.add_theme_constant_override("separation", 4)
	vbox.add_child(era_row)

	for spec in ERA_SPECS:
		var era_id: String = str(spec["era"])
		var col: Color = spec["color"] as Color
		var btn := _make_btn(era_id.to_upper(), col.darkened(0.74), col)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(select_biome_era.bind(era_id))
		era_row.add_child(btn)

	_console_era_lbl = Label.new()
	_console_era_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_console_era_lbl, 8, Color(1.0, 0.90, 0.42))
	vbox.add_child(_console_era_lbl)

	_console_desc_lbl = Label.new()
	_console_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_console_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_console_desc_lbl, 7, Color(0.84, 0.92, 1.0))
	vbox.add_child(_console_desc_lbl)

	var w_row := HBoxContainer.new()
	w_row.add_theme_constant_override("separation", 4)
	vbox.add_child(w_row)

	for ws in WEATHER_SPECS:
		var w_id: String = str(ws["id"])
		var btn := _make_btn(str(ws["label"]), Color("#1E1D22"), Color("#8C6239"))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(select_biome_weather.bind(w_id))
		w_row.add_child(btn)

	_console_weather_lbl = Label.new()
	_console_weather_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_console_weather_lbl, 7, Color("#F4A236"))
	vbox.add_child(_console_weather_lbl)

	var done_btn := _make_btn("CONFIRM BIOME CONFIG", Color("#2E2314"), Color("#F4A236"))
	done_btn.pressed.connect(close_active_overlay)
	vbox.add_child(done_btn)
	done_btn.grab_focus()

	_refresh_biome_console_labels()
	BattleSFX.play_cue("confirm", self)
	biome_console_opened.emit()


func select_biome_era(era_name: String) -> void:
	GameState.set_preserve_biome(era_name, "")
	BattleSFX.play_cue("parry", self)
	_refresh_biome_console_labels()
	biome_updated.emit(GameState.preserve_active_era, GameState.preserve_active_weather)


func select_biome_weather(weather_id: String) -> void:
	GameState.set_preserve_biome("", weather_id)
	BattleSFX.play_cue("confirm", self)
	_refresh_biome_console_labels()
	biome_updated.emit(GameState.preserve_active_era, GameState.preserve_active_weather)


func _refresh_biome_console_labels() -> void:
	var active_spec: Dictionary = ERA_SPECS[0]
	for spec in ERA_SPECS:
		if str(spec["era"]) == GameState.preserve_active_era:
			active_spec = spec
			break
	if is_instance_valid(_console_era_lbl):
		_console_era_lbl.text = "ACTIVE DOME: %s" % str(active_spec["title"])
		_console_era_lbl.add_theme_color_override("font_color", (active_spec["color"] as Color).lightened(0.22))
	if is_instance_valid(_console_desc_lbl):
		_console_desc_lbl.text = str(active_spec["desc"])
	if is_instance_valid(_console_weather_lbl):
		_console_weather_lbl.text = "WEATHER OVERRIDE: %s  |  ✦ PRISMATIC RESONANCE ACTIVE" % GameState.preserve_active_weather.to_upper()


# ==============================================================================
# 3. Expedition Debrief Summary Card (Shown Upon Recall)
# ==============================================================================

func check_pending_debrief() -> Dictionary:
	var debrief: Dictionary = GameState.consume_preserve_debrief()
	if not debrief.is_empty():
		show_expedition_debrief(debrief)
	return debrief


func show_expedition_debrief(debrief: Dictionary) -> void:
	if has_open_overlay():
		close_active_overlay()
	if is_instance_valid(player):
		player.set_movement_locked(true)

	_active_overlay = CanvasLayer.new()
	_active_overlay.name = "ExpeditionDebriefOverlay"
	_active_overlay.layer = 90
	_active_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_active_overlay)
	MesozoicUIStyle.push_modal_overlay(_active_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.035, 0.05, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_active_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_active_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(312.0, 0.0)
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(8, 7, true))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	var hdr := Label.new()
	hdr.text = "AMBER PRESERVE — EXPEDITION DEBRIEF"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(hdr, 8, Color(1.0, 0.90, 0.38))
	vbox.add_child(hdr)

	var reason_lbl := Label.new()
	var reason_str := str(debrief.get("reason", "completed")).replace("_", " ").to_upper()
	reason_lbl.text = "%s DOME (%s)  |  STATUS: %s" % [
		str(debrief.get("era", "Triassic")).to_upper(),
		str(debrief.get("weather", "clear")).to_upper(),
		reason_str,
	]
	reason_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(reason_lbl, 7, Color(0.45, 0.95, 1.0))
	vbox.add_child(reason_lbl)

	var caught_list: Array = debrief.get("caught", []) as Array
	var caught_lines: Array[String] = []
	for entry in caught_list:
		if entry is Dictionary:
			var d: Dictionary = entry as Dictionary
			var dest := "PARTY" if str(d.get("destination", "party")) == "party" else "AMBERBOX"
			var star := "★" if bool(d.get("is_shiny", false)) else ""
			caught_lines.append("• %s%s Lv.%d -> %s" % [star, str(d.get("display_name", "???")).to_upper(), int(d.get("level", 1)), dest])

	var caught_lbl := Label.new()
	# A full pass can yield twenty catches. Keep the footer in the 384x240 viewport.
	var pages := maxi(1, ceili(float(caught_lines.size()) / RESULTS_PER_PAGE))
	var show_page := func(index: int) -> void:
		var first := index * RESULTS_PER_PAGE
		var rows := caught_lines.slice(first, first + RESULTS_PER_PAGE)
		var counter := "    %d / %d" % [index + 1, pages] if pages > 1 else ""
		caught_lbl.set_meta("page", index)
		caught_lbl.text = "CREATURES CAUGHT (%d)%s\n%s" % [
			caught_lines.size(), counter,
			"\n".join(rows) if not rows.is_empty() else "  (None captured this expedition)",
		]
	show_page.call(0)
	caught_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(caught_lbl, 7, Color(0.88, 0.96, 1.0))
	vbox.add_child(caught_lbl)

	var fossils_list: Array = debrief.get("fossils", []) as Array
	var fossil_names: Array[String] = []
	for fid in fossils_list:
		fossil_names.append(str(fid).replace("_", " ").to_upper())

	var fossil_lbl := Label.new()
	fossil_lbl.text = "FOSSILS UNEARTHED (%d): %s" % [
		fossil_names.size(),
		", ".join(fossil_names) if not fossil_names.is_empty() else "NONE",
	]
	fossil_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(fossil_lbl, 7, Color(1.0, 0.84, 0.36))
	vbox.add_child(fossil_lbl)

	var footer := HBoxContainer.new()
	vbox.add_child(footer)
	if pages > 1:
		for direction in [-1, 1]:
			var turn := _make_btn("< PREV" if direction < 0 else "NEXT >", Color("#2E2314"), Color("#9BD6CD"))
			turn.custom_minimum_size.x = 70.0
			turn.pressed.connect(func() -> void:
				show_page.call(posmod(int(caught_lbl.get_meta("page")) + direction, pages))
			)
			footer.add_child(turn)
	var ok_btn := _make_btn("CONTINUE", Color("#2E2314"), Color("#F4A236"))
	ok_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok_btn.pressed.connect(close_active_overlay)
	footer.add_child(ok_btn)
	ok_btn.grab_focus()

	BattleSFX.play_cue("level_up", self)
	debrief_opened.emit(debrief)


func is_blocking_pause_menu() -> bool:
	if has_open_overlay():
		return true
	return super.is_blocking_pause_menu()


func _unhandled_input(event: InputEvent) -> void:
	if not has_open_overlay():
		return
	var is_joy_b := event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
	if event.is_action_pressed("ui_cancel") or is_joy_b:
		get_viewport().set_input_as_handled()
		close_active_overlay()


func _make_style(bg: Color, border: Color, bw: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(bw)
	sb.set_content_margin_all(pad)
	return sb


func _make_btn(text: String, _bg: Color, border: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var fnt: Font = pixel_font if pixel_font != null else MesozoicUIStyle.get_pixel_font()
	var is_danger := (border.r > 0.75 and border.g < 0.50)
	var is_accent := (border.r > 0.85 and border.g > 0.60)
	MesozoicUIStyle.style_bronze_button(btn, fnt, 6, is_accent, is_danger)
	return btn


func _style_label(lbl: Label, sz: int, col: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)


# ==============================================================================
# Procedural Lobby Actors & Animated Storm-Glass Airlock Doors
# ==============================================================================

class _PreserveClerkActor extends StaticBody2D:
	var owner_lobby: AmberPreserveLobby = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_to_group("interactables")
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(46.0, 18.0)
		col.shape = shape
		add_child(col)

	func interact(player: OverworldPlayer = null) -> void:
		if is_instance_valid(owner_lobby):
			owner_lobby.open_expedition_pass_dialog(player)

	func _draw() -> void:
		# Brushed titanium reception counter + Ranger clerk behind desk
		draw_rect(Rect2(-24.0, -4.0, 48.0, 14.0), Color(0.20, 0.24, 0.32))
		draw_rect(Rect2(-22.0, -2.0, 44.0, 3.0), Color(1.0, 0.74, 0.24))
		draw_rect(Rect2(-6.0, -16.0, 12.0, 12.0), Color(0.18, 0.56, 0.44))
		draw_rect(Rect2(-4.5, -23.0, 9.0, 7.0), Color(0.95, 0.80, 0.66))
		draw_rect(Rect2(-5.5, -25.0, 11.0, 3.0), Color(0.96, 0.72, 0.22))
		draw_string(ThemeDB.fallback_font, Vector2(-24.0, 18.0), "GATE PASS", HORIZONTAL_ALIGNMENT_CENTER, 48, 6, Color(1.0, 0.88, 0.42))


class _BiomeConsoleActor extends StaticBody2D:
	var owner_lobby: AmberPreserveLobby = null
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_to_group("interactables")
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(30.0, 20.0)
		col.shape = shape
		add_child(col)

	func interact(player: OverworldPlayer = null) -> void:
		if is_instance_valid(owner_lobby):
			owner_lobby.open_biome_console(player)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.62 + 0.38 * sin(_t * 4.0)
		draw_rect(Rect2(-15.0, -18.0, 30.0, 24.0), Color(0.24, 0.28, 0.36))
		draw_rect(Rect2(-12.0, -15.0, 24.0, 13.0), Color(0.06, 0.16, 0.24).lerp(Color(0.20, 0.94, 1.0), 0.35 * pulse))
		draw_arc(Vector2(0.0, -9.0), 5.0, _t * 2.0, _t * 2.0 + TAU * 0.72, 16, Color(1.0, 0.80, 0.24), 1.5)
		draw_string(ThemeDB.fallback_font, Vector2(-26.0, 16.0), "BIOME CONSOLE", HORIZONTAL_ALIGNMENT_CENTER, 52, 6, Color(0.35, 0.96, 1.0))


class _AirlockDoorVisual extends Node2D:
	var open_progress: float = 0.0
	var _t: float = 0.0

	func open_doors() -> void:
		var tw := create_tween()
		tw.tween_property(self, "open_progress", 1.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		await tw.finished

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.60 + 0.40 * sin(_t * 4.0)
		# Glowing storm-glass airlock portal frame
		draw_rect(Rect2(-26.0, -28.0, 52.0, 30.0), Color(0.05, 0.14, 0.20))
		draw_rect(Rect2(-26.0, -28.0, 52.0, 30.0), Color(0.20, 0.94, 1.0, 0.85 * pulse), false, 2.0)
		var shift := open_progress * 20.0
		# Left & Right sliding storm-glass panels
		draw_rect(Rect2(-24.0 - shift * 0.2, -26.0, maxf(2.0, 23.0 - shift), 26.0), Color(0.14, 0.24, 0.34, 0.94))
		draw_rect(Rect2(1.0 + shift, -26.0, maxf(2.0, 23.0 - shift), 26.0), Color(0.14, 0.24, 0.34, 0.94))
		if open_progress > 0.1:
			draw_rect(Rect2(-shift, -26.0, shift * 2.0, 26.0), Color(0.24, 0.96, 1.0, 0.32 * open_progress))
		draw_string(ThemeDB.fallback_font, Vector2(-30.0, -32.0), "BIO-DOME AIRLOCK", HORIZONTAL_ALIGNMENT_CENTER, 60, 6, Color(1.0, 0.86, 0.34))

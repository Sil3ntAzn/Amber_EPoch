class_name AmberFabricatorPopup
extends CanvasLayer

## Gen 5 Paleo-Tech Minigame: THE AMBER FABRICATOR (res://ui/minigames/amber_fabricator_popup.gd).
## Inspired by the Item Printer (Scarlet & Violet: Indigo Disk):
##  - Feed GameState.game_tokens (100 for 1 print, 500 for 5 prints) to synthesize rare loot:
##      Catch Orbs, Evolution Relics, Fossils, Nature Mints, and Ability Patches.
##  - Every print charges the Overcharge Meter (0–100%). Reaching 100% triggers a bonus mode:
##      - DOUBLE-YIELD MODE (2x item quantities for 60s)
##      - APEX LOTTO MODE   (guaranteed high-tier Relics / Orbs / Ability Patches for next batch)
##    flashing the cabinet gold-and-cyan with a celebratory jingle!
##  - Wired with UIFocusHelper & InputPromptPill.

signal print_completed(count: int, tokens_spent: int, rewards: Array[Dictionary], bonus_mode: String)
signal bonus_mode_activated(mode_name: String, duration_sec: float)
signal print_failed(reason: String)
signal closed

const COST_PRINT_1: int = 100
const COST_PRINT_5: int = 500
const DOUBLE_YIELD_DURATION_SEC: float = 60.0

const COLOR_OBSIDIAN: Color = Color("#1A1B20")
const COLOR_CARD: Color = Color("#14151B")
const COLOR_AMBER: Color = Color("#F4A236")
const COLOR_CYAN: Color = Color("#C89B4B")
const COLOR_EMERALD: Color = Color(0.38, 0.88, 0.56, 1.0)
const COLOR_RED: Color = Color(0.92, 0.34, 0.36, 1.0)

const STANDARD_LOOT_POOL: Array[Dictionary] = [
	{ "id": "great_orb",             "name": "Great Ball",            "tier": "BALL",   "qty": 2, "weight": 20 },
	{ "id": "ultra_orb",             "name": "Ultra Ball",            "tier": "BALL",   "qty": 1, "weight": 15 },
	{ "id": "amber_claw_fossil",     "name": "Amber Claw Fossil",     "tier": "FOSSIL", "qty": 1, "weight": 12 },
	{ "id": "basalt_crest_fossil",   "name": "Basalt Crest Fossil",   "tier": "FOSSIL", "qty": 1, "weight": 12 },
	{ "id": "storm_wing_fossil",     "name": "Storm Wing Fossil",     "tier": "FOSSIL", "qty": 1, "weight": 10 },
	{ "id": "adamant_mint",          "name": "Adamant Mint",          "tier": "MINT",   "qty": 1, "weight": 10 },
	{ "id": "modest_mint",           "name": "Modest Mint",           "tier": "MINT",   "qty": 1, "weight": 10 },
	{ "id": "jolly_mint",            "name": "Jolly Mint",            "tier": "MINT",   "qty": 1, "weight": 9 },
	{ "id": "timid_mint",            "name": "Timid Mint",            "tier": "MINT",   "qty": 1, "weight": 9 },
	{ "id": "ember_relic",           "name": "Ember Relic",           "tier": "RELIC",  "qty": 1, "weight": 8 },
	{ "id": "tidal_relic",           "name": "Tidal Relic",           "tier": "RELIC",  "qty": 1, "weight": 8 },
	{ "id": "canopy_relic",          "name": "Canopy Relic",          "tier": "RELIC",  "qty": 1, "weight": 8 },
	{ "id": "ability_capsule",       "name": "Ability Capsule",       "tier": "RARE",   "qty": 1, "weight": 6 },
	{ "id": "ability_patch",         "name": "Ability Patch",         "tier": "APEX",   "qty": 1, "weight": 4 },
]

const APEX_LOTTO_POOL: Array[Dictionary] = [
	{ "id": "amber_catalyst",        "name": "Amber Catalyst",        "tier": "APEX",   "qty": 1, "weight": 22 },
	{ "id": "ability_patch",         "name": "Ability Patch",         "tier": "APEX",   "qty": 1, "weight": 22 },
	{ "id": "ultra_orb",             "name": "Ultra Ball",            "tier": "BALL",   "qty": 3, "weight": 20 },
	{ "id": "life_orb",              "name": "Life Orb",              "tier": "RELIC",  "qty": 1, "weight": 18 },
	{ "id": "focus_sash",            "name": "Focus Sash",            "tier": "RELIC",  "qty": 1, "weight": 18 },
]

@export var pixel_font: Font
@export var auto_save_on_print: bool = true

var overcharge_pct: float = 0.0       # 0.0..100.0
var active_bonus_mode: String = ""    # "" | "double_yield" | "apex_lotto"
var bonus_time_left: float = 0.0
var apex_lotto_batches_left: int = 0
var last_rewards: Array[Dictionary] = []

var _root: Control = null
var _panel: PanelContainer = null
var _border_sb: StyleBoxFlat = null
var _tokens_lbl: Label = null
var _meter_bar: ProgressBar = null
var _bonus_lbl: Label = null
var _output_lbl: Label = null
var _status_lbl: Label = null
var _print1_btn: Button = null
var _print5_btn: Button = null
var _close_btn: Button = null
var _pulse_t: float = 0.0
var _burst_particles: CPUParticles2D = null


func _init(font: Font = null) -> void:
	pixel_font = font
	layer = 88
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	MesozoicUIStyle.push_modal_overlay(self)
	_build_ui()
	if GameState != null and not GameState.tokens_changed.is_connected(_on_tokens_changed):
		GameState.tokens_changed.connect(_on_tokens_changed)
	_refresh_hud()
	_wire_focus()


func _exit_tree() -> void:
	if GameState != null and GameState.tokens_changed.is_connected(_on_tokens_changed):
		GameState.tokens_changed.disconnect(_on_tokens_changed)


func _process(delta: float) -> void:
	if active_bonus_mode == "double_yield" and bonus_time_left > 0.0:
		bonus_time_left = maxf(0.0, bonus_time_left - delta)
		if bonus_time_left <= 0.0:
			active_bonus_mode = ""
			if _border_sb != null:
				_border_sb.border_color = COLOR_CYAN
			_refresh_hud()

	if not active_bonus_mode.is_empty():
		_pulse_t += delta * 6.5
		if _border_sb != null:
			_border_sb.border_color = COLOR_AMBER.lerp(COLOR_CYAN, 0.5 + 0.5 * sin(_pulse_t))
		if active_bonus_mode == "double_yield" and is_instance_valid(_bonus_lbl):
			_bonus_lbl.text = "✦ DOUBLE-YIELD MODE (2x ITEMS) — %.0fs LEFT!" % bonus_time_left


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func trigger_bonus_mode(mode_name: String) -> void:
	var clean := mode_name.strip_edges().to_lower()
	if clean == "double_yield":
		active_bonus_mode = "double_yield"
		bonus_time_left = DOUBLE_YIELD_DURATION_SEC
		if AudioManager != null:
			AudioManager.play_jingle("level_up")
		_trigger_burst(COLOR_AMBER)
		bonus_mode_activated.emit("double_yield", DOUBLE_YIELD_DURATION_SEC)
	elif clean == "apex_lotto":
		active_bonus_mode = "apex_lotto"
		apex_lotto_batches_left = 1
		if AudioManager != null:
			AudioManager.play_jingle("badge_get")
		_trigger_burst(COLOR_CYAN)
		bonus_mode_activated.emit("apex_lotto", 0.0)
	_refresh_hud()


func fabricate(count: int = 1, forced_bonus_on_full: String = "") -> Dictionary:
	var prints: int = 5 if count >= 5 else 1
	var cost: int = COST_PRINT_5 if prints == 5 else COST_PRINT_1

	if GameState != null and not GameState.spend_tokens(cost, false):
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel")
		_set_status("NEED %d TOKENS! (Have %d)" % [cost, GameState.game_tokens], COLOR_RED)
		print_failed.emit("insufficient_tokens")
		return { "ok": false, "reason": "insufficient_tokens" }

	var used_mode: String = active_bonus_mode
	var use_apex_pool: bool = (used_mode == "apex_lotto")
	var yield_mult: int = 2 if (used_mode == "double_yield" and bonus_time_left > 0.0) else 1

	var rewards: Array[Dictionary] = []
	for _i in range(prints):
		var item: Dictionary = _roll_weighted_item(APEX_LOTTO_POOL if use_apex_pool else STANDARD_LOOT_POOL)
		var item_id: String = str(item["id"])
		var final_qty: int = int(item.get("qty", 1)) * yield_mult
		if GameState != null:
			GameState.bag[item_id] = int(GameState.bag.get(item_id, 0)) + final_qty
		rewards.append({
			"id": item_id,
			"name": str(item["name"]),
			"tier": str(item["tier"]),
			"qty": final_qty,
		})

	if use_apex_pool:
		apex_lotto_batches_left = maxi(0, apex_lotto_batches_left - 1)
		if apex_lotto_batches_left <= 0:
			active_bonus_mode = ""
			if _border_sb != null:
				_border_sb.border_color = COLOR_CYAN

	# Charge Overcharge Meter (1 print = +18%, 5 prints = +72%)
	overcharge_pct = minf(100.0, overcharge_pct + (72.0 if prints == 5 else 18.0))
	var activated_mode := ""
	if overcharge_pct >= 100.0:
		overcharge_pct = 0.0
		if not forced_bonus_on_full.is_empty():
			activated_mode = forced_bonus_on_full
		else:
			activated_mode = "apex_lotto" if randf() < 0.50 else "double_yield"
		trigger_bonus_mode(activated_mode)

	if auto_save_on_print and GameState != null:
		GameState.save_game()

	last_rewards = rewards
	if activated_mode.is_empty() and AudioManager != null:
		AudioManager.play_jingle("item_get")
	_trigger_burst(COLOR_AMBER if prints == 5 else COLOR_CYAN)

	var lines: Array[String] = []
	for rw in rewards:
		lines.append("◆ [%s] %s x%d" % [str(rw["tier"]), str(rw["name"]), int(rw["qty"])])
	if is_instance_valid(_output_lbl):
		_output_lbl.text = "\n".join(lines)

	var mode_msg := " (2x DOUBLE-YIELD!)" if yield_mult == 2 else (" (APEX LOTTO!)" if use_apex_pool else "")
	_set_status("SYNTHESIZED %d ITEM BATCH%s!" % [prints, mode_msg], COLOR_EMERALD)
	_refresh_hud()
	print_completed.emit(prints, cost, rewards, used_mode)
	return {
		"ok": true,
		"rewards": rewards,
		"tokens_spent": cost,
		"used_mode": used_mode,
		"activated_mode": activated_mode,
	}


func close() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel")
	closed.emit()
	queue_free()


func _roll_weighted_item(pool: Array[Dictionary]) -> Dictionary:
	var total_w: int = 0
	for e in pool:
		total_w += maxi(1, int(e.get("weight", 1)))
	var roll: int = randi() % maxi(1, total_w)
	var acc: int = 0
	for e in pool:
		acc += maxi(1, int(e.get("weight", 1)))
		if roll < acc:
			return e
	return pool[0]


func _trigger_burst(col: Color) -> void:
	if not is_instance_valid(_burst_particles):
		return
	_burst_particles.color = col
	_burst_particles.restart()
	_burst_particles.emitting = true


func _on_tokens_changed(_new_total: int) -> void:
	_refresh_hud()


func _refresh_hud() -> void:
	var t_bal: int = GameState.game_tokens if GameState != null else 0
	if is_instance_valid(_tokens_lbl):
		_tokens_lbl.text = "◆ TOKENS: %d" % t_bal
	if is_instance_valid(_meter_bar):
		_meter_bar.value = overcharge_pct
	if is_instance_valid(_bonus_lbl):
		if active_bonus_mode == "double_yield":
			_bonus_lbl.visible = true
			_bonus_lbl.text = "✦ DOUBLE-YIELD MODE (2x ITEMS) — %.0fs LEFT!" % bonus_time_left
			_bonus_lbl.add_theme_color_override("font_color", COLOR_AMBER)
		elif active_bonus_mode == "apex_lotto":
			_bonus_lbl.visible = true
			_bonus_lbl.text = "★ APEX LOTTO ACTIVE! NEXT PRINT GUARANTEES HIGH-TIER LOOT!"
			_bonus_lbl.add_theme_color_override("font_color", COLOR_CYAN)
		else:
			_bonus_lbl.visible = true
			_bonus_lbl.text = "OVERCHARGE METER: %d%% (100%% -> Double-Yield or Apex Lotto!)" % int(round(overcharge_pct))
			_bonus_lbl.add_theme_color_override("font_color", Color(0.76, 0.88, 0.96))


func _set_status(msg: String, col: Color) -> void:
	if is_instance_valid(_status_lbl):
		_status_lbl.text = msg
		_status_lbl.add_theme_color_override("font_color", col)


func _wire_focus() -> void:
	var btns: Array[Control] = [_print1_btn, _print5_btn, _close_btn]
	UIFocusHelper.ensure_focus_mode_all(btns)
	UIFocusHelper.wire_horizontal_row(btns, true)
	UIFocusHelper.focus_first_valid(btns, 0)


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "AmberFabricatorRoot"
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.05, 0.78)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "AmberFabricatorCabinet"
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.custom_minimum_size = Vector2(348.0, 214.0)
	_border_sb = null
	_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(10, 8, true))
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	_panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)

	var title := Label.new()
	title.text = "THE AMBER FABRICATOR — PALEO-TECH LOOT PRINTER"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(title, 8, COLOR_AMBER)
	hdr.add_child(title)

	_tokens_lbl = Label.new()
	_style_label(_tokens_lbl, 8, COLOR_CYAN)
	hdr.add_child(_tokens_lbl)

	# Overcharge Meter
	_bonus_lbl = Label.new()
	_style_label(_bonus_lbl, 6, COLOR_CYAN)
	vbox.add_child(_bonus_lbl)

	_meter_bar = ProgressBar.new()
	_meter_bar.min_value = 0.0
	_meter_bar.max_value = 100.0
	_meter_bar.value = 0.0
	_meter_bar.show_percentage = false
	_meter_bar.custom_minimum_size = Vector2(0.0, 8.0)
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.10, 0.14, 0.20)
	bg_sb.border_color = COLOR_CYAN.darkened(0.35)
	bg_sb.set_border_width_all(1)
	bg_sb.anti_aliasing = false
	var fg_sb := StyleBoxFlat.new()
	fg_sb.bg_color = COLOR_AMBER
	fg_sb.anti_aliasing = false
	_meter_bar.add_theme_stylebox_override("background", bg_sb)
	_meter_bar.add_theme_stylebox_override("fill", fg_sb)
	vbox.add_child(_meter_bar)

	# Fabricated Output Tray
	var tray := PanelContainer.new()
	tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tray.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(6, 5, Color("#8C6239")))
	vbox.add_child(tray)

	_output_lbl = Label.new()
	_output_lbl.text = "Synthesize Poké Balls, Evolution Relics, Fossils, Nature Mints & Ability Patches!\nFeed 100 Tokens (x1) or 500 Tokens (x5) to begin."
	_output_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_output_lbl, 7, Color(0.90, 0.94, 0.98))
	tray.add_child(_output_lbl)

	# Action Row
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 6)
	vbox.add_child(btn_row)

	_print1_btn = Button.new()
	_print1_btn.name = "Print1Btn"
	_print1_btn.text = "PRINT x1 (100 TKN)"
	_print1_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_print1_btn.custom_minimum_size = Vector2(0.0, 22.0)
	MesozoicUIStyle.style_bronze_button(_print1_btn, pixel_font, 6, false)
	_print1_btn.pressed.connect(func() -> void: fabricate(1))
	btn_row.add_child(_print1_btn)

	_print5_btn = Button.new()
	_print5_btn.name = "Print5Btn"
	_print5_btn.text = "PRINT x5 (500 TKN)"
	_print5_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_print5_btn.custom_minimum_size = Vector2(0.0, 22.0)
	MesozoicUIStyle.style_bronze_button(_print5_btn, pixel_font, 6, true)
	_print5_btn.pressed.connect(func() -> void: fabricate(5))
	btn_row.add_child(_print5_btn)

	_close_btn = Button.new()
	_close_btn.name = "CloseBtn"
	_close_btn.text = "EXIT"
	_close_btn.custom_minimum_size = Vector2(54.0, 22.0)
	MesozoicUIStyle.style_bronze_button(_close_btn, pixel_font, 6, false, true)
	_close_btn.pressed.connect(close)
	btn_row.add_child(_close_btn)

	# Status + InputPromptPills
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	vbox.add_child(foot)

	var p_ok := InputPromptPill.new()
	p_ok.configure("ui_accept", "PRINT", COLOR_AMBER, "ENTER", "A", true, pixel_font)
	foot.add_child(p_ok)

	_status_lbl = Label.new()
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_lbl.text = "Ready to synthesize rare Paleo-Tech loot."
	_style_label(_status_lbl, 6, COLOR_CYAN)
	foot.add_child(_status_lbl)

	_burst_particles = CPUParticles2D.new()
	_burst_particles.position = Vector2(192.0, 120.0)
	_burst_particles.one_shot = true
	_burst_particles.explosiveness = 0.88
	_burst_particles.emitting = false
	_burst_particles.amount = 28
	_burst_particles.lifetime = 0.55
	_burst_particles.spread = 180.0
	_burst_particles.gravity = Vector2(0.0, 100.0)
	_burst_particles.initial_velocity_min = 42.0
	_burst_particles.initial_velocity_max = 115.0
	_burst_particles.scale_amount_min = 1.8
	_burst_particles.scale_amount_max = 3.2
	_root.add_child(_burst_particles)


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
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_stylebox_override("normal", _make_box(bg, border.darkened(0.25), 1, 3))
	btn.add_theme_stylebox_override("hover", _make_box(bg.lightened(0.10), COLOR_AMBER, 2, 3))
	btn.add_theme_stylebox_override("focus", _make_box(bg.lightened(0.14), COLOR_CYAN, 2, 3))


func _make_box(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = false
	return sb

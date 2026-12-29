class_name ExpeditionRewardPopup
extends CanvasLayer

## Gen 5 Paleo-Tech Post-Run "Keep One" & Boosted Shiny Reveal UI (res://ui/expedition_reward_popup.gd).
## Deep-Core Expeditions Reward Screen:
##  - Reveals Shiny status for all 1–4 caught expedition creatures (1/100 base, 1/25 with Shiny Charm)
##    for the first time with golden sparkle particles & ★ SHINY ★ badges.
##  - Side-by-side inspection showing sprites, stats, moves, and One-Capture-Per-Legendary lock badge.
##  - Lets player choose ONE caught creature to keep permanently (Party or AmberBox + Paleodex),
##    optionally save the Legendary Route into GameState.saved_expedition_routes (max 3),
##    restores real GameState.party, and awards Expedition Ore + BP.
##  - Wired with UIFocusHelper & InputPromptPill.

signal creature_selected(index: int)
signal reward_claimed(result: Dictionary)
signal closed

const COLOR_OBSIDIAN: Color = Color("#1A1B20")
const COLOR_CARD: Color = Color("#14151B")
const COLOR_AMBER: Color = Color("#F4A236")
const COLOR_CYAN: Color = Color("#C89B4B")
const COLOR_EMERALD: Color = Color(0.38, 0.88, 0.56, 1.0)
const COLOR_RED: Color = Color(0.92, 0.36, 0.38, 1.0)

@export var pixel_font: Font
@export var auto_save_on_claim: bool = true

var manager: ExpeditionManager = null
var summary: Dictionary = {}
var selected_index: int = -1
var save_route_checked: bool = false

var _root: Control = null
var _panel: PanelContainer = null
var _header_lbl: Label = null
var _odds_lbl: Label = null
var _cards_row: HBoxContainer = null
var _rewards_lbl: Label = null
var _card_buttons: Array[Button] = []
var _route_toggle_btn: Button = null
var _claim_btn: Button = null
var _shiny_particles: CPUParticles2D = null


func _init(exp_manager: ExpeditionManager = null, reward_data: Dictionary = {}, font: Font = null) -> void:
	manager = exp_manager
	summary = reward_data.duplicate(true)
	pixel_font = font
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	MesozoicUIStyle.push_modal_overlay(self)
	if manager != null and summary.is_empty():
		summary = manager.finalize_expedition_rewards()
	_build_ui()
	_populate_caught_cards()
	_wire_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		claim_and_close()


func select_creature(idx: int) -> bool:
	var caught: Array = summary.get("caught_creatures", [])
	if idx < 0 or idx >= caught.size():
		selected_index = -1
		_refresh_selection_visuals()
		return true
	var mon: Dictionary = caught[idx] as Dictionary
	if not bool(mon.get("can_keep", true)):
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel")
		return false
	selected_index = idx
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.0, 1.15 if bool(mon.get("is_shiny", false)) else 1.02)
	_refresh_selection_visuals()
	creature_selected.emit(selected_index)
	return true


func toggle_save_route() -> bool:
	save_route_checked = not save_route_checked
	if is_instance_valid(_route_toggle_btn):
		_route_toggle_btn.text = "[X] SAVE ROUTE" if save_route_checked else "[ ] SAVE ROUTE"
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.0, 1.10)
	return save_route_checked


func claim_and_close() -> Dictionary:
	var res: Dictionary = {}
	if manager != null:
		res = manager.claim_reward_and_exit(selected_index, save_route_checked, -1, auto_save_on_claim)
	if AudioManager != null:
		AudioManager.play_jingle("catch_success" if selected_index >= 0 else "item_get")
	reward_claimed.emit(res)
	closed.emit()
	queue_free()
	return res


func _populate_caught_cards() -> void:
	if not is_instance_valid(_cards_row):
		return
	for ch in _cards_row.get_children():
		_cards_row.remove_child(ch)
		ch.queue_free()
	_card_buttons.clear()

	var caught: Array = summary.get("caught_creatures", [])
	var any_shiny := false
	selected_index = -1

	if caught.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No Expedition creatures were caught this run.\nYour real party will be restored with Ore & BP rewards!"
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_label(empty_lbl, 7, Color(0.80, 0.88, 0.96))
		_cards_row.add_child(empty_lbl)
	else:
		for i in range(caught.size()):
			var mon: Dictionary = caught[i] as Dictionary
			var is_sh: bool = bool(mon.get("is_shiny", false))
			var can_keep: bool = bool(mon.get("can_keep", true))
			if is_sh:
				any_shiny = true
			if selected_index < 0 and can_keep:
				selected_index = i
			_cards_row.add_child(_build_reward_card(mon, i))

	if any_shiny and is_instance_valid(_shiny_particles):
		_shiny_particles.restart()
		_shiny_particles.emitting = true
		if AudioManager != null:
			AudioManager.play_jingle("level_up")

	_refresh_selection_visuals()


func _build_reward_card(mon: Dictionary, idx: int) -> PanelContainer:
	var is_sh: bool = bool(mon.get("is_shiny", false))
	var can_keep: bool = bool(mon.get("can_keep", true))
	var border_col: Color = COLOR_AMBER if is_sh else (COLOR_CYAN if can_keep else COLOR_RED)

	var card := PanelContainer.new()
	card.name = "RewardCard_%d" % idx
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(4, 4, border_col))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	card.add_child(vb)

	var top := Label.new()
	top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.text = "★ SHINY! ★" if is_sh else ("FLOOR %d" % int(mon.get("expedition_floor_caught", idx + 1)))
	_style_label(top, 6, COLOR_AMBER if is_sh else COLOR_CYAN)
	vb.add_child(top)

	var nm := Label.new()
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.text = str(mon.get("display_name", str(mon.get("species_id", "")).capitalize())).to_upper()
	_style_label(nm, 6, Color.WHITE)
	vb.add_child(nm)

	var spr := TextureRect.new()
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.custom_minimum_size = Vector2(40.0, 40.0)
	spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	FusionSpriteBuilder.apply_creature_visual(spr, mon)
	vb.add_child(spr)

	var stat_lbl := Label.new()
	stat_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stat_lbl.text = "LV.%d  HP:%d\nATK:%d SPA:%d" % [
		int(mon.get("level", 65)), int(mon.get("max_hp", 180)),
		int(mon.get("atk", 100)), int(mon.get("sp_atk", 100))
	]
	_style_label(stat_lbl, 5, Color(0.84, 0.90, 0.96))
	vb.add_child(stat_lbl)

	var btn := Button.new()
	btn.name = "KeepBtn_%d" % idx
	btn.disabled = not can_keep
	btn.text = "ALREADY CAPTURED" if not can_keep else "KEEP THIS ONE"
	btn.custom_minimum_size = Vector2(0.0, 18.0)
	_style_button(btn, Color(0.10, 0.22, 0.16) if can_keep else Color(0.22, 0.08, 0.10), border_col)
	var ci := idx
	btn.pressed.connect(func() -> void: select_creature(ci))
	vb.add_child(btn)
	_card_buttons.append(btn)

	return card


func _refresh_selection_visuals() -> void:
	for i in range(_card_buttons.size()):
		var b: Button = _card_buttons[i]
		if not is_instance_valid(b) or b.disabled:
			continue
		var is_sel := (i == selected_index)
		b.text = "✓ KEEPING" if is_sel else "KEEP THIS ONE"
		b.add_theme_stylebox_override("normal", _make_box(
			Color(0.22, 0.18, 0.04) if is_sel else Color(0.10, 0.18, 0.22),
			COLOR_AMBER if is_sel else COLOR_CYAN,
			2 if is_sel else 1, 2
		))


func _wire_focus() -> void:
	var row_btns: Array[Control] = []
	for b in _card_buttons:
		if is_instance_valid(b) and not b.disabled:
			row_btns.append(b)
	var foot_btns: Array[Control] = []
	if is_instance_valid(_route_toggle_btn) and _route_toggle_btn.visible:
		foot_btns.append(_route_toggle_btn)
	if is_instance_valid(_claim_btn):
		foot_btns.append(_claim_btn)
	UIFocusHelper.ensure_focus_mode_all(row_btns)
	UIFocusHelper.ensure_focus_mode_all(foot_btns)
	UIFocusHelper.wire_horizontal_row(row_btns, true)
	UIFocusHelper.wire_horizontal_row(foot_btns, true)
	if not row_btns.is_empty() and not foot_btns.is_empty():
		for b in row_btns:
			b.focus_neighbor_bottom = foot_btns[0].get_path()
		for fb in foot_btns:
			fb.focus_neighbor_top = row_btns[0].get_path()
	if not row_btns.is_empty():
		row_btns[0].grab_focus()
	elif is_instance_valid(_claim_btn):
		_claim_btn.grab_focus()


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "ExpeditionRewardRoot"
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.05, 0.84)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "ExpeditionRewardPanel"
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.custom_minimum_size = Vector2(368.0, 224.0)
	_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(10, 8, true))
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	_panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)

	var is_win := bool(summary.get("victory", false))
	_header_lbl = Label.new()
	_header_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_lbl.text = "EXPEDITION COMPLETE — KEEP ONE CREATURE!" if is_win else "OUT OF AMBER HEARTS — KEEP ONE CATCH!"
	_style_label(_header_lbl, 8, COLOR_AMBER if is_win else COLOR_CYAN)
	hdr.add_child(_header_lbl)

	var odds_denom := int(summary.get("shiny_odds_denominator", 100))
	_odds_lbl = Label.new()
	_odds_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_odds_lbl.text = "✦ PRISMATIC RESONANCE: PEAK" if odds_denom <= 512 else "✦ PRISMATIC RESONANCE: HIGH"
	_style_label(_odds_lbl, 6, COLOR_EMERALD)
	hdr.add_child(_odds_lbl)

	_cards_row = HBoxContainer.new()
	_cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cards_row.add_theme_constant_override("separation", 4)
	vbox.add_child(_cards_row)

	_rewards_lbl = Label.new()
	_rewards_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rewards_lbl.text = "REWARDS:  +%d EXPEDITION ORE   |   +%d BP   |   REAL PARTY RESTORED" % [
		int(summary.get("ore_earned", 0)),
		int(summary.get("bp_earned", 0)),
	]
	_style_label(_rewards_lbl, 6, COLOR_CYAN)
	vbox.add_child(_rewards_lbl)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	vbox.add_child(foot)

	var p_ok := InputPromptPill.new()
	p_ok.configure("ui_accept", "SELECT / CLAIM", COLOR_AMBER, "ENTER", "A", true, pixel_font)
	foot.add_child(p_ok)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp)

	_route_toggle_btn = Button.new()
	_route_toggle_btn.name = "SaveRouteButton"
	_route_toggle_btn.text = "[ ] SAVE ROUTE"
	_route_toggle_btn.visible = bool(summary.get("can_save_route", false))
	_route_toggle_btn.custom_minimum_size = Vector2(78.0, 18.0)
	MesozoicUIStyle.style_bronze_button(_route_toggle_btn, pixel_font, 6, false)
	_route_toggle_btn.pressed.connect(toggle_save_route)
	foot.add_child(_route_toggle_btn)

	_claim_btn = Button.new()
	_claim_btn.name = "ClaimRewardButton"
	_claim_btn.text = "CLAIM & RESTORE PARTY"
	_claim_btn.custom_minimum_size = Vector2(114.0, 18.0)
	MesozoicUIStyle.style_bronze_button(_claim_btn, pixel_font, 6, true)
	_claim_btn.pressed.connect(claim_and_close)
	foot.add_child(_claim_btn)

	_shiny_particles = CPUParticles2D.new()
	_shiny_particles.position = Vector2(192.0, 108.0)
	_shiny_particles.one_shot = true
	_shiny_particles.explosiveness = 0.85
	_shiny_particles.emitting = false
	_shiny_particles.amount = 36
	_shiny_particles.lifetime = 0.75
	_shiny_particles.spread = 180.0
	_shiny_particles.gravity = Vector2(0.0, 60.0)
	_shiny_particles.initial_velocity_min = 48.0
	_shiny_particles.initial_velocity_max = 128.0
	_shiny_particles.scale_amount_min = 2.0
	_shiny_particles.scale_amount_max = 3.6
	_shiny_particles.color = COLOR_AMBER
	_root.add_child(_shiny_particles)


func _style_label(lbl: Label, size: int, col: Color) -> void:
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", col)
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)


func _style_button(btn: Button, bg: Color, border: Color) -> void:
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.add_theme_font_size_override("font_size", 6)
	btn.add_theme_color_override("font_color", Color.WHITE)
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_stylebox_override("normal", _make_box(bg, border.darkened(0.25), 1, 2))
	btn.add_theme_stylebox_override("hover", _make_box(bg.lightened(0.12), COLOR_AMBER, 2, 2))
	btn.add_theme_stylebox_override("focus", _make_box(bg.lightened(0.16), COLOR_CYAN, 2, 2))
	btn.add_theme_stylebox_override("disabled", _make_box(Color(0.14, 0.08, 0.10, 0.8), COLOR_RED.darkened(0.35), 1, 2))


func _make_box(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = false
	return sb

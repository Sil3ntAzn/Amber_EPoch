class_name ExpeditionDraftPopup
extends CanvasLayer

## Gen 5 Paleo-Tech Solo Rental Draft UI (res://ui/expedition_draft_popup.gd).
## Deep-Core Expeditions — 3 rounds of 3 randomized Lv. 65 Rental Creatures:
##  - Shows sprite, typing badges, role badge (STRIKER / TANK / SUPPORT / PIVOT),
##    ability, and all 4 real-time moves for each candidate.
##  - Updates the bottom 3-slot solo squad bar live and emits draft_completed(squad).
##  - Wired with UIFocusHelper and InputPromptPill for keyboard & gamepad play.

signal rental_picked(round_index: int, creature: Dictionary)
signal draft_completed(squad: Array)
signal cancelled

const COLOR_OBSIDIAN: Color = Color("#1A1B20")
const COLOR_CARD: Color = Color("#14151B")
const COLOR_AMBER: Color = Color("#F4A236")
const COLOR_CYAN: Color = Color("#C89B4B")
const COLOR_EMERALD: Color = Color(0.38, 0.88, 0.56, 1.0)

const ROLE_COLORS: Dictionary = {
	"STRIKER": Color(1.0, 0.42, 0.24),
	"TANK":    Color(0.36, 0.78, 1.0),
	"SUPPORT": Color(0.34, 0.94, 0.58),
	"PIVOT":   Color(1.0, 0.82, 0.24),
	"FUSION":  Color(0.88, 0.46, 1.0),
}

@export var pixel_font: Font

var manager: ExpeditionManager = null
var current_round: int = 0

var _root: Control = null
var _panel: PanelContainer = null
var _round_lbl: Label = null
var _target_lbl: Label = null
var _cards_row: HBoxContainer = null
var _squad_lbl: Label = null
var _card_buttons: Array[Button] = []
var _cancel_btn: Button = null


func _init(exp_manager: ExpeditionManager = null, font: Font = null) -> void:
	manager = exp_manager
	pixel_font = font
	layer = 88
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	MesozoicUIStyle.push_modal_overlay(self)
	if manager == null:
		manager = ExpeditionManager.new()
		manager.begin_expedition()
	_build_ui()
	_render_round(0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancel_draft()


func pick_choice(choice_idx: int) -> Dictionary:
	if manager == null:
		return { "ok": false, "reason": "no_manager" }
	var res: Dictionary = manager.select_draft_rental(current_round, choice_idx)
	if not bool(res.get("ok", false)):
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel")
		return res

	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.0, 1.08 + float(current_round) * 0.08)

	var picked: Dictionary = res["creature"] as Dictionary
	rental_picked.emit(current_round, picked)

	if bool(res.get("draft_complete", false)):
		if AudioManager != null:
			AudioManager.play_jingle("item_get")
		draft_completed.emit(manager.rental_squad.duplicate(true))
		queue_free()
		return res

	current_round += 1
	_render_round(current_round)
	return res


func cancel_draft() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel")
	if GameState != null and GameState.is_expedition_run_active:
		GameState.restore_expedition_party_backup()
	if manager != null:
		manager.run_active = false
	cancelled.emit()
	queue_free()


func _render_round(round_idx: int) -> void:
	current_round = round_idx
	if is_instance_valid(_round_lbl):
		_round_lbl.text = "DEEP-CORE RENTAL DRAFT — SLOT %d / 3" % (round_idx + 1)
	if is_instance_valid(_target_lbl) and manager != null:
		var leg_type := str(manager.target_legendary_meta.get("primary_type", "???")).to_upper()
		_target_lbl.text = "APEX LAIR SIGNAL: [%s]" % leg_type

	if is_instance_valid(_squad_lbl) and manager != null:
		var slots: Array[String] = []
		for i in range(ExpeditionManager.SQUAD_SLOTS):
			if i < manager.rental_squad.size():
				var m: Dictionary = manager.rental_squad[i]
				slots.append("[%d] %s" % [i + 1, str(m.get("display_name", str(m.get("species_id", "?")).capitalize()))])
			else:
				slots.append("[%d] ---" % (i + 1))
		_squad_lbl.text = "SOLO SQUAD:  " + "   |   ".join(slots)

	if not is_instance_valid(_cards_row) or manager == null:
		return
	for ch in _cards_row.get_children():
		_cards_row.remove_child(ch)
		ch.queue_free()
	_card_buttons.clear()

	var choices: Array[Dictionary] = manager.get_draft_choices(round_idx)
	for i in range(choices.size()):
		var mon: Dictionary = choices[i]
		var card := _build_rental_card(mon, i)
		_cards_row.add_child(card)

	var nav: Array[Control] = []
	for b in _card_buttons:
		nav.append(b)
	UIFocusHelper.ensure_focus_mode_all(nav)
	UIFocusHelper.wire_horizontal_row(nav, true)
	if is_instance_valid(_cancel_btn):
		for b in nav:
			b.focus_neighbor_bottom = _cancel_btn.get_path()
		if not nav.is_empty():
			_cancel_btn.focus_neighbor_top = nav[0].get_path()
	UIFocusHelper.focus_first_valid(nav, 0)


func _build_rental_card(mon: Dictionary, idx: int) -> PanelContainer:
	var role: String = str(mon.get("expedition_role", "STRIKER")).to_upper()
	var role_col: Color = ROLE_COLORS.get(role, COLOR_AMBER) as Color

	var card := PanelContainer.new()
	card.name = "RentalCard_%d" % idx
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(5, 5, role_col.darkened(0.18)))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	card.add_child(vb)

	# Role + Name
	var role_lbl := Label.new()
	role_lbl.text = "◆ %s  |  LV.%d" % [role, int(mon.get("level", 65))]
	role_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(role_lbl, 6, role_col)
	vb.add_child(role_lbl)

	var name_lbl := Label.new()
	name_lbl.text = str(mon.get("display_name", str(mon.get("species_id", "")).capitalize())).to_upper()
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(name_lbl, 7, Color.WHITE)
	vb.add_child(name_lbl)

	# Sprite Preview
	var spr := TextureRect.new()
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.custom_minimum_size = Vector2(44.0, 44.0)
	spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	FusionSpriteBuilder.apply_creature_visual(spr, mon)
	vb.add_child(spr)

	# Types & Ability
	var t_strs: Array[String] = []
	for t in mon.get("types", ["Normal"]):
		t_strs.append(str(t).to_upper())
	var type_lbl := Label.new()
	type_lbl.text = "/".join(t_strs) + "  •  " + str(mon.get("ability", "none")).replace("_", " ").to_upper()
	type_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	type_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(type_lbl, 5, COLOR_CYAN)
	vb.add_child(type_lbl)

	# 4 Moves list
	var m_lines: Array[String] = []
	for m_id in mon.get("moves", []):
		var mv := MoveDatabase.get_move(str(m_id))
		if mv != null:
			m_lines.append("• %s (%s)" % [mv.display_name, mv.element_type.left(3).to_upper()])
		else:
			m_lines.append("• %s" % str(m_id).replace("_", " ").capitalize())
	var moves_lbl := Label.new()
	moves_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	moves_lbl.text = "\n".join(m_lines)
	_style_label(moves_lbl, 5, Color(0.84, 0.90, 0.96))
	vb.add_child(moves_lbl)

	# Draft Select Button
	var btn := Button.new()
	btn.name = "DraftPickBtn_%d" % idx
	btn.text = "DRAFT SLOT %d" % (current_round + 1)
	btn.custom_minimum_size = Vector2(0.0, 18.0)
	MesozoicUIStyle.style_bronze_button(btn, pixel_font, 6, true)
	var ci := idx
	btn.pressed.connect(func() -> void: pick_choice(ci))
	btn.focus_entered.connect(func() -> void:
		if AudioManager != null:
			AudioManager.play_sfx("ui_cursor", 0.0, 1.06)
	)
	vb.add_child(btn)
	_card_buttons.append(btn)

	return card


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "ExpeditionDraftRoot"
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.05, 0.80)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "ExpeditionDraftPanel"
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.custom_minimum_size = Vector2(368.0, 226.0)
	_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(10, 8, true))
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	_panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)

	_round_lbl = Label.new()
	_round_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(_round_lbl, 8, COLOR_AMBER)
	hdr.add_child(_round_lbl)

	_target_lbl = Label.new()
	_target_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label(_target_lbl, 7, COLOR_CYAN)
	hdr.add_child(_target_lbl)

	_cards_row = HBoxContainer.new()
	_cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cards_row.add_theme_constant_override("separation", 5)
	vbox.add_child(_cards_row)

	var dock := PanelContainer.new()
	dock.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(6, 4, Color("#8C6239")))
	vbox.add_child(dock)

	_squad_lbl = Label.new()
	_squad_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_squad_lbl, 6, COLOR_EMERALD)
	dock.add_child(_squad_lbl)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	vbox.add_child(foot)

	var pick_pill := InputPromptPill.new()
	pick_pill.configure("ui_accept", "DRAFT", COLOR_AMBER, "ENTER", "A", true, pixel_font)
	foot.add_child(pick_pill)

	var back_pill := InputPromptPill.new()
	back_pill.configure("ui_cancel", "ABORT", COLOR_CYAN, "ESC", "B", true, pixel_font)
	foot.add_child(back_pill)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp)

	_cancel_btn = Button.new()
	_cancel_btn.text = "ABORT"
	_cancel_btn.custom_minimum_size = Vector2(54.0, 16.0)
	MesozoicUIStyle.style_bronze_button(_cancel_btn, pixel_font, 6, false, true)
	_cancel_btn.pressed.connect(cancel_draft)
	foot.add_child(_cancel_btn)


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


func _make_box(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = false
	return sb

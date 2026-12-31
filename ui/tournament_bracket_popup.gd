class_name TournamentBracketPopup
extends CanvasLayer

## Carved-Basalt & Aged-Bronze Catch & Evolve / Warden Cup Knockout Bracket UI
## (res://ui/tournament_bracket_popup.gd).
## Displays the 8-trainer single-elimination knockout bracket (Quarterfinals -> Semifinals ->
## Grand Finals -> Champion) with crisp pixel sprites, active round indicator, Catch & Evolve
## squad strip, and strict non-destructive party backup/restore via BattleTowerManager.

signal match_launch_requested(battle_context: Dictionary)
signal closed

@export var pixel_font: Font
@export var title_font: Font

var tower_manager: BattleTowerManager = null
var _owns_manager: bool = false

var _title_lbl: Label = null
var _round_pill_lbl: Label = null
var _squad_lbl: Label = null
var _bracket_canvas: _BracketTreeCanvas = null
var _launch_btn: Button = null
var _status_lbl: Label = null


func _ready() -> void:
	layer = 86
	process_mode = Node.PROCESS_MODE_ALWAYS
	MesozoicUIStyle.push_modal_overlay(self)
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	if title_font == null:
		title_font = MesozoicUIStyle.get_title_font()
	if tower_manager == null:
		tower_manager = BattleTowerManager.new()
		add_child(tower_manager)
		_owns_manager = true
		tower_manager.start_catch_and_evolve_tournament("singles_1v1", false)
	_build_ui()
	refresh_bracket()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		abort_and_close()
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			if is_instance_valid(_launch_btn) and not _launch_btn.disabled:
				get_viewport().set_input_as_handled()
				_launch_btn.pressed.emit()


func abort_and_close() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
	if is_instance_valid(tower_manager) and tower_manager.tournament_active:
		tower_manager.abort_warden_tournament(false)
	closed.emit()
	queue_free()


func _build_ui() -> void:
	var root := Control.new()
	root.name = "CatchEvolveBracketRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	MesozoicUIStyle.apply_theme(root)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	MesozoicUIStyle.attach_modal_scrim(root, self, 0.80)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	root.add_child(margin)

	var panel := PanelContainer.new()
	panel.name = "TournamentBracketFrame"
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(7, 6, false))
	margin.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)

	# Header Row
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 5)
	vb.add_child(hdr)

	var bar := ColorRect.new()
	bar.custom_minimum_size = Vector2(2.0, 12.0)
	bar.color = MesozoicUIStyle.COL_AMBER_GOLD
	hdr.add_child(bar)

	_title_lbl = Label.new()
	_title_lbl.text = "CATCH & EVOLVE · KNOCKOUT TOURNAMENT"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_lbl(_title_lbl, 8, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	hdr.add_child(_title_lbl)

	var rpill := PanelContainer.new()
	rpill.add_theme_stylebox_override("panel", MesozoicUIStyle.make_flat_style(Color("#2D2111"), MesozoicUIStyle.COL_AMBER_GOLD, 1, 2, 5, 1))
	_round_pill_lbl = Label.new()
	_round_pill_lbl.text = "ROUND 1 · QUARTERFINALS"
	_style_lbl(_round_pill_lbl, 5, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	rpill.add_child(_round_pill_lbl)
	hdr.add_child(rpill)

	var exit_btn := Button.new()
	exit_btn.text = "RETIRE [ESC]"
	MesozoicUIStyle.style_bronze_button(exit_btn, pixel_font, 5, false, true)
	exit_btn.pressed.connect(abort_and_close)
	hdr.add_child(exit_btn)

	# Active Catch & Evolve Squad Strip
	var sq_bar := PanelContainer.new()
	sq_bar.add_theme_stylebox_override("panel", MesozoicUIStyle.make_flat_style(Color("#121318"), MesozoicUIStyle.COL_BRONZE_DIM, 1, 2, 6, 2))
	vb.add_child(sq_bar)

	_squad_lbl = Label.new()
	_squad_lbl.text = "ACTIVE SQUAD (LV.50 NORMALIZED · PARTY SAFELY BACKED UP)"
	_style_lbl(_squad_lbl, 5, MesozoicUIStyle.COL_CREAM_TEXT, false)
	sq_bar.add_child(_squad_lbl)

	# Recessed Bracket Tree Viewport
	var tray := PanelContainer.new()
	tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tray.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(4, 4, MesozoicUIStyle.COL_BRONZE_BORDER))
	vb.add_child(tray)

	_bracket_canvas = _BracketTreeCanvas.new()
	_bracket_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bracket_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bracket_canvas.pixel_font = pixel_font
	_bracket_canvas.title_font = title_font
	tray.add_child(_bracket_canvas)

	# Footer Action Bar
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	vb.add_child(foot)

	_status_lbl = Label.new()
	_status_lbl.text = "Win each bout to draft 1 opponent species & evolve your lead starter! Party auto-restores on exit."
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_lbl(_status_lbl, 5, MesozoicUIStyle.COL_MUTED_SAND, false)
	foot.add_child(_status_lbl)

	_launch_btn = Button.new()
	_launch_btn.name = "LaunchTournamentMatchBtn"
	_launch_btn.text = "ENTER MATCH [E]"
	_launch_btn.custom_minimum_size = Vector2(78.0, 16.0)
	MesozoicUIStyle.style_bronze_button(_launch_btn, title_font, 6, true)
	_launch_btn.pressed.connect(_on_launch_pressed)
	foot.add_child(_launch_btn)
	_launch_btn.grab_focus()


func refresh_bracket() -> void:
	if not is_instance_valid(tower_manager):
		return
	var is_ce := tower_manager.is_catch_evolve_mode
	if is_instance_valid(_title_lbl):
		_title_lbl.text = "CATCH & EVOLVE · KNOCKOUT TOURNAMENT" if is_ce else "WARDEN CUP · 8-TRAINER KNOCKOUT"
	var rnames := ["", "QUARTERFINALS", "SEMIFINALS", "GRAND FINALS"]
	var ridx := clampi(tower_manager.tournament_round, 1, 3)
	if is_instance_valid(_round_pill_lbl):
		_round_pill_lbl.text = "ROUND %d/3 · %s" % [ridx, rnames[ridx]]

	if is_instance_valid(_squad_lbl) and GameState != null:
		var parts: Array[String] = []
		for i in range(GameState.party.size()):
			var m: Dictionary = GameState.party[i]
			parts.append("[%d] %s LV.%d" % [i + 1, str(m.get("display_name", "?")).to_upper(), int(m.get("level", 50))])
		var suffix := " · " + tower_manager.catch_evolve_roster_log[-1] if not tower_manager.catch_evolve_roster_log.is_empty() else " · PARTY BACKUP SAFE"
		_squad_lbl.text = "SQUAD: " + "  |  ".join(parts) + suffix

	if is_instance_valid(_bracket_canvas):
		_bracket_canvas.current_round = ridx
		_bracket_canvas.initial_entrants = tower_manager.tournament_initial_bracket.duplicate(true)
		_bracket_canvas.entrants = tower_manager.tournament_entrants.duplicate(true)
		_bracket_canvas.queue_redraw()


func _on_launch_pressed() -> void:
	if not is_instance_valid(tower_manager):
		return
	var ctx := tower_manager.prepare_warden_tournament_round()
	if ctx.is_empty():
		return
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
	match_launch_requested.emit(ctx)


func _style_lbl(lbl: Label, sz: int, col: Color, is_title: bool) -> void:
	lbl.add_theme_font_override("font", title_font if is_title else pixel_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.025, 0.04, 0.88))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)


class _BracketTreeCanvas extends Control:
	var current_round: int = 1
	var initial_entrants: Array[Dictionary] = []
	var entrants: Array[Dictionary] = []
	var pixel_font: Font = null
	var title_font: Font = null

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 40.0 or h < 40.0:
			return
		var f_body := pixel_font if pixel_font != null else ThemeDB.fallback_font
		var f_title := title_font if title_font != null else f_body

		# Subtle dark stone column headers
		var cols: Array[String] = ["QUARTERFINALS", "SEMIFINALS", "GRAND FINALS", "CHAMPION"]
		var xs: Array[float] = [6.0, w * 0.27, w * 0.53, w * 0.77]
		var box_w: float = w * 0.22
		for ci in range(4):
			var col_c := MesozoicUIStyle.COL_AMBER_BRIGHT if (ci + 1 == current_round) else MesozoicUIStyle.COL_MUTED_SAND
			draw_string(f_title, Vector2(xs[ci], 11.0), cols[ci], HORIZONTAL_ALIGNMENT_LEFT, int(box_w + 16.0), 5, col_c)

		# Always preserve the exact 8 Quarterfinalists in Column 1!
		var qf_slots: Array[Dictionary] = initial_entrants if initial_entrants.size() >= 8 else entrants
		if qf_slots.size() < 8:
			var fallback_names := ["Aurora", "Warden Monty", "Warden Winnie", "Warden Hector", "Rival Rory", "Warden Agatha", "Warden Marina", "Warden Ramona"]
			qf_slots = []
			for i in range(8):
				qf_slots.append({ "name": fallback_names[i], "is_player": i == 0 })

		var top_y: float = 18.0
		var usable_h: float = h - 22.0
		var slot_h: float = 13.0
		var qf_ys: Array[float] = []
		for i in range(8):
			var cy := top_y + (float(i) + 0.5) * (usable_h / 8.0)
			qf_ys.append(cy)
			var ent: Dictionary = qf_slots[i]
			var is_p := bool(ent.get("is_player", false))
			var is_opp := (current_round == 1 and i == 1)
			var is_elim := (current_round >= 2 and (i % 2 == 1))
			_draw_seed_box(Vector2(xs[0], cy - slot_h * 0.5), Vector2(box_w, slot_h), str(ent.get("name", "?")), is_p, is_opp, is_elim, f_body)

		# Semifinal nodes (4) + bronze connectors
		var sf_ys: Array[float] = []
		for si in range(4):
			var y0 := qf_ys[si * 2]
			var y1 := qf_ys[si * 2 + 1]
			var ym := (y0 + y1) * 0.5
			sf_ys.append(ym)
			var line_col := MesozoicUIStyle.COL_AMBER_GOLD if (si == 0 and current_round >= 2) else MesozoicUIStyle.COL_BRONZE_BORDER
			var mid_x := xs[0] + box_w + (xs[1] - (xs[0] + box_w)) * 0.5
			draw_line(Vector2(xs[0] + box_w, y0), Vector2(mid_x, y0), line_col, 1.0)
			draw_line(Vector2(xs[0] + box_w, y1), Vector2(mid_x, y1), line_col, 1.0)
			draw_line(Vector2(mid_x, y0), Vector2(mid_x, y1), line_col, 1.0)
			draw_line(Vector2(mid_x, ym), Vector2(xs[1], ym), line_col, 1.0)

			var sf_name := "TBD"
			var is_p := false
			var is_opp := false
			if current_round >= 2 and si < entrants.size():
				sf_name = str(entrants[si].get("name", "TBD"))
				is_p = bool(entrants[si].get("is_player", false))
				is_opp = (current_round == 2 and si == 1)
			elif current_round >= 2:
				sf_name = str(qf_slots[si * 2].get("name", "TBD"))
			_draw_seed_box(Vector2(xs[1], ym - slot_h * 0.5), Vector2(box_w, slot_h), sf_name, is_p, is_opp, false, f_body)

		# Grand Finals nodes (2) + connectors
		var gf_ys: Array[float] = []
		for gi in range(2):
			var y0 := sf_ys[gi * 2]
			var y1 := sf_ys[gi * 2 + 1]
			var ym := (y0 + y1) * 0.5
			gf_ys.append(ym)
			var line_col := MesozoicUIStyle.COL_AMBER_GOLD if (gi == 0 and current_round >= 3) else MesozoicUIStyle.COL_BRONZE_BORDER
			var mid_x := xs[1] + box_w + (xs[2] - (xs[1] + box_w)) * 0.5
			draw_line(Vector2(xs[1] + box_w, y0), Vector2(mid_x, y0), line_col, 1.0)
			draw_line(Vector2(xs[1] + box_w, y1), Vector2(mid_x, y1), line_col, 1.0)
			draw_line(Vector2(mid_x, y0), Vector2(mid_x, y1), line_col, 1.0)
			draw_line(Vector2(mid_x, ym), Vector2(xs[2], ym), line_col, 1.0)

			var gf_name := "TBD"
			var is_p := false
			var is_opp := false
			if current_round >= 3 and gi < entrants.size():
				gf_name = str(entrants[gi].get("name", "TBD"))
				is_p = bool(entrants[gi].get("is_player", false))
				is_opp = (current_round == 3 and gi == 1)
			_draw_seed_box(Vector2(xs[2], ym - slot_h * 0.5), Vector2(box_w, slot_h), gf_name, is_p, is_opp, false, f_body)

		# Champion Trophy Pedestal (1)
		var ch_y := (gf_ys[0] + gf_ys[1]) * 0.5
		var mid_x2 := xs[2] + box_w + (xs[3] - (xs[2] + box_w)) * 0.5
		draw_line(Vector2(xs[2] + box_w, gf_ys[0]), Vector2(mid_x2, gf_ys[0]), MesozoicUIStyle.COL_BRONZE_BORDER, 1.0)
		draw_line(Vector2(xs[2] + box_w, gf_ys[1]), Vector2(mid_x2, gf_ys[1]), MesozoicUIStyle.COL_BRONZE_BORDER, 1.0)
		draw_line(Vector2(mid_x2, gf_ys[0]), Vector2(mid_x2, gf_ys[1]), MesozoicUIStyle.COL_BRONZE_BORDER, 1.0)
		draw_line(Vector2(mid_x2, ch_y), Vector2(xs[3], ch_y), MesozoicUIStyle.COL_AMBER_GOLD, 1.0)
		var champ_rect := Rect2(Vector2(xs[3], ch_y - 16.0), Vector2(w - xs[3] - 6.0, 32.0))
		draw_rect(champ_rect, Color("#241C12"), true)
		draw_rect(champ_rect, MesozoicUIStyle.COL_AMBER_GOLD, false, 1.0)
		draw_string(f_title, Vector2(champ_rect.position.x + 3.0, champ_rect.position.y + 11.0), "★ CUP TROPHY", HORIZONTAL_ALIGNMENT_LEFT, int(champ_rect.size.x - 6.0), 5, MesozoicUIStyle.COL_AMBER_BRIGHT)
		draw_string(f_body, Vector2(champ_rect.position.x + 3.0, champ_rect.position.y + 21.0), "+20 BP · EVOLVE", HORIZONTAL_ALIGNMENT_LEFT, int(champ_rect.size.x - 6.0), 4, MesozoicUIStyle.COL_CREAM_TEXT)
		draw_string(f_body, Vector2(champ_rect.position.x + 3.0, champ_rect.position.y + 28.0), "SECRET BASE CUP", HORIZONTAL_ALIGNMENT_LEFT, int(champ_rect.size.x - 6.0), 4, MesozoicUIStyle.COL_MUTED_SAND)

	func _draw_seed_box(pos: Vector2, sz: Vector2, label_txt: String, is_player: bool, is_next_opp: bool, is_elim: bool, font: Font) -> void:
		var r := Rect2(pos, sz)
		var bg := Color("#2B2113") if is_player else (Color("#2B181A") if is_next_opp else (Color("#121318") if is_elim else Color("#1A1B20")))
		var bd := MesozoicUIStyle.COL_AMBER_GOLD if is_player else (Color("#E05A48") if is_next_opp else (Color("#3A342E") if is_elim else MesozoicUIStyle.COL_BRONZE_BORDER))
		var tc := MesozoicUIStyle.COL_AMBER_BRIGHT if is_player else (Color("#FFA090") if is_next_opp else (Color("#64605C") if is_elim else MesozoicUIStyle.COL_CREAM_TEXT))
		draw_rect(r, bg, true)
		draw_rect(r, bd, false, 1.0)
		var tag := ("★ " + label_txt) if is_player else (("VS " + label_txt) if is_next_opp else label_txt)
		draw_string(font, Vector2(pos.x + 3.0, pos.y + sz.y - 3.0), tag.to_upper().left(14), HORIZONTAL_ALIGNMENT_LEFT, int(sz.x - 6.0), 5, tc)

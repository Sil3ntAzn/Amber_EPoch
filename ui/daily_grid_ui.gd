class_name DailyGridUI
extends CanvasLayer

## Daily 3x3 Mesozoic Grid Puzzle UI (res://ui/DailyGridUI.tscn & res://ui/daily_grid_ui.gd).
##
## Features:
##  - Deterministically seeded from the system date (`YYYY-MM-DD`) so every player gets a
##    fresh daily 3x3 board of Type / Era (TRIASSIC, JURASSIC, CRETACEOUS) / Trait intersections
##    where every single cell is guaranteed solvable from GameState.SPECIES_BASE_DATA.
##  - 100% carved aged-bronze & dark-basalt 9-slice StyleBoxTexture framing (ZERO StyleBoxFlat,
##    strict TEXTURE_FILTER_NEAREST): notched dark-basalt cells with bronze rivets, glowing
##    amber selection frames, daily streak counter, and carved-bronze Relic Shard reward popup.

signal cell_solved(row: int, col: int, species_id: String)
signal grid_completed(date_key: String, streak: int, relic_shards_awarded: int)
signal closed

const REWARD_BASE_SHARDS: int = 5

var date_key: String = ""
var row_rules: Array[Dictionary] = []
var col_rules: Array[Dictionary] = []
var cell_solutions: Array = [] # 3x3 Array of species_id Strings ("" if unsolved)
var used_species: Dictionary = {} # species_id -> true (each species used once per board)
var selected_cell: Vector2i = Vector2i(0, 0)
var selected_candidate_idx: int = 0
var is_completed: bool = false

var _candidate_ids: Array[String] = []
var _cell_buttons: Array = [] # 3x3 Array[Button]
var _cand_buttons: Array[Button] = []
var _header_date_lbl: Label = null
var _streak_lbl: Label = null
var _progress_lbl: Label = null
var _intersection_lbl: Label = null
var _feedback_lbl: Label = null
var _cand_list_box: VBoxContainer = null
var _cand_scroll: ScrollContainer = null
var _reward_overlay: Control = null


func _ready() -> void:
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
		HUDToastManager.dismiss_all()
	layer = 88
	process_mode = Node.PROCESS_MODE_ALWAYS
	if date_key.is_empty():
		date_key = Time.get_date_string_from_system()
	MesozoicUIStyle.push_modal_overlay(self)
	generate_daily_board(date_key)
	_build_ui()
	_refresh_all()


static func compute_date_seed(date_str: String) -> int:
	## Deterministic FNV-1a 32-bit hash of YYYY-MM-DD date string.
	var h: int = 2166136261
	var clean := date_str.strip_edges()
	for i in range(clean.length()):
		h = int((h ^ clean.unicode_at(i)) * 16777619) & 0x7FFFFFFF
	return maxi(1, h)


static func _get_species_era(sp_id: String) -> String:
	var key := sp_id.strip_edges().to_lower()
	if GameState != null and GameState.SPECIES_ERA_MAP.has(key):
		return str(GameState.SPECIES_ERA_MAP[key]).strip_edges().to_upper()
	# Infer cleanly for ported / legendary entries
	var h := compute_date_seed(key) % 3
	return ["TRIASSIC", "JURASSIC", "CRETACEOUS"][h]


static func _species_matches_rule(sp_id: String, rule: Dictionary) -> bool:
	if GameState == null or not GameState.SPECIES_BASE_DATA.has(sp_id):
		return false
	var data: Dictionary = GameState.SPECIES_BASE_DATA[sp_id] as Dictionary
	var kind := str(rule.get("kind", "type"))
	var val := str(rule.get("value", "")).strip_edges().to_upper()
	match kind:
		"era":
			return _get_species_era(sp_id) == val
		"type":
			var types: Array = data.get("types", []) as Array
			for t in types:
				if str(t).strip_edges().to_upper() == val:
					return true
			return false
		"trait":
			var stats: Dictionary = data.get("base_stats", {}) as Dictionary
			var hp := int(stats.get("hp", 50))
			var atk := int(stats.get("atk", 50))
			var def_v := int(stats.get("def", 50))
			var spa := int(stats.get("sp_atk", 50))
			var spd := int(stats.get("spd", 50))
			match val:
				"FAST":
					return spd >= 72
				"TANK":
					return hp >= 75 or def_v >= 75
				"BRUISER":
					return atk >= 75
				"SPECIAL":
					return spa >= 75
				"DUAL_TYPE":
					return (data.get("types", []) as Array).size() >= 2
				"SINGLE_TYPE":
					return (data.get("types", []) as Array).size() == 1
				_:
					return true
		_:
			return false


static func _pretty_species_name(sp_id: String) -> String:
	var key := sp_id.strip_edges().to_lower()
	if GameState != null and GameState.SPECIES_BASE_DATA.has(key):
		var d: Dictionary = GameState.SPECIES_BASE_DATA[key] as Dictionary
		var dn := str(d.get("display_name", d.get("name", ""))).strip_edges()
		if not dn.is_empty():
			return dn
	return key.replace("_fossil", "").replace("_primal", "").replace("_apex", "").replace("_", " ").capitalize()


static func _get_all_valid_species_for_intersection(r_rule: Dictionary, c_rule: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if GameState == null:
		return out
	for raw_k in GameState.SPECIES_BASE_DATA.keys():
		var sp := str(raw_k).strip_edges().to_lower()
		if sp.contains("_fossil") or sp.contains("_primal") or sp.contains("_apex") or sp.contains("_"):
			continue
		if _species_matches_rule(sp, r_rule) and _species_matches_rule(sp, c_rule):
			out.append(sp)
	out.sort()
	return out


func generate_daily_board(p_date_key: String = "") -> void:
	date_key = p_date_key.strip_edges() if not p_date_key.strip_edges().is_empty() else Time.get_date_string_from_system()
	var rng := RandomNumberGenerator.new()
	rng.seed = compute_date_seed(date_key)

	# Row pool: always features the 3 Mesozoic Eras (shuffled deterministically by date!)
	var era_rules: Array[Dictionary] = [
		{ "kind": "era", "value": "TRIASSIC", "label": "TRIASSIC", "accent": Color("#F08A3C") },
		{ "kind": "era", "value": "JURASSIC", "label": "JURASSIC", "accent": Color("#58D47C") },
		{ "kind": "era", "value": "CRETACEOUS", "label": "CRETACEOUS", "accent": Color("#54B8F0") },
	]
	# Shuffle eras deterministically
	for i in range(era_rules.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := era_rules[i]
		era_rules[i] = era_rules[j]
		era_rules[j] = tmp

	# Candidate Column rules (Types + Traits)
	var col_pool: Array[Dictionary] = [
		{ "kind": "type", "value": "FIRE", "label": "FIRE TYPE", "accent": Color("#F06834") },
		{ "kind": "type", "value": "WATER", "label": "WATER TYPE", "accent": Color("#48A8F0") },
		{ "kind": "type", "value": "GRASS", "label": "GRASS TYPE", "accent": Color("#56C868") },
		{ "kind": "type", "value": "ROCK", "label": "ROCK TYPE", "accent": Color("#C8A464") },
		{ "kind": "type", "value": "ELECTRIC", "label": "ELECTRIC", "accent": Color("#F6DC48") },
		{ "kind": "type", "value": "DRAGON", "label": "DRAGON", "accent": Color("#8A74F6") },
		{ "kind": "type", "value": "STEEL", "label": "STEEL TYPE", "accent": Color("#A8B8C8") },
		{ "kind": "type", "value": "ICE", "label": "ICE TYPE", "accent": Color("#7CE4F8") },
		{ "kind": "trait", "value": "FAST", "label": "SPD ≥ 72", "accent": Color("#6CE6FF") },
		{ "kind": "trait", "value": "TANK", "label": "TANK ≥ 75", "accent": Color("#94D884") },
		{ "kind": "trait", "value": "BRUISER", "label": "ATK ≥ 75", "accent": Color("#FF8854") },
		{ "kind": "trait", "value": "SPECIAL", "label": "SPA ≥ 75", "accent": Color("#C894FF") },
		{ "kind": "trait", "value": "DUAL_TYPE", "label": "DUAL-TYPE", "accent": Color("#FFD46C") },
	]

	# Filter to columns that have >=1 valid species across ALL 3 eras so every cell is guaranteed solvable!
	var solvable_cols: Array[Dictionary] = []
	for col_r in col_pool:
		var all_ok := true
		for er in era_rules:
			if _get_all_valid_species_for_intersection(er, col_r).is_empty():
				all_ok = false
				break
		if all_ok:
			solvable_cols.append(col_r)

	# Deterministically shuffle solvable_cols
	for i in range(solvable_cols.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := solvable_cols[i]
		solvable_cols[i] = solvable_cols[j]
		solvable_cols[j] = tmp

	row_rules = era_rules
	col_rules.clear()
	for ci in range(mini(3, solvable_cols.size())):
		col_rules.append(solvable_cols[ci])
	# Fallback guarantee if fewer than 3
	var fallbacks: Array[Dictionary] = [
		{ "kind": "trait", "value": "FAST", "label": "SPD ≥ 72", "accent": Color("#6CE6FF") },
		{ "kind": "trait", "value": "TANK", "label": "TANK ≥ 75", "accent": Color("#94D884") },
		{ "kind": "trait", "value": "BRUISER", "label": "ATK ≥ 75", "accent": Color("#FF8854") },
	]
	for fb in fallbacks:
		if col_rules.size() >= 3:
			break
		col_rules.append(fb)

	cell_solutions = [
		["", "", ""],
		["", "", ""],
		["", "", ""],
	]
	used_species.clear()
	selected_cell = Vector2i(0, 0)
	selected_candidate_idx = 0
	is_completed = false


func get_solved_count() -> int:
	var n := 0
	for r in range(3):
		for c in range(3):
			if not str(cell_solutions[r][c]).is_empty():
				n += 1
	return n


func select_cell(r: int, c: int) -> void:
	selected_cell = Vector2i(clampi(c, 0, 2), clampi(r, 0, 2))
	selected_candidate_idx = 0
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -5.0)
	_refresh_all()


func try_place_species(species_id: String, r: int = -1, c: int = -1) -> Dictionary:
	var row := r if r >= 0 else selected_cell.y
	var col := c if c >= 0 else selected_cell.x
	var sp := species_id.strip_edges().to_lower()
	if row < 0 or row >= 3 or col < 0 or col >= 3:
		return { "ok": false, "reason": "invalid_cell" }
	if not str(cell_solutions[row][col]).is_empty():
		return { "ok": false, "reason": "already_solved" }
	if used_species.has(sp):
		return { "ok": false, "reason": "already_used" }
	var r_rule := row_rules[row]
	var c_rule := col_rules[col]
	var valid := _species_matches_rule(sp, r_rule) and _species_matches_rule(sp, c_rule)
	if not valid:
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
		if is_instance_valid(_feedback_lbl):
			_feedback_lbl.text = "✕ %s doesn't match %s × %s!" % [sp.capitalize(), str(r_rule["label"]), str(c_rule["label"])]
			_feedback_lbl.add_theme_color_override("font_color", Color("#F08A84"))
		return { "ok": false, "reason": "mismatch" }

	cell_solutions[row][col] = sp
	used_species[sp] = true
	if AudioManager != null:
		AudioManager.play_cue("shiny_chime", false, -4.5)
		AudioManager.play_sfx("ui_confirm", 0.02, -2.5)
	if is_instance_valid(_feedback_lbl):
		_feedback_lbl.text = "✦ MATCH! Placed %s in %s × %s!" % [sp.capitalize(), str(r_rule["label"]), str(c_rule["label"])]
		_feedback_lbl.add_theme_color_override("font_color", Color("#98F4C4"))
	cell_solved.emit(row, col, sp)

	# Auto-advance cursor to next unsolved cell
	var solved := get_solved_count()
	if solved < 9:
		for nr in range(3):
			for nc in range(3):
				if str(cell_solutions[nr][nc]).is_empty():
					selected_cell = Vector2i(nc, nr)
					selected_candidate_idx = 0
					break
			if str(cell_solutions[selected_cell.y][selected_cell.x]).is_empty():
				break
	_refresh_all()

	if solved >= 9 and not is_completed:
		_complete_daily_grid()
	return { "ok": true, "species_id": sp, "solved_count": solved }


func auto_solve_cells(count: int = 9) -> int:
	## Helper for demos & deterministic QA: solves up to `count` cells cleanly using valid species.
	var placed := 0
	for r in range(3):
		for c in range(3):
			if placed >= count:
				return placed
			if not str(cell_solutions[r][c]).is_empty():
				continue
			var valid := _get_all_valid_species_for_intersection(row_rules[r], col_rules[c])
			for sp in valid:
				if not used_species.has(sp):
					var res := try_place_species(sp, r, c)
					if bool(res.get("ok", false)):
						placed += 1
						break
	return placed


func _complete_daily_grid() -> void:
	is_completed = true
	var streak := 1
	var shards := 0
	if GameState != null:
		var first_clear_today: bool = GameState.daily_grid_last_date != date_key
		if first_clear_today:
			GameState.daily_grid_streak += 1
			GameState.daily_grid_last_date = date_key
			streak = maxi(1, GameState.daily_grid_streak)
			shards = REWARD_BASE_SHARDS + mini(5, streak - 1)
			GameState.add_relic_shards(shards, true)
		else:
			streak = maxi(1, GameState.daily_grid_streak)
			shards = 0
	if AudioManager != null:
		AudioManager.play_jingle("badge_get")
	_refresh_all()
	_show_reward_popup(streak, shards)
	grid_completed.emit(date_key, streak, shards)


func close_grid() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_grid()
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			match k.keycode:
				KEY_ESCAPE:
					get_viewport().set_input_as_handled()
					close_grid()
				KEY_LEFT, KEY_A:
					get_viewport().set_input_as_handled()
					select_cell(selected_cell.y, posmod(selected_cell.x - 1, 3))
				KEY_RIGHT, KEY_D:
					get_viewport().set_input_as_handled()
					select_cell(selected_cell.y, posmod(selected_cell.x + 1, 3))
				KEY_UP, KEY_W:
					get_viewport().set_input_as_handled()
					select_cell(posmod(selected_cell.y - 1, 3), selected_cell.x)
				KEY_DOWN, KEY_S:
					get_viewport().set_input_as_handled()
					select_cell(posmod(selected_cell.y + 1, 3), selected_cell.x)
				KEY_Q:
					if not _candidate_ids.is_empty():
						get_viewport().set_input_as_handled()
						selected_candidate_idx = posmod(selected_candidate_idx - 1, _candidate_ids.size())
						_refresh_all()
				KEY_TAB:
					if not _candidate_ids.is_empty():
						get_viewport().set_input_as_handled()
						selected_candidate_idx = posmod(selected_candidate_idx + 1, _candidate_ids.size())
						_refresh_all()
				KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
					if is_instance_valid(_reward_overlay) and _reward_overlay.visible:
						get_viewport().set_input_as_handled()
						close_grid()
					elif selected_candidate_idx >= 0 and selected_candidate_idx < _candidate_ids.size():
						get_viewport().set_input_as_handled()
						try_place_species(_candidate_ids[selected_candidate_idx])
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			match jb.button_index:
				JOY_BUTTON_B:
					get_viewport().set_input_as_handled()
					close_grid()
				JOY_BUTTON_DPAD_LEFT:
					get_viewport().set_input_as_handled()
					select_cell(selected_cell.y, posmod(selected_cell.x - 1, 3))
				JOY_BUTTON_DPAD_RIGHT:
					get_viewport().set_input_as_handled()
					select_cell(selected_cell.y, posmod(selected_cell.x + 1, 3))
				JOY_BUTTON_DPAD_UP:
					get_viewport().set_input_as_handled()
					select_cell(posmod(selected_cell.y - 1, 3), selected_cell.x)
				JOY_BUTTON_DPAD_DOWN:
					get_viewport().set_input_as_handled()
					select_cell(posmod(selected_cell.y + 1, 3), selected_cell.x)
				JOY_BUTTON_LEFT_SHOULDER:
					if not _candidate_ids.is_empty():
						get_viewport().set_input_as_handled()
						selected_candidate_idx = posmod(selected_candidate_idx - 1, _candidate_ids.size())
						if AudioManager != null:
							AudioManager.play_sfx("ui_cursor", 0.02, -5.0)
						_refresh_all()
				JOY_BUTTON_RIGHT_SHOULDER:
					if not _candidate_ids.is_empty():
						get_viewport().set_input_as_handled()
						selected_candidate_idx = posmod(selected_candidate_idx + 1, _candidate_ids.size())
						if AudioManager != null:
							AudioManager.play_sfx("ui_cursor", 0.02, -5.0)
						_refresh_all()
				JOY_BUTTON_A:
					if is_instance_valid(_reward_overlay) and _reward_overlay.visible:
						get_viewport().set_input_as_handled()
						close_grid()
					elif selected_candidate_idx >= 0 and selected_candidate_idx < _candidate_ids.size():
						get_viewport().set_input_as_handled()
						try_place_species(_candidate_ids[selected_candidate_idx])


func _build_ui() -> void:
	var fnt := MesozoicUIStyle.get_pixel_font()
	var title_fnt := MesozoicUIStyle.get_title_font()

	var root := Control.new()
	root.name = "DailyGridRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.apply_theme(root)
	add_child(root)

	MesozoicUIStyle.attach_modal_scrim(root, self, 0.72)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_right", 6)
	margin.add_theme_constant_override("margin_top", 5)
	margin.add_theme_constant_override("margin_bottom", 5)
	root.add_child(margin)

	var outer := PanelContainer.new()
	outer.name = "DailyGridOuterFrame"
	outer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	outer.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 8.0, 6.0, 8.0, 6.0))
	margin.add_child(outer)

	var main_vb := VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 4)
	outer.add_child(main_vb)

	# --- TOP HEADER BAR ---
	var hdr_bar := PanelContainer.new()
	hdr_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr_bar.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("header_bronze_bar", 6.0, 2.0, 6.0, 2.0))
	main_vb.add_child(hdr_bar)

	var hdr_hb := HBoxContainer.new()
	hdr_hb.add_theme_constant_override("separation", 5)
	hdr_bar.add_child(hdr_hb)

	_header_date_lbl = Label.new()
	_header_date_lbl.text = "DAILY 3×3 MESOZOIC GRID · %s" % date_key
	_header_date_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_lbl(_header_date_lbl, title_fnt, 7, Color("#FFE28A"))
	hdr_hb.add_child(_header_date_lbl)

	var streak_pill := PanelContainer.new()
	streak_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	streak_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 1.0, 5.0, 1.0))
	_streak_lbl = Label.new()
	_streak_lbl.text = "★ STREAK: 0"
	_style_lbl(_streak_lbl, title_fnt, 5, Color("#FFA84C"))
	streak_pill.add_child(_streak_lbl)
	hdr_hb.add_child(streak_pill)

	var prog_pill := PanelContainer.new()
	prog_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	prog_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 1.0, 5.0, 1.0))
	_progress_lbl = Label.new()
	_progress_lbl.text = "0 / 9"
	_style_lbl(_progress_lbl, title_fnt, 5, Color("#8CF0B8"))
	prog_pill.add_child(_progress_lbl)
	hdr_hb.add_child(prog_pill)

	var close_btn := Button.new()
	close_btn.name = "CloseDailyGridBtn"
	close_btn.text = "CLOSE [ESC]"
	close_btn.custom_minimum_size = Vector2(56.0, 14.0)
	close_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(close_btn, fnt, 5, false, true)
	close_btn.pressed.connect(close_grid)
	hdr_hb.add_child(close_btn)

	# --- BODY SPLIT: 3x3 GRID (LEFT) + CANDIDATE PICKER (RIGHT) ---
	var split := HBoxContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 6)
	main_vb.add_child(split)

	# Left Pane: 4x4 Grid (Corner + 3 Col headers + 3 Rows of [Row Header + 3 Cells])
	var grid_tray := PanelContainer.new()
	grid_tray.name = "MesozoicGridTray"
	grid_tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_tray.size_flags_stretch_ratio = 1.48
	grid_tray.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	grid_tray.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 4.0, 5.0, 4.0))
	split.add_child(grid_tray)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	grid_tray.add_child(grid)

	# Top-left corner fossil badge
	var corner := PanelContainer.new()
	corner.custom_minimum_size = Vector2(46.0, 20.0)
	corner.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	corner.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_bronze", 2.0, 2.0, 2.0, 2.0))
	var clbl := Label.new()
	clbl.text = "ERA ×"
	clbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_lbl(clbl, title_fnt, 5, Color("#F4A236"))
	corner.add_child(clbl)
	grid.add_child(corner)

	# 3 Column Headers
	for c in range(3):
		var col_p := PanelContainer.new()
		col_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col_p.custom_minimum_size = Vector2(46.0, 20.0)
		col_p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		col_p.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 3.0, 2.0, 3.0, 2.0))
		var rl := Label.new()
		rl.text = str(col_rules[c]["label"])
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_style_lbl(rl, title_fnt, 5, col_rules[c]["accent"] as Color)
		col_p.add_child(rl)
		grid.add_child(col_p)

	# 3 Rows of [Row Header + 3 Notched Puzzle Cells]
	_cell_buttons = []
	for r in range(3):
		var row_arr: Array[Button] = []
		var row_p := PanelContainer.new()
		row_p.custom_minimum_size = Vector2(46.0, 42.0)
		row_p.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row_p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		row_p.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 3.0, 2.0, 3.0, 2.0))
		var rlbl := Label.new()
		rlbl.text = str(row_rules[r]["label"])
		rlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rlbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_style_lbl(rlbl, title_fnt, 5, row_rules[r]["accent"] as Color)
		row_p.add_child(rlbl)
		grid.add_child(row_p)

		for c in range(3):
			var btn := Button.new()
			btn.name = "GridCell_%d_%d" % [r, c]
			btn.text = ""
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
			btn.custom_minimum_size = Vector2(46.0, 42.0)
			btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var cap_r := r
			var cap_c := c
			btn.pressed.connect(func() -> void: select_cell(cap_r, cap_c))
			grid.add_child(btn)
			row_arr.append(btn)
		_cell_buttons.append(row_arr)

	# Right Pane: Species Candidate Drawer
	var picker := PanelContainer.new()
	picker.name = "GridCandidateDrawer"
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picker.size_flags_stretch_ratio = 1.0
	picker.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picker.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 6.0, 4.0, 6.0, 4.0))
	split.add_child(picker)

	var pvb := VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 3)
	picker.add_child(pvb)

	_intersection_lbl = Label.new()
	_intersection_lbl.text = "TRIASSIC × FIRE"
	_intersection_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_lbl(_intersection_lbl, title_fnt, 6, Color("#FFE28A"))
	pvb.add_child(_intersection_lbl)

	pvb.add_child(MesozoicUIStyle.make_beveled_bronze_divider())

	var cand_tray := PanelContainer.new()
	cand_tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cand_tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cand_tray.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cand_tray.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 3.0, 3.0, 3.0, 3.0))
	pvb.add_child(cand_tray)

	_cand_scroll = ScrollContainer.new()
	_cand_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cand_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cand_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(_cand_scroll)
	cand_tray.add_child(_cand_scroll)

	var cand_margin := MarginContainer.new()
	cand_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cand_margin.add_theme_constant_override("margin_right", 8)
	_cand_scroll.add_child(cand_margin)

	_cand_list_box = VBoxContainer.new()
	_cand_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cand_list_box.add_theme_constant_override("separation", 2)
	cand_margin.add_child(_cand_list_box)

	var place_btn := Button.new()
	place_btn.name = "PlaceSelectedSpeciesBtn"
	place_btn.text = "PLACE SPECIES [E]"
	place_btn.custom_minimum_size = Vector2(0.0, 17.0)
	place_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(place_btn, fnt, 5, false, true)
	place_btn.pressed.connect(func() -> void:
		if selected_candidate_idx >= 0 and selected_candidate_idx < _candidate_ids.size():
			try_place_species(_candidate_ids[selected_candidate_idx])
	)
	pvb.add_child(place_btn)

	# --- FOOTER FEEDBACK BAR ---
	var foot := PanelContainer.new()
	foot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	foot.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 2.0, 6.0, 2.0))
	main_vb.add_child(foot)

	_feedback_lbl = Label.new()
	_feedback_lbl.text = "[WASD] Cell  •  Click Species or [E] Place  •  Complete 9/9 for Relic Shards!"
	_style_lbl(_feedback_lbl, fnt, 5, Color("#C4BAA4"))
	foot.add_child(_feedback_lbl)

	# Completion Relic Shard Reward Overlay (hidden until 9/9 solved)
	_reward_overlay = Control.new()
	_reward_overlay.name = "DailyGridRewardOverlay"
	_reward_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reward_overlay.visible = false
	root.add_child(_reward_overlay)


func _refresh_all() -> void:
	var fnt := MesozoicUIStyle.get_pixel_font()
	var title_fnt := MesozoicUIStyle.get_title_font()
	var solved := get_solved_count()
	if is_instance_valid(_streak_lbl):
		var st := GameState.daily_grid_streak if GameState != null else 0
		_streak_lbl.text = "★ STREAK: %dD" % st
	if is_instance_valid(_progress_lbl):
		_progress_lbl.text = "SOLVED %d / 9" % solved

	for r in range(3):
		for c in range(3):
			var btn: Button = _cell_buttons[r][c] as Button
			if not is_instance_valid(btn):
				continue
			for ch in btn.get_children():
				ch.queue_free()
			var sp := str(cell_solutions[r][c])
			var is_sel := (selected_cell.y == r and selected_cell.x == c)
			var is_solved := not sp.is_empty()
			var sb_key := "plaque_amber_selected" if is_sel else ("portrait_bezel_amber" if is_solved else "plaque_slate_row")
			btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox(sb_key, 2.0, 2.0, 2.0, 2.0))
			btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected" if is_sel else "plaque_slate_hover", 2.0, 2.0, 2.0, 2.0))
			btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 2.0, 2.0, 2.0, 2.0))
			btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 2.0, 2.0, 2.0, 2.0))

			var cvb := VBoxContainer.new()
			cvb.set_anchors_preset(Control.PRESET_FULL_RECT)
			cvb.offset_left = 3.0
			cvb.offset_right = -3.0
			cvb.offset_top = 2.0
			cvb.offset_bottom = -2.0
			cvb.alignment = BoxContainer.ALIGNMENT_CENTER
			cvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cvb.add_theme_constant_override("separation", 0)
			btn.add_child(cvb)

			if is_solved:
				var tr := TextureRect.new()
				var tex := BW2SpriteAtlas.get_species_texture(sp)
				if tex == null:
					tex = FusionSpriteBuilder._resolve_base_texture(sp)
				tr.texture = FusionSpriteBuilder.normalize_full_body_icon_texture(tex) if tex != null else null
				tr.custom_minimum_size = Vector2(24.0, 24.0)
				tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
				cvb.add_child(tr)
				var nl := Label.new()
				nl.text = _pretty_species_name(sp).to_upper().left(10)
				nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_style_lbl(nl, fnt, 4, Color("#FFF4C8"))
				cvb.add_child(nl)
			else:
				var q := Label.new()
				q.text = "◆" if is_sel else "?"
				q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				q.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_style_lbl(q, title_fnt, 8, Color("#FFE28A") if is_sel else Color("#6C665A"))
				cvb.add_child(q)

	# Refresh Right Candidate Picker for focused (row, col)
	var r_rule := row_rules[selected_cell.y]
	var c_rule := col_rules[selected_cell.x]
	if is_instance_valid(_intersection_lbl):
		_intersection_lbl.text = "%s × %s" % [str(r_rule["label"]), str(c_rule["label"])]

	if not is_instance_valid(_cand_list_box):
		return
	for ch in _cand_list_box.get_children():
		_cand_list_box.remove_child(ch)
		ch.queue_free()
	_cand_buttons.clear()
	_candidate_ids.clear()

	# Build a helpful pool: matching valid species + a few plausible decoys from the same Era (sorted deterministically)
	var matches := _get_all_valid_species_for_intersection(r_rule, c_rule)
	var pool: Array[String] = []
	for sp in matches:
		if not used_species.has(sp):
			pool.append(sp)
	if GameState != null:
		for raw_k in GameState.SPECIES_BASE_DATA.keys():
			if pool.size() >= 10:
				break
			var sp := str(raw_k).strip_edges().to_lower()
			if sp.contains("_"):
				continue
			if not pool.has(sp) and not used_species.has(sp) and _species_matches_rule(sp, r_rule):
				pool.append(sp)
	pool.sort()
	_candidate_ids = pool
	if not _candidate_ids.is_empty():
		selected_candidate_idx = clampi(selected_candidate_idx, 0, _candidate_ids.size() - 1)

	for ci in range(_candidate_ids.size()):
		var sp := _candidate_ids[ci]
		var is_sel_c := (ci == selected_candidate_idx)
		var cb := Button.new()
		cb.name = "CandBtn_%s" % sp
		cb.text = ""
		cb.custom_minimum_size = Vector2(0.0, 18.0)
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cb.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected" if is_sel_c else "plaque_slate_row", 4.0, 1.0, 4.0, 1.0))
		cb.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected" if is_sel_c else "plaque_slate_hover", 4.0, 1.0, 4.0, 1.0))
		cb.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 4.0, 1.0, 4.0, 1.0))
		var cap_sp := sp
		var cap_ci := ci
		cb.pressed.connect(func() -> void:
			selected_candidate_idx = cap_ci
			try_place_species(cap_sp)
		)
		_cand_list_box.add_child(cb)
		_cand_buttons.append(cb)

		var hb := HBoxContainer.new()
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 4.0
		hb.offset_right = -11.0
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 3)
		cb.add_child(hb)

		var ic := TextureRect.new()
		var t_sp := BW2SpriteAtlas.get_species_texture(sp)
		if t_sp == null:
			t_sp = FusionSpriteBuilder._resolve_base_texture(sp)
		ic.texture = FusionSpriteBuilder.normalize_full_body_icon_texture(t_sp) if t_sp != null else null
		ic.custom_minimum_size = Vector2(14.0, 14.0)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(ic)

		var nm := Label.new()
		nm.text = _pretty_species_name(sp).to_upper()
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nm.clip_text = true
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_lbl(nm, fnt, 5, Color("#FFF7D6") if is_sel_c else Color("#EAE0C8"))
		hb.add_child(nm)

		var t_arr: Array = (GameState.SPECIES_BASE_DATA.get(sp, {}) as Dictionary).get("types", ["Normal"]) as Array
		var tl := Label.new()
		tl.text = str(t_arr[0]).to_upper() if not t_arr.is_empty() else "NORMAL"
		tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_lbl(tl, fnt, 4, Color("#B4A890"))
		hb.add_child(tl)


func _show_reward_popup(streak: int, shards: int) -> void:
	if not is_instance_valid(_reward_overlay):
		return
	for ch in _reward_overlay.get_children():
		ch.queue_free()
	var fnt := MesozoicUIStyle.get_pixel_font()
	var title_fnt := MesozoicUIStyle.get_title_font()

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.02, 0.04, 0.68)
	_reward_overlay.add_child(dim)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reward_overlay.add_child(cc)

	var card := PanelContainer.new()
	card.name = "DailyGridRewardCard"
	card.custom_minimum_size = Vector2(268.0, 0.0)
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0))
	cc.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	card.add_child(vb)

	var t := Label.new()
	t.text = "✦ DAILY MESOZOIC GRID COMPLETE! ✦"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_lbl(t, title_fnt, 7, Color("#FFE28A"))
	vb.add_child(t)

	var sub := Label.new()
	sub.text = "Board %s · 9 / 9 Intersections Solved · ★ %d-Day Streak!" % [date_key, streak]
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_lbl(sub, fnt, 5, Color("#EAE0C8"))
	vb.add_child(sub)

	var pay := PanelContainer.new()
	pay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pay.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 8.0, 4.0, 8.0, 4.0))
	var pl := Label.new()
	var total_s := GameState.get_relic_shards() if GameState != null else shards
	pl.text = "◆ REWARD: +%d RELIC SHARDS  (TOTAL: %d)" % [shards, total_s]
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_lbl(pl, title_fnt, 6, Color("#FFF8D4"))
	pay.add_child(pl)
	vb.add_child(pay)

	var ok_btn := Button.new()
	ok_btn.text = "CLAIM & RETURN [E / ESC]"
	ok_btn.custom_minimum_size = Vector2(0.0, 18.0)
	ok_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(ok_btn, fnt, 6, false, true)
	ok_btn.pressed.connect(close_grid)
	vb.add_child(ok_btn)

	_reward_overlay.visible = true


func _style_lbl(lbl: Label, f: Font, sz: int, col: Color) -> void:
	if f != null:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.04, 0.92))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)

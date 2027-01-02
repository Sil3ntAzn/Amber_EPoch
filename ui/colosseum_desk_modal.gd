class_name ColosseumDeskModal
extends CanvasLayer

## Carved-Bronze Colosseum Reception Desk Modal (res://ui/colosseum_desk_modal.gd).
## Supports:
##  - mode == "tower": Battle Tower endless streak challenge, leaderboard plaque, BP/Relic Shop.
##  - mode == "tournament": Catch & Evolve + Warden Bracketed Tournaments registration desk.

signal closed
signal battle_launch_requested(battle_context: Dictionary)
signal bp_shop_requested

const BATTLE_SCENE_PATH: String = "res://scenes/arena_battle.tscn"

var mode: String = "tower"
var selected_format: String = "singles_1v1"
var tower_manager: BattleTowerManager = null

var _cup_paths: Label
var _draft_btn: Button
var _draft_index := 0
var _lineup: Label
var _status_lbl: Label = null
var _fmt_btn: Button = null
var _close_btn: Button = null
var _action_btns: Array[Button] = []
var _bracket_box: VBoxContainer = null


func _init(p_mode: String = "tower") -> void:
	mode = p_mode.strip_edges().to_lower()
	layer = 86
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	MesozoicUIStyle.push_modal_overlay(self)
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
		HUDToastManager.dismiss_all()
	tower_manager = BattleTowerManager.new()
	add_child(tower_manager)
	_build_ui()


func _exit_tree() -> void:
	MesozoicUIStyle.pop_modal_overlay(self)


func _unhandled_input(event: InputEvent) -> void:
	var is_joy_b := event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
	if event.is_action_pressed("ui_cancel") or is_joy_b:
		get_viewport().set_input_as_handled()
		close_modal()


func close_modal() -> void:
	MesozoicUIStyle.pop_modal_overlay(self)
	closed.emit()
	queue_free()


func _build_ui() -> void:
	var fnt := MesozoicUIStyle.get_pixel_font()
	var tfnt := MesozoicUIStyle.get_title_font()

	var root := Control.new()
	root.name = "ColosseumDeskModalRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.03, 0.03, 0.05, 0.72)
	root.add_child(scrim)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(332, 198)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0))
	cc.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	panel.add_child(vb)

	# Header Bar
	var hdr := PanelContainer.new()
	hdr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("header_bronze_bar", 6.0, 3.0, 6.0, 3.0))
	vb.add_child(hdr)

	var hhb := HBoxContainer.new()
	hhb.add_theme_constant_override("separation", 6)
	hdr.add_child(hhb)

	var title := Label.new()
	title.text = "BATTLE TOWER · ENDLESS CHALLENGE" if mode == "tower" else "COLOSSEUM TOURNAMENT DESK"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font", tfnt)
	title.add_theme_font_size_override("font_size", 7)
	title.add_theme_color_override("font_color", Color("#FFE28A"))
	hhb.add_child(title)

	_close_btn = Button.new()
	_close_btn.text = "ESC"
	MesozoicUIStyle.style_bronze_button(_close_btn, fnt, 5, false, true)
	_close_btn.pressed.connect(close_modal)
	hhb.add_child(_close_btn)

	# Info & Leaderboard Tray
	var tray := PanelContainer.new()
	tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tray.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tray.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 8.0, 6.0, 8.0, 6.0))
	vb.add_child(tray)

	_bracket_box = VBoxContainer.new()
	_bracket_box.add_theme_constant_override("separation", 4)
	tray.add_child(_bracket_box)

	var best_streak: int = GameState.tower_best_streak if GameState != null else 0
	var bp_val: int = GameState.battle_points if GameState != null else 0
	var shards_val: int = GameState.get_relic_shards() if (GameState != null and GameState.has_method("get_relic_shards")) else 0

	if mode == "tower":
		var plaque := Label.new()
		plaque.text = "BEST STREAK %d    •    WINS %d    •    BP %d    •    SHARDS %d" % [best_streak, GameState.tower_total_wins, bp_val, shards_val]
		plaque.add_theme_font_override("font", fnt)
		plaque.add_theme_font_size_override("font_size", 6)
		plaque.add_theme_color_override("font_color", Color("#FFBE3B"))
		_bracket_box.add_child(plaque)

		var next_floor := int(GameState.tower_run.get("desk_streak", 0)) + 1
		var preview := BattleTowerManager.standard_floor(next_floor)
		var field_name := str(FieldEffectManager.get_field_meta(preview.field_effect_id).get("name", "OPEN COURT")) if preview.field_effect_id else "OPEN COURT"
		var card := Label.new()
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.text = "FLOOR %d   /   %s   /   %s" % [next_floor, str(preview.trainer_name).to_upper(), field_name]
		card.add_theme_font_override("font", tfnt)
		card.add_theme_font_size_override("font_size", 7)
		card.add_theme_color_override("font_color", Color("#FFF0B6"))
		_bracket_box.add_child(card)
		_add_floor_progress(next_floor, fnt)

		_lineup = Label.new()
		_lineup.add_theme_font_override("font", fnt)
		_lineup.add_theme_font_size_override("font_size", 6)
		_lineup.add_theme_color_override("font_color", Color("#ACF1D6"))
		_lineup.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_bracket_box.add_child(_lineup)
		_refresh_lineup()

		var rules := Label.new()
		rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var apex := BattleTowerManager.get_ai_tier_for_floor(next_floor, BattleTowerManager.is_tycoon_floor(next_floor)) == "superboss_apex"
		rules.text = "%s    /    %s\nLv. 50   •   No bag items   •   Your party returns unharmed.\nWin to advance. A loss resets your streak." % [
			"Apex AI" if apex else "Tactical AI", preview.court_hint]
		rules.add_theme_font_override("font", fnt)
		rules.add_theme_font_size_override("font_size", 6)
		rules.add_theme_color_override("font_color", Color("#E6DCC2"))
		_bracket_box.add_child(rules)

		var tiers := Label.new()
		tiers.text = "Win this floor   +%d BP   •   +%d Relic Shards" % [preview.bp_reward, preview.shard_reward]
		if not BattleTowerManager.is_tycoon_floor(next_floor):
			var tycoon := BattleTowerManager.next_tycoon_floor(next_floor)
			tiers.text += "     /     Kronos on floor %d" % tycoon
		tiers.add_theme_font_override("font", fnt)
		tiers.add_theme_font_size_override("font_size", 6)
		tiers.add_theme_color_override("font_color", Color("#63E2FF"))
		_bracket_box.add_child(tiers)
	else:
		var cup_lbl := Label.new()
		cup_lbl.text = "8-TRAINER KNOCKOUT BRACKET  |  QUARTERFINALS → SEMIFINALS → GRAND FINALS"
		cup_lbl.add_theme_font_override("font", fnt)
		cup_lbl.add_theme_font_size_override("font_size", 5)
		cup_lbl.add_theme_color_override("font_color", Color("#FFBE3B"))
		_bracket_box.add_child(cup_lbl)

		var desc := Label.new()
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.text = "Return here after each win. Warden Cup uses your party at Lv. 50. Pick a starter for Catch & Evolve. It evolves after the first win. Each round adds a rival’s partner. Doubles open with a solo match."
		desc.add_theme_font_override("font", fnt)
		desc.add_theme_font_size_override("font_size", 5)
		desc.add_theme_color_override("font_color", Color("#E6DCC2"))
		_bracket_box.add_child(desc)

		var seeds := Label.new()
		_cup_paths = seeds
		seeds.add_theme_font_override("font", fnt)
		seeds.add_theme_font_size_override("font_size", 5)
		seeds.add_theme_color_override("font_color", Color("#63E2FF"))
		_bracket_box.add_child(seeds)
		_draft_index = maxi(0, BattleTowerManager.CUP_STARTERS.find(GameState.player_starter_id))
		_draft_btn = Button.new()
		MesozoicUIStyle.style_bronze_button(_draft_btn, fnt, 5, false)
		_draft_btn.pressed.connect(func() -> void:
			_draft_index = (_draft_index + 1) % BattleTowerManager.CUP_STARTERS.size()
			_refresh_cups()
		)
		_bracket_box.add_child(_draft_btn)
		_refresh_cups()

	# Controls Row
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 6)
	vb.add_child(btn_row)

	_action_btns.clear()
	_fmt_btn = Button.new()
	_fmt_btn.text = "FORMAT: SINGLES 1V1"
	MesozoicUIStyle.style_bronze_button(_fmt_btn, fnt, 5, false)
	_fmt_btn.pressed.connect(_toggle_format)
	btn_row.add_child(_fmt_btn)
	_action_btns.append(_fmt_btn)

	if mode == "tower":
		var go_btn := Button.new()
		go_btn.text = "ENTER FLOOR %d" % (int(GameState.tower_run.get("desk_streak", 0)) + 1)
		go_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		MesozoicUIStyle.style_bronze_button(go_btn, tfnt, 6, true)
		go_btn.pressed.connect(_on_start_tower)
		btn_row.add_child(go_btn)
		_action_btns.append(go_btn)

		var shop_btn := Button.new()
		shop_btn.text = "BP SHOP"
		MesozoicUIStyle.style_bronze_button(shop_btn, fnt, 5, false)
		shop_btn.pressed.connect(func() -> void:
			bp_shop_requested.emit()
			close_modal()
		)
		btn_row.add_child(shop_btn)
		_action_btns.append(shop_btn)
	else:
		var ce_btn := Button.new()
		ce_btn.text = "CATCH & EVOLVE CUP"
		ce_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		MesozoicUIStyle.style_bronze_button(ce_btn, tfnt, 6, true)
		ce_btn.pressed.connect(_on_start_catch_and_evolve)
		btn_row.add_child(ce_btn)
		_action_btns.append(ce_btn)

		var wt_btn := Button.new()
		wt_btn.text = "WARDEN CUP"
		MesozoicUIStyle.style_bronze_button(wt_btn, fnt, 5, false)
		wt_btn.pressed.connect(_on_start_warden_cup)
		btn_row.add_child(wt_btn)
		_action_btns.append(wt_btn)

	UIFocusHelper.ensure_focus_mode_all(_action_btns)
	UIFocusHelper.wire_horizontal_row(_action_btns, true)
	if is_instance_valid(_close_btn):
		_close_btn.focus_mode = Control.FOCUS_ALL
		var primary_btn: Button = _action_btns[1] if _action_btns.size() > 1 else _action_btns[0]
		_close_btn.focus_neighbor_bottom = primary_btn.get_path()
		for b in _action_btns:
			b.focus_neighbor_top = _close_btn.get_path()
		if is_instance_valid(_draft_btn):
			_draft_btn.focus_neighbor_top = _close_btn.get_path()
			_draft_btn.focus_neighbor_bottom = primary_btn.get_path()
			primary_btn.focus_neighbor_top = _draft_btn.get_path()
		primary_btn.call_deferred("grab_focus")
	elif not _action_btns.is_empty():
		_action_btns[0].call_deferred("grab_focus")

	_status_lbl = Label.new()
	_status_lbl.text = "Select a format and register your squad at the desk."
	_status_lbl.add_theme_font_override("font", fnt)
	_status_lbl.add_theme_font_size_override("font_size", 5)
	_status_lbl.add_theme_color_override("font_color", Color("#C8BEA8"))
	vb.add_child(_status_lbl)


func _add_floor_progress(next_floor: int, font: Font) -> void:
	var finish := BattleTowerManager.next_tycoon_floor(next_floor)
	var first := next_floor
	while first > 1 and not BattleTowerManager.is_tycoon_floor(first - 1):
		first -= 1
	var row := HBoxContainer.new()
	row.name = "TowerFloorProgress"
	row.add_theme_constant_override("separation", 0)
	_bracket_box.add_child(row)
	for number in range(first, finish + 1):
		var done := number < next_floor
		var current := number == next_floor
		var boss := number == finish
		var accent := Color("#77E7D1") if done else (Color("#FFBC54") if current or boss else Color("#A7B4CA"))
		if number > first:
			var link := ColorRect.new()
			link.color = Color("#55B7AA") if number <= next_floor else Color("#47586E")
			link.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			link.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			link.custom_minimum_size.y = 1
			row.add_child(link)
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#F9B648") if current else (Color("#113E40") if done else Color("#172231"))
		style.border_color = accent if boss or current else accent.darkened(0.5)
		style.set_border_width_all(1)
		style.set_corner_radius_all(9)
		var cell := Label.new()
		cell.text = ("✓ " if done else ("▶ " if current else "")) + str(number) + (" ★" if boss else "")
		cell.custom_minimum_size = Vector2(36 if boss else (31 if current else 26), 18)
		cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cell.add_theme_font_override("font", font)
		cell.add_theme_font_size_override("font_size", 6)
		cell.add_theme_color_override("font_color", Color("#201C1A") if current else accent)
		cell.add_theme_stylebox_override("normal", style)
		row.add_child(cell)
	var rating := tower_manager.get_current_ranked_rating()
	var rank := BattleTowerManager.get_ranked_tier_info(rating)
	var rank_label := Label.new()
	rank_label.text = "STREAK %d     •     %s   %d RP" % [next_floor - 1, rank.name, rating]
	rank_label.add_theme_font_override("font", font)
	rank_label.add_theme_font_size_override("font_size", 6)
	rank_label.add_theme_color_override("font_color", Color(str(rank.color)))
	_bracket_box.add_child(rank_label)


func _toggle_format() -> void:
	selected_format = "doubles_2v2" if selected_format == "singles_1v1" else "singles_1v1"
	if is_instance_valid(_fmt_btn):
		_fmt_btn.text = "FORMAT: DOUBLES 2V2" if selected_format == "doubles_2v2" else "FORMAT: SINGLES 1V1"
	_refresh_lineup()
	_refresh_cups()


func _refresh_cups() -> void:
	if is_instance_valid(_cup_paths):
		var state: Dictionary = GameState.cup_brackets.get(BattleTowerManager.cup_key(true, selected_format), {})
		_draft_btn.visible = state.is_empty()
		var species: String = BattleTowerManager.CUP_STARTERS[_draft_index]
		_draft_btn.text = "CATCH & EVOLVE    /    %s    •    CHANGE STARTER  ▶" % species.to_upper()
		_cup_paths.text = "Catch & Evolve    /    %s\nWarden Cup        /    %s" % [
			BattleTowerManager.cup_status(true, selected_format), BattleTowerManager.cup_status(false, selected_format)]


func _tower_indices() -> Array[int]:
	var indices: Array[int] = []
	var max_team: int = 4 if selected_format == "doubles_2v2" else 3
	for i in range(GameState.party.size()):
		if bool((GameState.party[i] as Dictionary).get("is_egg", false)):
			continue
		indices.append(i)
		if indices.size() >= max_team:
			break
	return indices


func _refresh_lineup() -> void:
	if not is_instance_valid(_lineup):
		return
	var names := PackedStringArray()
	for i in _tower_indices():
		var member: Dictionary = GameState.party[i]
		var title := str(member.get("display_name", "")).strip_edges()
		if title.is_empty():
			title = GameState.get_species_default_display_name(member)
		names.append(title)
	_lineup.text = "TEAM    " + ("   •   ".join(names) if not names.is_empty() else "No hatched partners")
	_lineup.tooltip_text = _lineup.text


func _on_start_tower() -> void:
	var indices := _tower_indices()
	if indices.is_empty():
		_set_status("You need at least 1 hatched party creature to enter the Battle Tower!")
		return
	var start_ok: bool = tower_manager.start_tower_run(indices, false, selected_format)
	if not start_ok:
		_set_status("Could not register tower team — ensure at least 1 healthy party member.")
		return
	var ctx := tower_manager.prepare_next_round_context()
	_dispatch_battle(ctx)


func _on_start_catch_and_evolve() -> void:
	_dispatch_battle(tower_manager.enter_cup_round(true, selected_format, BattleTowerManager.CUP_STARTERS[_draft_index]))


func _on_start_warden_cup() -> void:
	_dispatch_battle(tower_manager.enter_cup_round(false, selected_format))


func _dispatch_battle(ctx: Dictionary) -> void:
	if ctx.is_empty():
		_set_status("Unable to prepare bracket opponent.")
		return
	battle_launch_requested.emit(ctx)
	if GameState != null:
		if get_tree() != null and is_instance_valid(get_tree().current_scene):
			var cur_path := str(get_tree().current_scene.scene_file_path)
			var p_nd := get_tree().get_first_node_in_group("player") as Node2D
			var p_pos := p_nd.global_position if is_instance_valid(p_nd) else Vector2.ZERO
			var p_dir: Vector2 = (p_nd.get("facing_dir") as Vector2) if (is_instance_valid(p_nd) and "facing_dir" in p_nd) else Vector2.DOWN
			if not cur_path.is_empty():
				GameState.snapshot_overworld_return_state(cur_path, p_pos, p_dir)
		if GameState.has_method("set_pending_battle_context"):
			GameState.call("set_pending_battle_context", ctx)
		elif "pending_battle_context" in GameState:
			GameState.set("pending_battle_context", ctx)
	_set_status("Registration confirmed! Entering the arena...")
	close_modal()
	if ResourceLoader.exists(BATTLE_SCENE_PATH) and get_tree() != null:
		get_tree().change_scene_to_file(BATTLE_SCENE_PATH)


func _set_status(msg: String) -> void:
	if is_instance_valid(_status_lbl):
		_status_lbl.text = msg

class_name DevDebugConsole
extends CanvasLayer

## Gen 5 Paleo-Tech Developer / QA Debug Console (res://ui/dev_debug_console.gd).
## Toggled via F12 (strictly guarded by OS.is_debug_build()).
## Includes:
##  - Quick-Warp Dropdown (all WORLD_MAP_NODES, EpochCitadelHub, ApexObservatory, AmberPreserveLobby, ValenciusLabInterior)
##  - One-click toggles: All 8 Emblems, All 3 Field Gear, StoryFlags, All Fossils/Relics, Party Lv.50/100, Heal Party
##  - Direct Boss Test Battle launchers: Director Vespera, Extinction Fossil, Champion Vex

signal console_toggled(is_open: bool)
signal debug_action_executed(action_id: String, detail: String)
signal test_battle_prepared(battle_context: Dictionary)

@export var pixel_font: Font
@export var auto_launch_warps_and_battles: bool = true

const EXTRA_WARP_TARGETS: Array[Dictionary] = [
	{ "label": "Valencius Paleo-Lab",   "scene_path": "res://overworld/valencius_lab_interior.tscn", "spawn_id": "EntrySpawn" },
	{ "label": "Amber Preserve Lobby",  "scene_path": "res://overworld/amber_preserve_lobby.tscn",   "spawn_id": "EntrySpawn" },
	{ "label": "Epoch Citadel Hub",     "scene_path": "res://overworld/epoch_citadel_hub.tscn",      "spawn_id": "EntrySpawn" },
	{ "label": "Apex Observatory",      "scene_path": "res://overworld/apex_observatory.tscn",       "spawn_id": "EntrySpawn" },
	{ "label": "Hidden Grotto Interior","scene_path": "res://overworld/hidden_grotto_interior.tscn", "spawn_id": "EntrySpawn" },
]

var is_open: bool = false
var _warp_entries: Array[Dictionary] = []
var _root: Control = null
var _warp_opt: OptionButton = null
var _status_lbl: Label = null


func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_warp_entries()
	_build_ui()
	_root.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_F12:
			get_viewport().set_input_as_handled()
			toggle_console()
			return
	if is_open and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		set_console_open(false)


func toggle_console() -> bool:
	if not OS.is_debug_build():
		return false
	return set_console_open(not is_open)


func set_console_open(open_state: bool) -> bool:
	if open_state and not OS.is_debug_build():
		return false
	is_open = open_state
	if is_instance_valid(_root):
		_root.visible = is_open
	console_toggled.emit(is_open)
	return is_open


func _build_warp_entries() -> void:
	_warp_entries.clear()
	for extra in EXTRA_WARP_TARGETS:
		_warp_entries.append(extra)
	for node in GameState.WORLD_MAP_NODES:
		_warp_entries.append({
			"label": "[MAP] %s (%s)" % [str(node["display_name"]), str(node["era"])],
			"scene_path": str(node.get("scene_path", "res://scenes/overworld/basalt_haven.tscn")),
			"spawn_id": str(node.get("fast_travel_spawn_id", "")),
			"zone_id": str(node["zone_id"]),
		})


func get_warp_entries() -> Array[Dictionary]:
	return _warp_entries.duplicate(true)


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.02, 0.05, 0.84)
	_root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	_root.add_child(margin)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.05, 0.07, 0.11, 0.98), Color(1.0, 0.42, 0.24), 2, 6))
	margin.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	vbox.add_child(header)

	var title := Label.new()
	title.text = "DEV QA CONSOLE [F12] — PALEO-TECH SANDBOX"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(title, 8, Color(1.0, 0.64, 0.28))
	header.add_child(title)

	var pif_btn := _make_btn("IMPORT PIF AUDIO", Color(0.14, 0.22, 0.16), Color(0.98, 0.78, 0.30))
	pif_btn.pressed.connect(open_pif_import_dialog)
	header.add_child(pif_btn)

	var close_btn := _make_btn("CLOSE [F12]", Color(0.28, 0.12, 0.14), Color(0.94, 0.38, 0.42))
	close_btn.pressed.connect(func() -> void: set_console_open(false))
	header.add_child(close_btn)

	# Quick-Warp Row
	var warp_row := HBoxContainer.new()
	warp_row.add_theme_constant_override("separation", 4)
	vbox.add_child(warp_row)

	var warp_lbl := Label.new()
	warp_lbl.text = "QUICK-WARP:"
	_style_label(warp_lbl, 7, Color(0.32, 0.94, 1.0))
	warp_row.add_child(warp_lbl)

	_warp_opt = OptionButton.new()
	_warp_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_warp_opt.add_theme_font_size_override("font_size", 7)
	for entry in _warp_entries:
		_warp_opt.add_item(str(entry["label"]))
	warp_row.add_child(_warp_opt)

	var warp_btn := _make_btn("WARP NOW", Color(0.10, 0.24, 0.30), Color(0.22, 0.94, 1.0))
	warp_btn.pressed.connect(func() -> void: execute_quick_warp(_warp_opt.selected))
	warp_row.add_child(warp_btn)

	# Progression & Inventory Toggles Grid
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 3)
	vbox.add_child(grid)

	_add_grid_btn(grid, "GRANT 8 EMBLEMS", Color(0.24, 0.18, 0.08), Color(1.0, 0.80, 0.24), grant_all_emblems)
	_add_grid_btn(grid, "GRANT 3 FIELD GEAR", Color(0.08, 0.22, 0.28), Color(0.22, 0.94, 1.0), grant_all_field_gear)
	_add_grid_btn(grid, "ALL STORY FLAGS", Color(0.22, 0.12, 0.28), Color(0.84, 0.56, 1.0), unlock_all_story_flags)
	_add_grid_btn(grid, "ALL FOSSILS & RELICS", Color(0.24, 0.14, 0.08), Color(1.0, 0.62, 0.24), grant_all_fossils_and_relics)
	_add_grid_btn(grid, "SET PARTY LV.50", Color(0.12, 0.24, 0.18), Color(0.42, 0.94, 0.62), func() -> void: set_party_level(50))
	_add_grid_btn(grid, "SET PARTY LV.100", Color(0.12, 0.26, 0.20), Color(0.32, 1.0, 0.72), func() -> void: set_party_level(100))
	_add_grid_btn(grid, "HEAL FULL PARTY", Color(0.10, 0.26, 0.14), Color(0.36, 0.96, 0.52), heal_party_now)
	_add_grid_btn(grid, "ALL TMS + 50K G/BP", Color(0.14, 0.18, 0.28), Color(0.54, 0.82, 1.0), grant_economy_and_tms)
	_add_grid_btn(grid, "COMPLETE PALEODEX", Color(0.26, 0.20, 0.08), Color(1.0, 0.90, 0.34), complete_paleodex_now)

	# Direct Boss Test Battles
	var boss_lbl := Label.new()
	boss_lbl.text = "DIRECT BOSS TEST BATTLES:"
	_style_label(boss_lbl, 7, Color(1.0, 0.44, 0.38))
	vbox.add_child(boss_lbl)

	var boss_row := HBoxContainer.new()
	boss_row.add_theme_constant_override("separation", 4)
	vbox.add_child(boss_row)

	var b1 := _make_btn("DIRECTOR VESPERA", Color(0.28, 0.10, 0.18), Color(1.0, 0.36, 0.56))
	b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b1.pressed.connect(func() -> void: launch_boss_test_battle("director_vespera"))
	boss_row.add_child(b1)

	var b2 := _make_btn("EXTINCTION FOSSIL", Color(0.24, 0.08, 0.24), Color(0.86, 0.42, 1.0))
	b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b2.pressed.connect(func() -> void: launch_boss_test_battle("extinction_fossil"))
	boss_row.add_child(b2)

	var b3 := _make_btn("CHAMPION VEX", Color(0.28, 0.20, 0.06), Color(1.0, 0.84, 0.26))
	b3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b3.pressed.connect(func() -> void: launch_boss_test_battle("champion_vex"))
	boss_row.add_child(b3)

	_status_lbl = Label.new()
	_status_lbl.text = "Ready. All toggles mutate GameState live for rapid QA verification."
	_style_label(_status_lbl, 6, Color(0.76, 0.88, 0.96))
	vbox.add_child(_status_lbl)


func open_pif_import_dialog() -> void:
	var dlg := FileDialog.new()
	dlg.title = "Select Pokemon Infinite Fusion Folder"
	dlg.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	dlg.access = FileDialog.ACCESS_FILESYSTEM
	dlg.use_native_dialog = true
	dlg.dir_selected.connect(func(dir_path: String) -> void:
		var sync_mgr := get_node_or_null("/root/AssetSyncManager")
		if is_instance_valid(sync_mgr) and sync_mgr.has_method("import_from_local_pif_folder"):
			var summary: Dictionary = sync_mgr.call("import_from_local_pif_folder", dir_path)
			_set_status("PIF Import: %d SFX, %d cries, %d BGM (shiny=%s)" % [
				int(summary.get("sfx_copied", 0)),
				int(summary.get("cries_copied", 0)),
				int(summary.get("bgm_copied", 0)),
				str(summary.get("shiny_chime_imported", false)),
			])
			debug_action_executed.emit("import_pif_audio", dir_path)
		dlg.queue_free()
	)
	dlg.canceled.connect(dlg.queue_free)
	add_child(dlg)
	dlg.popup_centered_ratio(0.75)


func execute_quick_warp(index: int) -> Dictionary:
	if index < 0 or index >= _warp_entries.size():
		return {}
	var target: Dictionary = _warp_entries[index]
	var scene_path := str(target.get("scene_path", "res://scenes/overworld/basalt_haven.tscn"))
	var spawn_id := str(target.get("spawn_id", ""))
	if target.has("zone_id"):
		GameState.mark_zone_visited(str(target["zone_id"]), true, false)
	_set_status("Warping -> %s (%s)" % [str(target["label"]), scene_path])
	debug_action_executed.emit("quick_warp", scene_path)
	if auto_launch_warps_and_battles and is_inside_tree():
		set_console_open(false)
		if get_tree() != null:
			get_tree().paused = false
		GameState.transition_to_scene(scene_path, spawn_id)
	return target


func grant_all_emblems() -> void:
	for tr in GameState.APEX_TRIALS:
		GameState.complete_apex_trial(str(tr["trial_id"]), false)
	GameState.save_game()
	_set_status("Granted all %d Apex Emblems! Level Cap: Lv.%d" % [GameState.cleared_apex_trials.size(), GameState.get_current_level_cap()])
	debug_action_executed.emit("grant_all_emblems", str(GameState.cleared_apex_trials.size()))


func grant_all_field_gear() -> void:
	for gid in ["sonic_breaker", "thermal_skimmer", "conduit_grapple"]:
		GameState.unlock_field_gear(gid, false)
	GameState.save_game()
	_set_status("Unlocked Sonic Breaker, Thermal Skimmer & Conduit Grapple!")
	debug_action_executed.emit("grant_all_field_gear", "3")


func unlock_all_story_flags() -> void:
	var all_flags: Array[String] = [
		"starter_chosen",
		"prof_valencia_intro_done",
		"battle_tutorial_complete",
		"battle_tutorial_completed",
		GameState.StoryFlags.ACT1_SYNDICATE_INTRO_SEEN,
		GameState.StoryFlags.ACT1_KORR_RELAY_CLEARED,
		GameState.StoryFlags.ACT1_IGNITION_FOSSIL_RESOLVED,
		GameState.StoryFlags.ACT2_HUB_LOCKDOWN_CLEARED,
		GameState.StoryFlags.ACT2_CONDUIT_FOSSIL_FREED,
		GameState.StoryFlags.ACT2_VESPERA_REVEAL_SEEN,
		GameState.StoryFlags.ACT3_SPIRE_BREACHED,
		GameState.StoryFlags.ACT3_GAUNTLET_CLEARED,
		GameState.StoryFlags.ACT3_EXTINCTION_FOSSIL_RESOLVED,
		GameState.StoryFlags.PROJECT_KPG_STOPPED,
		GameState.StoryFlags.EPOCH_COUNCIL_CLEARED,
		"epoch_citadel_unlocked",
		"primordial_shelf_unlocked",
	]
	for fk in all_flags:
		GameState.set_flag(fk, true, false)
	for node in GameState.WORLD_MAP_NODES:
		GameState.mark_zone_visited(str(node["zone_id"]), false, false)
	GameState.save_game()
	_set_status("Unlocked all 3-Act StoryFlags & discovered all World Map nodes!")
	debug_action_executed.emit("unlock_all_story_flags", str(all_flags.size()))


func grant_all_fossils_and_relics() -> void:
	for fid in GameState.FOSSIL_CATALOG.keys():
		GameState.bag[str(fid)] = int(GameState.bag.get(str(fid), 0)) + 2
	for rid in GameState.HELD_RELIC_CATALOG.keys():
		GameState.bag[str(rid)] = int(GameState.bag.get(str(rid), 0)) + 1
	for eid in GameState.EVOLUTION_RELICS.keys():
		GameState.bag[str(eid)] = int(GameState.bag.get(str(eid), 0)) + 2
	GameState.save_game()
	_set_status("Granted all Ancient Fossils, Primal/Tech Relics & Evolution Relics!")
	debug_action_executed.emit("grant_all_fossils_and_relics", "ok")


func set_party_level(target_level: int) -> void:
	var lv: int = clampi(target_level, 1, GameState.MAX_LEVEL)
	for mon in GameState.party:
		mon["level"] = lv
		mon["exp"] = 0
		GameState._recalculate_member_stats(mon)
		mon["hp"] = int(mon.get("max_hp", 100))
		mon["moves"] = GameState.get_default_moves_for_level(str(mon.get("species_id", "kindlony")), lv)
	GameState.party_changed.emit()
	GameState.save_game()
	_set_status("Set entire active party to Lv.%d with full HP & updated movesets!" % lv)
	debug_action_executed.emit("set_party_level", str(lv))


func heal_party_now() -> void:
	GameState.heal_full_party(true)
	_set_status("Healed full party (HP, Status & Cooldowns restored)!")
	debug_action_executed.emit("heal_party", "ok")


func grant_economy_and_tms() -> void:
	GameState.wallet += 50000
	GameState.wallet_changed.emit(GameState.wallet)
	GameState.add_battle_points(200, false)
	for tid in GameState.TM_CATALOG.keys():
		GameState.bag[str(tid)] = 1
	GameState.save_game()
	_set_status("Granted +50,000G, +200 BP, and all %d TMs!" % GameState.TM_CATALOG.size())
	debug_action_executed.emit("grant_economy_and_tms", "ok")


func complete_paleodex_now() -> void:
	for spec in GameState.PALEODEX_CATALOG:
		GameState.mark_species_caught(str(spec["id"]), false, false)
	GameState.save_game()
	_set_status("Registered all %d Paleodex catalog species as Caught!" % GameState.PALEODEX_CATALOG.size())
	debug_action_executed.emit("complete_paleodex", str(GameState.PALEODEX_CATALOG.size()))


func build_boss_test_context(boss_id: String) -> Dictionary:
	var key := boss_id.strip_edges().to_lower()
	match key:
		"director_vespera":
			var roster: Array[Dictionary] = [
				GameState.create_creature("pteravolt", 64),
				GameState.create_creature("cryodon", 66),
				GameState.create_creature("extinction_fossil", 68),
			]
			roster[0]["held_item"] = "chrono_capacitor"
			roster[1]["held_item"] = "leftovers"
			roster[2]["held_item"] = "primal_fang"
			return {
				"mode": "trainer",
				"is_syndicate_boss": true,
				"no_story_side_effects": true,
				"trainer_id": "qa_director_vespera",
				"trainer_name": "Director Vespera",
				"party_roster": roster,
				"habitat_id": "obsidian_peak",
				"hazard_preset_id": "storm_conduits",
				"prize_money": 6500,
			}
		"extinction_fossil":
			var leg := GameState.create_creature("extinction_fossil", 70)
			leg["held_item"] = "amber_heart"
			return {
				"mode": "wild",
				"is_legendary": true,
				"fossil_id": "extinction_fossil",
				"no_story_side_effects": true,
				"enemy_creature": leg,
				"habitat_id": "obsidian_peak",
				"hazard_preset_id": "caldera_vents",
			}
		_:
			var roster_vex: Array[Dictionary] = [
				GameState.create_creature("spinosurge", 74),
				GameState.create_creature("tricerock", 75),
				GameState.create_creature("pyrodon", 78),
			]
			roster_vex[0]["held_item"] = "resonance_amp"
			roster_vex[1]["held_item"] = "weakness_policy"
			roster_vex[2]["held_item"] = "amber_heart"
			return {
				"mode": "trainer",
				"is_champion_battle": true,
				"no_story_side_effects": true,
				"trainer_id": "qa_champion_vex",
				"trainer_name": "Champion Vex",
				"party_roster": roster_vex,
				"habitat_id": "obsidian_peak",
				"hazard_preset_id": "tectonic_pulses",
				"prize_money": 9500,
			}


func launch_boss_test_battle(boss_id: String) -> Dictionary:
	var ctx := build_boss_test_context(boss_id)
	_set_status("Launching QA Boss Battle: %s" % boss_id.replace("_", " ").to_upper())
	test_battle_prepared.emit(ctx.duplicate(true))
	debug_action_executed.emit("boss_test_battle", boss_id)
	if auto_launch_warps_and_battles and is_inside_tree():
		set_console_open(false)
		if get_tree() != null:
			get_tree().paused = false
		GameState.launch_battle(ctx)
	return ctx


func _add_grid_btn(grid: GridContainer, label_txt: String, bg: Color, border: Color, cb: Callable) -> void:
	var b := _make_btn(label_txt, bg, border)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	grid.add_child(b)


func _set_status(msg: String) -> void:
	if is_instance_valid(_status_lbl):
		_status_lbl.text = msg


func _make_btn(label_text: String, bg: Color, border: Color) -> Button:
	var btn := Button.new()
	btn.text = label_text
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 6)
	btn.add_theme_stylebox_override("normal", _make_box_style(bg, border.darkened(0.25), 1, 3))
	btn.add_theme_stylebox_override("hover", _make_box_style(bg.lightened(0.16), border, 1, 3))
	btn.add_theme_stylebox_override("focus", _make_box_style(bg.lightened(0.16), border, 1, 3))
	btn.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))
	return btn


func _style_label(lbl: Label, size: int, color: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)


func _make_box_style(_bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxTexture:
	var stem := "frame_bronze_outer" if border_w >= 2 else ("plaque_amber_selected" if border.r > 0.85 and border.g > 0.65 else "plaque_slate_row")
	return MesozoicUIStyle.load_paleo_tech_stylebox(stem, float(pad), float(pad), float(pad), float(pad))

class_name BagPopup
extends CanvasLayer

## Gen 5 Paleo-Tech 6-Pocket Tabbed Bag UI (res://ui/bag_popup.gd).
## Pockets:
##  0. RECOVERY   - Potions, Full Heal, Full Restore, Revive, Max Revive (overworld healing)
##  1. CATCH ORBS - Amber / Great / Ultra / Hollow Orbs
##  2. FOSSILS    - Ancient Fossils for Von Valencius's Revival Matrix
##  3. RELICS     - Held Relics (equip/swap), Vitamins, EV Berries, Evolution Relics (triggers EvolutionPopup)
##  4. TMS        - Reusable Technical Machines (uses GameState.teach_tm_or_tutor_move)
##  5. KEY ITEMS  - Unlocked Field Traversal Gear (Sonic Breaker, Thermal Skimmer, Conduit Grapple) & Shiny Charm

signal closed
signal item_used(item_id: String, party_index: int)

@export var pixel_font: Font

const POCKETS: Array[String] = ["RECOVERY", "ORBS", "FOSSILS", "RELICS", "TMS", "KEY ITEMS"]

var active_pocket: int = 0
var selected_party_index: int = 0

var _pocket_btns: Array[Button] = []
var _party_btns: Array[Button] = []
var _list_box: VBoxContainer = null
var _feedback_lbl: Label = null
var _busy: bool = false


func _ready() -> void:
	layer = 78
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_refresh_all()


func _unhandled_input(event: InputEvent) -> void:
	if _busy:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_popup()
	elif event.is_action_pressed("ui_left"):
		get_viewport().set_input_as_handled()
		set_pocket((active_pocket - 1 + POCKETS.size()) % POCKETS.size())
	elif event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		set_pocket((active_pocket + 1) % POCKETS.size())


func set_pocket(idx: int) -> void:
	active_pocket = clampi(idx, 0, POCKETS.size() - 1)
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	_refresh_all()


func close_popup() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
	closed.emit()
	queue_free()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.07, 0.80)
	root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	root.add_child(margin)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.06, 0.08, 0.13, 0.98), Color(1.0, 0.78, 0.24), 2, 6))
	margin.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	vbox.add_child(header)

	var title := Label.new()
	title.text = "TRAINER BAG & UTILITY RIG"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(title, 9, Color(1.0, 0.88, 0.36))
	header.add_child(title)

	var close_pill := InputPromptPill.new()
	close_pill.configure("ui_cancel", "", Color(0.92, 0.42, 0.46), "ESC", "B", true, pixel_font)
	header.add_child(close_pill)

	var close_btn := _make_btn("CLOSE", Color(0.28, 0.12, 0.14), Color(0.92, 0.38, 0.42))
	close_btn.pressed.connect(close_popup)
	header.add_child(close_btn)

	# 6-Pocket Tab Row
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 2)
	vbox.add_child(tab_row)
	var tab_controls: Array[Control] = []
	for i in range(POCKETS.size()):
		var b := _make_btn(POCKETS[i], Color(0.10, 0.13, 0.20), Color(0.36, 0.46, 0.60))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pi := i
		b.pressed.connect(func() -> void: set_pocket(pi))
		tab_row.add_child(b)
		_pocket_btns.append(b)
		tab_controls.append(b)
	UIFocusHelper.ensure_focus_mode_all(tab_controls)
	UIFocusHelper.wire_horizontal_row(tab_controls, true)
	UIFocusHelper.focus_first_valid(tab_controls, 0)

	# Active Target Party Strip
	var party_row := HBoxContainer.new()
	party_row.add_theme_constant_override("separation", 3)
	vbox.add_child(party_row)
	var target_lbl := Label.new()
	target_lbl.text = "TARGET:"
	_style_label(target_lbl, 6, Color(0.40, 0.92, 1.0))
	party_row.add_child(target_lbl)
	for i in range(GameState.MAX_PARTY_SIZE):
		var pb := _make_btn("-", Color(0.10, 0.13, 0.20), Color(0.35, 0.45, 0.58))
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var p_idx := i
		pb.pressed.connect(func() -> void:
			selected_party_index = p_idx
			_refresh_all()
		)
		party_row.add_child(pb)
		_party_btns.append(pb)

	# Scrollable Pocket List
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 3)
	scroll.add_child(_list_box)

	_feedback_lbl = Label.new()
	_feedback_lbl.text = "Select a target partner above, then USE, EQUIP, or TEACH items."
	_style_label(_feedback_lbl, 6, Color(0.74, 0.88, 0.98))
	vbox.add_child(_feedback_lbl)


func _refresh_all() -> void:
	selected_party_index = clampi(selected_party_index, 0, maxi(0, GameState.party.size() - 1))
	if selected_party_index < GameState.party.size() and bool(GameState.party[selected_party_index].get("is_egg", false)):
		var ready_idx := GameState.get_first_battle_ready_party_index()
		if ready_idx >= 0:
			selected_party_index = ready_idx

	for i in range(_pocket_btns.size()):
		var active := (i == active_pocket)
		_style_btn(_pocket_btns[i], Color(0.24, 0.18, 0.08) if active else Color(0.10, 0.13, 0.20), Color(1.0, 0.80, 0.24) if active else Color(0.36, 0.46, 0.60))

	for i in range(_party_btns.size()):
		var btn := _party_btns[i]
		if i < GameState.party.size():
			var mon: Dictionary = GameState.party[i]
			var is_egg := bool(mon.get("is_egg", false))
			if is_egg:
				var rem := maxi(0, int(mon.get("hatch_steps_remaining", 0)))
				btn.text = "🥚 EGG %d" % rem
				btn.visible = true
				var sel := (i == selected_party_index)
				_style_btn(btn, Color(0.20, 0.16, 0.06) if sel else Color(0.11, 0.10, 0.08), Color("#FFB020") if sel else Color(0.62, 0.48, 0.20))
			else:
				var nm := str(mon.get("display_name", "?")).substr(0, 6).to_upper()
				btn.text = "%s %d/%d" % [nm, int(mon.get("hp", 0)), int(mon.get("max_hp", 1))]
				btn.visible = true
				var sel := (i == selected_party_index)
				_style_btn(btn, Color(0.08, 0.24, 0.28) if sel else Color(0.10, 0.13, 0.20), Color(0.24, 0.94, 1.0) if sel else Color(0.34, 0.44, 0.56))
		else:
			btn.visible = false

	if _list_box == null:
		return
	for ch in _list_box.get_children():
		ch.queue_free()

	match active_pocket:
		0:
			_populate_recovery_pocket()
		1:
			_populate_orbs_pocket()
		2:
			_populate_fossils_pocket()
		3:
			_populate_relics_pocket()
		4:
			_populate_tms_pocket()
		5:
			_populate_key_items_pocket()


func _populate_recovery_pocket() -> void:
	var count := 0
	for raw_id in GameState.RECOVERY_ITEMS.keys():
		var item_id := str(raw_id)
		var qty: int = int(GameState.bag.get(item_id, 0))
		if qty <= 0:
			continue
		count += 1
		var spec: Dictionary = GameState.RECOVERY_ITEMS[item_id] as Dictionary
		_add_item_row(
			"%s  x%d" % [str(spec.get("display_name", item_id)).to_upper(), qty],
			str(spec.get("desc", "")),
			"USE",
			Color(0.12, 0.28, 0.20),
			Color(0.36, 0.94, 0.66),
			func() -> void:
				var res := GameState.use_recovery_item(selected_party_index, item_id, true)
				if bool(res.get("ok", false)):
					if AudioManager != null:
						AudioManager.play_sfx("stat_up", 0.02, -2.0)
					_feedback_lbl.text = "Used %s on %s!" % [item_id.replace("_", " ").to_upper(), _target_name()]
					item_used.emit(item_id, selected_party_index)
					_refresh_all()
				else:
					_feedback_lbl.text = "No effect on %s (%s)." % [_target_name(), str(res.get("reason", ""))]
		)
	if count == 0:
		_add_empty_msg("No Recovery items in Bag.")


func _populate_orbs_pocket() -> void:
	var count := 0
	for raw_id in GameState.CATCH_ORBS_CATALOG.keys():
		var item_id := str(raw_id)
		var qty: int = int(GameState.bag.get(item_id, 0))
		if qty <= 0:
			continue
		count += 1
		var spec: Dictionary = GameState.CATCH_ORBS_CATALOG[item_id] as Dictionary
		_add_info_row(
			"%s  x%d" % [str(spec.get("display_name", item_id)).to_upper(), qty],
			str(spec.get("desc", "Use during wild encounters to capture creatures."))
		)
	if count == 0:
		_add_empty_msg("No Catch Orbs in Bag. Visit Sparkcrag Trading Post!")


func _populate_fossils_pocket() -> void:
	var owned := GameState.get_owned_fossil_item_ids()
	if owned.is_empty():
		_add_empty_msg("No Ancient Fossils yet. Excavate glowing FossilDigSpots across the Basin!")
		return
	for fid in owned:
		var qty: int = int(GameState.bag.get(fid, 0))
		var meta: Dictionary = GameState.FOSSIL_CATALOG[fid] as Dictionary
		_add_info_row(
			"%s  x%d  [%s]" % [str(meta.get("display_name", fid)).to_upper(), qty, str(meta.get("era", "Triassic")).to_upper()],
			"%s  (Revive at Prof. Von Valencius's Lab)" % str(meta.get("lore_blurb", ""))
		)


func _populate_relics_pocket() -> void:
	var count := 0
	# 1. Evolution Relics
	for raw_id in GameState.EVOLUTION_RELICS.keys():
		var item_id := str(raw_id)
		var qty: int = int(GameState.bag.get(item_id, 0))
		if qty <= 0:
			continue
		count += 1
		var spec: Dictionary = GameState.EVOLUTION_RELICS[item_id] as Dictionary
		var can_evo := GameState.can_use_evolution_relic(selected_party_index, item_id)
		_add_item_row(
			"★ %s  x%d" % [str(spec.get("display_name", item_id)).to_upper(), qty],
			str(spec.get("desc", "")),
			"EVOLVE" if can_evo else "INCOMPAT",
			Color(0.26, 0.16, 0.06) if can_evo else Color(0.12, 0.12, 0.16),
			Color(1.0, 0.80, 0.24) if can_evo else Color(0.40, 0.42, 0.48),
			func() -> void:
				var res := GameState.use_evolution_relic(selected_party_index, item_id, false, pixel_font)
				if bool(res.get("ok", false)):
					_feedback_lbl.text = "Activated %s on %s!" % [item_id.replace("_", " ").to_upper(), _target_name()]
					item_used.emit(item_id, selected_party_index)
					_refresh_all()
				else:
					_feedback_lbl.text = "%s cannot evolve with %s." % [_target_name(), item_id.replace("_", " ").to_upper()]
		)

	# 2. Held Relics (Equip / Swap)
	for raw_id in GameState.HELD_RELIC_CATALOG.keys():
		var item_id := str(raw_id)
		var qty: int = int(GameState.bag.get(item_id, 0))
		if qty <= 0:
			continue
		count += 1
		var spec: Dictionary = GameState.HELD_RELIC_CATALOG[item_id] as Dictionary
		_add_item_row(
			"%s  x%d" % [str(spec.get("display_name", item_id)).to_upper(), qty],
			str(spec.get("desc", "")),
			"EQUIP",
			Color(0.10, 0.22, 0.30),
			Color(0.24, 0.92, 1.0),
			func() -> void:
				var res := GameState.equip_held_item_from_bag(selected_party_index, item_id, true)
				if bool(res.get("ok", false)):
					if AudioManager != null:
						AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
					_feedback_lbl.text = "Equipped %s on %s!" % [item_id.replace("_", " ").to_upper(), _target_name()]
					item_used.emit(item_id, selected_party_index)
					_refresh_all()
				else:
					_feedback_lbl.text = "Could not equip %s." % item_id.replace("_", " ").to_upper()
		)

	# 3. Vitamins & EV-Reducing Berries
	for raw_v in GameState.VITAMINS.keys():
		var vid := str(raw_v)
		var qty: int = int(GameState.bag.get(vid, 0))
		if qty <= 0:
			continue
		count += 1
		var vspec: Dictionary = GameState.VITAMINS[vid] as Dictionary
		_add_item_row(
			"%s  x%d" % [str(vspec["label"]), qty],
			"Raises %s EVs by +10 (max 252 per stat / 510 total)." % str(vspec["short"]),
			"FEED +EV",
			Color(0.14, 0.26, 0.18),
			Color(0.44, 0.94, 0.62),
			func() -> void:
				var res := GameState.use_vitamin(selected_party_index, vid, true)
				if bool(res.get("ok", false)):
					_feedback_lbl.text = "%s gained +%d %s EVs!" % [_target_name(), int(res["gained"]), str(vspec["short"])]
					item_used.emit(vid, selected_party_index)
					_refresh_all()
				else:
					_feedback_lbl.text = "%s's %s EVs are already capped!" % [_target_name(), str(vspec["short"])]
		)

	for raw_b in GameState.EV_BERRIES.keys():
		var bid := str(raw_b)
		var qty: int = int(GameState.bag.get(bid, 0))
		if qty <= 0:
			continue
		count += 1
		var bspec: Dictionary = GameState.EV_BERRIES[bid] as Dictionary
		_add_item_row(
			"%s  x%d" % [str(bspec["label"]), qty],
			"Reduces %s EVs by -10 to re-tune training." % str(bspec["short"]),
			"TRIM -EV",
			Color(0.24, 0.14, 0.24),
			Color(0.88, 0.56, 0.96),
			func() -> void:
				var res := GameState.use_ev_berry(selected_party_index, bid, true)
				if bool(res.get("ok", false)):
					_feedback_lbl.text = "Trimmed -%d %s EVs from %s!" % [int(res["reduced"]), str(bspec["short"]), _target_name()]
					item_used.emit(bid, selected_party_index)
					_refresh_all()
				else:
					_feedback_lbl.text = "%s has 0 %s EVs." % [_target_name(), str(bspec["short"])]
		)

	# 4. Ability Capsule & Ability Patch (Build Tuning)
	var cap_qty: int = int(GameState.bag.get("ability_capsule", 0))
	if cap_qty > 0:
		count += 1
		_add_item_row(
			"⚙ ABILITY CAPSULE  x%d" % cap_qty,
			"Swaps standard ability (includes Head & Body parent abilities for fusions).",
			"SWAP ABILITY",
			Color(0.10, 0.24, 0.30),
			Color(0.24, 0.94, 1.0),
			func() -> void:
				var res := GameState.apply_ability_capsule(selected_party_index, "", true)
				if bool(res.get("ok", false)):
					var new_ab := str(res.get("new_ability", "")).replace("_", " ").to_upper()
					_feedback_lbl.text = "%s's ability swapped to %s!" % [_target_name(), new_ab]
					item_used.emit("ability_capsule", selected_party_index)
					_refresh_all()
				else:
					_feedback_lbl.text = "No alternate standard ability for %s." % _target_name()
		)

	var patch_qty: int = int(GameState.bag.get("ability_patch", 0))
	if patch_qty > 0:
		count += 1
		_add_item_row(
			"★ ABILITY PATCH  x%d" % patch_qty,
			"Unlocks & equips Hidden Ability (cycles Head/Body Hidden Abilities on fusions).",
			"UNLOCK HA",
			Color(0.28, 0.16, 0.06),
			Color(1.0, 0.80, 0.24),
			func() -> void:
				var res := GameState.apply_ability_patch(selected_party_index, "", true)
				if bool(res.get("ok", false)):
					var new_ab := str(res.get("new_ability", "")).replace("_", " ").to_upper()
					_feedback_lbl.text = "%s unlocked Hidden Ability: %s!" % [_target_name(), new_ab]
					item_used.emit("ability_patch", selected_party_index)
					_refresh_all()
				else:
					_feedback_lbl.text = "%s already has its Hidden Ability equipped!" % _target_name()
		)

	# 5. Nature Mints (Stat Override)
	for mint_id in GameState.get_usable_mint_item_ids():
		var mqty: int = int(GameState.bag.get(mint_id, 0))
		if mqty <= 0:
			continue
		count += 1
		var target_nat := GameState.get_mint_nature_id(mint_id)
		var nat_summary := GameState.get_nature_summary(target_nat)
		var captured_mint := mint_id
		_add_item_row(
			"❖ %s  x%d" % [mint_id.replace("_", " ").to_upper(), mqty],
			"Overrides stat modifiers to %s." % nat_summary,
			"APPLY MINT",
			Color(0.24, 0.18, 0.08),
			Color(1.0, 0.82, 0.26),
			func() -> void:
				var res := GameState.apply_nature_mint(selected_party_index, captured_mint, true)
				if bool(res.get("ok", false)):
					_feedback_lbl.text = "Applied %s to %s (%s)!" % [captured_mint.replace("_", " ").to_upper(), _target_name(), nat_summary]
					item_used.emit(captured_mint, selected_party_index)
					_refresh_all()
				else:
					_feedback_lbl.text = "%s already uses %s stat modifiers!" % [_target_name(), target_nat.capitalize()]
		)

	if count == 0:
		_add_empty_msg("No Relics, Mints, Ability Capsules, Vitamins, or EV Berries in Bag.")


func _populate_tms_pocket() -> void:
	var count := 0
	for raw_id in GameState.TM_CATALOG.keys():
		var tm_id := str(raw_id)
		if int(GameState.bag.get(tm_id, 0)) <= 0:
			continue
		count += 1
		var spec: Dictionary = GameState.TM_CATALOG[tm_id] as Dictionary
		var move_id := str(spec["move_id"])
		var mv := MoveDatabase.get_move(move_id)
		var mv_title := mv.display_name.to_upper() if mv != null else move_id.replace("_", " ").to_upper()
		var desc := "%s | %s | CD %.1fs [%s]" % [
			mv.element_type.to_upper() if mv != null else "NORMAL",
			("PWR %d" % mv.power) if (mv != null and mv.power > 0) else "STATUS",
			mv.cooldown if mv != null else 2.0,
			str(spec.get("tag", "COVERAGE")),
		]
		_add_item_row(
			"%s  %s  (∞)" % [str(spec["code"]), mv_title],
			desc,
			"TEACH",
			Color(0.14, 0.18, 0.30),
			Color(0.42, 0.88, 1.0),
			func() -> void: _on_teach_tm_pressed(tm_id, move_id)
		)
	if count == 0:
		_add_empty_msg("No TMs owned yet. Clear Apex Trials or visit Sparkcrag Trading Post!")


func _on_teach_tm_pressed(tm_id: String, move_id: String) -> void:
	if _busy:
		return
	_busy = true
	var learned: bool = await GameState.teach_tm_or_tutor_move(selected_party_index, move_id, pixel_font, tm_id)
	_busy = false
	if learned:
		_feedback_lbl.text = "%s learned %s!" % [_target_name(), move_id.replace("_", " ").to_upper()]
		item_used.emit(tm_id, selected_party_index)
	else:
		_feedback_lbl.text = "Did not teach %s (already known or cancelled)." % move_id.replace("_", " ").to_upper()
	_refresh_all()


func _populate_key_items_pocket() -> void:
	# 1. Field Traversal Gear Rig
	for gid in ["sonic_breaker", "thermal_skimmer", "conduit_grapple"]:
		var meta := GameState.get_field_gear_data(gid)
		var unlocked := GameState.has_field_gear(gid)
		var prefix := "%s " % str(meta.get("icon_glyph", "◈")) if unlocked else "🔒 "
		_add_info_row(
			"%s%s  [%s]" % [prefix, str(meta.get("display_name", gid)).to_upper(), "EQUIPPED" if unlocked else "LOCKED"],
			str(meta.get("usage_tip", ""))
		)

	# 2. Shiny Charm
	var has_charm := GameState.has_shiny_charm()
	_add_info_row(
		"%sSHINY CHARM  [%s]" % ["★ " if has_charm else "🔒 ", "ACTIVE (3x SHINY ODDS)" if has_charm else "COMPLETE PALEODEX"],
		"Triples shiny encounter odds across habitats, Fossil Revivals, Preserve, and Hollows."
	)

	# 3. Apex Trial Emblems & Epoch Medal Case
	_add_info_row(
		"APEX EMBLEM CASE  (%d / %d)" % [GameState.cleared_apex_trials.size(), GameState.APEX_TRIALS.size()],
		"Current Level Cap: Lv.%d  |  Emblems: %s" % [
			GameState.get_current_level_cap(),
			"NONE YET" if GameState.trial_emblems.is_empty() else ", ".join(GameState.trial_emblems),
		]
	)

	var medal_summary := EpochMedalManager.get_completion_summary()
	_add_info_row(
		"★ EPOCH MEDAL CASE  (%d / %d — %d%%)" % [int(medal_summary["unlocked"]), int(medal_summary["total"]), int(round(float(medal_summary["percent"])))],
		"Open MEDALS from the Pause Menu to inspect Adventure, Battle, Fusion & Arcade achievements."
	)

	# 4. Starlight Tablet (Astral Rift Sanctuary Relic)
	if int(GameState.bag.get("starlight_tablet", 0)) > 0:
		_add_info_row(
			"★ STARLIGHT TABLET  [KEY RELIC]",
			"Ancient celestial prism that unseals the Astral Rift Sanctuary where Jirachi slumbers."
		)

	# 5. Amber Arcade Token Case & Deep-Core Expedition Satchel
	_add_info_row(
		"◆ AMBER ARCADE TOKEN CASE  (%d TOKENS)" % GameState.game_tokens,
		"Amber Flip Level: Lv.%d  |  Exchange tokens at The Amber Arcade Prize Counter." % GameState.amber_flip_level
	)
	_add_info_row(
		"◈ DEEP-CORE EXPEDITION SATCHEL  (%d ORE)" % GameState.expedition_ore,
		"Saved Legendary Routes: %d / 3  |  Lair Legendaries Captured: %d" % [
			GameState.saved_expedition_routes.size(),
			GameState.captured_expedition_legendaries.size(),
		]
	)


func _add_item_row(title_txt: String, desc_txt: String, btn_txt: String, bg: Color, border: Color, cb: Callable) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_box_style(Color(0.10, 0.13, 0.20), Color(0.28, 0.42, 0.58), 1, 4))
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	card.add_child(hbox)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(info)

	var t := Label.new()
	t.text = title_txt
	_style_label(t, 7, Color(0.98, 0.96, 0.90))
	info.add_child(t)

	var d := Label.new()
	d.text = desc_txt
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(d, 6, Color(0.70, 0.82, 0.92))
	info.add_child(d)

	var btn := _make_btn(btn_txt, bg, border)
	btn.pressed.connect(cb)
	hbox.add_child(btn)
	_list_box.add_child(card)


func _add_info_row(title_txt: String, desc_txt: String) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_box_style(Color(0.09, 0.12, 0.18), Color(0.24, 0.44, 0.60), 1, 4))
	var info := VBoxContainer.new()
	card.add_child(info)
	var t := Label.new()
	t.text = title_txt
	_style_label(t, 7, Color(1.0, 0.88, 0.36))
	info.add_child(t)
	var d := Label.new()
	d.text = desc_txt
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(d, 6, Color(0.76, 0.86, 0.96))
	info.add_child(d)
	_list_box.add_child(card)


func _add_empty_msg(msg: String) -> void:
	var lbl := Label.new()
	lbl.text = msg
	_style_label(lbl, 7, Color(0.68, 0.74, 0.82))
	_list_box.add_child(lbl)


func _target_name() -> String:
	if selected_party_index >= 0 and selected_party_index < GameState.party.size():
		return str(GameState.party[selected_party_index].get("display_name", "PARTNER")).to_upper()
	return "PARTNER"


func _make_btn(label_text: String, bg: Color, border: Color) -> Button:
	var btn := Button.new()
	btn.text = label_text
	_style_btn(btn, bg, border)
	return btn


func _style_btn(btn: Button, bg: Color, border: Color) -> void:
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 6)
	btn.add_theme_stylebox_override("normal", _make_box_style(bg, border.darkened(0.25), 1, 3))
	btn.add_theme_stylebox_override("hover", _make_box_style(bg.lightened(0.14), border, 1, 3))
	btn.add_theme_stylebox_override("focus", _make_box_style(bg.lightened(0.14), border, 1, 3))
	btn.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92))


func _style_label(lbl: Label, size: int, color: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)


func _make_box_style(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(border_w)
	sb.set_content_margin_all(pad)
	return sb

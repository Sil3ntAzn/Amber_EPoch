class_name FuseCruciblePopup
extends CanvasLayer

## Gen 5 Paleo-Tech Fuse Crucible DNA & Tri-Core Splicing UI (res://ui/fuse_crucible_popup.gd).
## Supports two modes:
##  1. DUAL SPLICE (2-Part): Side-by-side Forward (Head A + Body B) and Reversed (Head B + Body A)
##     previews with live stat calculation and [V] CYCLE VARIANT (BADASS / REFERENCE / alts).
##  2. TRI-CORE MODE (3-Part, unlocked via StoryFlags.TRICORE_SPLICER_UNLOCKED):
##     Select 3 unfused party members forming a valid TriCoreRegistry trio, inspect +10% Apex stats
##     and 3–4 compact type pills, choose 4 moves and 1 ability from combined parent pools, pick
##     custom/alt/procedural sprites via [S], and execute Tri-Core Splicing.

signal fusion_completed(party_index: int, creature: Dictionary)
signal triple_fusion_completed(party_index: int, creature: Dictionary)
signal variant_cycled(orientation: String, variant: String, index: int)
signal mode_changed(mode: String)
signal closed

@export var pixel_font: Font

var _mode: String = "dual" # "dual" | "tricore"
var _eligible_indices: Array[int] = []

# Dual mode state
var _slot_a_pos: int = 0
var _slot_b_pos: int = 1
var _focused_orientation: String = "forward" # "forward" | "reversed"
var _forward_variant: String = FusionSpriteBuilder.VARIANT_BADASS
var _forward_variant_idx: int = 0
var _reversed_variant: String = FusionSpriteBuilder.VARIANT_BADASS
var _reversed_variant_idx: int = 0

# Tri-Core mode state
var _tri_pos_a: int = 0
var _tri_pos_b: int = 1
var _tri_pos_c: int = 2
var _tri_move_pool: Array[String] = []
var _tri_selected_moves: Array[String] = []
var _tri_ability_pool: Array[String] = []
var _tri_ability_idx: int = 0
var _tri_sprite_key: String = ""
var _tri_last_trio_key: String = ""
var _active_gallery: SpriteGalleryStrip = null

# Shared UI refs
var _tab_dual_btn: Button = null
var _tab_tri_btn: Button = null
var _dual_container: VBoxContainer = null
var _tri_container: VBoxContainer = null
var _status_lbl: Label = null

# Dual UI refs
var _pair_a_lbl: Label = null
var _pair_b_lbl: Label = null
var _fwd_sprite: TextureRect = null
var _fwd_name_lbl: Label = null
var _fwd_info_lbl: Label = null
var _fwd_var_btn: Button = null
var _fwd_fuse_btn: Button = null
var _rev_sprite: TextureRect = null
var _rev_name_lbl: Label = null
var _rev_info_lbl: Label = null
var _rev_var_btn: Button = null
var _rev_fuse_btn: Button = null

# Tri-Core UI refs
var _tri_slot_lbls: Array[Label] = []
var _tri_sprite: TextureRect = null
var _tri_name_lbl: Label = null
var _tri_types_row: HBoxContainer = null
var _tri_stats_lbl: Label = null
var _tri_ab_lbl: Label = null
var _tri_moves_grid: GridContainer = null
var _tri_sprite_btn: Button = null
var _tri_fuse_btn: Button = null
var _tri_auto_btn: Button = null


func setup(p_font: Font = null) -> void:
	if p_font != null:
		pixel_font = p_font


func _ready() -> void:
	layer = 82
	process_mode = Node.PROCESS_MODE_ALWAYS
	PortedDexLoader.ensure_loaded()
	PortedDexLoader.ensure_manifest_loaded()
	_rebuild_eligible_list()
	_build_ui()
	_refresh_mode_visibility()
	_refresh_previews()


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_active_gallery):
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_popup()
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_Q:
				get_viewport().set_input_as_handled()
				set_mode("dual")
			elif k.keycode == KEY_E:
				get_viewport().set_input_as_handled()
				set_mode("tricore")
			elif _mode == "dual":
				if k.keycode == KEY_V:
					get_viewport().set_input_as_handled()
					if _focused_orientation == "reversed":
						cycle_reversed_variant()
					else:
						cycle_forward_variant()
				elif k.keycode == KEY_LEFT or k.keycode == KEY_A:
					_focused_orientation = "forward"
				elif k.keycode == KEY_RIGHT or k.keycode == KEY_D:
					_focused_orientation = "reversed"
			elif _mode == "tricore":
				if k.keycode == KEY_S:
					get_viewport().set_input_as_handled()
					open_tricore_sprite_gallery()


func get_mode() -> String:
	return _mode


func set_mode(new_mode: String) -> bool:
	var clean := new_mode.strip_edges().to_lower()
	if clean == "tricore":
		if not GameState.is_tricore_splicer_unlocked():
			if is_instance_valid(_status_lbl):
				_status_lbl.text = "🔒 TRI-CORE LOCKED (%d/%d Stabilizer Shards — Visit Prof. Von Valencius at Splice Port!)" % [
					GameState.get_tricore_shard_count(),
					GameState.TRICORE_SHARDS_REQUIRED,
				]
			if AudioManager != null:
				AudioManager.play_sfx("ui_cancel", 0.02, -2.0)
			return false
		_mode = "tricore"
		auto_select_valid_trio()
	else:
		_mode = "dual"

	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -3.0)
	_refresh_mode_visibility()
	_refresh_previews()
	mode_changed.emit(_mode)
	return true


func _rebuild_eligible_list() -> void:
	_eligible_indices.clear()
	for i in range(GameState.party.size()):
		var m: Dictionary = GameState.party[i]
		if not bool(m.get("is_egg", false)) and not bool(m.get("is_fused", false)) and not bool(m.get("is_triple_fused", false)):
			_eligible_indices.append(i)
	_slot_a_pos = 0
	_slot_b_pos = mini(1, maxi(0, _eligible_indices.size() - 1))
	_tri_pos_a = 0
	_tri_pos_b = mini(1, maxi(0, _eligible_indices.size() - 1))
	_tri_pos_c = mini(2, maxi(0, _eligible_indices.size() - 1))


func set_pair_indices(party_idx_a: int, party_idx_b: int) -> bool:
	_rebuild_eligible_list()
	var pos_a := _eligible_indices.find(party_idx_a)
	var pos_b := _eligible_indices.find(party_idx_b)
	if pos_a < 0 or pos_b < 0 or pos_a == pos_b:
		return false
	_slot_a_pos = pos_a
	_slot_b_pos = pos_b
	_forward_variant = FusionSpriteBuilder.VARIANT_BADASS
	_forward_variant_idx = 0
	_reversed_variant = FusionSpriteBuilder.VARIANT_BADASS
	_reversed_variant_idx = 0
	_refresh_previews()
	return true


func get_selected_party_pair() -> Vector2i:
	if _eligible_indices.size() < 2:
		return Vector2i(-1, -1)
	return Vector2i(_eligible_indices[_slot_a_pos], _eligible_indices[_slot_b_pos])


func cycle_slot_a(delta: int) -> void:
	if _eligible_indices.size() < 2:
		return
	_slot_a_pos = posmod(_slot_a_pos + delta, _eligible_indices.size())
	if _slot_a_pos == _slot_b_pos:
		_slot_a_pos = posmod(_slot_a_pos + (1 if delta >= 0 else -1), _eligible_indices.size())
	_forward_variant_idx = 0
	_reversed_variant_idx = 0
	_refresh_previews()


func cycle_slot_b(delta: int) -> void:
	if _eligible_indices.size() < 2:
		return
	_slot_b_pos = posmod(_slot_b_pos + delta, _eligible_indices.size())
	if _slot_b_pos == _slot_a_pos:
		_slot_b_pos = posmod(_slot_b_pos + (1 if delta >= 0 else -1), _eligible_indices.size())
	_forward_variant_idx = 0
	_reversed_variant_idx = 0
	_refresh_previews()


func cycle_forward_variant() -> Dictionary:
	_focused_orientation = "forward"
	var pair := get_selected_party_pair()
	if pair.x < 0 or pair.y < 0:
		return {}
	var h_id := str(GameState.party[pair.x].get("species_id", "")).to_lower()
	var b_id := str(GameState.party[pair.y].get("species_id", "")).to_lower()
	var probe := {
		"head_species_id": h_id,
		"body_species_id": b_id,
		"fusion_sprite_variant": _forward_variant,
		"fusion_sprite_index": _forward_variant_idx,
	}
	var next_slot := FusionSpriteBuilder.cycle_fusion_variant(probe)
	_forward_variant = str(next_slot.get("variant", FusionSpriteBuilder.VARIANT_BADASS))
	_forward_variant_idx = int(next_slot.get("index", 0))
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.03, -2.0)
	_refresh_previews()
	variant_cycled.emit("forward", _forward_variant, _forward_variant_idx)
	return next_slot


func cycle_reversed_variant() -> Dictionary:
	_focused_orientation = "reversed"
	var pair := get_selected_party_pair()
	if pair.x < 0 or pair.y < 0:
		return {}
	var h_id := str(GameState.party[pair.y].get("species_id", "")).to_lower()
	var b_id := str(GameState.party[pair.x].get("species_id", "")).to_lower()
	var probe := {
		"head_species_id": h_id,
		"body_species_id": b_id,
		"fusion_sprite_variant": _reversed_variant,
		"fusion_sprite_index": _reversed_variant_idx,
	}
	var next_slot := FusionSpriteBuilder.cycle_fusion_variant(probe)
	_reversed_variant = str(next_slot.get("variant", FusionSpriteBuilder.VARIANT_BADASS))
	_reversed_variant_idx = int(next_slot.get("index", 0))
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.03, -2.0)
	_refresh_previews()
	variant_cycled.emit("reversed", _reversed_variant, _reversed_variant_idx)
	return next_slot


func confirm_fusion(use_reversed: bool = false, auto_save: bool = false) -> Dictionary:
	var pair := get_selected_party_pair()
	if pair.x < 0 or pair.y < 0:
		return { "ok": false, "reason": "need_two_unfused" }

	var head_idx: int = pair.y if use_reversed else pair.x
	var body_idx: int = pair.x if use_reversed else pair.y
	var chosen_var: String = _reversed_variant if use_reversed else _forward_variant
	var chosen_idx: int = _reversed_variant_idx if use_reversed else _forward_variant_idx

	var res := GameState.fuse_party_members(head_idx, body_idx, chosen_var, chosen_idx, auto_save)
	if not bool(res.get("ok", false)):
		return res

	var fused_mon: Dictionary = res["creature"] as Dictionary
	if AudioManager != null:
		AudioManager.play_jingle("evolution_complete")
		AudioManager.play_cry(str(fused_mon.get("head_species_id", "")), 1.0)
	if is_instance_valid(_status_lbl):
		_status_lbl.text = "✦ SPLICED %s (%s)! ✦" % [str(fused_mon.get("display_name", "???")).to_upper(), chosen_var.to_upper()]
	fusion_completed.emit(int(res["party_index"]), fused_mon)
	_rebuild_eligible_list()
	_refresh_previews()
	return res


# ==============================================================================
# TRI-CORE MODE (3-PART TRIPLE FUSION API & INTERACTIVE CONTROLS)
# ==============================================================================

func get_selected_tricore_indices() -> Array[int]:
	if _eligible_indices.size() < 3:
		return []
	var ia := _eligible_indices[clampi(_tri_pos_a, 0, _eligible_indices.size() - 1)]
	var ib := _eligible_indices[clampi(_tri_pos_b, 0, _eligible_indices.size() - 1)]
	var ic := _eligible_indices[clampi(_tri_pos_c, 0, _eligible_indices.size() - 1)]
	if ia == ib or ia == ic or ib == ic:
		return []
	return [ia, ib, ic]


func set_tricore_indices(idx_a: int, idx_b: int, idx_c: int) -> bool:
	_rebuild_eligible_list()
	var pa := _eligible_indices.find(idx_a)
	var pb := _eligible_indices.find(idx_b)
	var pc := _eligible_indices.find(idx_c)
	if pa < 0 or pb < 0 or pc < 0 or pa == pb or pa == pc or pb == pc:
		return false
	_tri_pos_a = pa
	_tri_pos_b = pb
	_tri_pos_c = pc
	_tri_last_trio_key = ""
	_tri_sprite_key = ""
	_refresh_previews()
	return true


func auto_select_valid_trio() -> bool:
	_rebuild_eligible_list()
	var matches := TriCoreRegistry.find_matching_trios_in_party(GameState.party)
	if matches.is_empty():
		return false
	var idxs: Array = matches[0].get("party_indices", []) as Array
	if idxs.size() != 3:
		return false
	return set_tricore_indices(int(idxs[0]), int(idxs[1]), int(idxs[2]))


func cycle_tricore_slot(slot_num: int, delta: int) -> void:
	if _eligible_indices.size() < 3:
		return
	var cur := _tri_pos_a if slot_num == 0 else (_tri_pos_b if slot_num == 1 else _tri_pos_c)
	var other1 := _tri_pos_b if slot_num == 0 else _tri_pos_a
	var other2 := _tri_pos_c if slot_num != 2 else _tri_pos_b
	var step := 1 if delta >= 0 else -1
	var tries := 0
	cur = posmod(cur + delta, _eligible_indices.size())
	while (cur == other1 or cur == other2) and tries < _eligible_indices.size():
		cur = posmod(cur + step, _eligible_indices.size())
		tries += 1
	if slot_num == 0:
		_tri_pos_a = cur
	elif slot_num == 1:
		_tri_pos_b = cur
	else:
		_tri_pos_c = cur
	_tri_last_trio_key = ""
	_tri_sprite_key = ""
	_refresh_previews()


func cycle_tricore_ability(delta: int) -> String:
	if _tri_ability_pool.is_empty():
		return ""
	_tri_ability_idx = posmod(_tri_ability_idx + delta, _tri_ability_pool.size())
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -3.0)
	_refresh_tricore_preview()
	return get_tricore_selected_ability()


func set_tricore_ability(ab_id: String) -> bool:
	var needle := ab_id.strip_edges().to_lower()
	var idx := _tri_ability_pool.find(needle)
	if idx < 0:
		return false
	_tri_ability_idx = idx
	_refresh_tricore_preview()
	return true


func get_tricore_selected_ability() -> String:
	if _tri_ability_pool.is_empty():
		return ""
	return _tri_ability_pool[clampi(_tri_ability_idx, 0, _tri_ability_pool.size() - 1)]


func toggle_tricore_move(move_id: String) -> Array[String]:
	var clean := move_id.strip_edges().to_lower()
	if clean.is_empty() or not _tri_move_pool.has(clean):
		return _tri_selected_moves.duplicate()
	if _tri_selected_moves.has(clean):
		if _tri_selected_moves.size() > 1:
			_tri_selected_moves.erase(clean)
	else:
		if _tri_selected_moves.size() >= GameState.MAX_MOVES:
			_tri_selected_moves.pop_front()
		_tri_selected_moves.append(clean)
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -3.0)
	_refresh_tricore_move_buttons()
	return _tri_selected_moves.duplicate()


func set_tricore_moves(move_ids: Array) -> Array[String]:
	var next_moves: Array[String] = []
	for raw_m in move_ids:
		var ms := str(raw_m).strip_edges().to_lower()
		if _tri_move_pool.has(ms) and not next_moves.has(ms):
			next_moves.append(ms)
			if next_moves.size() >= GameState.MAX_MOVES:
				break
	if not next_moves.is_empty():
		_tri_selected_moves = next_moves
		_refresh_tricore_move_buttons()
	return _tri_selected_moves.duplicate()


func get_tricore_selected_moves() -> Array[String]:
	return _tri_selected_moves.duplicate()


func open_tricore_sprite_gallery() -> SpriteGalleryStrip:
	if is_instance_valid(_active_gallery):
		return _active_gallery
	var idxs := get_selected_tricore_indices()
	if idxs.size() != 3:
		return null
	var sp_ids: Array[String] = [
		str(GameState.party[idxs[0]].get("species_id", "")).to_lower(),
		str(GameState.party[idxs[1]].get("species_id", "")).to_lower(),
		str(GameState.party[idxs[2]].get("species_id", "")).to_lower(),
	]
	var calc := GameState.compute_triple_fusion_stats(sp_ids, 50, [GameState.party[idxs[0]], GameState.party[idxs[1]], GameState.party[idxs[2]]])
	if not bool(calc.get("ok", false)):
		return null

	var probe_mon: Dictionary = {
		"is_fused": true,
		"is_triple_fused": true,
		"triple_species_ids": calc["triple_species_ids"],
		"display_name": calc["display_name"],
		"selected_sprite_key": _tri_sprite_key,
	}
	var strip := SpriteGalleryStrip.new()
	strip.setup(probe_mon, false, "TRI-CORE SPRITE — %s" % str(calc["display_name"]).to_upper(), pixel_font)
	strip.sprite_selected.connect(func(sk: String, _opt: Dictionary, set_default: bool) -> void:
		_tri_sprite_key = sk
		if set_default:
			var t_arr: Array = calc["triple_species_ids"] as Array
			GameState.set_preferred_species_sprite("%s.%s.%s" % [str(t_arr[0]), str(t_arr[1]), str(t_arr[2])], sk, false)
		_refresh_tricore_preview()
	)
	strip.closed.connect(func() -> void:
		if _active_gallery == strip:
			_active_gallery = null
	)
	_active_gallery = strip
	add_child(strip)
	return strip


func confirm_triple_fusion(auto_save: bool = false) -> Dictionary:
	if not GameState.is_tricore_splicer_unlocked():
		return { "ok": false, "reason": "tricore_locked" }
	var idxs := get_selected_tricore_indices()
	if idxs.size() != 3:
		return { "ok": false, "reason": "need_three_unfused" }

	var res := GameState.fuse_triple_party_members(
		idxs,
		_tri_selected_moves,
		get_tricore_selected_ability(),
		_tri_sprite_key,
		auto_save,
		true
	)
	if not bool(res.get("ok", false)):
		return res

	var fused_mon: Dictionary = res["creature"] as Dictionary
	if AudioManager != null:
		AudioManager.play_jingle("evolution_complete")
		AudioManager.play_cry(str(fused_mon.get("head_species_id", "")), 0.92)
	if is_instance_valid(_status_lbl):
		_status_lbl.text = "✦ TRI-CORE SPLICED %s (+10%% APEX)! ✦" % str(fused_mon.get("display_name", "???")).to_upper()
	triple_fusion_completed.emit(int(res["party_index"]), fused_mon)
	fusion_completed.emit(int(res["party_index"]), fused_mon)
	_rebuild_eligible_list()
	_tri_last_trio_key = ""
	_refresh_previews()
	return res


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
	dim.color = Color(0.02, 0.03, 0.07, 0.84)
	root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 5)
	margin.add_theme_constant_override("margin_bottom", 5)
	root.add_child(margin)

	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.07, 0.13, 0.98), Color(0.76, 0.44, 1.0), 2, 5))
	margin.add_child(frame)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	frame.add_child(vbox)

	# Header + Mode Tabs
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 4)
	vbox.add_child(hdr)

	var title := Label.new()
	title.text = "✦ FUSE CRUCIBLE ✦"
	_style_label(title, 8, Color(1.0, 0.86, 0.36))
	hdr.add_child(title)

	_tab_dual_btn = _make_btn("[Q] DUAL SPLICE", Color(0.10, 0.22, 0.30), Color(0.24, 0.92, 1.0))
	_tab_dual_btn.name = "DualSpliceTabButton"
	_tab_dual_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_dual_btn.pressed.connect(func() -> void: set_mode("dual"))
	hdr.add_child(_tab_dual_btn)

	var tri_unlocked := GameState.is_tricore_splicer_unlocked()
	var tri_label := "[E] ✦ TRI-CORE MODE" if tri_unlocked else "[E] 🔒 TRI-CORE (%d/3)" % GameState.get_tricore_shard_count()
	_tab_tri_btn = _make_btn(tri_label, Color(0.24, 0.16, 0.06) if tri_unlocked else Color(0.14, 0.12, 0.18), Color(1.0, 0.78, 0.22) if tri_unlocked else Color(0.55, 0.48, 0.62))
	_tab_tri_btn.name = "TriCoreTabButton"
	_tab_tri_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_tri_btn.pressed.connect(func() -> void: set_mode("tricore"))
	hdr.add_child(_tab_tri_btn)

	var close_btn := _make_btn("CLOSE", Color(0.28, 0.12, 0.14), Color(0.92, 0.38, 0.42))
	close_btn.pressed.connect(close_popup)
	hdr.add_child(close_btn)

	# === DUAL MODE CONTAINER ===
	_dual_container = VBoxContainer.new()
	_dual_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dual_container.add_theme_constant_override("separation", 4)
	vbox.add_child(_dual_container)

	var sel_row := HBoxContainer.new()
	sel_row.add_theme_constant_override("separation", 4)
	_dual_container.add_child(sel_row)

	var a_prev := _make_btn("<", Color(0.11, 0.15, 0.24), Color(0.24, 0.92, 1.0))
	a_prev.pressed.connect(cycle_slot_a.bind(-1))
	sel_row.add_child(a_prev)

	_pair_a_lbl = Label.new()
	_pair_a_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pair_a_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_pair_a_lbl, 7, Color(0.40, 0.94, 1.0))
	sel_row.add_child(_pair_a_lbl)

	var a_next := _make_btn(">", Color(0.11, 0.15, 0.24), Color(0.24, 0.92, 1.0))
	a_next.pressed.connect(cycle_slot_a.bind(1))
	sel_row.add_child(a_next)

	var plus_lbl := Label.new()
	plus_lbl.text = "  ×  "
	_style_label(plus_lbl, 8, Color(1.0, 0.80, 0.28))
	sel_row.add_child(plus_lbl)

	var b_prev := _make_btn("<", Color(0.16, 0.12, 0.24), Color(0.84, 0.50, 1.0))
	b_prev.pressed.connect(cycle_slot_b.bind(-1))
	sel_row.add_child(b_prev)

	_pair_b_lbl = Label.new()
	_pair_b_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pair_b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_pair_b_lbl, 7, Color(0.88, 0.62, 1.0))
	sel_row.add_child(_pair_b_lbl)

	var b_next := _make_btn(">", Color(0.16, 0.12, 0.24), Color(0.84, 0.50, 1.0))
	b_next.pressed.connect(cycle_slot_b.bind(1))
	sel_row.add_child(b_next)

	var cards := HBoxContainer.new()
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("separation", 6)
	_dual_container.add_child(cards)

	var fwd_parts := _build_preview_card("FORWARD (HEAD A + BODY B)", Color(0.22, 0.92, 1.0), false)
	cards.add_child(fwd_parts["panel"] as Control)
	_fwd_sprite = fwd_parts["sprite"] as TextureRect
	_fwd_name_lbl = fwd_parts["name"] as Label
	_fwd_info_lbl = fwd_parts["info"] as Label
	_fwd_var_btn = fwd_parts["var_btn"] as Button
	_fwd_fuse_btn = fwd_parts["fuse_btn"] as Button

	var rev_parts := _build_preview_card("REVERSED (HEAD B + BODY A)", Color(1.0, 0.68, 0.24), true)
	cards.add_child(rev_parts["panel"] as Control)
	_rev_sprite = rev_parts["sprite"] as TextureRect
	_rev_name_lbl = rev_parts["name"] as Label
	_rev_info_lbl = rev_parts["info"] as Label
	_rev_var_btn = rev_parts["var_btn"] as Button
	_rev_fuse_btn = rev_parts["fuse_btn"] as Button

	# === TRI-CORE MODE CONTAINER ===
	_tri_container = VBoxContainer.new()
	_tri_container.name = "TriCoreContainer"
	_tri_container.visible = false
	_tri_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tri_container.add_theme_constant_override("separation", 3)
	vbox.add_child(_tri_container)

	_build_tricore_ui(_tri_container)

	_status_lbl = Label.new()
	_status_lbl.text = "[V] Cycle Variant   |   [Q/E] Switch Dual / Tri-Core Mode"
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_status_lbl, 6, Color(0.72, 0.84, 0.94))
	vbox.add_child(_status_lbl)


func _build_tricore_ui(parent: VBoxContainer) -> void:
	# Row 1: 3-Slot Party Selectors + Auto-Pick Valid Trio
	var slots_row := HBoxContainer.new()
	slots_row.add_theme_constant_override("separation", 3)
	parent.add_child(slots_row)

	var slot_colors: Array[Color] = [Color(1.0, 0.56, 0.22), Color(0.24, 0.92, 1.0), Color(0.36, 0.96, 0.54)]
	_tri_slot_lbls.clear()
	for si in range(3):
		var col := slot_colors[si]
		var prev_b := _make_btn("<", Color(0.11, 0.14, 0.22), col)
		prev_b.pressed.connect(cycle_tricore_slot.bind(si, -1))
		slots_row.add_child(prev_b)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_label(lbl, 6, col.lightened(0.2))
		slots_row.add_child(lbl)
		_tri_slot_lbls.append(lbl)

		var next_b := _make_btn(">", Color(0.11, 0.14, 0.22), col)
		next_b.pressed.connect(cycle_tricore_slot.bind(si, 1))
		slots_row.add_child(next_b)

	_tri_auto_btn = _make_btn("AUTO TRIO", Color(0.22, 0.16, 0.06), Color(1.0, 0.80, 0.24))
	_tri_auto_btn.pressed.connect(func() -> void: auto_select_valid_trio())
	slots_row.add_child(_tri_auto_btn)

	# Row 2: Left Preview Card + Right Ability & 4-Move Selector
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	parent.add_child(body)

	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(126.0, 0.0)
	left_panel.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.09, 0.16, 0.98), Color(1.0, 0.78, 0.22), 1, 4))
	body.add_child(left_panel)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 2)
	left_panel.add_child(lv)

	_tri_sprite = TextureRect.new()
	_tri_sprite.name = "TriCorePreviewSprite"
	_tri_sprite.custom_minimum_size = Vector2(56.0, 56.0)
	_tri_sprite.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tri_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_tri_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tri_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lv.add_child(_tri_sprite)

	_tri_name_lbl = Label.new()
	_tri_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_tri_name_lbl, 7, Color(1.0, 0.90, 0.38))
	lv.add_child(_tri_name_lbl)

	_tri_types_row = HBoxContainer.new()
	_tri_types_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_tri_types_row.add_theme_constant_override("separation", 2)
	lv.add_child(_tri_types_row)

	_tri_stats_lbl = Label.new()
	_tri_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tri_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_tri_stats_lbl, 6, Color(0.84, 0.94, 1.0))
	lv.add_child(_tri_stats_lbl)

	_tri_sprite_btn = _make_btn("[S] CHANGE SPRITE", Color(0.09, 0.19, 0.28), Color(0.24, 0.94, 1.0))
	_tri_sprite_btn.pressed.connect(func() -> void: open_tricore_sprite_gallery())
	lv.add_child(_tri_sprite_btn)

	# Right panel: Ability Selector + 4-Move Picker Grid + Fuse Button
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.09, 0.16, 0.98), Color(0.24, 0.92, 1.0), 1, 4))
	body.add_child(right_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 3)
	right_panel.add_child(rv)

	var ab_row := HBoxContainer.new()
	ab_row.add_theme_constant_override("separation", 3)
	rv.add_child(ab_row)

	var ab_prev := _make_btn("<", Color(0.12, 0.16, 0.24), Color(1.0, 0.80, 0.26))
	ab_prev.pressed.connect(cycle_tricore_ability.bind(-1))
	ab_row.add_child(ab_prev)

	_tri_ab_lbl = Label.new()
	_tri_ab_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tri_ab_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_tri_ab_lbl, 6, Color(1.0, 0.88, 0.42))
	ab_row.add_child(_tri_ab_lbl)

	var ab_next := _make_btn(">", Color(0.12, 0.16, 0.24), Color(1.0, 0.80, 0.26))
	ab_next.pressed.connect(cycle_tricore_ability.bind(1))
	ab_row.add_child(ab_next)

	var mv_hdr := Label.new()
	mv_hdr.text = "SELECT 4 MOVES FROM COMBINED 3-PARENT POOL:"
	_style_label(mv_hdr, 6, Color(0.64, 0.90, 1.0))
	rv.add_child(mv_hdr)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(scroll)

	_tri_moves_grid = GridContainer.new()
	_tri_moves_grid.columns = 3
	_tri_moves_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tri_moves_grid.add_theme_constant_override("h_separation", 3)
	_tri_moves_grid.add_theme_constant_override("v_separation", 3)
	scroll.add_child(_tri_moves_grid)

	_tri_fuse_btn = _make_btn("✦ EXECUTE TRI-CORE SPLICE (+10% APEX) ✦", Color(0.28, 0.18, 0.04), Color(1.0, 0.82, 0.24))
	_tri_fuse_btn.name = "TriCoreConfirmButton"
	_tri_fuse_btn.pressed.connect(func() -> void: confirm_triple_fusion(false))
	rv.add_child(_tri_fuse_btn)


func _refresh_mode_visibility() -> void:
	if _dual_container == null or _tri_container == null:
		return
	var is_tri := (_mode == "tricore")
	_dual_container.visible = not is_tri
	_tri_container.visible = is_tri

	var tri_unlocked := GameState.is_tricore_splicer_unlocked()
	if is_instance_valid(_tab_dual_btn):
		_tab_dual_btn.add_theme_stylebox_override("normal", _make_style(Color(0.08, 0.26, 0.34) if not is_tri else Color(0.10, 0.13, 0.20), Color(0.24, 0.94, 1.0) if not is_tri else Color(0.36, 0.48, 0.60), 1, 3))
	if is_instance_valid(_tab_tri_btn):
		_tab_tri_btn.text = "[E] ✦ TRI-CORE MODE" if tri_unlocked else "[E] 🔒 TRI-CORE (%d/3)" % GameState.get_tricore_shard_count()
		_tab_tri_btn.add_theme_stylebox_override("normal", _make_style(Color(0.32, 0.20, 0.05) if is_tri else (Color(0.16, 0.13, 0.08) if tri_unlocked else Color(0.12, 0.10, 0.16)), Color(1.0, 0.82, 0.24) if is_tri else (Color(0.76, 0.58, 0.20) if tri_unlocked else Color(0.45, 0.40, 0.52)), 1, 3))


func _build_preview_card(heading: String, accent: Color, is_reversed: bool) -> Dictionary:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.09, 0.15, 0.98), accent, 1, 5))

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	panel.add_child(v)

	var h := Label.new()
	h.text = heading
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(h, 6, accent)
	v.add_child(h)

	var spr := TextureRect.new()
	spr.custom_minimum_size = Vector2(56.0, 56.0)
	spr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	v.add_child(spr)

	var name_l := Label.new()
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(name_l, 8, Color(1.0, 0.94, 0.48))
	v.add_child(name_l)

	var info_l := Label.new()
	info_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(info_l, 6, Color(0.84, 0.92, 0.98))
	v.add_child(info_l)

	var var_btn := _make_btn("[V] CYCLE VARIANT (BADASS)", Color(0.16, 0.12, 0.26), Color(0.82, 0.50, 1.0))
	if is_reversed:
		var_btn.pressed.connect(func() -> void: cycle_reversed_variant())
	else:
		var_btn.pressed.connect(func() -> void: cycle_forward_variant())
	v.add_child(var_btn)

	var fuse_btn := _make_btn("⚡ FUSE REVERSED" if is_reversed else "⚡ FUSE FORWARD", accent.darkened(0.68), accent)
	fuse_btn.pressed.connect(func() -> void: confirm_fusion(is_reversed, false))
	v.add_child(fuse_btn)

	return {
		"panel": panel,
		"sprite": spr,
		"name": name_l,
		"info": info_l,
		"var_btn": var_btn,
		"fuse_btn": fuse_btn,
	}


func _refresh_previews() -> void:
	_refresh_mode_visibility()
	if _mode == "tricore":
		_refresh_tricore_preview()
		return
	if _pair_a_lbl == null:
		return
	var pair := get_selected_party_pair()
	if pair.x < 0 or pair.y < 0:
		_pair_a_lbl.text = "NEED 2 UNFUSED"
		_pair_b_lbl.text = "PARTY MEMBERS"
		_fwd_fuse_btn.disabled = true
		_rev_fuse_btn.disabled = true
		_fwd_var_btn.disabled = true
		_rev_var_btn.disabled = true
		_fwd_name_lbl.text = "---"
		_rev_name_lbl.text = "---"
		_fwd_info_lbl.text = "Catch or defuse at least 2 unfused creatures to splice DNA."
		_rev_info_lbl.text = ""
		return

	var mon_a: Dictionary = GameState.party[pair.x]
	var mon_b: Dictionary = GameState.party[pair.y]
	var sp_a := str(mon_a.get("species_id", "")).to_lower()
	var sp_b := str(mon_b.get("species_id", "")).to_lower()
	var lv := clampi(int(round(float(int(mon_a.get("level", 1)) + int(mon_b.get("level", 1))) * 0.5)), 1, GameState.MAX_LEVEL)
	var shiny := bool(mon_a.get("is_shiny", false)) or bool(mon_b.get("is_shiny", false))

	_pair_a_lbl.text = "A: %s Lv.%d" % [str(mon_a.get("display_name", sp_a.capitalize())).to_upper(), int(mon_a.get("level", 1))]
	_pair_b_lbl.text = "B: %s Lv.%d" % [str(mon_b.get("display_name", sp_b.capitalize())).to_upper(), int(mon_b.get("level", 1))]

	_fwd_fuse_btn.disabled = false
	_rev_fuse_btn.disabled = false
	_fwd_var_btn.disabled = false
	_rev_var_btn.disabled = false

	# Forward Preview (Head A + Body B)
	var fwd_calc := GameState.compute_fusion_stats(sp_a, sp_b, lv, mon_a, mon_b)
	var fwd_vis := FusionSpriteBuilder.apply_fusion_visual(_fwd_sprite, sp_a, sp_b, shiny, "", _forward_variant, _forward_variant_idx)
	_fwd_name_lbl.text = str(fwd_calc["display_name"]).to_upper()
	var f_bs: Dictionary = fwd_calc["base_stats"] as Dictionary
	_fwd_info_lbl.text = "%s\nHP %d  ATK %d  SPA %d  SPE %d" % [
		" / ".join(PackedStringArray(fwd_calc["types"] as Array)).to_upper(),
		int(f_bs["hp"]), int(f_bs["atk"]), int(f_bs["sp_atk"]), int(f_bs["spd"]),
	]
	var fwd_src := "CUSTOM" if bool(fwd_vis.get("is_custom_sprite", false)) else "SHADER"
	_fwd_var_btn.text = "[V] %s (%s)" % [_forward_variant.to_upper(), fwd_src]

	# Reversed Preview (Head B + Body A)
	var rev_calc := GameState.compute_fusion_stats(sp_b, sp_a, lv, mon_b, mon_a)
	var rev_vis := FusionSpriteBuilder.apply_fusion_visual(_rev_sprite, sp_b, sp_a, shiny, "", _reversed_variant, _reversed_variant_idx)
	_rev_name_lbl.text = str(rev_calc["display_name"]).to_upper()
	var r_bs: Dictionary = rev_calc["base_stats"] as Dictionary
	_rev_info_lbl.text = "%s\nHP %d  ATK %d  SPA %d  SPE %d" % [
		" / ".join(PackedStringArray(rev_calc["types"] as Array)).to_upper(),
		int(r_bs["hp"]), int(r_bs["atk"]), int(r_bs["sp_atk"]), int(r_bs["spd"]),
	]
	var rev_src := "CUSTOM" if bool(rev_vis.get("is_custom_sprite", false)) else "SHADER"
	_rev_var_btn.text = "[V] %s (%s)" % [_reversed_variant.to_upper(), rev_src]


func _refresh_tricore_preview() -> void:
	if _tri_name_lbl == null:
		return
	var idxs := get_selected_tricore_indices()
	for ch in _tri_types_row.get_children():
		ch.queue_free()

	if idxs.size() != 3:
		for si in range(_tri_slot_lbls.size()):
			_tri_slot_lbls[si].text = "SLOT %d: ---" % (si + 1)
		_tri_name_lbl.text = "NEED 3 UNFUSED"
		_tri_stats_lbl.text = "Bring 3 unfused party members forming a valid Tri-Core Trio."
		_tri_ab_lbl.text = "ABILITY: ---"
		_tri_fuse_btn.disabled = true
		_tri_sprite_btn.disabled = true
		_tri_move_pool.clear()
		_tri_selected_moves.clear()
		_tri_ability_pool.clear()
		_refresh_tricore_move_buttons()
		return

	var mons: Array[Dictionary] = [GameState.party[idxs[0]], GameState.party[idxs[1]], GameState.party[idxs[2]]]
	var sp_ids: Array[String] = []
	var lv_sum := 0.0
	var any_shiny := false
	for si in range(3):
		var sp := str(mons[si].get("species_id", "")).to_lower()
		sp_ids.append(sp)
		lv_sum += float(int(mons[si].get("level", 1)))
		if bool(mons[si].get("is_shiny", false)):
			any_shiny = true
		_tri_slot_lbls[si].text = "%s L%d" % [str(mons[si].get("display_name", sp.capitalize())).left(6).to_upper(), int(mons[si].get("level", 1))]

	var lv := clampi(int(round(lv_sum / 3.0)), 1, GameState.MAX_LEVEL)
	var calc := GameState.compute_triple_fusion_stats(sp_ids, lv, mons)
	if not bool(calc.get("ok", false)):
		_tri_name_lbl.text = "NO VALID TRIO"
		_tri_stats_lbl.text = "Select a registered Starter, Legendary, or Fossil Trio (or press AUTO TRIO)."
		_tri_ab_lbl.text = "ABILITY: ---"
		_tri_sprite.texture = null
		_tri_sprite.material = null
		_tri_fuse_btn.disabled = true
		_tri_sprite_btn.disabled = true
		_tri_move_pool.clear()
		_tri_selected_moves.clear()
		_tri_ability_pool.clear()
		_refresh_tricore_move_buttons()
		return

	var trio_key := str(calc["trio_id"])
	if trio_key != _tri_last_trio_key:
		_tri_last_trio_key = trio_key
		_tri_move_pool.clear()
		for m in (calc["move_pool"] as Array):
			_tri_move_pool.append(str(m))
		_tri_selected_moves = _tri_move_pool.slice(0, GameState.MAX_MOVES)
		_tri_ability_pool.clear()
		for a in (calc["ability_pool"] as Array):
			_tri_ability_pool.append(str(a))
		_tri_ability_idx = 0

	var probe_mon: Dictionary = {
		"is_fused": true,
		"is_triple_fused": true,
		"triple_species_ids": calc["triple_species_ids"],
		"is_shiny": any_shiny,
		"selected_sprite_key": _tri_sprite_key,
	}
	FusionSpriteBuilder.apply_creature_visual(_tri_sprite, probe_mon)

	_tri_name_lbl.text = "✦ %s ✦" % str(calc["display_name"]).to_upper()
	var t_list: Array = calc["types"] as Array
	for raw_t in t_list:
		var t_str := str(raw_t)
		var t_col: Color = MoveDatabase.TYPE_COLORS.get(t_str, Color(0.76, 0.80, 0.86)) as Color
		var pill := PanelContainer.new()
		var sb := _make_style(t_col.darkened(0.68), t_col, 1, 1)
		sb.content_margin_left = 3
		sb.content_margin_right = 3
		pill.add_theme_stylebox_override("panel", sb)
		var tl := Label.new()
		tl.text = str(BattleHUD.COMPACT_TYPE_TAGS.get(t_str.to_lower(), t_str.left(3).to_upper()))
		_style_label(tl, 5, t_col.lightened(0.26))
		pill.add_child(tl)
		_tri_types_row.add_child(pill)

	var bs: Dictionary = calc["base_stats"] as Dictionary
	_tri_stats_lbl.text = "+10%% APEX BONUS\nHP %d  ATK %d  DEF %d\nSPA %d  SPD %d  SPE %d" % [
		int(bs["hp"]), int(bs["atk"]), int(bs["def"]), int(bs["sp_atk"]), int(bs["sp_def"]), int(bs["spd"]),
	]
	var cur_ab := get_tricore_selected_ability()
	_tri_ab_lbl.text = "ABILITY: %s (%d/%d)" % [
		cur_ab.replace("_", " ").to_upper(),
		_tri_ability_idx + 1,
		maxi(1, _tri_ability_pool.size()),
	]
	_tri_fuse_btn.disabled = false
	_tri_sprite_btn.disabled = false
	_refresh_tricore_move_buttons()


func _refresh_tricore_move_buttons() -> void:
	if _tri_moves_grid == null:
		return
	for ch in _tri_moves_grid.get_children():
		ch.queue_free()
	for mv_id in _tri_move_pool:
		var picked := _tri_selected_moves.has(mv_id)
		var mv := MoveDatabase.get_move(mv_id)
		var disp := mv.display_name.to_upper() if mv != null else mv_id.replace("_", " ").to_upper()
		var elem := mv.element_type if mv != null else "Normal"
		var col: Color = MoveDatabase.TYPE_COLORS.get(elem, Color(0.60, 0.72, 0.84)) as Color
		var btn := _make_btn(
			("✓ " if picked else "") + disp.left(11),
			col.darkened(0.56) if picked else Color(0.09, 0.11, 0.18),
			Color(1.0, 0.88, 0.34) if picked else col.darkened(0.25)
		)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cap_mv := mv_id
		btn.pressed.connect(func() -> void: toggle_tricore_move(cap_mv))
		_tri_moves_grid.add_child(btn)


func _make_btn(text: String, bg: Color, border: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 6)
	btn.add_theme_stylebox_override("normal", _make_style(bg, border.darkened(0.25), 1, 3))
	btn.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.14), border, 1, 3))
	btn.add_theme_stylebox_override("focus", _make_style(bg.lightened(0.18), border, 2, 3))
	btn.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	return btn


func _make_style(bg: Color, border: Color, bw: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(bw)
	sb.set_content_margin_all(pad)
	return sb


func _style_label(lbl: Label, size: int, color: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)

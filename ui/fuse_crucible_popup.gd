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
var _pair_signature := ""
var _art_choices := ["", ""]
var _inherit_body := [false, false]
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
var _custom_filter_btn: Button = null
var _partner_strip_row: HBoxContainer = null
var _custom_only_mode: bool = false
var _fwd_sprite: TextureRect = null
var _fwd_shiny_vfx: ShinySparkleVFX = null
var _fwd_name_lbl: Label = null
var _fwd_art_badge_lbl: Label = null
var _fwd_info_lbl: Label = null
var _fwd_alt_row: PanelContainer = null
var _fwd_alt_lbl: Label = null
var _fwd_alt_prev_btn: Button = null
var _fwd_alt_next_btn: Button = null
var _fwd_var_btn: Button = null
var _fwd_fuse_btn: Button = null
var _rev_sprite: TextureRect = null
var _rev_shiny_vfx: ShinySparkleVFX = null
var _rev_name_lbl: Label = null
var _rev_art_badge_lbl: Label = null
var _rev_info_lbl: Label = null
var _rev_alt_row: PanelContainer = null
var _rev_alt_lbl: Label = null
var _rev_alt_prev_btn: Button = null
var _rev_alt_next_btn: Button = null
var _rev_var_btn: Button = null
var _rev_fuse_btn: Button = null

# Tri-Core UI refs
var _tri_slot_lbls: Array[Label] = []
var _tri_sprite: TextureRect = null
var _tri_shiny_vfx: ShinySparkleVFX = null
var _tri_name_lbl: Label = null
var _tri_types_row: HBoxContainer = null
var _tri_stats_lbl: Label = null
var _tri_ab_lbl: Label = null
var _tri_moves_grid: GridContainer = null
var _tri_sprite_btn: Button = null
var _tri_fuse_btn: Button = null
var _tri_auto_btn: Button = null
var _tri_padlock_icon: TextureRect = null
var _tri_lock_banner: PanelContainer = null
var _tri_lock_banner_lbl: Label = null
var _tri_current_locked: bool = false
var _tri_current_lock_hint: String = ""
var _tri_current_boss_id: String = ""
static var _padlock_tex_cache: ImageTexture = null


func setup(p_font: Font = null) -> void:
	if p_font != null:
		pixel_font = p_font


func _ready() -> void:
	layer = 82
	process_mode = Node.PROCESS_MODE_ALWAYS
	MesozoicUIStyle.push_modal_overlay(self)
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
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
				if k.keycode == KEY_S:
					get_viewport().set_input_as_handled()
					open_dual_sprite_gallery(_focused_orientation == "reversed")
				elif k.keycode == KEY_B:
					get_viewport().set_input_as_handled()
					_toggle_ability(_focused_orientation == "reversed")
				elif k.keycode == KEY_V:
					get_viewport().set_input_as_handled()
					if _focused_orientation == "reversed":
						cycle_reversed_variant()
					else:
						cycle_forward_variant()
				elif k.keycode == KEY_C:
					get_viewport().set_input_as_handled()
					toggle_custom_art_filter()
				elif k.keycode == KEY_LEFT or k.keycode == KEY_A:
					_focused_orientation = "forward"
				elif k.keycode == KEY_RIGHT or k.keycode == KEY_D:
					_focused_orientation = "reversed"
			elif _mode == "tricore":
				if k.keycode == KEY_S:
					get_viewport().set_input_as_handled()
					open_tricore_sprite_gallery()
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			match jb.button_index:
				JOY_BUTTON_B:
					get_viewport().set_input_as_handled()
					close_popup()
				JOY_BUTTON_LEFT_SHOULDER:
					get_viewport().set_input_as_handled()
					set_mode("dual")
				JOY_BUTTON_RIGHT_SHOULDER:
					get_viewport().set_input_as_handled()
					set_mode("tricore")
				JOY_BUTTON_DPAD_LEFT:
					if _mode == "dual":
						get_viewport().set_input_as_handled()
						_focused_orientation = "forward"
				JOY_BUTTON_DPAD_RIGHT:
					if _mode == "dual":
						get_viewport().set_input_as_handled()
						_focused_orientation = "reversed"
				JOY_BUTTON_Y:
					get_viewport().set_input_as_handled()
					if _mode == "dual":
						if _focused_orientation == "reversed":
							cycle_reversed_variant()
						else:
							cycle_forward_variant()
					else:
						open_tricore_sprite_gallery()
				JOY_BUTTON_X:
					if _mode == "dual":
						get_viewport().set_input_as_handled()
						toggle_custom_art_filter()


func get_mode() -> String:
	return _mode


func set_mode(new_mode: String) -> bool:
	var clean := new_mode.strip_edges().to_lower()
	if clean == "tricore":
		if not GameState.is_tricore_splicer_unlocked():
			if is_instance_valid(_status_lbl):
				_status_lbl.text = "[LOCKED] TRI-CORE (%d/%d Stabilizer Shards — Visit Prof. von Valencius at Splice Port!)" % [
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


func _pair_has_custom_art(party_idx_a: int, party_idx_b: int) -> Dictionary:
	if party_idx_a < 0 or party_idx_b < 0 or party_idx_a >= GameState.party.size() or party_idx_b >= GameState.party.size():
		return { "fwd": false, "rev": false, "any": false }
	var sp_a := str(GameState.party[party_idx_a].get("species_id", "")).strip_edges().to_lower()
	var sp_b := str(GameState.party[party_idx_b].get("species_id", "")).strip_edges().to_lower()
	var f_ok := FusionSpriteBuilder.has_custom_fusion_sprite(sp_a, sp_b)
	var r_ok := FusionSpriteBuilder.has_custom_fusion_sprite(sp_b, sp_a)
	return { "fwd": f_ok, "rev": r_ok, "any": f_ok or r_ok }


func count_custom_art_pairs_in_party() -> int:
	var cnt := 0
	for i in range(_eligible_indices.size()):
		for j in range(i + 1, _eligible_indices.size()):
			var info := _pair_has_custom_art(_eligible_indices[i], _eligible_indices[j])
			if bool(info["any"]):
				cnt += 1
	return cnt


func jump_to_next_custom_pair() -> bool:
	if _eligible_indices.size() < 2:
		return false
	var custom_pairs: Array[Vector2i] = []
	for i in range(_eligible_indices.size()):
		for j in range(i + 1, _eligible_indices.size()):
			if bool(_pair_has_custom_art(_eligible_indices[i], _eligible_indices[j])["any"]):
				custom_pairs.append(Vector2i(i, j))
	if custom_pairs.is_empty():
		return false
	var cur_a := mini(_slot_a_pos, _slot_b_pos)
	var cur_b := maxi(_slot_a_pos, _slot_b_pos)
	var cur_idx := -1
	for k in range(custom_pairs.size()):
		if custom_pairs[k].x == cur_a and custom_pairs[k].y == cur_b:
			cur_idx = k
			break
	var next_p: Vector2i = custom_pairs[(cur_idx + 1) % custom_pairs.size()]
	_slot_a_pos = next_p.x
	_slot_b_pos = next_p.y
	_forward_variant_idx = 0
	_reversed_variant_idx = 0
	_refresh_previews()
	return true


func toggle_custom_art_filter() -> bool:
	_custom_only_mode = not _custom_only_mode
	if _custom_only_mode:
		var jumped := jump_to_next_custom_pair()
		if not jumped and is_instance_valid(_status_lbl):
			_status_lbl.text = "No ★ Custom Art pairs currently in party — Dual-Resonance Forms ready!"
	else:
		_refresh_previews()
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -3.0)
	return _custom_only_mode


func select_partner_b_pos(pos_b: int) -> void:
	if pos_b < 0 or pos_b >= _eligible_indices.size() or pos_b == _slot_a_pos:
		return
	_slot_b_pos = pos_b
	_forward_variant_idx = 0
	_reversed_variant_idx = 0
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -3.0)
	_refresh_previews()


func cycle_slot_a(delta: int) -> void:
	if _eligible_indices.size() < 2:
		return
	if _custom_only_mode and jump_to_next_custom_pair():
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
	if _custom_only_mode:
		var tries := 0
		var cand := _slot_b_pos
		while tries < _eligible_indices.size():
			cand = posmod(cand + (1 if delta >= 0 else -1), _eligible_indices.size())
			tries += 1
			if cand == _slot_a_pos:
				continue
			if bool(_pair_has_custom_art(_eligible_indices[_slot_a_pos], _eligible_indices[cand])["any"]):
				_slot_b_pos = cand
				_forward_variant_idx = 0
				_reversed_variant_idx = 0
				_refresh_previews()
				return
		if jump_to_next_custom_pair():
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
	_art_choices[0] = FusionSpriteBuilder.key_for_variant(h_id, b_id, _forward_variant, _forward_variant_idx)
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
	_art_choices[1] = FusionSpriteBuilder.key_for_variant(h_id, b_id, _reversed_variant, _reversed_variant_idx)
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.03, -2.0)
	_refresh_previews()
	variant_cycled.emit("reversed", _reversed_variant, _reversed_variant_idx)
	return next_slot


func cycle_forward_alt(delta: int) -> int:
	_focused_orientation = "forward"
	var pair := get_selected_party_pair()
	if pair.x < 0 or pair.y < 0:
		return -1
	var h_id := str(GameState.party[pair.x].get("species_id", "")).to_lower()
	var b_id := str(GameState.party[pair.y].get("species_id", "")).to_lower()
	var pair_k := "%s.%s" % [h_id, b_id]
	var total := SpriteRegistry.get_alt_count(pair_k)
	if total <= 1:
		return 0
	_forward_variant = FusionSpriteBuilder.VARIANT_BADASS
	_forward_variant_idx = posmod(_forward_variant_idx + delta, total)
	_art_choices[0] = "if_alt:%d" % _forward_variant_idx
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.03, -2.0)
	_refresh_previews()
	variant_cycled.emit("forward", _forward_variant, _forward_variant_idx)
	return _forward_variant_idx


func cycle_reversed_alt(delta: int) -> int:
	_focused_orientation = "reversed"
	var pair := get_selected_party_pair()
	if pair.x < 0 or pair.y < 0:
		return -1
	var h_id := str(GameState.party[pair.y].get("species_id", "")).to_lower()
	var b_id := str(GameState.party[pair.x].get("species_id", "")).to_lower()
	var pair_k := "%s.%s" % [h_id, b_id]
	var total := SpriteRegistry.get_alt_count(pair_k)
	if total <= 1:
		return 0
	_reversed_variant = FusionSpriteBuilder.VARIANT_BADASS
	_reversed_variant_idx = posmod(_reversed_variant_idx + delta, total)
	_art_choices[1] = "if_alt:%d" % _reversed_variant_idx
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.03, -2.0)
	_refresh_previews()
	variant_cycled.emit("reversed", _reversed_variant, _reversed_variant_idx)
	return _reversed_variant_idx


var preserve_higher_level: bool = false


func _toggle_ability(reverse: bool) -> void:
	_focused_orientation = "reversed" if reverse else "forward"
	_inherit_body[int(reverse)] = not _inherit_body[int(reverse)]
	_refresh_previews()


func _show_ability(label: Label, head: Dictionary, body: Dictionary, reverse: bool) -> void:
	var source := body if _inherit_body[int(reverse)] else head
	var ability := str(source.get("ability", ""))
	if ability.is_empty():
		ability = str(head.get("ability", ""))
	label.text = "[B] " + ability.replace("_", " ").to_upper()
	label.tooltip_text = "Click to inherit the other parent's ability"


func _dual_preview(head: String, body: String, shiny: bool, reverse: bool) -> Dictionary:
	return {"is_fused":true, "head_species_id":head, "body_species_id":body,
		"is_shiny":shiny, "selected_sprite_key":_art_choices[int(reverse)]}


func open_dual_sprite_gallery(reverse: bool) -> SpriteGalleryStrip:
	if is_instance_valid(_active_gallery):
		return _active_gallery
	var pair := get_selected_party_pair()
	if pair.x < 0 or pair.y < 0:
		return null
	_focused_orientation = "reversed" if reverse else "forward"
	var head: Dictionary = GameState.party[pair.y if reverse else pair.x]
	var body: Dictionary = GameState.party[pair.x if reverse else pair.y]
	var key := "%s.%s" % [head.species_id, body.species_id]
	var preview := _dual_preview(head.species_id, body.species_id, bool(head.get("is_shiny", false)) or bool(body.get("is_shiny", false)), reverse)
	var strip := SpriteGalleryStrip.new()
	strip.setup(preview, false, "CHOOSE SPRITE  /  " + _focused_orientation.to_upper(), pixel_font)
	strip.sprite_selected.connect(func(sk: String, opt: Dictionary, set_default: bool) -> void:
		_art_choices[int(reverse)] = sk
		var variant := FusionSpriteBuilder.VARIANT_REFERENCE if opt.category == "REFERENCE" else FusionSpriteBuilder.VARIANT_BADASS
		var idx := int(sk.get_slice(":", 1)) if sk.contains(":") else 0
		if reverse:
			_reversed_variant = variant
			_reversed_variant_idx = idx
		else:
			_forward_variant = variant
			_forward_variant_idx = idx
		if set_default:
			GameState.set_preferred_species_sprite(key, sk)
		_refresh_previews()
	)
	strip.closed.connect(func() -> void: _active_gallery = null)
	_active_gallery = strip
	add_child(strip)
	return strip


func confirm_fusion(use_reversed: bool = false, auto_save: bool = false) -> Dictionary:
	var pair := get_selected_party_pair()
	if pair.x < 0 or pair.y < 0:
		return { "ok": false, "reason": "need_two_unfused" }

	var head_idx: int = pair.y if use_reversed else pair.x
	var body_idx: int = pair.x if use_reversed else pair.y
	var max_parent_lv: int = maxi(int(GameState.party[head_idx].get("level", 1)), int(GameState.party[body_idx].get("level", 1)))
	var chosen_var: String = _reversed_variant if use_reversed else _forward_variant
	var chosen_idx: int = _reversed_variant_idx if use_reversed else _forward_variant_idx

	var res := GameState.fuse_party_members(head_idx, body_idx, chosen_var, chosen_idx, false, _inherit_body[int(use_reversed)], _art_choices[int(use_reversed)])
	if not bool(res.get("ok", false)):
		return res

	var fused_idx: int = int(res["party_index"])
	if preserve_higher_level and fused_idx >= 0 and fused_idx < GameState.party.size():
		if int(GameState.party[fused_idx].get("level", 1)) < max_parent_lv:
			GameState.party[fused_idx]["level"] = max_parent_lv
			GameState._recalculate_member_stats(GameState.party[fused_idx])
			GameState.party[fused_idx]["hp"] = int(GameState.party[fused_idx].get("max_hp", 20))
			res["creature"] = GameState.party[fused_idx].duplicate(true)
			GameState.party_changed.emit()

	var fused_mon: Dictionary = res["creature"] as Dictionary
	if auto_save:
		GameState.save_game()
	if AudioManager != null:
		AudioManager.play_jingle("evolution_complete")
		AudioManager.play_cry(fused_mon, 1.0)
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
		"is_shiny": idxs.any(func(i: int) -> bool: return bool(GameState.party[i].get("is_shiny", false))),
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

	var sp_check: Array[String] = [
		str(GameState.party[idxs[0]].get("species_id", "")).to_lower(),
		str(GameState.party[idxs[1]].get("species_id", "")).to_lower(),
		str(GameState.party[idxs[2]].get("species_id", "")).to_lower(),
	]
	var boss_fid := TriCoreRegistry.resolve_triple_fusion_id(sp_check)
	if not boss_fid.is_empty() and not GameState.is_triple_fusion_unlocked(boss_fid):
		var lock_hint := GameState.get_triple_boss_unlock_hint(boss_fid)
		if is_instance_valid(_status_lbl):
			_status_lbl.text = lock_hint
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, -2.0)
		return {
			"ok": false,
			"locked": true,
			"fusion_id": boss_fid,
			"unlock_hint": lock_hint,
			"reason": lock_hint,
		}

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
		AudioManager.play_cry(fused_mon, 0.96)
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
	frame.name = "FuseCrucibleOuterFrame"
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_theme_stylebox_override("panel", MesozoicUIStyle.make_carved_bronze_outer_frame_9slice(8, 6))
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
	_style_label(title, 8, MesozoicUIStyle.COL_AMBER_BRIGHT)
	hdr.add_child(title)

	_tab_dual_btn = _make_btn("[Q] DUAL SPLICE", MesozoicUIStyle.COL_BASALT_RAISED, MesozoicUIStyle.COL_AMBER_GOLD)
	_tab_dual_btn.name = "DualSpliceTabButton"
	_tab_dual_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_dual_btn.pressed.connect(func() -> void: set_mode("dual"))
	hdr.add_child(_tab_dual_btn)

	var tri_unlocked := GameState.is_tricore_splicer_unlocked()
	var tri_label := "[E] ✦ TRI-CORE MODE" if tri_unlocked else "[E] TRI-CORE (%d/3)" % GameState.get_tricore_shard_count()
	_tab_tri_btn = _make_btn(tri_label, MesozoicUIStyle.COL_BASALT_RAISED, MesozoicUIStyle.COL_BRONZE_BORDER)
	_tab_tri_btn.name = "TriCoreTabButton"
	_tab_tri_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_tri_btn.pressed.connect(func() -> void: set_mode("tricore"))
	hdr.add_child(_tab_tri_btn)

	var close_btn := _make_btn("CLOSE", Color("#331919"), MesozoicUIStyle.COL_DANGER_CRIMSON)
	MesozoicUIStyle.style_bronze_button(close_btn, pixel_font, 6, false, true)
	close_btn.pressed.connect(close_popup)
	hdr.add_child(close_btn)

	# === DUAL MODE CONTAINER ===
	_dual_container = VBoxContainer.new()
	_dual_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dual_container.add_theme_constant_override("separation", 2)
	vbox.add_child(_dual_container)

	var sel_row := HBoxContainer.new()
	sel_row.add_theme_constant_override("separation", 4)
	_dual_container.add_child(sel_row)

	var a_prev := _make_btn("<", MesozoicUIStyle.COL_BASALT_RAISED, MesozoicUIStyle.COL_BRONZE_LIGHT)
	MesozoicUIStyle.style_bronze_button(a_prev, pixel_font, 6, false)
	a_prev.pressed.connect(cycle_slot_a.bind(-1))
	sel_row.add_child(a_prev)

	_pair_a_lbl = Label.new()
	_pair_a_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pair_a_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pair_a_lbl.clip_text = true
	_pair_a_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_label(_pair_a_lbl, 6, MesozoicUIStyle.COL_AMBER_BRIGHT)
	sel_row.add_child(_pair_a_lbl)

	var a_next := _make_btn(">", MesozoicUIStyle.COL_BASALT_RAISED, MesozoicUIStyle.COL_BRONZE_LIGHT)
	MesozoicUIStyle.style_bronze_button(a_next, pixel_font, 6, false)
	a_next.pressed.connect(cycle_slot_a.bind(1))
	sel_row.add_child(a_next)

	var plus_lbl := Label.new()
	plus_lbl.text = " × "
	_style_label(plus_lbl, 7, MesozoicUIStyle.COL_AMBER_GOLD)
	sel_row.add_child(plus_lbl)

	var b_prev := _make_btn("<", MesozoicUIStyle.COL_BASALT_RAISED, MesozoicUIStyle.COL_BRONZE_LIGHT)
	MesozoicUIStyle.style_bronze_button(b_prev, pixel_font, 6, false)
	b_prev.pressed.connect(cycle_slot_b.bind(-1))
	sel_row.add_child(b_prev)

	_pair_b_lbl = Label.new()
	_pair_b_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pair_b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pair_b_lbl.clip_text = true
	_pair_b_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_label(_pair_b_lbl, 6, MesozoicUIStyle.COL_CREAM_TEXT)
	sel_row.add_child(_pair_b_lbl)

	var b_next := _make_btn(">", MesozoicUIStyle.COL_BASALT_RAISED, MesozoicUIStyle.COL_BRONZE_LIGHT)
	MesozoicUIStyle.style_bronze_button(b_next, pixel_font, 6, false)
	b_next.pressed.connect(cycle_slot_b.bind(1))
	sel_row.add_child(b_next)

	_custom_filter_btn = _make_btn("[C] ★ CUSTOM", MesozoicUIStyle.COL_BASALT_RAISED, MesozoicUIStyle.COL_AMBER_GOLD)
	_custom_filter_btn.name = "CustomArtFilterButton"
	MesozoicUIStyle.style_bronze_button(_custom_filter_btn, pixel_font, 5, false)
	_custom_filter_btn.pressed.connect(func() -> void: toggle_custom_art_filter())
	sel_row.add_child(_custom_filter_btn)

	# Party Partner Quick-Strip showing ★ Custom Fusion Art vs ◈ Dual-Resonance BEFORE selecting Partner B!
	_partner_strip_row = HBoxContainer.new()
	_partner_strip_row.name = "PartnerCustomBadgeStrip"
	_partner_strip_row.add_theme_constant_override("separation", 2)
	_dual_container.add_child(_partner_strip_row)

	var cards := HBoxContainer.new()
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("separation", 6)
	_dual_container.add_child(cards)

	var fwd_parts := _build_preview_card("FORWARD (HEAD A + BODY B)", MesozoicUIStyle.COL_BRONZE_LIGHT, false)
	cards.add_child(fwd_parts["panel"] as Control)
	_fwd_sprite = fwd_parts["sprite"] as TextureRect
	_fwd_shiny_vfx = fwd_parts["shiny_vfx"] as ShinySparkleVFX
	_fwd_name_lbl = fwd_parts["name"] as Label
	_fwd_art_badge_lbl = fwd_parts["art_badge"] as Label
	_fwd_info_lbl = fwd_parts["info"] as Label
	_fwd_alt_row = fwd_parts["alt_row"] as PanelContainer
	_fwd_alt_lbl = fwd_parts["alt_lbl"] as Label
	_fwd_alt_prev_btn = fwd_parts["alt_prev"] as Button
	_fwd_alt_next_btn = fwd_parts["alt_next"] as Button
	_fwd_var_btn = fwd_parts["var_btn"] as Button
	_fwd_fuse_btn = fwd_parts["fuse_btn"] as Button

	var rev_parts := _build_preview_card("REVERSED (HEAD B + BODY A)", MesozoicUIStyle.COL_AMBER_GOLD, true)
	cards.add_child(rev_parts["panel"] as Control)
	_rev_sprite = rev_parts["sprite"] as TextureRect
	_rev_shiny_vfx = rev_parts["shiny_vfx"] as ShinySparkleVFX
	_rev_name_lbl = rev_parts["name"] as Label
	_rev_art_badge_lbl = rev_parts["art_badge"] as Label
	_rev_info_lbl = rev_parts["info"] as Label
	_rev_alt_row = rev_parts["alt_row"] as PanelContainer
	_rev_alt_lbl = rev_parts["alt_lbl"] as Label
	_rev_alt_prev_btn = rev_parts["alt_prev"] as Button
	_rev_alt_next_btn = rev_parts["alt_next"] as Button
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
	_status_lbl.clip_text = true
	_status_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_label(_status_lbl, 6, MesozoicUIStyle.COL_MUTED_SAND)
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
	left_panel.name = "TriCorePreviewCard"
	left_panel.custom_minimum_size = Vector2(130.0, 0.0)
	left_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	left_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 5.0, 6.0, 5.0))
	body.add_child(left_panel)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 2)
	left_panel.add_child(lv)

	var sprite_bezel := PanelContainer.new()
	sprite_bezel.name = "TriCoreSpriteBezel"
	sprite_bezel.custom_minimum_size = Vector2(70.0, 70.0)
	sprite_bezel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sprite_bezel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sprite_bezel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite_bezel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_riveted_bronze_portrait_bezel_9slice(4, true))
	lv.add_child(sprite_bezel)

	var sprite_stage := Control.new()
	sprite_stage.name = "TriCoreSpriteStage"
	sprite_stage.custom_minimum_size = Vector2(60.0, 60.0)
	sprite_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sprite_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sprite_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite_bezel.add_child(sprite_stage)

	_tri_sprite = TextureRect.new()
	_tri_sprite.name = "TriCorePreviewSprite"
	_tri_sprite.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tri_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_tri_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tri_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite_stage.add_child(_tri_sprite)

	_tri_shiny_vfx = ShinySparkleVFX.new()
	_tri_shiny_vfx.name = "TriCoreShinySparkleVFX"
	_tri_shiny_vfx.z_index = 2
	_tri_shiny_vfx.scale = Vector2(0.55, 0.55)
	sprite_stage.add_child(_tri_shiny_vfx)
	_tri_shiny_vfx.set_emission_extents(Vector2(36.0, 36.0))
	_tri_shiny_vfx.position = Vector2(30.0, 30.0)
	sprite_stage.resized.connect(func() -> void:
		if is_instance_valid(_tri_shiny_vfx):
			_tri_shiny_vfx.position = sprite_stage.size * 0.5
	)

	_tri_padlock_icon = TextureRect.new()
	_tri_padlock_icon.name = "TriCoreBasaltPadlock"
	_tri_padlock_icon.texture = _make_basalt_padlock_texture()
	_tri_padlock_icon.set_anchors_preset(Control.PRESET_CENTER)
	_tri_padlock_icon.offset_left = -13.0
	_tri_padlock_icon.offset_right = 13.0
	_tri_padlock_icon.offset_top = -15.0
	_tri_padlock_icon.offset_bottom = 15.0
	_tri_padlock_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_tri_padlock_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tri_padlock_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tri_padlock_icon.visible = false
	sprite_stage.add_child(_tri_padlock_icon)

	_tri_name_lbl = Label.new()
	_tri_name_lbl.name = "TriCoreNameLabel"
	_tri_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_tri_name_lbl, 7, MesozoicUIStyle.COL_AMBER_BRIGHT)
	lv.add_child(_tri_name_lbl)

	_tri_types_row = HBoxContainer.new()
	_tri_types_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_tri_types_row.add_theme_constant_override("separation", 2)
	lv.add_child(_tri_types_row)

	_tri_stats_lbl = Label.new()
	_tri_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tri_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_tri_stats_lbl, 6, MesozoicUIStyle.COL_CREAM_TEXT)
	lv.add_child(_tri_stats_lbl)

	_tri_sprite_btn = _make_btn("[S] CHANGE SPRITE", MesozoicUIStyle.COL_BASALT_RAISED, MesozoicUIStyle.COL_BRONZE_BORDER)
	_tri_sprite_btn.pressed.connect(func() -> void: open_tricore_sprite_gallery())
	lv.add_child(_tri_sprite_btn)

	# Right panel: Ability Selector + 4-Move Picker Grid + Lock Gate Banner + Fuse Button
	var right_panel := PanelContainer.new()
	right_panel.name = "TriCoreConfigPanel"
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	right_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 5.0, 6.0, 5.0))
	body.add_child(right_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 3)
	right_panel.add_child(rv)

	var ab_row := HBoxContainer.new()
	ab_row.add_theme_constant_override("separation", 3)
	rv.add_child(ab_row)

	var ab_prev := _make_btn("<", MesozoicUIStyle.COL_BASALT_RAISED, MesozoicUIStyle.COL_AMBER_GOLD)
	ab_prev.pressed.connect(cycle_tricore_ability.bind(-1))
	ab_row.add_child(ab_prev)

	_tri_ab_lbl = Label.new()
	_tri_ab_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tri_ab_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_tri_ab_lbl, 6, MesozoicUIStyle.COL_AMBER_BRIGHT)
	ab_row.add_child(_tri_ab_lbl)

	var ab_next := _make_btn(">", MesozoicUIStyle.COL_BASALT_RAISED, MesozoicUIStyle.COL_AMBER_GOLD)
	ab_next.pressed.connect(cycle_tricore_ability.bind(1))
	ab_row.add_child(ab_next)

	var mv_hdr := Label.new()
	mv_hdr.text = "SELECT 4 MOVES FROM COMBINED 3-PARENT POOL:"
	_style_label(mv_hdr, 6, MesozoicUIStyle.COL_MUTED_SAND)
	rv.add_child(mv_hdr)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(scroll)
	rv.add_child(scroll)

	_tri_moves_grid = GridContainer.new()
	_tri_moves_grid.columns = 3
	_tri_moves_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tri_moves_grid.add_theme_constant_override("h_separation", 3)
	_tri_moves_grid.add_theme_constant_override("v_separation", 3)
	scroll.add_child(_tri_moves_grid)

	# Carved-Bronze Boss-Defeat Lock Gate Banner (shown whenever the selected Triple Fusion boss is undefeated)
	_tri_lock_banner = PanelContainer.new()
	_tri_lock_banner.name = "TriCoreBossLockBanner"
	_tri_lock_banner.visible = false
	_tri_lock_banner.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tri_lock_banner.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", 6.0, 3.0, 6.0, 3.0))
	rv.add_child(_tri_lock_banner)

	var lock_hb := HBoxContainer.new()
	lock_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	lock_hb.add_theme_constant_override("separation", 5)
	_tri_lock_banner.add_child(lock_hb)

	var mini_lock := TextureRect.new()
	mini_lock.name = "TriCoreBannerPadlockIcon"
	mini_lock.texture = _make_basalt_padlock_texture()
	mini_lock.custom_minimum_size = Vector2(12.0, 14.0)
	mini_lock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mini_lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mini_lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mini_lock.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lock_hb.add_child(mini_lock)

	_tri_lock_banner_lbl = Label.new()
	_tri_lock_banner_lbl.name = "TriCoreBossLockHintLabel"
	_tri_lock_banner_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tri_lock_banner_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tri_lock_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_tri_lock_banner_lbl, 5, Color("#FFE8B0"))
	lock_hb.add_child(_tri_lock_banner_lbl)

	_tri_fuse_btn = _make_btn("✦ EXECUTE TRI-CORE SPLICE (+10% APEX) ✦", Color("#2B1F11"), MesozoicUIStyle.COL_AMBER_GOLD)
	_tri_fuse_btn.name = "TriCoreConfirmButton"
	MesozoicUIStyle.style_bronze_button(_tri_fuse_btn, pixel_font, 6, true, false)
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
		MesozoicUIStyle.style_bronze_button(_tab_dual_btn, pixel_font, 6, not is_tri)
	if is_instance_valid(_tab_tri_btn):
		_tab_tri_btn.text = "[E] ✦ TRI-CORE MODE" if tri_unlocked else "[E] TRI-CORE (%d/3)" % GameState.get_tricore_shard_count()
		MesozoicUIStyle.style_bronze_button(_tab_tri_btn, pixel_font, 6, is_tri)


func _build_preview_card(heading: String, accent: Color, is_reversed: bool) -> Dictionary:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(6, 5, accent))

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	panel.add_child(v)

	var h := Label.new()
	h.text = heading
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(h, 6, accent)
	v.add_child(h)

	var spr := TextureRect.new()
	spr.custom_minimum_size = Vector2(52.0, 45.0)
	spr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.mouse_filter = Control.MOUSE_FILTER_STOP
	spr.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	spr.tooltip_text = "Choose sprite [S]"
	spr.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			spr.accept_event()
			open_dual_sprite_gallery(is_reversed)
	)
	v.add_child(spr)

	var sh_vfx := ShinySparkleVFX.new()
	sh_vfx.name = "RevShinySparkleVFX" if is_reversed else "FwdShinySparkleVFX"
	sh_vfx.z_index = 2
	sh_vfx.scale = Vector2(0.58, 0.58)
	spr.add_child(sh_vfx)
	sh_vfx.set_emission_extents(Vector2(38.0, 34.0))
	sh_vfx.position = Vector2(72.0, 36.0)
	spr.resized.connect(func() -> void:
		if is_instance_valid(sh_vfx):
			sh_vfx.position = spr.size * 0.5
	)

	var name_l := Label.new()
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_label(name_l, 8, MesozoicUIStyle.COL_AMBER_BRIGHT)
	v.add_child(name_l)

	var art_badge_l := Label.new()
	art_badge_l.name = "RevArtBadgeLabel" if is_reversed else "FwdArtBadgeLabel"
	art_badge_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(art_badge_l, 6, Color("#FFE48A"))
	art_badge_l.mouse_filter = Control.MOUSE_FILTER_STOP
	art_badge_l.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	art_badge_l.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			art_badge_l.accept_event()
			_toggle_ability(is_reversed)
	)
	v.add_child(art_badge_l)

	var info_l := Label.new()
	info_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(info_l, 6, MesozoicUIStyle.COL_CREAM_TEXT)
	v.add_child(info_l)

	# Carved-bronze < / > Infinite Fusion Custom Alt Sprite Cycler (shown when alt_count > 1)
	var alt_row := PanelContainer.new()
	alt_row.name = "RevAltCyclerRow" if is_reversed else "FwdAltCyclerRow"
	alt_row.visible = false
	alt_row.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	alt_row.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 3.0, 1.0, 3.0, 1.0))
	v.add_child(alt_row)

	var alt_hb := HBoxContainer.new()
	alt_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	alt_hb.add_theme_constant_override("separation", 3)
	alt_row.add_child(alt_hb)

	var alt_prev := Button.new()
	alt_prev.name = "RevAltPrevBtn" if is_reversed else "FwdAltPrevBtn"
	alt_prev.text = "<"
	alt_prev.custom_minimum_size = Vector2(18.0, 13.0)
	alt_prev.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(alt_prev, pixel_font, 6, false)
	if is_reversed:
		alt_prev.pressed.connect(func() -> void: cycle_reversed_alt(-1))
	else:
		alt_prev.pressed.connect(func() -> void: cycle_forward_alt(-1))
	alt_hb.add_child(alt_prev)

	var alt_lbl := Label.new()
	alt_lbl.name = "RevAltLabel" if is_reversed else "FwdAltLabel"
	alt_lbl.text = "STD (1/1)"
	alt_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	alt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	alt_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(alt_lbl, 6, MesozoicUIStyle.COL_AMBER_BRIGHT)
	alt_hb.add_child(alt_lbl)

	var alt_next := Button.new()
	alt_next.name = "RevAltNextBtn" if is_reversed else "FwdAltNextBtn"
	alt_next.text = ">"
	alt_next.custom_minimum_size = Vector2(18.0, 13.0)
	alt_next.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(alt_next, pixel_font, 6, false)
	if is_reversed:
		alt_next.pressed.connect(func() -> void: cycle_reversed_alt(1))
	else:
		alt_next.pressed.connect(func() -> void: cycle_forward_alt(1))
	alt_hb.add_child(alt_next)

	var var_btn := _make_btn("[V] SPRITE: APEX <> CLASSIC", MesozoicUIStyle.COL_BASALT_RAISED, MesozoicUIStyle.COL_BRONZE_BORDER)
	MesozoicUIStyle.style_bronze_button(var_btn, pixel_font, 6, false)
	if is_reversed:
		var_btn.pressed.connect(func() -> void: cycle_reversed_variant())
	else:
		var_btn.pressed.connect(func() -> void: cycle_forward_variant())
	v.add_child(var_btn)

	var fuse_btn := _make_btn("✦ FUSE REVERSED" if is_reversed else "✦ FUSE FORWARD", Color("#2B1F11"), MesozoicUIStyle.COL_AMBER_GOLD)
	MesozoicUIStyle.style_bronze_button(fuse_btn, pixel_font, 6, true)
	fuse_btn.pressed.connect(func() -> void: confirm_fusion(is_reversed, false))
	v.add_child(fuse_btn)

	return {
		"panel": panel,
		"sprite": spr,
		"shiny_vfx": sh_vfx,
		"name": name_l,
		"art_badge": art_badge_l,
		"info": info_l,
		"alt_row": alt_row,
		"alt_lbl": alt_lbl,
		"alt_prev": alt_prev,
		"alt_next": alt_next,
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
		if is_instance_valid(_fwd_alt_row):
			_fwd_alt_row.visible = false
		if is_instance_valid(_rev_alt_row):
			_rev_alt_row.visible = false
		return

	var mon_a: Dictionary = GameState.party[pair.x]
	var mon_b: Dictionary = GameState.party[pair.y]
	var sp_a := str(mon_a.get("species_id", "")).to_lower()
	var sp_b := str(mon_b.get("species_id", "")).to_lower()
	var lv := clampi(int(round(float(int(mon_a.get("level", 1)) + int(mon_b.get("level", 1))) * 0.5)), 1, GameState.MAX_LEVEL)
	var shiny := bool(mon_a.get("is_shiny", false)) or bool(mon_b.get("is_shiny", false))

	_pair_a_lbl.text = "A:%s L%d" % [GameState._clean_fusion_name_part(str(mon_a.get("display_name", sp_a.capitalize()))).to_upper(), int(mon_a.get("level", 1))]
	_pair_b_lbl.text = "B:%s L%d" % [GameState._clean_fusion_name_part(str(mon_b.get("display_name", sp_b.capitalize()))).to_upper(), int(mon_b.get("level", 1))]

	_fwd_fuse_btn.disabled = false
	_rev_fuse_btn.disabled = false
	_fwd_var_btn.disabled = false
	_rev_var_btn.disabled = false

	# Forward Preview (Head A + Body B)
	var fwd_pair_k := "%s.%s" % [sp_a, sp_b]
	var signature := "%d/%d/%s" % [pair.x, pair.y, fwd_pair_k]
	if _pair_signature != signature:
		_pair_signature = signature
		_art_choices = [GameState.get_preferred_species_sprite(fwd_pair_k), GameState.get_preferred_species_sprite(sp_b + "." + sp_a)]
		_inherit_body = [false, false]
		_forward_variant = FusionSpriteBuilder.VARIANT_BADASS
		_reversed_variant = FusionSpriteBuilder.VARIANT_BADASS
		_forward_variant_idx = 0
		_reversed_variant_idx = 0
	var fwd_alt_cnt := SpriteRegistry.get_alt_count(fwd_pair_k)
	var fwd_calc := GameState.compute_fusion_stats(sp_a, sp_b, lv, mon_a, mon_b)
	var fwd_vis := FusionSpriteBuilder.apply_creature_visual(_fwd_sprite, _dual_preview(sp_a, sp_b, shiny, false))
	SpriteIdleAnimator.apply_to_canvas_item(_fwd_sprite, fwd_pair_k, 0.0)
	if is_instance_valid(_fwd_shiny_vfx):
		_fwd_shiny_vfx.set_ambient_active(shiny)
		if shiny:
			_fwd_shiny_vfx.play_entry_burst()
	_fwd_name_lbl.text = str(fwd_calc["display_name"]).to_upper()
	var f_bs: Dictionary = fwd_calc["base_stats"] as Dictionary
	_fwd_info_lbl.text = "%s\nHP %d  ATK %d  SPA %d  SPE %d" % [
		" / ".join(PackedStringArray(fwd_calc["types"] as Array)).to_upper(),
		int(f_bs["hp"]), int(f_bs["atk"]), int(f_bs["sp_atk"]), int(f_bs["spd"]),
	]
	if is_instance_valid(_fwd_alt_row):
		_fwd_alt_row.visible = fwd_alt_cnt > 1
		if fwd_alt_cnt > 1 and is_instance_valid(_fwd_alt_lbl):
			_fwd_alt_lbl.text = SpriteRegistry.get_alt_label(fwd_pair_k, _forward_variant_idx)
	var is_self_pair: bool = (sp_a == sp_b)
	var fwd_is_custom := bool(fwd_vis.get("is_custom_sprite", false))
	_show_ability(_fwd_art_badge_lbl, mon_a, mon_b, false)
	var fwd_src := "+25% XP" if is_self_pair else ("CUSTOM" if fwd_is_custom else "LOCAL")
	var fwd_v_lbl := "TRIBUTE" if "reference" in str(_art_choices[0]) else "APEX"
	_fwd_var_btn.text = "[V] %s (%s)" % [fwd_v_lbl, fwd_src]

	# Reversed Preview (Head B + Body A)
	var rev_pair_k := "%s.%s" % [sp_b, sp_a]
	var rev_alt_cnt := SpriteRegistry.get_alt_count(rev_pair_k)
	var rev_calc := GameState.compute_fusion_stats(sp_b, sp_a, lv, mon_b, mon_a)
	var rev_vis := FusionSpriteBuilder.apply_creature_visual(_rev_sprite, _dual_preview(sp_b, sp_a, shiny, true))
	SpriteIdleAnimator.apply_to_canvas_item(_rev_sprite, rev_pair_k, 1.6)
	if is_instance_valid(_rev_shiny_vfx):
		_rev_shiny_vfx.set_ambient_active(shiny)
		if shiny:
			_rev_shiny_vfx.play_entry_burst()
	_rev_name_lbl.text = str(rev_calc["display_name"]).to_upper()
	var r_bs: Dictionary = rev_calc["base_stats"] as Dictionary
	_rev_info_lbl.text = "%s\nHP %d  ATK %d  SPA %d  SPE %d" % [
		" / ".join(PackedStringArray(rev_calc["types"] as Array)).to_upper(),
		int(r_bs["hp"]), int(r_bs["atk"]), int(r_bs["sp_atk"]), int(r_bs["spd"]),
	]
	if is_instance_valid(_rev_alt_row):
		_rev_alt_row.visible = rev_alt_cnt > 1
		if rev_alt_cnt > 1 and is_instance_valid(_rev_alt_lbl):
			_rev_alt_lbl.text = SpriteRegistry.get_alt_label(rev_pair_k, _reversed_variant_idx)
	var rev_is_custom := bool(rev_vis.get("is_custom_sprite", false))
	_show_ability(_rev_art_badge_lbl, mon_b, mon_a, true)
	var rev_src := "+25% XP" if is_self_pair else ("CUSTOM" if rev_is_custom else "LOCAL")
	var rev_v_lbl := "TRIBUTE" if "reference" in str(_art_choices[1]) else "APEX"
	_rev_var_btn.text = "[V] %s (%s)" % [rev_v_lbl, rev_src]

	_refresh_partner_custom_strip(pair.x)


func _refresh_partner_custom_strip(party_idx_a: int) -> void:
	if not is_instance_valid(_partner_strip_row):
		return
	for ch in _partner_strip_row.get_children():
		ch.queue_free()
	var total_custom := count_custom_art_pairs_in_party()
	if is_instance_valid(_custom_filter_btn):
		_custom_filter_btn.text = "[C] ★ ONLY (%d)" % total_custom if _custom_only_mode else "[C] ★ CUSTOM (%d)" % total_custom
		MesozoicUIStyle.style_bronze_button(_custom_filter_btn, pixel_font, 5, _custom_only_mode)
	var lbl := Label.new()
	lbl.text = "PARTNERS:"
	_style_label(lbl, 5, MesozoicUIStyle.COL_MUTED_SAND)
	_partner_strip_row.add_child(lbl)
	for pos_i in range(_eligible_indices.size()):
		if pos_i == _slot_a_pos:
			continue
		var pidx := _eligible_indices[pos_i]
		var pm: Dictionary = GameState.party[pidx]
		var p_sp := str(pm.get("species_id", "")).to_lower()
		var cinfo := _pair_has_custom_art(party_idx_a, pidx)
		var has_c := bool(cinfo["any"])
		if _custom_only_mode and not has_c:
			continue
		var b := Button.new()
		b.name = "PartnerStripBtn_%d" % pos_i
		var tag := "★" if has_c else "◈"
		var short_nm := GameState._clean_fusion_name_part(str(pm.get("display_name", p_sp.capitalize()))).left(10).to_upper()
		b.text = "%s %s" % [tag, short_nm]
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.custom_minimum_size = Vector2(0.0, 14.0)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var is_sel := (pos_i == _slot_b_pos)
		MesozoicUIStyle.style_bronze_button(b, pixel_font, 5, is_sel)
		b.add_theme_color_override("font_color", Color("#FFE48A") if has_c else Color("#A6C4D8"))
		var cap_pos := pos_i
		b.pressed.connect(func() -> void: select_partner_b_pos(cap_pos))
		_partner_strip_row.add_child(b)
	if is_instance_valid(_status_lbl):
		_status_lbl.text = "[S] Sprites   [B] Ability   [C] Filter (%d pair%s)   [Q/E] Mode" % [
			total_custom, "" if total_custom == 1 else "s"
		]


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
		_tri_slot_lbls[si].text = "%s L%d" % [str(mons[si].get("display_name", sp.capitalize())).left(9).to_upper(), int(mons[si].get("level", 1))]

	var lv := clampi(int(round(lv_sum / 3.0)), 1, GameState.MAX_LEVEL)
	var calc := GameState.compute_triple_fusion_stats(sp_ids, lv, mons)
	if not bool(calc.get("ok", false)):
		_tri_name_lbl.text = "NO VALID TRIO"
		_tri_stats_lbl.text = "Select a registered Starter, Legendary, or Fossil Trio (or press AUTO TRIO)."
		_tri_ab_lbl.text = "ABILITY: ---"
		_tri_sprite.texture = null
		_tri_sprite.material = null
		_tri_sprite.modulate = Color.WHITE
		if is_instance_valid(_tri_padlock_icon):
			_tri_padlock_icon.visible = false
		if is_instance_valid(_tri_lock_banner):
			_tri_lock_banner.visible = false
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
	SpriteIdleAnimator.apply_to_canvas_item(_tri_sprite, probe_mon, 0.8)
	if is_instance_valid(_tri_shiny_vfx):
		_tri_shiny_vfx.set_ambient_active(any_shiny)
		if any_shiny:
			_tri_shiny_vfx.play_entry_burst()

	_tri_name_lbl.text = "✦ %s ✦" % str(calc["display_name"]).to_upper()
	var t_list: Array = calc["types"] as Array
	for raw_t in t_list:
		var t_str := str(raw_t)
		var t_col: Color = MoveDatabase.TYPE_COLORS.get(t_str, Color(0.76, 0.80, 0.86)) as Color
		var pill := PanelContainer.new()
		pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pill.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_card_9slice(t_col.darkened(0.64), t_col, 3, 1, 1, false))
		var tl := Label.new()
		tl.text = t_str.to_upper()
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

	# Evaluate strict 3-Head Boss Defeat Unlock Gate for this Triple Fusion recipe
	var boss_fid := TriCoreRegistry.resolve_triple_fusion_id(sp_ids)
	if boss_fid.is_empty():
		boss_fid = TriCoreRegistry.resolve_triple_fusion_id(trio_key)
	_tri_current_boss_id = boss_fid
	_tri_current_locked = (not boss_fid.is_empty()) and (not GameState.is_triple_fusion_unlocked(boss_fid))
	_tri_current_lock_hint = GameState.get_triple_boss_unlock_hint(boss_fid) if _tri_current_locked else ""

	if is_instance_valid(_tri_padlock_icon):
		_tri_padlock_icon.visible = _tri_current_locked
	if is_instance_valid(_tri_sprite):
		_tri_sprite.modulate = Color(0.26, 0.24, 0.22, 0.72) if _tri_current_locked else Color.WHITE
	if is_instance_valid(_tri_lock_banner):
		_tri_lock_banner.visible = _tri_current_locked
	if is_instance_valid(_tri_lock_banner_lbl):
		_tri_lock_banner_lbl.text = _tri_current_lock_hint

	if _tri_current_locked:
		_tri_fuse_btn.disabled = true
		_tri_fuse_btn.text = "SEAL LOCKED — DEFEAT 3-HEAD BOSS"
		MesozoicUIStyle.style_bronze_button(_tri_fuse_btn, pixel_font, 6, false, true)
		_tri_sprite_btn.disabled = true
		if is_instance_valid(_status_lbl):
			_status_lbl.text = _tri_current_lock_hint
	else:
		_tri_fuse_btn.disabled = false
		_tri_fuse_btn.text = "✦ EXECUTE TRI-CORE SPLICE (+10% APEX) ✦"
		MesozoicUIStyle.style_bronze_button(_tri_fuse_btn, pixel_font, 6, true, false)
		_tri_sprite_btn.disabled = false
		if is_instance_valid(_status_lbl):
			_status_lbl.text = "[S] Change Sprite  |  ACCORD SEAL VERIFIED — READY TO SPLICE"
	_refresh_tricore_move_buttons()


func is_current_tricore_locked() -> bool:
	return _tri_current_locked


func get_current_tricore_lock_hint() -> String:
	return _tri_current_lock_hint


func refresh_recipe_lock_state() -> void:
	_refresh_tricore_preview()


func _refresh_tricore_move_buttons() -> void:
	if _tri_moves_grid == null:
		return
	for ch in _tri_moves_grid.get_children():
		ch.queue_free()
	for mv_id in _tri_move_pool:
		var picked := _tri_selected_moves.has(mv_id)
		var mv := MoveDatabase.get_move(mv_id)
		var disp := mv.display_name.to_upper() if mv != null else mv_id.replace("_", " ").to_upper()
		var btn := Button.new()
		btn.text = ("✓ " if picked else "") + disp
		btn.tooltip_text = disp
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		MesozoicUIStyle.style_bronze_button(btn, pixel_font, 5, picked, false)
		btn.disabled = _tri_current_locked
		var cap_mv := mv_id
		btn.pressed.connect(func() -> void: toggle_tricore_move(cap_mv))
		_tri_moves_grid.add_child(btn)


func _make_btn(text: String, _bg: Color, _border: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	MesozoicUIStyle.style_bronze_button(btn, pixel_font, 6, false, false)
	return btn


static func _make_basalt_padlock_texture() -> ImageTexture:
	if _padlock_tex_cache != null:
		return _padlock_tex_cache
	# Crisp 22x26 pixel-art carved dark-basalt & aged-bronze padlock (TEXTURE_FILTER_NEAREST)
	var img := Image.create(22, 26, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color("#08080C")
	var bronze_hi := Color("#D89B42")
	var bronze_mid := Color("#8C6239")
	var bronze_sh := Color("#4A331C")
	var basalt_body := Color("#1E2028")
	var basalt_hi := Color("#333642")
	var amber_core := Color("#F4A236")
	var amber_hi := Color("#FFF0A6")

	# Shackle arch (top)
	for y in range(2, 12):
		for x in range(5, 17):
			var dx := float(x) - 10.5
			var dy := float(y) - 7.5
			var is_arch := (y <= 7 and (dx * dx + dy * dy >= 9.0 and dx * dx + dy * dy <= 28.0))
			var is_leg := (y > 7 and (x >= 5 and x <= 7 or x >= 14 and x <= 16))
			if is_arch or is_leg:
				var is_outer := (x == 5 or x == 16 or y == 2)
				img.set_pixel(x, y, outline if is_outer else (bronze_hi if x < 11 else bronze_mid))

	# Chamfered dark-basalt lock body (y=11..24, x=2..19)
	for y in range(11, 25):
		var inset := 1 if (y == 11 or y == 24) else 0
		for x in range(2 + inset, 20 - inset):
			if y == 11 or y == 24 or x == 2 + inset or x == 19 - inset:
				img.set_pixel(x, y, outline)
			elif y == 12 or x == 3 + inset:
				img.set_pixel(x, y, bronze_hi)
			elif y == 23 or x == 18 - inset:
				img.set_pixel(x, y, bronze_sh)
			elif y == 13 or y == 22 or x == 4 or x == 17:
				img.set_pixel(x, y, bronze_mid)
			else:
				img.set_pixel(x, y, basalt_hi if y <= 15 else basalt_body)

	# Glowing amber keyhole in center
	for ky in range(16, 21):
		for kx in range(9, 13):
			if ky <= 18 or (kx == 10 or kx == 11):
				img.set_pixel(kx, ky, amber_hi if (ky == 16 and kx == 10) else amber_core)
	_padlock_tex_cache = ImageTexture.create_from_image(img)
	return _padlock_tex_cache


func _style_label(lbl: Label, size: int, color: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)

class_name FusionPreviewUI
extends CanvasLayer

## Modernized Pokémon Infinite Fusion × Kindle Isles Carved-Basalt Resonance Splicer UI
## (res://ui/fusion_preview_ui.gd — also exposed as ResonanceSplicerUI).
##
## Features:
##  - True Fused Creature Sprite Preview via FusionSpriteBuilder (Priority 1 custom PNG,
##    Priority 2 procedural Head-palette-remapped Body + Head-on-Body pixel composite!)
##  - Parent -> Result Lineage Header ([Head Icon] + [Body Icon] -> Name) above each card
##  - Carved-Basalt & Hammered Amber-Gold beveled cards with etched corner reliefs
##  - Widened 24px center gutter so the circular amber Swap emblem has ZERO overlap
##  - Rounded elemental type pills, Anomaly inheritance badge & interactive Ability toggle buttons
##  - Color-coded Stat Comparison bars with explicit +/- delta indicators & TOTAL BST delta
##  - ~1.8s Infinite Fusion-style Resonance Splice animation (orbiting parents -> amber vortex ->
##    white flash -> fused reveal + AudioManager blended Head/Body cry + -10 dB BGM duck fanfare)

signal fusion_confirmed(party_index: int, orientation: String, chosen_ability: String, creature: Dictionary)
signal fusion_reversed(party_index: int, result: Dictionary)
signal splice_animation_finished(fused_creature: Dictionary)
signal closed

const STAT_KEYS: Array[String] = ["hp", "atk", "def", "sp_atk", "sp_def", "spd"]
const STAT_LABELS: Dictionary = {
	"hp": "HP", "atk": "ATK", "def": "DEF",
	"sp_atk": "SPA", "sp_def": "SPD", "spd": "SPE",
}

const TYPE_COLORS: Dictionary = {
	"fire": Color("#E05A34"), "water": Color("#2E8AD6"), "grass": Color("#46A84C"),
	"electric": Color("#E2B624"), "rock": Color("#A48850"), "ground": Color("#C49448"),
	"ice": Color("#5AC8DC"), "dragon": Color("#6454D4"), "dark": Color("#4C445C"),
	"steel": Color("#8490A4"), "psychic": Color("#DC5490"), "flying": Color("#769EE4"),
	"bug": Color("#88A830"), "poison": Color("#984AA6"), "fighting": Color("#C24236"),
	"ghost": Color("#685096"), "fairy": Color("#DC80B4"), "normal": Color("#989284"), "amber": Color("#E89B24"),
}

const CENTER_GUTTER_PX: float = 24.0
const SPLICE_ANIM_DURATION: float = 1.80

@export var pixel_font: Font

var _idx_a: int = 0
var _idx_b: int = 1
var _preview_data: Dictionary = {}
var _fwd_ability_idx: int = 0
var _rev_ability_idx: int = 0
var _fwd_variant: String = FusionSpriteBuilder.VARIANT_BADASS
var _rev_variant: String = FusionSpriteBuilder.VARIANT_BADASS
var _fwd_is_custom: bool = false
var _rev_is_custom: bool = false
var _focused_side: String = "forward"

var _canvas: _FusionPreviewCanvas = null
var _fwd_portrait_clip: _CircularPortraitClip = null
var _rev_portrait_clip: _CircularPortraitClip = null
var _fwd_sprite_rect: TextureRect = null
var _rev_sprite_rect: TextureRect = null
var _fwd_head_mini: TextureRect = null
var _fwd_body_mini: TextureRect = null
var _rev_head_mini: TextureRect = null
var _rev_body_mini: TextureRect = null
var _fwd_ab_btn: Button = null
var _rev_ab_btn: Button = null
var _fwd_var_btn: Button = null
var _rev_var_btn: Button = null
var _swap_hit_btn: Button = null
var _status_lbl: Label = null
var _splicer_lbl: Label = null

# Resonance Splice animation state
var _splice_overlay: _ResonanceSpliceOverlay = null
var _is_splicing: bool = false
var _last_splice_info: Dictionary = {}


func setup_pair(party_idx_a: int, party_idx_b: int) -> Dictionary:
	_idx_a = party_idx_a
	_idx_b = party_idx_b
	_fwd_ability_idx = 0
	_rev_ability_idx = 0
	_fwd_variant = FusionSpriteBuilder.VARIANT_BADASS
	_rev_variant = FusionSpriteBuilder.VARIANT_BADASS
	_focused_side = "forward"
	if _idx_a >= 0 and _idx_a < GameState.party.size() and _idx_b >= 0 and _idx_b < GameState.party.size():
		_preview_data = FusionSystem.build_side_by_side_preview(GameState.party[_idx_a], GameState.party[_idx_b])
	else:
		_preview_data.clear()
	_refresh_visuals()
	return _preview_data.duplicate(true)


func get_preview_data() -> Dictionary:
	return _preview_data.duplicate(true)


func is_splice_animating() -> bool:
	return _is_splicing


func get_last_splice_info() -> Dictionary:
	return _last_splice_info.duplicate(true)


func cycle_ability(orientation: String) -> String:
	var side: Dictionary = _preview_data.get(orientation, {}) as Dictionary
	var abs_arr: Array = side.get("selectable_abilities", []) as Array
	if abs_arr.is_empty():
		return ""
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.04, -3.5)
	if orientation == "reversed":
		_rev_ability_idx = (_rev_ability_idx + 1) % abs_arr.size()
		_refresh_visuals()
		return str(abs_arr[_rev_ability_idx])
	_fwd_ability_idx = (_fwd_ability_idx + 1) % abs_arr.size()
	_refresh_visuals()
	return str(abs_arr[_fwd_ability_idx])


func get_selected_ability(orientation: String) -> String:
	var side: Dictionary = _preview_data.get(orientation, {}) as Dictionary
	var abs_arr: Array = side.get("selectable_abilities", []) as Array
	if abs_arr.is_empty():
		return ""
	var idx: int = _rev_ability_idx if orientation == "reversed" else _fwd_ability_idx
	return str(abs_arr[clampi(idx, 0, abs_arr.size() - 1)])


func toggle_focused_side() -> void:
	_focused_side = "reversed" if _focused_side == "forward" else "forward"
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.05, -3.0)
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func get_selected_variant(orientation: String) -> String:
	return _rev_variant if orientation == "reversed" else _fwd_variant


func set_sprite_variant(variant: String, orientation: String = "both") -> void:
	var norm_v := FusionSpriteBuilder.normalize_variant(variant)
	if orientation == "forward":
		_fwd_variant = norm_v
	elif orientation == "reversed":
		_rev_variant = norm_v
	else:
		_fwd_variant = norm_v
		_rev_variant = norm_v
	_refresh_visuals()


func toggle_sprite_variant(orientation: String = "both") -> String:
	var next_v: String = FusionSpriteBuilder.VARIANT_REFERENCE
	if orientation == "forward":
		next_v = FusionSpriteBuilder.VARIANT_REFERENCE if _fwd_variant == FusionSpriteBuilder.VARIANT_BADASS else FusionSpriteBuilder.VARIANT_BADASS
		_fwd_variant = next_v
	elif orientation == "reversed":
		next_v = FusionSpriteBuilder.VARIANT_REFERENCE if _rev_variant == FusionSpriteBuilder.VARIANT_BADASS else FusionSpriteBuilder.VARIANT_BADASS
		_rev_variant = next_v
	else:
		next_v = FusionSpriteBuilder.VARIANT_REFERENCE if _fwd_variant == FusionSpriteBuilder.VARIANT_BADASS else FusionSpriteBuilder.VARIANT_BADASS
		_fwd_variant = next_v
		_rev_variant = next_v
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.06, -2.8)
	_refresh_visuals()
	return next_v


func confirm_fuse(orientation: String = "forward", consume_splicer: bool = true, auto_save: bool = false) -> Dictionary:
	if _preview_data.is_empty() or _is_splicing:
		return { "ok": false, "reason": "no_preview_or_busy" }
	var has_inf: bool = GameState.has_infinite_splicers()
	var sp_cnt: int = int(GameState.bag.get(FusionSystem.ITEM_RESONANCE_SPLICER, 0))
	if consume_splicer and not has_inf and sp_cnt <= 0:
		_set_status("Need 1 Resonance Splicer (or Infinite Splicers) to fuse!")
		return { "ok": false, "reason": "no_splicer" }

	var head_idx: int = _idx_b if orientation == "reversed" else _idx_a
	var body_idx: int = _idx_a if orientation == "reversed" else _idx_b
	var side_preview: Dictionary = _preview_data.get(orientation, {}) as Dictionary
	var h_sp := str(side_preview.get("head_species_id", "pyrodon"))
	var b_sp := str(side_preview.get("body_species_id", "tidalyx"))
	var chosen_ab: String = get_selected_ability(orientation)
	var chosen_var: String = get_selected_variant(orientation)
	var res := GameState.fuse_party_members(head_idx, body_idx, chosen_var, 0, false)
	if not bool(res.get("ok", false)):
		return res
	if consume_splicer and not has_inf:
		var post_cnt: int = maxi(0, int(GameState.bag.get(FusionSystem.ITEM_RESONANCE_SPLICER, 0)) - 1)
		if post_cnt <= 0:
			GameState.bag.erase(FusionSystem.ITEM_RESONANCE_SPLICER)
		else:
			GameState.bag[FusionSystem.ITEM_RESONANCE_SPLICER] = post_cnt

	var fused_idx: int = mini(head_idx, body_idx)
	if fused_idx >= 0 and fused_idx < GameState.party.size():
		if not chosen_ab.is_empty():
			GameState.party[fused_idx]["ability"] = chosen_ab
			GameState.party[fused_idx]["active_ability"] = chosen_ab
		GameState.party[fused_idx]["fusion_sprite_variant"] = chosen_var
		GameState.party[fused_idx]["fusion_sprite_index"] = 0
	if auto_save:
		GameState.save_game()

	var fused_mon: Dictionary = GameState.party[fused_idx].duplicate(true) if fused_idx < GameState.party.size() else {}
	# Invalidate stale preview indices immediately so clicking FUSE again cannot splice shifted party members!
	_preview_data.clear()
	_idx_a = -1
	_idx_b = -1
	fusion_confirmed.emit(fused_idx, orientation, chosen_ab, fused_mon)
	_set_status("SPLICED %s (%s)! Inherited Ability: %s." % [str(fused_mon.get("display_name", "Fusion")).to_upper(), chosen_var.to_upper(), chosen_ab.replace("_", " ").capitalize()])

	# Launch ~1.8s Infinite Fusion-style Resonance Splice sequence + blended Head/Body cry & -10 dB BGM duck!
	play_splice_animation(h_sp, b_sp, fused_mon, chosen_var)
	return {
		"ok": true,
		"party_index": fused_idx,
		"orientation": orientation,
		"chosen_ability": chosen_ab,
		"chosen_variant": chosen_var,
		"free_infinite_splicer": has_inf,
		"creature": fused_mon,
	}


func play_splice_animation(head_species_id: String, body_species_id: String, fused_mon: Dictionary = {}, sprite_variant: String = FusionSpriteBuilder.VARIANT_BADASS) -> void:
	var h_id := head_species_id.strip_edges().to_lower()
	var b_id := body_species_id.strip_edges().to_lower()
	var norm_var := FusionSpriteBuilder.normalize_variant(sprite_variant)
	var disp_name := str(fused_mon.get("display_name", "%s/%s" % [h_id.capitalize(), b_id.capitalize()])).to_upper()
	var is_sh := bool(fused_mon.get("is_shiny", false))

	_last_splice_info = {
		"head_id": h_id,
		"body_id": b_id,
		"display_name": disp_name,
		"sprite_variant": norm_var,
		"duration_sec": SPLICE_ANIM_DURATION,
		"bgm_duck_db": -10.0,
		"played_blended_cry": false,
	}

	if AudioManager != null:
		AudioManager.duck_bgm_for_fanfare(-10.0, 1.50, 0.45)

	if DisplayServer.get_name() == "headless" or not is_inside_tree() or not is_instance_valid(_splice_overlay):
		if AudioManager != null:
			AudioManager.play_fusion_cry(h_id, b_id, 1.0)
			_last_splice_info["played_blended_cry"] = true
		splice_animation_finished.emit(fused_mon)
		return

	_is_splicing = true
	var on_reveal_cb := func() -> void:
		if AudioManager != null:
			AudioManager.play_fusion_cry(h_id, b_id, 1.0)
			AudioManager.play_cue("sfx_fossil_unearthed", false, -3.5)
			_last_splice_info["played_blended_cry"] = true
	var on_done_cb := func() -> void:
		_is_splicing = false
		splice_animation_finished.emit(fused_mon)
	_splice_overlay.start_sequence(
		h_id,
		b_id,
		disp_name,
		is_sh,
		norm_var,
		SPLICE_ANIM_DURATION,
		on_reveal_cb,
		on_done_cb
	)


func close_preview() -> void:
	if _is_splicing:
		_is_splicing = false
	closed.emit()
	queue_free()


func _ready() -> void:
	MesozoicUIStyle.push_modal_overlay(self)
	layer = 86
	process_mode = Node.PROCESS_MODE_ALWAYS
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	_build_ui()
	if _preview_data.is_empty() and GameState.party.size() >= 2:
		setup_pair(0, 1)
	else:
		_refresh_visuals()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_preview()
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and not _is_splicing:
			if k.keycode == KEY_1:
				cycle_ability("forward")
			elif k.keycode == KEY_2:
				cycle_ability("reversed")
			elif k.keycode == KEY_V:
				toggle_sprite_variant("both")
			elif k.keycode in [KEY_TAB, KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D]:
				get_viewport().set_input_as_handled()
				toggle_focused_side()
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed and not _is_splicing:
			match jb.button_index:
				JOY_BUTTON_B:
					get_viewport().set_input_as_handled()
					close_preview()
				JOY_BUTTON_DPAD_LEFT:
					get_viewport().set_input_as_handled()
					if _focused_side != "forward":
						toggle_focused_side()
				JOY_BUTTON_DPAD_RIGHT:
					get_viewport().set_input_as_handled()
					if _focused_side != "reversed":
						toggle_focused_side()
				JOY_BUTTON_LEFT_SHOULDER:
					get_viewport().set_input_as_handled()
					cycle_ability("forward")
				JOY_BUTTON_RIGHT_SHOULDER:
					get_viewport().set_input_as_handled()
					cycle_ability("reversed")
				JOY_BUTTON_Y:
					get_viewport().set_input_as_handled()
					toggle_sprite_variant("both")
				JOY_BUTTON_A:
					get_viewport().set_input_as_handled()
					confirm_fuse("reversed" if _focused_side == "reversed" else "forward")


func _build_ui() -> void:
	var root := Control.new()
	root.name = "ResonanceSplicerRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	# Atmospheric obsidian vignette backdrop
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.035, 0.042, 0.068, 0.92)
	root.add_child(bg)

	# Outer Carved-Basalt & Hammered Amber-Gold Frame (376x232 inside 384x240)
	var frame := PanelContainer.new()
	frame.name = "CarvedBasaltFrame"
	frame.position = Vector2(4.0, 4.0)
	frame.size = Vector2(376.0, 232.0)
	frame.add_theme_stylebox_override("panel", _make_carved_style(
		Color("#14161E"), Color("#C89B4B"), 2, 5, 5, 4
	))
	root.add_child(frame)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	frame.add_child(vb)

	# --- TOP HEADER BAR ---
	var hdr_panel := PanelContainer.new()
	hdr_panel.custom_minimum_size = Vector2(0.0, 16.0)
	hdr_panel.add_theme_stylebox_override("panel", _make_carved_style(
		Color("#1D1A18"), Color("#8A6B36"), 1, 3, 5, 2
	))
	vb.add_child(hdr_panel)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	hdr_panel.add_child(hdr)

	var ttl := Label.new()
	ttl.text = "◆ RESONANCE SPLICER  •  FUSION PREVIEW"
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(ttl, 6, Color("#FFD278"))
	hdr.add_child(ttl)

	_splicer_lbl = Label.new()
	_splicer_lbl.text = "SPLICERS: 1  •  REVERSERS: 0 (₽300)"
	_style_label(_splicer_lbl, 5, Color("#8CE8FF"))
	hdr.add_child(_splicer_lbl)

	# --- MAIN SIDE-BY-SIDE COMPARISON CANVAS (362x171 with widened 24px center gutter!) ---
	_canvas = _FusionPreviewCanvas.new()
	_canvas.name = "FusionComparisonCanvas"
	_canvas.owner_ui = self
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vb.add_child(_canvas)

	# Parent -> Result Lineage Mini-Icons (12x12 crisp TEXTURE_FILTER_NEAREST portraits!)
	_fwd_head_mini = _make_sprite_rect(Vector2(6.0, 17.0), Vector2(13.0, 13.0))
	_fwd_body_mini = _make_sprite_rect(Vector2(28.0, 17.0), Vector2(13.0, 13.0))
	_rev_head_mini = _make_sprite_rect(Vector2(199.0, 17.0), Vector2(13.0, 13.0))
	_rev_body_mini = _make_sprite_rect(Vector2(221.0, 17.0), Vector2(13.0, 13.0))
	for m in [_fwd_head_mini, _fwd_body_mini, _rev_head_mini, _rev_body_mini]:
		_canvas.add_child(m)

	# Circular clip_children portrait masks (keep exact canvas-space child coords while clipping loose edge pixels!)
	_fwd_portrait_clip = _CircularPortraitClip.new()
	_fwd_portrait_clip.name = "FwdPortraitCircleClip"
	_fwd_portrait_clip.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fwd_portrait_clip.clip_center = Vector2(31.0, 56.0)
	_fwd_portrait_clip.clip_radius = 19.4
	_canvas.add_child(_fwd_portrait_clip)

	_rev_portrait_clip = _CircularPortraitClip.new()
	_rev_portrait_clip.name = "RevPortraitCircleClip"
	_rev_portrait_clip.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rev_portrait_clip.clip_center = Vector2(224.0, 56.0)
	_rev_portrait_clip.clip_radius = 19.4
	_canvas.add_child(_rev_portrait_clip)

	# True Fused Hybrid Creature Preview Portraits (38x38 cleanly seated inside r=19.4 circular ring!)
	_fwd_sprite_rect = _make_sprite_rect(Vector2(12.0, 37.0), Vector2(38.0, 38.0))
	_rev_sprite_rect = _make_sprite_rect(Vector2(205.0, 37.0), Vector2(38.0, 38.0))
	_fwd_portrait_clip.add_child(_fwd_sprite_rect)
	_rev_portrait_clip.add_child(_rev_sprite_rect)

	# Interactive Ability Toggle Buttons directly inside each card (ZERO overlap with center gutter!)
	_fwd_ab_btn = _make_ability_card_btn(Vector2(60.0, 62.0), Vector2(104.0, 16.0), func() -> void: cycle_ability("forward"))
	_rev_ab_btn = _make_ability_card_btn(Vector2(253.0, 62.0), Vector2(104.0, 16.0), func() -> void: cycle_ability("reversed"))
	_canvas.add_child(_fwd_ab_btn)
	_canvas.add_child(_rev_ab_btn)

	# Dual-Variant Selector Pills directly beneath each fusion portrait ([V] SPRITE: APEX <> CLASSIC)
	_fwd_var_btn = _make_variant_pill_btn(Vector2(6.0, 81.0), Vector2(158.0, 13.0), func() -> void: toggle_sprite_variant("forward"))
	_fwd_var_btn.name = "FwdVariantPillBtn"
	_rev_var_btn = _make_variant_pill_btn(Vector2(199.0, 81.0), Vector2(158.0, 13.0), func() -> void: toggle_sprite_variant("reversed"))
	_rev_var_btn.name = "RevVariantPillBtn"
	_canvas.add_child(_fwd_var_btn)
	_canvas.add_child(_rev_var_btn)

	# Clickable transparent hit area over the center amber swap emblem
	_swap_hit_btn = Button.new()
	_swap_hit_btn.name = "SwapEmblemHitBtn"
	_swap_hit_btn.flat = true
	_swap_hit_btn.position = Vector2(170.0, 48.0)
	_swap_hit_btn.size = Vector2(22.0, 22.0)
	_swap_hit_btn.tooltip_text = "Compare A/B vs B/A Orientation [Tab]"
	_swap_hit_btn.pressed.connect(toggle_focused_side)
	_canvas.add_child(_swap_hit_btn)

	# --- BOTTOM ACTION BAR ---
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 4)
	vb.add_child(btn_row)

	var btn_specs: Array[Dictionary] = [
		{ "label": "FUSE A/B", "bg": Color("#112832"), "bd": Color("#4CE4FF"), "col": Color("#E8FBFF"), "cb": func() -> void: confirm_fuse("forward") },
		{ "label": "[1] ABILITY", "bg": Color("#1C1A22"), "bd": Color("#9A7B42"), "col": Color("#FFE69A"), "cb": func() -> void: cycle_ability("forward") },
		{ "label": "[2] ABILITY", "bg": Color("#1C1A22"), "bd": Color("#9A7B42"), "col": Color("#FFE69A"), "cb": func() -> void: cycle_ability("reversed") },
		{ "label": "FUSE B/A", "bg": Color("#2E1D10"), "bd": Color("#FFB84D"), "col": Color("#FFF2D4"), "cb": func() -> void: confirm_fuse("reversed") },
		{ "label": "[ESC] CANCEL", "bg": Color("#1A1820"), "bd": Color("#6C5C48"), "col": Color("#D4CCC0"), "cb": Callable(self, "close_preview") },
	]
	var action_font := MesozoicUIStyle.get_title_font()
	for sp in btn_specs:
		var b := Button.new()
		b.text = str(sp["label"])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0.0, 17.0)
		b.add_theme_font_override("font", action_font)
		b.add_theme_font_size_override("font_size", 6)
		b.add_theme_color_override("font_color", sp["col"] as Color)
		b.add_theme_stylebox_override("normal", _make_carved_style(sp["bg"] as Color, sp["bd"] as Color, 1, 3, 3, 2))
		b.add_theme_stylebox_override("hover", _make_carved_style((sp["bg"] as Color).lightened(0.16), Color("#FFD278"), 1, 3, 3, 2))
		b.add_theme_stylebox_override("focus", _make_carved_style((sp["bg"] as Color).lightened(0.14), Color("#FFD278"), 1, 3, 3, 2))
		b.pressed.connect(sp["cb"] as Callable)
		btn_row.add_child(b)

	_status_lbl = Label.new()
	_status_lbl.text = "Compare A/B vs B/A stats, typing, Abilities & Anomaly inheritance. DNA Reverser (₽300) preserves Moves, EVs & Ability!"
	_style_label(_status_lbl, 5, Color("#DDD5C2"))
	vb.add_child(_status_lbl)

	# --- RESONANCE SPLICE ANIMATION OVERLAY (~1.8s vortex + flash + fused reveal) ---
	_splice_overlay = _ResonanceSpliceOverlay.new()
	_splice_overlay.name = "ResonanceSpliceOverlay"
	_splice_overlay.pixel_font = pixel_font
	_splice_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_splice_overlay.visible = false
	root.add_child(_splice_overlay)


func _make_sprite_rect(pos: Vector2, sz: Vector2) -> TextureRect:
	var tr := TextureRect.new()
	tr.position = pos
	tr.size = sz
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


func _make_ability_card_btn(pos: Vector2, sz: Vector2, cb: Callable) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = sz
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.add_theme_font_override("font", pixel_font)
	b.add_theme_font_size_override("font_size", 5)
	b.add_theme_color_override("font_color", Color("#FFE596"))
	b.add_theme_stylebox_override("normal", _make_carved_style(Color("#12131A"), Color("#8F733D"), 1, 3, 4, 1))
	b.add_theme_stylebox_override("hover", _make_carved_style(Color("#241F16"), Color("#FFD278"), 1, 3, 4, 1))
	b.add_theme_stylebox_override("focus", _make_carved_style(Color("#241F16"), Color("#FFD278"), 1, 3, 4, 1))
	b.pressed.connect(cb)
	return b


func _make_variant_pill_btn(pos: Vector2, sz: Vector2, cb: Callable) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = sz
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.clip_text = true
	b.add_theme_font_override("font", pixel_font)
	b.add_theme_font_size_override("font_size", 5)
	b.pressed.connect(cb)
	return b


func _apply_variant_pill_visual(btn: Button, variant: String, head_id: String, body_id: String, is_custom: bool = false) -> void:
	if not is_instance_valid(btn):
		return
	var is_ref := (FusionSpriteBuilder.normalize_variant(variant) == FusionSpriteBuilder.VARIANT_REFERENCE)
	if is_ref:
		var has_ref_art := not FusionSpriteBuilder._resolve_direct_custom_fusion_path(head_id, body_id, FusionSpriteBuilder.VARIANT_REFERENCE).is_empty()
		var t_lbl := "CUSTOM ALT #2"
		if has_ref_art or not is_custom:
			var t_info := FusionSpriteBuilder.get_reference_theme_info(head_id, body_id)
			t_lbl = str(t_info.get("label", "CLASSIC")).to_upper()
		btn.text = "[V] SPRITE: CLASSIC  •  %s" % t_lbl
		btn.add_theme_color_override("font_color", Color("#A6F8FF"))
		btn.add_theme_stylebox_override("normal", _make_carved_style(Color("#1A1432"), Color("#6CE6FF"), 1, 3, 4, 1))
		btn.add_theme_stylebox_override("hover", _make_carved_style(Color("#261E48"), Color("#B0FAFF"), 1, 3, 4, 1))
		btn.add_theme_stylebox_override("focus", _make_carved_style(Color("#261E48"), Color("#B0FAFF"), 1, 3, 4, 1))
	else:
		btn.text = "[V] SPRITE: APEX <> CLASSIC"
		btn.add_theme_color_override("font_color", Color("#FFD882"))
		btn.add_theme_stylebox_override("normal", _make_carved_style(Color("#221912"), Color("#D49B42"), 1, 3, 4, 1))
		btn.add_theme_stylebox_override("hover", _make_carved_style(Color("#322418"), Color("#FFE08A"), 1, 3, 4, 1))
		btn.add_theme_stylebox_override("focus", _make_carved_style(Color("#322418"), Color("#FFE08A"), 1, 3, 4, 1))


func _make_carved_style(bg: Color, border: Color, bw: int, rad: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _sync_card_layout_positions() -> void:
	if not is_instance_valid(_canvas):
		return
	var cw: float = maxf(350.0, _canvas.size.x)
	var half_w: float = floorf((cw - CENTER_GUTTER_PX) * 0.5)
	var rx0: float = half_w + CENTER_GUTTER_PX

	if is_instance_valid(_fwd_head_mini):
		_fwd_head_mini.position = Vector2(6.0, 17.0)
	if is_instance_valid(_fwd_body_mini):
		_fwd_body_mini.position = Vector2(27.0, 17.0)
	if is_instance_valid(_rev_head_mini):
		_rev_head_mini.position = Vector2(rx0 + 6.0, 17.0)
	if is_instance_valid(_rev_body_mini):
		_rev_body_mini.position = Vector2(rx0 + 27.0, 17.0)

	if is_instance_valid(_fwd_portrait_clip):
		_fwd_portrait_clip.clip_center = Vector2(31.0, 56.0)
		_fwd_portrait_clip.queue_redraw()
	if is_instance_valid(_rev_portrait_clip):
		_rev_portrait_clip.clip_center = Vector2(rx0 + 31.0, 56.0)
		_rev_portrait_clip.queue_redraw()

	if is_instance_valid(_fwd_sprite_rect):
		_fwd_sprite_rect.position = Vector2(12.0, 37.0)
		_fwd_sprite_rect.size = Vector2(38.0, 38.0)
	if is_instance_valid(_rev_sprite_rect):
		_rev_sprite_rect.position = Vector2(rx0 + 12.0, 37.0)
		_rev_sprite_rect.size = Vector2(38.0, 38.0)

	var ab_w: float = maxf(88.0, half_w - 67.0)
	if is_instance_valid(_fwd_ab_btn):
		_fwd_ab_btn.position = Vector2(61.0, 62.0)
		_fwd_ab_btn.size = Vector2(ab_w, 15.0)
	if is_instance_valid(_rev_ab_btn):
		_rev_ab_btn.position = Vector2(rx0 + 61.0, 62.0)
		_rev_ab_btn.size = Vector2(ab_w, 15.0)

	var var_w: float = maxf(140.0, half_w - 12.0)
	if is_instance_valid(_fwd_var_btn):
		_fwd_var_btn.position = Vector2(6.0, 80.0)
		_fwd_var_btn.size = Vector2(var_w, 14.0)
	if is_instance_valid(_rev_var_btn):
		_rev_var_btn.position = Vector2(rx0 + 6.0, 80.0)
		_rev_var_btn.size = Vector2(var_w, 14.0)

	if is_instance_valid(_swap_hit_btn):
		_swap_hit_btn.position = Vector2(cw * 0.5 - 11.0, 45.0)


func _refresh_visuals() -> void:
	if is_instance_valid(_splicer_lbl):
		var sp_txt: String = "∞ INFINITE" if GameState.has_infinite_splicers() else str(int(GameState.bag.get(FusionSystem.ITEM_RESONANCE_SPLICER, 0)))
		var rev_cnt: int = int(GameState.bag.get(FusionSystem.ITEM_DNA_REVERSER, 0))
		_splicer_lbl.text = "SPLICERS: %s  •  REVERSERS: %d (₽300)" % [sp_txt, rev_cnt]

	_sync_card_layout_positions()

	if is_instance_valid(_canvas):
		if not _preview_data.is_empty():
			var fwd: Dictionary = _preview_data.get("forward", {}) as Dictionary
			var rev: Dictionary = _preview_data.get("reversed", {}) as Dictionary
			var fh := str(fwd.get("head_species_id", "pyrodon"))
			var fb := str(fwd.get("body_species_id", "tidalyx"))
			var rh := str(rev.get("head_species_id", "tidalyx"))
			var rb := str(rev.get("body_species_id", "pyrodon"))

			if is_instance_valid(_fwd_head_mini):
				_fwd_head_mini.texture = FusionSpriteBuilder.normalize_full_body_icon_texture(FusionSpriteBuilder._resolve_base_texture(fh))
			if is_instance_valid(_fwd_body_mini):
				_fwd_body_mini.texture = FusionSpriteBuilder.normalize_full_body_icon_texture(FusionSpriteBuilder._resolve_base_texture(fb))
			if is_instance_valid(_rev_head_mini):
				_rev_head_mini.texture = FusionSpriteBuilder.normalize_full_body_icon_texture(FusionSpriteBuilder._resolve_base_texture(rh))
			if is_instance_valid(_rev_body_mini):
				_rev_body_mini.texture = FusionSpriteBuilder.normalize_full_body_icon_texture(FusionSpriteBuilder._resolve_base_texture(rb))

			if is_instance_valid(_fwd_sprite_rect):
				var fv := FusionSpriteBuilder.apply_fusion_visual(_fwd_sprite_rect, fh, fb, bool(fwd.get("is_shiny", false)), "", _fwd_variant, 0)
				_fwd_is_custom = bool(fv.get("is_custom_sprite", false))
			if is_instance_valid(_rev_sprite_rect):
				var rv := FusionSpriteBuilder.apply_fusion_visual(_rev_sprite_rect, rh, rb, bool(rev.get("is_shiny", false)), "", _rev_variant, 0)
				_rev_is_custom = bool(rv.get("is_custom_sprite", false))

			if is_instance_valid(_fwd_ab_btn):
				var fab := get_selected_ability("forward").replace("_", " ").to_upper()
				_fwd_ab_btn.text = "AB: %s  [1]" % fab
			if is_instance_valid(_rev_ab_btn):
				var rab := get_selected_ability("reversed").replace("_", " ").to_upper()
				_rev_ab_btn.text = "AB: %s  [2]" % rab
			_apply_variant_pill_visual(_fwd_var_btn, _fwd_variant, fh, fb, _fwd_is_custom)
			_apply_variant_pill_visual(_rev_var_btn, _rev_variant, rh, rb, _rev_is_custom)
		_canvas.queue_redraw()


func _set_status(msg: String) -> void:
	if is_instance_valid(_status_lbl):
		_status_lbl.text = msg


func _style_label(lbl: Label, px_size: int, col: Color) -> void:
	lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", px_size)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.05, 0.96))
	lbl.add_theme_constant_override("outline_size", 2)


# ==============================================================================
# CARVED-BASALT & AMBER-GOLD SIDE-BY-SIDE COMPARISON CANVAS
# ==============================================================================

class _FusionPreviewCanvas extends Control:
	var owner_ui: FusionPreviewUI = null

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED and owner_ui != null:
			owner_ui._sync_card_layout_positions()
			queue_redraw()

	func _draw() -> void:
		if owner_ui == null or owner_ui._preview_data.is_empty():
			return
		var fwd: Dictionary = owner_ui._preview_data.get("forward", {}) as Dictionary
		var rev: Dictionary = owner_ui._preview_data.get("reversed", {}) as Dictionary
		var gutter: float = FusionPreviewUI.CENTER_GUTTER_PX
		var half_w: float = floorf((size.x - gutter) * 0.5)
		var right_x: float = half_w + gutter

		_draw_fusion_card(
			Rect2(0.0, 0.0, half_w, size.y),
			fwd, rev, "A-HEAD / B-BODY",
			Color("#4CE4FF"), Color("#2E8E9E"),
			owner_ui._focused_side == "forward",
			owner_ui._fwd_is_custom
		)
		_draw_fusion_card(
			Rect2(right_x, 0.0, half_w, size.y),
			rev, fwd, "B-HEAD / A-BODY",
			Color("#FFB84D"), Color("#B87424"),
			owner_ui._focused_side == "reversed",
			owner_ui._rev_is_custom
		)

		# Center Gutter Energy Spine & Circular Amber Swap Emblem (completely inside 24px gutter -> ZERO overlap!)
		var cx: float = size.x * 0.5
		var mid := Vector2(cx, 56.0)
		draw_line(Vector2(cx, 12.0), Vector2(cx, mid.y - 12.0), Color(0.78, 0.61, 0.29, 0.35), 1.0)
		draw_line(Vector2(cx, mid.y + 12.0), Vector2(cx, size.y - 12.0), Color(0.78, 0.61, 0.29, 0.35), 1.0)
		draw_circle(mid, 10.5, Color(1.0, 0.72, 0.24, 0.14))
		draw_circle(mid, 9.0, Color("#181512"))
		draw_arc(mid, 9.0, 0.0, TAU, 24, Color("#FFB84D"), 1.4)
		draw_arc(mid, 6.8, 0.0, TAU, 20, Color(0.95, 0.76, 0.36, 0.35), 1.0)

		# Crisp pixel-vector bidirectional arrows (never relies on missing Unicode glyph!)
		var arr_col := Color("#FFD878")
		# Top arrow -> right
		draw_line(mid + Vector2(-4.0, -2.0), mid + Vector2(4.0, -2.0), arr_col, 1.2)
		draw_line(mid + Vector2(2.0, -4.0), mid + Vector2(4.0, -2.0), arr_col, 1.2)
		draw_line(mid + Vector2(2.0, 0.0), mid + Vector2(4.0, -2.0), arr_col, 1.2)
		# Bottom arrow <- left
		draw_line(mid + Vector2(4.0, 2.5), mid + Vector2(-4.0, 2.5), arr_col, 1.2)
		draw_line(mid + Vector2(-2.0, 0.5), mid + Vector2(-4.0, 2.5), arr_col, 1.2)
		draw_line(mid + Vector2(-2.0, 4.5), mid + Vector2(-4.0, 2.5), arr_col, 1.2)

	func _draw_fusion_card(rect: Rect2, data: Dictionary, other: Dictionary, tag: String, accent: Color, trim: Color, is_focused: bool, is_custom_art: bool = false) -> void:
		var fnt := owner_ui.pixel_font

		# Carved-basalt beveled stone backing + top light / bottom shadow bevels
		draw_rect(rect, Color("#171922"))
		draw_rect(Rect2(rect.position.x + 1.0, rect.position.y + 1.0, rect.size.x - 2.0, rect.size.y - 2.0), Color("#1C1E28"))
		var bd_col := accent if is_focused else Color("#8D6E3B")
		draw_rect(rect, bd_col, false, 1.5)
		draw_line(rect.position + Vector2(2.0, 2.0), Vector2(rect.end.x - 2.0, rect.position.y + 2.0), Color(1.0, 0.92, 0.72, 0.16), 1.0)
		draw_line(Vector2(rect.position.x + 2.0, rect.end.y - 2.0), rect.end - Vector2(2.0, 2.0), Color(0.0, 0.0, 0.0, 0.45), 1.0)

		# Hammered-amber corner reliefs & subtle amber vein ticks
		for cp in [
			rect.position + Vector2(3.0, 3.0),
			Vector2(rect.end.x - 5.0, rect.position.y + 3.0),
			Vector2(rect.position.x + 3.0, rect.end.y - 5.0),
			rect.end - Vector2(5.0, 5.0),
		]:
			draw_rect(Rect2(cp, Vector2(2.0, 2.0)), Color("#D8A64E"))

		# Carved Header Banner (y = 0..14)
		draw_rect(Rect2(rect.position.x + 1.0, rect.position.y + 1.0, rect.size.x - 2.0, 13.0), trim.darkened(0.58))
		draw_line(Vector2(rect.position.x + 1.0, rect.position.y + 14.0), Vector2(rect.end.x - 1.0, rect.position.y + 14.0), Color("#6E5630"), 1.0)
		if fnt != null:
			draw_string(fnt, rect.position + Vector2(6.0, 10.5), "%s  •  LV.%d" % [tag, int(data.get("level", 10))], HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 12.0, 5, accent.lightened(0.28))

		# Parent -> Result Lineage Strip (y = 15..32): [Head Mini] + [Body Mini] -> FUSED NAME
		draw_rect(Rect2(rect.position.x + 2.0, rect.position.y + 15.0, rect.size.x - 4.0, 17.0), Color("#13151C"))
		draw_rect(Rect2(rect.position.x + 5.0, rect.position.y + 16.0, 15.0, 15.0), Color("#1E212D"))
		draw_rect(Rect2(rect.position.x + 5.0, rect.position.y + 16.0, 15.0, 15.0), Color("#5E5038"), false, 1.0)
		draw_rect(Rect2(rect.position.x + 26.0, rect.position.y + 16.0, 15.0, 15.0), Color("#1E212D"))
		draw_rect(Rect2(rect.position.x + 26.0, rect.position.y + 16.0, 15.0, 15.0), Color("#5E5038"), false, 1.0)
		# Crisp pixel "+" and "->" connectors
		var py_mid := rect.position.y + 23.5
		draw_line(Vector2(rect.position.x + 21.5, py_mid), Vector2(rect.position.x + 24.5, py_mid), Color("#D8A64E"), 1.2)
		draw_line(Vector2(rect.position.x + 23.0, py_mid - 1.5), Vector2(rect.position.x + 23.0, py_mid + 1.5), Color("#D8A64E"), 1.2)
		draw_line(Vector2(rect.position.x + 43.0, py_mid), Vector2(rect.position.x + 50.0, py_mid), accent, 1.2)
		draw_line(Vector2(rect.position.x + 48.0, py_mid - 2.0), Vector2(rect.position.x + 50.0, py_mid), accent, 1.2)
		draw_line(Vector2(rect.position.x + 48.0, py_mid + 2.0), Vector2(rect.position.x + 50.0, py_mid), accent, 1.2)

		if fnt != null:
			draw_string(fnt, Vector2(rect.position.x + 54.0, rect.position.y + 26.5), str(data.get("display_name", "FUSION")).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 58.0, 6, Color("#FFF4D8"))

		# Glowing Circular Resonance Pedestal (left side, y = 34..78, leaving clean space below for Variant Pill!)
		var sp_center := rect.position + Vector2(31.0, 56.0)
		draw_circle(sp_center, 22.0, Color(accent.r, accent.g, accent.b, 0.11))
		draw_circle(sp_center, 18.5, Color(0.08, 0.09, 0.13, 0.94))
		draw_arc(sp_center, 21.0, 0.0, TAU, 28, accent, 1.3)
		draw_arc(sp_center, 18.0, 0.0, TAU, 24, Color(accent.r, accent.g, accent.b, 0.32), 1.0)
		# Subtle elliptical floor shadow inside pedestal
		draw_set_transform(sp_center + Vector2(0.0, 12.0), 0.0, Vector2(1.0, 0.32))
		draw_circle(Vector2.ZERO, 11.5, Color(0.0, 0.0, 0.0, 0.42))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Right side of top half (x = 61..rect.end-6): Rounded Type Pills + Anomaly Badge (Ability button at y=62!)
		var rx: float = rect.position.x + 61.0
		var rw: float = rect.size.x - 67.0
		var types_arr: Array = data.get("types", ["Normal"]) as Array
		var tx: float = rx
		for raw_t in types_arr:
			var t_str := str(raw_t).strip_edges().to_lower()
			var t_col: Color = FusionPreviewUI.TYPE_COLORS.get(t_str, Color("#888894")) as Color
			var pill_w: float = maxf(35.0, float(t_str.length()) * 4.8 + 10.0)
			var pr := Rect2(tx, rect.position.y + 34.0, pill_w, 11.0)
			_draw_rounded_pill(pr, t_col, t_col.darkened(0.45))
			if fnt != null:
				draw_string(fnt, Vector2(pr.position.x + 2.0, pr.position.y + 8.5), t_str.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, pr.size.x - 4.0, 5, Color.WHITE)
			tx += pill_w + 4.0

		# Anomaly / Self-Fusion / Custom Art Status Badge (y = 48..59)
		var anom_v := str(data.get("anomaly_variant", ""))
		var is_self := bool(data.get("is_self_fusion", false)) or (
			not str(data.get("head_species_id", "")).is_empty()
			and str(data.get("head_species_id", "")).to_lower() == str(data.get("body_species_id", "")).to_lower()
		)
		if not anom_v.is_empty() and fnt != null:
			var ar := Rect2(rx, rect.position.y + 48.0, rw, 11.0)
			_draw_rounded_pill(ar, Color("#2D1342"), Color("#DF8EFF"))
			var anom_lbl := ("★ %s · CUSTOM" if is_custom_art else "✦ %s INHERITED") % anom_v.to_upper()
			draw_string(fnt, Vector2(ar.position.x + 4.0, ar.position.y + 8.5), anom_lbl, HORIZONTAL_ALIGNMENT_LEFT, rw - 8.0, 5, Color("#F6CEFF"))
		elif is_self and is_custom_art and fnt != null:
			var sr := Rect2(rx, rect.position.y + 48.0, rw, 11.0)
			_draw_rounded_pill(sr, Color("#33220B"), Color("#FFD25A"))
			draw_string(fnt, Vector2(sr.position.x + 4.0, sr.position.y + 8.5), "★ APEX SELF-FUSION (+25% XP)", HORIZONTAL_ALIGNMENT_LEFT, rw - 8.0, 5, Color("#FFF0A6"))
		elif is_custom_art and fnt != null:
			var cr := Rect2(rx, rect.position.y + 48.0, rw, 11.0)
			_draw_rounded_pill(cr, Color("#2B1F0E"), Color("#FFB84D"))
			draw_string(fnt, Vector2(cr.position.x + 4.0, cr.position.y + 8.5), "★ CUSTOM FUSION ART", HORIZONTAL_ALIGNMENT_LEFT, rw - 8.0, 5, Color("#FFE48A"))
		elif fnt != null:
			var nr := Rect2(rx, rect.position.y + 48.0, rw, 11.0)
			_draw_rounded_pill(nr, Color("#151B26"), Color("#567084"))
			var res_lbl := "◈ APEX SELF-FORM (+25% XP)" if is_self else "◈ DUAL-RESONANCE FORM"
			draw_string(fnt, Vector2(nr.position.x + 4.0, nr.position.y + 8.5), res_lbl, HORIZONTAL_ALIGNMENT_LEFT, rw - 8.0, 5, Color("#A2C8E0"))

		# Subtle carved divider below Variant Selector Pill (y = 97)
		draw_line(Vector2(rect.position.x + 5.0, rect.position.y + 97.0), Vector2(rect.end.x - 5.0, rect.position.y + 97.0), Color("#4A3E2A"), 1.0)

		# Weighted Base Stat Bars + Explicit +/- Delta Indicators (y = 99..153)
		var bs: Dictionary = data.get("base_stats", {}) as Dictionary
		var obs: Dictionary = other.get("base_stats", {}) as Dictionary
		var sy: float = rect.position.y + 99.0
		for sk in FusionPreviewUI.STAT_KEYS:
			var v: int = int(bs.get(sk, 60))
			var ov: int = int(obs.get(sk, 60))
			var diff: int = v - ov
			var col: Color = Color("#5AE688") if diff > 0 else (Color("#EE6E58") if diff < 0 else Color("#74C4EE"))
			if fnt != null:
				draw_string(fnt, Vector2(rect.position.x + 5.0, sy + 7.0), str(FusionPreviewUI.STAT_LABELS[sk]), HORIZONTAL_ALIGNMENT_LEFT, 22.0, 5, Color("#B4AA98"))
				draw_string(fnt, Vector2(rect.position.x + 24.0, sy + 7.0), "%3d" % v, HORIZONTAL_ALIGNMENT_RIGHT, 18.0, 5, col)

			var bar_x: float = rect.position.x + 46.0
			var bar_w: float = rect.size.x - 74.0
			var fill_w: float = (bar_w - 2.0) * clampf(float(v) / 160.0, 0.05, 1.0)
			draw_rect(Rect2(bar_x, sy + 1.5, bar_w, 5.5), Color("#0C0E14"))
			draw_rect(Rect2(bar_x, sy + 1.5, bar_w, 5.5), Color("#2D2A32"), false, 1.0)
			draw_rect(Rect2(bar_x + 1.0, sy + 2.5, fill_w, 3.5), col)
			draw_rect(Rect2(bar_x + 1.0, sy + 2.5, fill_w, 1.0), col.lightened(0.28))

			if fnt != null:
				var delta_txt := "+%d" % diff if diff > 0 else ("%d" % diff if diff < 0 else " 0")
				var delta_col := Color("#74F49E") if diff > 0 else (Color("#F48872") if diff < 0 else Color("#7A7880"))
				# Right-align stat deltas flush to rect.end.x - 8.0 (exact vertical rail as TOTAL BST delta below!)
				draw_string(fnt, Vector2(bar_x + bar_w + 3.0, sy + 7.0), delta_txt, HORIZONTAL_ALIGNMENT_RIGHT, (rect.end.x - 8.0) - (bar_x + bar_w + 3.0), 5, delta_col)
			sy += 9.0

		# TOTAL BST Summary Bar at bottom of card — split left-aligned TOTAL BST & right-aligned delta!
		var bst: int = int(data.get("bst", 0))
		var obst: int = int(other.get("bst", 0))
		var bdiff: int = bst - obst
		var b_rect := Rect2(rect.position.x + 5.0, rect.end.y - 16.0, rect.size.x - 10.0, 11.0)
		draw_rect(b_rect, Color("#12131A"))
		draw_rect(b_rect, Color("#6C5734"), false, 1.0)
		if fnt != null:
			var bst_fnt := MesozoicUIStyle.get_title_font()
			var b_delta_str := "(+%d)" % bdiff if bdiff > 0 else ("(%d)" % bdiff if bdiff < 0 else "(EVEN)")
			var b_col := Color("#74F49E") if bdiff > 0 else (Color("#FFD278") if bdiff == 0 else Color("#F4967E"))
			# Left-aligned TOTAL BST value
			draw_string(bst_fnt, Vector2(b_rect.position.x + 4.0, b_rect.position.y + 8.5), "TOTAL BST: %d" % bst, HORIZONTAL_ALIGNMENT_LEFT, b_rect.size.x - 42.0, 6, b_col)
			# Right-aligned delta aligned vertically with stat delta column above (rect.end.x - 8.0)
			var delta_right_x := rect.end.x - 8.0
			var delta_w := 38.0
			draw_string(bst_fnt, Vector2(delta_right_x - delta_w, b_rect.position.y + 8.5), b_delta_str, HORIZONTAL_ALIGNMENT_RIGHT, delta_w, 6, b_col)

	func _draw_rounded_pill(r: Rect2, fill: Color, border: Color) -> void:
		draw_rect(Rect2(r.position.x + 1.0, r.position.y, r.size.x - 2.0, r.size.y), fill)
		draw_rect(Rect2(r.position.x, r.position.y + 1.0, r.size.x, r.size.y - 2.0), fill)
		draw_line(r.position + Vector2(2.0, 1.5), Vector2(r.end.x - 2.0, r.position.y + 1.5), fill.lightened(0.24), 1.0)
		draw_line(r.position + Vector2(1.0, 0.5), Vector2(r.end.x - 1.0, r.position.y + 0.5), border, 1.0)
		draw_line(Vector2(r.position.x + 1.0, r.end.y - 0.5), Vector2(r.end.x - 1.0, r.end.y - 0.5), border, 1.0)
		draw_line(r.position + Vector2(0.5, 1.0), Vector2(r.position.x + 0.5, r.end.y - 1.0), border, 1.0)
		draw_line(Vector2(r.end.x - 0.5, r.position.y + 1.0), Vector2(r.end.x - 0.5, r.end.y - 1.0), border, 1.0)


# ==============================================================================
# CIRCULAR PORTRAIT CLIP CONTAINER (CLEAN MASK INSIDE RESONANCE PEDESTAL RING)
# ==============================================================================

class _CircularPortraitClip extends Control:
	var clip_center: Vector2 = Vector2(31.0, 56.0)
	var clip_radius: float = 19.4

	func _ready() -> void:
		clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		draw_circle(clip_center, clip_radius, Color.WHITE)


# ==============================================================================
# INFINITE FUSION-STYLE RESONANCE SPLICE ANIMATION OVERLAY (~1.8s)
# ==============================================================================

class _ResonanceSpliceOverlay extends Control:
	var pixel_font: Font = null
	var _active: bool = false
	var _t: float = 0.0
	var _dur: float = 1.80
	var _reveal_fired: bool = false
	var _fused_name: String = ""
	var _on_reveal: Callable = Callable()
	var _on_done: Callable = Callable()

	var _parent_a_rect: TextureRect = null
	var _parent_b_rect: TextureRect = null
	var _result_rect: TextureRect = null
	var _flash_rect: ColorRect = null
	var _banner_lbl: Label = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_STOP

		_parent_a_rect = _make_actor_rect(54.0)
		_parent_b_rect = _make_actor_rect(54.0)
		_result_rect = _make_actor_rect(76.0)
		_result_rect.pivot_offset = Vector2(38.0, 38.0)
		add_child(_parent_a_rect)
		add_child(_parent_b_rect)
		add_child(_result_rect)

		_banner_lbl = Label.new()
		_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_banner_lbl.position = Vector2(24.0, 178.0)
		_banner_lbl.size = Vector2(336.0, 22.0)
		if pixel_font != null:
			_banner_lbl.add_theme_font_override("font", pixel_font)
		_banner_lbl.add_theme_font_size_override("font_size", 7)
		_banner_lbl.add_theme_color_override("font_color", Color("#FFE484"))
		_banner_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.06, 0.98))
		_banner_lbl.add_theme_constant_override("outline_size", 2)
		add_child(_banner_lbl)

		_flash_rect = ColorRect.new()
		_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_flash_rect.color = Color(1.0, 0.96, 0.84, 0.0)
		_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_flash_rect)

	func _make_actor_rect(sz: float) -> TextureRect:
		var tr := TextureRect.new()
		tr.size = Vector2(sz, sz)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return tr

	func start_sequence(h_id: String, b_id: String, disp_name: String, is_shiny: bool, sprite_var: String, dur: float, on_reveal: Callable, on_done: Callable) -> void:
		_fused_name = disp_name
		_dur = maxf(0.8, dur)
		_t = 0.0
		_reveal_fired = false
		_on_reveal = on_reveal
		_on_done = on_done
		_active = true
		visible = true

		_parent_a_rect.texture = FusionSpriteBuilder._resolve_base_texture(h_id)
		_parent_b_rect.texture = FusionSpriteBuilder._resolve_base_texture(b_id)
		_parent_a_rect.visible = true
		_parent_b_rect.visible = true
		FusionSpriteBuilder.apply_fusion_visual(_result_rect, h_id, b_id, is_shiny, "", sprite_var, 0)
		_result_rect.visible = false
		_banner_lbl.text = "RESONANCE SPLICING..."
		_flash_rect.color.a = 0.0
		_update_frame()

	func _process(delta: float) -> void:
		if not _active:
			return
		_t += delta
		_update_frame()
		if _t >= _dur:
			_active = false
			visible = false
			if _on_done.is_valid():
				_on_done.call()

	func _update_frame() -> void:
		var ctr := size * 0.5 + Vector2(0.0, -8.0)
		var merge_t := 0.85
		var flash_end := 1.12

		if _t < merge_t:
			# Orbiting inward spiral toward glowing amber vortex!
			var p := clampf(_t / merge_t, 0.0, 1.0)
			var ease_in := 1.0 - pow(1.0 - p, 2.0)
			var radius := lerpf(92.0, 4.0, ease_in)
			var ang := p * TAU * 2.2
			var sc := lerpf(1.0, 0.42, p)
			_parent_a_rect.scale = Vector2(sc, sc)
			_parent_b_rect.scale = Vector2(sc, sc)
			_parent_a_rect.position = ctr + Vector2(cos(ang), sin(ang) * 0.56) * radius - _parent_a_rect.size * 0.5 * sc
			_parent_b_rect.position = ctr + Vector2(cos(ang + PI), sin(ang + PI) * 0.56) * radius - _parent_b_rect.size * 0.5 * sc
			_flash_rect.color.a = clampf((p - 0.72) / 0.28, 0.0, 1.0) * 0.88
		else:
			if not _reveal_fired:
				_reveal_fired = true
				_parent_a_rect.visible = false
				_parent_b_rect.visible = false
				_result_rect.visible = true
				_banner_lbl.text = "★ SPLICED: %s ★" % _fused_name
				if _on_reveal.is_valid():
					_on_reveal.call()
			var rp := clampf((_t - merge_t) / maxf(0.1, _dur - merge_t), 0.0, 1.0)
			var pop_sc := lerpf(0.45, 1.14, clampf(rp / 0.28, 0.0, 1.0))
			if rp > 0.28:
				pop_sc = lerpf(1.14, 1.0, clampf((rp - 0.28) / 0.22, 0.0, 1.0))
			_result_rect.scale = Vector2(pop_sc, pop_sc)
			_result_rect.position = ctr - _result_rect.size * 0.5
			_flash_rect.color.a = maxf(0.0, 1.0 - ((_t - merge_t) / maxf(0.05, flash_end - merge_t))) * 0.92
		queue_redraw()

	func _draw() -> void:
		if not _active:
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.035, 0.06, 0.94))
		var ctr := size * 0.5 + Vector2(0.0, -8.0)
		var pulse := 0.85 + 0.15 * sin(_t * 12.0)
		# Multi-ring glowing amber-energy vortex
		draw_circle(ctr, 52.0 * pulse, Color(1.0, 0.68, 0.18, 0.10))
		draw_circle(ctr, 34.0 * pulse, Color(0.28, 0.88, 1.0, 0.12))
		draw_arc(ctr, 46.0 * pulse, _t * 3.5, _t * 3.5 + TAU * 0.72, 28, Color("#FFB84D"), 2.0)
		draw_arc(ctr, 32.0 * pulse, -_t * 4.8, -_t * 4.8 + TAU * 0.68, 24, Color("#4CE4FF"), 1.6)
		# Swirling energy sparks
		for i in range(12):
			var a := float(i) * (TAU / 12.0) + _t * 4.2
			var rr := 22.0 + 38.0 * fmod(1.0 - _t * 1.4 + float(i) * 0.13 + 10.0, 1.0)
			var sp := ctr + Vector2(cos(a), sin(a) * 0.65) * rr
			draw_rect(Rect2(sp - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), Color("#FFE484") if i % 2 == 0 else Color("#6EE8FF"))

class_name EvolutionPopup
extends CanvasLayer

## Modernized Pokémon-Style HD-2D Evolution Ceremony Popup (res://ui/evolution_popup.gd / EvolutionScreen.tscn).
## Shares the exact carved-basalt & hammered-bronze aesthetic, sculpted stone pedestal, pure-white
## + warm amber-rim silhouette morph shader, 2-row Stat Gain Grid, NEW MOVE LEARNED + PALEODEX
## UPDATED badge row, and -10 dB BGM fanfare ducking with EvolutionCutscene.

signal evolution_finished(evolved: bool, party_index: int, final_species_id: String)
signal dismissed

@export var pixel_font: Font
@export var fast_mode: bool = false

const FRAME_RECT: Rect2 = Rect2(14.0, 38.0, 356.0, 182.0)
const LOWER_CARD_RECT: Rect2 = Rect2(22.0, 120.0, 340.0, 88.0)
const SPRITE_CENTER: Vector2 = Vector2(192.0, 80.0)
const PEDESTAL_CENTER: Vector2 = Vector2(192.0, 112.0)
const HOLD_CANCEL_DURATION: float = 0.38

var party_index: int = -1
var old_species_id: String = ""
var new_species_id: String = ""
var allow_cancel: bool = true
var is_shiny: bool = false

var is_fused_evolution: bool = false
var old_head_id: String = ""
var old_body_id: String = ""
var new_head_id: String = ""
var new_body_id: String = ""
var fusion_variant: String = FusionSpriteBuilder.VARIANT_BADASS
var fusion_variant_index: int = 0
var _relic_species_filter: String = ""
var _target_species_override: String = ""

var _stage: _EvolutionStageVisual = null
var _frame_visual: _EvolutionCeremonyFrame = null
var _old_tex: Texture2D = null
var _new_tex: Texture2D = null
var _old_mat: ShaderMaterial = null
var _new_mat: ShaderMaterial = null
var _silhouette_mat: ShaderMaterial = null
var _sprite: Sprite2D = null
var _header_plaque: PanelContainer = null
var _title_lbl: Label = null
var _body_lbl: Label = null
var _gains_lbl: Label = null
var _stat_grid: GridContainer = null
var _badge_row: VBoxContainer = null
var _hint_lbl: Label = null
var _cancel_bar_bg: PanelContainer = null
var _cancel_bar_fill: ColorRect = null
var _ok_btn: Button = null

var _phase: String = "idle" # "morphing" | "cancelled" | "completed"
var _anim_t: float = 0.0
var _morph_progress: float = 0.0
var _flash_intensity: float = 0.0
var _cancel_hold_t: float = 0.0
var _morph_tween: Tween = null
var _stat_gains: Dictionary = {}
var _old_display_name: String = ""
var _new_display_name: String = ""
var _base_sprite_scale: float = 1.0
var _prev_bgm_track_id: String = ""
var _hidden_hud_layers: Array[CanvasLayer] = []
var _burst_sparks: Array[Dictionary] = []
var _ceremony_registered: bool = false


func setup(
	p_party_index: int,
	p_old_species_id: String,
	p_new_species_id: String,
	p_allow_cancel: bool = true,
	p_is_shiny: bool = false,
	p_font: Font = null
) -> void:
	party_index = p_party_index
	old_species_id = p_old_species_id.strip_edges().to_lower()
	new_species_id = p_new_species_id.strip_edges().to_lower()
	allow_cancel = p_allow_cancel
	is_shiny = p_is_shiny
	if p_font != null:
		pixel_font = p_font
	if party_index >= 0 and party_index < GameState.party.size():
		_old_display_name = str(GameState.party[party_index].get("display_name", old_species_id.capitalize()))
	else:
		_old_display_name = old_species_id.capitalize()
	var evo_info: Dictionary = GameState.get_species_evolution_entry(old_species_id)
	var target_sp_meta: Dictionary = GameState.get_species_data(new_species_id)
	if not target_sp_meta.is_empty():
		_new_display_name = str(target_sp_meta.get("display_name", new_species_id.capitalize()))
	else:
		_new_display_name = str(evo_info.get("display_name", new_species_id.capitalize()))
	if old_species_id == AmbreeEvolutionDB.BASE_SPECIES_ID and AmbreeEvolutionDB.is_ambree_evolution(new_species_id):
		_target_species_override = new_species_id


func setup_fused(
	p_party_index: int,
	p_old_head: String,
	p_old_body: String,
	p_new_head: String,
	p_new_body: String,
	p_allow_cancel: bool = true,
	p_is_shiny: bool = false,
	p_variant: String = FusionSpriteBuilder.VARIANT_BADASS,
	p_variant_index: int = 0,
	p_relic_filter: String = "",
	p_font: Font = null
) -> void:
	is_fused_evolution = true
	party_index = p_party_index
	old_head_id = p_old_head.strip_edges().to_lower()
	old_body_id = p_old_body.strip_edges().to_lower()
	new_head_id = p_new_head.strip_edges().to_lower()
	new_body_id = p_new_body.strip_edges().to_lower()
	old_species_id = "%s_%s" % [old_head_id, old_body_id]
	new_species_id = "%s_%s" % [new_head_id, new_body_id]
	allow_cancel = p_allow_cancel
	is_shiny = p_is_shiny
	fusion_variant = FusionSpriteBuilder.normalize_variant(p_variant)
	fusion_variant_index = maxi(0, p_variant_index)
	_relic_species_filter = p_relic_filter.strip_edges().to_lower()
	if p_font != null:
		pixel_font = p_font

	if party_index >= 0 and party_index < GameState.party.size():
		_old_display_name = str(GameState.party[party_index].get("display_name", old_species_id.capitalize()))
	else:
		_old_display_name = str(GameState.compute_fusion_stats(old_head_id, old_body_id)["display_name"])
	_new_display_name = str(GameState.compute_fusion_stats(new_head_id, new_body_id)["display_name"])


func _active_font() -> Font:
	if pixel_font != null:
		return pixel_font
	return BattleHUD.get_display_font()


func _ready() -> void:
	layer = 96
	process_mode = Node.PROCESS_MODE_ALWAYS
	MesozoicUIStyle.push_modal_overlay(self)
	if GameState != null and not _ceremony_registered:
		_ceremony_registered = true
		GameState.set_evolution_ceremony_active(true)
	_suppress_overworld_huds()
	if is_fused_evolution:
		var old_vis := FusionSpriteBuilder.build_fusion_visual(old_head_id, old_body_id, is_shiny, "", fusion_variant, fusion_variant_index)
		var new_vis := FusionSpriteBuilder.build_fusion_visual(new_head_id, new_body_id, is_shiny, "", fusion_variant, fusion_variant_index)
		_old_tex = old_vis.get("texture") as Texture2D
		_old_mat = old_vis.get("material") as ShaderMaterial
		_new_tex = new_vis.get("texture") as Texture2D
		_new_mat = new_vis.get("material") as ShaderMaterial
	else:
		_old_tex = EvolutionCutscene.resolve_species_evo_texture(old_species_id, is_shiny)
		_new_tex = EvolutionCutscene.resolve_species_evo_texture(new_species_id, is_shiny)
		_old_mat = null
		_new_mat = null
	_silhouette_mat = EvolutionCutscene.create_silhouette_shader_material()
	_build_ui()
	call_deferred("_begin_morph_ceremony")


func _unregister_ceremony_active() -> void:
	if _ceremony_registered:
		_ceremony_registered = false
		if GameState != null:
			GameState.set_evolution_ceremony_active(false)


func _exit_tree() -> void:
	_unregister_ceremony_active()
	_restore_bgm()
	_restore_overworld_huds()


func _suppress_overworld_huds() -> void:
	_hidden_hud_layers.clear()
	var tree := get_tree()
	if tree == null or tree.root == null:
		return
	var stack: Array[Node] = [tree.root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is CanvasLayer and cur != self and (cur as CanvasLayer).visible and (cur as CanvasLayer).layer < layer:
			var nm := cur.name.to_lower()
			if nm.contains("overworldhud") or nm.contains("interiorhud") or nm.contains("zonehud") or nm.contains("controlhint") or nm.contains("controlbar"):
				(cur as CanvasLayer).visible = false
				_hidden_hud_layers.append(cur as CanvasLayer)
		for ch in cur.get_children():
			stack.append(ch)


func _restore_overworld_huds() -> void:
	for hud_layer in _hidden_hud_layers:
		if is_instance_valid(hud_layer):
			hud_layer.visible = true
	_hidden_hud_layers.clear()


func _restore_bgm() -> void:
	if AudioManager != null and not _prev_bgm_track_id.is_empty():
		var restore_id := _prev_bgm_track_id
		_prev_bgm_track_id = ""
		if AudioManager.current_track_id != restore_id:
			AudioManager.play_bgm(restore_id, 0.50, true)


func _compute_sprite_scale(tex: Texture2D) -> float:
	if tex == null:
		return 1.0
	var max_dim := maxf(float(tex.get_width()), float(tex.get_height()))
	return clampf(58.0 / maxf(1.0, max_dim), 0.35, 1.35)


func _spawn_burst_sparks() -> void:
	_burst_sparks.clear()
	for i in range(28):
		var ang := float(i) * TAU / 28.0 + float(i % 3) * 0.08
		var spd := 34.0 + float((i * 19) % 52)
		var life := 0.85 + float(i % 4) * 0.22
		_burst_sparks.append({
			"pos": SPRITE_CENTER,
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd * 0.58 - 18.0),
			"age": 0.0,
			"life": life,
			"size": 2.0 if (i % 3 == 0) else 1.5,
			"bright": (i % 2 == 0),
		})


func _build_ui() -> void:
	var root := Control.new()
	root.name = "EvolutionRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	_stage = _EvolutionStageVisual.new()
	_stage.owner_popup = self
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(_stage)

	_frame_visual = _EvolutionCeremonyFrame.new()
	_frame_visual.name = "EvolutionCeremonyFrame"
	_frame_visual.owner_popup = self
	_frame_visual.frame_rect = FRAME_RECT
	_frame_visual.aura_center = SPRITE_CENTER + Vector2(0.0, 1.0)
	_frame_visual.pedestal_center = PEDESTAL_CENTER
	_frame_visual.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(_frame_visual)

	_header_plaque = PanelContainer.new()
	_header_plaque.name = "EvolutionHeaderPlaque"
	_header_plaque.position = Vector2(88.0, 29.0)
	_header_plaque.size = Vector2(208.0, 17.0)
	_header_plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header_plaque.add_theme_stylebox_override("panel", _make_header_plaque_style())
	root.add_child(_header_plaque)

	var star_icon := PaleodexNewEntryUI._make_gold_star_icon()
	var hdr_hb := HBoxContainer.new()
	hdr_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr_hb.add_theme_constant_override("separation", 5)
	_header_plaque.add_child(hdr_hb)

	var star_l := TextureRect.new()
	star_l.texture = star_icon
	star_l.custom_minimum_size = Vector2(7.0, 7.0)
	star_l.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	star_l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr_hb.add_child(star_l)

	_title_lbl = Label.new()
	_title_lbl.name = "EvolutionHeaderTitle"
	_title_lbl.text = "AMBER EVOLUTION CEREMONY"
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_title_lbl, 7, Color("#FFE88A"))
	hdr_hb.add_child(_title_lbl)

	var star_r := TextureRect.new()
	star_r.texture = star_icon
	star_r.custom_minimum_size = Vector2(7.0, 7.0)
	star_r.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	star_r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr_hb.add_child(star_r)

	_sprite = Sprite2D.new()
	_sprite.name = "EvolvingCreatureSprite"
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.texture = _old_tex
	_sprite.material = _old_mat
	_sprite.position = SPRITE_CENTER
	_base_sprite_scale = _compute_sprite_scale(_old_tex)
	_sprite.scale = Vector2(_base_sprite_scale, _base_sprite_scale)
	root.add_child(_sprite)

	_body_lbl = Label.new()
	_body_lbl.name = "EvolutionBodyLabel"
	_body_lbl.text = "What? %s is evolving!" % _old_display_name
	_body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body_lbl.position = Vector2(26.0, 144.0)
	_body_lbl.size = Vector2(332.0, 16.0)
	_style_label(_body_lbl, 7, Color("#FAF4E6"))
	root.add_child(_body_lbl)

	# Structured 2-Row x 3-Column Stat Gain Grid (y = 136..168)
	_stat_grid = GridContainer.new()
	_stat_grid.name = "EvolutionStatGainGrid"
	_stat_grid.columns = 3
	_stat_grid.add_theme_constant_override("h_separation", 6)
	_stat_grid.add_theme_constant_override("v_separation", 3)
	_stat_grid.position = Vector2(31.0, 136.0)
	_stat_grid.size = Vector2(322.0, 33.0)
	_stat_grid.visible = false
	root.add_child(_stat_grid)

	# Highlighted In-Card Notification Stack: Bright Beveled Amber-Gold Learned-Move Banner + Paleodex Updated Badge (y = 171..206)
	_badge_row = VBoxContainer.new()
	_badge_row.name = "EvolutionRewardBadgesRow"
	_badge_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_badge_row.add_theme_constant_override("separation", 2)
	_badge_row.position = Vector2(26.0, 171.0)
	_badge_row.size = Vector2(332.0, 35.0)
	_badge_row.visible = false
	root.add_child(_badge_row)

	_gains_lbl = Label.new()
	_gains_lbl.name = "EvolutionLegacyGainsLabel"
	_gains_lbl.visible = false
	root.add_child(_gains_lbl)

	_hint_lbl = Label.new()
	_hint_lbl.name = "EvolutionCancelHintLabel"
	_hint_lbl.text = "[HOLD ESC / B] TO CANCEL EVOLUTION" if allow_cancel else "EVOLUTION RELIC LOCKED — CANNOT CANCEL"
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_lbl.position = Vector2(32.0, 170.0)
	_hint_lbl.size = Vector2(320.0, 12.0)
	_style_label(_hint_lbl, 6, Color("#CEBE9C"))
	root.add_child(_hint_lbl)

	_cancel_bar_bg = PanelContainer.new()
	_cancel_bar_bg.name = "CancelHoldProgressBar"
	_cancel_bar_bg.position = Vector2(128.0, 185.0)
	_cancel_bar_bg.size = Vector2(128.0, 6.0)
	_cancel_bar_bg.visible = allow_cancel
	var cbs := StyleBoxFlat.new()
	cbs.bg_color = Color(0.08, 0.09, 0.13, 0.94)
	cbs.border_color = Color("#6A512B")
	cbs.set_border_width_all(1)
	cbs.anti_aliasing = false
	_cancel_bar_bg.add_theme_stylebox_override("panel", cbs)
	root.add_child(_cancel_bar_bg)

	_cancel_bar_fill = ColorRect.new()
	_cancel_bar_fill.color = Color("#E86048")
	_cancel_bar_fill.position = Vector2(1.0, 1.0)
	_cancel_bar_fill.size = Vector2(0.0, 4.0)
	_cancel_bar_bg.add_child(_cancel_bar_fill)

	_ok_btn = PaleodexNewEntryUI.make_beveled_amber_button(
		"CONTINUE [E / ENTER]",
		_active_font(),
		PaleodexNewEntryUI._make_play_triangle_icon()
	)
	_ok_btn.name = "ContinueEvolutionButton"
	_ok_btn.position = Vector2(120.0, 211.0)
	_ok_btn.size = Vector2(144.0, 21.0)
	_ok_btn.visible = false
	_ok_btn.pressed.connect(_close)
	root.add_child(_ok_btn)


func _populate_stat_gain_grid(gains: Dictionary) -> void:
	if not is_instance_valid(_stat_grid):
		return
	for ch in _stat_grid.get_children():
		ch.queue_free()

	var specs: Array[Array] = [
		["max_hp", "HP"],
		["atk", "ATK"],
		["def", "DEF"],
		["sp_atk", "SP. ATK"],
		["sp_def", "SP. DEF"],
		["spd", "SPEED"],
	]
	var up_tri_tex := _make_green_up_arrow_icon()
	var legacy_parts: Array[String] = []
	for sp in specs:
		var key: String = str(sp[0])
		var lbl_txt: String = str(sp[1])
		var delta_v: int = int(gains.get(key, 0))
		if delta_v <= 0:
			continue
		legacy_parts.append("%s +%d" % [lbl_txt, delta_v])
		var tile := EvolutionCutscene.make_stat_gain_tile(lbl_txt, delta_v, _active_font(), up_tri_tex)
		tile.name = "StatGainPill_%s" % key
		_stat_grid.add_child(tile)

	_gains_lbl.text = "  ".join(legacy_parts)
	_stat_grid.visible = not legacy_parts.is_empty()


func _populate_reward_badges(res: Dictionary) -> void:
	if not is_instance_valid(_badge_row):
		return
	for ch in _badge_row.get_children():
		ch.queue_free()

	var banner_msg := ""
	var learned_banners: Array = res.get("learned_move_banners", []) as Array
	if not learned_banners.is_empty():
		banner_msg = str(learned_banners[0]).strip_edges()
	else:
		var move_label := ""
		var new_moves_arr: Array = res.get("new_moves", []) as Array
		if not new_moves_arr.is_empty():
			move_label = EvolutionCutscene._format_move_name(str(new_moves_arr[0]))
		elif GameState != null and not GameState.last_move_learn_banners.is_empty():
			var last_b := str(GameState.last_move_learn_banners[GameState.last_move_learn_banners.size() - 1]).strip_edges()
			if last_b.contains(_new_display_name) and last_b.contains("learned "):
				banner_msg = last_b
		if banner_msg.is_empty() and move_label.is_empty():
			var sp_key := new_head_id if is_fused_evolution else new_species_id
			var sig_id := str(EvolutionManager.EVOLUTION_SIGNATURE_MOVES.get(sp_key.to_lower(), ""))
			if sig_id.is_empty() and AmbreeEvolutionDB.is_ambree_evolution(sp_key):
				sig_id = AmbreeEvolutionDB.get_signature_move(sp_key)
			if not sig_id.is_empty():
				move_label = EvolutionCutscene._format_move_name(sig_id)
		if banner_msg.is_empty() and not move_label.is_empty():
			banner_msg = "%s learned %s! Swap it in anytime from the Summary screen." % [_new_display_name, move_label]

	if not banner_msg.is_empty():
		var move_badge := EvolutionCutscene.make_learned_move_banner_badge(banner_msg, _active_font())
		move_badge.name = "NewMoveLearnedBadge"
		_badge_row.add_child(move_badge)

	var dex_badge := EvolutionCutscene.make_ceremony_badge(
		"PALEODEX UPDATED",
		EvolutionCutscene.make_paleodex_badge_icon(),
		Color("#13232C"),
		Color("#54C4D8"),
		Color("#B8F2FF"),
		_active_font()
	)
	var dex_sb := dex_badge.get_theme_stylebox("panel") as StyleBoxFlat
	if dex_sb != null:
		dex_sb.content_margin_top = 1.0
		dex_sb.content_margin_bottom = 1.0
	dex_badge.name = "PaleodexUpdatedBadge"
	_badge_row.add_child(dex_badge)
	_badge_row.visible = true


func _begin_morph_ceremony() -> void:
	_phase = "morphing"
	_morph_progress = 0.0
	_cancel_hold_t = 0.0
	if AudioManager != null:
		_prev_bgm_track_id = AudioManager.current_track_id
		if not fast_mode:
			AudioManager.play_bgm("bgm_evolution", 0.35, false)
		AudioManager.play_cry(old_head_id if is_fused_evolution else old_species_id, 1.0)
		AudioManager.play_sfx("pc_boot", 0.02, -3.0)

	if fast_mode or not is_inside_tree():
		_finish_evolution()
		return

	if is_instance_valid(_sprite) and _silhouette_mat != null:
		_sprite.material = _silhouette_mat
		_silhouette_mat.set_shader_parameter("white_mix", 0.85)

	if is_instance_valid(_morph_tween):
		_morph_tween.kill()
	_morph_tween = create_tween()
	_morph_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)

	var step_count: int = 12
	for i in range(step_count):
		var prog: float = float(i + 1) / float(step_count)
		var dur: float = lerpf(0.26, 0.052, prog * prog)
		var use_new: bool = (i % 2 == 1)
		_morph_tween.tween_callback(_on_morph_step.bind(use_new, prog))
		var sc := _base_sprite_scale
		_morph_tween.tween_property(
			_sprite,
			"scale",
			Vector2(sc * 1.16, sc * 0.88) if use_new else Vector2(sc * 0.88, sc * 1.14),
			dur
		).set_trans(Tween.TRANS_SINE)

	_morph_tween.tween_callback(_on_morph_tween_done)


func _on_morph_step(use_new: bool, prog: float) -> void:
	if _phase != "morphing" or not is_instance_valid(_sprite):
		return
	_morph_progress = prog
	var target_tex := _new_tex if use_new else _old_tex
	_sprite.texture = target_tex
	_sprite.material = _silhouette_mat
	if _silhouette_mat != null:
		_silhouette_mat.set_shader_parameter("white_mix", lerpf(0.80, 1.0, prog))
	_base_sprite_scale = _compute_sprite_scale(target_tex)
	_sprite.modulate = Color.WHITE
	_flash_intensity = 0.42 if use_new else 0.18
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.04 + prog * 0.28, -3.5)


func _on_morph_tween_done() -> void:
	if _phase == "morphing":
		_finish_evolution()


func cancel_evolution() -> bool:
	if _phase != "morphing" or not allow_cancel:
		return false
	_phase = "cancelled"
	_cancel_hold_t = 0.0
	if is_instance_valid(_morph_tween):
		_morph_tween.kill()
	if is_instance_valid(_sprite):
		_sprite.texture = _old_tex
		_sprite.material = _old_mat
		_base_sprite_scale = _compute_sprite_scale(_old_tex)
		_sprite.scale = Vector2(_base_sprite_scale, _base_sprite_scale)
		_sprite.modulate = Color(1.16, 1.08, 0.72) if (is_shiny and _old_mat == null) else Color.WHITE
	_flash_intensity = 0.0
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, 0.0)
	if GameState != null:
		GameState.flush_deferred_evolution_move_banners(party_index, false)
	_title_lbl.text = "EVOLUTION CANCELLED"
	_title_lbl.add_theme_color_override("font_color", Color("#FFB85C"))
	_body_lbl.position = Vector2(26.0, 148.0)
	_body_lbl.text = "Huh? %s stopped evolving!" % _old_display_name
	_body_lbl.add_theme_color_override("font_color", Color("#FAF4E6"))
	_hint_lbl.visible = false
	_cancel_bar_bg.visible = false
	_stat_grid.visible = false
	_badge_row.visible = false
	_ok_btn.visible = true
	_ok_btn.grab_focus()
	evolution_finished.emit(false, party_index, old_species_id)
	return true


func complete_ceremony_now() -> void:
	if _phase == "morphing":
		if is_instance_valid(_morph_tween):
			_morph_tween.kill()
		_finish_evolution()


func _finish_evolution() -> void:
	if _phase == "completed" or _phase == "cancelled":
		return
	_phase = "completed"
	_morph_progress = 1.0
	_flash_intensity = 1.0
	_spawn_burst_sparks()

	var res: Dictionary = {}
	if party_index >= 0 and party_index < GameState.party.size():
		res = GameState.evolve_party_member(party_index, true, true, _relic_species_filter, _target_species_override)
		_stat_gains = res.get("stat_gains", {}) as Dictionary
		_new_display_name = str(res.get("display_name", _new_display_name))
		new_species_id = str(res.get("new_species_id", new_species_id)).to_lower()
		if bool(res.get("is_fused", false)):
			is_fused_evolution = true
			new_head_id = str(res.get("new_head", new_head_id)).to_lower()
			new_body_id = str(res.get("new_body", new_body_id)).to_lower()
			fusion_variant = str(res.get("fusion_sprite_variant", fusion_variant))
			if is_instance_valid(_sprite):
				FusionSpriteBuilder.apply_creature_visual(_sprite, GameState.party[party_index])
				_base_sprite_scale = _compute_sprite_scale(_sprite.texture)
		else:
			_new_tex = EvolutionCutscene.resolve_species_evo_texture(new_species_id, is_shiny)
			_new_mat = null
			if is_instance_valid(_sprite):
				_sprite.texture = _new_tex
				_sprite.material = null
				_sprite.modulate = Color.WHITE
				_base_sprite_scale = _compute_sprite_scale(_new_tex)

	if is_instance_valid(_sprite):
		_sprite.scale = Vector2(_base_sprite_scale * 1.18, _base_sprite_scale * 1.18)
		if is_inside_tree():
			var settle := create_tween()
			settle.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			settle.tween_property(_sprite, "scale", Vector2(_base_sprite_scale, _base_sprite_scale), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if AudioManager != null:
		AudioManager.duck_bgm_for_fanfare(-10.0, 1.8)
		AudioManager.play_jingle("evolution_complete")
		AudioManager.play_cry(new_head_id if is_fused_evolution else new_species_id, 1.0)

	var headline := ""
	if is_fused_evolution:
		var parts: Array[String] = []
		if bool(res.get("head_evolved", new_head_id != old_head_id)):
			parts.append("HEAD: %s -> %s" % [old_head_id.capitalize(), new_head_id.capitalize()])
		if bool(res.get("body_evolved", new_body_id != old_body_id)):
			parts.append("BODY: %s -> %s" % [old_body_id.capitalize(), new_body_id.capitalize()])
		_header_plaque.position = Vector2(68.0, 29.0)
		_header_plaque.size = Vector2(248.0, 17.0)
		_title_lbl.text = "DNA HALF EVOLUTION COMPLETE!"
		_title_lbl.add_theme_color_override("font_color", Color("#FFE88A"))
		headline = "Congratulations! %s evolved into %s!" % [_old_display_name, _new_display_name]
	else:
		_title_lbl.text = "EVOLUTION COMPLETE!"
		_title_lbl.add_theme_color_override("font_color", Color("#FFE88A"))
		headline = "Congratulations! %s evolved into %s!" % [_old_display_name, _new_display_name]

	_body_lbl.position = Vector2(26.0, 122.0)
	_body_lbl.size = Vector2(332.0, 13.0)
	_body_lbl.text = headline
	_style_label(_body_lbl, 6 if headline.length() > 44 else 7, Color("#FFE88E"))

	_populate_stat_gain_grid(_stat_gains)
	_populate_reward_badges(res)
	_hint_lbl.visible = false
	_cancel_bar_bg.visible = false
	_ok_btn.visible = true
	_ok_btn.grab_focus()
	evolution_finished.emit(true, party_index, new_species_id)


func _unhandled_input(event: InputEvent) -> void:
	if _phase == "morphing":
		var b_pressed := event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode in [KEY_B, KEY_ESCAPE]
		if allow_cancel and (event.is_action_pressed("ui_cancel") or b_pressed):
			get_viewport().set_input_as_handled()
			if DisplayServer.get_name() == "headless" or fast_mode:
				cancel_evolution()
		return
	var e_pressed := event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode in [KEY_E, KEY_ENTER, KEY_SPACE]
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel") or e_pressed:
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	if _phase == "morphing":
		complete_ceremony_now()
	_unregister_ceremony_active()
	_restore_bgm()
	_restore_overworld_huds()
	dismissed.emit()
	queue_free()


func get_phase() -> String:
	return _phase


func get_stat_gain_pill_count() -> int:
	return _stat_grid.get_child_count() if is_instance_valid(_stat_grid) else 0


func get_badge_count() -> int:
	return _badge_row.get_child_count() if is_instance_valid(_badge_row) else 0


func has_white_silhouette_shader() -> bool:
	return _silhouette_mat != null


func _process(delta: float) -> void:
	_anim_t += delta
	if _flash_intensity > 0.0:
		_flash_intensity = maxf(0.0, _flash_intensity - delta * 1.65)
	for sp in _burst_sparks:
		sp["age"] = float(sp["age"]) + delta
		var vel: Vector2 = sp["vel"]
		sp["pos"] = (sp["pos"] as Vector2) + vel * delta
		sp["vel"] = vel * maxf(0.0, 1.0 - delta * 1.4) + Vector2(0.0, -10.0) * delta

	if _phase == "morphing" and allow_cancel:
		var holding_cancel: bool = (
			Input.is_key_pressed(KEY_ESCAPE)
			or Input.is_key_pressed(KEY_B)
			or Input.is_action_pressed("ui_cancel")
		)
		if holding_cancel:
			_cancel_hold_t += delta
			if _cancel_hold_t >= HOLD_CANCEL_DURATION:
				cancel_evolution()
				return
		else:
			_cancel_hold_t = maxf(0.0, _cancel_hold_t - delta * 2.4)
		if is_instance_valid(_cancel_bar_fill):
			_cancel_bar_fill.size.x = clampf(_cancel_hold_t / HOLD_CANCEL_DURATION, 0.0, 1.0) * 126.0

	if is_instance_valid(_sprite) and _phase == "completed":
		_sprite.position.y = SPRITE_CENTER.y + sin(_anim_t * 3.0) * 1.4
	if is_instance_valid(_stage):
		_stage.queue_redraw()
	if is_instance_valid(_frame_visual):
		_frame_visual.queue_redraw()


func _make_header_plaque_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#1B191C")
	sb.border_color = Color("#D9A03C")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	sb.anti_aliasing = false
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	sb.shadow_size = 2
	sb.shadow_offset = Vector2(0.0, 2.0)
	return sb


func _style_label(lbl: Label, sz: int, color: Color) -> void:
	EvolutionCutscene._apply_pixel_lbl(lbl, _active_font(), sz, color)


static func _make_green_up_arrow_icon() -> ImageTexture:
	## Crisp 7x7 bold emerald-green upward arrow (↑) with bright mint highlight & clean vertical stem.
	var img := Image.create(7, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rows: PackedStringArray = PackedStringArray([
		"0003000",
		"0023200",
		"0223220",
		"0012100",
		"0012100",
		"0012100",
		"0011100",
	])
	var dk := Color("#23A85A")
	var mid := Color("#4CEB87")
	var hi := Color("#98FFBE")
	for y in range(7):
		for x in range(7):
			var ch := rows[y][x]
			if ch == "1":
				img.set_pixel(x, y, dk)
			elif ch == "2":
				img.set_pixel(x, y, mid)
			elif ch == "3":
				img.set_pixel(x, y, hi)
	return ImageTexture.create_from_image(img)


class _EvolutionStageVisual extends Control:
	var owner_popup: EvolutionPopup = null

	func _draw() -> void:
		if owner_popup == null:
			return
		var t: float = float(owner_popup._anim_t)
		var flash: float = float(owner_popup._flash_intensity)
		draw_rect(Rect2(Vector2.ZERO, size), Color("#08090F"))

		var c: Vector2 = Vector2(size.x * 0.5, size.y * 0.48)
		draw_circle(c, 152.0, Color(0.92, 0.56, 0.16, 0.055 + flash * 0.05))
		draw_circle(c, 92.0, Color(1.0, 0.74, 0.24, 0.065 + flash * 0.06))

		for m_i in range(18):
			var seed_f := float(m_i) * 19.37
			var mx := fmod(seed_f * 23.0 + sin(t * 0.6 + seed_f) * 10.0 + size.x, size.x)
			var my := fmod(size.y - fmod(t * (10.0 + float(m_i % 5) * 4.0) + seed_f * 11.0, size.y), size.y)
			var ma := 0.22 + 0.34 * (0.5 + 0.5 * sin(t * 3.2 + seed_f))
			draw_rect(Rect2(Vector2(mx, my), Vector2(1.5, 1.5)), Color(1.0, 0.82, 0.42, ma))

		if flash > 0.04:
			draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.96, 0.82, clampf(flash * 0.70, 0.0, 0.86)))


class _EvolutionCeremonyFrame extends Control:
	var owner_popup: EvolutionPopup = null
	var frame_rect: Rect2 = Rect2(14.0, 38.0, 356.0, 182.0)
	var aura_center: Vector2 = Vector2(192.0, 84.0)
	var pedestal_center: Vector2 = Vector2(192.0, 116.0)

	func _draw() -> void:
		if owner_popup == null:
			return
		var t: float = float(owner_popup._anim_t)
		var mp: float = float(owner_popup._morph_progress)
		var is_morph: bool = owner_popup._phase == "morphing"
		var r := frame_rect
		var lc := EvolutionPopup.LOWER_CARD_RECT

		# Drop shadow + Carved-Basalt Ceremony Frame
		draw_rect(Rect2(r.position + Vector2(3.0, 4.0), r.size), Color(0.0, 0.0, 0.0, 0.65))
		draw_rect(r, Color("#15141A"))
		var stage_r := Rect2(r.position + Vector2(5.0, 5.0), Vector2(r.size.x - 10.0, 79.0))
		draw_rect(stage_r, Color("#0F121D"))
		draw_rect(Rect2(stage_r.position, Vector2(stage_r.size.x, 30.0)), Color(0.05, 0.07, 0.12, 0.55))

		# Subtle carved ammonite medallions
		for cx_off in [38.0, 346.0]:
			var mc := Vector2(cx_off, 68.0)
			draw_arc(mc, 11.0, 0.0, TAU, 20, Color(0.76, 0.56, 0.25, 0.16), 1.0)
			draw_arc(mc, 6.5, 0.4, TAU - 0.6, 16, Color(0.76, 0.56, 0.25, 0.14), 1.0)

		var pulse := 0.85 + 0.15 * sin(t * 3.8)
		var tight := lerpf(1.0, 0.56, mp) if is_morph else 1.0
		var ring_col := Color("#FFBA42") if is_morph else Color("#FFD65E")
		draw_circle(aura_center, 50.0 * tight, Color(ring_col.r, ring_col.g, ring_col.b, 0.16 if is_morph else 0.10))
		draw_circle(aura_center, 30.0 * tight, Color(1.0, 0.92, 0.62, 0.16 if is_morph else 0.11))

		for ri in range(3):
			var base_rad := (25.0 + float(ri) * 11.5) * tight
			var wobble := sin(t * (3.0 + float(ri) * 0.7) + float(ri)) * 1.4
			var a_start := t * (1.8 if ri % 2 == 0 else -1.5)
			draw_arc(aura_center, base_rad + wobble, a_start, a_start + TAU * 0.82, 32, Color(ring_col.r, ring_col.g, ring_col.b, (0.44 - float(ri) * 0.10) * pulse), 1.4 if ri == 0 else 1.0)

		# Sculpted 3-tier Carved-Basalt Pedestal
		_draw_ellipse_filled(pedestal_center + Vector2(0.0, 3.0), 42.0, 8.5, Color(0.02, 0.02, 0.04, 0.62))
		_draw_ellipse_filled(pedestal_center + Vector2(0.0, 1.5), 39.0, 7.6, Color("#242022"))
		_draw_ellipse_outline(pedestal_center + Vector2(0.0, 1.5), 39.0, 7.6, Color("#6A512A"), 1.0)
		_draw_ellipse_filled(pedestal_center, 32.0, 6.2, Color("#332D2E"))
		_draw_ellipse_outline(pedestal_center, 32.0, 6.2, Color("#C6903A"), 1.1)
		_draw_ellipse_filled(pedestal_center - Vector2(0.0, 1.2), 23.0, 4.4, Color("#443B38"))
		_draw_ellipse_outline(pedestal_center - Vector2(0.0, 1.2), 23.0, 4.4, Color(1.0, 0.86, 0.44, 0.88 * pulse), 1.0)

		var cone := PackedVector2Array([
			pedestal_center + Vector2(-22.0, -2.0),
			pedestal_center + Vector2(22.0, -2.0),
			pedestal_center + Vector2(34.0, -64.0),
			pedestal_center + Vector2(-34.0, -64.0),
		])
		draw_colored_polygon(cone, Color(1.0, 0.84, 0.38, (0.12 if is_morph else 0.065) * pulse))

		for bsp in owner_popup._burst_sparks:
			var age: float = float(bsp["age"])
			var life: float = maxf(0.01, float(bsp["life"]))
			if age >= life:
				continue
			var alpha: float = clampf(1.0 - age / life, 0.0, 1.0)
			var bp: Vector2 = bsp["pos"]
			var sz: float = float(bsp["size"])
			var bcol := Color(1.0, 0.96, 0.72, alpha) if bool(bsp["bright"]) else Color(1.0, 0.76, 0.26, alpha)
			if r.has_point(bp):
				draw_rect(Rect2(bp - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), bcol)

		# Recessed Carved-Basalt Lower Ceremony Box
		draw_rect(lc, Color("#181A22"))
		draw_rect(Rect2(lc.position, Vector2(lc.size.x, 1.0)), Color(1.0, 0.88, 0.56, 0.22))
		draw_rect(lc, Color("#9C7332"), false, 1.5)
		draw_rect(Rect2(lc.position + Vector2(2.0, 2.0), lc.size - Vector2(4.0, 4.0)), Color(0.28, 0.24, 0.20, 0.75), false, 1.0)

		# Outer beveled hammered-bronze border + 4 amber corner rivets
		draw_rect(r, Color("#D9A03C"), false, 2.0)
		draw_line(r.position + Vector2(1.0, 1.0), Vector2(r.end.x - 1.0, r.position.y + 1.0), Color(1.0, 0.92, 0.64, 0.72), 1.0)
		draw_line(Vector2(r.position.x + 1.0, r.end.y - 1.0), r.end - Vector2(1.0, 1.0), Color(0.36, 0.24, 0.09, 0.90), 1.0)
		draw_rect(Rect2(r.position + Vector2(4.0, 4.0), r.size - Vector2(8.0, 8.0)), Color(0.62, 0.45, 0.20, 0.68), false, 1.0)

		for rv: Vector2 in [
			r.position + Vector2(8.0, 8.0),
			Vector2(r.end.x - 8.0, r.position.y + 8.0),
			Vector2(r.position.x + 8.0, r.end.y - 8.0),
			r.end - Vector2(8.0, 8.0),
		]:
			draw_circle(rv, 2.4, Color("#5A3B14"))
			draw_circle(rv, 1.5, Color("#E5AE44"))
			draw_rect(Rect2(rv - Vector2(0.8, 0.8), Vector2(1.0, 1.0)), Color("#FFF4C8"))

	func _draw_ellipse_filled(center: Vector2, rx: float, ry: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in range(28):
			var a := float(i) * TAU / 28.0
			pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		draw_colored_polygon(pts, col)

	func _draw_ellipse_outline(center: Vector2, rx: float, ry: float, col: Color, width: float) -> void:
		var pts := PackedVector2Array()
		for i in range(29):
			var a := float(i) * TAU / 28.0
			pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		draw_polyline(pts, col, width)

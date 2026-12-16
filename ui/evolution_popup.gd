class_name EvolutionPopup
extends CanvasLayer

## Gen 5 Paleo-Tech Post-Battle & Evolution-Relic Ceremony Cutscene (res://ui/evolution_popup.gd).
## Plays an accelerating white-cyan silhouette morph Tween between old & new species,
## allows pressing ui_cancel mid-sequence to cancel level-up evolutions (blocked for Relic evolutions),
## commits GameState.evolve_party_member() (updating Paleodex & checking SPECIES_LEARNSETS),
## plays AudioManager.play_jingle("evolution_complete") and AudioManager.play_cry(new_species_id).

signal evolution_finished(evolved: bool, party_index: int, final_species_id: String)
signal dismissed

@export var pixel_font: Font
@export var fast_mode: bool = false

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

var _stage: _EvolutionStageVisual = null
var _old_tex: Texture2D = null
var _new_tex: Texture2D = null
var _old_mat: ShaderMaterial = null
var _new_mat: ShaderMaterial = null
var _sprite: Sprite2D = null
var _title_lbl: Label = null
var _body_lbl: Label = null
var _gains_lbl: Label = null
var _hint_lbl: Label = null
var _ok_btn: Button = null

var _phase: String = "idle" # "morphing" | "cancelled" | "completed"
var _anim_t: float = 0.0
var _flash_intensity: float = 0.0
var _morph_tween: Tween = null
var _stat_gains: Dictionary = {}
var _old_display_name: String = ""
var _new_display_name: String = ""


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
	_new_display_name = str(evo_info.get("display_name", new_species_id.capitalize()))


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


func _ready() -> void:
	layer = 96
	process_mode = Node.PROCESS_MODE_ALWAYS
	if is_fused_evolution:
		var old_vis := FusionSpriteBuilder.build_fusion_visual(old_head_id, old_body_id, is_shiny, "", fusion_variant, fusion_variant_index)
		var new_vis := FusionSpriteBuilder.build_fusion_visual(new_head_id, new_body_id, is_shiny, "", fusion_variant, fusion_variant_index)
		_old_tex = old_vis.get("texture") as Texture2D
		_old_mat = old_vis.get("material") as ShaderMaterial
		_new_tex = new_vis.get("texture") as Texture2D
		_new_mat = new_vis.get("material") as ShaderMaterial
	else:
		_old_tex = BW2SpriteAtlas.get_species_texture(old_species_id)
		_new_tex = BW2SpriteAtlas.get_species_texture(new_species_id)
		_old_mat = null
		_new_mat = null
	_build_ui()
	call_deferred("_begin_morph_ceremony")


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

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(308.0, 0.0)
	panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.05, 0.07, 0.12, 0.96), Color(0.24, 0.94, 1.0), 2, 10))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.text = "PRIMAL EVOLUTION CEREMONY"
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_title_lbl, 9, Color(0.32, 0.96, 1.0))
	vbox.add_child(_title_lbl)

	var sprite_box := Control.new()
	sprite_box.custom_minimum_size = Vector2(0.0, 74.0)
	vbox.add_child(sprite_box)

	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.texture = _old_tex
	_sprite.material = _old_mat
	_sprite.position = Vector2(144.0, 38.0)
	_sprite.scale = Vector2(1.05, 1.05)
	sprite_box.add_child(_sprite)

	_body_lbl = Label.new()
	_body_lbl.text = "What? %s is evolving!" % _old_display_name.to_upper()
	_body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_body_lbl, 8, Color(0.98, 0.96, 0.88))
	vbox.add_child(_body_lbl)

	_gains_lbl = Label.new()
	_gains_lbl.visible = false
	_gains_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gains_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_gains_lbl, 7, Color(1.0, 0.84, 0.34))
	vbox.add_child(_gains_lbl)

	_hint_lbl = Label.new()
	_hint_lbl.text = "[ESC / X] CANCEL EVOLUTION" if allow_cancel else "EVOLUTION RELIC LOCKED — CANNOT CANCEL"
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_hint_lbl, 6, Color(0.64, 0.78, 0.88))
	vbox.add_child(_hint_lbl)

	_ok_btn = Button.new()
	_ok_btn.text = "CONTINUE"
	_ok_btn.visible = false
	_style_button(_ok_btn, Color(0.12, 0.26, 0.24), Color(0.36, 0.96, 0.82))
	_ok_btn.pressed.connect(_close)
	vbox.add_child(_ok_btn)


func _begin_morph_ceremony() -> void:
	_phase = "morphing"
	if AudioManager != null:
		AudioManager.play_cry(old_head_id if is_fused_evolution else old_species_id, 1.0)
		AudioManager.play_sfx("pc_boot", 0.02, -3.0)

	if fast_mode or not is_inside_tree():
		_finish_evolution()
		return

	# Accelerating Gen 5 silhouette-morph Tween between old & new species
	if is_instance_valid(_morph_tween):
		_morph_tween.kill()
	_morph_tween = create_tween()
	_morph_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)

	var step_count: int = 10
	for i in range(step_count):
		var dur: float = lerpf(0.24, 0.055, float(i) / float(step_count - 1))
		var use_new: bool = (i % 2 == 1)
		_morph_tween.tween_callback(func() -> void:
			if _phase != "morphing" or not is_instance_valid(_sprite):
				return
			_sprite.texture = _new_tex if use_new else _old_tex
			_sprite.material = _new_mat if use_new else _old_mat
			_sprite.modulate = Color(2.4, 2.8, 3.0, 1.0) if use_new else Color(1.8, 2.2, 2.6, 1.0)
			_flash_intensity = 0.65 if use_new else 0.25
		)
		_morph_tween.tween_property(_sprite, "scale", Vector2(1.24, 0.90) if use_new else Vector2(0.88, 1.18), dur).set_trans(Tween.TRANS_SINE)

	# Climactic bright white-cyan burst -> reveal evolved creature
	_morph_tween.tween_callback(func() -> void:
		if _phase != "morphing":
			return
		_finish_evolution()
	)


func cancel_evolution() -> bool:
	if _phase != "morphing" or not allow_cancel:
		return false
	_phase = "cancelled"
	if is_instance_valid(_morph_tween):
		_morph_tween.kill()
	if is_instance_valid(_sprite):
		_sprite.texture = _old_tex
		_sprite.material = _old_mat
		_sprite.scale = Vector2(1.05, 1.05)
		_sprite.modulate = Color(1.16, 1.08, 0.72) if (is_shiny and _old_mat == null) else Color.WHITE
	_flash_intensity = 0.0
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, 0.0)
	_title_lbl.text = "EVOLUTION CANCELLED"
	_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.34))
	_body_lbl.text = "Huh? %s stopped evolving!" % _old_display_name.to_upper()
	_hint_lbl.visible = false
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
	_flash_intensity = 1.0

	var res: Dictionary = {}
	if party_index >= 0 and party_index < GameState.party.size():
		res = GameState.evolve_party_member(party_index, true, true, _relic_species_filter)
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
		else:
			_new_tex = BW2SpriteAtlas.get_species_texture(new_species_id)
			_new_mat = null
			if is_instance_valid(_sprite):
				_sprite.texture = _new_tex
				_sprite.material = null
				_sprite.modulate = Color(1.16, 1.08, 0.72) if is_shiny else Color.WHITE

	if is_instance_valid(_sprite):
		_sprite.scale = Vector2(1.22, 1.22)
		if is_inside_tree():
			var settle := create_tween()
			settle.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			settle.tween_property(_sprite, "scale", Vector2(1.10, 1.10), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if AudioManager != null:
		AudioManager.play_jingle("evolution_complete")
		AudioManager.play_cry(new_head_id if is_fused_evolution else new_species_id, 1.0)

	if is_fused_evolution:
		var parts: Array[String] = []
		if bool(res.get("head_evolved", new_head_id != old_head_id)):
			parts.append("HEAD: %s -> %s" % [old_head_id.to_upper(), new_head_id.to_upper()])
		if bool(res.get("body_evolved", new_body_id != old_body_id)):
			parts.append("BODY: %s -> %s" % [old_body_id.to_upper(), new_body_id.to_upper()])
		_title_lbl.text = "★ DNA HALF EVOLUTION COMPLETE! ★"
		_title_lbl.add_theme_color_override("font_color", Color(0.42, 0.98, 0.76))
		_body_lbl.text = "%s evolved into %s!\n[%s]" % [_old_display_name.to_upper(), _new_display_name.to_upper(), "  |  ".join(parts)]
	else:
		_title_lbl.text = "★ EVOLUTION COMPLETE! ★"
		_title_lbl.add_theme_color_override("font_color", Color(0.42, 0.98, 0.76))
		_body_lbl.text = "CONGRATULATIONS!\n%s evolved into %s!" % [_old_display_name.to_upper(), _new_display_name.to_upper()]

	var gain_parts: Array[String] = []
	var labels: Dictionary = { "max_hp": "HP", "atk": "ATK", "def": "DEF", "sp_atk": "SPA", "sp_def": "SPD", "spd": "SPE" }
	for k in ["max_hp", "atk", "def", "sp_atk", "sp_def", "spd"]:
		var d: int = int(_stat_gains.get(k, 0))
		if d > 0:
			gain_parts.append("%s +%d" % [str(labels[k]), d])
	if not gain_parts.is_empty():
		_gains_lbl.text = "  ".join(gain_parts)
		_gains_lbl.visible = true

	_hint_lbl.visible = false
	_ok_btn.visible = true
	_ok_btn.grab_focus()
	evolution_finished.emit(true, party_index, new_species_id)


func _unhandled_input(event: InputEvent) -> void:
	if _phase == "morphing":
		if allow_cancel and event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			cancel_evolution()
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	if _phase == "morphing":
		complete_ceremony_now()
	dismissed.emit()
	queue_free()


func get_phase() -> String:
	return _phase


func _process(delta: float) -> void:
	_anim_t += delta
	if _flash_intensity > 0.0:
		_flash_intensity = maxf(0.0, _flash_intensity - delta * 1.8)
	if is_instance_valid(_stage):
		_stage.queue_redraw()


func _make_box_style(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(border_w)
	sb.set_content_margin_all(pad)
	return sb


func _style_label(lbl: Label, size: int, color: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)


func _style_button(btn: Button, bg: Color, border: Color) -> void:
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 8)
	btn.add_theme_stylebox_override("normal", _make_box_style(bg, border.darkened(0.25), 1, 5))
	btn.add_theme_stylebox_override("hover", _make_box_style(bg.lightened(0.16), border, 2, 5))
	btn.add_theme_stylebox_override("focus", _make_box_style(bg.lightened(0.18), border, 2, 5))
	btn.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))


class _EvolutionStageVisual extends Control:
	var owner_popup: EvolutionPopup = null

	func _draw() -> void:
		if owner_popup == null:
			return
		var t: float = float(owner_popup._anim_t)
		var flash: float = float(owner_popup._flash_intensity)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.07, 0.86))

		var c: Vector2 = size * 0.5
		# Rotating Paleo-Tech DNA helix / evolution rings behind panel
		for i in range(3):
			var r: float = 52.0 + float(i) * 28.0 + sin(t * 4.0 + float(i)) * 4.0
			var col: Color = Color(0.22, 0.94, 1.0, 0.22 + flash * 0.35) if i % 2 == 0 else Color(1.0, 0.78, 0.24, 0.20 + flash * 0.35)
			draw_arc(c, r, t * (1.2 + float(i) * 0.5), t * (1.2 + float(i) * 0.5) + PI * 1.35, 36, col, 2.0)

		if flash > 0.05:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.84, 0.98, 1.0, flash * 0.36))

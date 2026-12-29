class_name EvolutionCutscene
extends CanvasLayer

## Modernized Pokémon-Style HD-2D Evolution Ceremony (res://ui/evolution_cutscene.gd & EvolutionCutscene.tscn).
##
## 1. Setup:  Plays mystical amber evolution BGM, displays "What? [Name] is evolving!" in a
##            carved-basalt ceremony box while swirling amber-gold vortex rings & rising embers
##            gather around the creature atop a sculpted 3-tier basalt stone pedestal.
## 2. Morph:  Pure-white glowing silhouette shader (with 1px warm amber-gold rim) rapidly
##            alternating between pre-evolution and evolved sprites with accelerating tempo
##            and tightening energy vortex rings. Holding [ESC] or [B] cancels level-up/friendship
##            evolutions (Stone/Relic evolutions are locked & non-cancelable).
## 3. Reveal: Full-screen warm white-gold flash shattering into rising amber sparks revealing the
##            full-color evolved sprite, playing its species cry + evolution fanfare (-10 dB BGM duck),
##            "Congratulations! [Old] evolved into [New]!", a structured 2-row Stat Gain Grid,
##            and highlighted NEW MOVE LEARNED + PALEODEX UPDATED badges.

signal cutscene_completed(evolved: bool, result: Dictionary)
signal evolution_cancelled(species_id: String)
signal closed

@export var pixel_font: Font
@export var fast_mode: bool = false

const FRAME_RECT: Rect2 = Rect2(14.0, 38.0, 356.0, 182.0)
const LOWER_CARD_RECT: Rect2 = Rect2(22.0, 120.0, 340.0, 88.0)
const SPRITE_BASE_Y: float = 50.0
const PEDESTAL_CENTER: Vector2 = Vector2(192.0, 112.0)
const AURA_CENTER: Vector2 = Vector2(192.0, 81.0)
const HOLD_CANCEL_DURATION: float = 0.38

const SILHOUETTE_SHADER_CODE: String = """
shader_type canvas_item;

uniform float white_mix : hint_range(0.0, 1.0) = 0.0;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 rim_color : source_color = vec4(1.0, 0.85, 0.36, 1.0);

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.08) {
		discard;
	}
	vec2 px = TEXTURE_PIXEL_SIZE;
	float a_l = texture(TEXTURE, UV + vec2(-px.x, 0.0)).a;
	float a_r = texture(TEXTURE, UV + vec2(px.x, 0.0)).a;
	float a_u = texture(TEXTURE, UV + vec2(0.0, -px.y)).a;
	float a_d = texture(TEXTURE, UV + vec2(0.0, px.y)).a;
	float is_edge = step(min(min(a_l, a_r), min(a_u, a_d)), 0.12);
	vec3 sil_col = mix(vec3(1.0, 0.99, 0.96), rim_color.rgb, is_edge * rim_strength);
	vec3 final_rgb = mix(tex.rgb, sil_col, white_mix);
	COLOR = vec4(final_rgb, tex.a) * v_modulate;
}
"""

static var _cached_silhouette_shader: Shader = null

var _plan: Dictionary = {}
var _follower_node: Node = null
var _phase: String = "intro" # "intro" | "morph" | "reveal" | "cancelled"
var _phase_t: float = 0.0
var _t: float = 0.0
var _morph_progress: float = 0.0
var _morph_shows_new: bool = false
var _silhouette_flash: float = 0.0
var _burst_alpha: float = 0.0
var _cancel_hold_t: float = 0.0
var _showcase_morph_frozen: bool = false
var _commit_result: Dictionary = {}
var _prev_bgm_track_id: String = ""
var _hidden_hud_layers: Array[CanvasLayer] = []
var _ceremony_registered: bool = false

var _vortex_sparks: Array[Dictionary] = []
var _burst_sparks: Array[Dictionary] = []

var _canvas: _EvolutionVortexCanvas = null
var _sprite_rect: TextureRect = null
var _silhouette_mat: ShaderMaterial = null
var _old_tex: Texture2D = null
var _new_tex: Texture2D = null
var _hdr_plaque: PanelContainer = null
var _title_lbl: Label = null
var _dialog_lbl: Label = null
var _stat_grid: GridContainer = null
var _badge_row: VBoxContainer = null
var _summary_lbl: Label = null
var _hint_lbl: Label = null
var _cancel_bar_bg: PanelContainer = null
var _cancel_bar_fill: ColorRect = null
var _continue_btn: Button = null


static func create_silhouette_shader_material() -> ShaderMaterial:
	if _cached_silhouette_shader == null:
		_cached_silhouette_shader = Shader.new()
		_cached_silhouette_shader.code = SILHOUETTE_SHADER_CODE
	var mat := ShaderMaterial.new()
	mat.shader = _cached_silhouette_shader
	mat.set_shader_parameter("white_mix", 0.0)
	mat.set_shader_parameter("rim_strength", 0.92)
	mat.set_shader_parameter("rim_color", Color("#FFD866"))
	return mat


static func make_paleodex_badge_icon() -> ImageTexture:
	## Crisp 7x7 pixel-art Kindle Paleodex tablet icon for the PALEODEX UPDATED badge.
	var img := Image.create(7, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rows: PackedStringArray = PackedStringArray([
		"0111110",
		"1223221",
		"1244421",
		"1245421",
		"1244421",
		"1222221",
		"0111110",
	])
	var pal := {
		"1": Color("#1B2834"),
		"2": Color("#4BA8BE"),
		"3": Color("#FFE688"),
		"4": Color("#1E4352"),
		"5": Color("#9CF4FF"),
	}
	for y in range(7):
		for x in range(7):
			var ch := rows[y][x]
			if pal.has(ch):
				img.set_pixel(x, y, pal[ch])
	return ImageTexture.create_from_image(img)


static func make_stat_gain_tile(label_txt: String, delta_v: int, font: Font, up_tri_tex: Texture2D) -> PanelContainer:
	var pill_sb := StyleBoxFlat.new()
	pill_sb.bg_color = Color(0.11, 0.13, 0.18, 0.96)
	pill_sb.border_color = Color("#7A5C30")
	pill_sb.border_width_left = 1
	pill_sb.border_width_top = 1
	pill_sb.border_width_right = 1
	pill_sb.border_width_bottom = 2
	pill_sb.set_corner_radius_all(3)
	pill_sb.anti_aliasing = false
	pill_sb.content_margin_left = 5.0
	pill_sb.content_margin_right = 5.0
	pill_sb.content_margin_top = 2.0
	pill_sb.content_margin_bottom = 2.0

	var tile := PanelContainer.new()
	tile.custom_minimum_size = Vector2(102.0, 14.5)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_theme_stylebox_override("panel", pill_sb)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 3)
	tile.add_child(hb)

	var kl := Label.new()
	kl.text = label_txt
	kl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_pixel_lbl(kl, font, 5, Color("#D6C7AD"))
	hb.add_child(kl)

	var vl := Label.new()
	vl.text = "+%d" % delta_v
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_apply_pixel_lbl(vl, font, 6, Color("#56F094"))
	hb.add_child(vl)

	var tr := TextureRect.new()
	tr.name = "StatGainUpArrowIcon"
	tr.texture = up_tri_tex
	tr.custom_minimum_size = Vector2(7.0, 7.0)
	tr.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hb.add_child(tr)

	return tile


static func make_learned_move_banner_badge(text: String, font: Font) -> PanelContainer:
	## Bright, beveled amber-gold notification banner rendered cleanly inside the Evolution card.
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#5A380C")
	sb.border_color = Color("#FFD45C")
	sb.border_width_left = 1
	sb.border_width_top = 2
	sb.border_width_right = 1
	sb.border_width_bottom = 2
	sb.set_corner_radius_all(3)
	sb.anti_aliasing = false
	sb.content_margin_left = 6.0
	sb.content_margin_right = 7.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	sb.shadow_color = Color(0.98, 0.72, 0.16, 0.34)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(0.0, 1.0)

	var pill := PanelContainer.new()
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", sb)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 4)
	pill.add_child(hb)

	var ic := TextureRect.new()
	ic.texture = PaleodexNewEntryUI._make_gold_star_icon()
	ic.custom_minimum_size = Vector2(7.0, 7.0)
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hb.add_child(ic)

	var px_sz: int = 5
	if font != null and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 5).x > 304.0:
		px_sz = 4
	var lbl := Label.new()
	lbl.name = "LearnedMoveBannerText"
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_pixel_lbl(lbl, font, px_sz, Color("#FFF7D4"))
	hb.add_child(lbl)

	return pill


static func make_ceremony_badge(
	text: String,
	icon_tex: Texture2D,
	bg_col: Color,
	border_col: Color,
	text_col: Color,
	font: Font
) -> PanelContainer:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 2
	sb.set_corner_radius_all(3)
	sb.anti_aliasing = false
	sb.content_margin_left = 5.0
	sb.content_margin_right = 6.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0

	var pill := PanelContainer.new()
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", sb)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 4)
	pill.add_child(hb)

	if icon_tex != null:
		var ic := TextureRect.new()
		ic.texture = icon_tex
		ic.custom_minimum_size = Vector2(7.0, 7.0)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hb.add_child(ic)

	var lbl := Label.new()
	lbl.text = text
	_apply_pixel_lbl(lbl, font, 5, text_col)
	hb.add_child(lbl)

	return pill


static func _apply_pixel_lbl(lbl: Label, font: Font, px_size: int, col: Color) -> void:
	if font != null:
		lbl.add_theme_font_override("font", font)
	lbl.add_theme_font_size_override("font_size", px_size)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.03, 0.03, 0.05, 0.94))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)


func configure(plan: Dictionary, follower_node: Node = null, p_fast_mode: bool = false) -> void:
	_plan = plan.duplicate(true)
	_follower_node = follower_node
	fast_mode = p_fast_mode


func get_phase() -> String:
	return _phase


func is_cancelled() -> bool:
	return _phase == "cancelled"


func get_stat_gain_pill_count() -> int:
	return _stat_grid.get_child_count() if is_instance_valid(_stat_grid) else 0


func get_badge_count() -> int:
	return _badge_row.get_child_count() if is_instance_valid(_badge_row) else 0


func has_white_silhouette_shader() -> bool:
	return is_instance_valid(_sprite_rect) and _sprite_rect.material is ShaderMaterial


func request_cancel() -> bool:
	if _phase != "intro" and _phase != "morph":
		return false
	if not bool(_plan.get("can_cancel", true)):
		if is_instance_valid(_dialog_lbl):
			_dialog_lbl.text = "Evolution Stone resonance cannot be stopped!"
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.0, -3.0)
		return false
	_phase = "cancelled"
	_silhouette_flash = 0.0
	_morph_shows_new = false
	_cancel_hold_t = 0.0
	_set_silhouette_mix(0.0)
	if is_instance_valid(_sprite_rect) and _old_tex != null:
		_sprite_rect.texture = _old_tex
		_sprite_rect.scale = Vector2.ONE
		_sprite_rect.modulate = Color.WHITE
	if GameState != null:
		GameState.flush_deferred_evolution_move_banners(int(_plan.get("party_index", -1)), false)
	if is_instance_valid(_title_lbl):
		_title_lbl.text = "EVOLUTION CANCELLED"
		_title_lbl.add_theme_color_override("font_color", Color("#FFB85C"))
	if is_instance_valid(_dialog_lbl):
		_dialog_lbl.position = Vector2(28.0, 148.0)
		_dialog_lbl.text = "Huh? %s stopped evolving!" % str(_plan.get("old_name", "Partner"))
		_dialog_lbl.add_theme_color_override("font_color", Color("#FAF2DF"))
	if is_instance_valid(_hint_lbl):
		_hint_lbl.visible = false
	if is_instance_valid(_cancel_bar_bg):
		_cancel_bar_bg.visible = false
	if is_instance_valid(_stat_grid):
		_stat_grid.visible = false
	if is_instance_valid(_badge_row):
		_badge_row.visible = false
	if is_instance_valid(_continue_btn):
		_continue_btn.visible = true
		_continue_btn.grab_focus()
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.0, -2.0)
	evolution_cancelled.emit(str(_plan.get("from_species", "")))
	cutscene_completed.emit(false, { "ok": false, "cancelled": true })
	return true


func set_showcase_reveal_state() -> void:
	## Deterministic reveal pose for automated visual inspection captures.
	_showcase_morph_frozen = false
	if _phase != "reveal":
		_finish_reveal()
	_burst_alpha = 0.10
	_t = 1.65
	_spawn_burst_sparks(true)
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func set_showcase_morph_state(progress: float = 0.58) -> void:
	## Deterministic mid-morph pose showing pure-white glowing silhouette for inspection/QA.
	_showcase_morph_frozen = true
	_phase = "morph"
	_morph_progress = clampf(progress, 0.0, 1.0)
	_silhouette_flash = 0.95
	_set_silhouette_mix(1.0)
	if is_instance_valid(_sprite_rect):
		_sprite_rect.texture = _new_tex if _morph_progress > 0.5 else _old_tex
		_sprite_rect.modulate = Color.WHITE
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func close_cutscene() -> void:
	_unregister_ceremony_active()
	_restore_bgm()
	_restore_overworld_huds()
	closed.emit()
	queue_free()


func _unregister_ceremony_active() -> void:
	if _ceremony_registered:
		_ceremony_registered = false
		if GameState != null:
			GameState.set_evolution_ceremony_active(false)


func _ready() -> void:
	layer = 96
	process_mode = Node.PROCESS_MODE_ALWAYS
	MesozoicUIStyle.push_modal_overlay(self)
	if GameState != null and not _ceremony_registered:
		_ceremony_registered = true
		GameState.set_evolution_ceremony_active(true)
	if pixel_font == null:
		pixel_font = BattleHUD.get_display_font()
	_suppress_overworld_huds()
	_load_textures()
	_init_particles()
	_build_ui()
	_begin_intro()


func _exit_tree() -> void:
	_unregister_ceremony_active()
	_restore_bgm()
	_restore_overworld_huds()


func _suppress_overworld_huds() -> void:
	_hidden_hud_layers.clear()
	var tree := get_tree()
	if tree == null or tree.root == null:
		return
	for node in _find_canvas_layers_recursive(tree.root):
		if node == self or not is_instance_valid(node) or not node.visible:
			continue
		if node.layer >= layer:
			continue
		var nm := node.name.to_lower()
		var is_hud := (
			nm.contains("overworldhud")
			or nm.contains("interiorhud")
			or nm.contains("zonehud")
			or nm.contains("controlhint")
			or nm.contains("controlbar")
			or nm.contains("minimap")
		)
		if is_hud:
			node.visible = false
			_hidden_hud_layers.append(node)


func _restore_overworld_huds() -> void:
	for hud_layer in _hidden_hud_layers:
		if is_instance_valid(hud_layer):
			hud_layer.visible = true
	_hidden_hud_layers.clear()


func _find_canvas_layers_recursive(root: Node) -> Array[CanvasLayer]:
	var found: Array[CanvasLayer] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is CanvasLayer:
			found.append(cur as CanvasLayer)
		for ch in cur.get_children():
			stack.append(ch)
	return found


func _restore_bgm() -> void:
	if AudioManager != null and not _prev_bgm_track_id.is_empty():
		var restore_id := _prev_bgm_track_id
		_prev_bgm_track_id = ""
		if AudioManager.current_track_id != restore_id:
			AudioManager.play_bgm(restore_id, 0.50, true)


static func resolve_species_evo_texture(sp_id: String, is_sh: bool) -> Texture2D:
	var key := sp_id.strip_edges().to_lower()
	if is_sh:
		var ded := ShinyVisuals.load_dedicated_shiny_texture(key)
		if ded != null:
			return ded
	var base_tex := FusionSpriteBuilder._resolve_base_texture(key)
	if base_tex == null:
		base_tex = BW2SpriteAtlas.get_species_texture(key)
	if is_sh and base_tex != null:
		var img := base_tex.get_image()
		if img != null and not img.is_empty():
			if img.is_compressed():
				img.decompress()
			img.convert(Image.FORMAT_RGBA8)
			return ImageTexture.create_from_image(ShinyVisuals.apply_palette_to_image(img, key))
	return base_tex


func _load_textures() -> void:
	var is_sh := bool(_plan.get("is_shiny", false))
	if bool(_plan.get("is_fused", false)):
		var old_v := FusionSpriteBuilder.build_fusion_visual(str(_plan.get("old_head", "kindlony")), str(_plan.get("old_body", "finnyx")), is_sh)
		var new_v := FusionSpriteBuilder.build_fusion_visual(str(_plan.get("new_head", "pyrodon")), str(_plan.get("new_body", "finnyx")), is_sh)
		_old_tex = old_v.get("texture") as Texture2D
		_new_tex = new_v.get("texture") as Texture2D
		if is_sh:
			var old_key := "%s_%s" % [str(_plan.get("old_head", "")), str(_plan.get("old_body", ""))]
			var new_key := "%s_%s" % [str(_plan.get("new_head", "")), str(_plan.get("new_body", ""))]
			for pair in [[_old_tex, old_key, true], [_new_tex, new_key, false]]:
				var t: Texture2D = pair[0] as Texture2D
				if t != null:
					var ti := t.get_image()
					if ti != null and not ti.is_empty():
						if ti.is_compressed():
							ti.decompress()
						ti.convert(Image.FORMAT_RGBA8)
						var sh_t := ImageTexture.create_from_image(ShinyVisuals.apply_palette_to_image(ti, str(pair[1])))
						if bool(pair[2]):
							_old_tex = sh_t
						else:
							_new_tex = sh_t
	else:
		_old_tex = resolve_species_evo_texture(str(_plan.get("from_species", "kindlony")), is_sh)
		_new_tex = resolve_species_evo_texture(str(_plan.get("to_species", "pyrodon")), is_sh)


func _init_particles() -> void:
	_vortex_sparks.clear()
	for i in range(28):
		_vortex_sparks.append({
			"angle": float(i) * TAU / 28.0,
			"dist": 20.0 + float((i * 17) % 44),
			"speed": 0.65 + float(i % 5) * 0.24,
			"rise": float((i * 23) % 72),
			"size": 1.0 + float(i % 2) * 1.0,
			"gold": (i % 3) != 0,
		})
	_burst_sparks.clear()


func _spawn_burst_sparks(preset_midflight: bool = false) -> void:
	_burst_sparks.clear()
	for i in range(28):
		var ang := float(i) * TAU / 28.0 + float(i % 3) * 0.08
		var spd := 34.0 + float((i * 19) % 52)
		var life := 0.85 + float(i % 4) * 0.22
		var age := 0.28 + float(i % 5) * 0.06 if preset_midflight else 0.0
		_burst_sparks.append({
			"pos": AURA_CENTER + Vector2(cos(ang) * spd * age, sin(ang) * spd * 0.56 * age - age * 14.0),
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd * 0.58 - 18.0),
			"age": age,
			"life": life,
			"size": 2.0 if (i % 3 == 0) else 1.5,
			"bright": (i % 2 == 0),
		})


func _set_silhouette_mix(mix_val: float) -> void:
	if _silhouette_mat != null:
		_silhouette_mat.set_shader_parameter("white_mix", clampf(mix_val, 0.0, 1.0))


func _build_ui() -> void:
	var root := Control.new()
	root.name = "EvolutionCutsceneRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	_canvas = _EvolutionVortexCanvas.new()
	_canvas.name = "EvolutionCeremonyFrame"
	_canvas.owner_cut = self
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_canvas)

	# Carved-Basalt & Bronze Header Plaque straddling top frame border (y = 28..45)
	_hdr_plaque = PanelContainer.new()
	_hdr_plaque.name = "EvolutionHeaderPlaque"
	_hdr_plaque.position = Vector2(88.0, 29.0)
	_hdr_plaque.size = Vector2(208.0, 17.0)
	_hdr_plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hsb := StyleBoxFlat.new()
	hsb.bg_color = Color("#1B191C")
	hsb.border_color = Color("#D9A03C")
	hsb.border_width_left = 2
	hsb.border_width_top = 2
	hsb.border_width_right = 2
	hsb.border_width_bottom = 2
	hsb.set_corner_radius_all(3)
	hsb.anti_aliasing = false
	hsb.content_margin_left = 8.0
	hsb.content_margin_right = 8.0
	hsb.content_margin_top = 2.0
	hsb.content_margin_bottom = 2.0
	hsb.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	hsb.shadow_size = 2
	hsb.shadow_offset = Vector2(0.0, 2.0)
	_hdr_plaque.add_theme_stylebox_override("panel", hsb)
	root.add_child(_hdr_plaque)

	var star_icon := PaleodexNewEntryUI._make_gold_star_icon()
	var hdr_hb := HBoxContainer.new()
	hdr_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr_hb.add_theme_constant_override("separation", 5)
	_hdr_plaque.add_child(hdr_hb)

	var sl := TextureRect.new()
	sl.texture = star_icon
	sl.custom_minimum_size = Vector2(7.0, 7.0)
	sl.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	sl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr_hb.add_child(sl)

	_title_lbl = Label.new()
	_title_lbl.text = "AMBER EVOLUTION CEREMONY"
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_pixel_lbl(_title_lbl, pixel_font, 7, Color("#FFE88A"))
	hdr_hb.add_child(_title_lbl)

	var sr := TextureRect.new()
	sr.texture = star_icon
	sr.custom_minimum_size = Vector2(7.0, 7.0)
	sr.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	sr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr_hb.add_child(sr)

	# Centered creature sprite atop carved stone pedestal with White Silhouette Shader
	_silhouette_mat = create_silhouette_shader_material()
	_sprite_rect = TextureRect.new()
	_sprite_rect.name = "EvolvingCreatureSprite"
	_sprite_rect.position = Vector2(162.0, SPRITE_BASE_Y)
	_sprite_rect.size = Vector2(60.0, 60.0)
	_sprite_rect.pivot_offset = Vector2(30.0, 32.0)
	_sprite_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sprite_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_sprite_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite_rect.material = _silhouette_mat
	_sprite_rect.texture = _old_tex
	root.add_child(_sprite_rect)

	# Lower Carved-Basalt Dialogue / Ceremony Headline (y = 129..143)
	_dialog_lbl = Label.new()
	_dialog_lbl.name = "EvolutionHeadlineLabel"
	_dialog_lbl.text = "What? %s is evolving!" % str(_plan.get("old_name", "Partner"))
	_dialog_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dialog_lbl.position = Vector2(26.0, 144.0)
	_dialog_lbl.size = Vector2(332.0, 16.0)
	_apply_pixel_lbl(_dialog_lbl, pixel_font, 7, Color("#FAF4E6"))
	root.add_child(_dialog_lbl)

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

	_summary_lbl = Label.new()
	_summary_lbl.visible = false
	root.add_child(_summary_lbl)

	# Morph Cancel Hint & Hold-Progress Bar
	_hint_lbl = Label.new()
	_hint_lbl.name = "EvolutionCancelHintLabel"
	_hint_lbl.text = "[HOLD ESC / B] TO CANCEL EVOLUTION" if bool(_plan.get("can_cancel", true)) else "STONE EVOLUTION — CANNOT CANCEL"
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_lbl.position = Vector2(32.0, 170.0)
	_hint_lbl.size = Vector2(320.0, 12.0)
	_apply_pixel_lbl(_hint_lbl, pixel_font, 6, Color("#CEBE9C"))
	root.add_child(_hint_lbl)

	_cancel_bar_bg = PanelContainer.new()
	_cancel_bar_bg.name = "CancelHoldProgressBar"
	_cancel_bar_bg.position = Vector2(128.0, 185.0)
	_cancel_bar_bg.size = Vector2(128.0, 6.0)
	_cancel_bar_bg.visible = bool(_plan.get("can_cancel", true))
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

	# Beveled Hammered-Gold Continue Button straddling bottom frame border (y = 211..232)
	_continue_btn = PaleodexNewEntryUI.make_beveled_amber_button(
		"CONTINUE [E / ENTER]",
		pixel_font,
		PaleodexNewEntryUI._make_play_triangle_icon()
	)
	_continue_btn.name = "ContinueEvolutionButton"
	_continue_btn.position = Vector2(120.0, 211.0)
	_continue_btn.size = Vector2(144.0, 21.0)
	_continue_btn.visible = false
	_continue_btn.pressed.connect(close_cutscene)
	root.add_child(_continue_btn)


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
	var up_tri_tex := EvolutionPopup._make_green_up_arrow_icon()
	var parts: Array[String] = []
	for sp in specs:
		var k: String = str(sp[0])
		var ltxt: String = str(sp[1])
		var dv: int = int(gains.get(k, 0))
		if dv <= 0:
			continue
		parts.append("%s +%d" % [ltxt, dv])
		var tile := make_stat_gain_tile(ltxt, dv, pixel_font, up_tri_tex)
		tile.name = "StatGainPill_%s" % k
		_stat_grid.add_child(tile)
	_summary_lbl.text = "  ".join(parts)
	_stat_grid.visible = not parts.is_empty()


func _populate_reward_badges(new_moves: Array, final_species: String, learned_banners: Array = [], evolved_display_name: String = "") -> void:
	if not is_instance_valid(_badge_row):
		return
	for ch in _badge_row.get_children():
		ch.queue_free()

	var banner_msg := ""
	if not learned_banners.is_empty():
		banner_msg = str(learned_banners[0]).strip_edges()
	else:
		var move_name := ""
		if not new_moves.is_empty():
			move_name = _format_move_name(str(new_moves[0]))
		else:
			var sig_id := str(EvolutionManager.EVOLUTION_SIGNATURE_MOVES.get(final_species.to_lower(), ""))
			if not sig_id.is_empty():
				move_name = _format_move_name(sig_id)
		if not move_name.is_empty():
			var disp := evolved_display_name if not evolved_display_name.is_empty() else final_species.capitalize()
			banner_msg = "%s learned %s! Swap it in anytime from the Summary screen." % [disp, move_name]

	if not banner_msg.is_empty():
		var move_badge := make_learned_move_banner_badge(banner_msg, pixel_font)
		move_badge.name = "NewMoveLearnedBadge"
		_badge_row.add_child(move_badge)

	var dex_badge := make_ceremony_badge(
		"PALEODEX UPDATED",
		make_paleodex_badge_icon(),
		Color("#13232C"),
		Color("#54C4D8"),
		Color("#B8F2FF"),
		pixel_font
	)
	var dex_sb := dex_badge.get_theme_stylebox("panel") as StyleBoxFlat
	if dex_sb != null:
		dex_sb.content_margin_top = 1.0
		dex_sb.content_margin_bottom = 1.0
	dex_badge.name = "PaleodexUpdatedBadge"
	_badge_row.add_child(dex_badge)
	_badge_row.visible = true


static func _format_move_name(move_id: String) -> String:
	var key := move_id.strip_edges().to_lower()
	if key.is_empty():
		return ""
	if GameState != null and GameState.has_method("get_move_data"):
		var md: Dictionary = GameState.get_move_data(key)
		if not md.is_empty() and md.has("name"):
			return str(md["name"])
	return key.replace("_", " ").capitalize()


func _begin_intro() -> void:
	_phase = "intro"
	_phase_t = 0.0
	_morph_progress = 0.0
	_cancel_hold_t = 0.0
	if AudioManager != null:
		_prev_bgm_track_id = AudioManager.current_track_id
		if not fast_mode:
			AudioManager.play_bgm("bgm_evolution", 0.35, false)
			AudioManager.play_cry(str(_plan.get("from_species", "kindlony")), 1.0)
		AudioManager.play_sfx("ui_confirm", 0.0, -3.0)
	if fast_mode:
		_phase = "morph"
		_phase_t = 0.0


func _process(delta: float) -> void:
	_t += delta
	_phase_t += delta
	if _burst_alpha > 0.0:
		_burst_alpha = maxf(0.0, _burst_alpha - delta * 1.45)

	for sp in _burst_sparks:
		sp["age"] = float(sp["age"]) + delta
		var vel: Vector2 = sp["vel"]
		sp["pos"] = (sp["pos"] as Vector2) + vel * delta
		sp["vel"] = vel * maxf(0.0, 1.0 - delta * 1.4) + Vector2(0.0, -10.0) * delta

	# Hold-to-cancel handling during intro / morph
	if (_phase == "intro" or _phase == "morph") and bool(_plan.get("can_cancel", true)):
		var holding_cancel: bool = (
			Input.is_key_pressed(KEY_ESCAPE)
			or Input.is_key_pressed(KEY_B)
			or Input.is_action_pressed("ui_cancel")
			or Input.is_joy_button_pressed(0, JOY_BUTTON_B)
		)
		if holding_cancel:
			_cancel_hold_t += delta
			if _cancel_hold_t >= HOLD_CANCEL_DURATION:
				request_cancel()
				return
		else:
			_cancel_hold_t = maxf(0.0, _cancel_hold_t - delta * 2.4)
		if is_instance_valid(_cancel_bar_fill):
			_cancel_bar_fill.size.x = clampf(_cancel_hold_t / HOLD_CANCEL_DURATION, 0.0, 1.0) * 126.0

	match _phase:
		"intro":
			var intro_dur: float = 0.001 if fast_mode else 1.05
			var intro_p: float = clampf(_phase_t / intro_dur, 0.0, 1.0)
			_set_silhouette_mix(intro_p * 0.35)
			if _phase_t >= intro_dur:
				_phase = "morph"
				_phase_t = 0.0
		"morph":
			if _showcase_morph_frozen:
				_set_silhouette_mix(1.0)
				if is_instance_valid(_canvas):
					_canvas.queue_redraw()
				return
			var morph_dur: float = 0.001 if fast_mode else 2.50
			_morph_progress = clampf(_phase_t / morph_dur, 0.0, 1.0)
			var freq: float = lerpf(3.8, 23.0, _morph_progress * _morph_progress)
			var wave: float = sin(_phase_t * freq * PI)
			var show_new: bool = wave > 0.0
			if show_new != _morph_shows_new:
				_morph_shows_new = show_new
				if AudioManager != null and not fast_mode:
					AudioManager.play_sfx("ui_cursor", 0.04 + _morph_progress * 0.28, -3.5)
			_silhouette_flash = 0.65 + 0.35 * absf(wave)
			_set_silhouette_mix(lerpf(0.75, 1.0, _morph_progress))
			if is_instance_valid(_sprite_rect):
				_sprite_rect.texture = _new_tex if _morph_shows_new else _old_tex
				var squash: float = 0.12 * sin(_phase_t * freq * PI)
				_sprite_rect.scale = Vector2(1.0 + squash, 1.0 - squash * 0.75)
				_sprite_rect.modulate = Color(1.0, 0.98, 0.90)
			if _phase_t >= morph_dur:
				_finish_reveal()
		"reveal":
			if is_instance_valid(_sprite_rect):
				_sprite_rect.position.y = SPRITE_BASE_Y + sin(_t * 3.0) * 1.4

	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func _finish_reveal() -> void:
	if _phase == "reveal" or _phase == "cancelled":
		return
	_phase = "reveal"
	_phase_t = 0.0
	_morph_progress = 1.0
	_silhouette_flash = 0.0
	_burst_alpha = 1.0
	_spawn_burst_sparks(false)
	_commit_result = EvolutionManager.commit_evolution(_plan, _follower_node, false)
	_set_silhouette_mix(0.0)
	if is_instance_valid(_sprite_rect):
		_sprite_rect.texture = _new_tex
		_sprite_rect.modulate = Color.WHITE
		_sprite_rect.scale = Vector2(1.16, 1.16)
		if is_inside_tree():
			var settle := create_tween()
			settle.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			settle.tween_property(_sprite_rect, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var old_n := str(_plan.get("old_name", "Partner"))
	var new_n := str(_commit_result.get("display_name", _plan.get("new_name", "Evolved")))
	var final_sp := str(_commit_result.get("final_species", _plan.get("to_species", "pyrodon")))
	var gains: Dictionary = _commit_result.get("stat_gains", {}) as Dictionary
	var new_moves: Array = _commit_result.get("new_moves", []) as Array
	var learned_banners: Array = _commit_result.get("learned_move_banners", []) as Array

	if is_instance_valid(_title_lbl):
		_title_lbl.text = "EVOLUTION COMPLETE!"
		_title_lbl.add_theme_color_override("font_color", Color("#FFE88A"))
	if is_instance_valid(_dialog_lbl):
		var headline := "Congratulations! %s evolved into %s!" % [old_n, new_n]
		_dialog_lbl.position = Vector2(26.0, 122.0)
		_dialog_lbl.size = Vector2(332.0, 13.0)
		_dialog_lbl.text = headline
		_apply_pixel_lbl(_dialog_lbl, pixel_font, 6 if headline.length() > 44 else 7, Color("#FFE88E"))
	_populate_stat_gain_grid(gains)
	_populate_reward_badges(new_moves, final_sp, learned_banners, new_n)
	if is_instance_valid(_hint_lbl):
		_hint_lbl.visible = false
	if is_instance_valid(_cancel_bar_bg):
		_cancel_bar_bg.visible = false
	if is_instance_valid(_continue_btn):
		_continue_btn.visible = true
		_continue_btn.grab_focus()
	if AudioManager != null:
		AudioManager.duck_bgm_for_fanfare(-10.0, 1.8)
		AudioManager.play_jingle("evolution_complete")
		AudioManager.play_cry(final_sp)
	cutscene_completed.emit(true, _commit_result)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode in [KEY_B, KEY_ESCAPE]):
		get_viewport().set_input_as_handled()
		if _phase == "intro" or _phase == "morph":
			if not bool(_plan.get("can_cancel", true)):
				request_cancel()
			elif DisplayServer.get_name() == "headless" or fast_mode:
				request_cancel()
		else:
			close_cutscene()
	elif event.is_action_pressed("ui_accept") or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode in [KEY_E, KEY_ENTER, KEY_SPACE]):
		if _phase == "reveal" or _phase == "cancelled":
			get_viewport().set_input_as_handled()
			close_cutscene()


class _EvolutionVortexCanvas extends Control:
	var owner_cut: EvolutionCutscene = null

	func _draw() -> void:
		if owner_cut == null:
			return
		var t: float = owner_cut._t
		var phase: String = owner_cut._phase
		var mp: float = owner_cut._morph_progress
		var r: Rect2 = EvolutionCutscene.FRAME_RECT
		var lc: Rect2 = EvolutionCutscene.LOWER_CARD_RECT
		var aura_c: Vector2 = EvolutionCutscene.AURA_CENTER
		var ped_c: Vector2 = EvolutionCutscene.PEDESTAL_CENTER

		# 1. Atmospheric volcanic-obsidian radial stage backdrop (no flat empty void)
		draw_rect(Rect2(Vector2.ZERO, size), Color("#08090F"))
		draw_circle(Vector2(192.0, 118.0), 156.0, Color(0.92, 0.56, 0.16, 0.055))
		draw_circle(Vector2(192.0, 96.0), 96.0, Color(1.0, 0.74, 0.24, 0.065))

		# Drifting ambient background embers outside the ceremony frame
		for bi in range(18):
			var seed_f := float(bi) * 17.41
			var bx := fmod(seed_f * 27.0 + sin(t * 0.7 + seed_f) * 9.0 + size.x, size.x)
			var by := fmod(size.y - fmod(t * (12.0 + float(bi % 4) * 5.0) + seed_f * 9.0, size.y), size.y)
			var ba := 0.22 + 0.34 * (0.5 + 0.5 * sin(t * 3.1 + seed_f))
			draw_rect(Rect2(Vector2(bx, by), Vector2(1.5, 1.5)), Color(1.0, 0.80, 0.36, ba))

		# 2. Drop shadow + Carved-Basalt Ceremony Frame
		draw_rect(Rect2(r.position + Vector2(3.0, 4.0), r.size), Color(0.0, 0.0, 0.0, 0.65))
		draw_rect(r, Color("#15141A"))
		# Upper evolution chamber recessed obsidian gradient band
		var stage_r := Rect2(r.position + Vector2(5.0, 5.0), Vector2(r.size.x - 10.0, 79.0))
		draw_rect(stage_r, Color("#0F121D"))
		draw_rect(Rect2(stage_r.position, Vector2(stage_r.size.x, 30.0)), Color(0.05, 0.07, 0.12, 0.55))

		# Subtle carved ammonite stone corner medallions in upper chamber
		for cx_off in [38.0, 346.0]:
			var mc := Vector2(cx_off, 68.0)
			draw_arc(mc, 11.0, 0.0, TAU, 20, Color(0.76, 0.56, 0.25, 0.16), 1.0)
			draw_arc(mc, 6.5, 0.4, TAU - 0.6, 16, Color(0.76, 0.56, 0.25, 0.14), 1.0)

		# 3. Swirling Energy Vortex Rings (tighten during morph, expand radiantly on reveal)
		var pulse := 0.85 + 0.15 * sin(t * 3.8)
		var ring_col := Color("#FFD65E") if phase == "reveal" else Color("#FFBA42")
		var tight := lerpf(1.0, 0.56, mp) if phase == "morph" else 1.0
		var glow_a := 0.16 if phase == "morph" else 0.10
		draw_circle(aura_c, 50.0 * tight, Color(ring_col.r, ring_col.g, ring_col.b, glow_a))
		draw_circle(aura_c, 30.0 * tight, Color(1.0, 0.92, 0.62, glow_a * 1.15))

		for ri in range(3):
			var base_rad := (25.0 + float(ri) * 11.5) * tight
			var wobble := sin(t * (3.0 + float(ri) * 0.7) + float(ri)) * 1.4
			var a_start := t * (1.8 if ri % 2 == 0 else -1.5)
			draw_arc(aura_c, base_rad + wobble, a_start, a_start + TAU * 0.82, 32, Color(ring_col.r, ring_col.g, ring_col.b, (0.44 - float(ri) * 0.10) * pulse), 1.4 if ri == 0 else 1.0)

		# Rising amber-gold vortex embers inside upper stage
		for st in owner_cut._vortex_sparks:
			var a: float = float(st["angle"]) + t * float(st["speed"]) * (2.2 if phase == "morph" else 0.85)
			var d: float = float(st["dist"]) * tight
			var rise_y: float = fmod(float(st["rise"]) + t * 18.0, 62.0)
			var px: float = aura_c.x + cos(a) * d
			var py: float = (ped_c.y - 4.0) - rise_y
			var p := Vector2(px, py)
			if stage_r.has_point(p):
				var sz := float(st["size"])
				var col := Color(1.0, 0.90, 0.52, 0.82) if bool(st["gold"]) else Color(1.0, 0.66, 0.28, 0.72)
				draw_rect(Rect2(p - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), col)

		# 4. Sculpted 3-Tier Carved-Basalt Stone Pedestal + Glowing Amber Rune Rim
		_draw_ell(ped_c + Vector2(0.0, 3.0), 42.0, 8.5, Color(0.02, 0.02, 0.04, 0.62), true)
		_draw_ell(ped_c + Vector2(0.0, 1.5), 39.0, 7.6, Color("#242022"), true)
		_draw_ell(ped_c + Vector2(0.0, 1.5), 39.0, 7.6, Color("#6A512A"), false)
		_draw_ell(ped_c, 32.0, 6.2, Color("#332D2E"), true)
		_draw_ell(ped_c, 32.0, 6.2, Color("#C6903A"), false)
		_draw_ell(ped_c - Vector2(0.0, 1.2), 23.0, 4.4, Color("#443B38"), true)
		_draw_ell(ped_c - Vector2(0.0, 1.2), 23.0, 4.4, Color(1.0, 0.86, 0.44, 0.88 * pulse), false)
		# Soft pedestal upward light shaft
		var cone := PackedVector2Array([
			ped_c + Vector2(-22.0, -2.0),
			ped_c + Vector2(22.0, -2.0),
			ped_c + Vector2(34.0, -64.0),
			ped_c + Vector2(-34.0, -64.0),
		])
		draw_colored_polygon(cone, Color(1.0, 0.84, 0.38, (0.12 if phase == "morph" else 0.065) * pulse))

		# Shattered amber burst sparks on Reveal climax
		for bsp in owner_cut._burst_sparks:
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
				if bool(bsp["bright"]):
					draw_line(bp + Vector2(-2.5, 0.0), bp + Vector2(2.5, 0.0), Color(1.0, 0.96, 0.78, alpha * 0.75), 1.0)
					draw_line(bp + Vector2(0.0, -2.5), bp + Vector2(0.0, 2.5), Color(1.0, 0.96, 0.78, alpha * 0.75), 1.0)

		# 5. Recessed Carved-Basalt Lower Ceremony Dialogue & Stat Box (y = 125..207)
		draw_rect(lc, Color("#181A22"))
		draw_rect(Rect2(lc.position, Vector2(lc.size.x, 1.0)), Color(1.0, 0.88, 0.56, 0.22))
		draw_rect(lc, Color("#9C7332"), false, 1.5)
		draw_rect(Rect2(lc.position + Vector2(2.0, 2.0), lc.size - Vector2(4.0, 4.0)), Color(0.28, 0.24, 0.20, 0.75), false, 1.0)

		# 6. Hammered-Bronze & Carved-Basalt Outer Beveled Frame + Corner Rivets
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

		# Full-screen warm white-gold Climax Flash
		if owner_cut._burst_alpha > 0.02:
			draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.96, 0.82, clampf(owner_cut._burst_alpha * 0.72, 0.0, 0.88)))

	func _draw_ell(center: Vector2, rx: float, ry: float, col: Color, filled: bool) -> void:
		var pts := PackedVector2Array()
		var cnt := 28 if filled else 29
		for i in range(cnt):
			var a := float(i) * TAU / 28.0
			pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		if filled:
			draw_colored_polygon(pts, col)
		else:
			draw_polyline(pts, col, 1.1)

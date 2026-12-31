class_name BattleTransitionOverlay
extends CanvasLayer

## Snappy (~0.65s) Pokémon-style Encounter Transitions (res://ui/battle_transition_overlay.gd).
##  - "wild":    Radial amber flash + crisp horizontal shutter wipe.
##  - "trainer": Dramatic diagonal slash + quick VS Portrait Banner (pixel portrait, title, name).
##  - "boss":    Golden-crimson vignette pulse + dramatic Warden Trial / Legendary title card.

signal transition_midpoint
signal transition_finished

var _style: String = "wild" # "wild" | "trainer" | "boss"
var _title_text: String = ""
var _subtitle_text: String = ""
var _portrait_tex: Texture2D = null
var _accent_col: Color = Color(0.98, 0.74, 0.24)
var _progress: float = 0.0
var _canvas: _TransitionDrawCanvas = null


static func resolve_transition_style(battle_context: Dictionary) -> String:
	if (
		bool(battle_context.get("is_apex_trial", false))
		or bool(battle_context.get("is_legendary", false))
		or bool(battle_context.get("is_champion_battle", false))
		or bool(battle_context.get("is_epoch_councilor", false))
		or bool(battle_context.get("is_syndicate_boss", false))
	):
		return "boss"
	if str(battle_context.get("mode", "wild")).to_lower() == "trainer":
		return "trainer"
	return "wild"


func configure_from_context(battle_context: Dictionary) -> void:
	_style = resolve_transition_style(battle_context)
	var raw_t_name := str(battle_context.get("trainer_name", "")).strip_edges()
	var t_name := GameState.format_story_text(raw_t_name) if GameState != null else raw_t_name
	var t_id := str(battle_context.get("trainer_id", "")).strip_edges().to_lower()
	var r_low := GameState.get_rival_name().strip_edges().to_lower() if GameState != null else "vex"
	match _style:
		"boss":
			_accent_col = Color(1.0, 0.36, 0.22)
			if bool(battle_context.get("is_apex_trial", false)):
				_subtitle_text = "WARDEN TRIAL CHALLENGE"
				_title_text = t_name.to_upper() if not t_name.is_empty() else "WARDEN"
			elif bool(battle_context.get("is_legendary", false)):
				_subtitle_text = "LEGENDARY ENCOUNTER"
				_title_text = str(battle_context.get("species_id", "ANCIENT FOSSIL")).replace("_", " ").to_upper()
			else:
				_subtitle_text = "DECISIVE CLASH"
				_title_text = t_name.to_upper() if not t_name.is_empty() else "APEX CHALLENGER"
		"trainer":
			_accent_col = Color(0.98, 0.74, 0.24)
			if t_id.contains("vex") or t_id.contains("rival") or t_name.to_lower().contains("vex") or (not r_low.is_empty() and t_name.to_lower().contains(r_low)):
				_subtitle_text = "RIVAL CHALLENGE"
			elif t_id.contains("syndicate") or t_id.contains("vespera") or t_id.contains("korr") or t_id.contains("sera") or t_name.to_lower().contains("syndicate"):
				_subtitle_text = "PRESERVATION SOCIETY"
				_accent_col = Color(0.96, 0.38, 0.24)
			elif t_id.contains("talon") or t_name.to_lower().contains("talon"):
				_subtitle_text = "PRESERVATION SOCIETY"
				_accent_col = Color(0.96, 0.42, 0.22)
			else:
				_subtitle_text = "TRAINER BATTLE"
			_title_text = t_name.to_upper() if not t_name.is_empty() else "CHALLENGER"
		_:
			_accent_col = Color(1.0, 0.78, 0.26)
			_subtitle_text = "WILD ENCOUNTER"
			_title_text = str(battle_context.get("species_id", "WILD CREATURE")).replace("_", " ").to_upper()

	_portrait_tex = _resolve_opponent_portrait(battle_context)


func _resolve_opponent_portrait(ctx: Dictionary) -> Texture2D:
	var explicit_p := str(ctx.get("portrait_path", ctx.get("trainer_portrait", ""))).strip_edges()
	if not explicit_p.is_empty() and ResourceLoader.exists(explicit_p):
		var ex_tex := ResourceLoader.load(explicit_p) as Texture2D
		if ex_tex != null:
			return ex_tex

	var t_id := str(ctx.get("trainer_id", "")).strip_edges().to_lower()
	var t_name := str(ctx.get("trainer_name", "")).strip_edges().to_lower()
	var hay := (t_id + " " + t_name).strip_edges()
	var candidates: Array[String] = []

	# 1. Superboss Champions (96x96 HD-2D portraits)
	for sb_key in ["cynthia", "red", "ash", "steven", "blue", "lance"]:
		if t_id.contains(sb_key) or t_name.contains(sb_key):
			candidates.append("res://assets/portraits/superboss/%s_portrait.png" % sb_key)
	if t_id == "superboss_n" or t_id.ends_with("_n") or t_name == "n" or t_name.contains("harmonia"):
		candidates.append("res://assets/portraits/superboss/n_portrait.png")

	# 2. Core Story Characters, Rival, Society Command & Museum Champions (BW2 portraits)
	var bw2_map := {
		"taro": "taro_portrait.png",
		"vex": "vex_portrait.png",
		"vespera": "vespera_portrait.png",
		"korr": "korr_portrait.png",
		"sera": "sera_portrait.png",
		"alder": "alder_portrait.png",
		"volo": "volo_portrait.png",
		"aurelius": "aurelius_portrait.png",
		"valencius": "valencius_portrait.png",
		"cog": "master_cog_portrait.png",
	}
	for k in bw2_map.keys():
		if hay.contains(str(k)):
			candidates.append("res://assets/characters/bw2/portraits/%s" % str(bw2_map[k]))
	if GameState != null:
		var rlow := GameState.get_rival_name().strip_edges().to_lower()
		if t_id.contains("rival") or (not rlow.is_empty() and (t_name == rlow or t_name == ("rival " + rlow) or t_name == ("champion " + rlow))):
			candidates.append("res://assets/characters/bw2/portraits/vex_portrait.png")

	# 3. Wardens & Regional Specialists (assets/portraits/*.png)
	for p_key in ["flint", "marla", "juno", "bram", "aurora", "ezra", "hale", "lys", "mika", "odessa", "rook", "rowan", "tobi", "vesper", "wren"]:
		if hay.contains(p_key):
			candidates.append("res://assets/portraits/%s.png" % p_key)

	# 4. Society / Talon Grunts
	if hay.contains("syndicate") or hay.contains("talon") or hay.contains("grunt"):
		candidates.append("res://assets/portraits/talon_grunt.png")

	for p in candidates:
		if ResourceLoader.exists(p):
			var tex := ResourceLoader.load(p) as Texture2D
			if tex != null:
				return tex
	var sp_id := str(ctx.get("species_id", "")).strip_edges().to_lower()
	if not sp_id.is_empty():
		var sp_path := SpriteRegistry.get_battle_sprite_path(sp_id)
		if not sp_path.is_empty() and ResourceLoader.exists(sp_path):
			var stex := ResourceLoader.load(sp_path) as Texture2D
			if stex != null:
				return stex
		return BW2SpriteAtlas.get_species_texture(sp_id)
	return null


func _ready() -> void:
	layer = 105
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = _TransitionDrawCanvas.new()
	_canvas.owner_overlay = self
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_canvas)


func play_intro_wipe(duration_sec: float = 0.65) -> void:
	if AudioManager != null:
		AudioManager.play_combat_sfx("intensity_stinger", -1.5)
	var dur := maxf(0.10, duration_sec)
	var elapsed := 0.0
	var mid_emitted := false
	while elapsed < dur and is_inside_tree():
		var dt := maxf(0.012, get_process_delta_time())
		elapsed = minf(dur, elapsed + dt)
		_progress = clampf(elapsed / dur, 0.0, 1.0)
		if _progress >= 0.55 and not mid_emitted:
			mid_emitted = true
			transition_midpoint.emit()
		if is_instance_valid(_canvas):
			_canvas.queue_redraw()
		await get_tree().process_frame
	if not mid_emitted:
		transition_midpoint.emit()
	transition_finished.emit()


func get_transition_style() -> String:
	return _style


func get_title_text() -> String:
	return _title_text


class _TransitionDrawCanvas extends Control:
	var owner_overlay: BattleTransitionOverlay = null

	func _draw() -> void:
		if owner_overlay == null:
			return
		var ov := owner_overlay
		var u: float = ov._progress
		var w: float = size.x
		var h: float = size.y
		var f: Font = MesozoicUIStyle.get_pixel_font()
		var ft: Font = MesozoicUIStyle.get_title_font()
		if f == null:
			f = BattleHUD.get_display_font()
		if ft == null:
			ft = f

		match ov._style:
			"wild":
				# Radial amber flash (0.0..0.38) + crisp horizontal shutter wipe (0.30..1.0)
				if u < 0.42:
					var fl := sin(clampf(u / 0.42, 0.0, 1.0) * PI)
					draw_circle(size * 0.5, lerpf(24.0, w * 0.72, u / 0.42), Color(1.0, 0.80, 0.30, fl * 0.68))
				var wipe_u := clampf((u - 0.26) / 0.74, 0.0, 1.0)
				var stripes := 8
				var sh := h / float(stripes)
				for i in range(stripes):
					var dir_l := (i % 2 == 0)
					var bar_w := w * ease(wipe_u, 0.55)
					var x0 := 0.0 if dir_l else (w - bar_w)
					draw_rect(Rect2(x0, float(i) * sh, bar_w, sh + 1.0), Color(0.03, 0.04, 0.07, 0.98))
					if wipe_u > 0.05 and wipe_u < 0.96:
						var edge_x := bar_w if dir_l else x0
						draw_line(Vector2(edge_x, float(i) * sh), Vector2(edge_x, float(i + 1) * sh), Color(1.0, 0.78, 0.28, 0.85), 2.0)

			"trainer":
				# Dramatic diagonal slash + quick VS Portrait Banner
				var slash_u := clampf(u / 0.45, 0.0, 1.0)
				var dark_a := clampf(u * 1.45, 0.0, 0.94)
				draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.04, 0.08, dark_a))
				# Bold diagonal amber-gold slash across center
				var band_h := 62.0
				var cy := h * 0.5
				var slide_x := lerpf(-w, 0.0, ease(slash_u, 0.4))
				var poly := PackedVector2Array([
					Vector2(slide_x - 18.0, cy - band_h * 0.5 + 8.0),
					Vector2(slide_x + w + 18.0, cy - band_h * 0.5 - 8.0),
					Vector2(slide_x + w + 18.0, cy + band_h * 0.5 - 8.0),
					Vector2(slide_x - 18.0, cy + band_h * 0.5 + 8.0),
				])
				draw_colored_polygon(poly, Color(0.08, 0.10, 0.16, 0.96))
				draw_line(poly[0], poly[1], ov._accent_col, 2.0)
				draw_line(poly[3], poly[2], ov._accent_col, 2.0)

				# VS Badge + Framed Opponent Pixel Portrait + Title & Name
				if ov._portrait_tex != null:
					var p_frame := Rect2(slide_x + w - 94.0, cy - 31.0, 58.0, 58.0)
					draw_rect(p_frame, Color(0.06, 0.06, 0.09, 0.96))
					draw_rect(p_frame, ov._accent_col, false, 1.5)
					draw_texture_rect(ov._portrait_tex, p_frame.grow(-2.0), false, Color.WHITE)
				draw_string(ft, Vector2(slide_x + 25.0, cy + 5.0), "VS", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.02, 0.02, 0.04, 0.90))
				draw_string(ft, Vector2(slide_x + 24.0, cy + 4.0), "VS", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ov._accent_col)
				draw_string(f, Vector2(slide_x + 69.0, cy - 7.0), ov._subtitle_text, HORIZONTAL_ALIGNMENT_LEFT, 210.0, 7, Color(0.02, 0.02, 0.04, 0.90))
				draw_string(f, Vector2(slide_x + 68.0, cy - 8.0), ov._subtitle_text, HORIZONTAL_ALIGNMENT_LEFT, 210.0, 7, Color(0.88, 0.84, 0.72))
				draw_string(ft, Vector2(slide_x + 69.0, cy + 10.0), ov._title_text, HORIZONTAL_ALIGNMENT_LEFT, 215.0, 10, Color(0.02, 0.02, 0.04, 0.92))
				draw_string(ft, Vector2(slide_x + 68.0, cy + 9.0), ov._title_text, HORIZONTAL_ALIGNMENT_LEFT, 215.0, 10, Color(0.98, 0.96, 0.90))

			"boss":
				# Golden-crimson vignette pulse + dramatic Warden Trial / Champion / Legendary portrait card
				var pulse := 0.5 + 0.5 * sin(u * PI * 3.0)
				draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.02, 0.03, clampf(u * 1.4, 0.0, 0.96)))
				draw_rect(Rect2(Vector2(6.0, 6.0), size - Vector2(12.0, 12.0)), Color(1.0, 0.34, 0.18, 0.30 + pulse * 0.45), false, 3.0)
				draw_rect(Rect2(Vector2(10.0, 10.0), size - Vector2(20.0, 20.0)), Color(1.0, 0.78, 0.24, 0.45 + pulse * 0.40), false, 1.5)
				var card_y := h * 0.5
				draw_rect(Rect2(0.0, card_y - 32.0, w, 64.0), Color(0.08, 0.04, 0.06, 0.96))
				draw_line(Vector2(0.0, card_y - 32.0), Vector2(w, card_y - 32.0), Color(1.0, 0.76, 0.24, 0.92), 2.0)
				draw_line(Vector2(0.0, card_y + 32.0), Vector2(w, card_y + 32.0), Color(1.0, 0.36, 0.22, 0.92), 2.0)
				if ov._portrait_tex != null:
					var bp_frame := Rect2(w - 86.0, card_y - 28.0, 56.0, 56.0)
					draw_rect(bp_frame, Color(0.05, 0.03, 0.05, 0.96))
					draw_rect(bp_frame, Color(1.0, 0.78, 0.28, 0.96), false, 1.5)
					draw_texture_rect(ov._portrait_tex, bp_frame.grow(-2.0), false, Color.WHITE)
					draw_string(f, Vector2(25.0, card_y - 5.0), ov._subtitle_text, HORIZONTAL_ALIGNMENT_LEFT, w - 122.0, 7, Color(0.02, 0.01, 0.02, 0.92))
					draw_string(f, Vector2(24.0, card_y - 6.0), ov._subtitle_text, HORIZONTAL_ALIGNMENT_LEFT, w - 122.0, 7, Color(1.0, 0.78, 0.34))
					draw_string(ft, Vector2(25.0, card_y + 13.0), ov._title_text, HORIZONTAL_ALIGNMENT_LEFT, w - 122.0, 11, Color(0.02, 0.01, 0.02, 0.95))
					draw_string(ft, Vector2(24.0, card_y + 12.0), ov._title_text, HORIZONTAL_ALIGNMENT_LEFT, w - 122.0, 11, Color(1.0, 0.96, 0.90))
				else:
					draw_string(f, Vector2(0.0, card_y - 6.0), ov._subtitle_text, HORIZONTAL_ALIGNMENT_CENTER, w, 7, Color(1.0, 0.78, 0.34))
					draw_string(ft, Vector2(0.0, card_y + 13.0), ov._title_text, HORIZONTAL_ALIGNMENT_CENTER, w, 11, Color(1.0, 0.96, 0.90))

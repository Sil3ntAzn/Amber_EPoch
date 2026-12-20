class_name BattleTransitionOverlay
extends CanvasLayer

## Snappy (~0.65s) Pokémon-style Encounter Transitions (res://ui/battle_transition_overlay.gd).
##  - "wild":    Radial amber flash + crisp horizontal shutter wipe.
##  - "trainer": Dramatic diagonal slash + quick VS Portrait Banner (pixel portrait, title, name).
##  - "boss":    Golden-crimson vignette pulse + dramatic Apex Trial / Legendary title card.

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
	var t_name := str(battle_context.get("trainer_name", "")).strip_edges()
	var t_id := str(battle_context.get("trainer_id", "")).strip_edges().to_lower()
	match _style:
		"boss":
			_accent_col = Color(1.0, 0.36, 0.22)
			if bool(battle_context.get("is_apex_trial", false)):
				_subtitle_text = "APEX TRIAL CHALLENGE"
				_title_text = t_name.to_upper() if not t_name.is_empty() else "APEX WARDEN"
			elif bool(battle_context.get("is_legendary", false)):
				_subtitle_text = "LEGENDARY ENCOUNTER"
				_title_text = str(battle_context.get("species_id", "ANCIENT FOSSIL")).replace("_", " ").to_upper()
			else:
				_subtitle_text = "DECISIVE CLASH"
				_title_text = t_name.to_upper() if not t_name.is_empty() else "APEX CHALLENGER"
		"trainer":
			_accent_col = Color(0.98, 0.74, 0.24)
			if t_id.contains("vex") or t_name.to_lower().contains("vex"):
				_subtitle_text = "RIVAL CHALLENGE"
			elif t_id.contains("syndicate") or t_id.contains("talon") or t_name.to_lower().contains("syndicate") or t_name.to_lower().contains("talon"):
				_subtitle_text = "TEAM TALON"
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
	var t_id := str(ctx.get("trainer_id", "")).strip_edges().to_lower()
	var t_name := str(ctx.get("trainer_name", "")).strip_edges().to_lower()
	var candidates: Array[String] = []
	if t_id.contains("taro") or t_name.contains("taro"):
		candidates.append("res://assets/characters/bw2/portrait_warden_taro.png")
	elif t_id.contains("vex") or t_name.contains("vex"):
		candidates.append("res://assets/characters/bw2/portrait_rival_vex.png")
	elif t_id.contains("vespera") or t_name.contains("vespera"):
		candidates.append("res://assets/characters/bw2/portrait_director_vespera.png")
	elif t_id.contains("korr") or t_name.contains("korr"):
		candidates.append("res://assets/characters/bw2/portrait_admin_korr.png")
	elif t_id.contains("sera") or t_name.contains("sera"):
		candidates.append("res://assets/characters/bw2/portrait_admin_sera.png")
	for p in candidates:
		if ResourceLoader.exists(p):
			var tex := ResourceLoader.load(p) as Texture2D
			if tex != null:
				return tex
	var sp_id := str(ctx.get("species_id", "")).strip_edges().to_lower()
	if not sp_id.is_empty():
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
		var f: Font = BattleHUD.get_display_font()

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
				var band_h := 56.0
				var cy := h * 0.5
				var slide_x := lerpf(-w, 0.0, ease(slash_u, 0.4))
				var poly := PackedVector2Array([
					Vector2(slide_x - 18.0, cy - band_h * 0.5 + 8.0),
					Vector2(slide_x + w + 18.0, cy - band_h * 0.5 - 8.0),
					Vector2(slide_x + w + 18.0, cy + band_h * 0.5 - 8.0),
					Vector2(slide_x - 18.0, cy + band_h * 0.5 + 8.0),
				])
				draw_colored_polygon(poly, Color(0.08, 0.11, 0.18, 0.96))
				draw_line(poly[0], poly[1], ov._accent_col, 2.0)
				draw_line(poly[3], poly[2], ov._accent_col, 2.0)

				# VS Badge + Opponent Pixel Portrait + Title & Name
				if ov._portrait_tex != null:
					var p_dst := Rect2(slide_x + w - 92.0, cy - 30.0, 56.0, 56.0)
					draw_texture_rect(ov._portrait_tex, p_dst, false, Color.WHITE)
				draw_string(f, Vector2(slide_x + 28.0, cy - 4.0), "VS", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ov._accent_col)
				draw_string(f, Vector2(slide_x + 76.0, cy - 10.0), ov._subtitle_text, HORIZONTAL_ALIGNMENT_LEFT, 200.0, 7, Color(0.84, 0.88, 0.96))
				draw_string(f, Vector2(slide_x + 76.0, cy + 8.0), ov._title_text, HORIZONTAL_ALIGNMENT_LEFT, 210.0, 12, Color(0.98, 0.96, 0.90))

			"boss":
				# Golden-crimson vignette pulse + dramatic Apex Trial / Legendary title card
				var pulse := 0.5 + 0.5 * sin(u * PI * 3.0)
				draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.02, 0.03, clampf(u * 1.4, 0.0, 0.96)))
				draw_rect(Rect2(Vector2(6.0, 6.0), size - Vector2(12.0, 12.0)), Color(1.0, 0.34, 0.18, 0.30 + pulse * 0.45), false, 3.0)
				draw_rect(Rect2(Vector2(10.0, 10.0), size - Vector2(20.0, 20.0)), Color(1.0, 0.78, 0.24, 0.45 + pulse * 0.40), false, 1.5)
				var card_y := h * 0.5
				draw_rect(Rect2(0.0, card_y - 26.0, w, 52.0), Color(0.08, 0.04, 0.06, 0.95))
				draw_line(Vector2(0.0, card_y - 26.0), Vector2(w, card_y - 26.0), Color(1.0, 0.76, 0.24, 0.92), 2.0)
				draw_line(Vector2(0.0, card_y + 26.0), Vector2(w, card_y + 26.0), Color(1.0, 0.36, 0.22, 0.92), 2.0)
				draw_string(f, Vector2(0.0, card_y - 6.0), ov._subtitle_text, HORIZONTAL_ALIGNMENT_CENTER, w, 7, Color(1.0, 0.78, 0.34))
				draw_string(f, Vector2(0.0, card_y + 13.0), ov._title_text, HORIZONTAL_ALIGNMENT_CENTER, w, 13, Color(1.0, 0.96, 0.90))

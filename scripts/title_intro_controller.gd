class_name TitleIntroController
extends Control

## Pokémon Black 2 & White 2–style pixel-art Opening Cinematic -> Legendary Title Screen ->
## Professor von Valencius & Voltraptor Welcome -> Protagonist Select (Male/Female) ->
## Animated Starter Case Selection -> Transition into Fernhollow Camp (Overworld25D).

enum Phase { CINEMATIC, TITLE, PROF_INTRO, PROTAGONIST_PICK, STARTER_PICK }

const VIEW_W := 384.0
const VIEW_H := 240.0

const CINEMATIC_BEATS: Array[Dictionary] = [
	{
		"scene": "meteor",
		"duration": 3.8,
		"line1": "66 MILLION YEARS AGO...",
		"line2": "Across the skies of the late Cretaceous, a shadowed comet awoke.",
	},
	{
		"scene": "chicxulith",
		"duration": 4.0,
		"line1": "THE EXTINCTION TITAN: CHICXULITH",
		"line2": "Tore through the heavens in volcanic lightning and obsidian flame!",
	},
	{
		"scene": "aurevoir",
		"duration": 4.2,
		"line1": "AUREVOIR — THE FIRST ORACLE",
		"line2": "Shattered her heart into golden EPOCH AMBER to shield life from ruin.",
	},
	{
		"scene": "quetzalquaza",
		"duration": 4.4,
		"line1": "BENEATH THE WINGS OF QUETZALQUAZA",
		"line2": "Pangea Basin was sealed out of time — a living Mesozoic sanctuary.",
	},
]

const PROF_LINES: Array[String] = [
	"Welcome, young Scout! I am Professor von Valencius, Keeper of the Seven Strata.",
	"Beyond these mossy ruins lies Pangea Basin — where ancient fossils walk beside modern species!",
	"With Amber DNA Splicers, partners fuse their strengths and clash in real-time arena battles!",
	"First, tell me which Explorer represents you, then choose your Mesozoic partner!",
]

const STARTER_CHOICES: Array[Dictionary] = [
	{
		"id": "cycylo",
		"name": "CYCYLO",
		"type": "GRASS",
		"color": Color(0.28, 0.86, 0.42),
		"desc": "Armored fern triceratops",
	},
	{
		"id": "kindlony",
		"name": "KINDLONY",
		"type": "FIRE",
		"color": Color(0.98, 0.46, 0.22),
		"desc": "Blazing tail-flame raptor",
	},
	{
		"id": "finnyx",
		"name": "FINNYX",
		"type": "WATER",
		"color": Color(0.26, 0.72, 0.98),
		"desc": "Thermal-sail geyser swimmer",
	},
]

var phase: Phase = Phase.CINEMATIC
var timer: float = 0.0
var total_time: float = 0.0
var line_idx: int = 0
var fade_flash: float = 1.0
var selected_protagonist_idx: int = 0 # 0 = player_a, 1 = player_b
var selected_starter_idx: int = 1 # default Kindlony
var chosen_starter: String = "kindlony"

# Preloaded BW2 visual assets
var _tex_chicxulith: Texture2D
var _tex_aurevoir: Texture2D
var _tex_quetzalquaza: Texture2D
var _tex_prof_trainer: Texture2D
var _tex_prof_portrait: Texture2D
var _tex_player_a: Texture2D
var _tex_player_b: Texture2D
var _tex_lab: Texture2D
var _tex_pokecenter: Texture2D
var _tex_grass: Texture2D
var _tex_cliff: Texture2D
var _tex_voltraptor: Texture2D
var _starter_textures: Dictionary = {}
var _embers: Array[Dictionary] = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tex_chicxulith = BW2SpriteAtlas.load_tex("res://assets/sprites/chicxulith.png")
	_tex_aurevoir = BW2SpriteAtlas.load_tex("res://assets/sprites/aurevoir.png")
	_tex_quetzalquaza = BW2SpriteAtlas.load_tex("res://assets/sprites/quetzalquaza.png")
	_tex_prof_trainer = BW2SpriteAtlas.load_tex("res://assets/characters/main_characters/trainers/professor_von_valencius.png")
	_tex_prof_portrait = BW2SpriteAtlas.load_tex("res://assets/portraits/professor.png")
	_tex_player_a = BW2SpriteAtlas.load_tex("res://assets/characters/main_characters/trainers/player_a.png")
	_tex_player_b = BW2SpriteAtlas.load_tex("res://assets/characters/main_characters/trainers/player_b.png")
	_tex_lab = BW2SpriteAtlas.load_tex("res://assets/buildings/bw2_paleo_lab.png")
	_tex_pokecenter = BW2SpriteAtlas.load_tex("res://assets/buildings/bw2_pokecenter.png")
	_tex_grass = BW2SpriteAtlas.load_tex("res://assets/tiles/grass_bw2.png")
	_tex_cliff = BW2SpriteAtlas.load_tex("res://assets/tiles/cliff_rock_bw2.png")
	_tex_voltraptor = BW2SpriteAtlas.get_species_texture("voltraptor")

	for st in STARTER_CHOICES:
		var sid: String = str(st["id"])
		_starter_textures[sid] = BW2SpriteAtlas.get_species_texture(sid)

	for i in range(36):
		_embers.append({
			"x": randf_range(0.0, VIEW_W),
			"y": randf_range(0.0, VIEW_H),
			"vy": randf_range(12.0, 34.0),
			"vx": randf_range(-8.0, 8.0),
			"sz": randf_range(1.0, 2.6),
			"phase": randf_range(0.0, TAU),
		})


func _process(delta: float) -> void:
	timer += delta
	total_time += delta
	fade_flash = maxf(0.0, fade_flash - delta * 2.2)

	for e in _embers:
		e["y"] = float(e["y"]) - float(e["vy"]) * delta
		e["x"] = float(e["x"]) + sin(total_time * 1.8 + float(e["phase"])) * 8.0 * delta + float(e["vx"]) * delta
		if float(e["y"]) < -4.0:
			e["y"] = VIEW_H + 4.0
			e["x"] = randf_range(0.0, VIEW_W)

	if phase == Phase.CINEMATIC:
		var beat: Dictionary = CINEMATIC_BEATS[mini(line_idx, CINEMATIC_BEATS.size() - 1)]
		if timer >= float(beat["duration"]):
			timer = 0.0
			fade_flash = 0.85
			line_idx += 1
			if line_idx >= CINEMATIC_BEATS.size():
				phase = Phase.TITLE
				line_idx = 0
				fade_flash = 1.0
				BattleSFX.play_cue("confirm", self)

	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var k := (event as InputEventKey).keycode
		if phase == Phase.CINEMATIC and k == KEY_ESCAPE:
			phase = Phase.TITLE
			timer = 0.0
			fade_flash = 0.9
			return
		elif phase == Phase.PROTAGONIST_PICK:
			if k == KEY_LEFT or k == KEY_A or k == KEY_1:
				selected_protagonist_idx = 0
				BattleSFX.play_cue("confirm", self)
				return
			elif k == KEY_RIGHT or k == KEY_D or k == KEY_2:
				selected_protagonist_idx = 1
				BattleSFX.play_cue("confirm", self)
				return
		elif phase == Phase.STARTER_PICK:
			if k == KEY_1:
				_set_starter_idx(0)
				return
			elif k == KEY_2:
				_set_starter_idx(1)
				return
			elif k == KEY_3:
				_set_starter_idx(2)
				return
			elif k == KEY_LEFT or k == KEY_A:
				_set_starter_idx((selected_starter_idx + 2) % 3)
				return
			elif k == KEY_RIGHT or k == KEY_D:
				_set_starter_idx((selected_starter_idx + 1) % 3)
				return

	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = (event as InputEventMouseButton).position
		if phase == Phase.PROTAGONIST_PICK and pos.y >= 46.0 and pos.y <= 185.0:
			var clicked_idx := 0 if pos.x < VIEW_W * 0.5 else 1
			if clicked_idx == selected_protagonist_idx:
				_advance()
			else:
				selected_protagonist_idx = clicked_idx
				BattleSFX.play_cue("confirm", self)
			return
		elif phase == Phase.STARTER_PICK and pos.y >= 48.0 and pos.y <= 185.0:
			var card_idx := clampi(int(pos.x / (VIEW_W / 3.0)), 0, 2)
			if card_idx == selected_starter_idx:
				_advance()
			else:
				_set_starter_idx(card_idx)
			return
		_advance()
		return

	if event.is_action_pressed("ui_accept"):
		_advance()


func _set_starter_idx(idx: int) -> void:
	selected_starter_idx = clampi(idx, 0, STARTER_CHOICES.size() - 1)
	chosen_starter = str(STARTER_CHOICES[selected_starter_idx]["id"])
	BattleSFX.play_cue("confirm", self)


func _advance() -> void:
	match phase:
		Phase.CINEMATIC:
			timer = 0.0
			fade_flash = 0.75
			line_idx += 1
			if line_idx >= CINEMATIC_BEATS.size():
				phase = Phase.TITLE
				line_idx = 0
				fade_flash = 1.0
				BattleSFX.play_cue("confirm", self)
		Phase.TITLE:
			phase = Phase.PROF_INTRO
			line_idx = 0
			timer = 0.0
			fade_flash = 0.65
			BattleSFX.play_cue("confirm", self)
		Phase.PROF_INTRO:
			line_idx += 1
			timer = 0.0
			BattleSFX.play_cue("confirm", self)
			if line_idx >= PROF_LINES.size():
				phase = Phase.PROTAGONIST_PICK
				fade_flash = 0.55
		Phase.PROTAGONIST_PICK:
			var pid := "player_a" if selected_protagonist_idx == 0 else "player_b"
			GameState.flags["protagonist_id"] = pid
			phase = Phase.STARTER_PICK
			timer = 0.0
			fade_flash = 0.55
			BattleSFX.play_cue("confirm", self)
		Phase.STARTER_PICK:
			var pid := "player_a" if selected_protagonist_idx == 0 else "player_b"
			GameState.set_flag("protagonist_id", pid, false)
			chosen_starter = str(STARTER_CHOICES[selected_starter_idx]["id"])
			GameState.select_starter(chosen_starter, true)
			BattleSFX.play_cue("level_up", self)
			get_tree().change_scene_to_file("res://scenes/overworld.tscn")


func _draw() -> void:
	var font := ThemeDB.fallback_font
	match phase:
		Phase.CINEMATIC:
			_draw_cinematic(font)
		Phase.TITLE:
			_draw_title_screen(font)
		Phase.PROF_INTRO:
			_draw_prof_intro(font)
		Phase.PROTAGONIST_PICK:
			_draw_protagonist_pick(font)
		Phase.STARTER_PICK:
			_draw_starter_pick(font)

	# Crisp BW2 white/amber flash transition between scenes
	if fade_flash > 0.01:
		draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(1.0, 0.96, 0.84, fade_flash * 0.72))


func _draw_cover_texture(tex: Texture2D, rect: Rect2, zoom: float = 1.0, pan_offset: Vector2 = Vector2.ZERO, tint: Color = Color.WHITE) -> void:
	if tex == null:
		return
	var tw: float = maxf(1.0, float(tex.get_width()))
	var th: float = maxf(1.0, float(tex.get_height()))
	var scale_f: float = maxf(rect.size.x / tw, rect.size.y / th) * zoom
	var draw_size := Vector2(tw * scale_f, th * scale_f)
	var top_left := rect.position + (rect.size - draw_size) * 0.5 + pan_offset
	draw_texture_rect(tex, Rect2(top_left, draw_size), false, tint)


func _draw_embers(col: Color) -> void:
	for e in _embers:
		var pulse := 0.55 + 0.45 * sin(total_time * 4.0 + float(e["phase"]))
		var c := Color(col.r, col.g, col.b, col.a * pulse)
		draw_rect(Rect2(float(e["x"]), float(e["y"]), float(e["sz"]), float(e["sz"])), c)


func _draw_cinematic(font: Font) -> void:
	var beat: Dictionary = CINEMATIC_BEATS[mini(line_idx, CINEMATIC_BEATS.size() - 1)]
	var scene_id: String = str(beat["scene"])
	var progress: float = clampf(timer / maxf(0.1, float(beat["duration"])), 0.0, 1.0)
	var stage_rect := Rect2(0, 22, VIEW_W, 152)

	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.03, 0.03, 0.05))

	if scene_id == "meteor":
		# Layered HD-2D pixel-art Cretaceous twilight sky, twinkling starfield, volcanic ridge & blazing comet
		var sky_bands: Array[Color] = [
			Color("#08091A"), Color("#0D102A"), Color("#161538"),
			Color("#23183E"), Color("#341E42"), Color("#4B2840"),
			Color("#66343A"), Color("#844732"),
		]
		var band_h := stage_rect.size.y / float(sky_bands.size())
		for bi in range(sky_bands.size()):
			draw_rect(Rect2(0.0, stage_rect.position.y + float(bi) * band_h, VIEW_W, ceilf(band_h) + 1.0), sky_bands[bi])
		# Crisp twinkling pixel stars across upper night sky
		for si in range(42):
			var sx_f: float = fmod(float(si * 73 + 19), VIEW_W - 8.0) + 4.0
			var sy_f: float = stage_rect.position.y + 5.0 + fmod(float(si * 37 + 11), 84.0)
			var tw: float = 0.45 + 0.55 * sin(total_time * (2.6 + float(si % 5) * 0.7) + float(si))
			var star_c := Color(1.0, 0.96, 0.84, tw) if (si % 3 == 0) else Color(0.76, 0.88, 1.0, tw * 0.85)
			var s_sz := 2.0 if (si % 7 == 0) else 1.0
			draw_rect(Rect2(floorf(sx_f), floorf(sy_f), s_sz, s_sz), star_c)
		# Distant volcanic mountain silhouette horizon & warm crater glow
		var peak_pts := PackedVector2Array([
			Vector2(0, 174), Vector2(0, 146), Vector2(36, 134), Vector2(74, 144),
			Vector2(118, 122), Vector2(154, 138), Vector2(204, 114), Vector2(228, 114),
			Vector2(268, 136), Vector2(316, 126), Vector2(354, 140), Vector2(VIEW_W, 134), Vector2(VIEW_W, 174),
		])
		draw_colored_polygon(peak_pts, Color("#181122"))
		# Glowing lava caldera rim on distant central volcano
		var lava_p := 0.72 + 0.28 * sin(total_time * 5.2)
		draw_rect(Rect2(206.0, 113.0, 20.0, 3.0), Color(1.0, 0.48, 0.14, lava_p))
		draw_rect(Rect2(210.0, 112.0, 12.0, 2.0), Color(1.0, 0.86, 0.42, lava_p))
		# Foreground basalt crag rim
		var fg_pts := PackedVector2Array([
			Vector2(0, 174), Vector2(0, 156), Vector2(58, 152), Vector2(126, 160),
			Vector2(198, 154), Vector2(276, 162), Vector2(342, 150), Vector2(VIEW_W, 156), Vector2(VIEW_W, 174),
		])
		draw_colored_polygon(fg_pts, Color("#0E0A14"))
		# Multi-layered pixel-art fiery shadowed comet & sparking tail (ZERO raw thick lines!)
		var m_x: float = floorf(lerpf(346.0, 158.0, progress))
		var m_y: float = floorf(lerpf(36.0, 114.0, progress))
		for ti in range(18):
			var frac: float = float(ti) / 18.0
			var tx: float = floorf(m_x + frac * 94.0)
			var ty: float = floorf(m_y - frac * 50.0 + sin(total_time * 12.0 + float(ti)) * (1.2 + frac * 2.5))
			var tw_sz: float = maxf(2.0, floorf((1.0 - frac) * 14.0))
			var col_t: Color = Color(1.0, 0.90, 0.42, (1.0 - frac) * 0.82) if ti < 5 else (Color(1.0, 0.46, 0.14, (1.0 - frac) * 0.72) if ti < 11 else Color(0.58, 0.18, 0.34, (1.0 - frac) * 0.56))
			draw_rect(Rect2(tx - tw_sz * 0.5, ty - tw_sz * 0.5, tw_sz, tw_sz), col_t)
		# Crisp layered pixel comet head: outer flame aura, obsidian core halo, blazing white-gold heart
		var pulse_r: float = 1.0 + 0.12 * sin(total_time * 14.0)
		draw_rect(Rect2(m_x - 10.0 * pulse_r, m_y - 10.0 * pulse_r, 20.0 * pulse_r, 20.0 * pulse_r), Color(1.0, 0.38, 0.10, 0.32))
		draw_rect(Rect2(m_x - 7.0, m_y - 7.0, 14.0, 14.0), Color(1.0, 0.64, 0.18, 0.78))
		draw_rect(Rect2(m_x - 5.0, m_y - 5.0, 10.0, 10.0), Color(1.0, 0.92, 0.56, 0.96))
		draw_rect(Rect2(m_x - 3.0, m_y - 3.0, 6.0, 6.0), Color(1.0, 0.99, 0.90, 1.0))
		_draw_embers(Color(1.0, 0.68, 0.24, 0.88))
	elif scene_id == "chicxulith":
		var shake := Vector2(sin(total_time * 42.0) * 1.8, cos(total_time * 36.0) * 1.4) if progress > 0.2 else Vector2.ZERO
		_draw_cover_texture(_tex_chicxulith, stage_rect, 1.02 + progress * 0.10, shake + Vector2(0, -6), Color(1.0, 0.95, 0.98))
		draw_rect(stage_rect, Color(0.45, 0.08, 0.12, 0.14 + 0.10 * sin(total_time * 9.0)))
		_draw_embers(Color(1.0, 0.38, 0.20, 0.9))
	elif scene_id == "aurevoir":
		_draw_cover_texture(_tex_aurevoir, stage_rect, 1.0 + progress * 0.09, Vector2(0, -4.0 * progress))
		# Orbiting golden Epoch Amber light motes
		var cx := VIEW_W * 0.5
		var cy := 98.0
		for i in range(6):
			var ang := total_time * 1.6 + float(i) * (TAU / 6.0)
			var px := cx + cos(ang) * (54.0 + progress * 14.0)
			var py := cy + sin(ang) * 26.0
			draw_circle(Vector2(px, py), 3.5, Color(1.0, 0.84, 0.24, 0.78))
			draw_circle(Vector2(px, py), 1.6, Color(1.0, 0.98, 0.84, 0.95))
		_draw_embers(Color(1.0, 0.86, 0.32, 0.95))
	else:
		# Quetzalquaza over Mesoamerican temple with BW2 storm lightning flashes
		var flash_bolt := 1.0 if fmod(total_time, 1.45) < 0.08 else 0.0
		_draw_cover_texture(_tex_quetzalquaza, stage_rect, 1.02 + progress * 0.08, Vector2(0, -10.0 + progress * 10.0), Color(1.0 + flash_bolt * 0.35, 1.0 + flash_bolt * 0.35, 1.0 + flash_bolt * 0.25))
		_draw_embers(Color(0.45, 0.98, 0.76, 0.9))

	# BW2 Cinematic Letterbox bars + crisp subtitle frame
	draw_rect(Rect2(0, 0, VIEW_W, 22), Color(0.03, 0.03, 0.05))
	draw_line(Vector2(0, 22), Vector2(VIEW_W, 22), Color(0.88, 0.66, 0.20), 1.0)
	draw_rect(Rect2(0, 174, VIEW_W, VIEW_H - 174), Color(0.04, 0.04, 0.07))
	draw_line(Vector2(0, 174), Vector2(VIEW_W, 174), Color(0.88, 0.66, 0.20), 1.5)

	draw_string(font, Vector2(0, 14), "POKEMON: AMBER EPOCH  •  OPENING", HORIZONTAL_ALIGNMENT_CENTER, int(VIEW_W), 8, Color(0.92, 0.80, 0.45))
	draw_string(font, Vector2(12, 194), str(beat["line1"]), HORIZONTAL_ALIGNMENT_CENTER, int(VIEW_W - 24), 10, Color(1.0, 0.88, 0.40))
	draw_string(font, Vector2(12, 212), str(beat["line2"]), HORIZONTAL_ALIGNMENT_CENTER, int(VIEW_W - 24), 8, Color(0.94, 0.95, 0.92))
	draw_string(font, Vector2(0, 232), "ENTER / CLICK: NEXT   •   ESC: TITLE", HORIZONTAL_ALIGNMENT_CENTER, int(VIEW_W), 7, Color(0.58, 0.66, 0.76))


func _draw_title_screen(font: Font) -> void:
	# Full-bleed Quetzalquaza BW2 Boss Title Backdrop with animated parallax & storm glint
	var bob_y := sin(total_time * 1.4) * 4.0
	var bolt := 0.22 if fmod(total_time, 2.8) < 0.08 else 0.0
	_draw_cover_texture(_tex_quetzalquaza, Rect2(0, 0, VIEW_W, VIEW_H), 1.06, Vector2(0, bob_y), Color(0.86 + bolt, 0.90 + bolt, 0.94 + bolt))
	draw_rect(Rect2(0, 0, VIEW_W, 92), Color(0.03, 0.05, 0.09, 0.62))
	draw_rect(Rect2(0, 176, VIEW_W, 64), Color(0.03, 0.04, 0.07, 0.76))
	_draw_embers(Color(1.0, 0.86, 0.30, 0.95))

	# BW2 Beveled Title Plaque
	draw_rect(Rect2(44, 14, 296, 62), Color(0.06, 0.07, 0.11, 0.78))
	draw_rect(Rect2(44, 14, 296, 62), Color(0.94, 0.72, 0.20), false, 2.0)
	draw_rect(Rect2(47, 17, 290, 56), Color(0.45, 0.92, 0.74, 0.45), false, 1.0)

	# Shadow + Crisp Gold Logo Text
	draw_string(font, Vector2(1, 33), "POKEMON", HORIZONTAL_ALIGNMENT_CENTER, int(VIEW_W), 12, Color(0.04, 0.03, 0.02))
	draw_string(font, Vector2(0, 32), "POKEMON", HORIZONTAL_ALIGNMENT_CENTER, int(VIEW_W), 12, Color(1.0, 0.92, 0.50))
	draw_string(font, Vector2(2, 57), "AMBER EPOCH", HORIZONTAL_ALIGNMENT_CENTER, int(VIEW_W), 22, Color(0.08, 0.04, 0.02))
	draw_string(font, Vector2(0, 55), "AMBER EPOCH", HORIZONTAL_ALIGNMENT_CENTER, int(VIEW_W), 22, Color(1.0, 0.68, 0.14))
	draw_string(font, Vector2(0, 70), "MESOZOIC PRIMAL EDITION  •  BW2 2.5D", HORIZONTAL_ALIGNMENT_CENTER, int(VIEW_W), 8, Color(0.56, 0.98, 0.80))

	# Animated bottom Start prompt
	if int(total_time * 2.4) % 2 == 0:
		draw_rect(Rect2(88, 194, 208, 22), Color(0.08, 0.10, 0.16, 0.92))
		draw_rect(Rect2(88, 194, 208, 22), Color(1.0, 0.82, 0.26), false, 1.5)
		draw_string(font, Vector2(0, 209), "PRESS ENTER OR CLICK TO START", HORIZONTAL_ALIGNMENT_CENTER, int(VIEW_W), 9, Color(1.0, 0.96, 0.80))

	draw_string(font, Vector2(0, 231), "GEN 5 BW2 VISUALS  •  REAL-TIME ARENA  •  PALEODEX", HORIZONTAL_ALIGNMENT_CENTER, int(VIEW_W), 7, Color(0.74, 0.82, 0.90))


func _draw_bw2_camp_backdrop() -> void:
	# Soft BW2 golden-teal sky & tiled grass floor + Paleo Lab & PokeCenter buildings
	draw_rect(Rect2(0, 0, VIEW_W, 118), Color(0.14, 0.34, 0.44))
	draw_rect(Rect2(0, 72, VIEW_W, 46), Color(0.28, 0.52, 0.48, 0.65))
	for gx in range(0, int(VIEW_W), 64):
		for gy in range(114, int(VIEW_H), 64):
			if _tex_grass != null:
				draw_texture_rect(_tex_grass, Rect2(gx, gy, 64, 64), false, Color(0.84, 0.90, 0.84))
			else:
				draw_rect(Rect2(gx, gy, 64, 64), Color(0.18, 0.42, 0.22))
	if _tex_lab != null:
		draw_texture_rect(_tex_lab, Rect2(8, 52, 118, 82), false, Color(0.92, 0.94, 0.96, 0.92))
	if _tex_pokecenter != null:
		draw_texture_rect(_tex_pokecenter, Rect2(262, 56, 114, 75), false, Color(0.94, 0.94, 0.96, 0.92))
	# Dark vignette overlay for sprite readability
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.05, 0.08, 0.12, 0.36))


func _draw_prof_intro(font: Font) -> void:
	_draw_bw2_camp_backdrop()
	_draw_embers(Color(1.0, 0.92, 0.48, 0.55))

	# Spotlight pedestal beneath Professor von Valencius & Voltraptor
	draw_circle(Vector2(182, 146), 62.0, Color(0.06, 0.08, 0.12, 0.45))
	draw_arc(Vector2(182, 146), 62.0, 0, TAU, 36, Color(1.0, 0.84, 0.32, 0.72), 1.5)

	if _tex_prof_trainer != null:
		draw_texture_rect(_tex_prof_trainer, Rect2(108, 34, 112, 112), false)
	if _tex_voltraptor != null:
		var hop := absf(sin(total_time * 4.2)) * 5.0
		draw_texture_rect(_tex_voltraptor, Rect2(204, 78 - hop, 68, 68), false)

	# BW2 Framed Dialogue Box + Portrait
	draw_rect(Rect2(10, 162, 364, 68), Color(0.06, 0.08, 0.13, 0.96))
	draw_rect(Rect2(10, 162, 364, 68), Color(0.92, 0.68, 0.20), false, 2.0)

	# Speaker Nameplate
	draw_rect(Rect2(74, 148, 152, 15), Color(0.10, 0.13, 0.22, 0.98))
	draw_rect(Rect2(74, 148, 152, 15), Color(0.92, 0.68, 0.20), false, 1.5)
	draw_string(font, Vector2(80, 159), "PROF. VON VALENCIUS", HORIZONTAL_ALIGNMENT_LEFT, 144, 8, Color(1.0, 0.88, 0.42))

	# Professor Portrait frame
	draw_rect(Rect2(16, 168, 54, 54), Color(0.10, 0.14, 0.22))
	draw_rect(Rect2(16, 168, 54, 54), Color(0.92, 0.68, 0.20), false, 1.5)
	if _tex_prof_portrait != null:
		draw_texture_rect(_tex_prof_portrait, Rect2(18, 170, 50, 50), false)

	# Typewriter text reveal
	var full_txt: String = str(PROF_LINES[mini(line_idx, PROF_LINES.size() - 1)])
	var chars_shown: int = mini(full_txt.length(), int(timer * 52.0) + 1)
	var shown_txt: String = full_txt.substr(0, chars_shown)
	_draw_wrapped_text(font, Vector2(78, 180), shown_txt, 286, 8, Color(0.97, 0.96, 0.92), 12.0)

	var bounce := sin(total_time * 6.0) * 2.0
	draw_string(font, Vector2(316, 222 + bounce), "▼ NEXT", HORIZONTAL_ALIGNMENT_LEFT, 54, 7, Color(1.0, 0.86, 0.34))


func _draw_protagonist_pick(font: Font) -> void:
	_draw_bw2_camp_backdrop()
	draw_rect(Rect2(0, 0, VIEW_W, 30), Color(0.06, 0.08, 0.13, 0.92))
	draw_line(Vector2(0, 30), Vector2(VIEW_W, 30), Color(0.92, 0.68, 0.20), 1.5)
	draw_string(font, Vector2(0, 19), "CHOOSE YOUR EXPLORER", HORIZONTAL_ALIGNMENT_CENTER, int(VIEW_W), 11, Color(1.0, 0.88, 0.42))

	var options := [
		{ "name": "SCOUT (MALE)", "tex": _tex_player_a, "x": 36.0, "key": "[1]" },
		{ "name": "SCOUT (FEMALE)", "tex": _tex_player_b, "x": 204.0, "key": "[2]" },
	]
	for i in range(2):
		var opt: Dictionary = options[i]
		var is_sel: bool = (i == selected_protagonist_idx)
		var card_rect := Rect2(float(opt["x"]), 44, 144, 146)
		draw_rect(card_rect, Color(0.08, 0.11, 0.17, 0.94) if is_sel else Color(0.06, 0.07, 0.11, 0.82))
		draw_rect(card_rect, Color(1.0, 0.84, 0.28) if is_sel else Color(0.35, 0.42, 0.54), false, 2.0 if is_sel else 1.0)
		var tex: Texture2D = opt["tex"]
		if tex != null:
			var bob := sin(total_time * 4.5) * 2.5 if is_sel else 0.0
			draw_texture_rect(tex, Rect2(card_rect.position.x + 16, card_rect.position.y + 8 - bob, 112, 112), false, Color.WHITE if is_sel else Color(0.68, 0.72, 0.78))
		draw_string(font, Vector2(card_rect.position.x, card_rect.position.y + 134), "%s %s" % [str(opt["key"]), str(opt["name"])], HORIZONTAL_ALIGNMENT_CENTER, 144, 8, Color(1.0, 0.92, 0.48) if is_sel else Color(0.76, 0.80, 0.88))

	draw_rect(Rect2(0, 204, VIEW_W, 36), Color(0.05, 0.07, 0.11, 0.92))
	draw_line(Vector2(0, 204), Vector2(VIEW_W, 204), Color(0.88, 0.66, 0.20), 1.0)
	draw_string(font, Vector2(0, 224), "A/D or 1/2 to Select  •  ENTER or CLICK to Confirm", HORIZONTAL_ALIGNMENT_CENTER, int(VIEW_W), 8, Color(0.56, 0.96, 0.78))


func _draw_starter_pick(font: Font) -> void:
	_draw_bw2_camp_backdrop()
	draw_rect(Rect2(0, 0, VIEW_W, 30), Color(0.06, 0.08, 0.13, 0.92))
	draw_line(Vector2(0, 30), Vector2(VIEW_W, 30), Color(0.92, 0.68, 0.20), 1.5)
	draw_string(font, Vector2(0, 19), "CHOOSE YOUR MESOZOIC STARTER", HORIZONTAL_ALIGNMENT_CENTER, int(VIEW_W), 11, Color(1.0, 0.88, 0.42))

	for i in range(STARTER_CHOICES.size()):
		var st: Dictionary = STARTER_CHOICES[i]
		var is_sel: bool = (i == selected_starter_idx)
		var accent: Color = st["color"]
		var cx: float = 12.0 + float(i) * 124.0
		var card := Rect2(cx, 44, 112, 146)

		draw_rect(card, Color(0.08, 0.11, 0.17, 0.95) if is_sel else Color(0.06, 0.07, 0.11, 0.84))
		draw_rect(card, accent if is_sel else Color(0.32, 0.38, 0.48), false, 2.0 if is_sel else 1.0)

		# Type ribbon
		draw_rect(Rect2(cx + 2, 46, 108, 14), Color(accent.r * 0.35, accent.g * 0.35, accent.b * 0.35, 0.92))
		draw_string(font, Vector2(cx, 56), "[%d] %s" % [i + 1, str(st["type"])], HORIZONTAL_ALIGNMENT_CENTER, 112, 8, accent if is_sel else Color(0.82, 0.86, 0.92))

		# Animated 64x64 transparent BW2 Dino sprite!
		var sid: String = str(st["id"])
		var tex: Texture2D = _starter_textures.get(sid, null)
		if tex != null:
			var hop := absf(sin(total_time * 5.0)) * 6.0 if is_sel else 0.0
			draw_circle(Vector2(cx + 56, 134), 26.0, Color(0.0, 0.0, 0.0, 0.35))
			draw_texture_rect(tex, Rect2(cx + 16, 68 - hop, 80, 80), false, Color.WHITE if is_sel else Color(0.72, 0.76, 0.82))

		draw_string(font, Vector2(cx, 162), str(st["name"]), HORIZONTAL_ALIGNMENT_CENTER, 112, 10, Color(1.0, 0.94, 0.62) if is_sel else Color(0.88, 0.90, 0.94))
		draw_string(font, Vector2(cx + 4, 178), str(st["desc"]), HORIZONTAL_ALIGNMENT_CENTER, 104, 7, Color(0.72, 0.80, 0.88))

	draw_rect(Rect2(0, 204, VIEW_W, 36), Color(0.05, 0.07, 0.11, 0.94))
	draw_line(Vector2(0, 204), Vector2(VIEW_W, 204), Color(0.88, 0.66, 0.20), 1.0)
	var chosen_name: String = str(STARTER_CHOICES[selected_starter_idx]["name"])
	draw_string(font, Vector2(0, 224), "SELECTED: %s  •  ENTER / CLICK TO BEGIN ADVENTURE!" % chosen_name, HORIZONTAL_ALIGNMENT_CENTER, int(VIEW_W), 8, Color(0.56, 0.98, 0.78))


func _draw_wrapped_text(font: Font, pos: Vector2, text: String, max_w: int, font_size: int, color: Color, line_h: float) -> void:
	var words := text.split(" ")
	var line := ""
	var y := pos.y
	for w in words:
		var candidate := w if line.is_empty() else (line + " " + w)
		if font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > float(max_w) and not line.is_empty():
			draw_string(font, Vector2(pos.x, y), line, HORIZONTAL_ALIGNMENT_LEFT, max_w, font_size, color)
			y += line_h
			line = w
		else:
			line = candidate
	if not line.is_empty():
		draw_string(font, Vector2(pos.x, y), line, HORIZONTAL_ALIGNMENT_LEFT, max_w, font_size, color)

class_name TrophyPlaqueProp
extends Node3D

## Interactive Carved-Bronze Triple Fusion Boss Wall Plaque Prop
## (res://scenes/pois/TrophyPlaqueProp.tscn & res://scripts/world/pois/trophy_plaque_prop.gd)
##
## Mounted in the Kindle Museum Trophy Wing in progression order (fossil_triple_apex -> zekyushiram):
##  - Locked State: Dark, unpolished basalt slab with a recessed 32x32 pixel padlock silhouette.
##    Interacting displays: "UNCLAIMED PLAQUE — DEFEAT <BOSS NAME> AT <SHRINE>".
##  - Unlocked State: Gleaming aged-bronze wall plaque with a 32x32 pixel elemental Accord Seal
##    emblem and subtle pixel-snapped elemental glow. Interacting opens TrophyPlaqueModal.tscn.
## Strictly enforces TEXTURE_FILTER_NEAREST on all 3D textures and Sprite3D emblems.

signal plaque_interacted(boss_id: String, is_unlocked: bool)

const INTROS_JSON_PATH: String = "res://data/triple_boss_intros.json"

@export var boss_id: String = "fossil_triple_apex"
@export var progression_index: int = 0

var is_unlocked: bool = false
var is_selected: bool = false

var _frame_mesh: MeshInstance3D = null
var _backing_mesh: MeshInstance3D = null
var _trim_top_mesh: MeshInstance3D = null
var _trim_bot_mesh: MeshInstance3D = null
var _seal_sprite: Sprite3D = null
var _glint_sprite: Sprite3D = null
var _selector_sprite: Sprite3D = null
var _glow_light: OmniLight3D = null
var _accent_color: Color = Color("#F4A236")
var _anim_t: float = 0.0

static var _intro_cache_loaded: bool = false
static var _intro_bosses: Dictionary = {}
static var _seal_tex_cache: Dictionary = {}
static var _glint_tex_cache: Dictionary = {}
static var _chevron_tex: ImageTexture = null


static func ensure_intros_loaded() -> void:
	if _intro_cache_loaded:
		return
	_intro_cache_loaded = true
	if not FileAccess.file_exists(INTROS_JSON_PATH):
		return
	var raw := FileAccess.get_file_as_string(INTROS_JSON_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		var b_v: Variant = (parsed as Dictionary).get("bosses", {})
		if b_v is Dictionary:
			_intro_bosses = (b_v as Dictionary).duplicate(true)


static func get_boss_intro_entry(p_boss_id: String) -> Dictionary:
	ensure_intros_loaded()
	var rk := GameState.resolve_triple_boss_record_key(p_boss_id) if GameState != null else p_boss_id.strip_edges().to_lower()
	var clean := rk if not rk.is_empty() else p_boss_id.strip_edges().to_lower()
	if _intro_bosses.has(clean):
		return (_intro_bosses[clean] as Dictionary).duplicate(true)
	for k in _intro_bosses.keys():
		var ent: Dictionary = _intro_bosses[k] as Dictionary
		if str(ent.get("canonical_id", "")).to_lower() == clean:
			return ent.duplicate(true)
		var aliases: Variant = ent.get("aliases", [])
		if aliases is Array:
			for al in (aliases as Array):
				if str(al).strip_edges().to_lower() == clean:
					return ent.duplicate(true)
	return {}


static func get_boss_palette(p_boss_id: String) -> Array[Color]:
	var entry := get_boss_intro_entry(p_boss_id)
	var out: Array[Color] = []
	var pal_v: Variant = entry.get("trim_palette", [])
	if pal_v is Array:
		for c_v in (pal_v as Array):
			out.append(Color.from_string(str(c_v), Color("#F4A236")))
	while out.size() < 3:
		out.append([Color("#FFBE3B"), Color("#63E2FF"), Color("#FF5A1F")][out.size()])
	return out


static func build_accord_seal_texture(p_boss_id: String, unlocked: bool) -> ImageTexture:
	## Procedural 32x32 TEXTURE_FILTER_NEAREST Accord Seal Emblem (unlocked)
	## or Recessed Basalt Padlock Silhouette (locked).
	var rk := GameState.resolve_triple_boss_record_key(p_boss_id) if GameState != null else p_boss_id.strip_edges().to_lower()
	var key := "%s|%s" % [rk if not rk.is_empty() else p_boss_id.to_lower(), "1" if unlocked else "0"]
	if _seal_tex_cache.has(key):
		return _seal_tex_cache[key] as ImageTexture

	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var center := Vector2(15.5, 15.5)

	if not unlocked:
		# Dark, unpolished basalt slab disc with recessed padlock silhouette
		var outline := Color("#0B0C10")
		var slab_dark := Color("#191A22")
		var slab_mid := Color("#23252F")
		var slab_hi := Color("#343746")
		var cavity := Color("#0F1016")
		var etch_hi := Color("#3E4254")
		for y in range(32):
			for x in range(32):
				var dx := absf(float(x) - 15.5)
				var dy := absf(float(y) - 15.5)
				var oct_d := maxf(maxf(dx, dy), (dx + dy) * 0.72)
				if oct_d <= 14.2:
					if oct_d >= 13.0:
						img.set_pixel(x, y, outline)
					elif oct_d >= 11.8:
						img.set_pixel(x, y, slab_hi if (x + y < 31) else slab_dark)
					else:
						var grain := ((x * 7 + y * 13) % 5 == 0)
						img.set_pixel(x, y, slab_dark if grain else slab_mid)

		# Recessed padlock shackle (arch from x=11..20, y=7..14)
		for y in range(7, 15):
			for x in range(11, 21):
				var d_sh := Vector2(float(x) - 15.5, float(y) - 12.0).length()
				if y <= 12:
					if d_sh >= 2.6 and d_sh <= 4.7:
						img.set_pixel(x, y, cavity)
					elif d_sh > 4.7 and d_sh <= 5.5:
						img.set_pixel(x, y, etch_hi if y > 9 else outline)
				else:
					if (x >= 11 and x <= 13) or (x >= 18 and x <= 20):
						img.set_pixel(x, y, cavity)
					elif x == 10 or x == 21:
						img.set_pixel(x, y, outline)

		# Recessed padlock body (x=9..22, y=14..24)
		for y in range(14, 25):
			for x in range(9, 23):
				var is_border := (x == 9 or x == 22 or y == 14 or y == 24)
				if is_border:
					img.set_pixel(x, y, etch_hi if (x == 22 or y == 24) else outline)
				else:
					img.set_pixel(x, y, cavity)
		# Keyhole notch inside padlock body
		for y in range(17, 22):
			for x in range(14, 18):
				if y <= 19 or (x >= 15 and x <= 16):
					img.set_pixel(x, y, slab_hi)
	else:
		# Gleaming Aged-Bronze & Elemental Tri-Crest Accord Seal (32x32)
		var pal := get_boss_palette(p_boss_id)
		var c0: Color = pal[0]
		var c1: Color = pal[1]
		var c2: Color = pal[2]
		var outline := Color("#120C08")
		var bronze_dark := Color("#6E4822")
		var bronze_mid := Color("#A8783E")
		var gold_hi := Color("#F6C95E")
		var cream := Color("#FFFCE0")
		var core_bg := Color("#171520")

		# 1. Octagonal carved-bronze outer medallion ring + corner rivets
		for y in range(32):
			for x in range(32):
				var dx := absf(float(x) - 15.5)
				var dy := absf(float(y) - 15.5)
				var oct_d := maxf(maxf(dx, dy), (dx + dy) * 0.72)
				if oct_d <= 14.5:
					if oct_d >= 13.4:
						img.set_pixel(x, y, outline)
					elif oct_d >= 11.4:
						var is_hi := (float(x) + float(y) < 30.0)
						img.set_pixel(x, y, gold_hi if (oct_d >= 12.4 and is_hi) else (bronze_mid if is_hi else bronze_dark))
					elif oct_d >= 10.4:
						img.set_pixel(x, y, outline)
					else:
						# Deep obsidian chamber interior with subtle concentric inlay
						var r := Vector2(float(x), float(y)).distance_to(center)
						if absf(r - 8.8) <= 0.65:
							img.set_pixel(x, y, bronze_dark)
						else:
							img.set_pixel(x, y, core_bg)

		# 4 brass cardinal rivets on medallion ring
		for rv in [Vector2i(15, 3), Vector2i(16, 3), Vector2i(15, 28), Vector2i(16, 28), Vector2i(3, 15), Vector2i(3, 16), Vector2i(28, 15), Vector2i(28, 16)]:
			img.set_pixelv(rv, cream if (rv.x + rv.y < 30) else gold_hi)

		# 2. Three elemental tri-crest nodes (top, bottom-left, bottom-right) linked by golden accord arcs!
		var nodes := [
			{ "pos": Vector2(15.5, 9.0), "col": c1 },
			{ "pos": Vector2(10.0, 19.5), "col": c0 },
			{ "pos": Vector2(21.0, 19.5), "col": c2 },
		]
		# Connecting glowing gold triangle lines between the 3 elemental crests
		for pair in [[0, 1], [1, 2], [2, 0]]:
			var a: Vector2 = nodes[int(pair[0])]["pos"] as Vector2
			var b: Vector2 = nodes[int(pair[1])]["pos"] as Vector2
			for step in range(25):
				var p := a.lerp(b, float(step) / 24.0)
				var px_i := clampi(int(round(p.x)), 2, 29)
				var py_i := clampi(int(round(p.y)), 2, 29)
				img.set_pixel(px_i, py_i, gold_hi)

		# Paint each elemental orb jewel (3-pixel radius diamond/circle with 1px dark rim + bright core)
		for nd in nodes:
			var np: Vector2 = nd["pos"] as Vector2
			var nc: Color = nd["col"] as Color
			for y in range(int(np.y) - 4, int(np.y) + 5):
				for x in range(int(np.x) - 4, int(np.x) + 5):
					if x < 1 or x > 30 or y < 1 or y > 30:
						continue
					var d := Vector2(float(x), float(y)).distance_to(np)
					if d <= 1.15:
						img.set_pixel(x, y, cream)
					elif d <= 2.45:
						img.set_pixel(x, y, nc.lightened(0.18))
					elif d <= 3.35:
						img.set_pixel(x, y, nc.darkened(0.28))
					elif d <= 4.0:
						img.set_pixel(x, y, outline)

		# 3. Central 4-point Accord Spark unifying the 3 heads
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				var md := absi(dx) + absi(dy)
				if md <= 1:
					img.set_pixel(15 + dx, 16 + dy, cream)
					img.set_pixel(16 + dx, 16 + dy, cream)
				elif md == 2 and (dx == 0 or dy == 0):
					img.set_pixel(15 + dx, 16 + dy, gold_hi)
					img.set_pixel(16 + dx, 16 + dy, gold_hi)

	var tex := ImageTexture.create_from_image(img)
	_seal_tex_cache[key] = tex
	return tex


static func _get_glint_texture(accent: Color) -> ImageTexture:
	var k := accent.to_html(false)
	if _glint_tex_cache.has(k):
		return _glint_tex_cache[k] as ImageTexture
	var img := Image.create(7, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cream := Color("#FFFCE0")
	for p in [Vector2i(3, 0), Vector2i(3, 6), Vector2i(0, 3), Vector2i(6, 3)]:
		img.set_pixelv(p, accent)
	for p in [Vector2i(3, 1), Vector2i(3, 5), Vector2i(1, 3), Vector2i(5, 3), Vector2i(2, 2), Vector2i(4, 2), Vector2i(2, 4), Vector2i(4, 4)]:
		img.set_pixelv(p, accent.lightened(0.35))
	for p in [Vector2i(3, 2), Vector2i(3, 3), Vector2i(3, 4), Vector2i(2, 3), Vector2i(4, 3)]:
		img.set_pixelv(p, cream)
	var tex := ImageTexture.create_from_image(img)
	_glint_tex_cache[k] = tex
	return tex


static func _get_selector_chevron_texture() -> ImageTexture:
	if _chevron_tex != null:
		return _chevron_tex
	var img := Image.create(11, 9, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color("#120C08")
	var gold := Color("#FFE26A")
	var bright := Color("#FFFCE0")
	# Downward golden pixel arrow
	for y in range(1, 8):
		var span := maxi(0, 5 - y)
		for x in range(5 - span, 6 + span):
			if y == 1 or x == 5 - span or x == 5 + span:
				img.set_pixel(x, y, outline)
			elif y == 2:
				img.set_pixel(x, y, bright)
			else:
				img.set_pixel(x, y, gold)
	img.set_pixel(5, 7, outline)
	_chevron_tex = ImageTexture.create_from_image(img)
	return _chevron_tex


func setup_plaque(p_boss_id: String, p_index: int) -> void:
	boss_id = GameState.resolve_triple_boss_record_key(p_boss_id) if GameState != null else p_boss_id.strip_edges().to_lower()
	if boss_id.is_empty():
		boss_id = p_boss_id.strip_edges().to_lower()
	progression_index = p_index
	name = "TrophyPlaque_%02d_%s" % [p_index + 1, boss_id]
	var pal := get_boss_palette(boss_id)
	_accent_color = pal[1] if pal.size() > 1 else Color("#F4A236")
	_build_visual_nodes()
	refresh_state()


func _build_visual_nodes() -> void:
	if is_instance_valid(_frame_mesh):
		return

	# 1. Outer carved plaque frame (beveled aged-bronze when unlocked, dark unpolished basalt when locked)
	_frame_mesh = MeshInstance3D.new()
	_frame_mesh.name = "PlaqueOuterFrame"
	var fm := BoxMesh.new()
	fm.size = Vector3(1.18, 1.38, 0.14)
	_frame_mesh.mesh = fm
	_frame_mesh.position = Vector3(0.0, 0.0, 0.07)
	_frame_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_frame_mesh)

	# 2. Recessed dark basalt center inset slab
	_backing_mesh = MeshInstance3D.new()
	_backing_mesh.name = "PlaqueInsetSlab"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.96, 1.14, 0.06)
	_backing_mesh.mesh = bm
	_backing_mesh.position = Vector3(0.0, 0.0, 0.13)
	_backing_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_backing_mesh)

	# 3. Top & bottom carved cornice molding bars (adds authentic 3D museum relief)
	_trim_top_mesh = MeshInstance3D.new()
	_trim_top_mesh.name = "PlaqueCorniceTop"
	var tm1 := BoxMesh.new()
	tm1.size = Vector3(1.28, 0.10, 0.18)
	_trim_top_mesh.mesh = tm1
	_trim_top_mesh.position = Vector3(0.0, 0.72, 0.09)
	add_child(_trim_top_mesh)

	_trim_bot_mesh = MeshInstance3D.new()
	_trim_bot_mesh.name = "PlaqueCorniceBottom"
	var tm2 := BoxMesh.new()
	tm2.size = Vector3(1.24, 0.12, 0.18)
	_trim_bot_mesh.mesh = tm2
	_trim_bot_mesh.position = Vector3(0.0, -0.72, 0.09)
	add_child(_trim_bot_mesh)

	# 4. Crisp 32x32 Nearest-Neighbor Accord Seal / Recessed Padlock Sprite3D
	_seal_sprite = Sprite3D.new()
	_seal_sprite.name = "PlaqueSealEmblem"
	_seal_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_seal_sprite.shaded = false
	_seal_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_seal_sprite.pixel_size = 0.027
	_seal_sprite.position = Vector3(0.0, 0.04, 0.18)
	add_child(_seal_sprite)

	# 5. Subtle elemental sparkle glint sprite (shown only when unlocked)
	_glint_sprite = Sprite3D.new()
	_glint_sprite.name = "PlaqueElementalGlint"
	_glint_sprite.texture = _get_glint_texture(_accent_color)
	_glint_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_glint_sprite.shaded = false
	_glint_sprite.transparent = true
	_glint_sprite.pixel_size = 0.026
	_glint_sprite.position = Vector3(0.32, 0.36, 0.21)
	_glint_sprite.visible = false
	add_child(_glint_sprite)

	# 6. Overhead golden selection arrow when targeted in gallery
	_selector_sprite = Sprite3D.new()
	_selector_sprite.name = "PlaqueSelectionChevron"
	_selector_sprite.texture = _get_selector_chevron_texture()
	_selector_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_selector_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_selector_sprite.shaded = false
	_selector_sprite.transparent = true
	_selector_sprite.pixel_size = 0.036
	_selector_sprite.position = Vector3(0.0, 1.02, 0.22)
	_selector_sprite.visible = false
	add_child(_selector_sprite)

	# 7. Subtle elemental Accord Seal OmniLight3D (active only when unlocked)
	_glow_light = OmniLight3D.new()
	_glow_light.name = "PlaqueAccordGlow"
	_glow_light.position = Vector3(0.0, 0.05, 0.55)
	_glow_light.light_color = _accent_color.lerp(Color("#FFD872"), 0.45)
	_glow_light.light_energy = 0.0
	_glow_light.omni_range = 2.6
	_glow_light.visible = false
	add_child(_glow_light)


func refresh_state() -> void:
	var rec := GameState.get_triple_boss_record(boss_id) if GameState != null else {}
	is_unlocked = bool(rec.get("cleared", false))
	if not is_instance_valid(_frame_mesh):
		_build_visual_nodes()

	var frame_mat := StandardMaterial3D.new()
	var back_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/tiles/bw2/carved_masonry_hd2d.png"):
		back_mat.albedo_texture = ResourceLoader.load("res://assets/tiles/bw2/carved_masonry_hd2d.png") as Texture2D
		back_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		back_mat.uv1_scale = Vector3(1.5, 1.5, 1.0)

	if is_unlocked:
		# Gleaming aged-bronze outer frame with subtle elemental shimmer
		frame_mat.albedo_color = Color("#B58446")
		frame_mat.metallic = 0.62
		frame_mat.roughness = 0.34
		frame_mat.emission_enabled = true
		frame_mat.emission = Color("#F4A236").lerp(_accent_color, 0.30)
		frame_mat.emission_energy_multiplier = 0.24
		back_mat.albedo_color = Color("#1F202A")
		back_mat.roughness = 0.72
	else:
		# Dark, unpolished basalt slab
		frame_mat.albedo_color = Color("#2A2B34")
		frame_mat.metallic = 0.08
		frame_mat.roughness = 0.94
		back_mat.albedo_color = Color("#16171E")
		back_mat.roughness = 0.96

	_frame_mesh.material_override = frame_mat
	_trim_top_mesh.material_override = frame_mat
	_trim_bot_mesh.material_override = frame_mat
	_backing_mesh.material_override = back_mat

	_seal_sprite.texture = build_accord_seal_texture(boss_id, is_unlocked)
	_glint_sprite.visible = is_unlocked
	_glow_light.visible = is_unlocked
	_glow_light.light_energy = 1.15 if is_unlocked else 0.0
	if is_instance_valid(_selector_sprite):
		_selector_sprite.visible = is_selected


func set_selected(selected: bool) -> void:
	is_selected = selected
	if is_instance_valid(_selector_sprite):
		_selector_sprite.visible = selected


func get_boss_display_name() -> String:
	var intro := get_boss_intro_entry(boss_id)
	if not intro.is_empty():
		return str(intro.get("boss_name", boss_id.capitalize())).strip_edges().to_upper()
	var meta := TriCoreRegistry.get_triple_boss_meta(boss_id)
	return str(meta.get("boss_name", boss_id.capitalize())).strip_edges().to_upper()


func get_shrine_display_name() -> String:
	var meta := TriCoreRegistry.get_triple_boss_meta(boss_id)
	return str(meta.get("shrine_name", "ITS ANCIENT SHRINE")).strip_edges().to_upper()


func get_locked_hint_text() -> String:
	return "UNCLAIMED PLAQUE — DEFEAT %s AT %s" % [get_boss_display_name(), get_shrine_display_name()]


func interact() -> Dictionary:
	refresh_state()
	plaque_interacted.emit(boss_id, is_unlocked)
	if not is_unlocked:
		return {
			"boss_id": boss_id,
			"unlocked": false,
			"hint_text": get_locked_hint_text(),
		}
	return {
		"boss_id": boss_id,
		"unlocked": true,
		"record": GameState.get_triple_boss_record(boss_id) if GameState != null else {},
	}


func _process(delta: float) -> void:
	_anim_t += delta
	# Pixel-snapped pulse on unlocked plaques (8 FPS stepped cadence for authentic HD-2D feel)
	var step_t := floorf(_anim_t * 8.0) / 8.0
	if is_unlocked:
		var pulse := 0.5 + 0.5 * sin(step_t * 3.4 + float(progression_index) * 0.9)
		if is_instance_valid(_glow_light):
			_glow_light.light_energy = 0.95 + pulse * 0.45
		if is_instance_valid(_glint_sprite):
			var glint_on := sin(step_t * 2.6 + float(progression_index) * 1.4) > 0.15
			_glint_sprite.visible = glint_on
			_glint_sprite.position = Vector3(
				roundf(0.30 * 24.0) / 24.0,
				roundf((0.34 + pulse * 0.06) * 24.0) / 24.0,
				0.21
			)
	if is_selected and is_instance_valid(_selector_sprite):
		var bob := roundf(sin(step_t * 6.0) * 2.0) * 0.03
		_selector_sprite.position.y = 1.02 + bob

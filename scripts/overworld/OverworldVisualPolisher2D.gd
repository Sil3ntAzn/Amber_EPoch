class_name OverworldVisualPolisher2D
extends RefCounted

## Unified HD-2D Lighting, Contact Shadows, Tile/Edge De-Blocking & Biome Polish
## for all 2D OverworldZone2D towns and hubs (res://scripts/overworld/OverworldVisualPolisher2D.gd).
##
## Strictly enforces TEXTURE_FILTER_NEAREST, integer pixel snapping, Y-sorting,
## and zero interference with HD2DOverworldStage or HUD CanvasLayers (layer >= 10).

const WATER_SHADER_PATH: String = "res://shaders/overworld_water_ripple_2d.gdshader"

static var _soft_shadow_tex: ImageTexture = null
static var _radial_light_tex: ImageTexture = null
static var _rune_ring_outer_tex: ImageTexture = null
static var _rune_ring_inner_tex: ImageTexture = null
static var _vortex_mote_tex: ImageTexture = null
static var _water_shader_res: Shader = null


static func enhance_zone(zone: OverworldZone2D) -> void:
	if zone == null or not is_instance_valid(zone):
		return
	var habitat := zone.canonical_habitat_id.strip_edges().to_lower()

	# Container for all 2D visual polish overlays so HD2DOverworldStage can hide them cleanly in one call
	var polish_root := zone.get_node_or_null("Overworld2DPolishRoot") as Node2D
	if polish_root == null:
		polish_root = Node2D.new()
		polish_root.name = "Overworld2DPolishRoot"
		polish_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		zone.add_child(polish_root)
	else:
		for ch in polish_root.get_children():
			ch.queue_free()

	# 1. Tune biome-tinted CanvasModulate & boost streetlamp pools for richer HD-2D light contrast
	_tune_biome_lighting_and_lamps(zone, habitat)

	# 2. Bake unified tile/edge de-blocking + micro-details + dappled canopy shadows (1-2 draw calls!)
	_build_terrain_detail_overlays(zone, polish_root, habitat)

	# 3. Biome-specific town upgrades (Fernhollow, Ashcradle, Geyserwind Hall, Bogstilt, Ochrebasin, Frosthearth, Sparkcrag, Drakeperch & Rimwatch Camp)
	match habitat:
		"triassic_basin":
			_enhance_triassic_basin(zone, polish_root)
		"volcanic_caldera":
			_enhance_volcanic_caldera(zone, polish_root)
		"chrono_ossuary":
			_enhance_chrono_ossuary(zone, polish_root)
		"amber_canopy":
			_enhance_amber_canopy_lights(zone, polish_root)
		"obsidian_badlands":
			_enhance_obsidian_badlands_lights(zone, polish_root)
		"glacial_ridge":
			_enhance_glacial_ridge_lights(zone, polish_root)
		"sunken_reef":
			_enhance_sunken_reef(zone, polish_root)
		"coastal_lagoon":
			_enhance_coastal_lagoon(zone, polish_root)
		_:
			pass

	# 3b. Universal warm flickering firelight on all RouteCampsiteSpot campfires & BronzeBrazierProps
	_enhance_campfires_and_braziers(zone, polish_root)

	# 4. Ensure grounded soft elliptical contact shadows under every NPC, sign, lamp, prop & building
	apply_contact_shadows(zone)


static func mount_2d_world_environment(zone: OverworldZone2D) -> void:
	## Mounts a subtle ACES/Filmic WorldEnvironment (BG_CANVAS, max_layer = 5) strictly for 2D zones
	## so lanterns, magma, crystals, and portals softly bloom while HUD layers (>= 10) stay razor-sharp.
	if zone == null or not is_instance_valid(zone):
		return
	if is_instance_valid(zone.hd2d_stage):
		return
	if zone.get_node_or_null("Overworld2DEnvironment") != null:
		return

	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = 5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.02
	env.tonemap_white = 1.18
	env.glow_enabled = true
	env.glow_hdr_threshold = 0.95
	env.glow_hdr_scale = 1.25
	env.glow_intensity = 0.24
	env.glow_strength = 0.62
	env.glow_bloom = 0.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.set_glow_level(0, 1.0)
	env.set_glow_level(1, 0.75)
	env.set_glow_level(2, 0.35)
	env.set_glow_level(3, 0.0)
	env.set_glow_level(4, 0.0)

	var we := WorldEnvironment.new()
	we.name = "Overworld2DEnvironment"
	we.environment = env
	zone.add_child(we)


static func hide_for_hd2d_stage(zone: OverworldZone2D) -> void:
	if zone == null or not is_instance_valid(zone):
		return
	var polish_root := zone.get_node_or_null("Overworld2DPolishRoot") as CanvasItem
	if polish_root != null:
		polish_root.visible = false
	var we := zone.get_node_or_null("Overworld2DEnvironment")
	if we != null:
		we.queue_free()
	# Disable any 2D-only HabitatLandmarkKit StaticBody2D colliders so hidden 2D props NEVER create
	# invisible phantom barriers in the middle of 3D HD-2D towns and routes!
	if is_instance_valid(zone.ysort_entities):
		for ch in zone.ysort_entities.get_children():
			if ch is Node2D and str(ch.name).begins_with("Landmark_"):
				(ch as Node2D).visible = false
				for sub in ch.get_children():
					if sub is StaticBody2D:
						var sb := sub as StaticBody2D
						sb.collision_layer = 0
						sb.collision_mask = 0
						for csh in sb.get_children():
							if csh is CollisionShape2D:
								(csh as CollisionShape2D).disabled = true


# ==============================================================================
# 1. BIOME AMBIENT LIGHTING & STREETLAMP POOLS
# ==============================================================================

static func _tune_biome_lighting_and_lamps(zone: OverworldZone2D, habitat: String) -> void:
	var mod := zone.get_node_or_null("EraLightingTint") as CanvasModulate
	if mod == null:
		mod = CanvasModulate.new()
		mod.name = "EraLightingTint"
		zone.add_child(mod)

	match habitat:
		"triassic_basin":
			mod.color = Color(0.93, 0.96, 0.88, 1.0)
		"volcanic_caldera":
			mod.color = Color(0.84, 0.77, 0.75, 1.0)
		"amber_canopy":
			mod.color = Color(0.84, 0.91, 0.80, 1.0)
		"coastal_lagoon":
			mod.color = Color(0.98, 0.90, 0.78, 1.0) if zone.zone_id == "ochrebasin" else Color(0.96, 0.97, 0.92, 1.0)
		"obsidian_badlands":
			mod.color = Color(0.80, 0.85, 0.96, 1.0)
		"glacial_ridge":
			# Crisp cool alpine winter ambient so warm golden hearth & lantern pools radiate strong HD-2D contrast!
			mod.color = Color(0.68, 0.80, 0.96, 1.0)
		"sunken_reef":
			mod.color = Color(0.76, 0.87, 0.92, 1.0)
		"chrono_ossuary":
			mod.color = Color(0.84, 0.79, 0.85, 1.0) if zone.zone_id == "rimwatch_camp" else Color(0.82, 0.79, 0.92, 1.0)
		_:
			mod.color = Color(0.93, 0.94, 0.96, 1.0)

	# Enrich existing streetlamp PointLight2D pools so warm golden/violet/ember light feels truly HD-2D
	if is_instance_valid(zone.ysort_entities):
		var lamp_col := Color(1.0, 0.80, 0.38, 1.0)
		var lamp_energy := 0.82
		var lamp_scale := 1.48
		match habitat:
			"volcanic_caldera":
				lamp_col = Color(1.0, 0.66, 0.24, 1.0)
				lamp_energy = 0.88
				lamp_scale = 1.52
			"amber_canopy":
				lamp_col = Color(1.0, 0.82, 0.36, 1.0)
				lamp_energy = 0.92
				lamp_scale = 1.56
			"chrono_ossuary":
				if zone.zone_id == "rimwatch_camp":
					lamp_col = Color(1.0, 0.74, 0.32, 1.0)
					lamp_energy = 0.90
					lamp_scale = 1.54
				else:
					lamp_col = Color(0.76, 0.68, 1.0, 1.0)
					lamp_energy = 0.84
					lamp_scale = 1.50
			"obsidian_badlands":
				lamp_col = Color(1.0, 0.82, 0.42, 1.0) if zone.zone_id == "sparkcrag_city" else Color(0.56, 0.90, 1.0, 1.0)
				lamp_energy = 0.88
				lamp_scale = 1.50
			"glacial_ridge":
				# Vivid warm amber lantern pools contrasting cleanly against cool glacial snow ambient tint!
				lamp_col = Color(1.0, 0.68, 0.24, 1.0)
				lamp_energy = 1.24
				lamp_scale = 1.72
			"sunken_reef":
				lamp_col = Color(1.0, 0.78, 0.38, 1.0)
				lamp_energy = 0.86
				lamp_scale = 1.50
		for ch in zone.ysort_entities.get_children():
			for sub in ch.get_children():
				if sub is PointLight2D and sub.name != "PulsingBiomeLight":
					var pl := sub as PointLight2D
					pl.color = lamp_col
					pl.energy = lamp_energy * 0.88
					pl.texture_scale = lamp_scale
					pl.position = Vector2(0.0, -14.0)


# ==============================================================================
# 2. UNIFIED ELLIPTICAL CONTACT SHADOWS (Color(0, 0, 0, 0.35))
# ==============================================================================

static func get_soft_shadow_texture() -> ImageTexture:
	if _soft_shadow_tex != null:
		return _soft_shadow_tex
	var w: int = 32
	var h: int = 16
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx: float = float(w) * 0.5 - 0.5
	var cy: float = float(h) * 0.5 - 0.5
	var rx: float = float(w) * 0.46
	var ry: float = float(h) * 0.44
	for y in range(h):
		for x in range(w):
			var nx := (float(x) - cx) / rx
			var ny := (float(y) - cy) / ry
			var d := nx * nx + ny * ny
			if d <= 0.62:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 1.0))
			elif d <= 0.86:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.72))
			elif d <= 1.0:
				# Crisp 1px dithered feathered rim
				if ((x + y) % 2) == 0:
					img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.40))
	_soft_shadow_tex = ImageTexture.create_from_image(img)
	return _soft_shadow_tex


static func ensure_contact_shadow(target: Node2D, width_px: float, height_px: float, y_offset: float = 2.0, alpha: float = 0.35) -> void:
	if target == null or not is_instance_valid(target):
		return
	if target.get_node_or_null("ContactShadow2D") != null or target.get_node_or_null("GroundContactShadow") != null:
		return
	var tex := get_soft_shadow_texture()
	var sh := Sprite2D.new()
	sh.name = "ContactShadow2D"
	sh.texture = tex
	sh.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sh.centered = true
	sh.show_behind_parent = true
	sh.z_index = -1
	sh.position = Vector2(0.0, roundf(y_offset))
	sh.scale = Vector2(maxf(0.25, width_px / 32.0), maxf(0.25, height_px / 16.0))
	sh.modulate = Color(0.0, 0.0, 0.0, clampf(alpha, 0.15, 0.55))
	target.add_child(sh)
	target.move_child(sh, 0)


static func apply_contact_shadows(zone: OverworldZone2D) -> void:
	if zone == null or not is_instance_valid(zone.ysort_entities):
		return
	for ch in zone.ysort_entities.get_children():
		if not (ch is Node2D):
			continue
		var n := ch as Node2D
		# Skip actors that already paint grounded shadows in their own _draw()
		if n is OverworldPlayer or n is OverworldFollowerDinosaur or n is AmbientTownCreature:
			continue
		if n.get_node_or_null("ContactShadow2D") != null or n.get_node_or_null("GroundContactShadow") != null:
			continue
		if n.get_node_or_null("NPCCharacterSprite") != null:
			continue

		if n is OverworldBuilding:
			var b := n as OverworldBuilding
			var sw := clampf(b.footprint_size.x * 1.08, 48.0, 136.0)
			var sh := clampf(b.footprint_size.y * 0.38, 14.0, 32.0)
			ensure_contact_shadow(n, sw, sh, -b.footprint_size.y * 0.08 + 4.0, 0.36)
		elif n is DynamicLoreNPC:
			var dnpc := n as DynamicLoreNPC
			if dnpc.prop_style == "signpost":
				ensure_contact_shadow(n, 22.0, 8.0, 3.0, 0.35)
			elif dnpc.prop_style == "holo_kiosk":
				ensure_contact_shadow(n, 24.0, 9.0, 3.0, 0.35)
			else:
				ensure_contact_shadow(n, 16.0, 7.0, 3.0, 0.35)
		elif n is Sprite2D:
			var sp := n as Sprite2D
			if sp.texture != null:
				var vis_w := clampf(sp.texture.get_size().x * absf(sp.scale.x) * 0.86, 12.0, 44.0)
				var vis_h := clampf(vis_w * 0.38, 6.0, 16.0)
				# Attach shadow at unscaled local space by compensating parent Sprite2D scale!
				var inv_sx := 1.0 / maxf(0.05, absf(sp.scale.x))
				var inv_sy := 1.0 / maxf(0.05, absf(sp.scale.y))
				var sh_node := Sprite2D.new()
				sh_node.name = "ContactShadow2D"
				sh_node.texture = get_soft_shadow_texture()
				sh_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				sh_node.centered = true
				sh_node.show_behind_parent = true
				sh_node.z_index = -1
				sh_node.position = Vector2(0.0, roundf(2.0 * inv_sy))
				sh_node.scale = Vector2((vis_w / 32.0) * inv_sx, (vis_h / 16.0) * inv_sy)
				sh_node.modulate = Color(0.0, 0.0, 0.0, 0.35)
				sp.add_child(sh_node)
				sp.move_child(sh_node, 0)
		else:
			# Streetlamp holders, noticeboards, berry stalls, berry trees, kiosks, benches, etc.
			var cname := n.name.to_lower()
			var has_point_light := false
			for sub in n.get_children():
				if sub is PointLight2D:
					has_point_light = true
					break
			if has_point_light or cname.contains("lamp"):
				ensure_contact_shadow(n, 16.0, 7.0, 2.0, 0.36)
			elif cname.contains("board") or cname.contains("kiosk") or cname.contains("notice"):
				ensure_contact_shadow(n, 36.0, 11.0, 4.0, 0.36)
			elif cname.contains("stall") or cname.contains("bench") or cname.contains("planter"):
				ensure_contact_shadow(n, 38.0, 12.0, 4.0, 0.36)
			elif cname.contains("berry") or cname.contains("tree"):
				ensure_contact_shadow(n, 26.0, 10.0, 3.0, 0.35)
			elif cname.contains("landmark_"):
				ensure_contact_shadow(n, 24.0, 9.0, 2.0, 0.35)


# ==============================================================================
# 3. TILE & EDGE DE-BLOCKING + GROUND MICRO-DETAILS + DAPPLED CANOPY SHADOWS
# ==============================================================================

static func _hash2i(x: int, y: int, salt: int = 0) -> int:
	var n: int = (x * 374761393) ^ (y * 668265263) ^ (salt * 1442695041)
	n = (n ^ (n >> 13)) * 1274126177
	return absi(n ^ (n >> 16))


static func _px_blend(img: Image, x: int, y: int, col: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	if col.a >= 0.99:
		img.set_pixel(x, y, col)
		return
	var dst := img.get_pixel(x, y)
	if dst.a <= 0.01:
		img.set_pixel(x, y, col)
	else:
		var out_a := col.a + dst.a * (1.0 - col.a)
		if out_a > 0.001:
			var out_rgb := (col * col.a + dst * dst.a * (1.0 - col.a)) / out_a
			img.set_pixel(x, y, Color(out_rgb.r, out_rgb.g, out_rgb.b, out_a))


static func _is_road_cell(zone: OverworldZone2D, tx: int, ty: int) -> bool:
	if tx < 0 or ty < 0 or tx >= zone.map_tiles_w or ty >= zone.map_tiles_h:
		return false
	if zone.detail_layer.get_cell_source_id(Vector2i(tx, ty)) == -1:
		return false
	var ac := zone.detail_layer.get_cell_atlas_coords(Vector2i(tx, ty))
	return ac == OverworldZone2D.ATLAS_TILE_ROAD or ac == OverworldZone2D.ATLAS_TILE_SKYBRIDGE or ac == OverworldZone2D.ATLAS_TILE_CONDUIT


static func _is_open_ground_cell(zone: OverworldZone2D, tx: int, ty: int) -> bool:
	if tx < 2 or ty < 2 or tx >= zone.map_tiles_w - 2 or ty >= zone.map_tiles_h - 2:
		return false
	var g_ac := zone.ground_layer.get_cell_atlas_coords(Vector2i(tx, ty))
	if g_ac == OverworldZone2D.ATLAS_TILE_CLIFF or g_ac == OverworldZone2D.ATLAS_TILE_WATER:
		return false
	return zone.detail_layer.get_cell_source_id(Vector2i(tx, ty)) == -1


static func _build_terrain_detail_overlays(zone: OverworldZone2D, polish_root: Node2D, habitat: String) -> void:
	if not is_instance_valid(zone.ground_layer) or not is_instance_valid(zone.detail_layer):
		return
	var ts: int = OverworldZone2D.TILE_SIZE
	var map_w: int = zone.map_tiles_w * ts
	var map_h: int = zone.map_tiles_h * ts
	if map_w <= 0 or map_h <= 0:
		return

	var pal := HabitatLandmarkKit.get_habitat_palette(habitat)
	var ground_a: Color = pal["ground_a"] as Color
	var road_col: Color = pal["road"] as Color
	var grass_col: Color = pal["grass"] as Color
	var accent_col: Color = pal["accent"] as Color

	# Biome-tailored edge & micro-detail tones
	var tuft_dark: Color = ground_a.darkened(0.32)
	var tuft_mid: Color = ground_a.lightened(0.06)
	var tuft_hi: Color = grass_col.lightened(0.24)
	var shoulder_col: Color = road_col.lerp(ground_a, 0.45)
	var pebble_hi: Color = road_col.lightened(0.22)
	var pebble_lo: Color = road_col.darkened(0.34)
	var crack_col: Color = road_col.darkened(0.42)
	var leaf_a: Color = Color("#D49B3A")
	var leaf_b: Color = Color("#A8C84A")

	match habitat:
		"triassic_basin":
			tuft_dark = Color("#1F4724")
			tuft_mid = Color("#346A34")
			tuft_hi = Color("#5CA648")
			shoulder_col = Color("#7A6A46")
			pebble_hi = Color("#B8A57E")
			pebble_lo = Color("#4E422E")
			crack_col = Color("#4C3D28")
			leaf_a = Color("#D8A63C")
			leaf_b = Color("#86C24E")
		"volcanic_caldera":
			tuft_dark = Color("#1F171A")
			tuft_mid = Color("#3D2E32")
			tuft_hi = Color("#5B474B")
			shoulder_col = Color("#32282B")
			pebble_hi = Color("#6C5C5E")
			pebble_lo = Color("#1E1618")
			crack_col = Color("#191215")
			leaf_a = Color("#705B58")
			leaf_b = Color("#B84A1A")
		"chrono_ossuary":
			tuft_dark = Color("#161124")
			tuft_mid = Color("#2D2442")
			tuft_hi = Color("#4B3D6B")
			shoulder_col = Color("#2C2440")
			pebble_hi = Color("#665A82")
			pebble_lo = Color("#181326")
			crack_col = Color("#151022")
			leaf_a = Color("#7D5CA8")
			leaf_b = Color("#A68C5C")
		"amber_canopy":
			tuft_dark = Color("#16381D")
			tuft_mid = Color("#2C5E31")
			tuft_hi = Color("#5AA84B")
			shoulder_col = Color("#5F4B2C")
			leaf_a = Color("#E0B83E")
			leaf_b = Color("#7BC44E")
		"coastal_lagoon":
			if zone.zone_id == "ochrebasin":
				# Warm sandstone-to-ochre canyon quarry path feathering & recessed rock pebbles
				tuft_dark = Color("#7A5230")
				tuft_mid = Color("#B5804A")
				tuft_hi = Color("#E6BE78")
				shoulder_col = Color("#C29258")
				pebble_hi = Color("#E4C58E")
				pebble_lo = Color("#6B4728")
				crack_col = Color("#5A3B22")
				leaf_a = Color("#E6C482")
				leaf_b = Color("#C98348")
			else:
				tuft_dark = Color("#8F7448")
				tuft_mid = Color("#B59763")
				tuft_hi = Color("#E8D6AE")
				shoulder_col = Color("#C2AA7A")
				leaf_a = Color("#E8DFC8")
				leaf_b = Color("#64B8B4")
		"glacial_ridge":
			tuft_dark = Color("#5F84A2")
			tuft_mid = Color("#9EC4DC")
			tuft_hi = Color("#EBF8FF")
			shoulder_col = Color("#86ACC6")
			pebble_hi = Color("#D6EFFC")
			pebble_lo = Color("#486985")
			crack_col = Color("#3F5D78")
			leaf_a = Color("#D6F2FF")
			leaf_b = Color("#79A3C0")
		"obsidian_badlands":
			# Cracked dark storm-basalt edges & metallic gravel flecks for Sparkcrag
			tuft_dark = Color("#121521")
			tuft_mid = Color("#2C334A")
			tuft_hi = Color("#526082")
			shoulder_col = Color("#242B3E")
			pebble_hi = Color("#687696")
			pebble_lo = Color("#141724")
			crack_col = Color("#0E111C")
			leaf_a = Color("#E8AE42")
			leaf_b = Color("#5ACAE8")
		"sunken_reef":
			# Feathered cliffside sea-basalt & coastal lichen shoulders for Drakeperch
			tuft_dark = Color("#18343E")
			tuft_mid = Color("#2F5E66")
			tuft_hi = Color("#54A2A0")
			shoulder_col = Color("#416B74")
			pebble_hi = Color("#7CA0A6")
			pebble_lo = Color("#1C343D")
			crack_col = Color("#142932")
			leaf_a = Color("#56C4BA")
			leaf_b = Color("#B5C8C8")

	var detail_img := Image.create(map_w, map_h, false, Image.FORMAT_RGBA8)
	detail_img.fill(Color(0, 0, 0, 0))

	# Exclude dedicated shader-water basins from generic square border lips so contoured banks sit cleanly
	var cx: int = zone.map_tiles_w / 2
	var cy: int = zone.map_tiles_h / 2
	var uses_contoured_water_shader: bool = (habitat in ["amber_canopy", "glacial_ridge", "sunken_reef"]) or (zone.zone_id == "fernhollow")
	var is_fernhollow_pond := func(tx: int, ty: int) -> bool:
		return zone.zone_id == "fernhollow" and tx >= cx + 6 and tx <= cx + 11 and ty >= cy + 3 and ty <= cy + 8

	for ty in range(2, zone.map_tiles_h - 2):
		for tx in range(2, zone.map_tiles_w - 2):
			if is_fernhollow_pond.call(tx, ty):
				continue
			var ox: int = tx * ts
			var oy: int = ty * ts
			var h: int = _hash2i(tx, ty, 17)

			if _is_road_cell(zone, tx, ty):
				var ac := zone.detail_layer.get_cell_atlas_coords(Vector2i(tx, ty))
				var is_conduit := (ac == OverworldZone2D.ATLAS_TILE_CONDUIT)

				# 1. Soft feathered border transitions where road meets open ground (N / S / W / E)
				var g_n := _is_open_ground_cell(zone, tx, ty - 1)
				var g_s := _is_open_ground_cell(zone, tx, ty + 1)
				var g_w := _is_open_ground_cell(zone, tx - 1, ty)
				var g_e := _is_open_ground_cell(zone, tx + 1, ty)

				if g_n:
					for px in range(ts):
						var eh := _hash2i(ox + px, oy, 31)
						var reach := 1 + (eh % 3)
						for dy in range(reach):
							var c := tuft_mid if dy == 0 else (tuft_hi if ((eh + dy) % 3 == 0) else shoulder_col)
							_px_blend(detail_img, ox + px, oy + dy, c)
						if (eh % 4) == 0:
							_px_blend(detail_img, ox + px, oy + reach, Color(tuft_dark.r, tuft_dark.g, tuft_dark.b, 0.55))
				if g_s:
					for px in range(ts):
						var eh := _hash2i(ox + px, oy + ts - 1, 37)
						var reach := 1 + (eh % 3)
						for dy in range(reach):
							var py := ts - 1 - dy
							var c := tuft_dark if dy == 0 else (tuft_mid if (eh % 2 == 0) else shoulder_col)
							_px_blend(detail_img, ox + px, oy + py, c)
						# Tiny overhanging grass blades poking up over southern road lip
						if (eh % 5) == 0:
							_px_blend(detail_img, ox + px, oy + ts - 1 - reach, tuft_hi)
				if g_w:
					for py in range(ts):
						var eh := _hash2i(ox, oy + py, 41)
						var reach := 1 + (eh % 3)
						for dx in range(reach):
							var c := tuft_mid if dx == 0 else (tuft_hi if ((eh + dx) % 3 == 0) else shoulder_col)
							_px_blend(detail_img, ox + dx, oy + py, c)
						if (eh % 4) == 0:
							_px_blend(detail_img, ox + reach, oy + py, Color(tuft_dark.r, tuft_dark.g, tuft_dark.b, 0.50))
				if g_e:
					for py in range(ts):
						var eh := _hash2i(ox + ts - 1, oy + py, 43)
						var reach := 1 + (eh % 3)
						for dx in range(reach):
							var px := ts - 1 - dx
							var c := tuft_dark if dx == 0 else (tuft_mid if (eh % 2 == 0) else shoulder_col)
							_px_blend(detail_img, ox + px, oy + py, c)
						if (eh % 5) == 0:
							_px_blend(detail_img, ox + ts - 1 - reach, oy + py, tuft_hi)

				# 2. Subtle road weathering: flagstone cracks, mossy joints, ash/dust specks (skip conduit center)
				if not is_conduit:
					if (h % 3) == 0:
						var cx_p := 3 + ((h >> 3) % 10)
						var cy_p := 3 + ((h >> 7) % 10)
						_px_blend(detail_img, ox + cx_p, oy + cy_p, Color(crack_col.r, crack_col.g, crack_col.b, 0.65))
						_px_blend(detail_img, ox + cx_p + 1, oy + cy_p + ((h >> 11) % 2), Color(crack_col.r, crack_col.g, crack_col.b, 0.50))
						if habitat in ["triassic_basin", "amber_canopy"] and (h % 6) == 0:
							_px_blend(detail_img, ox + cx_p, oy + cy_p - 1, Color(tuft_mid.r, tuft_mid.g, tuft_mid.b, 0.72))
					if (h % 5) == 1:
						var sx_p := 2 + ((h >> 5) % 11)
						var sy_p := 2 + ((h >> 9) % 11)
						_px_blend(detail_img, ox + sx_p, oy + sy_p, Color(pebble_hi.r, pebble_hi.g, pebble_hi.b, 0.45))
						_px_blend(detail_img, ox + sx_p + 1, oy + sy_p + 1, Color(pebble_lo.r, pebble_lo.g, pebble_lo.b, 0.42))

			elif _is_open_ground_cell(zone, tx, ty):
				# 3. Ground micro-details breaking up tile repetition organically
				var sub_kind := h % 12
				var mx := 2 + ((h >> 4) % 11)
				var my := 2 + ((h >> 8) % 11)
				match sub_kind:
					0, 1, 2:
						# Multi-pixel organic grass blade / basalt scree / slate cluster
						_px_blend(detail_img, ox + mx, oy + my, tuft_dark)
						_px_blend(detail_img, ox + mx + 1, oy + my, tuft_dark)
						_px_blend(detail_img, ox + mx, oy + my - 1, tuft_mid)
						_px_blend(detail_img, ox + mx + 2, oy + my - 1, tuft_mid)
						_px_blend(detail_img, ox + mx + 1, oy + my - 2, tuft_hi)
					3, 4:
						# Small weathered 3x2 stone pebble / moss clump with 1px bottom shade
						_px_blend(detail_img, ox + mx, oy + my, pebble_hi)
						_px_blend(detail_img, ox + mx + 1, oy + my, pebble_hi.darkened(0.12))
						_px_blend(detail_img, ox + mx + 2, oy + my, pebble_lo)
						_px_blend(detail_img, ox + mx, oy + my + 1, pebble_lo)
						_px_blend(detail_img, ox + mx + 1, oy + my + 1, pebble_lo)
					5:
						# Subtle ground seam / soil patch / volcanic hairline crack
						for d in range(4):
							var dy := 1 if (d >= 2) else 0
							_px_blend(detail_img, ox + mx + d, oy + my + dy, Color(tuft_dark.r, tuft_dark.g, tuft_dark.b, 0.68))
						if habitat == "volcanic_caldera" and (h % 36) == 5:
							# Faint warm ember fleck nestled inside basalt crack
							_px_blend(detail_img, ox + mx + 1, oy + my, Color("#C44412", 0.78))
					6:
						# Fallen amber leaf / ash fleck / violet crystal dust
						_px_blend(detail_img, ox + mx, oy + my, Color(leaf_a.r, leaf_a.g, leaf_a.b, 0.78))
						_px_blend(detail_img, ox + mx + 1, oy + my, Color(leaf_b.r, leaf_b.g, leaf_b.b, 0.72))
						_px_blend(detail_img, ox + mx, oy + my + 1, Color(tuft_dark.r, tuft_dark.g, tuft_dark.b, 0.48))
					7:
						# Soft 5x3 subtle terrain tone patch (moss / worn dirt / ash drift / stone flag)
						for dy in range(3):
							for dx in range(5):
								if (dx == 0 or dx == 4) and (dy == 0 or dy == 2):
									continue
								var pc := tuft_dark if dy == 2 else (tuft_hi if dy == 0 and dx == 2 else tuft_mid)
								_px_blend(detail_img, ox + mx + dx - 2, oy + my + dy - 1, Color(pc.r, pc.g, pc.b, 0.36))
					_:
						pass

				# Extra soft shoulder pebbles on ground tiles directly adjacent to roads!
				if _is_road_cell(zone, tx - 1, ty) or _is_road_cell(zone, tx + 1, ty) or _is_road_cell(zone, tx, ty - 1) or _is_road_cell(zone, tx, ty + 1):
					if (h % 2) == 0:
						var rx_p := 3 + ((h >> 6) % 10)
						var ry_p := 3 + ((h >> 10) % 10)
						_px_blend(detail_img, ox + rx_p, oy + ry_p, Color(shoulder_col.r, shoulder_col.g, shoulder_col.b, 0.65))
						_px_blend(detail_img, ox + rx_p + 1, oy + ry_p, Color(pebble_lo.r, pebble_lo.g, pebble_lo.b, 0.55))

			# 4. Contoured stone/turf bank lip around water/magma tiles (skip habitats rendered by dedicated shader basins!)
			elif (not uses_contoured_water_shader) and zone.ground_layer.get_cell_atlas_coords(Vector2i(tx, ty)) == OverworldZone2D.ATLAS_TILE_WATER:
				var l_n := zone.ground_layer.get_cell_atlas_coords(Vector2i(tx, ty - 1)) != OverworldZone2D.ATLAS_TILE_WATER
				var l_s := zone.ground_layer.get_cell_atlas_coords(Vector2i(tx, ty + 1)) != OverworldZone2D.ATLAS_TILE_WATER
				var l_w := zone.ground_layer.get_cell_atlas_coords(Vector2i(tx - 1, ty)) != OverworldZone2D.ATLAS_TILE_WATER
				var l_e := zone.ground_layer.get_cell_atlas_coords(Vector2i(tx + 1, ty)) != OverworldZone2D.ATLAS_TILE_WATER
				var bank_col := tuft_dark.lerp(shoulder_col, 0.45)
				var lip_hi := tuft_mid
				if l_n:
					for px in range(ts):
						var bh := 2 + (_hash2i(ox + px, oy, 71) % 2)
						for dy in range(bh):
							_px_blend(detail_img, ox + px, oy + dy, lip_hi if dy == 0 else bank_col)
				if l_s:
					for px in range(ts):
						var bh := 2 + (_hash2i(ox + px, oy + ts - 1, 73) % 2)
						for dy in range(bh):
							_px_blend(detail_img, ox + px, oy + ts - 1 - dy, lip_hi if dy == 0 else bank_col)
				if l_w:
					for py in range(ts):
						var bh := 2 + (_hash2i(ox, oy + py, 79) % 2)
						for dx in range(bh):
							_px_blend(detail_img, ox + dx, oy + py, lip_hi if dx == 0 else bank_col)
				if l_e:
					for py in range(ts):
						var bh := 2 + (_hash2i(ox + ts - 1, oy + py, 83) % 2)
						for dx in range(bh):
							_px_blend(detail_img, ox + ts - 1 - dx, oy + py, lip_hi if dx == 0 else bank_col)

	var detail_sp := Sprite2D.new()
	detail_sp.name = "TerrainDeBlockOverlay"
	detail_sp.centered = false
	detail_sp.position = Vector2.ZERO
	detail_sp.z_index = -4
	detail_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	detail_sp.texture = ImageTexture.create_from_image(detail_img)
	polish_root.add_child(detail_sp)

	# 5. Baked atmospheric dappled canopy / clearing lighting overlay (half-res pixel-snapped -> crisp & ultra-fast!)
	_build_dappled_atmosphere_overlay(zone, polish_root, habitat, map_w, map_h)


static func _build_dappled_atmosphere_overlay(zone: OverworldZone2D, polish_root: Node2D, habitat: String, map_w: int, map_h: int) -> void:
	# Smooth half-res atmospheric canopy shadows & subtle vignette (zero coarse checkerboard blocks!)
	var scale_div: int = 2
	var iw: int = maxi(16, map_w / scale_div)
	var ih: int = maxi(16, map_h / scale_div)
	var img := Image.create(iw, ih, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var cx: float = float(iw) * 0.5
	var cy: float = float(ih) * 0.5

	if habitat in ["triassic_basin", "amber_canopy"]:
		# Organic dappled forest canopy shadow pools + gentle sunlit golden clearing pools
		var shadow_col := Color(0.03, 0.12, 0.05, 0.22)
		var sun_col := Color(1.0, 0.95, 0.60, 0.09)
		var shadow_blobs: Array[Vector3] = []
		var sun_blobs: Array[Vector3] = []
		for i in range(18):
			var h := _hash2i(i * 19, zone.zone_id.hash(), 97)
			var bx := float(20 + (h % maxi(1, iw - 40)))
			var by := float(20 + ((h >> 8) % maxi(1, ih - 40)))
			var dist_c := Vector2(bx - cx, by - cy).length()
			if dist_c < 42.0:
				sun_blobs.append(Vector3(bx, by, 26.0 + float((h >> 14) % 16)))
			else:
				shadow_blobs.append(Vector3(bx, by, 24.0 + float((h >> 14) % 22)))
		sun_blobs.append(Vector3(cx, cy, 52.0))
		sun_blobs.append(Vector3(cx - 44.0, cy + 12.0, 32.0))
		sun_blobs.append(Vector3(cx + 52.0, cy - 16.0, 30.0))

		for y in range(ih):
			for x in range(iw):
				var shade_w := 0.0
				for b in shadow_blobs:
					var d := Vector2((float(x) - b.x) / (b.z * 1.25), (float(y) - b.y) / (b.z * 0.85)).length()
					if d < 1.0:
						var s_val := (1.0 - d * d)
						shade_w = maxf(shade_w, s_val * s_val)
				var sun_w := 0.0
				for s in sun_blobs:
					var d2 := Vector2((float(x) - s.x) / (s.z * 1.3), (float(y) - s.y) / (s.z * 0.9)).length()
					if d2 < 1.0:
						var s_val2 := (1.0 - d2 * d2)
						sun_w = maxf(sun_w, s_val2 * s_val2)
				if shade_w > 0.08:
					img.set_pixel(x, y, Color(shadow_col.r, shadow_col.g, shadow_col.b, shadow_col.a * clampf(shade_w, 0.0, 1.0)))
				elif sun_w > 0.10:
					img.set_pixel(x, y, Color(sun_col.r, sun_col.g, sun_col.b, sun_col.a * clampf(sun_w, 0.0, 1.0)))

	elif habitat in ["volcanic_caldera", "chrono_ossuary", "obsidian_badlands"]:
		# Silky smooth outer-rim atmospheric shadow / cliff depth haze + subtle core focal glow
		var is_rimwatch := (zone.zone_id == "rimwatch_camp")
		var rim_col := Color(0.05, 0.02, 0.03, 0.24) if habitat == "volcanic_caldera" else (Color(0.28, 0.24, 0.30, 0.28) if is_rimwatch else Color(0.04, 0.02, 0.09, 0.26))
		var core_col := Color(1.0, 0.44, 0.12, 0.06) if (habitat == "volcanic_caldera" or is_rimwatch) else Color(0.56, 0.36, 0.96, 0.07)
		for y in range(ih):
			for x in range(iw):
				var nx := (float(x) - cx) / maxf(1.0, cx)
				var ny := (float(y) - cy) / maxf(1.0, cy)
				var r := sqrt(nx * nx + ny * ny)
				# Extra soft atmospheric rim haze along northern caldera cliff edge on Rimwatch Camp
				var rim_haze := clampf((0.28 - float(y) / maxf(1.0, float(ih))) / 0.28, 0.0, 1.0) if is_rimwatch else 0.0
				if rim_haze > 0.02:
					var h_a := rim_haze * rim_haze * 0.24
					img.set_pixel(x, y, Color(0.58, 0.48, 0.46, h_a))
				elif r > 0.56:
					var t := clampf((r - 0.56) / 0.54, 0.0, 1.0)
					var smooth_t := t * t * (3.0 - 2.0 * t)
					img.set_pixel(x, y, Color(rim_col.r, rim_col.g, rim_col.b, rim_col.a * smooth_t))
				elif r < 0.34:
					var ct := clampf(1.0 - (r / 0.34), 0.0, 1.0)
					img.set_pixel(x, y, Color(core_col.r, core_col.g, core_col.b, core_col.a * ct))

	elif habitat == "coastal_lagoon":
		# Ochrebasin: warm canyon rim-light + recessed terracotta rock-shadow gradient along quarry edges
		var shadow_c := Color(0.26, 0.14, 0.06, 0.24) if zone.zone_id == "ochrebasin" else Color(0.08, 0.18, 0.24, 0.16)
		var rim_sun := Color(1.0, 0.84, 0.46, 0.12)
		for y in range(ih):
			for x in range(iw):
				var nx := (float(x) - cx) / maxf(1.0, cx)
				var ny := (float(y) - cy) / maxf(1.0, cy)
				var r := sqrt(nx * nx + ny * ny)
				if r > 0.58:
					var t := clampf((r - 0.58) / 0.48, 0.0, 1.0)
					var smooth_t := t * t * (3.0 - 2.0 * t)
					img.set_pixel(x, y, Color(shadow_c.r, shadow_c.g, shadow_c.b, shadow_c.a * smooth_t))
				elif nx < 0.15 and ny < 0.15:
					var sun_t := clampf(1.0 - Vector2(nx + 0.35, ny + 0.35).length() * 1.1, 0.0, 1.0)
					if sun_t > 0.05:
						img.set_pixel(x, y, Color(rim_sun.r, rim_sun.g, rim_sun.b, rim_sun.a * sun_t))

	elif habitat == "glacial_ridge":
		# Cool blue-slate alpine snowbank shadow framing the outer glacial ridge
		for y in range(ih):
			for x in range(iw):
				var nx := (float(x) - cx) / maxf(1.0, cx)
				var ny := (float(y) - cy) / maxf(1.0, cy)
				var r := sqrt(nx * nx + ny * ny)
				if r > 0.56:
					var t := clampf((r - 0.56) / 0.50, 0.0, 1.0)
					var smooth_t := t * t * (3.0 - 2.0 * t)
					img.set_pixel(x, y, Color(0.16, 0.28, 0.44, 0.24 * smooth_t))

	elif habitat == "sunken_reef":
		# Drakeperch: soft atmospheric sea-cliff depth haze along the northern & outer cliffside rims!
		for y in range(ih):
			for x in range(iw):
				var nx := (float(x) - cx) / maxf(1.0, cx)
				var ny := (float(y) - cy) / maxf(1.0, cy)
				var r := sqrt(nx * nx + ny * ny)
				var north_haze := clampf((0.36 - float(y) / maxf(1.0, float(ih))) / 0.36, 0.0, 1.0)
				if north_haze > 0.02:
					img.set_pixel(x, y, Color(0.68, 0.88, 0.94, north_haze * north_haze * 0.30))
				elif r > 0.56:
					var t := clampf((r - 0.56) / 0.48, 0.0, 1.0)
					var smooth_t := t * t * (3.0 - 2.0 * t)
					img.set_pixel(x, y, Color(0.09, 0.20, 0.28, 0.26 * smooth_t))

	var dapple_sp := Sprite2D.new()
	dapple_sp.name = "DappledAtmosphereOverlay"
	dapple_sp.centered = false
	dapple_sp.position = Vector2.ZERO
	dapple_sp.scale = Vector2(float(scale_div), float(scale_div))
	dapple_sp.z_index = -3
	dapple_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dapple_sp.texture = ImageTexture.create_from_image(img)
	polish_root.add_child(dapple_sp)


# ==============================================================================
# 4A. FERNHOLLOW (TRIASSIC BASIN): CONTOURED SHORELINE POND, SHADED PIER & CYCADS
# ==============================================================================

static func _enhance_triassic_basin(zone: OverworldZone2D, polish_root: Node2D) -> void:
	var ts: int = OverworldZone2D.TILE_SIZE
	var cx: int = zone.map_tiles_w / 2
	var cy: int = zone.map_tiles_h / 2

	# 1. Contoured Shoreline Pond & Shaded Wooden Pier in Fernhollow SE meadow
	if zone.zone_id == "fernhollow":
		var x0: int = cx + 7
		var x1: int = mini(zone.map_tiles_w - 3, cx + 11) - 1
		var y0: int = cy + 4
		var y1: int = mini(zone.map_tiles_h - 3, cy + 8) - 1
		var bridge_ty: int = clampi(cy + 5, 3, zone.map_tiles_h - 4)
		if x1 >= x0 and y1 >= y0:
			_build_fernhollow_contoured_pond_and_pier(zone, polish_root, x0, y0, x1, y1, bridge_ty, ts)

	# 2. Extra layered cycad frond clusters framing Fernhollow's clearings & pond bank
	var cx_px: float = float(cx * ts)
	var cy_px: float = float(cy * ts)
	var cycad_spots: Array[Vector2] = [
		Vector2(cx_px - 108.0, cy_px - 42.0),
		Vector2(cx_px + 106.0, cy_px + 38.0),
		Vector2(cx_px + 178.0, cy_px + 54.0),
		Vector2(cx_px - 120.0, cy_px + 72.0),
		Vector2(cx_px + 46.0, cy_px - 62.0),
	]
	for spot in cycad_spots:
		var p := spot.round()
		var tc := Vector2i(int(p.x / float(ts)), int(p.y / float(ts)))
		if _is_open_ground_cell(zone, tc.x, tc.y) and zone._is_prop_spot_clear(p, 20.0):
			HabitatLandmarkKit.spawn_landmark(zone.ysort_entities, "cycad_frond_cluster", p, false, Vector2.ZERO, 2.0, 0)


static func _build_fernhollow_contoured_pond_and_pier(
	zone: OverworldZone2D,
	polish_root: Node2D,
	x0: int,
	y0: int,
	x1: int,
	y1: int,
	bridge_ty: int,
	ts: int
) -> void:
	# Expand canvas by 8px on all sides so organic grass/sand banks completely cover the rectangular tile edges!
	var pad: int = 8
	var inner_w: int = (x1 - x0 + 1) * ts
	var inner_h: int = (y1 - y0 + 1) * ts
	var w: int = inner_w + pad * 2
	var h: int = inner_h + pad * 2
	var origin_px := Vector2(float(x0 * ts - pad), float(y0 * ts - pad))

	var bank_img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	bank_img.fill(Color(0, 0, 0, 0))
	var water_mask_img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	water_mask_img.fill(Color(0, 0, 0, 0))
	var pier_img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	pier_img.fill(Color(0, 0, 0, 0))

	var center_x: float = float(w) * 0.5
	var center_y: float = float(h) * 0.5
	var rx: float = float(inner_w) * 0.52
	var ry: float = float(inner_h) * 0.52
	var bridge_y0: int = pad + (bridge_ty - y0) * ts
	var bridge_y1: int = bridge_y0 + ts - 1

	var grass_outer := Color("#366339")
	var grass_rim_hi := Color("#4D8C42")
	var grass_rim_lo := Color("#234B26")
	var sand_hi := Color("#C9B07C")
	var sand_mid := Color("#A38858")
	var sand_wet := Color("#74613E")

	# 1. Paint contoured organic grass/sand bank & water depth/foam/shadow mask
	for y in range(h):
		for x in range(w):
			var dx: float = (float(x) - center_x) / rx
			var dy: float = (float(y) - center_y) / ry
			var ang: float = atan2(dy, dx)
			# Organic gentle shoreline wobble (rounded cove silhouette!)
			var wobble: float = 0.065 * sin(ang * 3.0 + 0.6) + 0.045 * cos(ang * 5.0 - 0.8)
			# Superellipse p=2.8 keeps broad water fill inside collider bounds while softly rounding all 4 corners!
			var d_super: float = pow(pow(absf(dx), 2.8) + pow(absf(dy), 2.8), 1.0 / 2.8) + wobble

			if d_super <= 0.94:
				# Water pixel! Encode depth (R), foam band (G), cast overhang shadow (B)
				var depth: float = clampf((0.94 - d_super) / 0.52, 0.0, 1.0)
				var foam: float = clampf(1.0 - absf(d_super - 0.87) / 0.085, 0.0, 1.0)
				var cast_shade: float = 0.0
				# North shoreline overhang shadow
				if dy < 0.0 and d_super > 0.78:
					cast_shade = maxf(cast_shade, 0.65)
				# Bridge deck cast shadow onto the water directly under & south of the wooden pier!
				if x >= pad - 2 and x <= w - pad + 1 and y >= bridge_y0 + 1 and y <= bridge_y1 + 5:
					cast_shade = maxf(cast_shade, 0.85 if y <= bridge_y1 + 3 else 0.45)
				water_mask_img.set_pixel(x, y, Color(depth, foam, cast_shade, 1.0))
			elif d_super <= 1.04:
				# Wet sandy shoreline lip
				var is_top := dy < 0.1
				var sh_c := sand_wet if d_super < 0.98 else (sand_hi if is_top else sand_mid)
				if ((x * 7 + y * 13) % 11) == 0:
					sh_c = sand_wet.darkened(0.15)
				bank_img.set_pixel(x, y, sh_c)
			elif d_super <= 1.15:
				# Tufted grassy shoreline overhang framing the sandbank
				var edge_h := _hash2i(x, y, 109)
				if d_super <= 1.10 or (edge_h % 2) == 0:
					var gc := grass_rim_lo if dy > 0.25 else (grass_rim_hi if (edge_h % 3) == 0 else grass_outer)
					bank_img.set_pixel(x, y, gc)
			else:
				# Cover any exposed square blue water tile corners cleanly with natural meadow grass!
				var in_raw_tile := (x >= pad and x < w - pad and y >= pad and y < h - pad)
				if in_raw_tile:
					var gh := _hash2i(x, y, 113)
					var gcol := grass_outer if (gh % 5 != 0) else (grass_rim_hi if (gh % 10 == 0) else grass_rim_lo)
					bank_img.set_pixel(x, y, gcol)

	# Add a few pixel lily pads & smooth shore stones along the water rim for storybook charm
	for lp: Vector2i in [Vector2i(pad + 12, pad + 9), Vector2i(pad + 48, pad + 48), Vector2i(pad + 20, pad + 52)]:
		for ly in range(-2, 3):
			for lx in range(-3, 4):
				if lx * lx * 0.45 + ly * ly <= 3.6 and not (lx == 2 and ly == 0):
					var lcol := Color("#3D9646") if ly <= 0 else Color("#23662F")
					_px_blend(pier_img, lp.x + lx, lp.y + ly, lcol)
		_px_blend(pier_img, lp.x - 1, lp.y - 1, Color("#76C864"))
	# Tiny pink lotus bud on one lily pad
	_px_blend(pier_img, pad + 48, pad + 47, Color("#F6B2C8"))
	_px_blend(pier_img, pad + 48, pad + 46, Color("#FFF0F5"))

	# 2. Paint the Shaded Wooden Pier / Footbridge with pilings, water foam rings & plank grain
	var wood_outline := Color("#2F1E12")
	var wood_dark := Color("#5A3B22")
	var wood_mid := Color("#855A34")
	var wood_hi := Color("#AF7E4D")
	var wood_plank_gap := Color("#3D2716")
	var iron_nail := Color("#363136")

	var pier_x0: int = pad - 3
	var pier_x1: int = w - pad + 2

	# Sturdy dark timber pilings dipping below the pier into white water-foam ripples
	for post_x: int in [pier_x0 + 4, pier_x0 + 22, pier_x0 + 40, pier_x1 - 5]:
		# Piling submerged shaft (south side visible below pier deck)
		for py_s in range(bridge_y1 + 1, mini(h - 2, bridge_y1 + 7)):
			for px_s in range(post_x - 1, post_x + 2):
				var pcol := wood_outline if (px_s == post_x - 1 or py_s >= bridge_y1 + 5) else wood_dark
				pier_img.set_pixel(px_s, py_s, pcol)
		# Crisp white pixel foam ring around piling water entry
		for fx in range(post_x - 3, post_x + 4):
			if absf(float(fx - post_x)) >= 1.5:
				_px_blend(pier_img, fx, bridge_y1 + 6, Color("#D8F8FF", 0.85))
		_px_blend(pier_img, post_x - 1, bridge_y1 + 7, Color("#9AE6F5", 0.72))
		_px_blend(pier_img, post_x + 1, bridge_y1 + 7, Color("#9AE6F5", 0.72))

	# Weathered horizontal/vertical cedar deck planks with top sunlight rim and bottom bevel shadow
	for px in range(pier_x0, pier_x1 + 1):
		var is_plank_seam := ((px - pier_x0) % 5 == 0)
		var plank_var := (_hash2i(px / 5, 3, 127) % 3) - 1
		for py in range(bridge_y0, bridge_y1 + 1):
			var c: Color
			if py == bridge_y0 or py == bridge_y1:
				c = wood_outline
			elif py == bridge_y0 + 1:
				c = wood_hi if not is_plank_seam else wood_dark
			elif py == bridge_y1 - 1:
				c = wood_dark
			elif is_plank_seam:
				c = wood_plank_gap
			else:
				c = wood_mid
				if plank_var > 0:
					c = wood_mid.lightened(0.08)
				elif plank_var < 0:
					c = wood_mid.darkened(0.08)
				if ((px + py * 3) % 9) == 0:
					c = c.darkened(0.09)
			pier_img.set_pixel(px, py, c)
		# Iron nails pinning planks onto north & south stringer beams
		if ((px - pier_x0) % 5 == 2):
			pier_img.set_pixel(px, bridge_y0 + 2, iron_nail)
			pier_img.set_pixel(px, bridge_y1 - 2, iron_nail)

	# Corner/mid bollard posts crowning the pier deck edges + weathered stone abutment slabs at both ends
	for end_x: int in [pier_x0 - 2, pier_x1 + 1]:
		for py_a in range(bridge_y0 + 1, bridge_y1):
			for px_a in range(end_x, end_x + 2):
				if px_a >= 0 and px_a < w:
					var ac := Color("#8B8376") if py_a < bridge_y0 + 4 else (Color("#5C564C") if py_a > bridge_y1 - 4 else Color("#736C60"))
					_px_blend(pier_img, px_a, py_a, ac)
	for post_x: int in [pier_x0 + 4, pier_x0 + 22, pier_x0 + 40, pier_x1 - 5]:
		for py_p in range(bridge_y0 - 2, bridge_y0 + 2):
			for px_p in range(post_x - 1, post_x + 2):
				var bc := wood_hi if py_p == bridge_y0 - 2 else (wood_mid if px_p == post_x else wood_outline)
				_px_blend(pier_img, px_p, py_p, bc)
		for py_p2 in range(bridge_y1 - 1, bridge_y1 + 2):
			for px_p2 in range(post_x - 1, post_x + 2):
				var bc2 := wood_hi if py_p2 == bridge_y1 - 1 else (wood_dark if px_p2 == post_x else wood_outline)
				_px_blend(pier_img, px_p2, py_p2, bc2)

	# Mount contoured bank sprite
	var bank_sp := Sprite2D.new()
	bank_sp.name = "FernhollowContouredBank"
	bank_sp.centered = false
	bank_sp.position = origin_px.round()
	bank_sp.z_index = -4
	bank_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bank_sp.texture = ImageTexture.create_from_image(bank_img)
	polish_root.add_child(bank_sp)

	# Mount animated pixel-ripple shader water sprite
	var water_sp := Sprite2D.new()
	water_sp.name = "FernhollowShaderWater"
	water_sp.centered = false
	water_sp.position = origin_px.round()
	water_sp.z_index = -4
	water_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	water_sp.texture = ImageTexture.create_from_image(water_mask_img)
	var sh_res := _get_water_shader()
	if sh_res != null:
		var smat := ShaderMaterial.new()
		smat.shader = sh_res
		smat.set_shader_parameter("shallow_color", Color("#34A9BF"))
		smat.set_shader_parameter("deep_color", Color("#195980"))
		smat.set_shader_parameter("foam_color", Color(0.88, 0.98, 1.0, 0.90))
		smat.set_shader_parameter("glint_color", Color(0.76, 0.96, 1.0, 0.65))
		smat.set_shader_parameter("pixel_size", Vector2(float(w), float(h)))
		water_sp.material = smat
	polish_root.add_child(water_sp)

	# Mount shaded wooden pier & lily pad overlay right above the water
	var pier_sp := Sprite2D.new()
	pier_sp.name = "FernhollowShadedPier"
	pier_sp.centered = false
	pier_sp.position = origin_px.round()
	pier_sp.z_index = -3
	pier_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pier_sp.texture = ImageTexture.create_from_image(pier_img)
	polish_root.add_child(pier_sp)


static func _get_water_shader() -> Shader:
	if _water_shader_res != null:
		return _water_shader_res
	if ResourceLoader.exists(WATER_SHADER_PATH):
		_water_shader_res = ResourceLoader.load(WATER_SHADER_PATH) as Shader
	return _water_shader_res


# ==============================================================================
# 4B. ASHCRADLE (VOLCANIC CALDERA): PULSING MAGMA FISSURE LIGHTS, BRAZIERS & STEAM
# ==============================================================================

static func _enhance_volcanic_caldera(zone: OverworldZone2D, polish_root: Node2D) -> void:
	var ts: float = float(OverworldZone2D.TILE_SIZE)

	# 1. Cluster adjacent magma fissure conduit tiles and spawn pulsing warm orange-red PointLight2Ds
	var visited: Dictionary = {}
	var fissure_centers: Array[Vector2] = []
	for cell in zone.detail_layer.get_used_cells():
		if visited.has(cell):
			continue
		if zone.detail_layer.get_cell_atlas_coords(cell) != OverworldZone2D.ATLAS_TILE_CONDUIT:
			continue
		# BFS cluster connected conduit tiles so each 2-tile fissure gets one clean centered light
		var queue: Array[Vector2i] = [cell]
		visited[cell] = true
		var sum_pos := Vector2.ZERO
		var count: int = 0
		while not queue.is_empty():
			var cur: Vector2i = queue.pop_front()
			sum_pos += Vector2((float(cur.x) + 0.5) * ts, (float(cur.y) + 0.5) * ts)
			count += 1
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nxt: Vector2i = cur + d
				if not visited.has(nxt) and zone.detail_layer.get_cell_source_id(nxt) != -1:
					if zone.detail_layer.get_cell_atlas_coords(nxt) == OverworldZone2D.ATLAS_TILE_CONDUIT:
						visited[nxt] = true
						queue.append(nxt)
		if count > 0:
			fissure_centers.append((sum_pos / float(count)).round())

	var idx: int = 0
	for fc in fissure_centers:
		_spawn_pulsing_light(
			polish_root,
			"MagmaFissureLight_%d" % idx,
			fc,
			Color(1.0, 0.38, 0.08, 1.0),
			0.58,
			0.92,
			1.55,
			2.6,
			float(idx) * 1.35
		)
		# Subtle warm molten glow halo nestled over the recessed fissure
		var halo := AnimatedBiomeProp.new()
		halo.prop_kind = "warm_window_halo"
		halo.position = fc
		halo.glow_radius_px = 18.0
		halo.glow_strength = 0.18
		halo.glow_color = Color("#FF5A12")
		halo.z_index = -2
		polish_root.add_child(halo)
		idx += 1

	# 2. Enhance every warden_brazier & magma_vent landmark with balanced warm lights, halos & vent steam wisps
	if is_instance_valid(zone.ysort_entities):
		var b_idx: int = 0
		for ch in zone.ysort_entities.get_children():
			if not (ch is Node2D):
				continue
			var n := ch as Node2D
			var nm := n.name.to_lower()
			if nm.contains("warden_brazier"):
				_spawn_pulsing_light(
					polish_root,
					"BrazierLight_%d" % b_idx,
					(n.position + Vector2(0.0, -18.0)).round(),
					Color(1.0, 0.56, 0.16, 1.0),
					0.46,
					0.72,
					1.48,
					4.0,
					float(b_idx) * 1.7
				)
				var bhalo := AnimatedBiomeProp.new()
				bhalo.prop_kind = "warm_window_halo"
				bhalo.position = (n.position + Vector2(0.0, -21.0)).round()
				bhalo.glow_radius_px = 15.0
				bhalo.glow_strength = 0.22
				bhalo.glow_color = Color("#FF8822")
				bhalo.z_index = 4
				polish_root.add_child(bhalo)
				b_idx += 1
			elif nm.contains("magma_vent"):
				_spawn_pulsing_light(
					polish_root,
					"VentLight_%d" % b_idx,
					(n.position + Vector2(0.0, -6.0)).round(),
					Color(1.0, 0.34, 0.08, 1.0),
					0.44,
					0.74,
					1.30,
					2.9,
					float(b_idx) * 1.1
				)
				# Subtle geothermal steam/ash wisp rising from volcanic vent
				var steam := AnimatedBiomeProp.new()
				steam.prop_kind = "hot_spring_steam"
				steam.position = (n.position + Vector2(0.0, -10.0)).round()
				steam.prop_scale = 0.72
				steam.modulate = Color(0.86, 0.74, 0.68, 0.58)
				polish_root.add_child(steam)
				b_idx += 1


# ==============================================================================
# 4C. GEYSERWIND HALL (CHRONO-OSSUARY): ROTATING CHRONO-RIFT PORTAL & CRYSTAL GLOWS
# ==============================================================================

static func _enhance_chrono_ossuary(zone: OverworldZone2D, polish_root: Node2D) -> void:
	# Rimwatch Camp is the Caldera Rim expedition camp (central campfire + flickering braziers, NOT a Chrono-Rift portal!)
	if zone.zone_id == "rimwatch_camp":
		if is_instance_valid(zone.ysort_entities):
			var b_idx: int = 0
			for ch in zone.ysort_entities.get_children():
				if ch is Node2D and ch.name.to_lower().contains("warden_brazier"):
					var n := ch as Node2D
					_spawn_pulsing_light(
						polish_root,
						"RimwatchBrazierLight_%d" % b_idx,
						(n.position + Vector2(0.0, -18.0)).round(),
						Color(1.0, 0.58, 0.18, 1.0),
						0.50,
						0.80,
						1.52,
						3.8,
						float(b_idx) * 1.4
					)
					var bhalo := AnimatedBiomeProp.new()
					bhalo.prop_kind = "warm_window_halo"
					bhalo.position = (n.position + Vector2(0.0, -21.0)).round()
					bhalo.glow_radius_px = 16.0
					bhalo.glow_strength = 0.22
					bhalo.glow_color = Color("#FF8A24")
					bhalo.z_index = 4
					polish_root.add_child(bhalo)
					b_idx += 1
		return

	# 1. Mount layered rotating Chrono-Rift portal vortex centered directly on chrono_rift_pad's visual dais!
	#    (chrono_rift_pad sprite is 38x26 with offset.y = -13, so visual center sits 13px above node origin)
	var pad_pos := Vector2(roundf(zone.get_map_pixel_size().x * 0.5), roundf(zone.get_map_pixel_size().y * 0.5 + 36.0))
	for ch in zone.get_children():
		if ch is Node2D and ch.name.to_lower().contains("chrono_rift_pad"):
			pad_pos = (ch as Node2D).position.round()
			break
	var portal_center := (pad_pos + Vector2(0.0, -13.0)).round()

	var portal := _ChronoPortalVortex2D.new()
	portal.name = "ChronoRiftPortalVortex"
	portal.position = portal_center
	portal.z_index = -2
	polish_root.add_child(portal)

	_spawn_pulsing_light(
		polish_root,
		"ChronoPortalLight",
		portal_center,
		Color(0.66, 0.50, 1.0, 1.0),
		0.62,
		0.92,
		1.78,
		2.2,
		0.0
	)

	# 2. Give every floating_time_shard & accord_obelisk soft violet/amber PointLight2Ds + glowing halos
	if is_instance_valid(zone.ysort_entities):
		var c_idx: int = 0
		for ch in zone.ysort_entities.get_children():
			if not (ch is Node2D):
				continue
			var n := ch as Node2D
			var nm := n.name.to_lower()
			if nm.contains("floating_time_shard"):
				var is_gold := (c_idx % 2 == 1)
				var col := Color(0.98, 0.76, 0.34, 1.0) if is_gold else Color(0.68, 0.44, 1.0, 1.0)
				_spawn_pulsing_light(
					polish_root,
					"TimeShardLight_%d" % c_idx,
					(n.position + Vector2(0.0, -14.0)).round(),
					col,
					0.36,
					0.58,
					1.12,
					2.8,
					float(c_idx) * 1.4
				)
				var chalo := AnimatedBiomeProp.new()
				chalo.prop_kind = "warm_window_halo"
				chalo.position = (n.position + Vector2(0.0, -16.0)).round()
				chalo.glow_radius_px = 14.0
				chalo.glow_strength = 0.18
				chalo.glow_color = col
				chalo.z_index = 4
				polish_root.add_child(chalo)
				c_idx += 1
			elif nm.contains("accord_obelisk"):
				_spawn_pulsing_light(
					polish_root,
					"ObeliskLight_%d" % c_idx,
					(n.position + Vector2(0.0, -18.0)).round(),
					Color(0.42, 0.86, 1.0, 1.0),
					0.32,
					0.50,
					0.95,
					1.9,
					float(c_idx) * 1.1
				)
				c_idx += 1


# ==============================================================================
# 4D. BOGSTILT, FROSTHEARTH, SPARKCRAG, OCHREBASIN & DRAKEPERCH UPGRADES
# ==============================================================================

static func _enhance_amber_canopy_lights(zone: OverworldZone2D, polish_root: Node2D) -> void:
	# 1. Contoured murky marsh water banks with animated ripple/lilypad foam & wooden stilt pilings!
	var basin_centers := _build_all_contoured_water_basins(zone, polish_root, "bogstilt_marsh")

	# 2. Warm golden lantern pools & additive halos on Bogstilt's wooden stilt sap_lantern_posts
	if is_instance_valid(zone.ysort_entities):
		var idx: int = 0
		for ch in zone.ysort_entities.get_children():
			if ch is Node2D and ch.name.to_lower().contains("sap_lantern_post"):
				var lpos := ((ch as Node2D).position + Vector2(3.0, -18.0)).round()
				_spawn_pulsing_light(
					polish_root,
					"SapLanternLight_%d" % idx,
					lpos,
					Color(1.0, 0.80, 0.34, 1.0),
					0.68,
					0.96,
					1.52,
					2.4,
					float(idx) * 1.2
				)
				var lhalo := AnimatedBiomeProp.new()
				lhalo.prop_kind = "warm_window_halo"
				lhalo.position = lpos
				lhalo.glow_radius_px = 17.0
				lhalo.glow_strength = 0.24
				lhalo.glow_color = Color("#FFCA42")
				lhalo.z_index = 4
				polish_root.add_child(lhalo)
				idx += 1

	# 3. Drifting fireflies, gentle marsh mist & soft moss-green reed clusters along marsh banks
	var ts: int = OverworldZone2D.TILE_SIZE
	for bc in basin_centers:
		var ff := AnimatedBiomeProp.new()
		ff.prop_kind = "marsh_fireflies"
		ff.position = bc.round()
		polish_root.add_child(ff)
		var mist := AnimatedBiomeProp.new()
		mist.prop_kind = "hot_spring_steam"
		mist.position = (bc + Vector2(0.0, 4.0)).round()
		mist.prop_scale = 0.95
		mist.modulate = Color(0.84, 0.94, 0.80, 0.36)
		polish_root.add_child(mist)
		# Place a swaying moss-green marsh reed cluster cleanly on an open dry bank tile beside each pool
		for off: Vector2 in [Vector2(-44.0, -14.0), Vector2(44.0, 12.0), Vector2(0.0, -38.0)]:
			var rp := (bc + off).round()
			var tc := Vector2i(int(rp.x / float(ts)), int(rp.y / float(ts)))
			if _is_open_ground_cell(zone, tc.x, tc.y) and zone._is_prop_spot_clear(rp, 20.0):
				HabitatLandmarkKit.spawn_landmark(zone.ysort_entities, "marsh_reed_cluster", rp, false, Vector2.ZERO, 2.0, 0)
				break


static func _enhance_obsidian_badlands_lights(zone: OverworldZone2D, polish_root: Node2D) -> void:
	# Sparkcrag: subtle electric-amber + cyan storm-glass glow around rods, crystals & wind-wheels
	if not is_instance_valid(zone.ysort_entities):
		return
	var idx: int = 0
	for ch in zone.ysort_entities.get_children():
		if not (ch is Node2D):
			continue
		var n := ch as Node2D
		var nm := n.name.to_lower()
		if nm.contains("storm_lightning_rod"):
			var is_amber := (idx % 2 == 1)
			var col := Color(1.0, 0.72, 0.24, 1.0) if is_amber else Color(0.42, 0.88, 1.0, 1.0)
			_spawn_pulsing_light(
				polish_root,
				"StormRodLight_%d" % idx,
				(n.position + Vector2(0.0, -24.0)).round(),
				col,
				0.58,
				0.96,
				1.38,
				4.8,
				float(idx) * 1.6
			)
			var rhalo := AnimatedBiomeProp.new()
			rhalo.prop_kind = "warm_window_halo"
			rhalo.position = (n.position + Vector2(0.0, -26.0)).round()
			rhalo.glow_radius_px = 16.0
			rhalo.glow_strength = 0.22
			rhalo.glow_color = col
			rhalo.z_index = 4
			polish_root.add_child(rhalo)
			idx += 1
		elif nm.contains("dark_glass_spire"):
			_spawn_pulsing_light(
				polish_root,
				"DarkGlassLight_%d" % idx,
				(n.position + Vector2(0.0, -16.0)).round(),
				Color(0.98, 0.72, 0.28, 1.0),
				0.34,
				0.56,
				1.05,
				2.6,
				float(idx) * 1.1
			)
			idx += 1
		elif ch is AnimatedBiomeProp:
			var abp := ch as AnimatedBiomeProp
			if abp.prop_kind == "wind_wheel":
				_spawn_pulsing_light(
					polish_root,
					"WindWheelAmberLight_%d" % idx,
					(n.position + Vector2(0.0, -22.0)).round(),
					Color(1.0, 0.74, 0.26, 1.0),
					0.54,
					0.82,
					1.42,
					2.8,
					float(idx) * 1.2
				)
				idx += 1
			elif abp.prop_kind == "storm_glass_glint":
				_spawn_pulsing_light(
					polish_root,
					"StormGlassGlow_%d" % idx,
					(n.position + Vector2(0.0, -12.0)).round(),
					Color(0.56, 0.90, 1.0, 1.0),
					0.58,
					0.92,
					1.32,
					3.8,
					float(idx) * 1.5
				)
				idx += 1


static func _enhance_glacial_ridge_lights(zone: OverworldZone2D, polish_root: Node2D) -> void:
	# 1. Contoured steaming alpine geothermal pools with snowy blue-slate banks!
	var basin_centers := _build_all_contoured_water_basins(zone, polish_root, "frosthearth_spring")
	var s_idx: int = 0
	for bc in basin_centers:
		_spawn_pulsing_light(
			polish_root,
			"AlpinePoolLight_%d" % s_idx,
			bc.round(),
			Color(0.40, 0.90, 1.0, 1.0),
			0.42,
			0.66,
			1.45,
			1.9,
			float(s_idx) * 1.3
		)
		var steam := AnimatedBiomeProp.new()
		steam.prop_kind = "hot_spring_steam"
		steam.position = (bc + Vector2(0.0, -4.0)).round()
		steam.prop_scale = 0.95
		polish_root.add_child(steam)
		s_idx += 1

	# 2. Warm hearth / shelter & geothermal spring lights contrasting against cool snow tint
	if is_instance_valid(zone.ysort_entities):
		var idx: int = 0
		for ch in zone.ysort_entities.get_children():
			if not (ch is Node2D):
				continue
			var nm := ch.name.to_lower()
			if nm.contains("geothermal_spring"):
				var gp := ((ch as Node2D).position + Vector2(0.0, -6.0)).round()
				_spawn_pulsing_light(
					polish_root,
					"ThermalSpringLight_%d" % idx,
					gp,
					Color(0.38, 0.90, 0.98, 1.0),
					0.48,
					0.74,
					1.28,
					1.8,
					float(idx) * 1.3
				)
				var sp_steam := AnimatedBiomeProp.new()
				sp_steam.prop_kind = "hot_spring_steam"
				sp_steam.position = (gp + Vector2(0.0, -6.0)).round()
				sp_steam.prop_scale = 0.72
				polish_root.add_child(sp_steam)
				idx += 1
			elif nm.contains("hearth_shelter"):
				var hp := ((ch as Node2D).position + Vector2(0.0, -8.0)).round()
				_spawn_pulsing_light(
					polish_root,
					"HearthShelterLight_%d" % idx,
					hp,
					Color(1.0, 0.58, 0.18, 1.0),
					0.84,
					1.12,
					1.74,
					3.6,
					0.5
				)
				var hhalo := AnimatedBiomeProp.new()
				hhalo.prop_kind = "warm_window_halo"
				hhalo.position = hp
				hhalo.glow_radius_px = 22.0
				hhalo.glow_strength = 0.26
				hhalo.glow_color = Color("#FF8824")
				hhalo.z_index = 4
				polish_root.add_child(hhalo)
				idx += 1
			elif nm.contains("ice_crystal_pillar"):
				_spawn_pulsing_light(
					polish_root,
					"IcePillarGlow_%d" % idx,
					((ch as Node2D).position + Vector2(0.0, -16.0)).round(),
					Color(0.54, 0.88, 1.0, 1.0),
					0.28,
					0.46,
					0.96,
					2.1,
					float(idx) * 0.9
				)
				idx += 1

	# 3. Snow-laden prehistoric pine clusters with soft blue-slate outlines framing Frosthearth clearings
	var ts: int = OverworldZone2D.TILE_SIZE
	var cx_px: float = float(zone.map_tiles_w / 2 * ts)
	var cy_px: float = float(zone.map_tiles_h / 2 * ts)
	for spot: Vector2 in [
		Vector2(cx_px - 116.0, cy_px - 22.0),
		Vector2(cx_px + 116.0, cy_px - 22.0),
		Vector2(cx_px - 122.0, cy_px + 78.0),
		Vector2(cx_px + 132.0, cy_px + 82.0),
	]:
		var p := spot.round()
		var tc := Vector2i(int(p.x / float(ts)), int(p.y / float(ts)))
		if _is_open_ground_cell(zone, tc.x, tc.y) and zone._is_prop_spot_clear(p, 24.0):
			HabitatLandmarkKit.spawn_landmark(zone.ysort_entities, "snowy_pine_cluster", p, true, Vector2(14, 10), 2.0, 0)


static func _enhance_sunken_reef(zone: OverworldZone2D, polish_root: Node2D) -> void:
	# Drakeperch: contoured cliffside tide basins + glowing reef beacons + warm citadel braziers!
	_build_all_contoured_water_basins(zone, polish_root, "drakeperch_reef")

	if is_instance_valid(zone.ysort_entities):
		var idx: int = 0
		for ch in zone.ysort_entities.get_children():
			if not (ch is Node2D):
				continue
			var nm := ch.name.to_lower()
			if nm.contains("reef_watchtower"):
				_spawn_pulsing_light(
					polish_root,
					"ReefBeaconLight_%d" % idx,
					((ch as Node2D).position + Vector2(0.0, -34.0)).round(),
					Color(0.34, 0.94, 0.88, 1.0),
					0.58,
					0.90,
					1.52,
					2.2,
					0.0
				)
				idx += 1
			elif nm.contains("kelp_arch"):
				_spawn_pulsing_light(
					polish_root,
					"KelpGlow_%d" % idx,
					((ch as Node2D).position + Vector2(0.0, -14.0)).round(),
					Color(0.30, 0.88, 0.92, 1.0),
					0.32,
					0.52,
					1.15,
					1.8,
					float(idx) * 1.4
				)
				idx += 1

	# Add flanking flickering warm citadel braziers clearly visible framing Drakeperch's central cliff plaza!
	if zone.zone_id == "drakeperch":
		var ts: int = OverworldZone2D.TILE_SIZE
		var cx_px: float = float(zone.map_tiles_w / 2 * ts)
		var cy_px: float = float(zone.map_tiles_h / 2 * ts)
		var b_idx: int = 0
		for spot: Vector2 in [
			Vector2(cx_px - 36.0, cy_px - 44.0),
			Vector2(cx_px + 36.0, cy_px - 44.0),
			Vector2(cx_px - 104.0, cy_px + 42.0),
			Vector2(cx_px + 104.0, cy_px + 42.0),
		]:
			var p := spot.round()
			if zone._is_prop_spot_clear(p, 18.0):
				var br := HabitatLandmarkKit.spawn_landmark(zone.ysort_entities, "warden_brazier", p, true, Vector2(12, 10), 2.0, 0)
				_spawn_pulsing_light(
					polish_root,
					"DrakeBrazierLight_%d" % b_idx,
					(br.position + Vector2(0.0, -18.0)).round(),
					Color(1.0, 0.56, 0.16, 1.0),
					0.68,
					1.02,
					1.62,
					3.9,
					float(b_idx) * 1.5
				)
				var bhalo := AnimatedBiomeProp.new()
				bhalo.prop_kind = "warm_window_halo"
				bhalo.position = (br.position + Vector2(0.0, -21.0)).round()
				bhalo.glow_radius_px = 19.0
				bhalo.glow_strength = 0.26
				bhalo.glow_color = Color("#FF8822")
				bhalo.z_index = 4
				polish_root.add_child(bhalo)
				b_idx += 1


static func _enhance_coastal_lagoon(zone: OverworldZone2D, polish_root: Node2D) -> void:
	# Ochrebasin 2D: warm golden sandstone dust motes & recessed canyon boulder ambient lights
	if zone.zone_id == "ochrebasin":
		var cx_px := roundf(zone.get_map_pixel_size().x * 0.5)
		var cy_px := roundf(zone.get_map_pixel_size().y * 0.5)
		_spawn_pulsing_light(
			polish_root,
			"OchreCanyonRimGlow",
			Vector2(cx_px, cy_px - 36.0),
			Color(1.0, 0.78, 0.36, 1.0),
			0.30,
			0.44,
			2.40,
			1.2,
			0.0
		)


static func _enhance_campfires_and_braziers(zone: OverworldZone2D, polish_root: Node2D) -> void:
	## Attaches warm flickering firelight PointLight2D + additive flame halo onto every
	## RouteCampsiteSpot (campfire) and BronzeBrazierProp across all 2D zones!
	if not is_instance_valid(zone.ysort_entities):
		return
	var f_idx: int = 0
	for ch in zone.ysort_entities.get_children():
		if ch is RouteCampsiteSpot:
			var cp := (ch as Node2D).position.round()
			_spawn_pulsing_light(
				polish_root,
				"CampfireLight_%d" % f_idx,
				(cp + Vector2(0.0, -6.0)).round(),
				Color(1.0, 0.56, 0.16, 1.0),
				0.78,
				1.14,
				1.85,
				4.4,
				float(f_idx) * 1.3
			)
			var chalo := AnimatedBiomeProp.new()
			chalo.prop_kind = "warm_window_halo"
			chalo.position = (cp + Vector2(0.0, -8.0)).round()
			chalo.glow_radius_px = 24.0
			chalo.glow_strength = 0.26
			chalo.glow_color = Color("#FF8822")
			chalo.z_index = 4
			polish_root.add_child(chalo)
			f_idx += 1
		elif ch is BronzeBrazierProp:
			var bp := (ch as Node2D).position.round()
			_spawn_pulsing_light(
				polish_root,
				"BronzeBrazierLight_%d" % f_idx,
				(bp + Vector2(0.0, -14.0)).round(),
				Color(1.0, 0.60, 0.18, 1.0),
				0.58,
				0.90,
				1.52,
				4.2,
				float(f_idx) * 1.6
			)
			var bhalo := AnimatedBiomeProp.new()
			bhalo.prop_kind = "warm_window_halo"
			bhalo.position = (bp + Vector2(0.0, -15.0)).round()
			bhalo.glow_radius_px = 16.0
			bhalo.glow_strength = 0.24
			bhalo.glow_color = Color("#FF9428")
			bhalo.z_index = 4
			polish_root.add_child(bhalo)
			f_idx += 1


static func _build_all_contoured_water_basins(zone: OverworldZone2D, polish_root: Node2D, style: String) -> Array[Vector2]:
	## Scans every connected ATLAS_TILE_WATER cluster and replaces blocky square tile edges
	## with organic contoured banks + animated nearest-neighbor ripple/foam shader water!
	var centers: Array[Vector2] = []
	if not is_instance_valid(zone.ground_layer):
		return centers
	var ts: int = OverworldZone2D.TILE_SIZE
	var visited: Dictionary = {}
	var basin_idx: int = 0

	for cell in zone.ground_layer.get_used_cells():
		if visited.has(cell):
			continue
		if zone.ground_layer.get_cell_atlas_coords(cell) != OverworldZone2D.ATLAS_TILE_WATER:
			continue
		var queue: Array[Vector2i] = [cell]
		visited[cell] = true
		var min_x: int = cell.x
		var max_x: int = cell.x
		var min_y: int = cell.y
		var max_y: int = cell.y
		var cluster: Array[Vector2i] = []
		while not queue.is_empty():
			var cur: Vector2i = queue.pop_front()
			cluster.append(cur)
			min_x = mini(min_x, cur.x)
			max_x = maxi(max_x, cur.x)
			min_y = mini(min_y, cur.y)
			max_y = maxi(max_y, cur.y)
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nxt := cur + d
				if not visited.has(nxt) and zone.ground_layer.get_cell_atlas_coords(nxt) == OverworldZone2D.ATLAS_TILE_WATER:
					visited[nxt] = true
					queue.append(nxt)
		if cluster.size() < 4:
			continue

		var pad: int = 6
		var inner_w: int = (max_x - min_x + 1) * ts
		var inner_h: int = (max_y - min_y + 1) * ts
		var w: int = inner_w + pad * 2
		var h: int = inner_h + pad * 2
		var origin_px := Vector2(float(min_x * ts - pad), float(min_y * ts - pad))
		var center_world := origin_px + Vector2(float(w) * 0.5, float(h) * 0.5)
		centers.append(center_world)

		var bank_img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		bank_img.fill(Color(0, 0, 0, 0))
		var mask_img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		mask_img.fill(Color(0, 0, 0, 0))
		var decor_img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		decor_img.fill(Color(0, 0, 0, 0))

		var ground_cover := Color("#2C5432")
		var rim_hi := Color("#46783C")
		var rim_lo := Color("#1B3B21")
		var mud_hi := Color("#6E603A")
		var mud_wet := Color("#483F26")
		var shallow_c := Color("#54783A")
		var deep_c := Color("#203A26")
		var foam_c := Color(0.84, 0.90, 0.62, 0.88)
		var glint_c := Color(0.76, 0.86, 0.58, 0.55)

		if style == "frosthearth_spring":
			ground_cover = Color("#B8D7E8")
			rim_hi = Color("#E8F7FF")
			rim_lo = Color("#6A8FA8")
			mud_hi = Color("#6A8094")
			mud_wet = Color("#3D556B")
			shallow_c = Color("#50D0E6")
			deep_c = Color("#1B789C")
			foam_c = Color(0.92, 0.99, 1.0, 0.92)
			glint_c = Color(0.78, 0.96, 1.0, 0.68)
		elif style == "drakeperch_reef":
			ground_cover = Color("#2B5F68")
			rim_hi = Color("#46828A")
			rim_lo = Color("#183842")
			mud_hi = Color("#58757A")
			mud_wet = Color("#2C454D")
			shallow_c = Color("#2EB2B8")
			deep_c = Color("#125270")
			foam_c = Color(0.82, 0.98, 1.0, 0.90)
			glint_c = Color(0.68, 0.94, 0.98, 0.62)

		var cx_f: float = float(w) * 0.5
		var cy_f: float = float(h) * 0.5
		var rx: float = float(inner_w) * 0.52
		var ry: float = float(inner_h) * 0.52
		var seed_salt: int = basin_idx * 41 + 19

		for y in range(h):
			for x in range(w):
				var dx := (float(x) - cx_f) / rx
				var dy := (float(y) - cy_f) / ry
				var ang := atan2(dy, dx)
				var wobble := 0.07 * sin(ang * 3.0 + float(basin_idx)) + 0.045 * cos(ang * 5.0 - float(basin_idx) * 0.7)
				var d_super := pow(pow(absf(dx), 2.7) + pow(absf(dy), 2.7), 1.0 / 2.7) + wobble
				if d_super <= 0.93:
					var depth := clampf((0.93 - d_super) / 0.50, 0.0, 1.0)
					var foam := clampf(1.0 - absf(d_super - 0.86) / 0.09, 0.0, 1.0)
					var cast_s := 0.55 if (dy < 0.0 and d_super > 0.78) else 0.0
					mask_img.set_pixel(x, y, Color(depth, foam, cast_s, 1.0))
				elif d_super <= 1.03:
					var sc := mud_wet if d_super < 0.98 else mud_hi
					if ((x * 5 + y * 11) % 9) == 0:
						sc = sc.darkened(0.14)
					bank_img.set_pixel(x, y, sc)
				elif d_super <= 1.13:
					var eh := _hash2i(x, y, seed_salt)
					if d_super <= 1.08 or (eh % 2) == 0:
						var rc := rim_lo if dy > 0.25 else (rim_hi if (eh % 3 == 0) else ground_cover)
						bank_img.set_pixel(x, y, rc)
				else:
					var in_raw := (x >= pad and x < w - pad and y >= pad and y < h - pad)
					if in_raw:
						var gh := _hash2i(x, y, seed_salt + 7)
						var gc := ground_cover if (gh % 5 != 0) else (rim_hi if (gh % 10 == 0) else rim_lo)
						bank_img.set_pixel(x, y, gc)

		# Bogstilt marsh lilypads, lilypad foam rings & wooden marsh pilings!
		if style == "bogstilt_marsh":
			var pads: Array[Vector2i] = [
				Vector2i(int(cx_f - rx * 0.42), int(cy_f - ry * 0.28)),
				Vector2i(int(cx_f + rx * 0.36), int(cy_f + ry * 0.26)),
				Vector2i(int(cx_f - rx * 0.12), int(cy_f + ry * 0.40)),
			]
			for pi in range(pads.size()):
				var lp := pads[pi]
				# Subtle pale foam ring kissing lilypad edge
				for ly in range(-3, 4):
					for lx in range(-4, 5):
						var dist_lp := float(lx * lx) * 0.42 + float(ly * ly)
						if dist_lp <= 5.8 and dist_lp > 3.6 and ((lx + ly) % 2 == 0):
							_px_blend(decor_img, lp.x + lx, lp.y + ly, Color("#D6E8A4", 0.55))
						elif dist_lp <= 3.6 and not (lx == 2 and ly == 0):
							var lcol := Color("#468F3C") if ly <= 0 else Color("#255A26")
							_px_blend(decor_img, lp.x + lx, lp.y + ly, lcol)
				_px_blend(decor_img, lp.x - 1, lp.y - 1, Color("#82CE60"))
				if pi == 1:
					_px_blend(decor_img, lp.x, lp.y - 1, Color("#FFF2A8"))
					_px_blend(decor_img, lp.x + 1, lp.y - 1, Color("#F5C26B"))
			# Weathered mossy wooden stilt piling jutting out of marsh water with foam ring
			var px_s := int(cx_f + rx * 0.48)
			var py_s := int(cy_f - ry * 0.18)
			for dy_p in range(-5, 3):
				for dx_p in range(-1, 2):
					var pcol := Color("#24361F") if (dx_p == -1 or dy_p == 2) else (Color("#8C6239") if dy_p < -2 else Color("#5A3E24"))
					_px_blend(decor_img, px_s + dx_p, py_s + dy_p, pcol)
			_px_blend(decor_img, px_s - 2, py_s + 2, Color("#D6E8A4", 0.80))
			_px_blend(decor_img, px_s + 2, py_s + 2, Color("#D6E8A4", 0.80))

		var bank_sp := Sprite2D.new()
		bank_sp.name = "ContouredBank_%s_%d" % [style, basin_idx]
		bank_sp.centered = false
		bank_sp.position = origin_px.round()
		bank_sp.z_index = -4
		bank_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bank_sp.texture = ImageTexture.create_from_image(bank_img)
		polish_root.add_child(bank_sp)

		var water_sp := Sprite2D.new()
		water_sp.name = "ContouredWater_%s_%d" % [style, basin_idx]
		water_sp.centered = false
		water_sp.position = origin_px.round()
		water_sp.z_index = -4
		water_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		water_sp.texture = ImageTexture.create_from_image(mask_img)
		var sh_res := _get_water_shader()
		if sh_res != null:
			var smat := ShaderMaterial.new()
			smat.shader = sh_res
			smat.set_shader_parameter("shallow_color", shallow_c)
			smat.set_shader_parameter("deep_color", deep_c)
			smat.set_shader_parameter("foam_color", foam_c)
			smat.set_shader_parameter("glint_color", glint_c)
			smat.set_shader_parameter("pixel_size", Vector2(float(w), float(h)))
			water_sp.material = smat
		polish_root.add_child(water_sp)

		if style == "bogstilt_marsh":
			var dec_sp := Sprite2D.new()
			dec_sp.name = "MarshDecor_%d" % basin_idx
			dec_sp.centered = false
			dec_sp.position = origin_px.round()
			dec_sp.z_index = -3
			dec_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			dec_sp.texture = ImageTexture.create_from_image(decor_img)
			polish_root.add_child(dec_sp)

		basin_idx += 1
	return centers


# ==============================================================================
# SHARED RADIAL LIGHT TEXTURE & PULSING POINTLIGHT2D
# ==============================================================================

static func get_radial_light_texture() -> ImageTexture:
	if _radial_light_tex != null:
		return _radial_light_tex
	var sz: int = 96
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(float(x) - half + 0.5, float(y) - half + 0.5).length() / half
			var a := clampf(1.0 - d * d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a * (0.85 + 0.15 * a)))
	_radial_light_tex = ImageTexture.create_from_image(img)
	return _radial_light_tex


static func _spawn_pulsing_light(
	parent: Node,
	light_name: String,
	world_pos: Vector2,
	col: Color,
	min_energy: float,
	max_energy: float,
	tex_scale: float,
	speed: float,
	phase: float
) -> void:
	var pl := _PulsingLight2D.new()
	pl.name = light_name
	pl.position = world_pos.round()
	pl.color = col
	pl.texture = get_radial_light_texture()
	pl.texture_scale = tex_scale
	pl.min_energy = min_energy
	pl.max_energy = max_energy
	pl.pulse_speed = speed
	pl.phase = phase
	pl.energy = (min_energy + max_energy) * 0.5
	parent.add_child(pl)


class _PulsingLight2D extends PointLight2D:
	var min_energy: float = 0.65
	var max_energy: float = 1.05
	var pulse_speed: float = 2.6
	var phase: float = 0.0
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		var wave := 0.5 + 0.5 * sin(_t * pulse_speed + phase)
		var micro := 0.5 + 0.5 * sin(_t * (pulse_speed * 2.3) + phase * 1.7)
		energy = lerpf(min_energy, max_energy, clampf(wave * 0.78 + micro * 0.22, 0.0, 1.0))


# ==============================================================================
# CHRONO-RIFT LAYERED ROTATING PORTAL & PARTICLE VORTEX (GEYSERWIND HALL)
# ==============================================================================

static func _get_rune_ring_textures() -> Array[ImageTexture]:
	if _rune_ring_outer_tex != null and _rune_ring_inner_tex != null:
		return [_rune_ring_outer_tex, _rune_ring_inner_tex]

	# Outer antique-gold & amethyst pixel rune halo (48x48)
	var sz_o: int = 48
	var img_o := Image.create(sz_o, sz_o, false, Image.FORMAT_RGBA8)
	img_o.fill(Color(0, 0, 0, 0))
	var c_o: float = float(sz_o) * 0.5 - 0.5
	for y in range(sz_o):
		for x in range(sz_o):
			var dx := float(x) - c_o
			var dy := float(y) - c_o
			var r := sqrt(dx * dx + dy * dy)
			var ang := fposmod(atan2(dy, dx), TAU)
			var seg := int(floorf(ang / (TAU / 12.0)))
			if absf(r - 20.5) <= 1.0:
				if (seg % 2) == 0:
					img_o.set_pixel(x, y, Color("#D9A84E", 0.85))
				else:
					img_o.set_pixel(x, y, Color("#8E5CD6", 0.60))
			elif absf(r - 17.5) <= 0.85 and (seg % 3) == 0:
				img_o.set_pixel(x, y, Color("#C79BFF", 0.78))
	for k in range(8):
		var a := float(k) * (TAU / 8.0)
		var rx := int(roundf(c_o + cos(a) * 21.0))
		var ry := int(roundf(c_o + sin(a) * 21.0))
		if rx >= 1 and ry >= 1 and rx < sz_o - 1 and ry < sz_o - 1:
			img_o.set_pixel(rx, ry, Color("#FFE28A", 0.95))
	_rune_ring_outer_tex = ImageTexture.create_from_image(img_o)

	# Inner luminous cyan-violet counter-rotating temporal ring (36x36)
	var sz_i: int = 36
	var img_i := Image.create(sz_i, sz_i, false, Image.FORMAT_RGBA8)
	img_i.fill(Color(0, 0, 0, 0))
	var c_i: float = float(sz_i) * 0.5 - 0.5
	for y in range(sz_i):
		for x in range(sz_i):
			var dx := float(x) - c_i
			var dy := float(y) - c_i
			var r := sqrt(dx * dx + dy * dy)
			var ang := fposmod(atan2(dy, dx), TAU)
			if absf(r - 13.5) <= 1.05:
				var arc_on := fposmod(ang, PI * 0.5) < (PI * 0.34)
				if arc_on:
					img_i.set_pixel(x, y, Color("#63E2FF", 0.88))
			elif absf(r - 9.0) <= 1.0:
				var arc_in := fposmod(ang + 0.6, PI * 0.5) < (PI * 0.28)
				if arc_in:
					img_i.set_pixel(x, y, Color("#B47CFF", 0.82))
	_rune_ring_inner_tex = ImageTexture.create_from_image(img_i)
	return [_rune_ring_outer_tex, _rune_ring_inner_tex]


static func _get_vortex_mote_texture() -> ImageTexture:
	if _vortex_mote_tex != null:
		return _vortex_mote_tex
	var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	_vortex_mote_tex = ImageTexture.create_from_image(img)
	return _vortex_mote_tex


class _ChronoPortalVortex2D extends Node2D:
	var _outer_ring: Sprite2D = null
	var _inner_ring: Sprite2D = null
	var _core_glow: Sprite2D = null
	var _vortex_particles: CPUParticles2D = null
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var rings := OverworldVisualPolisher2D._get_rune_ring_textures()

		var add_mat := CanvasItemMaterial.new()
		add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

		# Perspective-squashed floor portal plane snugly framing the 38x26 carved bronze dais
		var plane := Node2D.new()
		plane.name = "PortalPlane"
		plane.scale = Vector2(0.88, 0.58)
		add_child(plane)

		_core_glow = Sprite2D.new()
		_core_glow.texture = OverworldVisualPolisher2D.get_radial_light_texture()
		_core_glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_core_glow.material = add_mat
		_core_glow.scale = Vector2(0.58, 0.58)
		_core_glow.modulate = Color(0.58, 0.36, 1.0, 0.52)
		plane.add_child(_core_glow)

		_outer_ring = Sprite2D.new()
		_outer_ring.texture = rings[0]
		_outer_ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_outer_ring.material = add_mat
		_outer_ring.modulate = Color(1.0, 0.96, 1.0, 0.88)
		plane.add_child(_outer_ring)

		_inner_ring = Sprite2D.new()
		_inner_ring.texture = rings[1]
		_inner_ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_inner_ring.material = add_mat
		_inner_ring.modulate = Color(0.88, 0.96, 1.0, 0.92)
		plane.add_child(_inner_ring)

		# Swirling inward crisp 2x2 temporal particle vortex
		_vortex_particles = CPUParticles2D.new()
		_vortex_particles.name = "PortalVortexParticles"
		_vortex_particles.texture = OverworldVisualPolisher2D._get_vortex_mote_texture()
		_vortex_particles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_vortex_particles.material = add_mat
		_vortex_particles.amount = 24
		_vortex_particles.lifetime = 1.6
		_vortex_particles.preprocess = 1.2
		_vortex_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE_SURFACE
		_vortex_particles.emission_sphere_radius = 18.0
		_vortex_particles.gravity = Vector2(0.0, -6.0)
		_vortex_particles.radial_accel_min = -26.0
		_vortex_particles.radial_accel_max = -18.0
		_vortex_particles.orbit_velocity_min = 0.55
		_vortex_particles.orbit_velocity_max = 0.95
		_vortex_particles.scale_amount_min = 1.0
		_vortex_particles.scale_amount_max = 1.0
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.45, 0.85, 1.0])
		grad.colors = PackedColorArray([
			Color("#9D4EDD", 0.0),
			Color("#63E2FF", 0.92),
			Color("#FFE28A", 0.90),
			Color("#FFFFFF", 0.0),
		])
		_vortex_particles.color_ramp = grad
		add_child(_vortex_particles)

	func _process(delta: float) -> void:
		_t += delta
		if is_instance_valid(_outer_ring):
			_outer_ring.rotation = _t * 0.48
		if is_instance_valid(_inner_ring):
			_inner_ring.rotation = -_t * 0.85
		if is_instance_valid(_core_glow):
			var p := 0.52 + 0.09 * sin(_t * 2.8)
			_core_glow.scale = Vector2(p, p)
			_core_glow.modulate.a = 0.44 + 0.14 * sin(_t * 3.1)

class_name HD2DOverworldStage
extends Node3D

## True 3D HD-2D Vibrant Gen 5 (Black 2 & White 2) × Mesozoic Paleo-Tech Overworld Diorama
## for the Vertical Slice (Basalt Haven & Route 1).
## Mirrors OverworldZone2D's authoritative 2D collision/warp/NPC layout at 16px = 1.0m,
## featuring vibrant emerald grass, volcanic basalt roads with amber conduit trims,
## Giant Fossilized Ribcage Arches, Hexagonal Basalt Columns studded with glowing Amber Crystals,
## Cycad Palms & Mesozoic Ferns, Pokémon Flower Beds, Route 1 signposts, Amber-Conduit streetlamps,
## swaying dense Tall Grass with live leaf-burst particles, living NPCs with idle glances,
## floating Pokémon '!' Trainer Exclamation popups, and bouncy Sprite3D Follower!

const PX_TO_M: float = 1.0 / 16.0

var zone_ref: OverworldZone2D = null
var camera: Camera3D = null
var player_billboard: HD2DSpriteBillboard = null
var follower_billboard: HD2DSpriteBillboard = null

var _npc_pairs: Array[Dictionary] = [] # { "node2d", "billboard", "is_trainer", "excl_label", "base_facing", "glance_phase" }
var _tall_grass_tufts: Array[Dictionary] = [] # { "node": Sprite3D, "phase": float }
var _grass_zones_2d: Array[Rect2] = []
var _grass_leaf_burst: CPUParticles3D = null
var _leaf_burst_cd: float = 0.0
var _last_follower_species: String = ""
var _cam_pitch_deg: float = 36.0
var _cam_dist: float = 13.8
var _anim_t: float = 0.0


func setup_from_zone(zone: OverworldZone2D) -> void:
	zone_ref = zone
	var env_preset := "route_1" if zone.zone_id == "route_1" else "basalt_haven"
	HD2DEnvironment.build_world_env_and_sun(self, env_preset, _cam_dist)

	camera = Camera3D.new()
	camera.name = "HD2DOverworldCamera"
	camera.fov = 38.0
	add_child(camera)
	camera.make_current()

	_build_terrain_and_roads()
	_build_perimeter_cliffs_and_forest()
	_build_buildings_and_world_props()
	_build_tall_grass_fields()
	_build_grass_rustle_particles()
	_build_dynamic_actors()

	var center_3d := Vector3(float(zone.map_tiles_w) * 0.5, 2.4, float(zone.map_tiles_h) * 0.5)
	var ext_3d := Vector3(float(zone.map_tiles_w) * 0.45, 2.2, float(zone.map_tiles_h) * 0.45)
	HD2DEnvironment.spawn_ambient_motes(self, center_3d, ext_3d, Color(1.0, 0.88, 0.42, 0.82), 56)

	_sync_all_actors(0.0)
	_snap_camera_to_player()


func _map_2d(p2: Vector2) -> Vector3:
	return Vector3(p2.x * PX_TO_M, 0.0, p2.y * PX_TO_M)


func _spawn_pixel_prop_billboard(tex_path: String, pos: Vector3, height_m: float = 1.45, flip_h: bool = false) -> void:
	if not ResourceLoader.exists(tex_path):
		return
	var tex := ResourceLoader.load(tex_path) as Texture2D
	if tex == null:
		return
	var sp := Sprite3D.new()
	sp.texture = tex
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.alpha_scissor_threshold = 0.35
	sp.shaded = true
	sp.double_sided = true
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.flip_h = flip_h
	var th := maxf(1.0, float(tex.get_height()))
	sp.pixel_size = height_m / th
	sp.offset = Vector2(0.0, th * 0.48)
	sp.position = pos
	add_child(sp)


func _build_terrain_and_roads() -> void:
	var w_m := float(zone_ref.map_tiles_w)
	var h_m := float(zone_ref.map_tiles_h)
	var cx := w_m * 0.5
	var cz := h_m * 0.5

	# Rich vibrant Gen 5 emerald grass plane (warm emerald in town, lush sunlit emerald on Route 1!)
	var grass_mat := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/grass_bw2.png",
		Color(0.36, 0.82, 0.36) if zone_ref.zone_id == "route_1" else Color(0.42, 0.84, 0.38),
		Vector3(w_m * 0.65, h_m * 0.65, 1.0),
		0.90
	)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(w_m + 26.0, h_m + 26.0)
	ground.mesh = pm
	ground.position = Vector3(cx, 0.0, cz)
	ground.material_override = grass_mat
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)

	# Cracked dark volcanic basalt stone roads & plaza with amber border inlays
	var road_mat := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/stone_ruin_bw2.png",
		Color(0.42, 0.44, 0.50) if zone_ref.zone_id == "basalt_haven" else Color(0.76, 0.64, 0.44),
		Vector3(0.55, 0.55, 1.0),
		0.84,
		true
	)
	var detail := zone_ref.detail_layer
	if detail != null:
		var road_cells: Dictionary = {}
		for cell in detail.get_used_cells():
			var ac := detail.get_cell_atlas_coords(cell)
			if ac == OverworldZone2D.ATLAS_TILE_ROAD or ac == OverworldZone2D.ATLAS_TILE_SKYBRIDGE or ac == OverworldZone2D.ATLAS_TILE_CONDUIT:
				road_cells[cell] = true

		for ty in range(zone_ref.map_tiles_h):
			var run_start := -1
			for tx in range(zone_ref.map_tiles_w + 1):
				var has_road := road_cells.has(Vector2i(tx, ty))
				if has_road and run_start < 0:
					run_start = tx
				elif not has_road and run_start >= 0:
					var run_len := tx - run_start
					var rx := float(run_start) + float(run_len) * 0.5
					var rz := float(ty) + 0.5
					HD2DEnvironment.add_box(self, Vector3(float(run_len) + 0.04, 0.08, 1.04), Vector3(rx, 0.025, rz), road_mat, false)
					run_start = -1

	# Glowing Paleo-Tech Amber Conduit Plaza Ring in Basalt Haven center!
	if zone_ref.zone_id == "basalt_haven":
		var amber_trim := HD2DEnvironment.make_emissive_mat(Color(0.96, 0.62, 0.10), 1.05)
		var cyan_trim := HD2DEnvironment.make_emissive_mat(Color(0.06, 0.72, 0.92), 1.05)
		var ring_m := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = 2.15
		tor.outer_radius = 2.30
		ring_m.mesh = tor
		ring_m.scale = Vector3(1.0, 0.14, 1.0)
		ring_m.position = Vector3(cx, 0.075, cz + 1.2)
		ring_m.material_override = amber_trim
		ring_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring_m)
		# Subtle conduit runway inlays leading North to Route 1 Arch
		HD2DEnvironment.add_box(self, Vector3(0.14, 0.02, 10.0), Vector3(cx - 1.75, 0.072, 10.0), cyan_trim, false)
		HD2DEnvironment.add_box(self, Vector3(0.14, 0.02, 10.0), Vector3(cx + 1.75, 0.072, 10.0), cyan_trim, false)


func _build_perimeter_cliffs_and_forest() -> void:
	var w_m := float(zone_ref.map_tiles_w)
	var h_m := float(zone_ref.map_tiles_h)
	var cliff_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.28, 0.30, 0.38), Vector3(6.0, 2.0, 1.0), 0.88, true)
	var grass_top := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/grass_bw2.png", Color(0.38, 0.84, 0.36), Vector3(8.0, 2.0, 1.0), 0.90, true)

	# Raised terraced volcanic basalt cliffs framing West, East, and North ridge
	HD2DEnvironment.add_box(self, Vector3(3.2, 2.6, h_m + 6.0), Vector3(-0.2, 1.3, h_m * 0.5), cliff_mat)
	HD2DEnvironment.add_box(self, Vector3(3.3, 0.28, h_m + 6.0), Vector3(-0.2, 2.62, h_m * 0.5), grass_top)
	HD2DEnvironment.add_box(self, Vector3(3.2, 2.6, h_m + 6.0), Vector3(w_m + 0.2, 1.3, h_m * 0.5), cliff_mat)
	HD2DEnvironment.add_box(self, Vector3(3.3, 0.28, h_m + 6.0), Vector3(w_m + 0.2, 2.62, h_m * 0.5), grass_top)

	var mid_x := w_m * 0.5
	var left_w := mid_x - 3.4
	HD2DEnvironment.add_box(self, Vector3(left_w, 2.8, 3.0), Vector3(left_w * 0.5, 1.4, 0.2), cliff_mat)
	HD2DEnvironment.add_box(self, Vector3(left_w + 0.1, 0.26, 3.1), Vector3(left_w * 0.5, 2.82, 0.2), grass_top)
	HD2DEnvironment.add_box(self, Vector3(left_w, 2.8, 3.0), Vector3(w_m - left_w * 0.5, 1.4, 0.2), cliff_mat)
	HD2DEnvironment.add_box(self, Vector3(left_w + 0.1, 0.26, 3.1), Vector3(w_m - left_w * 0.5, 2.82, 0.2), grass_top)

	# Distant elevated volcanic caldera ridges behind North border (deep amber/indigo horizon depth!)
	var far_cliff := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.24, 0.26, 0.38), Vector3(8.0, 3.0, 1.0), 0.90, true)
	var lava_vein := HD2DEnvironment.make_emissive_mat(Color(1.0, 0.48, 0.12), 2.4)
	HD2DEnvironment.add_box(self, Vector3(14.0, 6.8, 6.0), Vector3(mid_x - 13.5, 3.4, -7.0), far_cliff)
	HD2DEnvironment.add_box(self, Vector3(16.0, 8.2, 6.5), Vector3(mid_x + 12.5, 4.1, -7.8), far_cliff)
	HD2DEnvironment.add_box(self, Vector3(0.45, 5.2, 0.45), Vector3(mid_x + 9.2, 3.6, -4.5), lava_vein, false)

	# Hexagonal Basalt Columns & Giant Cycad Palms lining cliff rims!
	for tx in range(3, int(w_m) - 2, 4):
		if absf(float(tx) - mid_x) > 4.4:
			if tx % 8 == 3:
				add_child(HD2DEnvironment.build_cycad_palm(Vector3(float(tx), 2.75, 0.8), 1.12))
			else:
				add_child(HD2DEnvironment.build_3d_fern_or_tree(Vector3(float(tx), 2.75, 0.8), true, 1.15))
		if zone_ref.zone_id == "basalt_haven" or absf(float(tx) - mid_x) > 4.4:
			add_child(HD2DEnvironment.build_cycad_palm(Vector3(float(tx), 0.0, h_m - 1.8), 1.05))
	for tz in range(4, int(h_m) - 3, 4):
		add_child(HD2DEnvironment.build_cycad_palm(Vector3(1.1, 2.75, float(tz)), 1.06))
		add_child(HD2DEnvironment.build_cycad_palm(Vector3(w_m - 1.1, 2.75, float(tz)), 1.06))


func _build_buildings_and_world_props() -> void:
	var ysort := zone_ref.ysort_entities
	if ysort != null:
		for ch in ysort.get_children():
			if ch is OverworldBuilding:
				var b := ch as OverworldBuilding
				var bpos := _map_2d(b.position) + Vector3(0.0, 0.0, -0.5)
				var b3d := HD2DEnvironment.build_3d_building(b.building_preset, bpos, b.building_title)
				add_child(b3d)
			elif ch is DynamicLoreNPC:
				var lore := ch as DynamicLoreNPC
				if lore.prop_style == "signpost":
					add_child(HD2DEnvironment.build_3d_signpost(_map_2d(lore.position), "BASALT HAVEN"))
			elif ch is FossilDigSpot:
				var dpos := _map_2d((ch as Node2D).position)
				add_child(HD2DEnvironment.build_hex_basalt_cluster(dpos, 0.65, true))
			elif ch is BreakableBasaltWall:
				var wpos := _map_2d((ch as Node2D).position)
				add_child(HD2DEnvironment.build_hex_basalt_cluster(wpos, 1.0, false))
			elif ch is HiddenGrottoEntrance:
				var gpos := _map_2d((ch as Node2D).position)
				add_child(HD2DEnvironment.build_amber_crystal_cluster(gpos, 1.15, true))

	# Sleek Obsidian & Glowing Amber-Conduit Streetlamps flanking central avenues
	var cx := float(zone_ref.map_tiles_w) * 0.5
	var cz := float(zone_ref.map_tiles_h) * 0.5
	for lp in [
		Vector3(cx - 4.0, 0.0, cz - 3.2),
		Vector3(cx + 4.0, 0.0, cz - 3.2),
		Vector3(cx - 4.0, 0.0, cz + 3.4),
		Vector3(cx + 4.0, 0.0, cz + 3.4),
	]:
		add_child(HD2DEnvironment.build_3d_streetlamp(lp))

	if zone_ref.zone_id == "basalt_haven":
		# 1. GIANT FOSSILIZED RIBCAGE & AMMONITE ARCH framing the entrance to Route 1!
		add_child(HD2DEnvironment.build_fossil_ribcage_arch(Vector3(cx, 0.0, 5.2), 5.6, 4.0))
		add_child(HD2DEnvironment.build_3d_signpost(Vector3(cx + 3.6, 0.0, 7.0), "ROUTE 1"))

		# 2. Deep Vibrant Cyan Reflective Pond with Glowing Amber Rocks & Lilypads
		var pond_pos := Vector3(22.0, 0.04, 24.8)
		var bank_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.28, 0.30, 0.36), Vector3(3.0, 1.0, 1.0), 0.86, true)
		HD2DEnvironment.add_box(self, Vector3(5.8, 0.16, 4.0), pond_pos + Vector3(0.0, -0.05, 0.0), bank_mat)
		HD2DEnvironment.build_water_plane(self, Vector2(5.2, 3.4), pond_pos + Vector3(0.0, 0.035, 0.0), Vector2(7.5, 5.5))
		var pad_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/grass_bw2.png", Color(0.22, 0.78, 0.30), Vector3.ONE, 0.80)
		for lp_off in [Vector3(-1.3, 0.055, -0.6), Vector3(1.2, 0.055, 0.5), Vector3(-0.3, 0.055, 0.85)]:
			var pad := MeshInstance3D.new()
			var pc := CylinderMesh.new()
			pc.top_radius = 0.36
			pc.bottom_radius = 0.36
			pc.height = 0.03
			pad.mesh = pc
			pad.position = pond_pos + lp_off
			pad.material_override = pad_mat
			add_child(pad)

		# 3. Hexagonal Basalt Columns + Glowing Amber Crystal Clusters embedded around town!
		for bp in [
			Vector3(16.6, 0.0, 6.2), Vector3(27.4, 0.0, 6.2),
			Vector3(17.8, 0.0, 23.4), Vector3(26.4, 0.0, 23.4),
			Vector3(6.8, 0.0, 14.5), Vector3(37.4, 0.0, 14.5),
		]:
			add_child(HD2DEnvironment.build_hex_basalt_cluster(bp, 0.88, true))
		for ac in [
			Vector3(17.2, 0.0, 15.0), Vector3(26.8, 0.0, 15.0),
			Vector3(18.6, 0.0, 26.2), Vector3(25.6, 0.0, 26.2),
		]:
			add_child(HD2DEnvironment.build_amber_crystal_cluster(ac, 0.85, true))

		# 4. Crisp Pokémon White/Wood Fences & Vibrant Red/Gold/Cyan Flower Beds!
		for fx in [7.4, 9.2, 17.6, 26.8, 35.0, 36.8]:
			add_child(HD2DEnvironment.build_3d_fence_segment(Vector3(fx, 0.0, 13.4), 1.65))
		for fx2 in [7.4, 9.2, 17.6]:
			add_child(HD2DEnvironment.build_3d_fence_segment(Vector3(fx2, 0.0, 26.2), 1.65))
		for flp in [
			Vector3(15.6, 0.0, 13.8), Vector3(28.4, 0.0, 13.8),
			Vector3(15.6, 0.0, 24.4), Vector3(28.4, 0.0, 24.4),
			Vector3(19.0, 0.0, 20.6), Vector3(25.0, 0.0, 20.6),
		]:
			add_child(HD2DEnvironment.build_flower_bed(flp, Vector2(2.2, 1.1)))

		# 5. Giant Layered Mesozoic Ferns & Cycad Palms (+ Civitai Pixel-Art Prop Billboards!)
		for cp in [
			Vector3(6.0, 0.0, 8.2), Vector3(37.8, 0.0, 8.2),
			Vector3(6.2, 0.0, 17.8), Vector3(37.8, 0.0, 17.8),
			Vector3(16.8, 0.0, 8.8), Vector3(27.2, 0.0, 8.8),
		]:
			add_child(HD2DEnvironment.build_cycad_palm(cp, 1.05))
		for fp in [
			Vector3(8.4, 0.0, 10.0), Vector3(18.6, 0.0, 25.0), Vector3(25.4, 0.0, 25.0),
			Vector3(19.0, 0.0, 22.4), Vector3(25.0, 0.0, 22.4), Vector3(35.8, 0.0, 25.2),
		]:
			add_child(HD2DEnvironment.build_3d_fern_or_tree(fp, false, 1.18))
		# Optional crisp Civitai pixel-art Mesozoic accents beside plaza walkways
		_spawn_pixel_prop_billboard("res://assets/props/mesozoic_fern.png", Vector3(18.0, 0.0, 18.8), 1.25, false)
		_spawn_pixel_prop_billboard("res://assets/props/mesozoic_fern.png", Vector3(26.0, 0.0, 18.8), 1.25, true)
		_spawn_pixel_prop_billboard("res://assets/props/amber_crystal.png", Vector3(17.8, 0.0, 12.2), 1.35, false)
		_spawn_pixel_prop_billboard("res://assets/props/amber_crystal.png", Vector3(26.2, 0.0, 12.2), 1.35, true)

	elif zone_ref.zone_id == "route_1":
		# 1. Giant Fossil Ribcage Arch framing Route 1's Trailhead & Northern Ridge!
		add_child(HD2DEnvironment.build_fossil_ribcage_arch(Vector3(24.0, 0.0, 14.5), 5.6, 4.0))
		add_child(HD2DEnvironment.build_3d_signpost(Vector3(21.4, 0.0, 28.4), "ROUTE 1"))

		# 2. Reflective Cyan Marsh Pool
		var r1_pond := Vector3(32.5, 0.04, 28.5)
		var bank_mat2 := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.28, 0.30, 0.38), Vector3(3.0, 1.0, 1.0), 0.88, true)
		HD2DEnvironment.add_box(self, Vector3(5.6, 0.16, 3.8), r1_pond + Vector3(0.0, -0.05, 0.0), bank_mat2)
		HD2DEnvironment.build_water_plane(self, Vector2(5.0, 3.2), r1_pond + Vector3(0.0, 0.035, 0.0), Vector2(6.5, 4.5))

		# 3. Hexagonal Basalt Columns + Glowing Amber Crystals framing the trail
		for rbp in [
			Vector3(19.2, 0.0, 21.8), Vector3(29.0, 0.0, 21.8),
			Vector3(19.4, 0.0, 13.8), Vector3(28.8, 0.0, 13.8),
			Vector3(18.0, 0.0, 30.2), Vector3(29.6, 0.0, 25.0),
		]:
			add_child(HD2DEnvironment.build_hex_basalt_cluster(rbp, 0.92, true))
		for rac in [
			Vector3(20.6, 0.0, 19.6), Vector3(27.6, 0.0, 19.6),
			Vector3(20.8, 0.0, 25.4), Vector3(27.4, 0.0, 25.4),
		]:
			add_child(HD2DEnvironment.build_amber_crystal_cluster(rac, 0.90, true))

		# 4. Trailside Fences, Flower Beds, Giant Cycad Palms & Layered Mesozoic Ferns
		for fz in [9.5, 13.5, 22.5, 27.5]:
			add_child(HD2DEnvironment.build_3d_fence_segment(Vector3(21.2, 0.0, fz), 1.65))
			add_child(HD2DEnvironment.build_3d_fence_segment(Vector3(26.8, 0.0, fz), 1.65))
		for rfl in [
			Vector3(20.0, 0.0, 26.2), Vector3(28.0, 0.0, 26.2),
			Vector3(20.2, 0.0, 17.4), Vector3(27.8, 0.0, 17.4),
		]:
			add_child(HD2DEnvironment.build_flower_bed(rfl, Vector2(2.0, 1.0)))
		for cp2 in [
			Vector3(16.6, 0.0, 28.0), Vector3(29.6, 0.0, 22.2),
			Vector3(16.2, 0.0, 18.8), Vector3(30.4, 0.0, 12.2),
			Vector3(17.0, 0.0, 31.2), Vector3(31.2, 0.0, 17.4),
		]:
			add_child(HD2DEnvironment.build_cycad_palm(cp2, 1.15))
		for fp2 in [
			Vector3(19.8, 0.0, 24.0), Vector3(28.2, 0.0, 24.0),
			Vector3(20.0, 0.0, 15.8), Vector3(28.0, 0.0, 15.8),
		]:
			add_child(HD2DEnvironment.build_3d_fern_or_tree(fp2, false, 1.25))
		# Optional crisp Civitai pixel-art Mesozoic accents along Route 1 trail
		_spawn_pixel_prop_billboard("res://assets/props/mesozoic_fern.png", Vector3(21.0, 0.0, 21.0), 1.35, false)
		_spawn_pixel_prop_billboard("res://assets/props/mesozoic_fern.png", Vector3(27.0, 0.0, 21.0), 1.35, true)
		_spawn_pixel_prop_billboard("res://assets/props/amber_crystal.png", Vector3(21.0, 0.0, 16.4), 1.40, false)
		_spawn_pixel_prop_billboard("res://assets/props/amber_crystal.png", Vector3(27.0, 0.0, 16.4), 1.40, true)


func _build_tall_grass_fields() -> void:
	# Vibrant Gen 5 Pokémon dense tall-grass tuft texture (emerald-lime with crisp dark outline!)
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c_out := Color(0.05, 0.18, 0.08, 1.0)
	var c_dark := Color(0.10, 0.44, 0.16, 1.0)
	var c_mid := Color(0.18, 0.68, 0.24, 1.0)
	var c_hi := Color(0.38, 0.88, 0.30, 1.0)
	var c_tip := Color(0.68, 0.98, 0.40, 1.0)
	var blades: Array[Array] = [
		[1, 15, 8, -1], [4, 15, 12, -1], [7, 15, 14, 0], [10, 15, 13, 0], [13, 15, 10, 1],
	]
	for b in blades:
		var bx: int = int(b[0])
		var by: int = int(b[1])
		var bh: int = int(b[2])
		var lean: int = int(b[3])
		for step in range(bh):
			var py: int = clampi(by - step, 0, 15)
			var px: int = clampi(bx + (lean if step >= bh / 2 else 0), 0, 15)
			var col := c_out if step == 0 else (c_dark if step < 3 else (c_mid if step < 7 else (c_hi if step < bh - 2 else c_tip)))
			img.set_pixel(px, py, col)
			if step < bh - 2 and px + 1 < 16:
				img.set_pixel(px + 1, py, c_dark if step < 4 else c_mid)
	var tuft_tex := ImageTexture.create_from_image(img)

	_tall_grass_tufts.clear()
	_grass_zones_2d.clear()
	var ysort := zone_ref.ysort_entities
	if ysort == null:
		return
	for ch in ysort.get_children():
		if not (ch is HabitatEncounterZone):
			continue
		var hz := ch as HabitatEncounterZone
		var col := hz.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if col == null or not (col.shape is RectangleShape2D):
			continue
		var r2_size: Vector2 = (col.shape as RectangleShape2D).size
		var r2_center: Vector2 = hz.position + col.position
		_grass_zones_2d.append(Rect2(r2_center - r2_size * 0.5, r2_size))

		var sz: Vector2 = r2_size * PX_TO_M
		var center_3d := _map_2d(r2_center)
		var soil_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/grass_bw2.png", Color(0.18, 0.54, 0.22), Vector3(sz.x * 0.5, sz.y * 0.5, 1.0), 0.94)
		HD2DEnvironment.add_box(self, Vector3(sz.x, 0.045, sz.y), center_3d + Vector3(0.0, 0.015, 0.0), soil_mat, false)

		var x0 := center_3d.x - sz.x * 0.47
		var z0 := center_3d.z - sz.y * 0.47
		var cols := maxi(4, int(sz.x / 0.56))
		var rows := maxi(4, int(sz.y / 0.56))
		for rz in range(rows):
			for cx in range(cols):
				var jx := (float((cx * 17 + rz * 31) % 7) - 3.0) * 0.045
				var jz := (float((cx * 23 + rz * 13) % 7) - 3.0) * 0.045
				var px := x0 + float(cx) * (sz.x * 0.94 / float(maxi(1, cols - 1))) + jx
				var pz := z0 + float(rz) * (sz.y * 0.94 / float(maxi(1, rows - 1))) + jz
				var sp := Sprite3D.new()
				sp.texture = tuft_tex
				sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
				sp.shaded = true
				sp.double_sided = true
				sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				sp.pixel_size = 0.068
				sp.offset = Vector2(0.0, 7.6)
				sp.position = Vector3(px, 0.02, pz)
				sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
				add_child(sp)
				_tall_grass_tufts.append({ "node": sp, "phase": float(cx * 3 + rz * 5) * 0.45 })


func _build_grass_rustle_particles() -> void:
	# Vibrant emerald leaf-burst CPUParticles3D triggered whenever the player walks through Tall Grass!
	_grass_leaf_burst = CPUParticles3D.new()
	_grass_leaf_burst.name = "TallGrassLeafBurst"
	_grass_leaf_burst.emitting = false
	_grass_leaf_burst.one_shot = true
	_grass_leaf_burst.explosiveness = 0.85
	_grass_leaf_burst.amount = 10
	_grass_leaf_burst.lifetime = 0.48
	_grass_leaf_burst.direction = Vector3(0.0, 1.0, 0.0)
	_grass_leaf_burst.spread = 65.0
	_grass_leaf_burst.gravity = Vector3(0.0, -6.0, 0.0)
	_grass_leaf_burst.initial_velocity_min = 1.4
	_grass_leaf_burst.initial_velocity_max = 2.6
	var qm := QuadMesh.new()
	qm.size = Vector2(0.16, 0.12)
	var qmat := StandardMaterial3D.new()
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qmat.albedo_color = Color(0.42, 0.94, 0.34)
	qmat.emission_enabled = true
	qmat.emission = Color(0.32, 0.88, 0.28)
	qmat.emission_energy_multiplier = 0.7
	qm.material = qmat
	_grass_leaf_burst.mesh = qm
	add_child(_grass_leaf_burst)


func _build_dynamic_actors() -> void:
	# 1. Shaded Sprite3D Player
	player_billboard = HD2DSpriteBillboard.new()
	player_billboard.name = "HD2DPlayer"
	var p_style := GameState.trainer_style if GameState != null else "scout_a"
	var role := "player_female" if p_style == "scout_b" else "player_male"
	player_billboard.set_character_role(role, 1.36)
	add_child(player_billboard)

	# 2. Shaded Sprite3D Follower Dinosaur (96x96 cutout with playful hop!)
	follower_billboard = HD2DSpriteBillboard.new()
	follower_billboard.name = "HD2DFollower"
	add_child(follower_billboard)
	_sync_follower_texture()

	# 3. Shaded Sprite3D NPCs & Trainers with crisp Pokémon '!' Exclamation Popups
	_npc_pairs.clear()
	var ysort := zone_ref.ysort_entities
	if ysort != null:
		var n_idx := 0
		for ch in ysort.get_children():
			if ch is OverworldTrainer:
				var tr := ch as OverworldTrainer
				var bb := HD2DSpriteBillboard.new()
				bb.name = "HD2DTrainer_" + tr.name
				bb.set_character_role(tr.display_name, 1.36)
				bb.position = _map_2d(tr.position)
				bb.set_facing_dir(tr.facing_dir)
				add_child(bb)

				# Iconic crisp Pokémon '!' exclamation popup floating above undefeated trainers!
				var excl := Label3D.new()
				excl.name = "TrainerExclBadge"
				excl.text = "!"
				excl.position = Vector3(0.0, 1.88, 0.0)
				excl.font_size = 42
				excl.pixel_size = 0.011
				excl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				excl.modulate = Color(1.0, 0.24, 0.20)
				excl.outline_modulate = Color(1.0, 0.98, 0.94)
				excl.outline_size = 12
				excl.no_depth_test = true
				bb.add_child(excl)

				_npc_pairs.append({
					"node2d": tr,
					"billboard": bb,
					"is_trainer": true,
					"excl_label": excl,
					"base_facing": tr.facing_dir,
					"glance_phase": float(n_idx) * 1.7,
				})
				n_idx += 1
			elif ch is DynamicLoreNPC:
				var lore := ch as DynamicLoreNPC
				if lore.prop_style == "npc":
					var bb := HD2DSpriteBillboard.new()
					bb.name = "HD2DNPC_" + lore.name
					var hint := lore.character_role_hint if not lore.character_role_hint.is_empty() else lore.npc_name
					bb.set_character_role(hint, 1.36)
					bb.position = _map_2d(lore.position)
					add_child(bb)
					_npc_pairs.append({
						"node2d": lore,
						"billboard": bb,
						"is_trainer": false,
						"excl_label": null,
						"base_facing": Vector2.DOWN,
						"glance_phase": float(n_idx) * 2.1,
					})
					n_idx += 1


func _sync_follower_texture() -> void:
	if not is_instance_valid(follower_billboard) or zone_ref == null or not is_instance_valid(zone_ref.follower):
		return
	var f := zone_ref.follower
	follower_billboard.visible = f.visible and not f.is_recalled_in_orb and not f.species_id.is_empty()
	if not follower_billboard.visible:
		return
	if f.species_id != _last_follower_species:
		_last_follower_species = f.species_id
		var tex := BW2SpriteAtlas.get_species_texture(f.species_id)
		if tex != null:
			follower_billboard.set_creature_texture(tex, 1.32, false, true)


func _snap_camera_to_player() -> void:
	if not is_instance_valid(camera) or not is_instance_valid(player_billboard):
		return
	var pitch := deg_to_rad(_cam_pitch_deg)
	var offset := Vector3(0.0, sin(pitch) * _cam_dist, cos(pitch) * _cam_dist)
	var focus := player_billboard.position + Vector3(0.0, 0.55, 0.0)
	camera.position = focus + offset
	camera.look_at(focus, Vector3.UP)


func _process(delta: float) -> void:
	if zone_ref == null:
		return
	_anim_t += delta
	_leaf_burst_cd = maxf(0.0, _leaf_burst_cd - delta)

	# Gentle wind sway across tall grass tufts
	for idx in range(0, _tall_grass_tufts.size(), 2):
		var entry := _tall_grass_tufts[idx]
		var sp := entry["node"] as Sprite3D
		if is_instance_valid(sp):
			var sw := sin(_anim_t * 2.6 + float(entry["phase"])) * 0.055
			sp.rotation.z = sw

	_sync_all_actors(delta)


func _sync_all_actors(delta: float) -> void:
	var player_moving := false
	if is_instance_valid(zone_ref.player) and is_instance_valid(player_billboard):
		var p := zone_ref.player
		var p3 := _map_2d(p.position)
		player_billboard.position = p3
		player_moving = p.velocity.length() > 4.0
		var is_running := player_moving and p.velocity.length() > p.move_speed * 1.15
		player_billboard.update_walk(p.facing_dir, player_moving, is_running, delta)

		# Fire emerald rustling leaf burst + authentic grass rustle SFX when walking through tall grass!
		if player_moving and _leaf_burst_cd <= 0.0 and is_instance_valid(_grass_leaf_burst):
			for g_rect in _grass_zones_2d:
				if g_rect.has_point(p.position):
					_grass_leaf_burst.position = p3 + Vector3(0.0, 0.25, 0.0)
					_grass_leaf_burst.restart()
					_grass_leaf_burst.emitting = true
					if AudioManager != null:
						AudioManager.play_sfx("grass_rustle", 0.08, -6.0)
					_leaf_burst_cd = 0.28
					break

		if is_instance_valid(camera):
			var pitch := deg_to_rad(_cam_pitch_deg)
			var offset := Vector3(0.0, sin(pitch) * _cam_dist, cos(pitch) * _cam_dist)
			var focus := p3 + Vector3(0.0, 0.55, 0.0)
			camera.position = camera.position.lerp(focus + offset, clampf(delta * 8.0, 0.0, 1.0)) if delta > 0.0 else (focus + offset)
			camera.look_at(focus, Vector3.UP)

	if is_instance_valid(zone_ref.follower) and is_instance_valid(follower_billboard):
		_sync_follower_texture()
		if follower_billboard.visible:
			var fpos := _map_2d(zone_ref.follower.position)
			var dx := fpos.x - follower_billboard.position.x
			if absf(dx) > 0.01 and follower_billboard.sprite != null:
				follower_billboard.sprite.flip_h = dx < 0.0
			var hop := absf(sin(_anim_t * 7.2)) * (0.11 if player_moving else 0.025)
			follower_billboard.position = Vector3(fpos.x, hop, fpos.z)

	for entry in _npc_pairs:
		var n2 := entry["node2d"] as Node2D
		var bb := entry["billboard"] as HD2DSpriteBillboard
		if not is_instance_valid(n2) or not is_instance_valid(bb):
			continue
		var phase: float = float(entry["glance_phase"])
		var n3 := _map_2d(n2.position)
		# Living subtle breathing hop so townsfolk & trainers feel alive!
		var idle_bob := absf(sin(_anim_t * 2.2 + phase)) * 0.035
		bb.position = Vector3(n3.x, idle_bob, n3.z)

		var is_tr := bool(entry["is_trainer"])
		if is_tr:
			if "facing_dir" in n2:
				var fv: Variant = n2.get("facing_dir")
				if fv is Vector2:
					bb.set_facing_dir(fv as Vector2)
			var excl := entry["excl_label"] as Label3D
			if is_instance_valid(excl):
				var tr := n2 as OverworldTrainer
				var defeated := GameState != null and GameState.is_trainer_defeated(tr.trainer_id)
				var dist_m := 99.0
				if is_instance_valid(player_billboard):
					dist_m = n3.distance_to(player_billboard.position)
				# Crisp Pokémon '!' exclamation popup shows above nearby undefeated trainers!
				excl.visible = (not defeated) and dist_m <= 11.5
				if excl.visible:
					excl.position.y = 1.88 + absf(sin(_anim_t * 6.0 + phase)) * 0.14
		else:
			# Townsfolk periodically glance around or turn toward nearby player
			if is_instance_valid(zone_ref.player) and n2.position.distance_to(zone_ref.player.position) <= 56.0:
				var toward := (zone_ref.player.position - n2.position).normalized()
				bb.set_facing_dir(toward)
			else:
				var step_idx := int(floor((_anim_t + phase) * 0.45)) % 4
				var dirs: Array[Vector2] = [Vector2.DOWN, Vector2.LEFT, Vector2.DOWN, Vector2.RIGHT]
				bb.set_facing_dir(dirs[step_idx])

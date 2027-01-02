class_name HD2DArchitectureBuilder
extends RefCounted

## Modular True 3D Pixel-Art Architecture Builder for HD-2D Overworld Towns.
## Replaces flat Sprite3D building cutouts with multi-part MeshInstance3D structures
## (carved stone/basalt foundations, extruded textured walls with distinct front/side trim,
## overhanging pitched or domed roofs, recessed doorways with live door-open/light-spill cues,
## emissive mullioned windows flickering softly in rain/dusk, chimney smoke, swaying cloth
## banners/awnings, hanging lanterns, rotating wind-wheels, and glowing crystal conduits).
##
## Standards:
##  - Strict BaseMaterial3D.TEXTURE_FILTER_NEAREST on every material.
##  - GeometryInstance3D.SHADOW_CASTING_SETTING_ON on structural building meshes.
##  - ZERO floating roof Label3D / text banners (relies on diegetic signposts & roof emblems).

const PX_TO_M: float = 1.0 / 16.0

const TEX_STONE_RUIN: String = "res://assets/tiles/bw2/stone_ruin_bw2.png"
const TEX_CARVED_MASONRY: String = "res://assets/tiles/bw2/carved_masonry_hd2d.png"
const TEX_TEMPLE_WALL: String = "res://assets/tiles/bw2/temple_wall_bw2.png"
const TEX_HUT_WALL: String = "res://assets/tiles/hut_wall_bw2.png"
const TEX_TERRACOTTA: String = "res://assets/textures/hd2d_exterior/tex_terracotta_shingles.png"
const TEX_SLATE_ROOF: String = "res://assets/textures/hd2d_exterior/tex_slate_roof_shingles.png"
const TEX_TIMBER_STUCCO: String = "res://assets/textures/hd2d_exterior/tex_timber_stucco_wall.png"
const TEX_COBBLE_PLAZA: String = "res://assets/textures/hd2d_exterior/tex_cobble_plaza_stone.png"
const TEX_THATCH: String = "res://assets/tiles/thatch_roof_bw2.png"
const TEX_BRIDGE_PLANKS: String = "res://assets/tiles/bw2/bridge_planks_bw2.png"
const TEX_MOSSY_COBBLE: String = "res://assets/tiles/bw2/mossy_cobble_hd2d.png"
const TEX_CLIFF_ROCK: String = "res://assets/tiles/bw2/cliff_rock_bw2.png"
const TEX_LAB_DECK: String = "res://assets/tiles/bw2/lab_obsidian_deck.png"
const TEX_FOSSIL_BONE: String = "res://assets/tiles/fossil_bone_bw2.png"
const TEX_LAVA_FISSURE: String = "res://assets/tiles/bw2/lava_fissure_hd2d.png"


static func build_building_3d(
	b: OverworldBuilding,
	bpos: Vector3,
	anim_registry: Dictionary
) -> Node3D:
	## Builds a true 3D pixel-textured MeshInstance3D structure matching the building's
	## prefab_kind / building_preset and exact 2D footprint_size, wiring live door-open
	## and dusk/rain window flicker cues into anim_registry.
	var kind: String = _resolve_kind(b)
	var fw_m: float = clampf(b.footprint_size.x * PX_TO_M, 4.0, 8.2)
	var fd_m: float = clampf(b.footprint_size.y * PX_TO_M, 2.8, 5.2)

	var root := Node3D.new()
	root.name = "HD2DArch3D_%s" % b.name
	root.position = bpos

	var dusk_ctrl := DuskLightController.new()
	dusk_ctrl.name = "DuskLightController"
	root.add_child(dusk_ctrl)

	var ctx := {
		"root": root,
		"building": b,
		"kind": kind,
		"fw": fw_m,
		"fd": fd_m,
		"dusk_ctrl": dusk_ctrl,
		"anim_registry": anim_registry,
		"phase": fmod(absf(bpos.x * 0.37 + bpos.z * 0.53), TAU),
	}

	match kind:
		"arena_reef":
			_build_arena_reef(ctx)
		"arena_canopy":
			_build_arena_canopy(ctx)
		"arena_basalt", "arena_caldera", "arena_storm_glass", "arena_mire", "arena_glacier", "arena_apex", "geyserwind_hall":
			_build_arena_monument(ctx, kind)
		"battle_tower":
			_build_battle_tower(ctx)
		"fuse_crucible_lab":
			_build_fuse_crucible_observatory(ctx)
		"maritime_museum":
			_build_maritime_museum(ctx)
		"battle_dojo":
			_build_battle_dojo(ctx)
		"ferry_dock":
			_build_ferry_dock(ctx)
		"canopy_treehouse":
			_build_canopy_treehouse(ctx)
		"tournament_tent":
			_build_canvas_tent(ctx, true)
		"supply_tent":
			_build_canvas_tent(ctx, false)
		"route_campfire_cabin":
			_build_campfire_cabin(ctx)
		"mart", "medbay_mart_combo":
			_build_mart_building(ctx, kind == "medbay_mart_combo")
		"apricorn_smithy", "excavation_guildhouse":
			_build_guild_workshop(ctx, kind == "apricorn_smithy")
		"stilt_house", "thermal_longhouse", "citadel_house":
			_build_biome_residence(ctx, kind)
		"syndicate_hq_tower":
			_build_syndicate_hq_tower(ctx)
		"skyscraper_amber", "skyscraper_slate", "skyscraper_glass", "arcade_tower":
			_build_city_skyscraper(ctx, kind)
		_:
			_build_cottage_or_house(ctx, kind)

	# Grounded soft architectural contact shadow framing the full foundation base
	HD2DEnvironment.add_ground_shadow_decal(root, Vector3(0.0, 0.012, 0.08), Vector2(fw_m + 1.15, fd_m + 1.05), 0.44)
	add_gallery_front(root, b, fw_m, fd_m)
	_bake_static_meshes(root, anim_registry)
	return root


static func _resolve_kind(b: OverworldBuilding) -> String:
	if b is PrehistoricBuildingPrefab:
		var pk := (b as PrehistoricBuildingPrefab).prefab_kind.strip_edges().to_lower()
		if not pk.is_empty():
			return pk
	var bid := b.building_id.to_lower()
	if bid.contains("syndicate_hq") or bid.contains("obsidian_syndicate"):
		return "syndicate_hq_tower"
	if bid.contains("arcade"):
		return "arcade_tower"
	if bid.contains("skyscraper") or bid.contains("exchange_tower") or bid.contains("condo_tower") or bid.contains("commerce_tower"):
		if bid.contains("glass"):
			return "skyscraper_glass"
		if bid.contains("slate") or bid.contains("condo"):
			return "skyscraper_slate"
		return "skyscraper_amber"
	match b.building_preset.strip_edges().to_lower():
		"trial_arena":
			if bid.contains("reef"):
				return "arena_reef"
			if bid.contains("canopy"):
				return "arena_canopy"
			if bid.contains("storm") or bid.contains("spark"):
				return "arena_storm_glass"
			if bid.contains("caldera") or bid.contains("ash"):
				return "arena_caldera"
			return "arena_basalt"
		"tech_mart":
			return "mart"
		"player_house":
			return "player_house"
		"rival_house":
			return "rival_house"
		_:
			return "cottage_small"


# ==============================================================================
# Shared True-3D Material & Architectural Component Helpers
# ==============================================================================

static var _arch_mat_cache: Dictionary = {}


static func _mat(tex_path: String, tint: Color, uv_scale: Vector3 = Vector3(2.0, 2.0, 1.0), rough: float = 0.88, metallic: float = 0.0, use_normal: bool = true) -> StandardMaterial3D:
	var key := "%s|%s|%.2f,%.2f,%.2f|%.2f|%.2f|%s" % [tex_path, tint.to_html(false), uv_scale.x, uv_scale.y, uv_scale.z, rough, metallic, str(use_normal)]
	if _arch_mat_cache.has(key):
		var cached := _arch_mat_cache[key] as StandardMaterial3D
		if is_instance_valid(cached):
			return cached
	var m := HD2DEnvironment.make_pixel_mat(tex_path, tint, uv_scale, rough, use_normal).duplicate() as StandardMaterial3D
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.metallic = metallic
	_arch_mat_cache[key] = m
	return m


static func _bake_static_meshes(root: Node3D, anim_registry: Dictionary) -> void:
	## Losslessly merges all static non-animated MeshInstance3D children of a building into
	## 1 shadow-casting + 1 non-shadow-casting ArrayMesh grouped by material (10x draw-call reduction,
	## 100% pixel-identical HD-2D geometry, lighting, UVs, and animations!).
	var skip_nodes: Dictionary = {}
	for d_v in anim_registry.get("animated_doors", []):
		if d_v is Dictionary:
			var de: Dictionary = d_v
			if de.get("leaf_l") is Node:
				skip_nodes[(de["leaf_l"] as Node).get_instance_id()] = true
			if de.get("leaf_r") is Node:
				skip_nodes[(de["leaf_r"] as Node).get_instance_id()] = true
			if de.get("interior_mesh") is Node:
				skip_nodes[(de["interior_mesh"] as Node).get_instance_id()] = true
	for list_k in ["swaying_cloths", "rotating_crystals", "water_wakes"]:
		for e_v in anim_registry.get(list_k, []):
			if e_v is Dictionary and (e_v as Dictionary).get("node") is Node:
				skip_nodes[((e_v as Dictionary)["node"] as Node).get_instance_id()] = true

	var buckets: Dictionary = { true: {}, false: {} } # shadow_bool -> { mat_id -> { "mat": Material, "items": Array } }
	var to_free: Array[MeshInstance3D] = []
	var stack: Array[Array] = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var pair: Array = stack.pop_back()
		var cur: Node = pair[0] as Node
		var cur_xf: Transform3D = pair[1] as Transform3D
		for ch in cur.get_children():
			if skip_nodes.has(ch.get_instance_id()):
				continue
			if ch is MeshInstance3D:
				var mi := ch as MeshInstance3D
				if mi.get_child_count() == 0 and mi.mesh != null and mi.mesh.get_surface_count() == 1:
					var mat: Material = mi.material_override
					if mat == null:
						mat = mi.mesh.surface_get_material(0)
					var ok_mat := mat != null
					if ok_mat and mat is StandardMaterial3D:
						var sm := mat as StandardMaterial3D
						if sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or sm.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
							ok_mat = false
					elif ok_mat and not (mat is StandardMaterial3D):
						ok_mat = false
					if ok_mat:
						var is_sh := mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						var mid := mat.get_instance_id()
						var bdict: Dictionary = buckets[is_sh] as Dictionary
						if not bdict.has(mid):
							bdict[mid] = { "mat": mat, "items": [] }
						(bdict[mid]["items"] as Array).append([mi.mesh, cur_xf * mi.transform])
						to_free.append(mi)
						continue
			if ch is Node3D:
				stack.append([ch, cur_xf * (ch as Node3D).transform])

	if to_free.size() < 4:
		return

	for is_sh in [true, false]:
		var bdict: Dictionary = buckets[is_sh] as Dictionary
		if bdict.is_empty():
			continue
		var merged := ArrayMesh.new()
		for mid in bdict.keys():
			var entry: Dictionary = bdict[mid] as Dictionary
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for item_v in entry["items"]:
				var item: Array = item_v as Array
				st.append_from(item[0] as Mesh, 0, item[1] as Transform3D)
			st.set_material(preload("res://scripts/hd2d/epoch_joinery.gd").cladding(entry["mat"]))
			st.commit(merged)
		if merged.get_surface_count() > 0:
			var baked := MeshInstance3D.new()
			baked.name = "BakedArchStaticShadow" if is_sh else "BakedArchStaticNoShadow"
			baked.mesh = merged
			baked.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if is_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(baked)

	for mi in to_free:
		if is_instance_valid(mi):
			mi.get_parent().remove_child(mi)
			mi.free()


static func _wood_mat(tint: Color, uv_scale: Vector3 = Vector3(2.2, 1.6, 1.0)) -> StandardMaterial3D:
	var m := HD2DEnvironment.make_interior_wood_mat(tint, uv_scale)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return m


static func _plaster_mat(tint: Color, uv_scale: Vector3 = Vector3(2.0, 1.5, 1.0)) -> StandardMaterial3D:
	var m := HD2DEnvironment.make_interior_plaster_mat(tint)
	m.uv1_scale = uv_scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return m


static func _emissive_mat(col: Color, energy: float = 1.65) -> StandardMaterial3D:
	var m := HD2DEnvironment.make_emissive_mat(col, energy)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return m


static func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, shadow: bool = true, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return HD2DEnvironment.add_box(parent, sz, pos, mat, shadow, rot_deg)


static func _add_cyl(parent: Node3D, top_r: float, bot_r: float, h: float, segs: int, pos: Vector3, mat: Material, shadow: bool = true, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _add_dome(parent: Node3D, radius: float, height_scale: float, pos: Vector3, mat: Material, shadow: bool = true, segs: int = 14) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.is_hemisphere = true
	sm.radial_segments = segs
	sm.rings = 7
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.scale = Vector3(1.0, height_scale, 0.88)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _add_pitched_roof(
	parent: Node3D,
	width: float,
	depth: float,
	base_y: float,
	ridge_h: float,
	roof_mat: Material,
	gable_mat: Material,
	trim_mat: Material,
	overhang_x: float = 0.42,
	overhang_z: float = 0.46
) -> void:
	## True 3D overhanging pitched gable roof with sloped planes, extruded ridge beam + end finials,
	## angled gable fascia bargeboards, exposed front rafter tails, and crisp triangular gable ends.
	var half_d := (depth + overhang_z) * 0.5
	var slope_len := sqrt(half_d * half_d + ridge_h * ridge_h) + 0.14
	var slope_ang := rad_to_deg(atan2(ridge_h, half_d))
	var rw := width + overhang_x * 2.0

	# Front (+Z) & Back (-Z) pitched roof slopes
	_add_box(parent, Vector3(rw, 0.15, slope_len), Vector3(0.0, base_y + ridge_h * 0.5 + 0.04, half_d * 0.5), roof_mat, true, Vector3(slope_ang, 0.0, 0.0))
	_add_box(parent, Vector3(rw, 0.15, slope_len), Vector3(0.0, base_y + ridge_h * 0.5 + 0.04, -half_d * 0.5), roof_mat, true, Vector3(-slope_ang, 0.0, 0.0))
	# Extruded ridge cap beam + ornamental end finials & front/back overhang fascia eaves
	_add_box(parent, Vector3(rw + 0.18, 0.22, 0.24), Vector3(0.0, base_y + ridge_h + 0.10, 0.0), trim_mat, true)
	for sx: float in [-1.0, 1.0]:
		_add_box(parent, Vector3(0.16, 0.28, 0.28), Vector3(sx * (rw * 0.5 + 0.08), base_y + ridge_h + 0.14, 0.0), trim_mat, true)
		# Angled gable fascia bargeboards framing left & right roof ends!
		_add_box(parent, Vector3(0.13, 0.20, slope_len + 0.06), Vector3(sx * (rw * 0.5 - 0.03), base_y + ridge_h * 0.5 + 0.02, half_d * 0.5), trim_mat, true, Vector3(slope_ang, 0.0, 0.0))
		_add_box(parent, Vector3(0.13, 0.20, slope_len + 0.06), Vector3(sx * (rw * 0.5 - 0.03), base_y + ridge_h * 0.5 + 0.02, -half_d * 0.5), trim_mat, true, Vector3(-slope_ang, 0.0, 0.0))
	_add_box(parent, Vector3(rw + 0.08, 0.12, 0.14), Vector3(0.0, base_y + 0.03, half_d), trim_mat, true)
	_add_box(parent, Vector3(rw + 0.08, 0.12, 0.14), Vector3(0.0, base_y + 0.03, -half_d), trim_mat, true)
	# Exposed timber/bronze rafter tails under the overhanging front eave
	var raf_cnt := clampi(int(round(width * 1.4)), 4, 8)
	for ri in range(raf_cnt):
		var rx := -width * 0.44 + (float(ri) / maxf(1.0, float(raf_cnt - 1))) * (width * 0.88)
		_add_box(parent, Vector3(0.09, 0.10, 0.34), Vector3(rx, base_y - 0.02, depth * 0.5 + overhang_z * 0.26), trim_mat, false)
	# Crisp 6-tier beveled gable infill along left/right side walls (tucked neatly behind bargeboards)
	for step_i in range(6):
		var frac := (float(step_i) + 0.5) / 6.0
		var step_d := maxf(0.24, depth * (1.0 - frac))
		var step_y := base_y + ridge_h * frac
		_add_box(parent, Vector3(width - 0.04, ridge_h * 0.20, step_d), Vector3(0.0, step_y, 0.0), gable_mat, true)


static func _add_hipped_roof(
	parent: Node3D,
	width: float,
	depth: float,
	base_y: float,
	ridge_h: float,
	roof_mat: Material,
	trim_mat: Material,
	overhang_x: float = 0.42,
	overhang_z: float = 0.44
) -> void:
	## True 4-sided sculpted hipped roof built via SurfaceTool ArrayMesh (proper facet normals,
	## crisp pixel UV mapping, overhanging eaves, corner hip ribs, and extruded top ridge beam).
	var hw := (width + overhang_x * 2.0) * 0.5
	var hd := (depth + overhang_z * 2.0) * 0.5
	var ridge_hw := maxf(0.32, hw - hd * 0.72)

	var fl := Vector3(-hw, base_y, hd)
	var fr := Vector3(hw, base_y, hd)
	var br := Vector3(hw, base_y, -hd)
	var bl := Vector3(-hw, base_y, -hd)
	var rl := Vector3(-ridge_hw, base_y + ridge_h, 0.0)
	var rr := Vector3(ridge_hw, base_y + ridge_h, 0.0)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Clockwise outward-facing triangles for Godot CULL_BACK: normal = (c - a) x (b - a)
	var add_tri := func(a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
		var n := (c - a).cross(b - a).normalized()
		st.set_normal(n)
		st.set_uv(ua)
		st.add_vertex(a)
		st.set_normal(n)
		st.set_uv(ub)
		st.add_vertex(b)
		st.set_normal(n)
		st.set_uv(uc)
		st.add_vertex(c)

	# Front (+Z) trapezoid slope (CW from +Z: fl -> rl -> rr, fl -> rr -> fr)
	add_tri.call(fl, rl, rr, Vector2(0.0, 1.0), Vector2(0.2, 0.0), Vector2(0.8, 0.0))
	add_tri.call(fl, rr, fr, Vector2(0.0, 1.0), Vector2(0.8, 0.0), Vector2(1.0, 1.0))
	# Back (-Z) trapezoid slope (CW from -Z: br -> rr -> rl, br -> rl -> bl)
	add_tri.call(br, rr, rl, Vector2(0.0, 1.0), Vector2(0.2, 0.0), Vector2(0.8, 0.0))
	add_tri.call(br, rl, bl, Vector2(0.0, 1.0), Vector2(0.8, 0.0), Vector2(1.0, 1.0))
	# Right (+X) triangular hip slope (CW from +X: fr -> rr -> br)
	add_tri.call(fr, rr, br, Vector2(0.0, 1.0), Vector2(0.5, 0.0), Vector2(1.0, 1.0))
	# Left (-X) triangular hip slope (CW from -X: bl -> rl -> fl)
	add_tri.call(bl, rl, fl, Vector2(0.0, 1.0), Vector2(0.5, 0.0), Vector2(1.0, 1.0))
	# Underside soffit cap (CW from -Y: fl -> fr -> br, fl -> br -> bl)
	add_tri.call(fl, fr, br, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0))
	add_tri.call(fl, br, bl, Vector2(0.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0))

	var mi := MeshInstance3D.new()
	mi.name = "HippedRoofMesh3D"
	mi.mesh = st.commit()
	mi.material_override = roof_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)

	# Extruded ridge cap beam + ornamental finials + perimeter overhang fascia eaves
	_add_box(parent, Vector3(ridge_hw * 2.0 + 0.24, 0.20, 0.22), Vector3(0.0, base_y + ridge_h + 0.06, 0.0), trim_mat, true)
	for sx: float in [-1.0, 1.0]:
		_add_box(parent, Vector3(0.16, 0.28, 0.16), Vector3(sx * (ridge_hw + 0.08), base_y + ridge_h + 0.14, 0.0), trim_mat, true)
	_add_box(parent, Vector3(hw * 2.0 + 0.08, 0.14, 0.14), Vector3(0.0, base_y - 0.02, hd), trim_mat, true)
	_add_box(parent, Vector3(hw * 2.0 + 0.08, 0.14, 0.14), Vector3(0.0, base_y - 0.02, -hd), trim_mat, true)
	_add_box(parent, Vector3(0.14, 0.14, hd * 2.0 + 0.08), Vector3(-hw, base_y - 0.02, 0.0), trim_mat, true)
	_add_box(parent, Vector3(0.14, 0.14, hd * 2.0 + 0.08), Vector3(hw, base_y - 0.02, 0.0), trim_mat, true)
	# Exposed eave brackets under front overhang
	var raf_cnt := clampi(int(round(width * 1.3)), 4, 8)
	for ri in range(raf_cnt):
		var rx := -width * 0.44 + (float(ri) / maxf(1.0, float(raf_cnt - 1))) * (width * 0.88)
		_add_box(parent, Vector3(0.09, 0.10, 0.30), Vector3(rx, base_y - 0.08, depth * 0.5 + overhang_z * 0.25), trim_mat, false)


static func _add_roof_dormer(
	ctx: Dictionary,
	pos: Vector3,
	w: float,
	h: float,
	d: float,
	wall_mat: Material,
	roof_mat: Material,
	trim_mat: Material,
	glow_col: Color = Color("#FFD474")
) -> void:
	## Protruding gabled attic dormer window projecting cleanly out of a sloped roof plane!
	var parent := ctx["root"] as Node3D
	var droot := Node3D.new()
	droot.name = "RoofDormer3D"
	droot.position = pos
	parent.add_child(droot)

	_add_box(droot, Vector3(w, h, d), Vector3(0.0, h * 0.5, 0.0), wall_mat, true)
	# Miniature gabled cross-roof (slopes left/right along X, ridge along Z!)
	var d_ridge := h * 0.52
	var half_w := (w + 0.26) * 0.5
	var s_len := sqrt(half_w * half_w + d_ridge * d_ridge) + 0.08
	var s_ang := rad_to_deg(atan2(d_ridge, half_w))
	_add_box(droot, Vector3(s_len, 0.09, d + 0.34), Vector3(-half_w * 0.5, h + d_ridge * 0.5, 0.05), roof_mat, true, Vector3(0.0, 0.0, s_ang))
	_add_box(droot, Vector3(s_len, 0.09, d + 0.34), Vector3(half_w * 0.5, h + d_ridge * 0.5, 0.05), roof_mat, true, Vector3(0.0, 0.0, -s_ang))
	_add_box(droot, Vector3(0.12, 0.12, d + 0.42), Vector3(0.0, h + d_ridge + 0.04, 0.06), trim_mat, true)
	# Front gable triangle infill + glowing mullioned dormer window
	_add_box(droot, Vector3(w * 0.62, d_ridge * 0.68, 0.12), Vector3(0.0, h + d_ridge * 0.34, d * 0.5 - 0.04), wall_mat, false)
	var win_m := _window_glass(glow_col, false)
	var wsx := w * 0.64
	var wsy := h * 0.66
	_add_box(droot, Vector3(wsx + 0.10, wsy + 0.10, 0.07), Vector3(0.0, h * 0.52, d * 0.5 + 0.01), trim_mat, false)
	_add_box(droot, Vector3(wsx, wsy, 0.09), Vector3(0.0, h * 0.52, d * 0.5 + 0.02), win_m, false)
	_add_box(droot, Vector3(0.04, wsy + 0.02, 0.10), Vector3(0.0, h * 0.52, d * 0.5 + 0.03), trim_mat, false)
	_add_box(droot, Vector3(wsx + 0.16, 0.06, 0.14), Vector3(0.0, h * 0.52 - wsy * 0.5 - 0.04, d * 0.5 + 0.05), trim_mat, false)
	_register_flicker_window(ctx, win_m, null, 0.26, 1.36)


static func _add_chamfered_quoins(parent: Node3D, w: float, d: float, base_y: float, h: float, quoin_mat: Material, q_sz: float = 0.28) -> void:
	## Alternating stepped stone/timber corner quoins interlocking up all 4 corners for true relief!
	var tiers := clampi(int(round(h / 0.38)), 4, 8)
	var tier_h := h / float(tiers)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			for ti in range(tiers):
				var long_x := (ti % 2 == 0)
				var qx := q_sz * (1.42 if long_x else 0.92)
				var qz := q_sz * (0.92 if long_x else 1.42)
				var cy := base_y + (float(ti) + 0.5) * tier_h
				var cx := sx * (w * 0.5 - qx * 0.34 + 0.04)
				var cz := sz * (d * 0.5 - qz * 0.34 + 0.04)
				_add_box(parent, Vector3(qx, tier_h * 0.88, qz), Vector3(cx, cy, cz), quoin_mat, true)


static func _add_recessed_entry_porch(
	parent: Node3D,
	front_z: float,
	floor_y: float,
	porch_w: float,
	porch_h: float,
	porch_d: float,
	post_mat: Material,
	roof_mat: Material,
	step_mat: Material,
	trim_mat: Material,
	is_gabled: bool = true,
	striped_col_a: Color = Color.TRANSPARENT,
	striped_col_b: Color = Color.TRANSPARENT
) -> void:
	## Layered B2W2 entry porch: stepped stone stairs, timber/stone support posts + knee braces,
	## and either a protruding miniature gabled porch pediment roof or striped fabric awning!
	var p_z := front_z + porch_d * 0.5
	# Stepped stone foundation platform + 2 crisp descending entrance stairs
	_add_box(parent, Vector3(porch_w + 0.24, maxf(0.14, floor_y), porch_d + 0.14), Vector3(0.0, floor_y * 0.5, p_z), step_mat, true)
	if floor_y >= 0.20:
		_add_box(parent, Vector3(porch_w * 0.72, floor_y * 0.54, 0.32), Vector3(0.0, floor_y * 0.27, front_z + porch_d + 0.20), step_mat, true)
		_add_box(parent, Vector3(porch_w * 0.66, maxf(0.09, floor_y * 0.24), 0.28), Vector3(0.0, maxf(0.045, floor_y * 0.12), front_z + porch_d + 0.44), step_mat, true)

	# Chamfered support posts + stone plinths + diagonal timber knee-braces
	var post_x := porch_w * 0.5 - 0.14
	var post_z := front_z + porch_d - 0.12
	for sx: float in [-1.0, 1.0]:
		_add_box(parent, Vector3(0.24, 0.20, 0.24), Vector3(sx * post_x, floor_y + 0.10, post_z), step_mat, true)
		_add_box(parent, Vector3(0.15, porch_h, 0.15), Vector3(sx * post_x, floor_y + porch_h * 0.5, post_z), post_mat, true)
		# Diagonal knee brace connecting post to header beam
		_add_box(parent, Vector3(0.32, 0.09, 0.09), Vector3(sx * (post_x - 0.16), floor_y + porch_h - 0.16, post_z), post_mat, false, Vector3(0.0, 0.0, -sx * 42.0))
	# Horizontal porch header beam + side tie beams
	_add_box(parent, Vector3(porch_w + 0.16, 0.14, 0.18), Vector3(0.0, floor_y + porch_h, post_z), trim_mat, true)
	for sx: float in [-1.0, 1.0]:
		_add_box(parent, Vector3(0.14, 0.14, porch_d + 0.12), Vector3(sx * post_x, floor_y + porch_h, p_z), trim_mat, true)

	var roof_y := floor_y + porch_h + 0.06
	if striped_col_a.a > 0.1 and striped_col_b.a > 0.1:
		# Striped fabric porch awning sloping cleanly over the porch posts
		var ma := _mat(TEX_STONE_RUIN, striped_col_a, Vector3.ONE, 0.88, 0.0, false)
		var mb := _mat(TEX_STONE_RUIN, striped_col_b, Vector3.ONE, 0.88, 0.0, false)
		var stripes := 6
		var sw := (porch_w + 0.28) / float(stripes)
		for si in range(stripes):
			var sx := -(porch_w + 0.28) * 0.5 + (float(si) + 0.5) * sw
			_add_box(parent, Vector3(sw, 0.09, porch_d + 0.34), Vector3(sx, roof_y + 0.10, p_z + 0.08), ma if (si % 2 == 0) else mb, true, Vector3(18.0, 0.0, 0.0))
			# Scalloped front valance drop
			_add_box(parent, Vector3(sw * 0.94, 0.16, 0.05), Vector3(sx, roof_y - 0.04, front_z + porch_d + 0.18), ma if (si % 2 == 0) else mb, false)
	elif is_gabled:
		# Protruding miniature triangular gabled porch canopy (ridge running front-to-back!)
		var ridge_h := 0.54
		var hw := (porch_w + 0.44) * 0.5
		var s_len := sqrt(hw * hw + ridge_h * ridge_h) + 0.08
		var s_ang := rad_to_deg(atan2(ridge_h, hw))
		_add_box(parent, Vector3(s_len, 0.11, porch_d + 0.38), Vector3(-hw * 0.5, roof_y + ridge_h * 0.5, p_z + 0.06), roof_mat, true, Vector3(0.0, 0.0, s_ang))
		_add_box(parent, Vector3(s_len, 0.11, porch_d + 0.38), Vector3(hw * 0.5, roof_y + ridge_h * 0.5, p_z + 0.06), roof_mat, true, Vector3(0.0, 0.0, -s_ang))
		_add_box(parent, Vector3(0.14, 0.14, porch_d + 0.46), Vector3(0.0, roof_y + ridge_h + 0.05, p_z + 0.08), trim_mat, true)
		# Crisp gable pediment infill
		_add_box(parent, Vector3(porch_w * 0.64, ridge_h * 0.58, 0.10), Vector3(0.0, roof_y + ridge_h * 0.32, post_z), trim_mat, false)
	else:
		# Sloped lean-to porch roof
		_add_box(parent, Vector3(porch_w + 0.40, 0.12, porch_d + 0.36), Vector3(0.0, roof_y + 0.12, p_z + 0.06), roof_mat, true, Vector3(16.0, 0.0, 0.0))


static func _add_side_wing(
	ctx: Dictionary,
	side_sign: float,
	main_w: float,
	main_d: float,
	floor_y: float,
	wing_w: float,
	wing_h: float,
	wing_d: float,
	z_offset: float,
	wall_mat: Material,
	roof_mat: Material,
	trim_mat: Material,
	stone_mat: Material,
	glow_col: Color = Color("#FFCA68"),
	shutter_col: Color = Color("#345C68"),
	flower_col: Color = Color("#E86852")
) -> void:
	## L-shaped architectural side wing with stepped foundation, corner quoins, pitched roof +
	## angled bargeboard trim, and a shuttered front window with flower box to eliminate cube footprints!
	var parent := ctx["root"] as Node3D
	var wroot := Node3D.new()
	wroot.name = "SideWing3D_%s" % ("R" if side_sign > 0.0 else "L")
	var cx := side_sign * (main_w * 0.5 + wing_w * 0.34)
	wroot.position = Vector3(cx, 0.0, z_offset)
	parent.add_child(wroot)

	# Stepped stone foundation base
	if floor_y > 0.06:
		_add_box(wroot, Vector3(wing_w + 0.24, floor_y, wing_d + 0.24), Vector3(0.0, floor_y * 0.5, 0.0), stone_mat, true)
	# Wing walls + corner quoins on the outer edge
	_add_box(wroot, Vector3(wing_w, wing_h, wing_d), Vector3(0.0, floor_y + wing_h * 0.5, 0.0), wall_mat, true)
	for sz: float in [-1.0, 1.0]:
		for ti in range(4):
			var th := wing_h * 0.23
			_add_box(wroot, Vector3(0.22 if (ti % 2 == 0) else 0.16, th * 0.86, 0.16 if (ti % 2 == 0) else 0.22),
				Vector3(side_sign * (wing_w * 0.5 - 0.04), floor_y + (float(ti) + 0.5) * (wing_h / 4.0), sz * (wing_d * 0.5 - 0.04)), stone_mat, true)

	# Overhanging pitched side-wing roof with ridge beam & gable bargeboards
	_add_pitched_roof(wroot, wing_w, wing_d, floor_y + wing_h, maxf(0.62, wing_d * 0.30), roof_mat, wall_mat, trim_mat, 0.30, 0.34)

	# Front shuttered window + flower box on the projecting wing face
	var sh_m := _wood_mat(shutter_col)
	var wing_win_pos := Vector3(cx + side_sign * 0.06, floor_y + wing_h * 0.54, z_offset + wing_d * 0.5 + 0.02)
	_add_mullioned_window(ctx, wing_win_pos, Vector2(minf(0.62, wing_w * 0.44), minf(0.68, wing_h * 0.44)), trim_mat, stone_mat, glow_col, 0.0, false, true, sh_m, true, flower_col)


static func _add_timber_balcony(
	parent: Node3D,
	pos: Vector3,
	bal_w: float,
	bal_d: float,
	deck_mat: Material,
	rail_mat: Material,
	rot_y_deg: float = 0.0
) -> void:
	## Projecting upper timber balcony with carved underside brackets, plank deck & turned balustrade!
	var broot := Node3D.new()
	broot.name = "TimberBalcony3D"
	broot.position = pos
	broot.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	parent.add_child(broot)

	_add_box(broot, Vector3(bal_w, 0.11, bal_d), Vector3(0.0, 0.0, bal_d * 0.5), deck_mat, true)
	# Underside diagonal support corbels
	for bx: float in [-bal_w * 0.40, 0.0, bal_w * 0.40]:
		_add_box(broot, Vector3(0.11, 0.34, 0.11), Vector3(bx, -0.18, bal_d * 0.36), rail_mat, true, Vector3(36.0, 0.0, 0.0))
	# Balustrade corner posts, top rail & vertical spindles
	var rh := 0.46
	for sx: float in [-1.0, 1.0]:
		_add_box(broot, Vector3(0.10, rh, 0.10), Vector3(sx * (bal_w * 0.5 - 0.05), rh * 0.5, bal_d - 0.05), rail_mat, true)
		_add_box(broot, Vector3(0.07, 0.07, bal_d), Vector3(sx * (bal_w * 0.5 - 0.05), rh - 0.04, bal_d * 0.5), rail_mat, true)
	_add_box(broot, Vector3(bal_w, 0.08, 0.08), Vector3(0.0, rh - 0.03, bal_d - 0.05), rail_mat, true)
	var sp_cnt := clampi(int(round(bal_w * 3.2)), 4, 10)
	for si in range(sp_cnt):
		var sx := -bal_w * 0.42 + (float(si) / maxf(1.0, float(sp_cnt - 1))) * (bal_w * 0.84)
		_add_box(broot, Vector3(0.05, rh - 0.08, 0.05), Vector3(sx, rh * 0.48, bal_d - 0.05), rail_mat, false)


static func _add_wall_lantern_and_sign(
	ctx: Dictionary,
	pos: Vector3,
	bracket_mat: Material,
	board_col: Color,
	emblem_col: Color,
	glow_col: Color = Color("#FFC658"),
	side_dir: float = 1.0
) -> void:
	## Wall-mounted wrought-iron lantern + swaying hanging carved signboard projecting off facade!
	var parent := ctx["root"] as Node3D
	var sroot := Node3D.new()
	sroot.name = "WallLanternSign3D"
	sroot.position = pos
	parent.add_child(sroot)

	# Horizontal iron bracket + diagonal brace
	_add_box(sroot, Vector3(0.62, 0.06, 0.06), Vector3(side_dir * 0.30, 0.0, 0.0), bracket_mat, false)
	_add_box(sroot, Vector3(0.32, 0.05, 0.05), Vector3(side_dir * 0.14, -0.14, 0.0), bracket_mat, false, Vector3(0.0, 0.0, side_dir * 40.0))

	# Hanging warm glowing wall lantern at bracket tip
	var lan_m := _emissive_mat(glow_col, 1.85)
	_add_box(sroot, Vector3(0.18, 0.06, 0.18), Vector3(side_dir * 0.56, -0.12, 0.0), bracket_mat, false)
	_add_box(sroot, Vector3(0.14, 0.18, 0.14), Vector3(side_dir * 0.56, -0.24, 0.0), lan_m, false)
	_add_box(sroot, Vector3(0.18, 0.05, 0.18), Vector3(side_dir * 0.56, -0.34, 0.0), bracket_mat, false)
	var lt := HD2DEnvironment.add_omni_glow(sroot, Vector3(side_dir * 0.56, -0.24, 0.28), glow_col, 0.42, 3.6)
	_register_flicker_window(ctx, lan_m, lt, 0.42, 1.55)

	# Swaying carved hanging wooden signboard beside lantern
	var board_piv := Node3D.new()
	board_piv.position = Vector3(side_dir * 0.24, -0.04, 0.0)
	sroot.add_child(board_piv)
	var b_mat := _wood_mat(board_col)
	var e_mat := _mat(TEX_STONE_RUIN, emblem_col, Vector3.ONE, 0.55, 0.25, false)
	_add_box(board_piv, Vector3(0.36, 0.30, 0.055), Vector3(0.0, -0.20, 0.0), b_mat, true)
	_add_box(board_piv, Vector3(0.40, 0.045, 0.07), Vector3(0.0, -0.06, 0.0), bracket_mat, false)
	_add_box(board_piv, Vector3(0.40, 0.045, 0.07), Vector3(0.0, -0.34, 0.0), bracket_mat, false)
	_add_box(board_piv, Vector3(0.16, 0.16, 0.075), Vector3(0.0, -0.20, 0.0), e_mat, false, Vector3(0.0, 0.0, 45.0))

	var reg := ctx["anim_registry"] as Dictionary
	var b_list: Array = reg.get("swaying_cloths", []) as Array
	b_list.append({
		"node": board_piv,
		"axis": "x",
		"amp": 0.09,
		"speed": 2.1,
		"phase": float(ctx["phase"]) + float(b_list.size()) * 0.87,
	})
	reg["swaying_cloths"] = b_list


static func _register_flicker_window(ctx: Dictionary, mat: StandardMaterial3D, light: OmniLight3D, base_energy: float, dusk_energy: float) -> void:
	var dusk_ctrl := ctx["dusk_ctrl"] as DuskLightController
	if dusk_ctrl != null:
		if mat != null:
			dusk_ctrl.register_emissive_material(mat, dusk_energy, base_energy)
		if light != null:
			dusk_ctrl.register_light(light, dusk_energy * 0.92, base_energy * 0.35, 0.14)
	var reg := ctx["anim_registry"] as Dictionary
	var win_list: Array = reg.get("flicker_windows", []) as Array
	win_list.append({
		"mat": mat,
		"light": light,
		"base_e": base_energy,
		"dusk_e": dusk_energy,
		"phase": float(ctx["phase"]) + float(win_list.size()) * 1.13,
	})
	reg["flicker_windows"] = win_list


# A warm room behind curtains or cool reflected sky over an office partition.
# Share the pixels across facades, keeping flicker energy local to each building.
static var _panes: Dictionary = {}


static func _window_glass(tint: Color, office: bool) -> StandardMaterial3D:
	if not _panes.has(office):
		var img := Image.create(20, 24, false, Image.FORMAT_RGBA8)
		for y in range(24):
			for x in range(20):
				var edge := mini(x, 19 - x)
				var shade := Color("#416383").lerp(Color("#cce6ec"), float(y) / 23.0) if office else Color("#925540").lerp(Color("#ffdfa1"), float(y) / 19.0)
				if office:
					if x + y in [12, 13, 14, 17, 28]:
						shade = shade.lightened(0.33)
					if y > 16 + (x / 5) % 3:
						shade = Color("#375473")
					if y == 6 or x == 13:
						shade = Color("#193148")
				else:
					if edge < maxi(2, 6 - y / 3) or (edge < 4 and y > 16):
						shade = Color("#98513e") if edge % 2 == 0 else Color("#c77853")
					if y == 14 and edge < 4:
						shade = Color("#efb655")
					if y > 18 and (x in [7, 8, 9, 12, 13] or y == 23):
						shade = Color("#774739")
				if edge == 0 or y == 0 or y == 23:
					shade = Color("#32293c")
				img.set_pixel(x, y, shade)
		_panes[office] = ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _panes[office]
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_color = Color("#c4d5e0") if office else Color("#dcbfa8")
	mat.roughness = 0.41
	mat.emission_enabled = true
	mat.emission_texture = _panes[office]
	mat.emission = tint
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.emission_energy_multiplier = 0.28
	return mat


static func _add_mullioned_window(
	ctx: Dictionary,
	pos: Vector3,
	sz: Vector2,
	frame_mat: Material,
	sill_mat: Material,
	glow_col: Color = Color("#FFCA68"),
	rot_y_deg: float = 0.0,
	add_spill_light: bool = false,
	add_shutters: bool = false,
	shutter_mat: Material = null,
	add_flower_box: bool = false,
	flower_col: Color = Color("#E86852")
) -> void:
	var parent := ctx["root"] as Node3D
	var wnode := Node3D.new()
	wnode.position = pos
	wnode.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	parent.add_child(wnode)

	var win_mat := _window_glass(glow_col, false)
	# Frame surround, emissive glass pane, cross mullions & protruding windowsill
	_add_box(wnode, Vector3(sz.x + 0.16, sz.y + 0.16, 0.10), Vector3(0.0, 0.0, 0.0), frame_mat, false)
	_add_box(wnode, Vector3(sz.x, sz.y, 0.12), Vector3(0.0, 0.0, 0.01), win_mat, false)
	_add_box(wnode, Vector3(0.055, sz.y + 0.04, 0.14), Vector3(0.0, 0.0, 0.02), frame_mat, false)
	_add_box(wnode, Vector3(sz.x + 0.04, 0.055, 0.14), Vector3(0.0, 0.04, 0.02), frame_mat, false)
	_add_box(wnode, Vector3(sz.x + 0.24, 0.09, 0.18), Vector3(0.0, -sz.y * 0.5 - 0.07, 0.04), sill_mat, false)

	# Optional wooden louvered shutters flanking window!
	if add_shutters:
		var sm := shutter_mat if shutter_mat != null else frame_mat
		var sh_w := clampf(sz.x * 0.34, 0.18, 0.28)
		for sx: float in [-1.0, 1.0]:
			_add_box(wnode, Vector3(sh_w, sz.y + 0.08, 0.07), Vector3(sx * (sz.x * 0.5 + 0.09 + sh_w * 0.45), 0.0, 0.04), sm, true, Vector3(0.0, -sx * 10.0, 0.0))

	# Optional projecting timber flower box with lush greenery & vivid pixel blossom dots!
	if add_flower_box:
		var box_m := _wood_mat(Color("#5C371C"))
		var box_trim := _wood_mat(Color("#3C2311"))
		var leaf_m := _mat(TEX_THATCH, Color("#3B9444"), Vector3.ONE, 0.86, 0.0, false)
		var leaf_lt := _mat(TEX_THATCH, Color("#58B454"), Vector3.ONE, 0.84, 0.0, false)
		var flw_m := _mat(TEX_STONE_RUIN, flower_col, Vector3.ONE, 0.78, 0.0, false)
		var flw_acc := _mat(TEX_STONE_RUIN, Color("#FFF4D4"), Vector3.ONE, 0.78, 0.0, false)
		var by := -sz.y * 0.5 - 0.18
		_add_box(wnode, Vector3(sz.x + 0.26, 0.18, 0.25), Vector3(0.0, by, 0.12), box_m, true)
		_add_box(wnode, Vector3(sz.x + 0.30, 0.045, 0.27), Vector3(0.0, by + 0.08, 0.12), box_trim, false)
		_add_box(wnode, Vector3(sz.x + 0.22, 0.13, 0.22), Vector3(0.0, by + 0.14, 0.13), leaf_m, false)
		_add_box(wnode, Vector3(sz.x + 0.10, 0.09, 0.18), Vector3(0.0, by + 0.20, 0.15), leaf_lt, false)
		for fx_i in range(4):
			var fx := -sz.x * 0.36 + float(fx_i) * (sz.x * 0.24)
			var fy_off := 0.02 if (fx_i % 2 == 0) else -0.015
			_add_box(wnode, Vector3(0.11, 0.11, 0.11), Vector3(fx, by + 0.22 + fy_off, 0.17), flw_m if (fx_i != 2) else flw_acc, false)

	var wlight: OmniLight3D = null
	if add_spill_light:
		wlight = HD2DEnvironment.add_omni_glow(wnode, Vector3(0.0, 0.0, 0.52), glow_col, 0.32, 3.6)
	_register_flicker_window(ctx, win_mat, wlight, 0.26, 1.36)


static var _doorway_opening_albedo_tex: ImageTexture = null
static var _doorway_opening_emissive_tex: ImageTexture = null


static func _ensure_doorway_opening_textures() -> void:
	if _doorway_opening_albedo_tex != null and _doorway_opening_emissive_tex != null:
		return
	var w := 32
	var h := 40
	var img_a := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var img_e := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var ty := float(y) / float(h - 1) # 0 = top dark shadow, 1 = bottom warm threshold floor
		for x in range(w):
			var tx := absf((float(x) + 0.5) / float(w) - 0.5) * 2.0 # 0 = center, 1 = jamb edge
			# Strong dark ambient occlusion at top lintel & side jamb edges so the doorway unmistakably reads as an open room!
			var edge_ao := clampf(1.0 - smoothstep(0.62, 1.0, tx) * 0.72, 0.22, 1.0)
			var top_ao := smoothstep(0.18, 0.92, ty)
			var checker := 1.0 if ((x / 4 + y / 4) % 2 == 0) else 0.90
			var floor_band := smoothstep(0.68, 0.98, ty)
			# Deep unlit obsidian-indigo upper interior fading gently to subtle warm interior wood/stone floor near bottom
			var base_col := Color(0.035, 0.032, 0.052).lerp(Color(0.14, 0.10, 0.085), top_ao * edge_ao)
			base_col = base_col.lerp(Color(0.36, 0.24, 0.14) * checker, floor_band * edge_ao)
			# Crisp 1px dark shadow border along left, right, and top jamb edges
			if x <= 1 or x >= w - 2 or y <= 2:
				base_col = Color(0.025, 0.022, 0.038)
			img_a.set_pixel(x, y, base_col)
			# Emissive mask concentrated ONLY on the lower floor light-spill band (upper doorway stays genuinely dark!)
			var e_val := pow(floor_band, 1.35) * edge_ao * 0.92 + smoothstep(0.45, 0.85, ty) * (1.0 - tx * 0.8) * 0.14
			if x <= 1 or x >= w - 2 or y <= 3:
				e_val = 0.0
			img_e.set_pixel(x, y, Color(e_val, e_val, e_val, 1.0))
	_doorway_opening_albedo_tex = ImageTexture.create_from_image(img_a)
	_doorway_opening_emissive_tex = ImageTexture.create_from_image(img_e)


static func _add_interactive_doorway(
	ctx: Dictionary,
	front_z: float,
	floor_y: float,
	door_w: float,
	door_h: float,
	frame_mat: Material,
	leaf_mat: Material,
	step_mat: Material,
	mat_accent_col: Color = Color("#C8523A"),
	glow_col: Color = Color("#FFD072"),
	is_double_slide: bool = true
) -> void:
	## Recessed doorway with stone/timber threshold steps, welcome mat, true dark 3D interior opening
	## proud of the facade wall, pocket-retracting animated door leaves, and warm interior light-spill cue!
	_ensure_doorway_opening_textures()
	var parent := ctx["root"] as Node3D
	var b := ctx["building"] as OverworldBuilding

	var door_root := Node3D.new()
	door_root.name = "InteractiveDoor3D"
	door_root.position = Vector3(0.0, floor_y, front_z)
	parent.add_child(door_root)

	# Threshold step + warm woven welcome mat in front of door
	_add_box(door_root, Vector3(door_w + 0.62, maxf(0.14, floor_y + 0.08), 0.56), Vector3(0.0, -floor_y * 0.5 + 0.02, 0.30), step_mat, true)
	var welcome_mat := _mat(TEX_MOSSY_COBBLE, mat_accent_col, Vector3(1.4, 1.0, 1.0), 0.94, 0.0, false)
	_add_box(door_root, Vector3(door_w + 0.12, 0.035, 0.44), Vector3(0.0, -floor_y + 0.03, 0.72), welcome_mat, false)

	# Outer jambs & carved lintel protruding cleanly past the front wall (z: -0.02..+0.26) creating genuine 3D recess depth!
	var jamb_w := 0.16
	_add_box(door_root, Vector3(jamb_w, door_h + 0.16, 0.28), Vector3(-door_w * 0.5 - jamb_w * 0.5, door_h * 0.5, 0.12), frame_mat, true)
	_add_box(door_root, Vector3(jamb_w, door_h + 0.16, 0.28), Vector3(door_w * 0.5 + jamb_w * 0.5, door_h * 0.5, 0.12), frame_mat, true)
	_add_box(door_root, Vector3(door_w + jamb_w * 2.0 + 0.16, 0.22, 0.34), Vector3(0.0, door_h + 0.10, 0.14), frame_mat, true)

	# Dark inner recess reveal walls (left, right, top soffit) + warm interior floor threshold extending into the opening!
	var recess_dark_mat := StandardMaterial3D.new()
	recess_dark_mat.albedo_color = Color(0.04, 0.035, 0.055)
	recess_dark_mat.roughness = 0.98
	recess_dark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_add_box(door_root, Vector3(0.035, door_h - 0.02, 0.18), Vector3(-door_w * 0.5 + 0.015, door_h * 0.5, 0.14), recess_dark_mat, false)
	_add_box(door_root, Vector3(0.035, door_h - 0.02, 0.18), Vector3(door_w * 0.5 - 0.015, door_h * 0.5, 0.14), recess_dark_mat, false)
	_add_box(door_root, Vector3(door_w, 0.04, 0.18), Vector3(0.0, door_h - 0.015, 0.14), recess_dark_mat, false)
	var recess_floor_mat := _wood_mat(Color("#5A3E24"), Vector3(1.2, 1.0, 1.0))
	_add_box(door_root, Vector3(door_w - 0.02, 0.035, 0.18), Vector3(0.0, 0.018, 0.14), recess_floor_mat, false)

	# True recessed dark doorway opening portal strictly IN FRONT of front_z (z = +0.058, clearing all wall/trim geometry!)
	var interior_mat := StandardMaterial3D.new()
	interior_mat.albedo_texture = _doorway_opening_albedo_tex
	interior_mat.albedo_color = Color.WHITE
	interior_mat.emission_enabled = true
	interior_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	interior_mat.emission_texture = _doorway_opening_emissive_tex
	interior_mat.emission = glow_col
	interior_mat.emission_energy_multiplier = 0.22
	interior_mat.roughness = 0.96
	interior_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	interior_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var interior_mesh := MeshInstance3D.new()
	interior_mesh.name = "InteriorOpeningPortal"
	var iqm := QuadMesh.new()
	iqm.size = Vector2(door_w - 0.02, door_h - 0.02)
	interior_mesh.mesh = iqm
	interior_mesh.position = Vector3(0.0, door_h * 0.5, 0.058)
	interior_mesh.material_override = interior_mat
	interior_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	door_root.add_child(interior_mesh)

	# Animated Door Leaves seated cleanly IN FRONT of the dark opening (z = +0.145) & inside the outer jambs (z = +0.26)!
	# Anchored on jamb edge pivots so leaves retract smoothly straight into the doorframe pockets without clipping walls or windows!
	var leaf_l := Node3D.new()
	leaf_l.name = "DoorLeafL"
	door_root.add_child(leaf_l)
	var leaf_r := Node3D.new()
	leaf_r.name = "DoorLeafR"
	door_root.add_child(leaf_r)

	var lw := door_w * 0.50
	var brass_m := _mat(TEX_STONE_RUIN, Color("#D8A648"), Vector3.ONE, 0.42, 0.45, false)
	if is_double_slide:
		leaf_l.position = Vector3(-door_w * 0.5, 0.0, 0.145)
		_add_box(leaf_l, Vector3(lw - 0.015, door_h - 0.03, 0.06), Vector3(lw * 0.5, door_h * 0.5, 0.0), leaf_mat, false)
		_add_box(leaf_l, Vector3(0.05, 0.20, 0.05), Vector3(lw - 0.08, door_h * 0.46, 0.04), brass_m, false)
		leaf_r.position = Vector3(door_w * 0.5, 0.0, 0.145)
		_add_box(leaf_r, Vector3(lw - 0.015, door_h - 0.03, 0.06), Vector3(-lw * 0.5, door_h * 0.5, 0.0), leaf_mat, false)
		_add_box(leaf_r, Vector3(0.05, 0.20, 0.05), Vector3(-lw + 0.08, door_h * 0.46, 0.04), brass_m, false)
	else:
		leaf_l.position = Vector3(-door_w * 0.5, 0.0, 0.145)
		_add_box(leaf_l, Vector3(door_w - 0.02, door_h - 0.03, 0.06), Vector3(door_w * 0.5, door_h * 0.5, 0.0), leaf_mat, false)
		_add_box(leaf_l, Vector3(0.07, 0.18, 0.05), Vector3(door_w - 0.16, door_h * 0.46, 0.04), brass_m, false)

	# Overhead doorway lantern + interior light-spill OmniLight3D
	var lamp_mat := _emissive_mat(glow_col, 1.55)
	_add_box(door_root, Vector3(0.24, 0.18, 0.20), Vector3(0.0, door_h + 0.28, 0.24), lamp_mat, false)
	var spill_light := HD2DEnvironment.add_omni_glow(door_root, Vector3(0.0, door_h * 0.65, 0.72), glow_col, 0.45, 4.2)
	var dusk_ctrl := ctx["dusk_ctrl"] as DuskLightController
	if dusk_ctrl != null:
		dusk_ctrl.register_light(spill_light, 1.35, 0.42, 0.10)

	# Ground light-spill decal quad right on threshold mat (scales & brightens when door opens!)
	var spill_quad := MeshInstance3D.new()
	var sqm := PlaneMesh.new()
	sqm.size = Vector2(door_w + 0.65, 1.25)
	spill_quad.mesh = sqm
	var sp_mat := StandardMaterial3D.new()
	sp_mat.albedo_color = Color(glow_col.r, glow_col.g, glow_col.b, 0.08)
	sp_mat.emission_enabled = true
	sp_mat.emission = glow_col
	sp_mat.emission_energy_multiplier = 0.35
	sp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sp_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sp_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sp_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spill_quad.material_override = sp_mat
	spill_quad.position = Vector3(0.0, -floor_y + 0.055, 0.76)
	spill_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	door_root.add_child(spill_quad)

	var door_entry := {
		"leaf_l": leaf_l,
		"leaf_r": leaf_r,
		"interior_mesh": interior_mesh,
		"is_double": is_double_slide,
		"slide_dist": lw * 0.92,
		"interior_mat": interior_mat,
		"spill_mat": sp_mat,
		"spill_light": spill_light,
		"open_target": 0.0,
		"open_cur": 0.0,
		"glow_col": glow_col,
	}
	var reg := ctx["anim_registry"] as Dictionary
	var doors_list: Array = reg.get("animated_doors", []) as Array
	doors_list.append(door_entry)
	reg["animated_doors"] = doors_list

	if is_instance_valid(b):
		b.door_opened.connect(func() -> void:
			door_entry["open_target"] = 1.0
		)
		b.door_closed.connect(func() -> void:
			door_entry["open_target"] = 0.0
		)


static func _add_swaying_banner(ctx: Dictionary, pos: Vector3, sz: Vector2, cloth_col: Color, trim_col: Color, rot_y_deg: float = 0.0) -> void:
	var parent := ctx["root"] as Node3D
	var pivot := Node3D.new()
	pivot.position = pos
	pivot.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	parent.add_child(pivot)

	var pole_m := _wood_mat(Color("#5C3B22"))
	var cloth_m := _mat(TEX_STONE_RUIN, cloth_col, Vector3(1.0, 1.4, 1.0), 0.90, 0.0, false)
	var trim_m := _mat(TEX_STONE_RUIN, trim_col, Vector3.ONE, 0.72, 0.25, false)
	_add_box(pivot, Vector3(sz.x + 0.14, 0.06, 0.06), Vector3(0.0, 0.0, 0.0), pole_m, false)
	var cloth := Node3D.new()
	pivot.add_child(cloth)
	_add_box(cloth, Vector3(sz.x, sz.y, 0.035), Vector3(0.0, -sz.y * 0.5, 0.02), cloth_m, true)
	_add_box(cloth, Vector3(sz.x + 0.02, 0.10, 0.045), Vector3(0.0, -sz.y + 0.07, 0.02), trim_m, false)
	_add_box(cloth, Vector3(sz.x * 0.34, sz.y * 0.28, 0.045), Vector3(0.0, -sz.y * 0.44, 0.025), trim_m, false)

	var reg := ctx["anim_registry"] as Dictionary
	var b_list: Array = reg.get("swaying_cloths", []) as Array
	b_list.append({
		"node": cloth,
		"axis": "x",
		"amp": 0.11,
		"speed": 2.6,
		"phase": float(ctx["phase"]) + float(b_list.size()) * 0.95,
	})
	reg["swaying_cloths"] = b_list


static func _add_flutter_pennant(ctx: Dictionary, pos: Vector3, pole_h: float, col: Color, trim_col: Color) -> void:
	var parent := ctx["root"] as Node3D
	var pole_m := _wood_mat(Color("#5E3D22"))
	var brass_m := _mat(TEX_STONE_RUIN, trim_col, Vector3.ONE, 0.45, 0.40, false)
	var flag_m := _mat(TEX_STONE_RUIN, col, Vector3.ONE, 0.88, 0.0, false)

	_add_cyl(parent, 0.035, 0.048, pole_h, 8, pos + Vector3(0.0, pole_h * 0.5, 0.0), pole_m, true)
	_add_cyl(parent, 0.07, 0.07, 0.09, 8, pos + Vector3(0.0, pole_h + 0.04, 0.0), brass_m, false)

	var flag_piv := Node3D.new()
	flag_piv.position = pos + Vector3(0.02, pole_h - 0.18, 0.0)
	parent.add_child(flag_piv)
	_add_box(flag_piv, Vector3(0.76, 0.28, 0.03), Vector3(0.38, 0.0, 0.0), flag_m, true)
	_add_box(flag_piv, Vector3(0.32, 0.16, 0.03), Vector3(0.86, 0.0, 0.0), flag_m, true)
	_add_box(flag_piv, Vector3(0.16, 0.18, 0.04), Vector3(0.24, 0.0, 0.0), brass_m, false)

	var reg := ctx["anim_registry"] as Dictionary
	var b_list: Array = reg.get("swaying_cloths", []) as Array
	b_list.append({
		"node": flag_piv,
		"axis": "y",
		"amp": 0.20,
		"speed": 3.4,
		"phase": float(ctx["phase"]) + float(b_list.size()) * 1.37,
	})
	reg["swaying_cloths"] = b_list


static func _add_chimney_with_smoke(ctx: Dictionary, pos: Vector3, height: float, stone_mat: Material) -> void:
	var parent := ctx["root"] as Node3D
	_add_box(parent, Vector3(0.68, height, 0.68), pos + Vector3(0.0, height * 0.5, 0.0), stone_mat, true)
	_add_box(parent, Vector3(0.82, 0.16, 0.82), pos + Vector3(0.0, height + 0.06, 0.0), stone_mat, true)
	var smoke := HD2DEnvironment.build_chimney_smoke_gpu(pos + Vector3(0.0, height + 0.20, 0.0), 0.62, false)
	parent.add_child(smoke)


static func _add_corner_pilasters(parent: Node3D, w: float, d: float, base_y: float, h: float, mat: Material, pil_sz: float = 0.28) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_add_box(parent, Vector3(pil_sz, h, pil_sz), Vector3(sx * (w * 0.5 - pil_sz * 0.25), base_y + h * 0.5, sz * (d * 0.5 - pil_sz * 0.25)), mat, true)


# ==============================================================================
# 1. Reef Arena (Tideglass Cove — Grand Coastal Limestone & Turquoise Ribbed Dome)
# ==============================================================================

static func _build_arena_reef(ctx: Dictionary) -> void:
	var root := ctx["root"] as Node3D
	var fw: float = float(ctx["fw"])
	var fd: float = float(ctx["fd"])
	var w := fw * 0.94
	var d := fd * 0.88

	var limestone := _mat(TEX_CARVED_MASONRY, Color("#E6DEC8"), Vector3(3.0, 2.0, 1.0), 0.88)
	var reef_stone := _mat(TEX_STONE_RUIN, Color("#BCC8C2"), Vector3(2.4, 1.6, 1.0), 0.90)
	var teal_dome := _mat(TEX_CARVED_MASONRY, Color("#2FB4BE"), Vector3(3.2, 2.2, 1.0), 0.68, 0.14)
	var coral_trim := _mat(TEX_STONE_RUIN, Color("#E8745C"), Vector3(1.8, 1.0, 1.0), 0.74)
	var bronze_trim := _mat(TEX_STONE_RUIN, Color("#A47842"), Vector3(1.5, 1.0, 1.0), 0.48, 0.36)
	var door_wood := _wood_mat(Color("#2D5662"))
	var pearl_glow := _emissive_mat(Color("#6CEEFF"), 1.85)

	# Stepped coastal limestone plinth + wide front stairs
	_add_box(root, Vector3(w + 0.55, 0.34, d + 0.48), Vector3(0.0, 0.17, 0.0), reef_stone)
	_add_box(root, Vector3(w + 0.24, 0.22, d + 0.22), Vector3(0.0, 0.45, 0.0), limestone)

	# Main extruded limestone arena hall + chamfered reef-stone corner quoins + flanking pitched alcove wings!
	var wall_h := 2.45
	_add_box(root, Vector3(w, wall_h, d), Vector3(0.0, 0.56 + wall_h * 0.5, 0.0), limestone)
	_add_chamfered_quoins(root, w, d, 0.56, wall_h + 0.06, reef_stone, 0.34)
	_add_side_wing(ctx, -1.0, w, d, 0.56, 1.35, 1.88, d * 0.66, -0.18, limestone, teal_dome, bronze_trim, reef_stone, Color("#7CEBFF"), Color("#247480"), Color("#E8745C"))
	_add_side_wing(ctx, 1.0, w, d, 0.56, 1.35, 1.88, d * 0.66, -0.18, limestone, teal_dome, bronze_trim, reef_stone, Color("#7CEBFF"), Color("#247480"), Color("#E8745C"))

	# Classical front colonnade pillars + recessed stone porch stairs & pediment cornice
	for cx in [-w * 0.36, -w * 0.20, w * 0.20, w * 0.36]:
		_add_cyl(root, 0.17, 0.20, wall_h, 10, Vector3(cx, 0.56 + wall_h * 0.5, d * 0.5 + 0.28), limestone)
		_add_box(root, Vector3(0.46, 0.16, 0.46), Vector3(cx, 0.56 + wall_h + 0.05, d * 0.5 + 0.28), bronze_trim)
	_add_recessed_entry_porch(root, d * 0.5, 0.56, 2.24, 2.02, 0.68, limestone, teal_dome, reef_stone, bronze_trim, true)
	_add_box(root, Vector3(w + 0.48, 0.26, d + 0.62), Vector3(0.0, 0.56 + wall_h + 0.14, 0.12), reef_stone)
	_add_box(root, Vector3(w + 0.56, 0.10, d + 0.68), Vector3(0.0, 0.56 + wall_h + 0.30, 0.12), coral_trim)

	# Grand Turquoise Ribbed Ocean Dome + Coral Ribs + Glowing Sea-Pearl Finial Spire!
	var dome_base_y := 0.56 + wall_h + 0.32
	var dome_r := minf(w * 0.36, fd * 0.62)
	_add_cyl(root, dome_r * 1.04, dome_r * 1.08, 0.48, 16, Vector3(0.0, dome_base_y + 0.22, -0.08), reef_stone)
	_add_dome(root, dome_r, 0.82, Vector3(0.0, dome_base_y + 0.42, -0.08), teal_dome, true, 16)
	# Bronze dome ribs + cresting pearl beacon
	for rib_i in range(4):
		var ang := float(rib_i) * 45.0
		_add_box(root, Vector3(dome_r * 2.02, 0.14, 0.14), Vector3(0.0, dome_base_y + 0.48, -0.08), bronze_trim, false, Vector3(0.0, ang, 0.0))
	_add_cyl(root, 0.22, 0.34, 0.42, 10, Vector3(0.0, dome_base_y + 0.42 + dome_r * 0.80, -0.08), bronze_trim)
	_add_dome(root, 0.26, 1.15, Vector3(0.0, dome_base_y + 0.72 + dome_r * 0.80, -0.08), pearl_glow, false, 10)
	var dome_lt := HD2DEnvironment.add_omni_glow(root, Vector3(0.0, dome_base_y + 1.0 + dome_r * 0.8, 0.25), Color("#5EEAFF"), 0.85, 6.2)
	_register_flicker_window(ctx, pearl_glow, dome_lt, 0.85, 1.95)

	# Front Scalloped Shell Crest Pediment Emblem (zero floating text!)
	_add_box(root, Vector3(1.55, 0.64, 0.22), Vector3(0.0, dome_base_y + 0.36, d * 0.5 + 0.26), bronze_trim)
	_add_cyl(root, 0.26, 0.26, 0.12, 12, Vector3(0.0, dome_base_y + 0.36, d * 0.5 + 0.36), pearl_glow, false, Vector3(90.0, 0.0, 0.0))

	# Mullioned sea-glow windows with coastal shutters & coral flower boxes + wall-mounted reef lantern
	var reef_shutter := _wood_mat(Color("#257684"))
	_add_mullioned_window(ctx, Vector3(-w * 0.30, 1.78, d * 0.5 + 0.02), Vector2(0.72, 0.88), bronze_trim, reef_stone, Color("#7CEBFF"), 0.0, true, true, reef_shutter, true, Color("#F0745A"))
	_add_mullioned_window(ctx, Vector3(w * 0.30, 1.78, d * 0.5 + 0.02), Vector2(0.72, 0.88), bronze_trim, reef_stone, Color("#7CEBFF"), 0.0, true, true, reef_shutter, true, Color("#F0745A"))
	_add_mullioned_window(ctx, Vector3(-w * 0.5 - 0.02, 1.78, 0.0), Vector2(0.84, 0.82), bronze_trim, reef_stone, Color("#FFE08A"), -90.0)
	_add_mullioned_window(ctx, Vector3(w * 0.5 + 0.02, 1.78, 0.0), Vector2(0.84, 0.82), bronze_trim, reef_stone, Color("#FFE08A"), 90.0)
	_add_wall_lantern_and_sign(ctx, Vector3(w * 0.5 + 0.02, 2.38, d * 0.38), bronze_trim, Color("#245E6A"), Color("#6CEEFF"), Color("#7CEBFF"), 1.0)

	# Swaying coastal coral-and-teal Trial banners flanking entrance
	_add_swaying_banner(ctx, Vector3(-1.38, 2.74, d * 0.5 + 0.34), Vector2(0.46, 1.28), Color("#1C8C96"), Color("#F2A83B"))
	_add_swaying_banner(ctx, Vector3(1.38, 2.74, d * 0.5 + 0.34), Vector2(0.46, 1.28), Color("#D85B48"), Color("#F2A83B"))

	_add_interactive_doorway(ctx, d * 0.5, 0.56, 1.56, 1.66, bronze_trim, door_wood, reef_stone, Color("#248C94"), Color("#82ECFF"), true)


# ==============================================================================
# 2. Canopy Arena (Cycad Spire — Mossy Cedar Temple & Layered Leafy Roof)
# ==============================================================================

static func _build_arena_canopy(ctx: Dictionary) -> void:
	var root := ctx["root"] as Node3D
	var fw: float = float(ctx["fw"])
	var fd: float = float(ctx["fd"])
	var w := fw * 0.94
	var d := fd * 0.88

	var mossy_stone := _mat(TEX_MOSSY_COBBLE, Color("#6C7A62"), Vector3(2.8, 1.8, 1.0), 0.92)
	var cedar_wall := _wood_mat(Color("#724C2B"), Vector3(2.8, 1.8, 1.0))
	var dark_timber := _wood_mat(Color("#3C2616"), Vector3(2.0, 2.0, 1.0))
	var canopy_roof := _mat(TEX_THATCH, Color("#56AE52"), Vector3(3.4, 2.2, 1.0), 0.88)
	var upper_roof := _mat(TEX_THATCH, Color("#429244"), Vector3(2.6, 1.8, 1.0), 0.88)
	var bronze_trim := _mat(TEX_STONE_RUIN, Color("#9C7038"), Vector3(1.5, 1.0, 1.0), 0.52, 0.34)
	var emerald_glow := _emissive_mat(Color("#5CE68A"), 1.75)

	# Mossy ancient stepped stone terrace + L-shaped greenhouse wing + chamfered timber quoins
	_add_box(root, Vector3(w + 0.56, 0.42, d + 0.52), Vector3(0.0, 0.21, 0.0), mossy_stone)
	_add_box(root, Vector3(w, 2.30, d), Vector3(0.0, 0.42 + 1.15, 0.0), cedar_wall)
	_add_chamfered_quoins(root, w, d, 0.42, 2.34, dark_timber, 0.32)
	_add_side_wing(ctx, 1.0, w, d, 0.42, 1.55, 1.88, d * 0.70, 0.14, cedar_wall, canopy_roof, dark_timber, mossy_stone, Color("#FFD274"), Color("#32683A"), Color("#F2C448"))

	# Recessed timber sanctuary porch with stepped stairs, support columns & protruding gable porch canopy!
	_add_recessed_entry_porch(root, d * 0.5, 0.42, 2.18, 1.96, 0.72, dark_timber, upper_roof, mossy_stone, bronze_trim, true)
	for cx in [-w * 0.36, w * 0.36]:
		_add_cyl(root, 0.15, 0.18, 2.34, 8, Vector3(cx, 0.42 + 1.17, d * 0.5 + 0.24), dark_timber)

	# Two-tier overhanging prehistoric leafy canopy roof + front gabled roof dormer + hearth chimney!
	_add_pitched_roof(root, w, d, 2.72, 1.15, canopy_roof, cedar_wall, dark_timber, 0.58, 0.56)
	_add_roof_dormer(ctx, Vector3(-w * 0.24, 2.94, d * 0.24), 0.92, 0.72, 0.88, cedar_wall, upper_roof, bronze_trim, Color("#98F4A4"))
	_add_pitched_roof(root, w * 0.64, d * 0.64, 3.62, 0.92, upper_roof, cedar_wall, bronze_trim, 0.40, 0.38)
	_add_chimney_with_smoke(ctx, Vector3(-w * 0.36, 0.42, -d * 0.26), 4.25, mossy_stone)

	# Glowing Emerald Leaf-Crystal Spire Emblem atop central ridge
	_add_cyl(root, 0.18, 0.28, 0.46, 8, Vector3(0.0, 4.74, 0.0), bronze_trim)
	var spire := _add_box(root, Vector3(0.34, 0.88, 0.34), Vector3(0.0, 5.34, 0.0), emerald_glow, false, Vector3(0.0, 45.0, 0.0))
	var reg := ctx["anim_registry"] as Dictionary
	var rot_list: Array = reg.get("rotating_crystals", []) as Array
	rot_list.append({ "node": spire, "speed": 1.15, "base_y": 5.34, "bob": 0.08, "phase": float(ctx["phase"]) })
	reg["rotating_crystals"] = rot_list
	var spire_lt := HD2DEnvironment.add_omni_glow(root, Vector3(0.0, 5.25, 0.45), Color("#62EE90"), 0.85, 5.8)
	_register_flicker_window(ctx, emerald_glow, spire_lt, 0.85, 1.85)

	# Glowing warm-amber & emerald windows with shutters & jungle blossom boxes + wall lantern signboard
	var can_sh := _wood_mat(Color("#2B6A3A"))
	_add_mullioned_window(ctx, Vector3(-w * 0.31, 1.66, d * 0.5 + 0.02), Vector2(0.72, 0.84), dark_timber, mossy_stone, Color("#FFD274"), 0.0, true, true, can_sh, true, Color("#F4B840"))
	_add_mullioned_window(ctx, Vector3(w * 0.31, 1.66, d * 0.5 + 0.02), Vector2(0.72, 0.84), dark_timber, mossy_stone, Color("#FFD274"), 0.0, true, true, can_sh, true, Color("#F4B840"))
	_add_mullioned_window(ctx, Vector3(-w * 0.5 - 0.02, 1.66, 0.0), Vector2(0.84, 0.78), dark_timber, mossy_stone, Color("#98F4A4"), -90.0)
	_add_mullioned_window(ctx, Vector3(w * 0.5 + 0.02, 1.66, 0.0), Vector2(0.84, 0.78), dark_timber, mossy_stone, Color("#98F4A4"), 90.0)
	_add_wall_lantern_and_sign(ctx, Vector3(-w * 0.5 - 0.02, 2.26, d * 0.38), bronze_trim, Color("#4E321C"), Color("#5CE68A"), Color("#FFD274"), -1.0)

	# Swaying verdant Trial VII banners
	_add_swaying_banner(ctx, Vector3(-1.34, 2.58, d * 0.5 + 0.34), Vector2(0.46, 1.24), Color("#2D7A44"), Color("#F4A236"))
	_add_swaying_banner(ctx, Vector3(1.34, 2.58, d * 0.5 + 0.34), Vector2(0.46, 1.24), Color("#2D7A44"), Color("#F4A236"))

	_add_interactive_doorway(ctx, d * 0.5, 0.42, 1.54, 1.64, dark_timber, bronze_trim, mossy_stone, Color("#3B8448"), Color("#FFE088"), true)


# ==============================================================================
# 3. Other Trial Arenas (Basalt / Caldera / Storm-Glass / Mire / Glacier / Apex)
# ==============================================================================

static func _build_arena_monument(ctx: Dictionary, kind: String) -> void:
	## Iconic Pokémon Gym / Warden Trial Hall HD-2D Exterior:
	## Monumental stepped stone terrace, flanked projecting bastion wings, 4 fluted portico columns,
	## gabled pediment crowned with a glowing sculpted Type Emblem Medallion, twin flanking flame
	## braziers, double-tier pitched roof with dormers, rotating crest crystal & swaying banners!
	var root := ctx["root"] as Node3D
	var fw: float = float(ctx["fw"])
	var fd: float = float(ctx["fd"])
	var w := fw * 0.94
	var d := fd * 0.88

	var wall_col := Color("#5A524C")
	var trim_col := Color("#D8C6A2")
	var roof_col := Color("#9A442C")
	var glow_col := Color("#FFB438")
	var banner_col := Color("#B83C26")
	match kind:
		"arena_storm_glass":
			wall_col = Color("#465066")
			trim_col = Color("#BCCAD8")
			roof_col = Color("#2C6488")
			glow_col = Color("#5CE2FF")
			banner_col = Color("#2886B0")
		"arena_glacier":
			wall_col = Color("#9CB4C4")
			trim_col = Color("#E4F2FA")
			roof_col = Color("#42749E")
			glow_col = Color("#8EE8FF")
			banner_col = Color("#3674A4")
		"arena_mire":
			wall_col = Color("#545E4C")
			trim_col = Color("#C4CEB0")
			roof_col = Color("#467444")
			glow_col = Color("#9CE668")
			banner_col = Color("#46823C")
		"arena_apex", "geyserwind_hall":
			wall_col = Color("#3A3C48")
			trim_col = Color("#E0C488")
			roof_col = Color("#9E6A2C")
			glow_col = Color("#FFC64A")
			banner_col = Color("#C03228")

	var wall_mat := _mat(TEX_CARVED_MASONRY, wall_col, Vector3(2.8, 1.8, 1.0), 0.88)
	var trim_stone := _mat(TEX_CARVED_MASONRY, trim_col, Vector3(2.2, 1.4, 1.0), 0.86)
	var stone_mat := _mat(TEX_CARVED_MASONRY, wall_col.darkened(0.24), Vector3(2.4, 1.5, 1.0), 0.90)
	var roof_mat := _mat(TEX_TERRACOTTA, roof_col, Vector3(3.0, 2.0, 1.0), 0.76, 0.14)
	var bronze_mat := _mat(TEX_STONE_RUIN, Color("#BA8642"), Vector3(1.6, 1.0, 1.0), 0.42, 0.44)
	var glow_mat := _emissive_mat(glow_col, 1.78)

	# Wide two-tier stepped ceremonial stone terrace plinth
	_add_box(root, Vector3(w + 0.76, 0.28, d + 0.64), Vector3(0.0, 0.14, 0.04), stone_mat)
	_add_box(root, Vector3(w + 0.36, 0.22, d + 0.32), Vector3(0.0, 0.39, 0.0), trim_stone)

	# Main sculpted masonry hall + chamfered stone quoins + pale sandstone cornice belt + flanked bastion wings!
	var base_y := 0.50
	_add_box(root, Vector3(w, 2.52, d), Vector3(0.0, base_y + 1.26, 0.0), wall_mat)
	_add_chamfered_quoins(root, w, d, base_y, 2.56, trim_stone, 0.38)
	_add_box(root, Vector3(w + 0.18, 0.16, d + 0.18), Vector3(0.0, base_y + 1.18, 0.0), trim_stone)
	_add_side_wing(ctx, -1.0, w, d, base_y, 1.28, 1.88, d * 0.68, -0.14, wall_mat, roof_mat, bronze_mat, stone_mat, glow_col, roof_col.darkened(0.20), glow_col)
	_add_side_wing(ctx, 1.0, w, d, base_y, 1.28, 1.88, d * 0.68, -0.14, wall_mat, roof_mat, bronze_mat, stone_mat, glow_col, roof_col.darkened(0.20), glow_col)

	# Monumental recessed gabled Gym Portico + 4 fluted classical columns + sculpted steps
	_add_recessed_entry_porch(root, d * 0.5, base_y, 2.56, 2.12, 0.84, trim_stone, roof_mat, stone_mat, bronze_mat, true)
	for cx in [-1.18, -0.78, 0.78, 1.18]:
		_add_cyl(root, 0.13, 0.16, 2.08, 10, Vector3(cx, base_y + 1.04, d * 0.5 + 0.68), trim_stone)
		_add_box(root, Vector3(0.32, 0.12, 0.32), Vector3(cx, base_y + 2.12, d * 0.5 + 0.68), bronze_mat)

	# Iconic Illuminated Gym / Warden Type Emblem Medallion mounted squarely on the front portico gable!
	var med_z := d * 0.5 + 0.90
	var med_y := base_y + 2.48
	_add_cyl(root, 0.48, 0.48, 0.14, 14, Vector3(0.0, med_y, med_z), bronze_mat, true, Vector3(90.0, 0.0, 0.0))
	_add_cyl(root, 0.38, 0.38, 0.16, 14, Vector3(0.0, med_y, med_z + 0.02), stone_mat, false, Vector3(90.0, 0.0, 0.0))
	_add_box(root, Vector3(0.36, 0.36, 0.12), Vector3(0.0, med_y, med_z + 0.06), glow_mat, false, Vector3(0.0, 0.0, 45.0))
	_add_box(root, Vector3(1.24, 0.10, 0.08), Vector3(0.0, med_y, med_z - 0.02), bronze_mat, false)
	var med_lt := HD2DEnvironment.add_omni_glow(root, Vector3(0.0, med_y, med_z + 0.42), glow_col, 0.72, 4.2)
	_register_flicker_window(ctx, glow_mat, med_lt, 0.72, 1.90)

	# Twin Flanking Ceremonial Stone Brazier Pedestals beside the entrance steps!
	for bx_s: float in [-1.62, 1.62]:
		var bz_s := d * 0.5 + 0.88
		_add_box(root, Vector3(0.46, 0.76, 0.46), Vector3(bx_s, 0.38, bz_s), stone_mat, true)
		_add_box(root, Vector3(0.54, 0.12, 0.54), Vector3(bx_s, 0.78, bz_s), bronze_mat, true)
		_add_box(root, Vector3(0.24, 0.32, 0.24), Vector3(bx_s, 0.98, bz_s), glow_mat, false, Vector3(0.0, 45.0, 0.0))

	# Stepped Double-Tier Pitched Terracotta/Slate Roof + Twin Gabled Dormers + Rotating Crest Spire
	_add_box(root, Vector3(w + 0.40, 0.22, d + 0.40), Vector3(0.0, base_y + 2.58, 0.0), bronze_mat)
	_add_pitched_roof(root, w, d, base_y + 2.68, 1.28, roof_mat, wall_mat, bronze_mat, 0.52, 0.50)
	_add_roof_dormer(ctx, Vector3(-w * 0.28, base_y + 2.92, d * 0.26), 0.80, 0.62, 0.82, trim_stone, roof_mat, bronze_mat, glow_col)
	_add_roof_dormer(ctx, Vector3(w * 0.28, base_y + 2.92, d * 0.26), 0.80, 0.62, 0.82, trim_stone, roof_mat, bronze_mat, glow_col)

	# Glowing Crest Crystal Crown atop central ridge
	_add_box(root, Vector3(0.68, 0.34, 0.68), Vector3(0.0, base_y + 4.10, 0.0), bronze_mat)
	var crown := _add_box(root, Vector3(0.38, 0.82, 0.38), Vector3(0.0, base_y + 4.66, 0.0), glow_mat, false, Vector3(0.0, 45.0, 0.0))
	var reg := ctx["anim_registry"] as Dictionary
	var rot_list: Array = reg.get("rotating_crystals", []) as Array
	rot_list.append({ "node": crown, "speed": 1.05, "base_y": base_y + 4.66, "bob": 0.07, "phase": float(ctx["phase"]) })
	reg["rotating_crystals"] = rot_list

	var arena_sh := _wood_mat(roof_col.darkened(0.24))
	_add_mullioned_window(ctx, Vector3(-w * 0.34, base_y + 1.48, d * 0.5 + 0.02), Vector2(0.76, 0.92), bronze_mat, trim_stone, glow_col, 0.0, true, true, arena_sh)
	_add_mullioned_window(ctx, Vector3(w * 0.34, base_y + 1.48, d * 0.5 + 0.02), Vector2(0.76, 0.92), bronze_mat, trim_stone, glow_col, 0.0, true, true, arena_sh)
	_add_mullioned_window(ctx, Vector3(-w * 0.5 - 0.02, base_y + 1.48, 0.0), Vector2(0.84, 0.82), bronze_mat, trim_stone, glow_col, -90.0)
	_add_mullioned_window(ctx, Vector3(w * 0.5 + 0.02, base_y + 1.48, 0.0), Vector2(0.84, 0.82), bronze_mat, trim_stone, glow_col, 90.0)
	_add_swaying_banner(ctx, Vector3(-1.46, base_y + 2.38, d * 0.5 + 0.72), Vector2(0.48, 1.38), banner_col, Color("#F4B23E"))
	_add_swaying_banner(ctx, Vector3(1.46, base_y + 2.38, d * 0.5 + 0.72), Vector2(0.48, 1.38), banner_col, Color("#F4B23E"))
	_add_flutter_pennant(ctx, Vector3(-w * 0.42, base_y + 3.04, d * 0.42), 1.12, banner_col, Color("#F4B23E"))
	_add_flutter_pennant(ctx, Vector3(w * 0.42, base_y + 3.04, d * 0.42), 1.12, banner_col, Color("#F4B23E"))

	_add_interactive_doorway(ctx, d * 0.5, base_y, 1.60, 1.72, bronze_mat, stone_mat, stone_mat, banner_col, glow_col, true)


# ==============================================================================
# 4. Battle Tower (Rimwatch Camp — Towering Multi-Tiered Basalt & Bronze Spire)
# ==============================================================================

static func _build_battle_tower(ctx: Dictionary) -> void:
	var root := ctx["root"] as Node3D
	var fw: float = float(ctx["fw"])
	var fd: float = float(ctx["fd"])
	var w := fw * 0.94
	var d := fd * 0.88

	var basalt_dk := _mat(TEX_CLIFF_ROCK, Color("#30333E"), Vector3(2.8, 2.2, 1.0), 0.88)
	var basalt_md := _mat(TEX_CARVED_MASONRY, Color("#4D5262"), Vector3(2.6, 2.2, 1.0), 0.86)
	var bronze := _mat(TEX_STONE_RUIN, Color("#BE8A44"), Vector3(1.8, 1.2, 1.0), 0.42, 0.46)
	var obsidian_roof := _mat(TEX_CARVED_MASONRY, Color("#2C3448"), Vector3(2.0, 2.0, 1.0), 0.62, 0.24)
	var amber_glow := _emissive_mat(Color("#FFAA34"), 2.15)
	var crimson_cloth := Color("#A82E26")

	# Wide stepped fortress terrace plinth
	_add_box(root, Vector3(w + 0.72, 0.36, d + 0.62), Vector3(0.0, 0.18, 0.0), basalt_dk)
	_add_box(root, Vector3(w + 0.34, 0.26, d + 0.32), Vector3(0.0, 0.49, 0.0), basalt_md)

	# Tier 1: Wide Fortified Ground Hall + Chamfered Basalt Corner Quoins + Flanking Pitched Bastion Wings!
	_add_box(root, Vector3(w, 2.30, d), Vector3(0.0, 1.77, 0.0), basalt_md)
	_add_chamfered_quoins(root, w, d, 0.62, 2.40, basalt_dk, 0.38)
	_add_side_wing(ctx, -1.0, w, d, 0.62, 1.48, 1.92, d * 0.72, 0.10, basalt_md, obsidian_roof, bronze, basalt_dk, Color("#FFBE50"), Color("#3C3844"), Color("#D85A34"))
	_add_side_wing(ctx, 1.0, w, d, 0.62, 1.48, 1.92, d * 0.72, 0.10, basalt_md, obsidian_roof, bronze, basalt_dk, Color("#FFBE50"), Color("#3C3844"), Color("#D85A34"))
	_add_box(root, Vector3(w + 0.34, 0.18, d + 0.34), Vector3(0.0, 2.98, 0.0), bronze)
	# Recessed fortified stone vestibule porch with stepped basalt stairs & pitched obsidian roof!
	_add_recessed_entry_porch(root, d * 0.5, 0.62, 2.26, 2.02, 0.74, basalt_dk, obsidian_roof, basalt_dk, bronze, true)
	# Tier 1 corner battlements + wall-mounted iron torch sconces
	for bx in [-w * 0.44, -w * 0.22, w * 0.22, w * 0.44]:
		_add_box(root, Vector3(0.36, 0.34, 0.36), Vector3(bx, 3.22, d * 0.5 + 0.02), basalt_dk)
	_add_wall_lantern_and_sign(ctx, Vector3(-w * 0.5 - 0.02, 2.46, d * 0.42), bronze, Color("#30333E"), Color("#FFAA34"), Color("#FFAA34"), -1.0)
	_add_wall_lantern_and_sign(ctx, Vector3(w * 0.5 + 0.02, 2.46, d * 0.42), bronze, Color("#30333E"), Color("#FFAA34"), Color("#FFAA34"), 1.0)

	# Tier 2: Stepped Rising Tower Shaft + Projecting Timber/Bronze Watch-Balcony (y = 3.06 .. 5.20)
	var w2 := w * 0.68
	var d2 := d * 0.72
	_add_box(root, Vector3(w2, 2.14, d2), Vector3(0.0, 4.13, -0.06), basalt_md)
	_add_chamfered_quoins(root, w2, d2, 3.06, 2.18, bronze, 0.26)
	_add_timber_balcony(root, Vector3(0.0, 3.56, d2 * 0.5 - 0.06), w2 * 0.72, 0.56, basalt_dk, bronze, 0.0)
	_add_box(root, Vector3(w2 + 0.26, 0.18, d2 + 0.26), Vector3(0.0, 5.26, -0.06), bronze)

	# Tier 3: Watchtower Belfry & Glowing Amber Beacon Crown (y = 5.34 .. 7.35)
	var w3 := w * 0.44
	var d3 := d * 0.48
	_add_box(root, Vector3(w3, 1.38, d3), Vector3(0.0, 6.03, -0.06), basalt_dk)
	# Glowing vertical beacon slits on front & sides
	_add_box(root, Vector3(0.46, 0.92, d3 + 0.06), Vector3(0.0, 6.06, -0.06), amber_glow, false)
	_add_box(root, Vector3(w3 + 0.06, 0.88, 0.42), Vector3(0.0, 6.06, -0.06), amber_glow, false)
	# Pyramidal obsidian spire crown + gilded finial
	_add_box(root, Vector3(w3 + 0.32, 0.20, d3 + 0.32), Vector3(0.0, 6.80, -0.06), bronze)
	_add_cyl(root, 0.14, w3 * 0.58, 1.10, 4, Vector3(0.0, 7.42, -0.06), obsidian_roof, true, Vector3(0.0, 45.0, 0.0))
	var orb := _add_dome(root, 0.26, 1.2, Vector3(0.0, 7.98, -0.06), amber_glow, false, 10)
	var beacon_lt := HD2DEnvironment.add_omni_glow(root, Vector3(0.0, 7.20, 0.65), Color("#FFB038"), 1.15, 8.5)
	_register_flicker_window(ctx, amber_glow, beacon_lt, 1.15, 2.35)
	var reg := ctx["anim_registry"] as Dictionary
	var rot_list: Array = reg.get("rotating_crystals", []) as Array
	rot_list.append({ "node": orb, "speed": 1.35, "base_y": 7.98, "bob": 0.05, "phase": float(ctx["phase"]) })
	reg["rotating_crystals"] = rot_list

	# Glowing arched slit windows on Tier 1 & Tier 2
	_add_mullioned_window(ctx, Vector3(-w * 0.30, 1.86, d * 0.5 + 0.02), Vector2(0.68, 0.96), bronze, basalt_dk, Color("#FFBE50"), 0.0, true)
	_add_mullioned_window(ctx, Vector3(w * 0.30, 1.86, d * 0.5 + 0.02), Vector2(0.68, 0.96), bronze, basalt_dk, Color("#FFBE50"), 0.0, true)
	_add_mullioned_window(ctx, Vector3(-w2 * 0.26, 4.18, d2 * 0.5 - 0.04), Vector2(0.54, 0.86), bronze, basalt_dk, Color("#FFBE50"), 0.0)
	_add_mullioned_window(ctx, Vector3(w2 * 0.26, 4.18, d2 * 0.5 - 0.04), Vector2(0.54, 0.86), bronze, basalt_dk, Color("#FFBE50"), 0.0)
	_add_mullioned_window(ctx, Vector3(-w * 0.5 - 0.02, 1.86, 0.0), Vector2(0.76, 0.86), bronze, basalt_dk, Color("#FFAE42"), -90.0)
	_add_mullioned_window(ctx, Vector3(w * 0.5 + 0.02, 1.86, 0.0), Vector2(0.76, 0.86), bronze, basalt_dk, Color("#FFAE42"), 90.0)

	# Fluttering Crimson & Gold Battle Tower Banners + Corner Roof Pennants!
	_add_swaying_banner(ctx, Vector3(-1.46, 2.74, d * 0.5 + 0.20), Vector2(0.48, 1.48), crimson_cloth, Color("#F4A236"))
	_add_swaying_banner(ctx, Vector3(1.46, 2.74, d * 0.5 + 0.20), Vector2(0.48, 1.48), crimson_cloth, Color("#F4A236"))
	_add_flutter_pennant(ctx, Vector3(-w2 * 0.44, 5.34, d2 * 0.42), 1.15, crimson_cloth, Color("#F4A236"))
	_add_flutter_pennant(ctx, Vector3(w2 * 0.44, 5.34, d2 * 0.42), 1.15, crimson_cloth, Color("#F4A236"))

	_add_interactive_doorway(ctx, d * 0.5, 0.62, 1.56, 1.72, bronze, basalt_dk, basalt_dk, crimson_cloth, Color("#FFC254"), true)


# ==============================================================================
# 5. Fuse Crucible Observatory (Cycad Spire — Domed Lab + Rotating Crystal Conduit)
# ==============================================================================

static func _build_fuse_crucible_observatory(ctx: Dictionary) -> void:
	var root := ctx["root"] as Node3D
	var fw: float = float(ctx["fw"])
	var fd: float = float(ctx["fd"])
	var w := fw * 0.92
	var d := fd * 0.88

	var slate := _mat(TEX_CARVED_MASONRY, Color("#404A52"), Vector3(2.8, 2.0, 1.0), 0.86)
	var copper := _mat(TEX_STONE_RUIN, Color("#3E8A78"), Vector3(2.4, 2.0, 1.0), 0.52, 0.34)
	var bronze := _mat(TEX_STONE_RUIN, Color("#A8763C"), Vector3(1.6, 1.2, 1.0), 0.44, 0.44)
	var glass_teal := _emissive_mat(Color("#4EE8F8"), 1.55)
	var amber_conduit := _emissive_mat(Color("#FFB43A"), 1.90)
	var basalt_base := _mat(TEX_CLIFF_ROCK, Color("#2A2E34"), Vector3(2.4, 1.2, 1.0), 0.90)

	# Stepped basalt plinth + main slate observatory hall + L-shaped Paleo-Tech synthesis wing!
	_add_box(root, Vector3(w + 0.48, 0.36, d + 0.42), Vector3(0.0, 0.18, 0.0), basalt_base)
	_add_box(root, Vector3(w, 2.26, d), Vector3(0.0, 0.36 + 1.13, 0.0), slate)
	_add_chamfered_quoins(root, w, d, 0.36, 2.32, bronze, 0.30)
	_add_side_wing(ctx, 1.0, w, d, 0.36, 1.62, 1.84, d * 0.72, 0.18, slate, copper, bronze, basalt_base, Color("#6AEFFF"), Color("#2E646E"), Color("#6AEFFF"))
	_add_chimney_with_smoke(ctx, Vector3(w * 0.5 + 0.48, 0.36, -d * 0.18), 3.45, basalt_base)

	# Recessed front entry porch with stepped stairs, bronze support posts & overhanging pitched copper canopy!
	_add_recessed_entry_porch(root, d * 0.5, 0.36, 2.12, 1.92, 0.70, bronze, copper, basalt_base, bronze, true)

	# Overhanging hipped copper skirt collar + upper wooden-and-bronze observation balcony wrapping dome base!
	_add_hipped_roof(root, w, d, 2.62, 0.68, copper, bronze, 0.38, 0.38)
	_add_timber_balcony(root, Vector3(-w * 0.18, 2.54, d * 0.5), w * 0.42, 0.52, _wood_mat(Color("#5C4026")), bronze, 0.0)
	_add_wall_lantern_and_sign(ctx, Vector3(-w * 0.5 - 0.02, 2.18, d * 0.36), bronze, Color("#2E3842"), Color("#4EE8F8"), Color("#6AEFFF"), -1.0)

	# Glowing Paleo-Tech Side Conduit Pipes running along exterior walls!
	for sx in [-1.0, 1.0]:
		_add_cyl(root, 0.09, 0.09, 2.18, 8, Vector3(sx * (w * 0.5 + 0.10), 1.48, -0.45), bronze)
		_add_cyl(root, 0.06, 0.06, 1.92, 8, Vector3(sx * (w * 0.5 + 0.12), 1.48, 0.35), glass_teal, false)

	# Patina Copper Observatory Dome + Rotating Glowing Dual-Crystal Conduit Spire!
	var dome_r := minf(w * 0.36, fd * 0.62)
	_add_cyl(root, dome_r * 1.06, dome_r * 1.10, 0.42, 14, Vector3(0.0, 2.92, -0.06), slate)
	_add_dome(root, dome_r, 0.88, Vector3(0.0, 3.12, -0.06), copper, true, 16)
	# Glass observatory viewport slit across dome
	_add_box(root, Vector3(0.56, dome_r * 0.82, dome_r * 1.12), Vector3(0.0, 3.42, 0.24), glass_teal, false)

	# Rotating Glowing Cyan + Amber Splicer Crystal Conduit hovering above observatory ring!
	var conduit_piv := Node3D.new()
	conduit_piv.name = "FuseCrucibleConduit"
	conduit_piv.position = Vector3(0.0, 3.16 + dome_r * 0.92 + 0.42, -0.06)
	root.add_child(conduit_piv)
	_add_box(conduit_piv, Vector3(0.32, 0.86, 0.32), Vector3(0.0, 0.0, 0.0), glass_teal, false, Vector3(0.0, 45.0, 0.0))
	_add_box(conduit_piv, Vector3(0.68, 0.14, 0.14), Vector3(0.0, 0.0, 0.0), amber_conduit, false)
	_add_box(conduit_piv, Vector3(0.14, 0.14, 0.68), Vector3(0.0, 0.0, 0.0), amber_conduit, false)

	var reg := ctx["anim_registry"] as Dictionary
	var rot_list: Array = reg.get("rotating_crystals", []) as Array
	rot_list.append({ "node": conduit_piv, "speed": 1.65, "base_y": conduit_piv.position.y, "bob": 0.10, "phase": float(ctx["phase"]) })
	reg["rotating_crystals"] = rot_list
	var c_lt := HD2DEnvironment.add_omni_glow(root, conduit_piv.position + Vector3(0.0, 0.12, 0.55), Color("#5CEEFF"), 1.05, 6.8)
	_register_flicker_window(ctx, glass_teal, c_lt, 1.05, 2.20)

	# Large arched laboratory windows with copper shutters & flower planters + doorway
	var lab_sh := _wood_mat(Color("#2D646E"))
	_add_mullioned_window(ctx, Vector3(-w * 0.30, 1.56, d * 0.5 + 0.02), Vector2(0.76, 0.90), bronze, basalt_base, Color("#6AEFFF"), 0.0, true, true, lab_sh, true, Color("#56DCE8"))
	_add_mullioned_window(ctx, Vector3(w * 0.30, 1.56, d * 0.5 + 0.02), Vector2(0.76, 0.90), bronze, basalt_base, Color("#FFCC66"), 0.0, true, true, lab_sh, true, Color("#F4A236"))
	_add_mullioned_window(ctx, Vector3(-w * 0.5 - 0.02, 1.56, 0.0), Vector2(0.82, 0.80), bronze, basalt_base, Color("#6AEFFF"), -90.0)
	_add_mullioned_window(ctx, Vector3(w * 0.5 + 0.02, 1.56, 0.0), Vector2(0.82, 0.80), bronze, basalt_base, Color("#FFCC66"), 90.0)

	_add_interactive_doorway(ctx, d * 0.5, 0.36, 1.50, 1.62, bronze, slate, basalt_base, Color("#2E8E9A"), Color("#7CF2FF"), true)


# ==============================================================================
# 6. Maritime Museum (Tideglass Cove — Classical Sandstone Hall & Sea-Glass Skylight)
# ==============================================================================

static func _add_wooden_cargo_barrel(parent: Node3D, pos: Vector3, scale_mult: float = 1.0, with_rope_coil: bool = false) -> void:
	## Coopered 3D pixel-textured harbor cargo barrel with dark wrought-iron hoops & optional coiled rope!
	var br := Node3D.new()
	br.name = "WoodenCargoBarrel3D"
	br.add_to_group("hd2d_cargo_barrel")
	br.position = pos
	parent.add_child(br)
	var s := scale_mult
	var stave_m := _wood_mat(Color("#7C4E28"), Vector3(2.2, 1.4, 1.0))
	var lid_m := _wood_mat(Color("#5E3A1C"), Vector3(1.5, 1.5, 1.0))
	var iron_m := _mat(TEX_STONE_RUIN, Color("#2E323C"), Vector3.ONE, 0.48, 0.52, false)
	var rope_m := _mat(TEX_BRIDGE_PLANKS, Color("#CAA66E"), Vector3(2.0, 2.0, 1.0), 0.94, 0.0, false)
	# Subtle barrel bulge (lower taper + middle belly + upper taper)
	_add_cyl(br, 0.24 * s, 0.20 * s, 0.24 * s, 10, Vector3(0.0, 0.12 * s, 0.0), stave_m)
	_add_cyl(br, 0.245 * s, 0.245 * s, 0.22 * s, 10, Vector3(0.0, 0.34 * s, 0.0), stave_m)
	_add_cyl(br, 0.205 * s, 0.24 * s, 0.22 * s, 10, Vector3(0.0, 0.55 * s, 0.0), stave_m)
	# Dark wrought-iron binding hoops + recessed top lid
	_add_cyl(br, 0.236 * s, 0.232 * s, 0.05 * s, 10, Vector3(0.0, 0.19 * s, 0.0), iron_m)
	_add_cyl(br, 0.234 * s, 0.238 * s, 0.05 * s, 10, Vector3(0.0, 0.49 * s, 0.0), iron_m)
	_add_cyl(br, 0.19 * s, 0.19 * s, 0.03 * s, 10, Vector3(0.0, 0.65 * s, 0.0), lid_m)
	if with_rope_coil:
		_add_cyl(br, 0.145 * s, 0.155 * s, 0.055 * s, 10, Vector3(0.0, 0.69 * s, 0.0), rope_m)
		_add_cyl(br, 0.105 * s, 0.115 * s, 0.045 * s, 10, Vector3(0.0, 0.73 * s, 0.0), rope_m)


static func _build_maritime_museum(ctx: Dictionary) -> void:
	var root := ctx["root"] as Node3D
	var fw: float = float(ctx["fw"])
	var fd: float = float(ctx["fd"])
	var w := fw * 0.92
	var d := fd * 0.86

	var sandstone := _mat(TEX_CARVED_MASONRY, Color("#E2D4B4"), Vector3(2.8, 1.8, 1.0), 0.88)
	var trim_stone := _mat(TEX_STONE_RUIN, Color("#BDAE8E"), Vector3(2.0, 1.2, 1.0), 0.90)
	var slate_roof := _mat(TEX_CARVED_MASONRY, Color("#348BA6"), Vector3(3.0, 2.0, 1.0), 0.74, 0.12)
	var bronze := _mat(TEX_STONE_RUIN, Color("#B48446"), Vector3.ONE, 0.45, 0.42)
	var skylight := _emissive_mat(Color("#6CD8EC"), 0.82)
	var door_wood := _wood_mat(Color("#5C3D24"))

	_add_box(root, Vector3(w + 0.50, 0.38, d + 0.44), Vector3(0.0, 0.19, 0.0), trim_stone)
	_add_box(root, Vector3(w, 2.28, d), Vector3(0.0, 0.38 + 1.14, 0.0), sandstone)
	_add_chamfered_quoins(root, w, d, 0.38, 2.30, trim_stone, 0.32)
	# L-shaped Fossil Exhibit East Wing breaking up the single-box hall!
	_add_side_wing(ctx, 1.0, w, d, 0.38, 1.54, 1.88, d * 0.72, -0.14, sandstone, slate_roof, bronze, trim_stone, Color("#FFE08E"), Color("#2D6B82"), Color("#E8745C"))
	# Deep classical front portico with stepped limestone stairs, columns & triangular gabled pediment!
	_add_recessed_entry_porch(root, d * 0.5, 0.38, 2.18, 2.02, 0.74, sandstone, slate_roof, trim_stone, bronze, true)
	for cx in [-w * 0.22, w * 0.22]:
		_add_cyl(root, 0.14, 0.17, 2.08, 10, Vector3(cx, 0.38 + 1.04, d * 0.5 + 0.60), sandstone)

	# True 4-sided overhanging hipped blue-slate roof + sea-glass skylight + twin front gabled dormers + smoking hearth chimney!
	_add_hipped_roof(root, w, d, 2.66, 1.12, slate_roof, bronze, 0.42, 0.44)
	_add_roof_dormer(ctx, Vector3(-w * 0.28, 2.86, d * 0.28), 0.84, 0.66, 0.84, sandstone, slate_roof, bronze, Color("#FFE08E"))
	_add_roof_dormer(ctx, Vector3(w * 0.28, 2.86, d * 0.28), 0.84, 0.66, 0.84, sandstone, slate_roof, bronze, Color("#FFE08E"))
	_add_chimney_with_smoke(ctx, Vector3(-w * 0.36, 0.38, -d * 0.28), 4.05, trim_stone)
	_add_box(root, Vector3(w * 0.36, 0.44, d * 0.34), Vector3(0.0, 3.74, 0.0), skylight, false)
	for mx in [-w * 0.12, 0.0, w * 0.12]:
		_add_box(root, Vector3(0.07, 0.46, d * 0.37), Vector3(mx, 3.74, 0.0), bronze, false)
	_add_box(root, Vector3(w * 0.40, 0.12, d * 0.38), Vector3(0.0, 4.00, 0.0), bronze)
	# Diegetic bronze anchor/trident crest above front portico pediment
	_add_box(root, Vector3(0.12, 0.62, 0.12), Vector3(0.0, 3.24, d * 0.5 + 0.64), bronze)
	_add_box(root, Vector3(0.52, 0.10, 0.10), Vector3(0.0, 3.30, d * 0.5 + 0.64), bronze)
	_add_box(root, Vector3(0.38, 0.10, 0.10), Vector3(0.0, 3.04, d * 0.5 + 0.64), bronze)

	var mus_sh := _wood_mat(Color("#2D6880"))
	_add_mullioned_window(ctx, Vector3(-w * 0.34, 1.54, d * 0.5 + 0.02), Vector2(0.70, 0.88), bronze, trim_stone, Color("#FFE08E"), 0.0, true, true, mus_sh, true, Color("#FF5A42"))
	_add_mullioned_window(ctx, Vector3(w * 0.34, 1.54, d * 0.5 + 0.02), Vector2(0.70, 0.88), bronze, trim_stone, Color("#FFE08E"), 0.0, true, true, mus_sh, true, Color("#FFD248"))
	_add_mullioned_window(ctx, Vector3(-w * 0.5 - 0.02, 1.54, 0.0), Vector2(0.84, 0.80), bronze, trim_stone, Color("#FFE08E"), -90.0)
	_add_mullioned_window(ctx, Vector3(w * 0.5 + 0.02, 1.54, 0.0), Vector2(0.84, 0.80), bronze, trim_stone, Color("#FFE08E"), 90.0)
	_add_wall_lantern_and_sign(ctx, Vector3(-w * 0.5 - 0.02, 2.26, d * 0.38), bronze, Color("#345B6E"), Color("#F2B844"), Color("#FFE08E"), -1.0)
	# Prominent high-contrast hanging nautical banners mounted on the front portico piers & boardwalk east wall!
	_add_swaying_banner(ctx, Vector3(-1.02, 2.22, d * 0.5 + 0.86), Vector2(0.42, 1.18), Color("#183E72"), Color("#F8CA44"))
	_add_swaying_banner(ctx, Vector3(1.02, 2.22, d * 0.5 + 0.86), Vector2(0.42, 1.18), Color("#183E72"), Color("#F8CA44"))
	_add_swaying_banner(ctx, Vector3(w * 0.5 + 1.38, 1.96, -0.14), Vector2(0.42, 1.02), Color("#C23B2B"), Color("#F8CA44"), 90.0)
	# Cluster of wooden cargo barrels tucked cleanly beside the northeast corner wall (facing harbor boardwalk!)
	_add_wooden_cargo_barrel(root, Vector3(w * 0.5 + 1.48, 0.0, -d * 0.36), 1.04, false)
	_add_wooden_cargo_barrel(root, Vector3(w * 0.5 + 1.82, 0.0, -d * 0.14), 0.94, false)
	_add_wooden_cargo_barrel(root, Vector3(w * 0.5 + 1.42, 0.0, -d * 0.02), 0.88, true)

	_add_interactive_doorway(ctx, d * 0.5, 0.38, 1.44, 1.58, bronze, door_wood, trim_stone, Color("#2D6882"), Color("#FFE088"), true)


# ==============================================================================
# 7. Battle Dojo (Tideglass Cove — Tiered Curved Timber Pagoda & Martial Banners)
# ==============================================================================

static func _build_battle_dojo(ctx: Dictionary) -> void:
	var root := ctx["root"] as Node3D
	var fw: float = float(ctx["fw"])
	var fd: float = float(ctx["fd"])
	var w := fw * 0.92
	var d := fd * 0.86

	var stone_base := _mat(TEX_CARVED_MASONRY, Color("#565860"), Vector3(2.6, 1.4, 1.0), 0.90)
	var plaster := _plaster_mat(Color("#EDE2CC"))
	var timber := _wood_mat(Color("#4E2C1A"))
	var tile_roof := _mat(TEX_TERRACOTTA, Color("#8C3228"), Vector3(3.0, 2.0, 1.0), 0.80)
	var gold_trim := _mat(TEX_STONE_RUIN, Color("#D8A240"), Vector3.ONE, 0.45, 0.42)

	_add_box(root, Vector3(w + 0.52, 0.38, d + 0.46), Vector3(0.0, 0.19, 0.0), stone_base)
	_add_box(root, Vector3(w, 2.16, d), Vector3(0.0, 0.38 + 1.08, 0.0), plaster)
	# Chamfered corner quoins + L-shaped martial training veranda wing + recessed dojo porch!
	_add_chamfered_quoins(root, w, d, 0.38, 2.20, timber, 0.28)
	_add_side_wing(ctx, 1.0, w, d, 0.38, 1.48, 1.76, d * 0.70, 0.12, plaster, tile_roof, timber, stone_base, Color("#FFCA68"), Color("#78281E"), Color("#E89634"))
	_add_recessed_entry_porch(root, d * 0.5, 0.38, 2.12, 1.88, 0.70, timber, tile_roof, stone_base, gold_trim, true)
	_add_box(root, Vector3(w + 0.08, 0.14, d + 0.08), Vector3(0.0, 1.54, 0.0), timber)
	# Sweeping 2-tier Pagoda Roof with front dormer, hearth chimney & gilded ridge horn tips!
	_add_pitched_roof(root, w, d, 2.54, 0.98, tile_roof, plaster, timber, 0.58, 0.54)
	_add_chimney_with_smoke(ctx, Vector3(-w * 0.36, 0.38, -d * 0.26), 4.05, stone_base)
	_add_box(root, Vector3(w * 0.62, 0.72, d * 0.60), Vector3(0.0, 3.40, 0.0), plaster)
	_add_pitched_roof(root, w * 0.64, d * 0.62, 3.74, 0.84, tile_roof, plaster, gold_trim, 0.46, 0.42)
	for sx in [-1.0, 1.0]:
		_add_box(root, Vector3(0.22, 0.38, 0.16), Vector3(sx * (w * 0.32 + 0.42), 4.72, 0.0), gold_trim, true, Vector3(0.0, 0.0, -sx * 18.0))

	var dojo_sh := _wood_mat(Color("#7C2B22"))
	_add_mullioned_window(ctx, Vector3(-w * 0.32, 1.48, d * 0.5 + 0.02), Vector2(0.70, 0.78), timber, stone_base, Color("#FFCA68"), 0.0, true, true, dojo_sh, true, Color("#F2A83A"))
	_add_mullioned_window(ctx, Vector3(w * 0.32, 1.48, d * 0.5 + 0.02), Vector2(0.70, 0.78), timber, stone_base, Color("#FFCA68"), 0.0, true, true, dojo_sh, true, Color("#F2A83A"))
	_add_mullioned_window(ctx, Vector3(-w * 0.5 - 0.02, 1.48, 0.0), Vector2(0.84, 0.74), timber, stone_base, Color("#FFCA68"), -90.0)
	_add_mullioned_window(ctx, Vector3(w * 0.5 + 0.02, 1.48, 0.0), Vector2(0.84, 0.74), timber, stone_base, Color("#FFCA68"), 90.0)
	_add_wall_lantern_and_sign(ctx, Vector3(-w * 0.5 - 0.02, 2.18, d * 0.38), timber, Color("#7A261E"), Color("#F4B844"), Color("#FFD274"), -1.0)
	_add_swaying_banner(ctx, Vector3(-1.38, 2.40, d * 0.5 + 0.32), Vector2(0.46, 1.28), Color("#B83226"), Color("#F4B844"))
	_add_swaying_banner(ctx, Vector3(1.38, 2.40, d * 0.5 + 0.32), Vector2(0.46, 1.28), Color("#B83226"), Color("#F4B844"))

	_add_interactive_doorway(ctx, d * 0.5, 0.38, 1.48, 1.58, timber, _wood_mat(Color("#76482A")), stone_base, Color("#B83226"), Color("#FFD274"), true)


# ==============================================================================
# 8. Ferry Dock Harbor Masterhouse (Tideglass Cove — Timber Quay, Awning & Beacon)
# ==============================================================================

static func _build_ferry_dock(ctx: Dictionary) -> void:
	var root := ctx["root"] as Node3D
	var fw: float = float(ctx["fw"])
	var fd: float = float(ctx["fd"])
	var w := fw * 0.90
	var d := fd * 0.84

	var piling_wood := _wood_mat(Color("#4E341E"))
	var plank_wall := _mat(TEX_BRIDGE_PLANKS, Color("#C49D6E"), Vector3(2.4, 1.8, 1.0), 0.90)
	var blue_roof := _mat(TEX_CARVED_MASONRY, Color("#2E7CA4"), Vector3(2.8, 2.0, 1.0), 0.76, 0.10)
	var awning_white := _mat(TEX_STONE_RUIN, Color("#EFE6D2"), Vector3.ONE, 0.88, 0.0, false)
	var awning_blue := _mat(TEX_STONE_RUIN, Color("#2B78A4"), Vector3.ONE, 0.88, 0.0, false)
	var brass := _mat(TEX_STONE_RUIN, Color("#C89844"), Vector3.ONE, 0.44, 0.44)
	var beacon_glow := _emissive_mat(Color("#FFE074"), 1.85)

	# Raised timber deck over stout harbor pilings
	_add_box(root, Vector3(w + 0.56, 0.24, d + 0.56), Vector3(0.0, 0.30, 0.0), plank_wall)
	for px in [-w * 0.46, 0.0, w * 0.46]:
		for pz in [-d * 0.44, d * 0.44]:
			_add_cyl(root, 0.14, 0.16, 0.46, 8, Vector3(px, 0.20, pz), piling_wood)

	# Harbor masterhouse body + L-shaped ticket-booth wing + chamfered timber quoins + pitched maritime roof + dormer!
	_add_box(root, Vector3(w, 2.04, d), Vector3(0.0, 0.42 + 1.02, 0.0), plank_wall)
	_add_chamfered_quoins(root, w, d, 0.42, 2.08, piling_wood, 0.24)
	_add_side_wing(ctx, -1.0, w, d, 0.42, 1.42, 1.68, d * 0.70, 0.12, plank_wall, blue_roof, piling_wood, piling_wood, Color("#FFD674"), Color("#26688A"), Color("#F0745A"))
	_add_pitched_roof(root, w, d, 2.46, 0.98, blue_roof, plank_wall, piling_wood, 0.46, 0.44)
	_add_roof_dormer(ctx, Vector3(-w * 0.26, 2.66, d * 0.26), 0.78, 0.62, 0.80, plank_wall, blue_roof, brass, Color("#FFD86C"))
	_add_chimney_with_smoke(ctx, Vector3(w * 0.34, 0.42, -d * 0.26), 3.62, _mat(TEX_CARVED_MASONRY, Color("#6C7076"), Vector3(1.6, 2.2, 1.0), 0.90))
	# Lookout balcony overlooking the harbor quay
	_add_timber_balcony(root, Vector3(w * 0.24, 2.18, d * 0.5), w * 0.38, 0.48, plank_wall, piling_wood, 0.0)

	# Cupola Maritime Signal Lantern perched on roof ridge!
	_add_box(root, Vector3(0.76, 0.62, 0.76), Vector3(0.0, 3.68, 0.0), piling_wood)
	_add_box(root, Vector3(0.54, 0.44, 0.54), Vector3(0.0, 3.72, 0.0), beacon_glow, false)
	_add_cyl(root, 0.08, 0.58, 0.42, 4, Vector3(0.0, 4.18, 0.0), blue_roof, true, Vector3(0.0, 45.0, 0.0))
	var sig_lt := HD2DEnvironment.add_omni_glow(root, Vector3(0.0, 3.78, 0.45), Color("#FFD86C"), 0.92, 6.0)
	_register_flicker_window(ctx, beacon_glow, sig_lt, 0.92, 2.0)

	# Recessed covered entry porch with timber support posts & striped blue-and-cream harbor awning!
	_add_recessed_entry_porch(root, d * 0.5, 0.42, w * 0.78, 1.72, 0.74, piling_wood, blue_roof, piling_wood, brass, false, Color("#2B78A4"), Color("#EFE6D2"))

	var dock_sh := _wood_mat(Color("#256282"))
	_add_mullioned_window(ctx, Vector3(-w * 0.31, 1.44, d * 0.5 + 0.02), Vector2(0.68, 0.74), piling_wood, brass, Color("#FFD674"), 0.0, true, true, dock_sh, true, Color("#E8745C"))
	_add_mullioned_window(ctx, Vector3(w * 0.31, 1.44, d * 0.5 + 0.02), Vector2(0.68, 0.74), piling_wood, brass, Color("#FFD674"), 0.0, true, true, dock_sh, true, Color("#F2C24C"))
	_add_wall_lantern_and_sign(ctx, Vector3(w * 0.5 + 0.02, 2.10, d * 0.36), brass, Color("#265872"), Color("#F4B844"), Color("#FFE074"), 1.0)
	_add_flutter_pennant(ctx, Vector3(w * 0.44, 2.48, d * 0.44), 1.35, Color("#2488B2"), Color("#F4B844"))

	_add_interactive_doorway(ctx, d * 0.5, 0.42, 1.32, 1.50, piling_wood, _wood_mat(Color("#36566A")), piling_wood, Color("#2B78A4"), Color("#FFE08A"), false)


# ==============================================================================
# 9. Canopy Treehouse (Cycad Spire — Raised Stilts, Ladder & Swaying Hanging Lantern)
# ==============================================================================

static func _build_canopy_treehouse(ctx: Dictionary) -> void:
	var root := ctx["root"] as Node3D
	var fw: float = float(ctx["fw"])
	var fd: float = float(ctx["fd"])
	var w := fw * 0.88
	var d := fd * 0.84
	var stilt_h := 1.05

	var bark_wood := _wood_mat(Color("#54361F"), Vector3(1.8, 2.4, 1.0))
	var deck_wood := _mat(TEX_BRIDGE_PLANKS, Color("#B48450"), Vector3(2.4, 2.0, 1.0), 0.90)
	var cabin_wall := _wood_mat(Color("#A87846"), Vector3(2.8, 2.0, 1.0))
	var thatch_roof := _mat(TEX_THATCH, Color("#60B454"), Vector3(3.0, 2.0, 1.0), 0.90)
	var leaf_accent := _mat(TEX_THATCH, Color("#428E3C"), Vector3(2.0, 1.6, 1.0), 0.90)
	var lantern_glow := _emissive_mat(Color("#FFC04A"), 1.85)
	var bronze := _mat(TEX_STONE_RUIN, Color("#9C7038"), Vector3.ONE, 0.50, 0.36)

	# 4 Stout Wooden Stilts + Cross-Braces elevating the treehouse cleanly above forest ground!
	for sx in [-w * 0.44, w * 0.44]:
		for sz in [-d * 0.42, d * 0.42]:
			_add_cyl(root, 0.18, 0.23, stilt_h + 0.16, 8, Vector3(sx, stilt_h * 0.5, sz), bark_wood)
	_add_box(root, Vector3(w * 0.88, 0.12, 0.12), Vector3(0.0, stilt_h * 0.46, -d * 0.42), bark_wood)
	_add_box(root, Vector3(0.12, 0.12, d * 0.84), Vector3(-w * 0.44, stilt_h * 0.46, 0.0), bark_wood)
	_add_box(root, Vector3(0.12, 0.12, d * 0.84), Vector3(w * 0.44, stilt_h * 0.46, 0.0), bark_wood)

	# Elevated Wraparound Timber Deck + Perimeter Railing Posts
	_add_box(root, Vector3(w + 0.72, 0.18, d + 0.84), Vector3(0.0, stilt_h + 0.06, 0.12), deck_wood)
	for rx in [-w * 0.48 - 0.16, -0.88, 0.88, w * 0.48 + 0.16]:
		_add_box(root, Vector3(0.10, 0.52, 0.10), Vector3(rx, stilt_h + 0.36, d * 0.5 + 0.44), bark_wood)
	_add_box(root, Vector3((w * 0.48 - 0.70), 0.08, 0.08), Vector3(-(w * 0.24 + 0.52), stilt_h + 0.58, d * 0.5 + 0.44), bark_wood)
	_add_box(root, Vector3((w * 0.48 - 0.70), 0.08, 0.08), Vector3((w * 0.24 + 0.52), stilt_h + 0.58, d * 0.5 + 0.44), bark_wood)

	# 3D Wooden Entry Ladder descending from elevated porch down to forest trail!
	var lad_z := d * 0.5 + 0.54
	_add_box(root, Vector3(0.09, stilt_h + 0.34, 0.09), Vector3(-0.34, stilt_h * 0.52, lad_z), bark_wood, true, Vector3(-16.0, 0.0, 0.0))
	_add_box(root, Vector3(0.09, stilt_h + 0.34, 0.09), Vector3(0.34, stilt_h * 0.52, lad_z), bark_wood, true, Vector3(-16.0, 0.0, 0.0))
	for ri in range(5):
		var frac := float(ri + 1) / 5.5
		var ry := frac * (stilt_h + 0.04)
		var rz := lad_z + 0.14 - frac * 0.30
		_add_box(root, Vector3(0.72, 0.07, 0.09), Vector3(0.0, ry, rz), deck_wood)

	# Swaying Hanging Warm Amber Lantern suspended beneath the elevated deck!
	var lan_piv := Node3D.new()
	lan_piv.position = Vector3(-w * 0.32, stilt_h - 0.02, d * 0.5 + 0.34)
	root.add_child(lan_piv)
	_add_box(lan_piv, Vector3(0.04, 0.26, 0.04), Vector3(0.0, -0.13, 0.0), bronze, false)
	_add_box(lan_piv, Vector3(0.24, 0.07, 0.24), Vector3(0.0, -0.26, 0.0), bronze, false)
	_add_box(lan_piv, Vector3(0.18, 0.24, 0.18), Vector3(0.0, -0.39, 0.0), lantern_glow, false)
	_add_box(lan_piv, Vector3(0.24, 0.06, 0.24), Vector3(0.0, -0.52, 0.0), bronze, false)
	var lan_lt := HD2DEnvironment.add_omni_glow(lan_piv, Vector3(0.0, -0.40, 0.28), Color("#FFB442"), 0.68, 4.4)
	_register_flicker_window(ctx, lantern_glow, lan_lt, 0.68, 1.75)

	var reg := ctx["anim_registry"] as Dictionary
	var b_list: Array = reg.get("swaying_cloths", []) as Array
	b_list.append({ "node": lan_piv, "axis": "z", "amp": 0.13, "speed": 2.2, "phase": float(ctx["phase"]) })
	reg["swaying_cloths"] = b_list

	# Main Raised Timber Treehouse Cabin + L-Shaped Cantilevered Loft Bay + Dormer + Smoking Chimney!
	var cabin_y := stilt_h + 0.15
	_add_box(root, Vector3(w, 1.84, d), Vector3(0.0, cabin_y + 0.92, -0.06), cabin_wall)
	_add_chamfered_quoins(root, w, d, cabin_y, 1.88, bark_wood, 0.24)
	# Cantilevered side alcove wing braced by angled wooden strut underneath!
	_add_side_wing(ctx, 1.0, w, d, cabin_y, 1.38, 1.54, d * 0.70, -0.04, cabin_wall, thatch_roof, bark_wood, deck_wood, Color("#FFD470"), Color("#3C7A3A"), Color("#F4A236"))
	_add_box(root, Vector3(0.16, 1.15, 0.16), Vector3(w * 0.5 + 0.48, cabin_y - 0.36, -0.04), bark_wood, true, Vector3(0.0, 0.0, -34.0))
	# Steep overhanging leafy-thatch roof + protruding front gabled attic dormer + hearth chimney!
	_add_pitched_roof(root, w, d, cabin_y + 1.84, 1.08, thatch_roof, cabin_wall, bark_wood, 0.54, 0.52)
	_add_roof_dormer(ctx, Vector3(-w * 0.22, cabin_y + 2.02, d * 0.24), 0.78, 0.62, 0.78, cabin_wall, leaf_accent, bark_wood, Color("#FFD470"))
	_add_chimney_with_smoke(ctx, Vector3(-w * 0.34, cabin_y, -d * 0.28), 3.35, _mat(TEX_MOSSY_COBBLE, Color("#606C5A"), Vector3(1.5, 2.0, 1.0), 0.92))
	# Covered mini-gable porch canopy over the treehouse entrance doorway
	_add_recessed_entry_porch(root, d * 0.5 - 0.06, cabin_y, 1.76, 1.52, 0.52, bark_wood, leaf_accent, deck_wood, bark_wood, true)
	# Leafy frond trim accents along roof ridge
	for lx in [-w * 0.34, 0.0, w * 0.34]:
		_add_box(root, Vector3(0.76, 0.22, 0.42), Vector3(lx, cabin_y + 2.96, 0.0), leaf_accent)

	var tree_sh := _wood_mat(Color("#38763A"))
	_add_mullioned_window(ctx, Vector3(-w * 0.30, cabin_y + 0.96, d * 0.5 - 0.04), Vector2(0.60, 0.66), bark_wood, deck_wood, Color("#FFD470"), 0.0, true, true, tree_sh, true, Color("#F48A46"))
	_add_mullioned_window(ctx, Vector3(w * 0.30, cabin_y + 0.96, d * 0.5 - 0.04), Vector2(0.60, 0.66), bark_wood, deck_wood, Color("#FFD470"), 0.0, true, true, tree_sh, true, Color("#E8CA4A"))
	_add_mullioned_window(ctx, Vector3(-w * 0.5 - 0.02, cabin_y + 0.96, -0.06), Vector2(0.70, 0.68), bark_wood, deck_wood, Color("#FFD470"), -90.0)
	_add_mullioned_window(ctx, Vector3(w * 0.5 + 0.02, cabin_y + 0.96, -0.06), Vector2(0.70, 0.68), bark_wood, deck_wood, Color("#FFD470"), 90.0)
	_add_wall_lantern_and_sign(ctx, Vector3(-w * 0.5 - 0.02, cabin_y + 1.58, d * 0.34), bronze, Color("#6A4222"), Color("#62D86C"), Color("#FFC04A"), -1.0)

	_add_interactive_doorway(ctx, d * 0.5 - 0.06, cabin_y, 1.16, 1.38, bark_wood, _wood_mat(Color("#7C4E28")), deck_wood, Color("#4E8A42"), Color("#FFE08A"), false)


# ==============================================================================
# 10. Pitched 3D Canvas Pavilion Tents (Rimwatch Camp — Tournament & Supply Tents)
# ==============================================================================

static func _build_canvas_tent(ctx: Dictionary, is_tournament: bool) -> void:
	var root := ctx["root"] as Node3D
	var fw: float = float(ctx["fw"])
	var fd: float = float(ctx["fd"])
	var w := fw * 0.92
	var d := fd * 0.88

	var timber := _wood_mat(Color("#54361E"))
	var stone_pad := _mat(TEX_CLIFF_ROCK, Color("#3A3B42"), Vector3(2.4, 1.6, 1.0), 0.92)
	var canvas_a := _mat(TEX_STONE_RUIN, Color("#BA3A2A") if is_tournament else Color("#6C6E48"), Vector3(1.8, 1.4, 1.0), 0.94, 0.0, false)
	var canvas_b := _mat(TEX_STONE_RUIN, Color("#EFE0B8") if is_tournament else Color("#D8C698"), Vector3(1.8, 1.4, 1.0), 0.94, 0.0, false)
	var trim_gold := _mat(TEX_STONE_RUIN, Color("#D69E3E"), Vector3.ONE, 0.48, 0.36)
	var warm_glow := _emissive_mat(Color("#FFBE50"), 1.55)

	# Rugged stone camp deck & outer wooden guy-rope stakes
	_add_box(root, Vector3(w + 0.48, 0.16, d + 0.42), Vector3(0.0, 0.08, 0.0), stone_pad)
	for sx in [-w * 0.5 - 0.24, w * 0.5 + 0.24]:
		for sz in [-d * 0.42, 0.0, d * 0.42]:
			_add_cyl(root, 0.05, 0.06, 0.62, 6, Vector3(sx, 0.30, sz), timber, true, Vector3(0.0, 0.0, -14.0 if sx > 0.0 else 14.0))

	# Striped vertical canvas side-walls + heavy timber corner posts
	var wall_h := 1.76 if is_tournament else 1.56
	_add_box(root, Vector3(w, wall_h, d), Vector3(0.0, 0.16 + wall_h * 0.5, 0.0), canvas_b)
	var stripe_cnt := 6 if is_tournament else 4
	var stripe_w := w / float(stripe_cnt)
	for si in range(stripe_cnt):
		if si % 2 == 0:
			var sx := -w * 0.5 + (float(si) + 0.5) * stripe_w
			_add_box(root, Vector3(stripe_w, wall_h + 0.02, d + 0.04), Vector3(sx, 0.16 + wall_h * 0.5, 0.0), canvas_a)
	_add_corner_pilasters(root, w, d, 0.16, wall_h + 0.12, timber, 0.18)

	# Dramatic steep pitched 3D pavilion roof canopy + asymmetric canvas side gear annex + peaked cupola vent!
	var ridge_h := 1.55 if is_tournament else 1.24
	_add_pitched_roof(root, w, d, 0.16 + wall_h, ridge_h, canvas_a, canvas_b, timber, 0.44, 0.46)
	# Asymmetric side awning gear-annex supported by diagonal timber poles (breaks box silhouette!)
	var annex_x := w * 0.5 + 0.62
	_add_box(root, Vector3(1.28, 0.09, d * 0.72), Vector3(annex_x, wall_h * 0.88, 0.06), canvas_a, true, Vector3(0.0, 0.0, -22.0))
	for az: float in [-d * 0.30, d * 0.40]:
		_add_cyl(root, 0.055, 0.065, wall_h * 0.74, 6, Vector3(w * 0.5 + 1.16, wall_h * 0.38, az), timber)
	# Peaked canvas cupola vent atop center ridge + recessed peaked entry porch awning!
	_add_box(root, Vector3(1.16, 0.34, 0.76), Vector3(0.0, 0.16 + wall_h + ridge_h + 0.12, 0.0), canvas_b, true)
	_add_pitched_roof(root, 1.16, 0.76, 0.16 + wall_h + ridge_h + 0.28, 0.42, canvas_a, canvas_b, trim_gold, 0.24, 0.24)
	_add_recessed_entry_porch(root, d * 0.5, 0.16, 2.02, 1.58, 0.68, timber, canvas_a, stone_pad, trim_gold, true)
	_add_wall_lantern_and_sign(ctx, Vector3(-w * 0.5 - 0.02, wall_h - 0.04, d * 0.38), timber, Color("#8E2E22") if is_tournament else Color("#585A3A"), Color("#F4C44E"), Color("#FFBE50"), -1.0)
	# Contrasting canvas canopy roof stripes along front & back slopes
	var half_d := (d + 0.46) * 0.5
	var slope_len := sqrt(half_d * half_d + ridge_h * ridge_h) + 0.10
	var slope_ang := rad_to_deg(atan2(ridge_h, half_d))
	for si in range(stripe_cnt):
		if si % 2 == 1:
			var sx := -w * 0.5 + (float(si) + 0.5) * stripe_w
			_add_box(root, Vector3(stripe_w * 0.92, 0.18, slope_len), Vector3(sx, 0.16 + wall_h + ridge_h * 0.5 + 0.06, half_d * 0.5), canvas_b, true, Vector3(slope_ang, 0.0, 0.0))
			_add_box(root, Vector3(stripe_w * 0.92, 0.18, slope_len), Vector3(sx, 0.16 + wall_h + ridge_h * 0.5 + 0.06, -half_d * 0.5), canvas_b, true, Vector3(-slope_ang, 0.0, 0.0))

	# Fluttering Roof Pennants at both ridge peaks (signature Tournament / Expedition silhouette!)
	var peak_y := 0.16 + wall_h + ridge_h + 0.14
	var flag_col := Color("#D83C2C") if is_tournament else Color("#E69C32")
	_add_flutter_pennant(ctx, Vector3(-w * 0.36, peak_y, 0.0), 1.15 if is_tournament else 0.92, flag_col, Color("#F4C44E"))
	_add_flutter_pennant(ctx, Vector3(w * 0.36, peak_y, 0.0), 1.15 if is_tournament else 0.92, flag_col, Color("#F4C44E"))
	if is_tournament:
		_add_flutter_pennant(ctx, Vector3(0.0, peak_y, 0.0), 1.45, Color("#F4A236"), Color("#FFF0B0"))

	# Warm glowing tent flap lantern light & open-flap doorway
	_add_box(root, Vector3(0.28, 0.24, 0.22), Vector3(-1.02, 1.62, d * 0.5 + 0.16), warm_glow, false)
	_add_box(root, Vector3(0.28, 0.24, 0.22), Vector3(1.02, 1.62, d * 0.5 + 0.16), warm_glow, false)
	var tent_lt := HD2DEnvironment.add_omni_glow(root, Vector3(0.0, 1.48, d * 0.5 + 0.65), Color("#FFB848"), 0.72, 4.8)
	_register_flicker_window(ctx, warm_glow, tent_lt, 0.72, 1.95)

	# Rolled-back canvas flap trim flanking entrance
	_add_swaying_banner(ctx, Vector3(-0.92, 1.72, d * 0.5 + 0.14), Vector2(0.32, 1.42), Color("#B43A2A") if is_tournament else Color("#6C6442"), Color("#E6B856"))
	_add_swaying_banner(ctx, Vector3(0.92, 1.72, d * 0.5 + 0.14), Vector2(0.32, 1.42), Color("#B43A2A") if is_tournament else Color("#6C6442"), Color("#E6B856"))

	_add_interactive_doorway(ctx, d * 0.5, 0.16, 1.42, 1.52, timber, canvas_a, stone_pad, flag_col, Color("#FFC860"), true)


# ==============================================================================
# 11. Route Campfire Cabin (Rimwatch Camp / Rest Houses — Log Cabin + Smoking Chimney)
# ==============================================================================

static func _build_campfire_cabin(ctx: Dictionary) -> void:
	var root := ctx["root"] as Node3D
	var fw: float = float(ctx["fw"])
	var fd: float = float(ctx["fd"])
	var w := fw * 0.90
	var d := fd * 0.84

	var stone := _mat(TEX_CLIFF_ROCK, Color("#4A484E"), Vector3(2.4, 1.6, 1.0), 0.92)
	var log_wall := _wood_mat(Color("#6A4224"), Vector3(2.6, 2.0, 1.0))
	var dark_log := _wood_mat(Color("#442814"), Vector3(2.0, 1.6, 1.0))
	var roof_mat := _mat(TEX_TERRACOTTA, Color("#7A3E2A"), Vector3(2.8, 2.0, 1.0), 0.86)

	_add_box(root, Vector3(w + 0.44, 0.34, d + 0.40), Vector3(0.0, 0.17, 0.0), stone)
	_add_box(root, Vector3(w, 1.98, d), Vector3(0.0, 0.34 + 0.99, 0.0), log_wall)
	_add_chamfered_quoins(root, w, d, 0.34, 2.00, dark_log, 0.26)
	# L-shaped woodshed / hearth annex wing + recessed timber porch with stone stairs & gabled canopy + dormer!
	_add_side_wing(ctx, -1.0, w, d, 0.34, 1.38, 1.62, d * 0.70, 0.10, log_wall, roof_mat, dark_log, stone, Color("#FFBE4E"), Color("#563218"), Color("#E8743A"))
	_add_recessed_entry_porch(root, d * 0.5, 0.34, 1.92, 1.66, 0.68, dark_log, roof_mat, stone, dark_log, true)
	_add_pitched_roof(root, w, d, 2.32, 1.06, roof_mat, log_wall, dark_log, 0.48, 0.48)
	_add_roof_dormer(ctx, Vector3(w * 0.24, 2.54, d * 0.24), 0.78, 0.62, 0.78, log_wall, roof_mat, dark_log, Color("#FFBE4E"))

	# Stone hearth chimney with live GPUParticles3D drifting wood-smoke!
	_add_chimney_with_smoke(ctx, Vector3(w * 0.34, 0.34, -d * 0.24), 3.78, stone)

	var cab_sh := _wood_mat(Color("#4E2C16"))
	_add_mullioned_window(ctx, Vector3(-w * 0.30, 1.38, d * 0.5 + 0.02), Vector2(0.64, 0.68), dark_log, stone, Color("#FFBE4E"), 0.0, true, true, cab_sh, true, Color("#F2A83B"))
	_add_mullioned_window(ctx, Vector3(w * 0.30, 1.38, d * 0.5 + 0.02), Vector2(0.64, 0.68), dark_log, stone, Color("#FFBE4E"), 0.0, true, true, cab_sh, true, Color("#E8683C"))
	_add_mullioned_window(ctx, Vector3(-w * 0.5 - 0.02, 1.38, 0.0), Vector2(0.72, 0.68), dark_log, stone, Color("#FFBE4E"), -90.0)
	_add_mullioned_window(ctx, Vector3(w * 0.5 + 0.02, 1.38, 0.0), Vector2(0.72, 0.68), dark_log, stone, Color("#FFBE4E"), 90.0)
	_add_wall_lantern_and_sign(ctx, Vector3(w * 0.5 + 0.02, 2.02, d * 0.36), dark_log, Color("#623B1E"), Color("#FFAA34"), Color("#FFBE4E"), 1.0)

	_add_interactive_doorway(ctx, d * 0.5, 0.34, 1.24, 1.46, dark_log, _wood_mat(Color("#84542E")), stone, Color("#C65E32"), Color("#FFC85C"), false)


# ==============================================================================
# 12. Harbor / Relic / Tech Mart (Blue & Gold Striped Awning + Shop Roof Emblem)
# ==============================================================================

static func _build_mart_building(ctx: Dictionary, is_combo: bool) -> void:
	var root := ctx["root"] as Node3D
	var fw: float = float(ctx["fw"])
	var fd: float = float(ctx["fd"])
	var w := fw * 0.90
	var d := fd * 0.84

	var stone := _mat(TEX_CARVED_MASONRY, Color("#464C58"), Vector3(2.4, 1.6, 1.0), 0.88)
	var wall := _mat(TEX_TIMBER_STUCCO, Color("#F6EFE2"), Vector3(2.0, 1.2, 1.0), 0.86)
	var roof_blue := _mat(TEX_SLATE_ROOF, Color("#4D96E8"), Vector3(2.8, 2.0, 1.0), 0.68, 0.12)
	var fascia_cream := _plaster_mat(Color("#F2ECE0"))
	var awning_blue := _mat(TEX_STONE_RUIN, Color("#2474C4"), Vector3.ONE, 0.84, 0.0, false)
	var awning_gold := _mat(TEX_STONE_RUIN, Color("#EAB844"), Vector3.ONE, 0.82, 0.0, false)
	var bronze := _mat(TEX_STONE_RUIN, Color("#A4783C"), Vector3.ONE, 0.46, 0.38)
	var ball_red := _mat(TEX_STONE_RUIN, Color("#D2342C"), Vector3.ONE, 0.65)
	var ball_wht := _mat(TEX_STONE_RUIN, Color("#F4EFE4"), Vector3.ONE, 0.70)
	var glow_cyan := _emissive_mat(Color("#7EE8FF"), 1.65)

	_add_box(root, Vector3(w + 0.44, 0.32, d + 0.38), Vector3(0.0, 0.16, 0.0), stone)
	_add_box(root, Vector3(w, 2.10, d), Vector3(0.0, 0.32 + 1.05, 0.0), wall)
	# Crisp ivory Pokémon Mart fascia collar band right under the cobalt roof eaves!
	_add_box(root, Vector3(w + 0.18, 0.18, d + 0.18), Vector3(0.0, 2.34, 0.0), fascia_cream)
	_add_chamfered_quoins(root, w, d, 0.32, 2.12, stone, 0.26)
	# L-shaped stockroom side wing + overhanging tiered cobalt-blue roof + twin gabled dormers + smoking chimney!
	_add_side_wing(ctx, -1.0, w, d, 0.32, 1.40, 1.72, d * 0.70, -0.10, wall, roof_blue, bronze, stone, Color("#A2EEFF"), Color("#266AA4"), Color("#F2C044"))
	_add_hipped_roof(root, w, d, 2.44, 1.02, roof_blue, bronze, 0.48, 0.48)
	_add_roof_dormer(ctx, Vector3(-w * 0.26, 2.62, d * 0.24), 0.74, 0.58, 0.76, wall, roof_blue, bronze, Color("#A2EEFF"))
	_add_roof_dormer(ctx, Vector3(w * 0.26, 2.62, d * 0.24), 0.74, 0.58, 0.76, wall, roof_blue, bronze, Color("#A2EEFF"))
	_add_chimney_with_smoke(ctx, Vector3(w * 0.34, 0.32, -d * 0.26), 3.68, stone)

	# Iconic Illuminated 3D Mart Blue/Gold Emblem Shield (or Pokéball Dome if Combo) proudly mounted on roof brow!
	if is_combo:
		_add_dome(root, 0.56, 0.95, Vector3(0.0, 3.42, 0.0), ball_red, true, 12)
		_add_cyl(root, 0.58, 0.58, 0.12, 12, Vector3(0.0, 3.42, 0.0), stone)
		_add_cyl(root, 0.18, 0.18, 0.14, 10, Vector3(0.0, 3.44, 0.52), ball_wht, false, Vector3(90.0, 0.0, 0.0))
	else:
		var sign_z := d * 0.5 + 0.36
		_add_box(root, Vector3(1.18, 0.72, 0.14), Vector3(0.0, 2.98, sign_z), bronze, true)
		_add_box(root, Vector3(1.04, 0.58, 0.16), Vector3(0.0, 2.98, sign_z + 0.02), awning_blue, false)
		_add_cyl(root, 0.26, 0.26, 0.18, 12, Vector3(-0.24, 2.98, sign_z + 0.04), awning_gold, false, Vector3(90.0, 0.0, 0.0))
		_add_cyl(root, 0.14, 0.14, 0.21, 10, Vector3(-0.24, 2.98, sign_z + 0.05), glow_cyan, false, Vector3(90.0, 0.0, 0.0))
		# Stylized glowing pixel-block "M" bar glyph beside orb crest!
		_add_box(root, Vector3(0.07, 0.32, 0.06), Vector3(0.14, 2.98, sign_z + 0.10), glow_cyan, false)
		_add_box(root, Vector3(0.07, 0.32, 0.06), Vector3(0.40, 2.98, sign_z + 0.10), glow_cyan, false)
		_add_box(root, Vector3(0.10, 0.14, 0.06), Vector3(0.27, 3.04, sign_z + 0.10), glow_cyan, false)
		var mart_sign_lt := HD2DEnvironment.add_omni_glow(root, Vector3(0.0, 2.98, sign_z + 0.44), Color("#7EE8FF"), 0.58, 3.6)
		_register_flicker_window(ctx, glow_cyan, mart_sign_lt, 0.58, 1.85)
	# Grounded wooden market barrel tucked beside the right storefront corner!
	_add_wooden_cargo_barrel(root, Vector3(w * 0.5 + 0.28, 0.0, d * 0.34), 0.84, false)

	# Recessed covered shop porch with support posts & blue-and-gold striped fabric awning!
	_add_recessed_entry_porch(root, d * 0.5, 0.32, w * 0.80, 1.78, 0.72, bronze, roof_blue, stone, bronze, false, Color("#2A78BC"), Color("#E6B442"))

	var mart_sh := _wood_mat(Color("#2566A0"))
	_add_mullioned_window(ctx, Vector3(-w * 0.31, 1.38, d * 0.5 + 0.02), Vector2(0.74, 0.82), bronze, stone, Color("#A2EEFF"), 0.0, true, true, mart_sh, true, Color("#F2C044"))
	_add_mullioned_window(ctx, Vector3(w * 0.31, 1.38, d * 0.5 + 0.02), Vector2(0.74, 0.82), bronze, stone, Color("#A2EEFF"), 0.0, true, true, mart_sh, true, Color("#56DCE8"))
	_add_mullioned_window(ctx, Vector3(-w * 0.5 - 0.02, 1.38, 0.0), Vector2(0.76, 0.76), bronze, stone, Color("#FFE294"), -90.0)
	_add_mullioned_window(ctx, Vector3(w * 0.5 + 0.02, 1.38, 0.0), Vector2(0.76, 0.76), bronze, stone, Color("#FFE294"), 90.0)
	_add_wall_lantern_and_sign(ctx, Vector3(w * 0.5 + 0.02, 2.08, d * 0.36), bronze, Color("#225C92"), Color("#F2C044"), Color("#A2EEFF"), 1.0)

	_add_interactive_doorway(ctx, d * 0.5, 0.32, 1.34, 1.52, bronze, awning_blue, stone, Color("#2468A4"), Color("#9CEEFF"), true)


# ==============================================================================
# 13. Apricorn Smithy & Excavation Guildhouse (Forge Chimney / Fossil Emblem)
# ==============================================================================

static func _build_guild_workshop(ctx: Dictionary, is_smithy: bool) -> void:
	var root := ctx["root"] as Node3D
	var fw: float = float(ctx["fw"])
	var fd: float = float(ctx["fd"])
	var w := fw * 0.90
	var d := fd * 0.86

	var basalt := _mat(TEX_CARVED_MASONRY, Color("#3E3D44"), Vector3(2.6, 1.8, 1.0), 0.90)
	var wall := _mat(TEX_STONE_RUIN, Color("#76685A") if is_smithy else Color("#9C886C"), Vector3(2.6, 1.8, 1.0), 0.90)
	var roof := _mat(TEX_TERRACOTTA, Color("#8E3C24") if is_smithy else Color("#7A5230"), Vector3(2.8, 2.0, 1.0), 0.82)
	var timber := _wood_mat(Color("#4E301B"))
	var bronze := _mat(TEX_STONE_RUIN, Color("#A8763C"), Vector3.ONE, 0.44, 0.42)

	_add_box(root, Vector3(w + 0.46, 0.36, d + 0.40), Vector3(0.0, 0.18, 0.0), basalt)
	_add_box(root, Vector3(w, 2.18, d), Vector3(0.0, 0.36 + 1.09, 0.0), wall)
	_add_corner_pilasters(root, w, d, 0.36, 2.26, timber, 0.30)
	_add_pitched_roof(root, w, d, 2.54, 1.04, roof, wall, bronze, 0.48, 0.46)
	# The guild's east chimney used to project directly over the HQ entrance.
	var guild: OverworldBuilding = ctx.building
	var stack_x := -0.34 if guild.building_id == "sparkcrag_guildhall" else 0.34
	_add_chimney_with_smoke(ctx, Vector3(w * stack_x, 0.36, -d * 0.24), 4.05, basalt)

	# Roof Emblem: Pokéball Anvil Crest for Smithy, Carved Amber Fossil Disc for Excavation Guild
	if is_smithy:
		_add_dome(root, 0.42, 0.92, Vector3(0.0, 3.06, d * 0.5 + 0.22), _mat(TEX_STONE_RUIN, Color("#D23C2C"), Vector3.ONE, 0.65), true, 10)
		_add_box(root, Vector3(0.92, 0.14, 0.26), Vector3(0.0, 3.04, d * 0.5 + 0.22), basalt)
	else:
		var amb := _emissive_mat(Color("#FFB43A"), 1.65)
		_add_cyl(root, 0.42, 0.42, 0.16, 10, Vector3(0.0, 3.06, d * 0.5 + 0.22), bronze, true, Vector3(90.0, 0.0, 0.0))
		_add_cyl(root, 0.26, 0.26, 0.20, 10, Vector3(0.0, 3.06, d * 0.5 + 0.22), amb, false, Vector3(90.0, 0.0, 0.0))

	_add_mullioned_window(ctx, Vector3(-w * 0.30, 1.48, d * 0.5 + 0.02), Vector2(0.76, 0.80), bronze, basalt, Color("#FFB242"), 0.0, true)
	_add_mullioned_window(ctx, Vector3(w * 0.30, 1.48, d * 0.5 + 0.02), Vector2(0.76, 0.80), bronze, basalt, Color("#FFB242"), 0.0, true)
	_add_interactive_doorway(ctx, d * 0.5, 0.36, 1.38, 1.54, bronze, timber, basalt, Color("#A44A28"), Color("#FFBE54"), false)


# ==============================================================================
# 14. Biome Residences & Cottages (Stilt / Thermal / Citadel / Player / Rival / Cottage)
# ==============================================================================

static func _build_biome_residence(ctx: Dictionary, kind: String) -> void:
	var root := ctx["root"] as Node3D
	var fw: float = float(ctx["fw"])
	var fd: float = float(ctx["fd"])
	var w := fw * 0.88
	var d := fd * 0.84

	var wall_col := Color("#D8CCB2")
	var roof_col := Color("#884A30")
	var lift_y := 0.34
	match kind:
		"stilt_house":
			wall_col = Color("#B8986A")
			roof_col = Color("#4A7440")
			lift_y = 0.78
		"thermal_longhouse":
			wall_col = Color("#745842")
			roof_col = Color("#486478")
		"citadel_house":
			wall_col = Color("#4A4C58")
			roof_col = Color("#6A3C32")

	var stone := _mat(TEX_CARVED_MASONRY, Color("#484852"), Vector3(2.2, 1.4, 1.0), 0.90)
	var wall := _plaster_mat(wall_col)
	var roof := _mat(TEX_TERRACOTTA, roof_col, Vector3(2.8, 2.0, 1.0), 0.84)
	var timber := _wood_mat(Color("#54361F"))

	if kind == "stilt_house":
		for sx in [-w * 0.42, w * 0.42]:
			for sz in [-d * 0.40, d * 0.40]:
				_add_cyl(root, 0.14, 0.18, lift_y, 8, Vector3(sx, lift_y * 0.5, sz), timber)
		_add_box(root, Vector3(w + 0.42, 0.16, d + 0.44), Vector3(0.0, lift_y, 0.0), timber)
	else:
		_add_box(root, Vector3(w + 0.40, lift_y, d + 0.36), Vector3(0.0, lift_y * 0.5, 0.0), stone)

	_add_box(root, Vector3(w, 1.94, d), Vector3(0.0, lift_y + 0.97, 0.0), wall)
	_add_chamfered_quoins(root, w, d, lift_y, 2.00, timber, 0.24)
	_add_recessed_entry_porch(root, d * 0.5, lift_y, 1.82, 1.56, 0.62, timber, roof, stone, timber, true)
	_add_pitched_roof(root, w, d, lift_y + 1.94, 1.00, roof, wall, timber, 0.48, 0.46)
	_add_roof_dormer(ctx, Vector3(-w * 0.24, lift_y + 2.12, d * 0.24), 0.72, 0.56, 0.74, wall, roof, timber, Color("#FFCA68"))
	if kind == "thermal_longhouse" or kind == "citadel_house":
		_add_chimney_with_smoke(ctx, Vector3(w * 0.30, lift_y, -d * 0.20), 3.65, stone)

	var res_sh := _wood_mat(roof_col.darkened(0.24))
	_add_mullioned_window(ctx, Vector3(-w * 0.30, lift_y + 0.96, d * 0.5 + 0.02), Vector2(0.64, 0.70), timber, stone, Color("#FFCA68"), 0.0, true, true, res_sh, true, Color("#E8744A"))
	_add_mullioned_window(ctx, Vector3(w * 0.30, lift_y + 0.96, d * 0.5 + 0.02), Vector2(0.64, 0.70), timber, stone, Color("#FFCA68"), 0.0, true, true, res_sh, true, Color("#F2C248"))
	_add_wall_lantern_and_sign(ctx, Vector3(-w * 0.5 - 0.02, lift_y + 1.62, d * 0.34), timber, roof_col.darkened(0.28), Color("#F2C248"), Color("#FFCA68"), -1.0)
	_add_interactive_doorway(ctx, d * 0.5, lift_y, 1.18, 1.42, timber, _wood_mat(Color("#7C4E28")), stone, roof_col, Color("#FFD478"), false)


static func _build_cottage_or_house(ctx: Dictionary, kind: String) -> void:
	var root := ctx["root"] as Node3D
	var fw: float = float(ctx["fw"])
	var fd: float = float(ctx["fd"])
	var w := fw * 0.88
	var d := fd * 0.84

	var b_ref := ctx.get("building", null) as OverworldBuilding
	var bid := b_ref.building_id.strip_edges().to_lower() if is_instance_valid(b_ref) else ""

	var roof_col := Color("#A84232")
	var wall_col := Color("#E4D8BE")
	var win_glow := Color("#FFCA68")
	var flower_a := Color("#E87052")
	var flower_b := Color("#F2C248")
	var wing_side: float = 1.0
	var dormer_side: float = -1.0
	var chimney_side: float = 1.0
	if kind == "rival_house" or bid == "basalt_rival_house":
		roof_col = Color("#345C88")
		wall_col = Color("#D8DCE2")
		win_glow = Color("#C8E4FF")
		flower_a = Color("#5898E8")
		flower_b = Color("#E8A438")
		wing_side = -1.0
		dormer_side = 1.0
	elif bid == "basalt_cottage_nw":
		# Mira's Botanical Cottage — forest emerald roof, sunlit cream plaster, floral boxes
		roof_col = Color("#2F6E4A")
		wall_col = Color("#E6E2CC")
		flower_a = Color("#F07898")
		flower_b = Color("#72D86E")
		wing_side = -1.0
		dormer_side = 1.0
	elif bid == "basalt_cottage_ne":
		# Elder Marlo's Relic Study — ochre amber roof, weathered sandstone walls
		roof_col = Color("#B07234")
		wall_col = Color("#D8CEB6")
		flower_a = Color("#F4B840")
		flower_b = Color("#C86E34")
		wing_side = 1.0
		dormer_side = -1.0
	elif bid == "basalt_cottage_cove":
		# Captain Corvus's Cove-View Cottage — coastal sea-teal roof, driftwood-ivory plaster
		roof_col = Color("#2B6A76")
		wall_col = Color("#D6E0E2")
		win_glow = Color("#FFE294")
		flower_a = Color("#56B8D4")
		flower_b = Color("#F0E6C8")
		wing_side = -1.0
		dormer_side = 1.0
		chimney_side = -1.0
	elif bid == "basalt_cottage_east":
		# Cartographer Lyra's Chartroom — twilight indigo roof, pale alabaster plaster
		roof_col = Color("#3E4A82")
		wall_col = Color("#DFDFE8")
		win_glow = Color("#B8D8FF")
		flower_a = Color("#8E80E8")
		flower_b = Color("#F2C248")
		wing_side = 1.0
		dormer_side = 1.0
	elif bid == "basalt_cottage_green":
		# Baker Bramble's Hearth Bakery — warm brick-cinnamon roof, honey-butter plaster
		roof_col = Color("#B44B2A")
		wall_col = Color("#EADCC0")
		win_glow = Color("#FFB84D")
		flower_a = Color("#E8523A")
		flower_b = Color("#FFD658")
		wing_side = 1.0
		dormer_side = -1.0
	elif kind == "cottage_small":
		roof_col = Color("#8E5434")
		wall_col = Color("#DECDB2")

	var lots = preload("res://scripts/hd2d/window_gallery.gd").LOTS
	if lots.has(bid):
		wing_side = signf(lots[bid][0])
		dormer_side = -wing_side
		chimney_side = wing_side
	var stone := _mat(TEX_CARVED_MASONRY, Color("#5A5650"), Vector3(2.2, 1.4, 1.0), 0.90)
	var wall := _mat(TEX_TIMBER_STUCCO, wall_col.lightened(0.10), Vector3(2.0, 1.15, 1.0), 0.88)
	var use_slate := (roof_col.b > roof_col.r * 1.15)
	var roof := _mat(TEX_SLATE_ROOF if use_slate else TEX_TERRACOTTA, roof_col.lightened(0.24) if use_slate else roof_col.lightened(0.14), Vector3(2.8, 2.0, 1.0), 0.80)
	var timber := _wood_mat(Color("#54361F"))

	_add_box(root, Vector3(w + 0.38, 0.32, d + 0.36), Vector3(0.0, 0.16, 0.0), stone)
	_add_box(root, Vector3(w, 1.96, d), Vector3(0.0, 0.32 + 0.98, 0.0), wall)
	_add_chamfered_quoins(root, w, d, 0.32, 1.98, timber, 0.24)
	_add_side_wing(ctx, wing_side, w, d, 0.32, 1.36, 1.62, d * 0.68, 0.10, wall, roof, timber, stone, win_glow, roof_col.darkened(0.25), flower_b)
	_add_recessed_entry_porch(root, d * 0.5, 0.32, 1.88, 1.62, 0.66, timber, roof, stone, timber, true)
	_add_pitched_roof(root, w, d, 2.28, 1.04, roof, wall, timber, 0.46, 0.46)
	_add_roof_dormer(ctx, Vector3(dormer_side * w * 0.24, 2.48, d * 0.24), 0.74, 0.58, 0.76, wall, roof, timber, win_glow)
	_add_chimney_with_smoke(ctx, Vector3(chimney_side * w * 0.30, 0.32, -d * 0.22), 3.68, stone)

	var cot_sh := _wood_mat(roof_col.darkened(0.22))
	_add_mullioned_window(ctx, Vector3(-w * 0.30, 1.32, d * 0.5 + 0.02), Vector2(0.64, 0.70), timber, stone, win_glow, 0.0, true, true, cot_sh, true, flower_a)
	_add_mullioned_window(ctx, Vector3(w * 0.30, 1.32, d * 0.5 + 0.02), Vector2(0.64, 0.70), timber, stone, win_glow, 0.0, true, true, cot_sh, true, flower_b)
	_add_mullioned_window(ctx, Vector3(-w * 0.5 - 0.02, 1.32, 0.0), Vector2(0.70, 0.70), timber, stone, win_glow, -90.0)
	_add_mullioned_window(ctx, Vector3(w * 0.5 + 0.02, 1.32, 0.0), Vector2(0.70, 0.70), timber, stone, win_glow, 90.0)
	_add_wall_lantern_and_sign(ctx, Vector3(-wing_side * (w * 0.5 + 0.02), 1.98, d * 0.36), timber, roof_col.darkened(0.32), flower_b, win_glow, -wing_side)

	_add_interactive_doorway(ctx, d * 0.5, 0.32, 1.20, 1.44, timber, _wood_mat(Color("#7C4E28")), stone, roof_col, win_glow, false)


# ==============================================================================
# 15. Metropolis Skyscrapers & Obsidian Syndicate Headquarters Mega-Tower
# ==============================================================================

static func _add_skyscraper_window_band(
	ctx: Dictionary,
	w: float,
	d: float,
	y_center: float,
	cols: int,
	win_h: float,
	frame_mat: Material,
	win_col: Color,
	include_sides: bool = true,
	shared_glass_mat: StandardMaterial3D = null,
	distant_ribbon: bool = false
) -> void:
	## Crisp nearest-neighbor multi-pane skyscraper window ribbon wrapping front (+Z) and sides (-X/+X).
	var root := ctx["root"] as Node3D
	var glass_mat: StandardMaterial3D = shared_glass_mat
	if glass_mat == null:
		glass_mat = _window_glass(win_col, true)
		_register_flicker_window(ctx, glass_mat, null, 0.24, 1.22)

	var usable_w := w * 0.80
	if distant_ribbon:
		# Batched Art-Deco continuous window ribbon for distant skyline towers (2 draw calls per floor vs 28!)
		_add_box(root, Vector3(usable_w + 0.16, win_h + 0.12, 0.10), Vector3(0.0, y_center, d * 0.5 + 0.02), frame_mat, false)
		_add_box(root, Vector3(usable_w, win_h, 0.12), Vector3(0.0, y_center, d * 0.5 + 0.03), glass_mat, false)
		return

	var slot_w := usable_w / maxf(1.0, float(cols))
	var pane_w := maxf(0.32, slot_w * 0.64)
	for ci in range(cols):
		var wx := -usable_w * 0.5 + (float(ci) + 0.5) * slot_w
		_add_box(root, Vector3(pane_w + 0.10, win_h + 0.10, 0.10), Vector3(wx, y_center, d * 0.5 + 0.02), frame_mat, false)
		_add_box(root, Vector3(pane_w, win_h, 0.12), Vector3(wx, y_center, d * 0.5 + 0.03), glass_mat, false)

	if include_sides:
		var side_cols := clampi(int(round(d * 0.65)), 2, 3)
		var usable_d := d * 0.72
		var s_slot := usable_d / float(side_cols)
		var s_pane := maxf(0.34, s_slot * 0.62)
		for sx: float in [-1.0, 1.0]:
			for si in range(side_cols):
				var wz := -usable_d * 0.5 + (float(si) + 0.5) * s_slot
				_add_box(root, Vector3(0.10, win_h + 0.10, s_pane + 0.10), Vector3(sx * (w * 0.5 + 0.02), y_center, wz), frame_mat, false)
				_add_box(root, Vector3(0.12, win_h, s_pane), Vector3(sx * (w * 0.5 + 0.03), y_center, wz), glass_mat, false)


static func _build_city_skyscraper(ctx: Dictionary, kind: String) -> void:
	## Iconic Pokémon Metropolis Multi-Story HD-2D Skyscraper (Castelia / Saffron / Veilstone feel
	## translated cleanly into Amber Epoch's warm sandstone, storm-slate & bronze pixel-art palette).
	var root := ctx["root"] as Node3D
	var fw: float = float(ctx["fw"])
	var fd: float = float(ctx["fd"])
	var w := clampf(fw * 0.94, 4.4, 6.2)
	var d := clampf(fd * 0.88, 3.0, 4.4)

	var base_col := Color("#4A4C58")
	var wall_col := Color("#D8CEB8")
	var upper_col := Color("#C9BEA6")
	var trim_col := Color("#B28442")
	var win_col := Color("#FFE08A")
	var awning_a := Color("#2B6EA0")
	var awning_b := Color("#EAE0C8")
	var floors := 4
	var floor_h := 1.48

	match kind:
		"skyscraper_slate":
			base_col = Color("#363B48")
			wall_col = Color("#586176")
			upper_col = Color("#4B5368")
			trim_col = Color("#C2924C")
			win_col = Color("#FFD674")
			awning_a = Color("#426A8C")
			awning_b = Color("#E8DCC4")
			floors = 4
		"skyscraper_glass":
			base_col = Color("#344454")
			wall_col = Color("#50788A")
			upper_col = Color("#6290A2")
			trim_col = Color("#C89B4E")
			win_col = Color("#A8F2FF")
			awning_a = Color("#2C7B8E")
			awning_b = Color("#F0E6D0")
			floors = 5
			floor_h = 1.42
		"arcade_tower":
			base_col = Color("#38283A")
			wall_col = Color("#5A4260")
			upper_col = Color("#4A3452")
			trim_col = Color("#E4A83A")
			win_col = Color("#FFCA5C")
			awning_a = Color("#C63E34")
			awning_b = Color("#F2B83C")
			floors = 4
		_:
			# skyscraper_amber (warm sunlit limestone & bronze Castelia-style high-rise!)
			base_col = Color("#5C564C")
			wall_col = Color("#DFD2B8")
			upper_col = Color("#D0C1A4")
			trim_col = Color("#B68642")
			win_col = Color("#FFE294")
			awning_a = Color("#2F7B68")
			awning_b = Color("#EFE6D2")
			floors = 5
			floor_h = 1.44

	var base_mat := _mat(TEX_CARVED_MASONRY, base_col, Vector3(2.8, 1.4, 1.0), 0.90)
	var wall_mat := _mat(TEX_CARVED_MASONRY, wall_col, Vector3(3.0, 2.4, 1.0), 0.88)
	var upper_mat := _mat(TEX_TEMPLE_WALL, upper_col, Vector3(2.8, 2.2, 1.0), 0.86)
	var bronze := _mat(TEX_STONE_RUIN, trim_col, Vector3(1.6, 1.2, 1.0), 0.44, 0.42)
	var roof_mat := _mat(TEX_CARVED_MASONRY, base_col.darkened(0.18), Vector3(2.4, 2.4, 1.0), 0.80, 0.14)
	var door_wood := _wood_mat(Color("#4E321D"))
	var beacon_mat := _emissive_mat(win_col, 0.72)

	# 1. Carved Granite Foundation Plinth + Wide Lobby Steps
	_add_box(root, Vector3(w + 0.56, 0.36, d + 0.48), Vector3(0.0, 0.18, 0.0), base_mat)
	_add_box(root, Vector3(2.50, 0.16, 0.56), Vector3(0.0, 0.08, d * 0.5 + 0.38), base_mat, false)

	# 2. Ground Floor Grand Lobby Podium (y = 0.36 .. 2.24)
	var lobby_h := 1.88
	_add_box(root, Vector3(w, lobby_h, d), Vector3(0.0, 0.36 + lobby_h * 0.5, 0.0), base_mat)
	_add_chamfered_quoins(root, w, d, 0.36, lobby_h, bronze, 0.30)
	_add_box(root, Vector3(w + 0.34, 0.22, d + 0.34), Vector3(0.0, 0.36 + lobby_h + 0.10, 0.0), bronze)

	# Recessed Lobby Entrance + Striped City Awning + Flanking Shopfront Display Windows
	_add_recessed_entry_porch(root, d * 0.5, 0.36, 2.20, 1.72, 0.64, bronze, roof_mat, base_mat, bronze, false, awning_a, awning_b)
	_add_mullioned_window(ctx, Vector3(-w * 0.34, 1.32, d * 0.5 + 0.02), Vector2(0.86, 0.96), bronze, base_mat, win_col, 0.0, true)
	_add_mullioned_window(ctx, Vector3(w * 0.34, 1.32, d * 0.5 + 0.02), Vector2(0.86, 0.96), bronze, base_mat, win_col, 0.0, true)
	_add_interactive_doorway(ctx, d * 0.5, 0.36, 1.46, 1.60, bronze, door_wood, base_mat, awning_a, win_col, true)

	# 3. Rising Multi-Story Skyscraper Tower Shaft (Floors 2..N-1)
	var shaft_base_y := 0.36 + lobby_h + 0.20
	var mid_floors := maxi(2, floors - 2)
	var shaft_h := float(mid_floors) * floor_h
	var sw := w * 0.92
	var sd := d * 0.90
	_add_box(root, Vector3(sw, shaft_h, sd), Vector3(0.0, shaft_base_y + shaft_h * 0.5, -0.04), wall_mat)
	# Vertical Art-Deco Corner & Center Pilasters framing the tower height
	for px in [-sw * 0.48, -sw * 0.16, sw * 0.16, sw * 0.48]:
		_add_box(root, Vector3(0.22, shaft_h + 0.12, 0.18), Vector3(px, shaft_base_y + shaft_h * 0.5, sd * 0.5 + 0.01), bronze, true)
	var tower_win_mat := _window_glass(win_col, true)
	_register_flicker_window(ctx, tower_win_mat, null, 0.24, 1.22)
	for fi in range(mid_floors):
		var fy := shaft_base_y + (float(fi) + 0.52) * floor_h
		_add_skyscraper_window_band(ctx, sw, sd, fy, 4, 0.78, bronze, win_col, true, tower_win_mat, false)
		_add_box(root, Vector3(sw + 0.22, 0.14, sd + 0.22), Vector3(0.0, shaft_base_y + float(fi + 1) * floor_h, -0.04), bronze, false)

	# 4. Stepped Art-Deco Penthouse Setback Tier + Crown Parapet + Rooftop Spire / Skylight!
	var pent_base_y := shaft_base_y + shaft_h + 0.06
	var pw := sw * 0.76
	var pd := sd * 0.78
	var ph := floor_h * 1.15
	_add_box(root, Vector3(pw, ph, pd), Vector3(0.0, pent_base_y + ph * 0.5, -0.06), upper_mat)
	_add_chamfered_quoins(root, pw, pd, pent_base_y, ph, bronze, 0.24)
	_add_skyscraper_window_band(ctx, pw, pd, pent_base_y + ph * 0.52, 3, 0.76, bronze, win_col, true)
	var roof_y := pent_base_y + ph
	_add_box(root, Vector3(pw + 0.32, 0.22, pd + 0.32), Vector3(0.0, roof_y + 0.10, -0.06), bronze)
	_add_box(root, Vector3(pw + 0.18, 0.18, pd + 0.18), Vector3(0.0, roof_y + 0.24, -0.06), roof_mat)

	# Rooftop architectural personality: Glass Conservatory Dome or Bronze Comm-Spire + Beacon!
	if kind == "skyscraper_glass" or kind == "arcade_tower":
		_add_dome(root, minf(pw * 0.32, pd * 0.38), 0.78, Vector3(0.0, roof_y + 0.34, -0.06), beacon_mat, false, 12)
		_add_cyl(root, 0.08, 0.14, 1.35, 8, Vector3(0.0, roof_y + 1.45, -0.06), bronze, true)
	else:
		_add_box(root, Vector3(pw * 0.44, 0.52, pd * 0.46), Vector3(0.0, roof_y + 0.56, -0.06), base_mat)
		_add_cyl(root, 0.06, 0.14, 1.65, 8, Vector3(0.0, roof_y + 1.60, -0.06), bronze, true)
		_add_dome(root, 0.16, 1.1, Vector3(0.0, roof_y + 2.42, -0.06), beacon_mat, false, 8)
		# Classic rooftop water tank / condenser unit on side deck
		_add_cyl(root, 0.36, 0.36, 0.62, 10, Vector3(-pw * 0.30, roof_y + 0.64, -0.10), _wood_mat(Color("#6A4728")))
		_add_cyl(root, 0.05, 0.40, 0.26, 10, Vector3(-pw * 0.30, roof_y + 1.06, -0.10), roof_mat)

	# Warm plaza wall lantern flanking street entrance
	_add_wall_lantern_and_sign(ctx, Vector3(-w * 0.5 - 0.02, 2.02, d * 0.38), bronze, awning_a, trim_col, win_col, -1.0)


static func _build_syndicate_hq_tower(ctx: Dictionary) -> void:
	## Iconic Towering Villain Headquarters Mega-Skyscraper (Obsidian Syndicate HQ in Sparkcrag City!)
	## Inspired by Team Galactic Veilstone HQ, Silph Co., and Macro Cosmos Tower, unified with
	## Amber Epoch's carved volcanic basalt, riveted aged-bronze & crimson-amber HD-2D aesthetic!
	var root := ctx["root"] as Node3D
	var fw: float = float(ctx["fw"])
	var fd: float = float(ctx["fd"])
	var w := clampf(fw * 0.96, 6.4, 7.6)
	var d := clampf(fd * 0.90, 3.8, 4.8)

	var obs_dark := _mat(TEX_CLIFF_ROCK, Color("#242630"), Vector3(3.0, 2.4, 1.0), 0.88)
	var obs_mid := _mat(TEX_CARVED_MASONRY, Color("#363A48"), Vector3(3.2, 2.4, 1.0), 0.86)
	var obs_rib := _mat(TEX_TEMPLE_WALL, Color("#4A4F62"), Vector3(2.4, 2.0, 1.0), 0.82, 0.16)
	var bronze := _mat(TEX_STONE_RUIN, Color("#C49042"), Vector3(1.8, 1.2, 1.0), 0.42, 0.48)
	var crimson_mat := _mat(TEX_STONE_RUIN, Color("#A4262E"), Vector3(1.6, 1.2, 1.0), 0.72, 0.14)
	var crimson_glow := _emissive_mat(Color("#FF4A42"), 0.72)
	var amber_glow := _emissive_mat(Color("#FFB63C"), 0.74)

	# 1. Monumental Stepped Obsidian Fortress Plinth & Grand Approach Stairs
	_add_box(root, Vector3(w + 0.86, 0.40, d + 0.72), Vector3(0.0, 0.20, 0.0), obs_dark)
	_add_box(root, Vector3(w + 0.42, 0.26, d + 0.36), Vector3(0.0, 0.53, 0.0), obs_mid)
	_add_box(root, Vector3(3.20, 0.18, 0.72), Vector3(0.0, 0.09, d * 0.5 + 0.56), obs_mid, false)
	_add_box(root, Vector3(2.80, 0.34, 0.44), Vector3(0.0, 0.17, d * 0.5 + 0.36), obs_dark, false)

	# 2. Tier 1 — Grand Corporate Fortress Lobby + Twin Wing Pylons (y = 0.66 .. 3.00)
	var t1_h := 2.34
	_add_box(root, Vector3(w, t1_h, d), Vector3(0.0, 0.66 + t1_h * 0.5, 0.0), obs_mid)
	_add_chamfered_quoins(root, w, d, 0.66, t1_h + 0.08, obs_dark, 0.44)
	# Twin Art-Deco Armored Corner Buttress Pylons framing the grand portico!
	for sx: float in [-1.0, 1.0]:
		_add_box(root, Vector3(0.92, t1_h + 2.85, 0.92), Vector3(sx * (w * 0.46), 0.66 + (t1_h + 2.85) * 0.5, d * 0.44), obs_dark)
		_add_box(root, Vector3(0.98, 0.18, 0.98), Vector3(sx * (w * 0.46), 0.66 + t1_h + 2.92, d * 0.44), bronze)
		_add_box(root, Vector3(0.14, t1_h + 2.20, 0.14), Vector3(sx * (w * 0.46), 0.66 + (t1_h + 2.20) * 0.5, d * 0.44 + 0.46), crimson_glow, false)
	# Dramatic crimson cornice band + portico canopy over sliding glass doors
	_add_box(root, Vector3(w + 0.44, 0.24, d + 0.44), Vector3(0.0, 3.06, 0.0), bronze)
	_add_box(root, Vector3(w + 0.36, 0.14, d + 0.36), Vector3(0.0, 3.24, 0.0), crimson_mat)
	_add_recessed_entry_porch(root, d * 0.5, 0.66, 2.74, 2.16, 0.86, obs_dark, obs_rib, obs_dark, bronze, true)

	# Lobby glowing glass windows + Swaying Crimson-Gold Obsidian Syndicate Banners!
	_add_mullioned_window(ctx, Vector3(-w * 0.30, 1.88, d * 0.5 + 0.02), Vector2(0.84, 1.04), bronze, obs_dark, Color("#FFC256"), 0.0, true)
	_add_mullioned_window(ctx, Vector3(w * 0.30, 1.88, d * 0.5 + 0.02), Vector2(0.84, 1.04), bronze, obs_dark, Color("#FFC256"), 0.0, true)
	_add_swaying_banner(ctx, Vector3(-1.62, 2.86, d * 0.5 + 0.48), Vector2(0.56, 1.62), Color("#981D26"), Color("#F4B23E"))
	_add_swaying_banner(ctx, Vector3(1.62, 2.86, d * 0.5 + 0.48), Vector2(0.56, 1.62), Color("#981D26"), Color("#F4B23E"))
	_add_interactive_doorway(ctx, d * 0.5, 0.66, 1.78, 1.84, bronze, obs_dark, obs_dark, Color("#981D26"), Color("#FFB848"), true)

	# 3. Tier 2 — Towering 3-Story Obsidian Skyscraper Main Shaft (y = 3.30 .. 7.42)
	var w2 := w * 0.82
	var d2 := d * 0.82
	var h2 := 4.12
	_add_box(root, Vector3(w2, h2, d2), Vector3(0.0, 3.30 + h2 * 0.5, -0.06), obs_mid)
	for px in [-w2 * 0.46, -w2 * 0.16, w2 * 0.16, w2 * 0.46]:
		_add_box(root, Vector3(0.24, h2 + 0.14, 0.22), Vector3(px, 3.30 + h2 * 0.5, d2 * 0.5 - 0.02), bronze)
	# 3 floors of glowing Syndicate HQ command windows (golden-amber with central crimson conduit rib!)
	_add_skyscraper_window_band(ctx, w2, d2, 4.12, 4, 0.78, bronze, Color("#FFCA62"), true)
	_add_skyscraper_window_band(ctx, w2, d2, 5.42, 4, 0.78, bronze, Color("#FFCA62"), true)
	_add_skyscraper_window_band(ctx, w2, d2, 6.72, 4, 0.78, bronze, Color("#FF7A5A"), true)
	_add_box(root, Vector3(w2 + 0.36, 0.22, d2 + 0.36), Vector3(0.0, 7.48, -0.06), bronze)
	_add_box(root, Vector3(w2 + 0.26, 0.12, d2 + 0.26), Vector3(0.0, 7.64, -0.06), crimson_mat)

	# Prominent Sculpted Obsidian Syndicate Facade Medallion Crest above Lobby Portico!
	_add_cyl(root, 0.62, 0.62, 0.18, 8, Vector3(0.0, 3.68, d2 * 0.5 + 0.12), bronze, true, Vector3(90.0, 0.0, 0.0))
	_add_cyl(root, 0.44, 0.44, 0.22, 8, Vector3(0.0, 3.68, d2 * 0.5 + 0.14), obs_dark, false, Vector3(90.0, 0.0, 0.0))
	_add_box(root, Vector3(0.42, 0.42, 0.26), Vector3(0.0, 3.68, d2 * 0.5 + 0.16), crimson_glow, false, Vector3(0.0, 0.0, 45.0))
	_add_box(root, Vector3(0.22, 0.22, 0.28), Vector3(0.0, 3.68, d2 * 0.5 + 0.17), amber_glow, false, Vector3(0.0, 0.0, 45.0))

	# 4. Tier 3 — Executive Director Suite Penthouse & Twin Communication Spires (y = 7.70 .. 9.62)
	var w3 := w * 0.54
	var d3 := d * 0.58
	var h3 := 1.92
	_add_box(root, Vector3(w3, h3, d3), Vector3(0.0, 7.70 + h3 * 0.5, -0.06), obs_dark)
	_add_chamfered_quoins(root, w3, d3, 7.70, h3, bronze, 0.24)
	_add_skyscraper_window_band(ctx, w3, d3, 8.68, 3, 0.88, bronze, Color("#FF6A4E"), true)
	_add_box(root, Vector3(w3 + 0.34, 0.22, d3 + 0.34), Vector3(0.0, 9.68, -0.06), bronze)

	# 5. Crown Tier — Stepped Obsidian Pyramid + Rotating Faceted Rift-Core Crystal Emblem!
	_add_cyl(root, 0.20, w3 * 0.56, 1.12, 4, Vector3(0.0, 10.30, -0.06), obs_rib, true, Vector3(0.0, 45.0, 0.0))
	var rift_crown := Node3D.new()
	rift_crown.name = "SyndicateHQRiftCrown"
	rift_crown.position = Vector3(0.0, 11.35, -0.06)
	root.add_child(rift_crown)
	_add_box(rift_crown, Vector3(0.56, 1.18, 0.56), Vector3.ZERO, crimson_glow, false, Vector3(0.0, 45.0, 0.0))
	_add_box(rift_crown, Vector3(0.96, 0.16, 0.16), Vector3.ZERO, amber_glow, false)
	_add_box(rift_crown, Vector3(0.16, 0.16, 0.96), Vector3.ZERO, amber_glow, false)
	var reg := ctx["anim_registry"] as Dictionary
	var rot_list: Array = reg.get("rotating_crystals", []) as Array
	rot_list.append({ "node": rift_crown, "speed": 1.15, "base_y": 11.35, "bob": 0.08, "phase": float(ctx["phase"]) })
	reg["rotating_crystals"] = rot_list
	var hq_beacon := HD2DEnvironment.add_omni_glow(root, Vector3(0.0, 10.9, 0.85), Color("#FF6A44"), 1.05, 9.5)
	_register_flicker_window(ctx, crimson_glow, hq_beacon, 0.72, 1.65)

	# Twin Flanking Rooftop Antenna Spires & Fluttering Syndicate Pennants
	for sx: float in [-1.0, 1.0]:
		_add_cyl(root, 0.05, 0.11, 1.85, 8, Vector3(sx * (w2 * 0.44), 8.50, -0.06), bronze)
		_add_dome(root, 0.14, 1.1, Vector3(sx * (w2 * 0.44), 9.45, -0.06), crimson_glow, false, 8)
		_add_flutter_pennant(ctx, Vector3(sx * (w3 * 0.44), 9.76, d3 * 0.38), 1.18, Color("#981D26"), Color("#F4B23E"))


static func build_skyline_skyscraper(
	style: String,
	world_pos: Vector3,
	width_m: float,
	depth_m: float,
	floors: int,
	anim_registry: Dictionary
) -> Node3D:
	## Decorative non-colliding distant / boulevard-framing HD-2D Skyscraper for Metropolis Skylines
	## (Sparkcrag City & Amberlink Hub — gives genuine Pokémon Castelia / Saffron City vertical scale!).
	var root := Node3D.new()
	root.name = "HD2DSkylineTower_" + style
	root.position = world_pos
	var dusk_ctrl := DuskLightController.new()
	dusk_ctrl.name = "DuskLightController"
	root.add_child(dusk_ctrl)
	var ctx := {
		"root": root,
		"building": null,
		"kind": style,
		"fw": width_m,
		"fd": depth_m,
		"dusk_ctrl": dusk_ctrl,
		"anim_registry": anim_registry,
		"phase": fmod(absf(world_pos.x * 0.41 + world_pos.z * 0.67), TAU),
	}

	var base_col := Color("#3E4352")
	var wall_col := Color("#C8BEA8")
	var trim_col := Color("#AE8244")
	var win_col := Color("#FFE08E")
	match style:
		"slate":
			base_col = Color("#2E3342")
			wall_col = Color("#4E586E")
			trim_col = Color("#BC8C48")
			win_col = Color("#FFD472")
		"glass":
			base_col = Color("#2C3E4E")
			wall_col = Color("#466D7E")
			trim_col = Color("#C49A52")
			win_col = Color("#9CEEFF")
		"syndicate":
			base_col = Color("#22242E")
			wall_col = Color("#343846")
			trim_col = Color("#C28A42")
			win_col = Color("#FF7A56")

	var base_mat := _mat(TEX_CARVED_MASONRY, base_col, Vector3(2.8, 1.8, 1.0), 0.90)
	var wall_mat := _mat(TEX_CARVED_MASONRY, wall_col, Vector3(3.0, 2.8, 1.0), 0.88)
	var bronze := _mat(TEX_STONE_RUIN, trim_col, Vector3(1.6, 1.2, 1.0), 0.44, 0.40)
	var beacon := _emissive_mat(win_col, 0.68)

	var floor_h := 1.44
	var total_h := float(maxi(3, floors)) * floor_h
	_add_box(root, Vector3(width_m + 0.40, 1.40, depth_m + 0.36), Vector3(0.0, 0.70, 0.0), base_mat, false)
	_add_box(root, Vector3(width_m, total_h, depth_m), Vector3(0.0, 1.40 + total_h * 0.5, 0.0), wall_mat, false)
	var sky_win_mat := StandardMaterial3D.new()
	sky_win_mat.albedo_color = win_col
	sky_win_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sky_win_mat.roughness = 0.24
	sky_win_mat.emission_enabled = true
	sky_win_mat.emission = win_col
	sky_win_mat.emission_energy_multiplier = 0.56
	_register_flicker_window(ctx, sky_win_mat, null, 0.24, 1.22)
	var cols := clampi(int(round(width_m * 0.72)), 3, 5)
	for fi in range(maxi(3, floors)):
		var fy := 1.40 + (float(fi) + 0.52) * floor_h
		_add_skyscraper_window_band(ctx, width_m, depth_m, fy, cols, 0.76, bronze, win_col, false, sky_win_mat, true)
		_add_box(root, Vector3(width_m + 0.18, 0.12, depth_m + 0.18), Vector3(0.0, 1.40 + float(fi + 1) * floor_h, 0.0), bronze, false)

	var top_y := 1.40 + total_h
	var cap_w := width_m * 0.72
	var cap_d := depth_m * 0.72
	_add_box(root, Vector3(cap_w, 1.15, cap_d), Vector3(0.0, top_y + 0.575, 0.0), base_mat, false)
	_add_box(root, Vector3(cap_w + 0.22, 0.18, cap_d + 0.22), Vector3(0.0, top_y + 1.22, 0.0), bronze, false)
	_add_cyl(root, 0.06, 0.14, 1.85, 8, Vector3(0.0, top_y + 2.20, 0.0), bronze, false)
	_add_dome(root, 0.16, 1.1, Vector3(0.0, top_y + 3.12, 0.0), beacon, false, 8)
	_bake_static_meshes(root, anim_registry)
	return root


# ==============================================================================
# Live Per-Frame Animation Updater (Doors, Rain/Dusk Window Flicker, Banners, Crystals)
# ==============================================================================

static func update_animations(anim_registry: Dictionary, anim_t: float, delta: float, is_dusk_or_rain: bool) -> void:
	# 1. Interactive Door Slide + Warm Interior Light-Spill Cue
	var doors: Array = anim_registry.get("animated_doors", []) as Array
	for d_v in doors:
		var de: Dictionary = d_v as Dictionary
		var target := float(de.get("open_target", 0.0))
		var cur := float(de.get("open_cur", 0.0))
		cur = move_toward(cur, target, delta * 4.8)
		de["open_cur"] = cur
		var leaf_l := de.get("leaf_l") as Node3D
		var leaf_r := de.get("leaf_r") as Node3D
		var retract_sx := lerpf(1.0, 0.04, cur)
		var leaf_vis := cur < 0.96
		if bool(de.get("is_double", true)):
			if is_instance_valid(leaf_l):
				leaf_l.scale.x = retract_sx
				leaf_l.visible = leaf_vis
			if is_instance_valid(leaf_r):
				leaf_r.scale.x = retract_sx
				leaf_r.visible = leaf_vis
		else:
			if is_instance_valid(leaf_l):
				leaf_l.scale.x = retract_sx
				leaf_l.visible = leaf_vis
		var imat := de.get("interior_mat") as StandardMaterial3D
		if is_instance_valid(imat):
			imat.emission_energy_multiplier = lerpf(0.22, 0.92, cur)
		var sp_mat := de.get("spill_mat") as StandardMaterial3D
		if is_instance_valid(sp_mat):
			var gcol: Color = de.get("glow_col", Color("#FFD072")) as Color
			sp_mat.albedo_color = Color(gcol.r, gcol.g, gcol.b, lerpf(0.06, 0.42, cur))
			sp_mat.emission_energy_multiplier = lerpf(0.25, 1.85, cur)
		var slt := de.get("spill_light") as OmniLight3D
		if is_instance_valid(slt) and cur > 0.02:
			slt.light_energy = maxf(slt.light_energy, lerpf(0.45, 2.10, cur))

	# 2. Warm Emissive Window Soft Flicker (intensified gently in Rain / Dusk!)
	var wins: Array = anim_registry.get("flicker_windows", []) as Array
	for w_v in wins:
		var we: Dictionary = w_v as Dictionary
		var ph := float(we.get("phase", 0.0))
		var flick := 1.0 + (sin(anim_t * 5.2 + ph) * 0.08 + sin(anim_t * 11.7 + ph * 1.9) * 0.04) * (1.45 if is_dusk_or_rain else 0.55)
		var wmat := we.get("mat") as StandardMaterial3D
		if is_instance_valid(wmat):
			var target_e := float(we.get("dusk_e", 2.1)) if is_dusk_or_rain else float(we.get("base_e", 0.85))
			wmat.emission_energy_multiplier = maxf(0.25, target_e * flick)
		var wlt := we.get("light") as OmniLight3D
		if is_instance_valid(wlt) and is_dusk_or_rain:
			wlt.light_energy = maxf(0.25, float(we.get("dusk_e", 1.8)) * 0.58 * flick)

	# 3. Swaying Cloth Banners, Hanging Lanterns & Fluttering Roof Pennants
	var cloths: Array = anim_registry.get("swaying_cloths", []) as Array
	for c_v in cloths:
		var ce: Dictionary = c_v as Dictionary
		var nd := ce.get("node") as Node3D
		if not is_instance_valid(nd):
			continue
		var sw := sin(anim_t * float(ce.get("speed", 2.6)) + float(ce.get("phase", 0.0))) * float(ce.get("amp", 0.12))
		match str(ce.get("axis", "x")):
			"x":
				nd.rotation.x = sw
			"y":
				nd.rotation.y = sw
			_:
				nd.rotation.z = sw

	# 4. Rotating Glowing Crystal Conduits & Beacon Orbs
	var crys: Array = anim_registry.get("rotating_crystals", []) as Array
	for r_v in crys:
		var re: Dictionary = r_v as Dictionary
		var nd := re.get("node") as Node3D
		if not is_instance_valid(nd):
			continue
		var spd := float(re.get("speed", 1.2))
		var ph := float(re.get("phase", 0.0))
		nd.rotation.y = anim_t * spd + ph
		nd.position.y = float(re.get("base_y", nd.position.y)) + sin(anim_t * 2.4 + ph) * float(re.get("bob", 0.06))

	# 5. Animated Pixel Water-Wake Ripples expanding gently around docked vessels!
	var wakes: Array = anim_registry.get("water_wakes", []) as Array
	for wk_v in wakes:
		var we: Dictionary = wk_v as Dictionary
		var wnode := we.get("node") as Node3D
		var wmat := we.get("mat") as StandardMaterial3D
		if not is_instance_valid(wnode):
			continue
		var ph_w := float(we.get("phase", 0.0))
		var cyc := fmod(anim_t * 0.42 + ph_w / TAU, 1.0)
		var sc := lerpf(0.94, 1.12, cyc)
		wnode.scale = Vector3(sc, 1.0, sc)
		if is_instance_valid(wmat):
			var base_a := float(we.get("base_a", 0.65))
			wmat.albedo_color.a = base_a * sin(cyc * PI)


## Continue the side room out to the street. Keep the main door and its approach clear.
static func _wind_wheel(root: Node3D, width: float) -> void:
	var steel := _wood_mat(Color("315061"))
	var copper := _wood_mat(Color("d48748"))
	var sail := _mat(TEX_TIMBER_STUCCO,Color("f8e5bd"))
	var lens := _emissive_mat(Color("89fbed"),1.18)
	var hub := Vector3(-width*.205,4.61,.18)
	_add_cyl(root,.128,.28,2.18,10,hub-Vector3.UP*1.08,steel)
	for side in [-1,1]:
		_add_box(root,Vector3(.095,1.75,.106),hub+Vector3(.31*side,-1.04,0),copper,true,Vector3(0,0,21*side))
	for y in [.47,.68,1.24]:
		_add_cyl(root,.221,.224,.085,10,hub-Vector3.UP*y,copper)
	_add_cyl(root,.24,.24,.78,12,hub+Vector3(0,0,.22),steel,true,Vector3(90,0,0))
	var wheel:=Node3D.new()
	wheel.name="SaltwindTurbine"
	wheel.position=hub+Vector3(0,0,.61)
	root.add_child(wheel)
	for i in 8:
		var spoke:=Node3D.new()
		wheel.add_child(spoke)
		spoke.rotation.z=i*PI*.25
		_add_box(spoke,Vector3(.08,1.17,.09),Vector3(0,.64,0),steel)
		_add_box(spoke,Vector3(.34,.67,.065),Vector3(0,.86,.024),sail,true,Vector3(0,26,0))
		_add_box(spoke,Vector3(.352,.108,.078),Vector3(0,1.103,.024),copper,true,Vector3(0,26,0))
		_add_box(spoke,Vector3(.431,.044,.036),Vector3(.196,.47,0),copper,true,Vector3(0,0,-22.5))
	_add_cyl(wheel,.26,.31,.234,16,Vector3(0,0,.054),copper,true,Vector3(90,0,0))
	_add_cyl(wheel,.185,.211,.102,16,Vector3(0,0,.2),steel,true,Vector3(90,0,0))
	_add_cyl(wheel,.096,.125,.066,12,Vector3(0,0,.264),lens,false,Vector3(90,0,0))
	wheel.create_tween().set_loops().tween_property(wheel,"rotation:z",-TAU,8.8).as_relative()


static func add_gallery_front(root: Node3D, b: OverworldBuilding, fw: float, fd: float) -> void:
	const Trade = preload("res://scripts/hd2d/town_craft.gd")
	if Trade.PLACES.has(b.building_id) and not root.has_meta("district_front"):
		var porch := Trade.new()
		root.add_child(porch)
		porch.frontage(b.building_id, fw, fd, b.building_preset == "med_bay")
		root.set_meta("district_front", true)
	const Gallery = preload("res://scripts/hd2d/window_gallery.gd")
	if b.building_id=="sparkcrag_wind_wheel_generator":
		_wind_wheel(root,fw)
	if HALL_FRONTAGES.has(b.building_id):
		_hall_front(root,b.building_id)
		return
	if not Gallery.LOTS.has(b.building_id):
		return
	var plan: Array = Gallery.LOTS[b.building_id]
	var side := signf(plan[0])
	var style: String = plan[3]
	var w := minf(0.34*fw,0.49+absf(plan[0])*0.013)
	var depth := 0.72 + float(plan[1])*0.01
	var h := 1.92 + float(plan[2])*0.025
	var col := Color(Gallery.TINT[style])
	var stone := _mat(TEX_CARVED_MASONRY, Color("#908479"), Vector3(1.4,1.4,1.0))
	var roof := _mat(TEX_SLATE_ROOF, col.lightened(0.1))
	var trim := _wood_mat(Color("#56352a"))
	var frame := _wood_mat(col.darkened(0.30))
	var brass := _mat(TEX_STONE_RUIN, Color("#da9f54"), Vector3.ONE,0.42,0.34)
	var glass := _mat("res://assets/props/window_golden_pane.png",Color("#fbca86"),Vector3.ONE,0.56,0,false)
	if style == "relay":
		glass = _emissive_mat(Color("#62dfef"),0.68)
		trim = _mat(TEX_STONE_RUIN,Color("#253550"))
	var x := side * (0.43 * fw - 0.16)
	var z := fd * 0.42 - 0.19
	var front := z + depth*0.5
	root.set_meta("gallery_front", [x,w,h,depth,style])
	_add_box(root,Vector3(w,0.62,depth),Vector3(x,0.31,z),stone)
	_add_box(root,Vector3(w,h-0.62,depth),Vector3(x,(h+0.62)*0.5,z),frame)
	for y in [0.25,0.65,h-0.22,h]:
		_add_box(root,Vector3(w+0.15,0.1,depth+0.12),Vector3(x,y,z),trim)
		_add_box(root,Vector3(w+0.17,0.035,depth+0.14),Vector3(x,y+0.056,z),brass)
	var cols := 3 if w>1.44 else 2
	for i in cols:
		var mid := x + ((float(i)+0.5)/cols-0.5)*w
		_add_box(root,Vector3(w/cols-0.095,h-1.09,0.046),Vector3(mid,h*0.5+0.24,front+0.018),glass,false)
	for i in [-1,1]:
		_add_box(root,Vector3(0.13,h,0.18),Vector3(x+i*(w*0.5-0.05),h*0.5,front),trim)
	_add_box(root,Vector3(w,0.074,0.08),Vector3(x,h-0.67,front+0.059),trim)
	if style in ["beacon","crown"]:
		for i in cols:
			var cx := x+((i+0.5)/cols-0.5)*w
			_add_box(root,Vector3(0.20,0.20,0.078),Vector3(cx,1.24,front+0.06),frame,false,Vector3(0,0,45))
	elif style in ["kiln","relay"]:
		for i in 3:
			_add_box(root,Vector3(w,0.14,0.11),Vector3(x,0.87+i*0.21,front+0.06),frame)
	elif style=="sail":
		for i: int in [-1,1]:
			_add_box(root,Vector3(w*0.55,0.075,0.12),Vector3(x+i*w*0.22,1.03,front+0.07),trim,true,Vector3(0,0,-i*30))
	_add_box(root,Vector3(0.043,h-1.12,depth*0.64),Vector3(x+side*w*0.5,h*0.5+0.25,z+0.12),glass,false)
	var cap := Vector3(x,h,z)
	match style:
		"kiln":
			_add_box(root,Vector3(w+0.24,0.24,depth+0.25),cap+Vector3.UP*0.12,roof)
			for i: int in [-1,1]:
				var stack := cap+Vector3(i*w*0.235,0,0)
				var length := 1.08 + 0.3 * i * side
				_add_cyl(root,0.135,0.27,length,8,stack+Vector3.UP*(length*0.5),stone)
				for dy in [-0.2,0.0]:
					_add_cyl(root,0.206,0.21,0.105,8,stack+Vector3.UP*(length+dy),brass)
				_add_cyl(root,0.12,0.12,0.035,8,stack+Vector3.UP*(length+0.05),trim)
		"crown", "beacon":
			var r := w*0.52
			if style == "beacon":
				_add_cyl(root,r,r*0.96,0.18,8,cap+Vector3.UP*0.1,brass)
				_add_cyl(root,r*0.70,r*0.72,0.8,8,cap+Vector3.UP*0.52,_emissive_mat(Color("#ffb947"),0.76))
				for i in 8:
					_add_box(root,Vector3(0.07,0.82,0.07),cap+Vector3.UP*0.54+Vector3.RIGHT.rotated(Vector3.UP,i*PI/4)*r*0.72,trim)
				cap.y += 0.95
			var spire := 1.68 if style=="crown" else 0.72
			_add_cyl(root,0.07,r+0.24,spire,8,cap+Vector3.UP*spire*0.5,roof)
			_add_cyl(root,r+0.25,r+0.26,0.074,8,cap,brass)
			_add_cyl(root,0.016,0.085,0.41,8,cap+Vector3.UP*(spire+0.17),brass)
		"relay":
			_add_box(root,Vector3(w+0.18,0.21,depth+0.15),cap+Vector3.UP*0.12,trim)
			for i in 4:
				var fin := cap+Vector3((i-1.5)*0.24*w,0,0.1)
				var rise := 0.57 + 0.23*(i if side>0 else 3-i)
				_add_box(root,Vector3(0.16,rise,0.5),fin+Vector3.UP*rise*0.5,frame)
				_add_box(root,Vector3(0.09,rise*0.72,0.05),fin+Vector3(0,rise*0.62,0.26),glass,false)
				_add_box(root,Vector3(0.22,0.08,0.56),fin+Vector3.UP*rise,brass)
		"garden", "sail":
			var pitch := 0.53 if style == "garden" else 0.28
			for i: int in [-1,1]:
				var seg := cap+Vector3(i*(w*0.25+0.07),tan(pitch)*(w*0.25+0.07),0)
				_add_box(root,Vector3((w*0.5+0.28)/cos(pitch),0.15,depth+0.37),seg,roof,true,Vector3(0,0,-i*rad_to_deg(pitch)))
				_add_box(root,Vector3((w*0.5+0.28)/cos(pitch),0.07,0.08),seg+Vector3(0,0,depth*0.5+0.2),brass,true,Vector3(0,0,-i*rad_to_deg(pitch)))
			if style == "garden":
				_add_box(root,Vector3(w*0.96,0.18,0.33),Vector3(x,0.78,front+0.16),trim)
				for i in 9:
					var bloom := Vector3(x+(i-4)*w*0.094,0.93+0.065*sin(i*2.2),front+0.21)
					_add_cyl(root,0.12,0.085,0.2,6,bloom,roof)
					if i%2==0:
						_add_cyl(root,0.083,0.07,0.13,6,bloom+Vector3.UP*0.115,brass)
			else:
				_add_cyl(root,0.036,0.06,1.35,8,cap+Vector3.UP*0.68,trim)
				var cloth := PlaneMesh.new()
				cloth.orientation=PlaneMesh.FACE_Z
				cloth.size=Vector2(.77,.43)
				cloth.center_offset=Vector3(.39,0,0)
				cloth.subdivide_width=14
				var flag := MeshInstance3D.new()
				var fabric := ShaderMaterial.new()
				fabric.shader=preload("res://shaders/saltwind_pennant.gdshader")
				fabric.set_shader_parameter("dye",col)
				fabric.set_shader_parameter("wind_phase",fmod(float(b.position.x+b.position.y)*.021,TAU))
				flag.mesh=cloth
				flag.material_override=fabric
				flag.position=cap+Vector3.UP*1.08
				flag.rotation.y=PI if side<0 else 0.
				root.add_child(flag)


const HALL_FRONTAGES = preload("res://scripts/hd2d/frontier_plan.gd").HALL_FRONTAGES

static func _hall_front(root: Node3D, id: String) -> void:
	var plan: Array = HALL_FRONTAGES[id]
	var tone := Color(plan[0])
	var kind: String = plan[2]
	var rail := _wood_mat(Color("#523631"))
	var cap := _mat(TEX_SLATE_ROOF,tone)
	var gold := _mat(TEX_STONE_RUIN,Color("#ffcf70"),Vector3.ONE,0.39,0.38)
	var lamp := _emissive_mat(tone.lightened(0.35),0.82)
	for side: float in [-1.0,1.0]:
		var base := Vector3(side*1.35,0,1.89)
		_add_cyl(root,0.2,0.25,0.53,8,base+Vector3.UP*0.27,rail)
		_add_cyl(root,0.135,0.17,1.82,8,base+Vector3.UP*1.37,cap)
		for y in [0.56,1.72,2.16]:
			_add_cyl(root,0.206,0.206,0.088,8,base+Vector3.UP*y,gold)
		var ledge := base+Vector3.UP*2.3
		if kind in ["relay","spire","keep"]:
			var peak := 1.23 if kind == "spire" else 0.84
			_add_cyl(root,0.06,0.34,peak,6,ledge+Vector3.UP*peak*0.5,cap if kind=="keep" else lamp)
			if kind=="relay":
				for y in [0.24,0.48,0.72]:
					_add_cyl(root,0.31,0.31,0.086,10,ledge+Vector3.UP*y,gold)
			elif kind=="spire":
				_add_cyl(root,0.02,0.17,0.84,5,ledge+Vector3.RIGHT*side*0.33+Vector3.UP*0.35,lamp)
		elif kind in ["arbor","nest","court"]:
			HD2DFurnitureKit.make_hd2d_prop_sprite(root,"potted_cycad_fern.png" if kind!="arbor" else "potted_monstera_celadon.png",base+Vector3(side*0.38,0.12,0.23),1.02,1.41)
		else:
			_add_cyl(root,0.18,0.14,0.46,8,base+Vector3(0,1.42,0.19),lamp)
	_add_box(root,Vector3(3.3,0.21,0.68),Vector3(0,2.22,1.78),rail)
	var center := Vector3(0,2.36,1.97)
	for i in 13:
		var x := (i-6)*0.258
		var u := absf(x/1.55)
		var height := 0.22
		match kind:
			"wave":height += sin(x*3.6)*0.18
			"bell","nest":height += 0.52*sqrt(maxf(0,1-u*u))
			"arbor","spire":height += (1.0-u)*0.80
			"keep":height += 0.19 if i%2==0 else 0.0
			"court":height += 0.15 if u<0.65 else 0.0
			"relay":height += (i%3)*0.10
		var foot := center+Vector3.RIGHT*x
		_add_box(root,Vector3(0.263,height+0.06,0.8),foot+Vector3.UP*height*0.5,cap)
		_add_box(root,Vector3(0.269,0.053,0.89),foot+Vector3.UP*height,gold)
	_add_cyl(root,0.48,0.48,0.12,24,center+Vector3(0,0.10,0.45),gold,true,Vector3(90,0,0))
	_add_cyl(root,0.41,0.41,0.13,24,center+Vector3(0,0.10,0.48),rail,true,Vector3(90,0,0))
	HD2DFurnitureKit.make_hd2d_wall_prop(root,plan[1]+".png",center+Vector3(0,0.1,0.58),0.61,0.0,"GuildSeal")

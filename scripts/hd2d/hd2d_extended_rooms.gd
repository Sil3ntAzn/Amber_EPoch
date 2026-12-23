class_name HD2DExtendedRooms
extends RefCounted

## Handcrafted 2.5D HD-2D Interior & Sanctuary Room Builders matching Professor Von Valencius's Lab
## and the Overworld HD-2D visual standard (warm oak floors, cream sandstone plaster + oak wainscoting,
## carved masonry inlays, sunlit windows with volumetric god rays, framed pixel-art posters, woven rugs,
## glowing braziers, potted Triassic ferns, and 1:1 collider-aligned furniture).
##
## Dispatched cleanly from HD2DInteriorStage.setup_room() for all extended interior kinds:
##  - HubInteriorBase (4): sparkcrag_guildhall, bogstilt_apricorn_workshop,
##                         apex_battle_colosseum, hall_of_epochs
##  - BuildingInterior / Custom (9): paleo_lab, fossil_nursery, amber_arcade,
##                         amber_preserve_lobby, amber_preserve_dome,
##                         epoch_citadel_hub, epoch_council_chamber,
##                         apex_observatory, hidden_grotto

const PX_TO_M: float = 1.0 / 32.0

const EXTENDED_ROOM_KINDS: Array[String] = [
	"sparkcrag_guildhall",
	"bogstilt_apricorn_workshop",
	"apex_battle_colosseum",
	"hall_of_epochs",
	"paleo_lab",
	"fossil_nursery",
	"amber_arcade",
	"amber_preserve_lobby",
	"amber_preserve_dome",
	"epoch_citadel_hub",
	"epoch_council_chamber",
	"apex_observatory",
	"hidden_grotto",
	"obsidian_syndicate_hq",
]


static func is_extended_room(kind: String) -> bool:
	return EXTENDED_ROOM_KINDS.has(kind.strip_edges().to_lower())


static func get_camera_spec(kind: String) -> Dictionary:
	match kind.strip_edges().to_lower():
		"bogstilt_apricorn_workshop":
			return { "base_y": 5.35, "base_z": 7.75, "look_y": 0.62, "clamp_x": 1.35, "fov": 35.0, "focus_d": 9.8 }
		"hidden_grotto":
			return { "base_y": 5.20, "base_z": 7.50, "look_y": 0.56, "clamp_x": 1.25, "fov": 35.0, "focus_d": 9.6 }
		"fossil_nursery", "paleo_lab":
			return { "base_y": 5.65, "base_z": 8.65, "look_y": 0.72, "clamp_x": 1.65, "fov": 36.0, "focus_d": 10.6 }
		"amber_preserve_lobby", "epoch_council_chamber":
			return { "base_y": 6.10, "base_z": 9.40, "look_y": 0.78, "clamp_x": 1.95, "fov": 37.0, "focus_d": 11.4 }
		"sparkcrag_guildhall", "amber_arcade", "hall_of_epochs":
			return { "base_y": 6.25, "base_z": 9.65, "look_y": 0.80, "clamp_x": 2.15, "fov": 37.0, "focus_d": 11.8 }
		"epoch_citadel_hub", "apex_observatory":
			return { "base_y": 6.55, "base_z": 10.20, "look_y": 0.88, "clamp_x": 2.25, "fov": 38.0, "focus_d": 12.2 }
		"apex_battle_colosseum":
			return { "base_y": 6.65, "base_z": 10.45, "look_y": 0.84, "clamp_x": 2.45, "fov": 38.0, "focus_d": 12.4 }
		"obsidian_syndicate_hq":
			return { "base_y": 6.85, "base_z": 10.75, "look_y": 0.86, "clamp_x": 2.85, "fov": 38.0, "focus_d": 12.8 }
		"amber_preserve_dome":
			return { "base_y": 7.10, "base_z": 10.80, "look_y": 0.65, "clamp_x": 4.20, "fov": 39.0, "focus_d": 13.0 }
		_:
			return { "base_y": 5.85, "base_z": 8.95, "look_y": 0.70, "clamp_x": 1.80, "fov": 36.0, "focus_d": 10.8 }


static func build_room(stage: Node3D, kind: String, extra_refs: Dictionary) -> Array[Dictionary]:
	## Builds the full HD-2D room diorama into `stage` and returns animated node specs
	## synced in HD2DInteriorStage._process(delta).
	var anims: Array[Dictionary] = []
	match kind.strip_edges().to_lower():
		"sparkcrag_guildhall":
			_build_sparkcrag_guildhall(stage, anims)
		"bogstilt_apricorn_workshop":
			_build_bogstilt_apricorn_workshop(stage, anims)
		"apex_battle_colosseum":
			_build_apex_battle_colosseum(stage, anims)
		"hall_of_epochs":
			_build_hall_of_epochs(stage, anims)
		"paleo_lab":
			_build_paleo_lab(stage, anims)
		"fossil_nursery":
			_build_fossil_nursery(stage, anims, extra_refs)
		"amber_arcade":
			_build_amber_arcade(stage, anims)
		"amber_preserve_lobby":
			_build_amber_preserve_lobby(stage, anims)
		"amber_preserve_dome":
			_build_amber_preserve_dome(stage, anims, extra_refs)
		"epoch_citadel_hub":
			_build_epoch_citadel_hub(stage, anims, extra_refs)
		"epoch_council_chamber":
			_build_epoch_council_chamber(stage, anims, extra_refs)
		"apex_observatory":
			_build_apex_observatory(stage, anims, extra_refs)
		"hidden_grotto":
			_build_hidden_grotto(stage, anims, extra_refs)
		"obsidian_syndicate_hq":
			_build_obsidian_syndicate_hq(stage, anims)
	return anims


# ==============================================================================
# SHARED PROFESSOR'S-LAB-GRADE HD-2D ARCHITECTURAL HELPERS
# ==============================================================================

static func _m(p2: Vector2, y: float = 0.0) -> Vector3:
	return Vector3(p2.x * PX_TO_M, y, p2.y * PX_TO_M)


static func _palette() -> Dictionary:
	var brass := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.80, 0.63, 0.30), Vector3(2.0, 2.0, 1.0), 0.46, true, Color.BLACK, 0.0, false)
	brass.metallic = 0.35
	return {
		"oak_floor": HD2DEnvironment.make_pixel_mat("res://assets/interiors/house_soft_oak_floor.png", Color(0.95, 0.90, 0.84), Vector3(5.6, 3.8, 1.0), 0.88, true),
		"dojo_floor": HD2DEnvironment.make_pixel_mat("res://assets/interiors/dojo_soft_wood_floor.png", Color(0.96, 0.91, 0.85), Vector3(5.2, 3.6, 1.0), 0.88, true),
		"slate_tile": HD2DEnvironment.make_pixel_mat("res://assets/interiors/lab_center_stone_tile.png", Color(0.88, 0.85, 0.80), Vector3(3.6, 2.6, 1.0), 0.90, true),
		"masonry": HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.78, 0.72, 0.62), Vector3(3.2, 2.0, 1.0), 0.92, true),
		"dark_masonry": HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.42, 0.38, 0.36), Vector3(3.0, 2.0, 1.0), 0.92, true),
		"sandstone": HD2DEnvironment.make_interior_plaster_mat(Color(0.85, 0.79, 0.68)),
		"wainscot": HD2DEnvironment.make_interior_wood_mat(Color(0.50, 0.34, 0.19), Vector3(4.2, 1.3, 1.0)),
		"walnut": HD2DEnvironment.make_interior_wood_mat(Color(0.32, 0.21, 0.12), Vector3(2.4, 1.8, 1.0)),
		"honey_wood": HD2DEnvironment.make_interior_wood_mat(Color(0.64, 0.45, 0.26), Vector3(2.6, 1.8, 1.0)),
		"brass": brass,
		"obsidian": HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.20, 0.20, 0.24), Vector3(2.0, 2.0, 1.0), 0.62, true),
		"crimson": HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.60, 0.18, 0.19), Vector3(2.4, 2.4, 1.0), 0.92, false, Color.BLACK, 0.0, false),
		"sage": HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.24, 0.44, 0.34), Vector3(2.4, 2.4, 1.0), 0.92, false, Color.BLACK, 0.0, false),
		"teal": HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.18, 0.42, 0.50), Vector3(2.4, 2.4, 1.0), 0.92, false, Color.BLACK, 0.0, false),
		"gold_trim": HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.84, 0.66, 0.28), Vector3(2.0, 1.0, 1.0), 0.62, false, Color.BLACK, 0.0, false),
	}


static func _make_window_mat(tex_path: String, glow_col: Color = Color(0.98, 0.84, 0.54), energy: float = 0.52) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var tex := HD2DEnvironment.load_pixel_tex(tex_path)
	if tex != null:
		mat.albedo_texture = tex
	mat.albedo_color = Color(1.0, 0.97, 0.90)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.emission_enabled = true
	mat.emission = glow_col
	if tex != null:
		mat.emission_texture = tex
	mat.emission_energy_multiplier = energy
	mat.roughness = 0.25
	return mat


static func _build_warm_room_shell(
	stage: Node3D,
	width_m: float,
	depth_m: float,
	wall_h: float,
	pal: Dictionary,
	floor_mat: Material,
	wall_mat: Material,
	include_welcome_mat: bool = true,
	window_xs: Array[float] = [],
	window_tex: String = "res://assets/interiors/lab_sunset_window.png"
) -> void:
	var hw := width_m * 0.5
	var hd := depth_m * 0.5
	# Floor slab
	HD2DEnvironment.add_box(stage, Vector3(width_m + 0.4, 0.26, depth_m + 0.4), Vector3(0.0, -0.13, 0.0), floor_mat)
	# Perimeter walls (North, West, East)
	HD2DEnvironment.add_box(stage, Vector3(width_m + 0.5, wall_h, 0.30), Vector3(0.0, wall_h * 0.5, -hd - 0.10), wall_mat)
	HD2DEnvironment.add_box(stage, Vector3(0.30, wall_h, depth_m + 0.4), Vector3(-hw - 0.12, wall_h * 0.5, 0.0), wall_mat)
	HD2DEnvironment.add_box(stage, Vector3(0.30, wall_h, depth_m + 0.4), Vector3(hw + 0.12, wall_h * 0.5, 0.0), wall_mat)
	# Warm Oak Wainscoting & Crown Molding
	var wainscot: Material = pal["wainscot"] as Material
	var walnut: Material = pal["walnut"] as Material
	var brass: Material = pal["brass"] as Material
	HD2DEnvironment.add_box(stage, Vector3(width_m + 0.2, 0.94, 0.34), Vector3(0.0, 0.47, -hd - 0.06), wainscot)
	HD2DEnvironment.add_box(stage, Vector3(width_m + 0.2, 0.10, 0.38), Vector3(0.0, 0.96, -hd - 0.04), walnut)
	HD2DEnvironment.add_box(stage, Vector3(0.34, 0.94, depth_m + 0.2), Vector3(-hw - 0.08, 0.47, 0.0), wainscot)
	HD2DEnvironment.add_box(stage, Vector3(0.34, 0.94, depth_m + 0.2), Vector3(hw + 0.08, 0.47, 0.0), wainscot)
	HD2DEnvironment.add_box(stage, Vector3(width_m + 0.4, 0.16, 0.36), Vector3(0.0, wall_h - 0.08, -hd - 0.06), walnut)
	# Corner & mid structural timber/stone pilasters
	for px: float in [-hw + 0.14, hw - 0.14]:
		HD2DEnvironment.add_box(stage, Vector3(0.32, wall_h, 0.36), Vector3(px, wall_h * 0.5, -hd + 0.04), walnut)
		HD2DEnvironment.add_box(stage, Vector3(0.36, 0.16, 0.40), Vector3(px, 0.98, -hd + 0.04), brass)
	# Warm ceiling overhead fill
	HD2DEnvironment.add_omni_glow(stage, Vector3(0.0, wall_h - 0.45, 0.2), Color("#FFE2A8"), 0.85, maxf(width_m, depth_m) * 1.1)

	# Sunlit Windows + Volumetric Golden Light Shafts
	if not window_xs.is_empty():
		var wmat := _make_window_mat(window_tex)
		for wx in window_xs:
			HD2DEnvironment.add_box(stage, Vector3(1.56, 1.32, 0.12), Vector3(wx, 2.02, -hd + 0.06), walnut)
			HD2DEnvironment.add_box(stage, Vector3(1.66, 0.10, 0.24), Vector3(wx, 1.36, -hd + 0.12), pal["honey_wood"] as Material)
			HD2DEnvironment.add_quad_screen(stage, Vector2(1.36, 1.12), Vector3(wx, 2.02, -hd + 0.13), wmat)
			HD2DEnvironment.add_omni_glow(stage, Vector3(wx, 1.88, -hd + 0.95), Color("#FFD890"), 0.62, 4.4)
			stage.add_child(HD2DEnvironment.build_volumetric_light_shaft(
				Vector3(wx, 1.95, -hd + 1.05), 1.25, 3.2, Vector3(24.0, -14.0 if wx < 0.0 else 14.0, 14.0), Color("#FFE4A6"), 0.11
			))

	# Woven South Welcome Mat
	if include_welcome_mat:
		var mat_tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/house_1f/welcome_mat.png")
		if mat_tex != null:
			var wm := StandardMaterial3D.new()
			wm.albedo_texture = mat_tex
			wm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			wm.roughness = 0.92
			HD2DEnvironment.add_quad_screen(stage, Vector2(1.56, 0.84), Vector3(0.0, 0.022, hd - 0.36), wm, Vector3(-90.0, 0.0, 0.0))
		else:
			HD2DEnvironment.add_box(stage, Vector3(1.48, 0.022, 0.72), Vector3(0.0, 0.011, hd - 0.34), pal["crimson"] as Material, false)
			HD2DEnvironment.add_box(stage, Vector3(1.56, 0.014, 0.80), Vector3(0.0, 0.007, hd - 0.34), pal["gold_trim"] as Material, false)


static func _build_monumental_hall_shell(
	stage: Node3D,
	width_m: float,
	depth_m: float,
	wall_h: float,
	floor_mat: Material,
	wall_mat: Material,
	trim_mat: Material,
	dado_mat: Material,
	fill_col: Color = Color("#FFDCA0"),
	fill_energy: float = 0.65,
	include_floor: bool = true
) -> void:
	## Monumental Pokémon League / Cathedral architectural shell (dark carved basalt, obsidian marble,
	## bronze cornice & dado trim — zero cottage plaster or domestic oak wainscoting!).
	var hw := width_m * 0.5
	var hd := depth_m * 0.5
	if include_floor:
		HD2DEnvironment.add_box(stage, Vector3(width_m + 0.4, 0.28, depth_m + 0.4), Vector3(0.0, -0.14, 0.0), floor_mat)
	# Perimeter monumental stone walls (North, West, East)
	HD2DEnvironment.add_box(stage, Vector3(width_m + 0.5, wall_h, 0.36), Vector3(0.0, wall_h * 0.5, -hd - 0.12), wall_mat)
	HD2DEnvironment.add_box(stage, Vector3(0.36, wall_h, depth_m + 0.4), Vector3(-hw - 0.14, wall_h * 0.5, 0.0), wall_mat)
	HD2DEnvironment.add_box(stage, Vector3(0.36, wall_h, depth_m + 0.4), Vector3(hw + 0.14, wall_h * 0.5, 0.0), wall_mat)
	# Lower carved basalt dado + bronze belt course + heavy bronze crown cornice
	HD2DEnvironment.add_box(stage, Vector3(width_m + 0.2, 1.02, 0.40), Vector3(0.0, 0.51, -hd - 0.06), dado_mat)
	HD2DEnvironment.add_box(stage, Vector3(width_m + 0.2, 0.12, 0.44), Vector3(0.0, 1.04, -hd - 0.04), trim_mat)
	HD2DEnvironment.add_box(stage, Vector3(width_m + 0.3, 0.18, 0.44), Vector3(0.0, wall_h - 0.10, -hd - 0.04), trim_mat)
	for sx: float in [-hw - 0.08, hw + 0.08]:
		HD2DEnvironment.add_box(stage, Vector3(0.40, 1.02, depth_m + 0.2), Vector3(sx, 0.51, 0.0), dado_mat)
		HD2DEnvironment.add_box(stage, Vector3(0.44, 0.12, depth_m + 0.2), Vector3(sx, 1.04, 0.0), trim_mat)
		HD2DEnvironment.add_box(stage, Vector3(0.44, 0.18, depth_m + 0.2), Vector3(sx, wall_h - 0.10, 0.0), trim_mat)
	# Heavy structural corner stone pilasters capped with bronze rings
	for px: float in [-hw + 0.16, hw - 0.16]:
		HD2DEnvironment.add_box(stage, Vector3(0.40, wall_h, 0.42), Vector3(px, wall_h * 0.5, -hd + 0.06), dado_mat)
		HD2DEnvironment.add_box(stage, Vector3(0.48, 0.18, 0.48), Vector3(px, 1.06, -hd + 0.06), trim_mat)
		HD2DEnvironment.add_box(stage, Vector3(0.48, 0.18, 0.48), Vector3(px, wall_h - 0.12, -hd + 0.06), trim_mat)
	# Soft atmospheric ceiling key fill
	HD2DEnvironment.add_omni_glow(stage, Vector3(0.0, wall_h - 0.40, 0.10), fill_col, fill_energy, maxf(width_m, depth_m) * 1.15)


static func _add_woven_rug(stage: Node3D, pos: Vector3, sz: Vector2, pal: Dictionary, color_key: String = "crimson", tex_path: String = "") -> void:
	if not tex_path.is_empty():
		var tex := HD2DEnvironment.load_pixel_tex(tex_path)
		if tex != null:
			var rm := StandardMaterial3D.new()
			rm.albedo_texture = tex
			rm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			rm.roughness = 0.94
			HD2DEnvironment.add_quad_screen(stage, sz, Vector3(pos.x, pos.y + 0.022, pos.z), rm, Vector3(-90.0, 0.0, 0.0))
			return
	HD2DEnvironment.add_box(stage, Vector3(sz.x + 0.18, 0.016, sz.y + 0.18), Vector3(pos.x, pos.y + 0.008, pos.z), pal["gold_trim"] as Material, false)
	HD2DEnvironment.add_box(stage, Vector3(sz.x, 0.024, sz.y), Vector3(pos.x, pos.y + 0.012, pos.z), pal.get(color_key, pal["crimson"]) as Material, false)


static func _add_framed_art(stage: Node3D, pos: Vector3, sz: Vector2, tex_path: String, pal: Dictionary, rot_y: float = 0.0) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	stage.add_child(root)
	HD2DEnvironment.add_box(root, Vector3(sz.x + 0.14, sz.y + 0.14, 0.08), Vector3.ZERO, pal["walnut"] as Material)
	HD2DEnvironment.add_box(root, Vector3(sz.x + 0.06, sz.y + 0.06, 0.09), Vector3(0.0, 0.0, 0.004), pal["brass"] as Material, false)
	HD2DEnvironment.add_quad_screen(root, sz, Vector3(0.0, 0.0, 0.052), HD2DEnvironment.make_framed_poster_mat(tex_path))


static func _add_oak_counter(stage: Node3D, pos: Vector3, sz: Vector3, pal: Dictionary, accent_col: Color = Color("#FFB84D")) -> void:
	var h := minf(sz.y, 0.68)
	var csz := Vector3(sz.x, h, sz.z)
	HD2DEnvironment.add_box(stage, csz, Vector3(pos.x, pos.y + h * 0.5, pos.z), pal["walnut"] as Material)
	HD2DEnvironment.add_box(stage, Vector3(sz.x + 0.12, 0.09, sz.z + 0.14), Vector3(pos.x, pos.y + h + 0.035, pos.z), pal["honey_wood"] as Material)
	HD2DEnvironment.add_box(stage, Vector3(sz.x - 0.16, h * 0.45, 0.04), Vector3(pos.x, pos.y + h * 0.50, pos.z + sz.z * 0.5 + 0.015), pal["brass"] as Material, false)
	HD2DEnvironment.add_box(stage, Vector3(sz.x - 0.24, 0.045, 0.05), Vector3(pos.x, pos.y + h - 0.04, pos.z + sz.z * 0.5 + 0.02), HD2DEnvironment.make_emissive_mat(accent_col, 0.72), false)
	HD2DEnvironment.add_ground_shadow_decal(stage, Vector3(pos.x, pos.y + 0.012, pos.z), Vector2(sz.x + 0.30, sz.z + 0.30), 0.36)


static func _add_potted_fern(stage: Node3D, pos: Vector3, scale_m: float = 1.0, flower: bool = false) -> void:
	var tex_path := "res://assets/interiors/house_plant_wildflower.png" if flower else "res://assets/interiors/house_plant_triassic_fern.png"
	var tex := HD2DEnvironment.load_pixel_tex(tex_path)
	if tex != null:
		var sp := HD2DEnvironment.make_cutout_sprite(tex, 1.24 * scale_m, pos, false, true, true, 0.48)
		stage.add_child(sp)
		HD2DEnvironment.add_ground_shadow_decal(stage, pos, Vector2(0.76 * scale_m, 0.52 * scale_m), 0.44)
	else:
		stage.add_child(HD2DEnvironment.build_3d_potted_fern(pos, 0.85 * scale_m))


static func _add_sprite_prop(stage: Node3D, tex_path: String, pos: Vector3, height_m: float, billboard: bool = true, flip_h: bool = false, shadow_w: float = 0.72) -> Sprite3D:
	var tex := HD2DEnvironment.load_pixel_tex(tex_path)
	if tex == null:
		return null
	var sp := HD2DEnvironment.make_cutout_sprite(tex, height_m, pos, flip_h, billboard, true, 0.48)
	stage.add_child(sp)
	if shadow_w > 0.05:
		HD2DEnvironment.add_ground_shadow_decal(stage, Vector3(pos.x, 0.014, pos.z), Vector2(shadow_w, shadow_w * 0.65), 0.40)
	return sp


static func _add_bookshelf_unit(stage: Node3D, pos: Vector3, pal: Dictionary, plush_shelf: bool = false) -> void:
	var tex_p := "res://assets/interiors/dino_plushies_shelf.png" if plush_shelf else "res://assets/interiors/house_1f/bookshelf_tall.png"
	HD2DEnvironment.add_box(stage, Vector3(1.18, 1.66, 0.46), Vector3(pos.x, pos.y + 0.83, pos.z), pal["walnut"] as Material)
	HD2DEnvironment.add_box(stage, Vector3(1.26, 0.10, 0.52), Vector3(pos.x, pos.y + 1.68, pos.z), pal["honey_wood"] as Material)
	HD2DEnvironment.add_quad_screen(stage, Vector2(1.06, 1.50), Vector3(pos.x, pos.y + 0.84, pos.z + 0.24), HD2DEnvironment.make_framed_poster_mat(tex_p))
	HD2DEnvironment.add_ground_shadow_decal(stage, pos, Vector2(1.36, 0.64), 0.40)


static func _add_pc_terminal(stage: Node3D, pos: Vector3, pal: Dictionary, anims: Array[Dictionary]) -> void:
	HD2DEnvironment.add_box(stage, Vector3(0.84, 0.82, 0.62), Vector3(pos.x, 0.41, pos.z), pal["walnut"] as Material)
	HD2DEnvironment.add_box(stage, Vector3(0.90, 0.08, 0.68), Vector3(pos.x, 0.84, pos.z), pal["brass"] as Material)
	HD2DEnvironment.add_box(stage, Vector3(0.72, 0.66, 0.42), Vector3(pos.x, 1.22, pos.z - 0.06), pal["obsidian"] as Material)
	var scr_mat := HD2DEnvironment.make_pc_screen_mat()
	HD2DEnvironment.add_quad_screen(stage, Vector2(0.58, 0.46), Vector3(pos.x, 1.24, pos.z + 0.16), scr_mat)
	HD2DEnvironment.add_omni_glow(stage, Vector3(pos.x, 1.35, pos.z + 0.45), Color("#46DCF4"), 0.85, 3.6)
	HD2DEnvironment.add_ground_shadow_decal(stage, pos, Vector2(1.05, 0.82), 0.44)
	anims.append({ "kind": "pulse_emissive", "mat": scr_mat, "base": 0.95, "amp": 0.25, "speed": 2.8, "phase": pos.x })


static func _add_amber_showcase(stage: Node3D, pos: Vector3, pal: Dictionary) -> void:
	HD2DEnvironment.add_box(stage, Vector3(0.92, 0.72, 0.74), Vector3(pos.x, 0.36, pos.z), pal["walnut"] as Material)
	HD2DEnvironment.add_box(stage, Vector3(0.98, 0.08, 0.80), Vector3(pos.x, 0.75, pos.z), pal["brass"] as Material)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.96, 0.76, 0.34, 0.26)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.15
	HD2DEnvironment.add_box(stage, Vector3(0.76, 0.96, 0.58), Vector3(pos.x, 1.26, pos.z), glass, false)
	HD2DEnvironment.add_box(stage, Vector3(0.84, 0.08, 0.64), Vector3(pos.x, 1.76, pos.z), pal["brass"] as Material)
	_add_sprite_prop(stage, "res://assets/interiors/lab_amber_showcase_fossil.png", Vector3(pos.x, 0.80, pos.z), 0.84, true, false, 0.0)
	HD2DEnvironment.add_omni_glow(stage, Vector3(pos.x, 1.32, pos.z + 0.25), Color("#FFC24A"), 0.90, 4.0)


static func _add_stone_hearth(stage: Node3D, pos: Vector3, pal: Dictionary, anims: Array[Dictionary]) -> void:
	HD2DEnvironment.add_box(stage, Vector3(2.40, 2.25, 0.72), Vector3(pos.x, 1.125, pos.z), pal["masonry"] as Material)
	HD2DEnvironment.add_box(stage, Vector3(2.62, 0.18, 0.84), Vector3(pos.x, 1.64, pos.z + 0.06), pal["walnut"] as Material)
	HD2DEnvironment.add_box(stage, Vector3(2.50, 0.08, 0.82), Vector3(pos.x, 1.54, pos.z + 0.06), pal["brass"] as Material)
	HD2DEnvironment.add_box(stage, Vector3(1.36, 1.02, 0.48), Vector3(pos.x, 0.54, pos.z + 0.16), pal["obsidian"] as Material)
	var fl_tex := Pixel3DMaterials.get_pixel_flame_tex(Color("#FF8824"))
	var fl := HD2DEnvironment.make_cutout_sprite(fl_tex, 0.82, Vector3(pos.x, 0.22, pos.z + 0.36), false, true, false, 0.45)
	stage.add_child(fl)
	var l := HD2DEnvironment.add_omni_glow(stage, Vector3(pos.x, 0.96, pos.z + 0.85), Color("#FF9436"), 1.65, 6.2)
	anims.append({ "kind": "flicker_light", "light": l, "base": 1.65, "amp": 0.24, "speed": 6.8, "phase": pos.x })
	anims.append({ "kind": "bob_node", "node": fl, "base_y": 0.22, "amp": 0.03, "speed": 7.4, "phase": 0.4 })


static func _add_cyl(stage: Node3D, top_r: float, bot_r: float, h: float, segs: int, pos: Vector3, mat: Material, cast_sh: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(mi)
	return mi


static func _add_wall_sconce(stage: Node3D, pos: Vector3, rot_y: float, pal: Dictionary, glow_col: Color = Color("#FFC864"), add_light: bool = false) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	stage.add_child(root)
	HD2DEnvironment.add_box(root, Vector3(0.18, 0.34, 0.06), Vector3(0.0, 0.0, 0.03), pal["walnut"] as Material, false)
	HD2DEnvironment.add_box(root, Vector3(0.10, 0.08, 0.16), Vector3(0.0, -0.06, 0.10), pal["brass"] as Material, false)
	_add_cyl(root, 0.09, 0.07, 0.22, 8, Vector3(0.0, 0.08, 0.14), HD2DEnvironment.make_emissive_mat(glow_col, 0.72), false)
	_add_cyl(root, 0.05, 0.11, 0.08, 8, Vector3(0.0, 0.22, 0.14), pal["brass"] as Material, false)
	if add_light:
		HD2DEnvironment.add_omni_glow(root, Vector3(0.0, 0.10, 0.36), glow_col, 0.58, 3.8)


static func _add_brass_desk_lamp(stage: Node3D, pos: Vector3, pal: Dictionary, glow_col: Color = Color("#FFD274")) -> void:
	_add_cyl(stage, 0.11, 0.14, 0.05, 10, pos + Vector3(0.0, 0.025, 0.0), pal["walnut"] as Material, false)
	_add_cyl(stage, 0.028, 0.032, 0.22, 8, pos + Vector3(0.0, 0.15, 0.0), pal["brass"] as Material, false)
	_add_cyl(stage, 0.08, 0.14, 0.14, 10, pos + Vector3(0.0, 0.30, 0.0), HD2DEnvironment.make_emissive_mat(glow_col, 0.70), false)
	_add_cyl(stage, 0.04, 0.10, 0.05, 10, pos + Vector3(0.0, 0.39, 0.0), pal["brass"] as Material, false)


static func _make_arcade_screen_mat(game_idx: int, accent_col: Color) -> StandardMaterial3D:
	## Crisp 32x24 pixel-art retro CRT screen texture per Amber Arcade cabinet (zero blown-out white screens!).
	var img := Image.create(32, 24, false, Image.FORMAT_RGBA8)
	var bg := Color(0.06, 0.08, 0.16, 1.0)
	var scan := Color(0.04, 0.05, 0.11, 1.0)
	for y in range(24):
		for x in range(32):
			img.set_pixel(x, y, bg if (y % 2 == 0) else scan)
	# Outer CRT bezel highlight
	for x in range(32):
		img.set_pixel(x, 0, accent_col.darkened(0.35))
		img.set_pixel(x, 23, accent_col.darkened(0.45))
	for y in range(24):
		img.set_pixel(0, y, accent_col.darkened(0.35))
		img.set_pixel(31, y, accent_col.darkened(0.45))
	match game_idx % 6:
		0: # Amber Slots 777
			for rx in [4, 12, 20]:
				for y in range(6, 18):
					for x in range(rx, rx + 7):
						img.set_pixel(x, y, Color(0.92, 0.90, 0.80) if y > 7 and y < 16 else accent_col)
				for k in range(4):
					img.set_pixel(rx + 2 + k, 9, Color("#E63946"))
					img.set_pixel(rx + 4 - (k / 2), 10 + k, Color("#E63946"))
		1: # Conduit Spinner wheel
			for y in range(4, 20):
				for x in range(8, 24):
					var d := Vector2(x - 16, y - 12).length()
					if d >= 5.0 and d <= 7.4:
						img.set_pixel(x, y, accent_col if (x + y) % 3 != 0 else Color("#FFE066"))
					elif d < 2.4:
						img.set_pixel(x, y, Color("#FFFFFF"))
		2: # Dino Dash runner
			for x in range(2, 30):
				img.set_pixel(x, 19, Color("#C47A3C"))
				img.set_pixel(x, 20, Color("#8A4E22"))
			for y in range(11, 19):
				for x in range(6, 12):
					if not (y < 13 and x < 8):
						img.set_pixel(x, y, accent_col)
			img.set_pixel(10, 12, Color("#FFF4A0"))
			for y in range(13, 19):
				img.set_pixel(22, y, Color("#4EE484"))
				img.set_pixel(23, y, Color("#4EE484"))
		3: # Thermal Wave oscilloscope
			for x in range(3, 29):
				var wy := clampi(int(round(12.0 + sin(float(x) * 0.45) * 5.0)), 3, 20)
				img.set_pixel(x, wy, accent_col)
				img.set_pixel(x, clampi(wy + 1, 3, 20), Color("#FFFFFF"))
		4: # Amber Flip 4x3 card grid
			for gy in range(3):
				for gx in range(4):
					var col_c := accent_col if (gx + gy) % 2 == 0 else Color("#FFD24C")
					for py in range(4):
						for px in range(5):
							img.set_pixel(4 + gx * 6 + px, 4 + gy * 6 + py, col_c)
		_: # Amber Fabricator crystal forge
			for y in range(5, 19):
				var half_w := mini(y - 4, 19 - y)
				for x in range(16 - half_w, 16 + half_w + 1):
					img.set_pixel(x, y, accent_col if (x + y) % 2 == 0 else Color("#FFE699"))
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = tex
	mat.albedo_color = Color(0.92, 0.94, 0.98)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return mat


# ==============================================================================
# 1. SPARKCRAG GUILDHALL (352 x 224 -> 11.0m x 7.0m)
# ==============================================================================

static func _build_sparkcrag_guildhall(stage: Node3D, anims: Array[Dictionary]) -> void:
	var pal := _palette()
	_build_warm_room_shell(stage, 11.0, 7.0, 3.65, pal, pal["oak_floor"], pal["sandstone"], true, [-3.0, 3.0], "res://assets/interiors/lab_sunset_window.png")

	# Central crimson-gold woven guild rug + runner to south exit
	_add_woven_rug(stage, Vector3(0.0, 0.0, 0.65), Vector2(3.9, 2.35), pal, "crimson", "res://assets/interiors/house_1f/living_rug_red_orange.png")
	_add_woven_rug(stage, Vector3(0.0, 0.0, 2.50), Vector2(1.25, 1.50), pal, "crimson")

	# Roaring Stone Forge Hearth tucked cleanly into North Wall + Hanging Guild Crests
	_add_stone_hearth(stage, Vector3(0.0, 0.0, -3.32), pal, anims)
	_add_framed_art(stage, Vector3(0.0, 2.52, -3.38), Vector2(1.02, 0.72), "res://assets/interiors/guild_crest_plaque.png", pal)
	_add_framed_art(stage, Vector3(-4.65, 2.02, -3.38), Vector2(0.96, 0.70), "res://assets/interiors/guild_notice_board_flyers.png", pal)
	_add_framed_art(stage, Vector3(4.65, 2.02, -3.38), Vector2(0.96, 0.70), "res://assets/interiors/posters/poster_triassic_volcano.png", pal)

	# 1. West Station: Elder Kael's Move Relearner Scroll Desk (-104, -36)
	_add_oak_counter(stage, _m(Vector2(-104, -36)), Vector3(1.88, 0.80, 0.56), pal, Color("#FFD060"))
	_add_sprite_prop(stage, "res://assets/interiors/dojo_training_scroll.png", _m(Vector2(-118, -36), 0.88), 0.42, true, false, 0.0)
	_add_bookshelf_unit(stage, Vector3(-4.55, 0.0, -2.55), pal, false)

	# 2. Center Station: Sera's Carved Obsidian & Brass Relic/Plate Anvil (0, -46) — faceted amber crystal & filigree cradle!
	var anvil_p := _m(Vector2(0, -46))
	_add_oak_counter(stage, anvil_p, Vector3(1.78, 0.74, 0.56), pal, Color("#FFBE3B"))
	HD2DEnvironment.add_box(stage, Vector3(0.48, 0.14, 0.30), anvil_p + Vector3(0.56, 0.80, 0.0), pal["obsidian"])
	_add_cyl(stage, 0.14, 0.18, 0.08, 8, anvil_p + Vector3(0.56, 0.90, 0.0), pal["brass"], false)
	var relic_crystal := HD2DEnvironment.build_amber_crystal_cluster(anvil_p + Vector3(0.56, 0.92, 0.0), 0.34, false)
	stage.add_child(relic_crystal)
	anims.append({ "kind": "bob_node", "node": relic_crystal, "base_y": 0.92, "amp": 0.025, "speed": 2.4, "phase": 0.2 })
	_add_brass_desk_lamp(stage, anvil_p + Vector3(-0.62, 0.74, -0.06), pal, Color("#FFD274"))
	HD2DEnvironment.add_omni_glow(stage, anvil_p + Vector3(0.54, 1.32, 0.25), Color("#FFC652"), 0.85, 4.0)

	# 3. East Station: Bram's Name Rater Calligraphy Desk (104, -36)
	_add_oak_counter(stage, _m(Vector2(104, -36)), Vector3(1.88, 0.80, 0.56), pal, Color("#60D8FF"))
	_add_brass_desk_lamp(stage, _m(Vector2(104, -36)) + Vector3(0.66, 0.72, -0.04), pal, Color("#A2ECFF"))
	_add_bookshelf_unit(stage, Vector3(4.55, 0.0, -2.55), pal, true)

	# 4. SW Rotom Catalog & Vintage Appliance Console (-118, 44) — crisp pixel CRT TV screen + brass antenna (zero raw yellow cube!)
	var rc_p := _m(Vector2(-118, 44))
	HD2DEnvironment.add_box(stage, Vector3(0.96, 0.72, 0.70), rc_p + Vector3(0.0, 0.36, 0.0), pal["walnut"])
	HD2DEnvironment.add_box(stage, Vector3(1.02, 0.08, 0.76), rc_p + Vector3(0.0, 0.74, 0.0), pal["brass"])
	HD2DEnvironment.add_box(stage, Vector3(0.66, 0.50, 0.44), rc_p + Vector3(0.0, 1.03, -0.02), pal["obsidian"])
	var rot_tv_mat := HD2DEnvironment.make_tv_broadcast_mat()
	HD2DEnvironment.add_quad_screen(stage, Vector2(0.52, 0.36), rc_p + Vector3(0.0, 1.04, 0.21), rot_tv_mat)
	HD2DEnvironment.add_box(stage, Vector3(0.03, 0.24, 0.03), rc_p + Vector3(-0.14, 1.38, -0.04), pal["brass"], false, Vector3(0.0, 0.0, 24.0))
	HD2DEnvironment.add_box(stage, Vector3(0.03, 0.24, 0.03), rc_p + Vector3(0.14, 1.38, -0.04), pal["brass"], false, Vector3(0.0, 0.0, -24.0))
	HD2DEnvironment.add_omni_glow(stage, rc_p + Vector3(0.0, 1.20, 0.32), Color("#FF9844"), 0.72, 3.4)

	# 5. SE Competitive Tuning Bench (118, 44)
	var tb_p := _m(Vector2(118, 44))
	_add_oak_counter(stage, tb_p, Vector3(1.18, 0.78, 0.62), pal, Color("#66F0B0"))
	_add_sprite_prop(stage, "res://assets/interiors/mart_field_gear.png", tb_p + Vector3(0.0, 0.86, 0.0), 0.52, true, false, 0.0)

	# 6. Flanking Carved Stone Braziers, Side-Wall Framed Guild Banners, Brass Sconces & Corner Potted Ferns
	stage.add_child(HD2DEnvironment.build_3d_stone_brazier(_m(Vector2(-148, 28)), 0.96, true))
	stage.add_child(HD2DEnvironment.build_3d_stone_brazier(_m(Vector2(148, 28)), 0.96, true))
	_add_framed_art(stage, Vector3(-5.34, 1.96, -0.40), Vector2(1.08, 0.78), "res://assets/interiors/house_2f/map_kindle_isles.png", pal, 90.0)
	_add_framed_art(stage, Vector3(5.34, 1.96, -0.40), Vector2(1.08, 0.78), "res://assets/interiors/dojo_honor_banner.png", pal, -90.0)
	_add_wall_sconce(stage, Vector3(-5.34, 2.02, 1.45), 90.0, pal, Color("#FFCA6A"), true)
	_add_wall_sconce(stage, Vector3(5.34, 2.02, 1.45), -90.0, pal, Color("#FFCA6A"), true)
	_add_potted_fern(stage, Vector3(-4.85, 0.0, 2.75), 0.95)
	_add_potted_fern(stage, Vector3(4.85, 0.0, 2.75), 0.95)


# ==============================================================================
# 2. BOGSTILT APRICORN & SHELL WORKSHOP (256 x 184 -> 8.0m x 5.75m)
# ==============================================================================

static func _build_bogstilt_apricorn_workshop(stage: Node3D, anims: Array[Dictionary]) -> void:
	var pal := _palette()
	_build_warm_room_shell(stage, 8.0, 5.75, 3.35, pal, pal["oak_floor"], pal["sandstone"], true, [-2.15, 2.15], "res://assets/interiors/house_curtained_window.png")

	# Cozy marsh-sage & amber woven rug
	_add_woven_rug(stage, Vector3(0.0, 0.0, 0.45), Vector2(3.55, 2.05), pal, "sage", "res://assets/interiors/house_2f/woven_rug.png")

	# Framed Kindle Isles Map, Apricorn Orb Blueprints & Jurassic Posters on North & Side Walls
	_add_framed_art(stage, Vector3(0.0, 2.05, -2.74), Vector2(1.14, 0.82), "res://assets/interiors/house_2f/map_kindle_isles.png", pal)
	_add_framed_art(stage, Vector3(-3.84, 1.88, -0.55), Vector2(0.96, 0.72), "res://assets/interiors/posters/poster_jurassic_canopy.png", pal, 90.0)
	_add_framed_art(stage, Vector3(3.84, 1.88, -0.55), Vector2(0.98, 0.72), "res://assets/interiors/mart_orbs_shelf.png", pal, -90.0)
	_add_framed_art(stage, Vector3(3.84, 1.88, 1.15), Vector2(0.90, 0.66), "res://assets/interiors/posters/poster_lab_fossils.png", pal, -90.0)
	_add_wall_sconce(stage, Vector3(-3.84, 1.94, 1.15), 90.0, pal, Color("#FFD074"), true)
	_add_wall_sconce(stage, Vector3(3.84, 1.94, -1.78), -90.0, pal, Color("#FFD074"), false)
	# Stocked Artisan Apothecary Cabinet tucked in back-left corner
	_add_bookshelf_unit(stage, Vector3(-2.85, 0.0, -2.28), pal, false)

	# Center Apricorn Crafting Workbench (0, -28) topped with colorful berry/apricorn baskets & honey jars
	var wb_p := _m(Vector2(0, -28))
	_add_oak_counter(stage, wb_p, Vector3(2.18, 0.80, 0.62), pal, Color("#78D864"))
	var basket_cols: Array[Array] = [
		[Color("#E63946"), Color("#FF8FA3"), -0.72],
		[Color("#3A86FF"), Color("#88C8FF"), -0.24],
		[Color("#FFBE3B"), Color("#FFF0A0"), 0.24],
		[Color("#2EC4B6"), Color("#88F4E8"), 0.72],
	]
	for bc in basket_cols:
		var btex := HD2DEnvironment._get_berry_basket_tex(bc[0] as Color, bc[1] as Color)
		var bsp := HD2DEnvironment.make_cutout_sprite(btex, 0.42, wb_p + Vector3(float(bc[2]), 0.86, 0.02), false, true, true, 0.46)
		stage.add_child(bsp)

	# Craft Storage Barrels, Herb Bundles, Supply Crates & Stone Braziers (±96, 18)
	var barrel_tex := HD2DEnvironment.get_oak_barrel_cutout_tex(false)
	var b1 := HD2DEnvironment.make_cutout_sprite(barrel_tex, 0.92, Vector3(-3.32, 0.0, -1.50), false, true, true, 0.48)
	stage.add_child(b1)
	HD2DEnvironment.add_ground_shadow_decal(stage, Vector3(-3.32, 0.012, -1.50), Vector2(0.72, 0.48), 0.44)
	stage.add_child(HD2DEnvironment.build_3d_supply_crates(Vector3(3.15, 0.0, -1.95), -14.0))
	var herb_sp := HD2DEnvironment.make_cutout_sprite(HD2DEnvironment._get_herb_bundle_tex(0), 0.64, Vector3(3.25, 0.72, -1.95), false, true, true, 0.45)
	stage.add_child(herb_sp)
	var herb_sp2 := HD2DEnvironment.make_cutout_sprite(HD2DEnvironment._get_herb_bundle_tex(1), 0.56, Vector3(-3.32, 0.78, -1.50), false, true, true, 0.45)
	stage.add_child(herb_sp2)

	stage.add_child(HD2DEnvironment.build_3d_stone_brazier(_m(Vector2(-96, 18)), 0.90, true))
	stage.add_child(HD2DEnvironment.build_3d_stone_brazier(_m(Vector2(96, 18)), 0.90, true))
	_add_potted_fern(stage, Vector3(-3.30, 0.0, 2.20), 0.92, true)
	_add_potted_fern(stage, Vector3(3.30, 0.0, 2.20), 0.92, false)
	var l := HD2DEnvironment.add_omni_glow(stage, Vector3(0.0, 2.1, -0.8), Color("#FFD892"), 0.85, 6.2)
	anims.append({ "kind": "flicker_light", "light": l, "base": 0.85, "amp": 0.08, "speed": 3.4, "phase": 0.0 })


# ==============================================================================
# 3. APEX BATTLE COLOSSEUM (384 x 256 -> 12.0m x 8.0m)
# ==============================================================================

static func _build_apex_battle_colosseum(stage: Node3D, anims: Array[Dictionary]) -> void:
	var pal := _palette()
	_build_warm_room_shell(stage, 12.0, 8.0, 4.10, pal, pal["slate_tile"], pal["sandstone"], true, [-1.72, 1.72], "res://assets/interiors/lab_sunset_window.png")

	# Grand Circular Carved Stone & Brass Arena Medallion Floor Inlay (0, 12)
	var ctr := _m(Vector2(0, 12))
	_add_cyl(stage, 2.55, 2.60, 0.04, 36, ctr + Vector3(0.0, 0.02, 0.0), pal["brass"], false)
	_add_cyl(stage, 2.38, 2.40, 0.05, 36, ctr + Vector3(0.0, 0.025, 0.0), pal["oak_floor"], false)
	_add_cyl(stage, 1.35, 1.38, 0.06, 32, ctr + Vector3(0.0, 0.03, 0.0), pal["crimson"], false)
	var crown_gem := _add_cyl(stage, 0.42, 0.42, 0.07, 16, ctr + Vector3(0.0, 0.036, 0.0), HD2DEnvironment.make_emissive_mat(Color("#F4B236"), 0.62), false)
	anims.append({ "kind": "pulse_emissive", "mat": crown_gem.material_override, "base": 0.58, "amp": 0.18, "speed": 3.0, "phase": 0.0 })
	# Crimson grand carpets leading from south entrance to north desks
	_add_woven_rug(stage, Vector3(0.0, 0.01, 2.25), Vector2(1.22, 2.95), pal, "crimson")
	_add_woven_rug(stage, Vector3(0.0, 0.01, -1.25), Vector2(8.4, 0.85), pal, "crimson")

	# Three Grand Carved Oak & Brass Service Desks along North Gallery
	_add_oak_counter(stage, _m(Vector2(-108, -46)), Vector3(2.05, 0.84, 0.56), pal, Color("#FFBE3B"))
	_add_oak_counter(stage, _m(Vector2(0, -56)), Vector3(2.30, 0.88, 0.58), pal, Color("#E6484E"))
	_add_oak_counter(stage, _m(Vector2(108, -46)), Vector3(2.05, 0.84, 0.56), pal, Color("#48CAE4"))

	# Honor Banners & Arena Plaques behind the 3 desks + Streak Leaderboard Plaque (-162, -52)
	_add_framed_art(stage, Vector3(-3.38, 2.55, -3.86), Vector2(1.06, 0.74), "res://assets/interiors/guild_arena_plaque.png", pal)
	_add_framed_art(stage, Vector3(0.0, 2.68, -3.86), Vector2(1.16, 0.82), "res://assets/interiors/dojo_honor_banner.png", pal)
	_add_framed_art(stage, Vector3(3.38, 2.55, -3.86), Vector2(1.06, 0.74), "res://assets/interiors/dojo_wall_emblem.png", pal)
	# Leaderboard Plaque stand (-162, -52)
	var lb_p := _m(Vector2(-162, -52))
	HD2DEnvironment.add_box(stage, Vector3(0.74, 1.32, 0.24), lb_p + Vector3(0.0, 0.66, 0.0), pal["walnut"])
	HD2DEnvironment.add_quad_screen(stage, Vector2(0.58, 0.78), lb_p + Vector3(0.0, 0.88, 0.13), HD2DEnvironment.make_framed_poster_mat("res://assets/interiors/guild_crest_plaque.png"))

	# West Alcove: Quick-Heal Amber Basin (-142, 44) — carved masonry pool with rippling water & central amber crystal!
	var hb_p := _m(Vector2(-142, 44))
	_add_cyl(stage, 0.66, 0.74, 0.68, 16, hb_p + Vector3(0.0, 0.34, 0.0), pal["masonry"])
	_add_cyl(stage, 0.70, 0.68, 0.10, 16, hb_p + Vector3(0.0, 0.70, 0.0), pal["brass"])
	var basin_inner := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/water_bw2.png", Color("#E89A28"), Vector3(1.8, 1.8, 1.0), 0.24, false)
	basin_inner.emission_enabled = true
	basin_inner.emission = Color("#FFAE36")
	basin_inner.emission_energy_multiplier = 0.42
	_add_cyl(stage, 0.56, 0.56, 0.05, 16, hb_p + Vector3(0.0, 0.735, 0.0), basin_inner, false)
	var basin_core := HD2DEnvironment.build_amber_crystal_cluster(hb_p + Vector3(0.0, 0.75, 0.0), 0.30, false)
	stage.add_child(basin_core)
	HD2DEnvironment.add_omni_glow(stage, hb_p + Vector3(0.0, 1.15, 0.0), Color("#FFD060"), 0.95, 4.4)
	anims.append({ "kind": "bob_node", "node": basin_core, "base_y": 0.75, "amp": 0.025, "speed": 2.8, "phase": 0.5 })

	# East Alcove: AmberBox PC Terminal (142, 44)
	_add_pc_terminal(stage, _m(Vector2(142, 44)), pal, anims)

	# Four Carved Stone Braziers, Side-Wall Framed Colosseum Murals, Brass Sconces & Corner Potted Ferns
	for bp: Vector2 in [Vector2(-84, -4), Vector2(84, -4), Vector2(-84, 72), Vector2(84, 72)]:
		stage.add_child(HD2DEnvironment.build_3d_stone_brazier(_m(bp), 0.94, true))
	_add_framed_art(stage, Vector3(-5.84, 2.25, -0.95), Vector2(1.18, 0.84), "res://assets/interiors/dojo_honor_banner.png", pal, 90.0)
	_add_framed_art(stage, Vector3(-5.84, 2.25, 1.45), Vector2(1.18, 0.84), "res://assets/interiors/posters/poster_triassic_volcano.png", pal, 90.0)
	_add_framed_art(stage, Vector3(5.84, 2.25, -0.95), Vector2(1.18, 0.84), "res://assets/interiors/posters/poster_cretaceous_citadel.png", pal, -90.0)
	_add_framed_art(stage, Vector3(5.84, 2.25, 1.45), Vector2(1.18, 0.84), "res://assets/interiors/posters/poster_triassic_volcano.png", pal, -90.0)
	_add_wall_sconce(stage, Vector3(-5.84, 2.18, 0.25), 90.0, pal, Color("#FFCA6A"), true)
	_add_wall_sconce(stage, Vector3(5.84, 2.18, 0.25), -90.0, pal, Color("#FFCA6A"), true)
	_add_potted_fern(stage, Vector3(-5.35, 0.0, 3.20), 1.05)
	_add_potted_fern(stage, Vector3(5.35, 0.0, 3.20), 1.05)


# ==============================================================================
# 4. HALL OF EPOCHS (368 x 240 -> 11.5m x 7.5m) — MONUMENTAL HALL OF FAME!
# ==============================================================================

static func _build_hall_of_epochs(stage: Node3D, anims: Array[Dictionary]) -> void:
	## Sacred Pokémon Hall of Fame Sanctuary — dark obsidian-marble serenity, golden solar sunburst
	## mosaic, Eternal Amber Flame bathed in an overhead skylight shaft, fluted gallery columns,
	## and 10 illuminated obsidian-and-bronze Triple Fusion Trophy Monoliths!
	var pal := _palette()
	var obs_marble := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#565B72"), Vector3(5.6, 3.8, 1.0), 0.48, true)
	var gold_mosaic := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/floor_solar_ziggurat.png", Color("#D2A650"), Vector3(3.2, 2.4, 1.0), 0.46, true)
	var hall_wall := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#4B4E62"), Vector3(4.5, 2.2, 1.0), 0.76, true)
	var hall_dado := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#3A3D50"), Vector3(4.5, 1.2, 1.0), 0.72, true)
	var fluted_col := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/pillar_fluted_petroglyph.png", Color("#868298"), Vector3(1.8, 2.6, 1.0), 0.64, true)
	var crimson_rug := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#94202C"), Vector3(2.0, 4.0, 1.0), 0.86, false)
	var gold_glow := HD2DEnvironment.make_emissive_mat(Color("#F0B034"), 0.56)
	var brass: Material = pal["brass"] as Material

	_build_monumental_hall_shell(stage, 11.5, 7.5, 4.30, obs_marble, hall_wall, brass, hall_dado, Color("#FFE4AA"), 1.05)

	# Inlaid Golden Solar Border + Starburst Sanctuary Ring + Royal Crimson Runner!
	HD2DEnvironment.add_box(stage, Vector3(9.4, 0.018, 5.6), Vector3(0.0, 0.009, -0.15), gold_mosaic, false)
	HD2DEnvironment.add_box(stage, Vector3(8.7, 0.024, 4.9), Vector3(0.0, 0.012, -0.15), obs_marble, false)
	HD2DEnvironment.add_box(stage, Vector3(1.78, 0.026, 3.85), Vector3(0.0, 0.013, 1.85), brass, false)
	HD2DEnvironment.add_box(stage, Vector3(1.48, 0.032, 3.70), Vector3(0.0, 0.016, 1.85), crimson_rug, false)

	# Centerpiece Grand Accord Altar (0, 4) with Stepped Obsidian-Gold Pedestal, Eternal Amber Flame & Overhead Light Shaft!
	var gp := _m(Vector2(0, 4))
	_add_cyl(stage, 1.72, 1.84, 0.06, 32, gp + Vector3(0.0, 0.03, 0.0), gold_glow, false)
	_add_cyl(stage, 1.56, 1.62, 0.08, 32, gp + Vector3(0.0, 0.04, 0.0), obs_marble, false)
	_add_cyl(stage, 1.24, 1.38, 0.24, 24, gp + Vector3(0.0, 0.16, 0.0), hall_dado)
	_add_cyl(stage, 0.88, 0.96, 0.56, 20, gp + Vector3(0.0, 0.56, 0.0), fluted_col)
	_add_cyl(stage, 0.98, 0.92, 0.14, 20, gp + Vector3(0.0, 0.88, 0.0), brass)
	var fl_tex := Pixel3DMaterials.get_pixel_flame_tex(Color("#FFC038"))
	var fl_sp := HD2DEnvironment.make_cutout_sprite(fl_tex, 1.08, gp + Vector3(0.0, 0.96, 0.0), false, true, false, 0.45)
	stage.add_child(fl_sp)
	var fl_light := HD2DEnvironment.add_omni_glow(stage, gp + Vector3(0.0, 1.75, 0.0), Color("#FFD25C"), 1.85, 7.2)
	stage.add_child(HD2DEnvironment.build_volumetric_light_shaft(gp + Vector3(0.0, 2.35, 0.0), 1.65, 4.4, Vector3(8.0, 0.0, 6.0), Color("#FFE496"), 0.15))
	anims.append({ "kind": "bob_node", "node": fl_sp, "base_y": 0.96, "amp": 0.045, "speed": 5.2, "phase": 0.0 })
	anims.append({ "kind": "flicker_light", "light": fl_light, "base": 1.85, "amp": 0.24, "speed": 6.0, "phase": 0.2 })

	# 10 Triple Fusion Boss Trophy Monoliths — sculpted obsidian-and-bronze pedestals with illuminated crests!
	var boss_order: Array[String] = [
		"fossil_triple_apex", "kindle_tri_starter", "zapmolcuno", "enraicune", "regiregi",
		"mewlebichi", "mewdeosect", "paldiatina", "kyodonquaza", "zekyushiram",
	]
	var positions: Array[Vector2] = [
		Vector2(-136, -64), Vector2(-82, -64), Vector2(-28, -64),
		Vector2(28, -64),   Vector2(82, -64),  Vector2(136, -64),
		Vector2(-150, -14), Vector2(-150, 38),
		Vector2(150, -14),  Vector2(150, 38),
	]
	var plaque_locked_mat := HD2DEnvironment.make_framed_poster_mat("res://assets/interiors/guild_crest_plaque.png")
	plaque_locked_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	plaque_locked_mat.albedo_color = Color(0.38, 0.36, 0.44)
	var plaque_lit_mat := HD2DEnvironment.make_framed_poster_mat("res://assets/interiors/guild_crest_plaque.png")
	plaque_lit_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	plaque_lit_mat.albedo_color = Color(1.0, 0.94, 0.64)
	for i in range(boss_order.size()):
		var p3 := _m(positions[i])
		var cleared := GameState != null and bool(GameState.get_triple_boss_record(boss_order[i]).get("cleared", false))
		var rot_y := 0.0 if i < 6 else (90.0 if p3.x < 0.0 else -90.0)
		HD2DEnvironment.add_box(stage, Vector3(0.72, 0.14, 0.54), p3 + Vector3(0.0, 0.07, 0.0), brass)
		HD2DEnvironment.add_box(stage, Vector3(0.62, 0.80, 0.44), p3 + Vector3(0.0, 0.54, 0.0), hall_dado)
		HD2DEnvironment.add_box(stage, Vector3(0.72, 0.08, 0.52), p3 + Vector3(0.0, 0.96, 0.0), brass)
		var tablet := Node3D.new()
		tablet.position = p3 + Vector3(0.0, 1.26, 0.0)
		tablet.rotation_degrees = Vector3(0.0, rot_y, 0.0)
		stage.add_child(tablet)
		HD2DEnvironment.add_box(tablet, Vector3(0.50, 0.46, 0.10), Vector3.ZERO, brass, false)
		HD2DEnvironment.add_box(tablet, Vector3(0.42, 0.38, 0.11), Vector3.ZERO, pal["obsidian"], false)
		HD2DEnvironment.add_quad_screen(tablet, Vector2(0.38, 0.34), Vector3(0.0, 0.0, 0.062), plaque_lit_mat if cleared else plaque_locked_mat)
		if cleared:
			HD2DEnvironment.add_box(stage, Vector3(0.54, 0.04, 0.42), p3 + Vector3(0.0, 1.01, 0.0), gold_glow, false)
			anims.append({ "kind": "bob_node", "node": tablet, "base_y": 1.26, "amp": 0.025, "speed": 3.0, "phase": float(i) * 0.7 })

	# Starlit Twilight Lancet Stained-Glass Windows & Monumental Gallery Columns along North & Side Walls!
	var star_glass := _make_window_mat("res://assets/tiles/legendary_shrines/skybox_polar_aurora_chasm.png", Color("#A4DCFF"), 0.58)
	for wx: float in [-3.10, 3.10]:
		HD2DEnvironment.add_box(stage, Vector3(1.84, 2.30, 0.16), Vector3(wx, 2.52, -3.60), hall_dado)
		HD2DEnvironment.add_box(stage, Vector3(1.96, 0.12, 0.24), Vector3(wx, 1.36, -3.56), brass)
		HD2DEnvironment.add_quad_screen(stage, Vector2(1.58, 2.04), Vector3(wx, 2.52, -3.50), star_glass)
		stage.add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(wx, 2.30, -2.50), 1.25, 3.7, Vector3(22.0, -8.0 if wx < 0.0 else 8.0, 10.0), Color("#B8E4FF"), 0.09))
	_add_framed_art(stage, Vector3(0.0, 2.56, -3.56), Vector2(1.48, 1.02), "res://assets/interiors/posters/poster_cretaceous_citadel.png", pal)
	for side_p: float in [-1.0, 1.0]:
		for cz: float in [-3.15, 2.35]:
			_add_cyl(stage, 0.26, 0.32, 4.10, 10, Vector3(side_p * 5.25, 2.05, cz), fluted_col)
			HD2DEnvironment.add_box(stage, Vector3(0.74, 0.16, 0.74), Vector3(side_p * 5.25, 0.08, cz), brass)
			HD2DEnvironment.add_box(stage, Vector3(0.74, 0.16, 0.74), Vector3(side_p * 5.25, 4.02, cz), brass)
		stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(side_p * 2.45, 0.0, 2.55), 0.94, true))
		_add_framed_art(stage, Vector3(side_p * 5.56, 2.35, -0.60), Vector2(1.16, 0.84), "res://assets/interiors/dojo_honor_banner.png", pal, 90.0 if side_p < 0.0 else -90.0)
		_add_wall_sconce(stage, Vector3(side_p * 5.56, 2.25, 1.20), 90.0 if side_p < 0.0 else -90.0, pal, Color("#FFD468"), true)


# ==============================================================================
# 5. PALEO-LAB (Secondary Research Lab: 304 x 208 -> 9.5m x 6.5m)
# ==============================================================================

static func _build_paleo_lab(stage: Node3D, anims: Array[Dictionary]) -> void:
	var pal := _palette()
	_build_warm_room_shell(stage, 9.5, 6.5, 3.65, pal, pal["oak_floor"], pal["sandstone"], true, [-2.25, 2.25], "res://assets/interiors/lab_sunset_window.png")

	# Raised Carved Stone & Brass Research Dais (identical language to Professor Von Valencius's Lab!)
	HD2DEnvironment.add_box(stage, Vector3(5.2, 0.04, 3.4), Vector3(0.0, 0.02, -0.35), pal["brass"], false)
	HD2DEnvironment.add_box(stage, Vector3(4.95, 0.06, 3.18), Vector3(0.0, 0.03, -0.35), pal["slate_tile"], false)

	# Framed Lab Charts on North Wall
	_add_framed_art(stage, Vector3(0.0, 2.08, -3.10), Vector2(1.18, 0.82), "res://assets/interiors/lab_paleo_chart.png", pal)
	_add_framed_art(stage, Vector3(-3.85, 1.98, -3.10), Vector2(0.92, 0.68), "res://assets/interiors/posters/poster_lab_fossils.png", pal)

	# 3 Bio-Containment Starter Pedestals (-56,-22), (0,-28), (56,-22)
	var pod_specs: Array[Array] = [
		[Vector2(-56, -22), Color("#FF7438")],
		[Vector2(0, -28), Color("#46DCF4")],
		[Vector2(56, -22), Color("#58E478")],
	]
	for pi in range(pod_specs.size()):
		var p3 := _m(pod_specs[pi][0] as Vector2)
		var col: Color = pod_specs[pi][1] as Color
		_add_cyl(stage, 0.40, 0.46, 0.52, 12, p3 + Vector3(0.0, 0.26, 0.0), pal["walnut"])
		_add_cyl(stage, 0.44, 0.42, 0.07, 12, p3 + Vector3(0.0, 0.54, 0.0), pal["brass"])
		var orb := _add_sprite_prop(stage, "res://assets/interiors/lab_starter_pokeball.png", p3 + Vector3(0.0, 0.62, 0.0), 0.38, true, false, 0.0)
		if orb != null:
			anims.append({ "kind": "bob_node", "node": orb, "base_y": 0.62, "amp": 0.025, "speed": 2.6, "phase": float(pi) * 1.2 })
		HD2DEnvironment.add_omni_glow(stage, p3 + Vector3(0.0, 0.96, 0.0), col, 0.68, 3.0)

	# Twin Research Consoles (-110,-44) & (110,-44), Amber Showcases & Bookshelves
	_add_pc_terminal(stage, _m(Vector2(-110, -44)), pal, anims)
	_add_pc_terminal(stage, _m(Vector2(110, -44)), pal, anims)
	_add_amber_showcase(stage, Vector3(-3.80, 0.0, 1.55), pal)
	_add_bookshelf_unit(stage, Vector3(3.85, 0.0, 1.40), pal, false)
	_add_potted_fern(stage, Vector3(-4.05, 0.0, 2.55), 0.92)
	_add_potted_fern(stage, Vector3(4.05, 0.0, 2.55), 0.92)


# ==============================================================================
# 6. FOSSIL NURSERY & BIO-INCUBATOR CONSERVATORY (288 x 196 -> 9.0m x 6.125m)
# ==============================================================================

static func _build_fossil_nursery(stage: Node3D, anims: Array[Dictionary], extra_refs: Dictionary) -> void:
	var pal := _palette()
	_build_warm_room_shell(stage, 9.0, 6.125, 3.55, pal, pal["oak_floor"], pal["sandstone"], true, [-2.45, 2.45], "res://assets/interiors/house_curtained_window.png")

	# Warm woven meadow nursery rug
	_add_woven_rug(stage, Vector3(0.0, 0.0, 0.68), Vector2(3.6, 2.05), pal, "sage", "res://assets/interiors/house_2f/woven_rug.png")

	# Twin Glowing Bio-Incubator Pods along North Wall (0, -48)
	var pod_base := _m(Vector2(0, -48))
	HD2DEnvironment.add_box(stage, Vector3(3.15, 0.62, 0.92), pod_base + Vector3(0.0, 0.31, -0.18), pal["walnut"])
	HD2DEnvironment.add_box(stage, Vector3(3.25, 0.08, 0.98), pod_base + Vector3(0.0, 0.64, -0.18), pal["brass"])
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.56, 0.94, 0.98, 0.28)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.12
	var parents: Array = GameState.nursery_parents if GameState != null else []
	for idx in range(2):
		var px: float = -0.82 if idx == 0 else 0.82
		_add_cyl(stage, 0.44, 0.44, 1.18, 14, pod_base + Vector3(px, 1.24, -0.18), glass_mat, false)
		_add_cyl(stage, 0.48, 0.48, 0.10, 14, pod_base + Vector3(px, 1.86, -0.18), pal["brass"])
		if idx < parents.size() and parents[idx] is Dictionary:
			var sp_id := str((parents[idx] as Dictionary).get("species_id", "kindlony")).to_lower()
			var ptex := BW2SpriteAtlas.get_species_texture(sp_id)
			if ptex != null:
				var psp := HD2DEnvironment.make_cutout_sprite(ptex, 0.72, pod_base + Vector3(px, 0.86, -0.14), idx == 1, true, false, 0.46)
				stage.add_child(psp)
				anims.append({ "kind": "bob_node", "node": psp, "base_y": 0.86, "amp": 0.05, "speed": 2.4, "phase": float(idx) * 1.5 })
		HD2DEnvironment.add_omni_glow(stage, pod_base + Vector3(px, 1.32, 0.10), Color("#5EE6FF"), 0.85, 3.6)

	# Central Incubating Egg Cradle between the twin pods
	var has_egg := GameState != null and not GameState.nursery_egg_ready.is_empty()
	_add_cyl(stage, 0.28, 0.34, 0.22, 12, pod_base + Vector3(0.0, 0.78, -0.10), pal["crimson"])
	var egg_glow := HD2DEnvironment.make_emissive_mat(Color("#E8A438") if has_egg else Color("#7CA8B8"), 0.62 if has_egg else 0.30)
	var egg_mesh := _add_cyl(stage, 0.14, 0.20, 0.34, 12, pod_base + Vector3(0.0, 1.08, -0.10), egg_glow, false)
	anims.append({ "kind": "bob_node", "node": egg_mesh, "base_y": 1.08, "amp": 0.04 if has_egg else 0.015, "speed": 4.2, "phase": 0.3 })

	# Caretaker Dr. Vera's Warm Oak Desk (0, -14)
	_add_oak_counter(stage, _m(Vector2(0, -14)), Vector3(1.56, 0.76, 0.52), pal, Color("#FFB84D"))

	# East AmberBox PC Terminal (96, -34) + Dino Plushies Shelf + Amber Fossil Showcase + Framed Poster
	_add_pc_terminal(stage, _m(Vector2(96, -34)), pal, anims)
	_add_bookshelf_unit(stage, Vector3(-3.65, 0.0, -1.75), pal, true)
	_add_amber_showcase(stage, Vector3(-3.65, 0.0, 1.35), pal)
	_add_framed_art(stage, Vector3(0.0, 2.48, -2.92), Vector2(1.06, 0.74), "res://assets/interiors/posters/poster_jurassic_canopy.png", pal)
	_add_framed_art(stage, Vector3(-4.34, 1.96, -0.35), Vector2(1.04, 0.76), "res://assets/interiors/house_2f/map_kindle_isles.png", pal, 90.0)
	_add_framed_art(stage, Vector3(4.34, 1.96, -0.35), Vector2(1.04, 0.76), "res://assets/interiors/posters/poster_lab_fossils.png", pal, -90.0)
	_add_wall_sconce(stage, Vector3(-4.34, 2.00, 1.15), 90.0, pal, Color("#FFD274"), true)
	_add_wall_sconce(stage, Vector3(4.34, 2.00, 1.15), -90.0, pal, Color("#FFD274"), true)
	_add_potted_fern(stage, Vector3(3.75, 0.0, 1.95), 0.95, true)
	_add_potted_fern(stage, Vector3(-3.75, 0.0, 2.35), 0.90, false)
	# Cozy Woven Egg-Nest Cushion Basket + Hatchling Feeding Bowls (100% clear of central walkway!)
	var nest_p := Vector3(-2.38, 0.0, -0.68)
	_add_cyl(stage, 0.56, 0.48, 0.24, 14, nest_p + Vector3(0.0, 0.12, 0.0), pal["honey_wood"])
	_add_cyl(stage, 0.46, 0.46, 0.08, 14, nest_p + Vector3(0.0, 0.24, 0.0), pal["crimson"], false)
	var egg_cols: Array[Color] = [Color("#F6E0A8"), Color("#B8E8D4"), Color("#FFD098")]
	var egg_offs: Array[Vector3] = [Vector3(-0.16, 0.34, -0.06), Vector3(0.16, 0.34, -0.04), Vector3(0.0, 0.35, 0.14)]
	for ei in range(3):
		var emat := StandardMaterial3D.new()
		emat.albedo_color = egg_cols[ei]
		emat.roughness = 0.45
		_add_cyl(stage, 0.08, 0.12, 0.20, 10, nest_p + egg_offs[ei], emat, true)
	# Twin brass hatchling feeding bowls on the east rug border
	for bx_f: float in [2.35, 2.75]:
		_add_cyl(stage, 0.16, 0.19, 0.10, 10, Vector3(bx_f, 0.05, 1.28), pal["brass"])
		_add_cyl(stage, 0.12, 0.12, 0.04, 10, Vector3(bx_f, 0.10, 1.28), pal["teal" if bx_f > 2.5 else "crimson"], false)
	var _unused := extra_refs


# ==============================================================================
# 7. THE AMBER ARCADE (360 x 232 -> 11.25m x 7.25m)
# ==============================================================================

static func _build_amber_arcade(stage: Node3D, anims: Array[Dictionary]) -> void:
	var pal := _palette()
	# Warm walnut-and-sandstone Golden-Age Paleo-Tech Arcade Lounge (cohesive with Professor's Lab!)
	_build_warm_room_shell(stage, 11.25, 7.25, 3.70, pal, pal["dojo_floor"], pal["sandstone"], true, [-1.55, 1.55], "res://assets/interiors/medbay_sunset_window.png")

	# Crimson-Gold Lounge Carpet (removed thin dark floor-cutting bars that created horizontal artifacts!)
	_add_woven_rug(stage, Vector3(0.0, 0.0, 0.55), Vector2(7.8, 3.7), pal, "crimson")

	# North-West Token Exchange Counter (-92, -68) & North-East Prize Counter (92, -68)
	_add_oak_counter(stage, _m(Vector2(-92, -68)), Vector3(2.26, 0.84, 0.58), pal, Color("#FFB020"))
	_add_oak_counter(stage, _m(Vector2(92, -68)), Vector3(2.26, 0.84, 0.58), pal, Color("#2AD8FF"))
	_add_bookshelf_unit(stage, Vector3(-4.55, 0.0, -2.95), pal, true)
	_add_bookshelf_unit(stage, Vector3(4.55, 0.0, -2.95), pal, true)
	_add_framed_art(stage, Vector3(0.0, 2.32, -3.48), Vector2(1.20, 0.82), "res://assets/interiors/guild_crest_plaque.png", pal)
	_add_framed_art(stage, Vector3(-3.35, 2.08, -3.48), Vector2(0.92, 0.68), "res://assets/interiors/mart_orbs_shelf.png", pal)
	_add_framed_art(stage, Vector3(3.35, 2.08, -3.48), Vector2(0.92, 0.68), "res://assets/interiors/dino_plushies_shelf.png", pal)
	_add_framed_art(stage, Vector3(-5.48, 2.04, -0.35), Vector2(1.06, 0.78), "res://assets/interiors/posters/poster_triassic_volcano.png", pal, 90.0)
	_add_framed_art(stage, Vector3(5.48, 2.04, -0.35), Vector2(1.06, 0.78), "res://assets/interiors/posters/poster_cretaceous_citadel.png", pal, -90.0)
	_add_wall_sconce(stage, Vector3(-5.48, 2.04, 1.30), 90.0, pal, Color("#FFC860"), true)
	_add_wall_sconce(stage, Vector3(5.48, 2.04, 1.30), -90.0, pal, Color("#68E4FF"), true)

	# Six Detailed 3D Upright Paleo-Tech Arcade Cabinets with readable 16-bit pixel CRT game screens, joysticks & buttons!
	var cab_specs: Array[Array] = [
		[Vector2(-92, -8),  Color("#FFB020")],
		[Vector2(-30, -8),  Color("#00E5FF")],
		[Vector2(32, -8),   Color("#FF6B3D")],
		[Vector2(94, -8),   Color("#2EE6FF")],
		[Vector2(-62, 42),  Color("#52F599")],
		[Vector2(62, 42),   Color("#EA8FFF")],
	]
	var joy_red := HD2DEnvironment.make_emissive_mat(Color("#E63946"), 0.25)
	var btn_gold := HD2DEnvironment.make_emissive_mat(Color("#FFCA3A"), 0.25)
	var btn_cyan := HD2DEnvironment.make_emissive_mat(Color("#38C8F4"), 0.25)
	for ci in range(cab_specs.size()):
		var cp := _m(cab_specs[ci][0] as Vector2)
		var col: Color = cab_specs[ci][1] as Color
		# Mahogany & Obsidian upright cabinet chassis + recessed dark CRT bezel + marquee + joystick control deck
		HD2DEnvironment.add_box(stage, Vector3(1.12, 1.56, 0.66), cp + Vector3(0.0, 0.78, 0.0), pal["walnut"])
		HD2DEnvironment.add_box(stage, Vector3(1.16, 0.10, 0.74), cp + Vector3(0.0, 1.58, 0.02), pal["brass"])
		HD2DEnvironment.add_box(stage, Vector3(0.96, 0.66, 0.06), cp + Vector3(0.0, 1.14, 0.31), pal["obsidian"], false)
		HD2DEnvironment.add_box(stage, Vector3(1.06, 0.14, 0.44), cp + Vector3(0.0, 0.72, 0.34), pal["obsidian"])
		# Arcade joystick + 2 colored push buttons on the control deck
		_add_cyl(stage, 0.022, 0.022, 0.09, 6, cp + Vector3(-0.26, 0.82, 0.42), pal["brass"], false)
		_add_cyl(stage, 0.048, 0.048, 0.06, 8, cp + Vector3(-0.26, 0.87, 0.42), joy_red, false)
		_add_cyl(stage, 0.042, 0.042, 0.03, 8, cp + Vector3(0.10, 0.80, 0.44), btn_gold, false)
		_add_cyl(stage, 0.042, 0.042, 0.03, 8, cp + Vector3(0.24, 0.80, 0.40), btn_cyan, false)
		var scr := _make_arcade_screen_mat(ci, col)
		var marq := HD2DEnvironment.make_emissive_mat(col, 0.42)
		HD2DEnvironment.add_quad_screen(stage, Vector2(0.84, 0.56), cp + Vector3(0.0, 1.14, 0.355), scr, Vector3(-12.0, 0.0, 0.0))
		HD2DEnvironment.add_box(stage, Vector3(0.96, 0.15, 0.06), cp + Vector3(0.0, 1.48, 0.35), marq, false)
		HD2DEnvironment.add_ground_shadow_decal(stage, cp, Vector2(1.32, 0.94), 0.44)
		HD2DEnvironment.add_omni_glow(stage, cp + Vector3(0.0, 1.25, 0.55), col, 0.42, 2.5)
		anims.append({ "kind": "pulse_emissive", "mat": marq, "base": 0.42, "amp": 0.10, "speed": 3.2, "phase": float(ci) * 1.1 })

	# Corner Braziers & Potted Ferns
	stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(-4.85, 0.0, 2.45), 0.90, true))
	stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(4.85, 0.0, 2.45), 0.90, true))
	_add_potted_fern(stage, Vector3(-4.95, 0.0, -0.35), 0.92)
	_add_potted_fern(stage, Vector3(4.95, 0.0, -0.35), 0.92)


# ==============================================================================
# 8. AMBER PRESERVE LOBBY (336 x 224 -> 10.5m x 7.0m)
# ==============================================================================

static func _build_amber_preserve_lobby(stage: Node3D, anims: Array[Dictionary]) -> void:
	var pal := _palette()
	_build_warm_room_shell(stage, 10.5, 7.0, 3.70, pal, pal["oak_floor"], pal["sandstone"], true, [-3.35, 3.35], "res://assets/interiors/lab_sunset_window.png")

	# Mossy Stone Entry Promenade + Sage Conservatory Rug
	HD2DEnvironment.add_box(stage, Vector3(3.4, 0.02, 5.8), Vector3(0.0, 0.01, -0.1), pal["slate_tile"], false)
	_add_woven_rug(stage, Vector3(0.0, 0.02, 1.35), Vector2(3.6, 1.9), pal, "sage")

	# Northern Arched Storm-Glass Bio-Dome Airlock (0, -76) overlooking lush canopy!
	var air_z := -3.38
	HD2DEnvironment.add_box(stage, Vector3(3.10, 2.75, 0.36), Vector3(0.0, 1.375, air_z), pal["masonry"])
	HD2DEnvironment.add_box(stage, Vector3(3.26, 0.16, 0.44), Vector3(0.0, 2.78, air_z + 0.04), pal["brass"])
	var dome_view := _make_window_mat("res://assets/interiors/posters/poster_jurassic_canopy.png", Color("#64E890"), 0.58)
	HD2DEnvironment.add_quad_screen(stage, Vector2(2.38, 2.24), Vector3(0.0, 1.24, air_z + 0.20), dome_view)
	HD2DEnvironment.add_omni_glow(stage, Vector3(0.0, 1.65, air_z + 0.95), Color("#84F0A8"), 0.95, 5.2)

	# Expedition Gate Clerk Counter (-54, -34)
	_add_oak_counter(stage, _m(Vector2(-54, -34)), Vector3(2.05, 0.82, 0.56), pal, Color("#FFB838"))
	_add_sprite_prop(stage, "res://assets/interiors/mart_orbs_shelf.png", _m(Vector2(-74, -34), 0.88), 0.46, true, false, 0.0)

	# Era & Weather Biome Console Terminal (72, -34) with live era-colored orb
	var bc_p := _m(Vector2(72, -34))
	_add_oak_counter(stage, bc_p, Vector3(1.56, 0.82, 0.56), pal, Color("#36E4FF"))
	var era_s := GameState.preserve_active_era if GameState != null else "Triassic"
	var era_col := Color("#FF7432") if era_s == "Triassic" else (Color("#44E878") if era_s == "Jurassic" else Color("#36E4FF"))
	var era_mat := HD2DEnvironment.make_emissive_mat(era_col, 0.72)
	var era_orb := _add_cyl(stage, 0.22, 0.22, 0.36, 12, bc_p + Vector3(0.0, 1.06, 0.0), era_mat, false)
	anims.append({ "kind": "bob_node", "node": era_orb, "base_y": 1.06, "amp": 0.04, "speed": 2.8, "phase": 0.0 })

	# Far-Right AmberBox PC Terminal (124, 12) + Expedition Supply Crates + Side-Wall Posters + Potted Ferns
	_add_pc_terminal(stage, _m(Vector2(124, 12)), pal, anims)
	stage.add_child(HD2DEnvironment.build_3d_supply_crates(Vector3(-4.25, 0.0, 1.65), 16.0))
	_add_framed_art(stage, Vector3(-5.08, 1.98, -0.55), Vector2(1.10, 0.78), "res://assets/interiors/house_2f/map_kindle_isles.png", pal, 90.0)
	_add_framed_art(stage, Vector3(5.08, 1.98, -0.55), Vector2(1.10, 0.78), "res://assets/interiors/posters/poster_triassic_volcano.png", pal, -90.0)
	_add_potted_fern(stage, Vector3(-4.45, 0.0, 2.65), 1.0)
	_add_potted_fern(stage, Vector3(4.45, 0.0, 2.65), 1.0, true)


# ==============================================================================
# 9. AMBER PRESERVE BIO-DOME (520 x 360 -> 16.25m x 11.25m) — OVERWORLD-GRADE!
# ==============================================================================

static func _build_amber_preserve_dome(stage: Node3D, anims: Array[Dictionary], extra_refs: Dictionary) -> void:
	var pal := _palette()
	var era := str(extra_refs.get("era", GameState.preserve_active_era if GameState != null else "Triassic"))
	var floor_tex := "res://assets/tiles/bw2/lush_grass_hd2d.png"
	var floor_tint := Color("#749E5C")
	var tree_style := "cycad"
	var crystal_col := Color("#FF9438")
	if era == "Triassic":
		floor_tint = Color("#8C8254")
		tree_style = "cycad"
		crystal_col = Color("#FF7432")
	elif era == "Cretaceous":
		floor_tint = Color("#5E8088")
		tree_style = "pine"
		crystal_col = Color("#46DCF4")

	var ground_mat := HD2DEnvironment.make_pixel_mat(floor_tex, floor_tint, Vector3(11.0, 8.0, 1.0), 0.92, true)
	var path_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/mossy_cobble_hd2d.png", Color("#A4947A"), Vector3(4.0, 4.0, 1.0), 0.90, true)

	# Lush Prehistoric Bio-Dome Ground & Cross Trails
	HD2DEnvironment.add_box(stage, Vector3(17.4, 0.28, 12.4), Vector3(0.0, -0.14, 0.0), ground_mat)
	HD2DEnvironment.add_box(stage, Vector3(15.6, 0.03, 1.85), Vector3(0.0, 0.015, 0.0), path_mat, false)
	HD2DEnvironment.add_box(stage, Vector3(1.85, 0.03, 10.6), Vector3(0.0, 0.015, 0.0), path_mat, false)
	_add_cyl(stage, 1.95, 2.05, 0.05, 24, Vector3(0.0, 0.025, 0.0), pal["slate_tile"], false)

	# Arched Conservatory Perimeter Rim (Stone Base + Brushed Brass Ribbing + Sunlit Glass)
	var glass_wall := _make_window_mat("res://assets/props/lab_greenhouse_glass.png", Color("#B4F0DC"), 0.36)
	HD2DEnvironment.add_box(stage, Vector3(16.6, 0.72, 0.38), Vector3(0.0, 0.36, -5.75), pal["masonry"])
	HD2DEnvironment.add_quad_screen(stage, Vector2(16.2, 3.2), Vector3(0.0, 2.32, -5.66), glass_wall)
	for rx: float in [-7.2, -3.6, 0.0, 3.6, 7.2]:
		HD2DEnvironment.add_box(stage, Vector3(0.28, 4.0, 0.36), Vector3(rx, 2.0, -5.68), pal["brass"])
		stage.add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(rx * 0.85, 2.6, -3.4), 1.4, 4.2, Vector3(22.0, 0.0, 12.0), Color("#FFE8B2"), 0.09))

	# Lush Perimeter HD2D Trees, Cycads, Mossy Boulders & Wildflower Beds (100% Overworld look!)
	var tree_pts: Array[Vector3] = [
		Vector3(-7.4, 0.0, -4.8), Vector3(-4.2, 0.0, -4.9), Vector3(4.2, 0.0, -4.9), Vector3(7.4, 0.0, -4.8),
		Vector3(-7.6, 0.0, -1.6), Vector3(7.6, 0.0, -1.6), Vector3(-7.5, 0.0, 2.4), Vector3(7.5, 0.0, 2.4),
	]
	for ti in range(tree_pts.size()):
		stage.add_child(HD2DEnvironment.build_hd2d_tree(tree_style, tree_pts[ti], 0.92 + float(ti % 2) * 0.14, ti))
	for bp: Vector3 in [Vector3(-6.2, 0.0, 4.4), Vector3(6.2, 0.0, 4.4), Vector3(-2.4, 0.0, -4.6), Vector3(2.4, 0.0, -4.6)]:
		stage.add_child(HD2DEnvironment.build_mossy_basalt_boulder(bp, 0.92, int(absf(bp.x))))

	# 3 Lush Prehistoric Tall-Grass / Fern Habitat Patches synced to AmberPreserveDome patches
	var patch_pts: Array[Vector2] = [Vector2(-132, -48), Vector2(128, -52), Vector2(0, 56)]
	var grass_patch_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/lush_grass_hd2d.png", Color("#448E4E"), Vector3(2.4, 1.6, 1.0), 0.90)
	for pp2 in patch_pts:
		var pp3 := _m(pp2)
		HD2DEnvironment.add_box(stage, Vector3(2.9, 0.05, 1.8), pp3 + Vector3(0.0, 0.025, 0.0), grass_patch_mat, false)
		for fi in range(5):
			var fx := pp3.x + (-1.05 + float(fi) * 0.52)
			var fz := pp3.z + (-0.42 if fi % 2 == 0 else 0.42)
			_add_sprite_prop(stage, "res://assets/props/mesozoic_fern.png", Vector3(fx, 0.04, fz), 0.68, true, fi % 2 == 1, 0.36)
		stage.add_child(HD2DEnvironment.build_flower_bed(pp3 + Vector3(0.0, 0.04, 0.0), Vector2(1.8, 0.9)))

	# 3 Glowing Repeatable Fossil Dig Veins synced to dig_spots
	var dig_pts: Array[Vector2] = [Vector2(-168, 88), Vector2(0, -112), Vector2(174, 84)]
	for di in range(dig_pts.size()):
		var dp3 := _m(dig_pts[di])
		stage.add_child(HD2DEnvironment.build_hex_basalt_cluster(dp3, 0.85, true))
		stage.add_child(HD2DEnvironment.build_amber_crystal_cluster(dp3 + Vector3(0.0, 0.12, 0.10), 0.65, true))
		var dl := HD2DEnvironment.add_omni_glow(stage, dp3 + Vector3(0.0, 0.85, 0.0), crystal_col, 1.05, 3.8)
		anims.append({ "kind": "flicker_light", "light": dl, "base": 1.05, "amp": 0.22, "speed": 3.4, "phase": float(di) * 1.4 })


# ==============================================================================
# 10. EPOCH CITADEL HUB (368 x 260 -> 11.5m x 8.125m) — BW2 LEAGUE CATHEDRAL!
# ==============================================================================

static func _build_epoch_citadel_hub(stage: Node3D, anims: Array[Dictionary], extra_refs: Dictionary) -> void:
	## Inspired by Pokémon BW2 Unova League Courtyard × Indigo Plateau Grand Cathedral:
	## Dark polished obsidian-marble & carved-bronze monumental hall, glowing Ammonite League Seal,
	## 4 distinct Elemental Council Portal Shrines, towering Starlit Clerestory Lancets, and a
	## translucent Storm-Glass Observatory Lift Spire ascending toward the Prime Sovereign Summit!
	var pal := _palette()
	var hub_floor := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#586078"), Vector3(5.6, 4.2, 1.0), 0.52, true)
	var hub_wall := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#464D64"), Vector3(4.5, 2.4, 1.0), 0.72, true)
	var hub_dado := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#363B50"), Vector3(4.5, 1.2, 1.0), 0.66, true)
	var fluted_col := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/pillar_fluted_petroglyph.png", Color("#888BA4"), Vector3(1.8, 2.6, 1.0), 0.62, true)
	var gold_inlay := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/floor_solar_ziggurat.png", Color("#D2A44C"), Vector3(2.8, 2.8, 1.0), 0.42, true)
	var brass: Material = pal["brass"] as Material
	var crimson_rug := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#94202C"), Vector3(2.0, 3.6, 1.0), 0.86, false)

	_build_monumental_hall_shell(stage, 11.5, 8.125, 4.65, hub_floor, hub_wall, brass, hub_dado, Color("#D8E6FF"), 1.02)

	# Starlit Twilight & Golden-Horizon Gothic Clerestory Lancet Windows along North Cathedral Wall!
	var lancet_mat := _make_window_mat("res://assets/tiles/legendary_shrines/skybox_polar_aurora_chasm.png", Color("#84D4FF"), 0.66)
	for wx: float in [-3.10, 0.0, 3.10]:
		var ww := 2.25 if wx == 0.0 else 1.72
		var wh := 2.85 if wx == 0.0 else 2.38
		HD2DEnvironment.add_box(stage, Vector3(ww + 0.26, wh + 0.24, 0.18), Vector3(wx, 2.62, -3.96), hub_dado)
		HD2DEnvironment.add_box(stage, Vector3(ww + 0.36, 0.14, 0.28), Vector3(wx, 1.22, -3.92), brass)
		HD2DEnvironment.add_box(stage, Vector3(ww + 0.36, 0.14, 0.28), Vector3(wx, 2.62 + wh * 0.5 + 0.06, -3.92), brass)
		HD2DEnvironment.add_quad_screen(stage, Vector2(ww, wh), Vector3(wx, 2.62, -3.86), lancet_mat)
		stage.add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(wx, 2.50, -2.65), 1.45, 4.3, Vector3(22.0, -10.0 if wx < 0.0 else (10.0 if wx > 0.0 else 0.0), 10.0), Color("#9CE0FF"), 0.10))

	# Grand Ammonite League Plaza Mosaic, Golden Radiating Tracks & Imperial Entrance Carpet!
	_add_cyl(stage, 2.75, 2.82, 0.024, 36, Vector3(0.0, 0.012, -0.60), gold_inlay, false)
	HD2DEnvironment.add_quad_screen(stage, Vector2(5.1, 5.1), Vector3(0.0, 0.028, -0.60), HD2DEnvironment.make_ammonite_plaza_mosaic_mat(), Vector3(-90.0, 0.0, 0.0))
	HD2DEnvironment.add_box(stage, Vector3(1.88, 0.024, 2.85), Vector3(0.0, 0.012, 2.55), gold_inlay, false)
	HD2DEnvironment.add_box(stage, Vector3(1.52, 0.030, 2.72), Vector3(0.0, 0.015, 2.55), crimson_rug, false)

	# Four Distinct Elemental Council Portal Shrines (1:1 with CHAMBER_SPECS!)
	var portals: Array[Dictionary] = [
		{ "id": "kaelen", "pos": Vector2(-112, -56), "col": Color("#FF6A24"), "pillar_tex": "res://assets/tiles/legendary_shrines/pillar_carved_basalt.png", "tint": Color("#644440") },
		{ "id": "lyra",   "pos": Vector2(-112, 32),  "col": Color("#46EC82"), "pillar_tex": "res://assets/tiles/bw2/mossy_cobble_hd2d.png",                  "tint": Color("#486654") },
		{ "id": "vance",  "pos": Vector2(112, -56),  "col": Color("#34E4FF"), "pillar_tex": "res://assets/tiles/bw2/lab_obsidian_deck.png",                  "tint": Color("#3E5470") },
		{ "id": "petra",  "pos": Vector2(112, 32),   "col": Color("#FFB838"), "pillar_tex": "res://assets/tiles/legendary_shrines/pillar_fluted_petroglyph.png","tint": Color("#7C6848") },
	]
	for pi in range(portals.size()):
		var pd := portals[pi]
		var p3 := _m(pd["pos"] as Vector2)
		var cleared := GameState != null and GameState.is_councilor_cleared(str(pd["id"]))
		var col: Color = Color("#FFE066") if cleared else (pd["col"] as Color)
		var shrine_stone := HD2DEnvironment.make_pixel_mat(str(pd["pillar_tex"]), pd["tint"] as Color, Vector3(1.8, 2.2, 1.0), 0.70, true)
		var pmat := HD2DEnvironment.make_emissive_mat(col, 0.96 if cleared else 0.84)
		# Glowing elemental floor conduit connecting central Ammonite Mosaic directly to each Shrine!
		var side_sign := -1.0 if p3.x < 0.0 else 1.0
		HD2DEnvironment.add_box(stage, Vector3(1.85, 0.024, 0.44), Vector3(p3.x - side_sign * 1.48, 0.012, p3.z), hub_dado, false)
		HD2DEnvironment.add_box(stage, Vector3(1.75, 0.032, 0.14), Vector3(p3.x - side_sign * 1.48, 0.016, p3.z), pmat, false)
		# Two-tier octagonal carved shrine plinth + glowing portal sigil pad
		_add_cyl(stage, 1.02, 1.14, 0.14, 16, p3 + Vector3(0.0, 0.07, 0.0), shrine_stone)
		_add_cyl(stage, 0.80, 0.86, 0.06, 16, p3 + Vector3(0.0, 0.17, 0.0), brass)
		_add_cyl(stage, 0.62, 0.62, 0.030, 16, p3 + Vector3(0.0, 0.215, 0.0), pmat, false)
		# Monumental twin carved elemental shrine pillars + gilded pediment arch
		for sx: float in [-0.78, 0.78]:
			HD2DEnvironment.add_box(stage, Vector3(0.38, 0.20, 0.38), p3 + Vector3(sx, 0.22, -0.18), brass)
			HD2DEnvironment.add_box(stage, Vector3(0.28, 2.24, 0.28), p3 + Vector3(sx, 1.32, -0.18), shrine_stone)
			HD2DEnvironment.add_box(stage, Vector3(0.38, 0.14, 0.38), p3 + Vector3(sx, 2.42, -0.18), brass)
		HD2DEnvironment.add_box(stage, Vector3(2.04, 0.22, 0.38), p3 + Vector3(0.0, 2.56, -0.18), brass)
		HD2DEnvironment.add_box(stage, Vector3(1.52, 0.16, 0.30), p3 + Vector3(0.0, 2.74, -0.18), shrine_stone)
		HD2DEnvironment.add_box(stage, Vector3(0.36, 0.22, 0.26), p3 + Vector3(0.0, 2.90, -0.18), pmat, false)
		# Hanging Ornate Era Crystal Lantern
		_add_cyl(stage, 0.028, 0.028, 0.44, 6, p3 + Vector3(0.0, 2.24, -0.16), brass)
		var lantern := Node3D.new()
		lantern.name = "EraCrystalLantern_%d" % pi
		lantern.position = p3 + Vector3(0.0, 1.62, -0.16)
		stage.add_child(lantern)
		_add_cyl(lantern, 0.08, 0.24, 0.14, 8, Vector3(0.0, 0.28, 0.0), brass)
		_add_cyl(lantern, 0.15, 0.22, 0.24, 6, Vector3(0.0, 0.10, 0.0), pmat, false)
		_add_cyl(lantern, 0.22, 0.10, 0.24, 6, Vector3(0.0, -0.12, 0.0), pmat, false)
		_add_cyl(lantern, 0.26, 0.26, 0.05, 8, Vector3(0.0, 0.0, 0.0), brass)
		_add_cyl(lantern, 0.16, 0.05, 0.12, 8, Vector3(0.0, -0.28, 0.0), brass)
		HD2DEnvironment.add_omni_glow(stage, p3 + Vector3(0.0, 1.65, 0.28), col, 1.25, 4.8)
		anims.append({ "kind": "bob_node", "node": lantern, "base_y": 1.62, "amp": 0.05, "speed": 2.4, "phase": float(pi) * 1.1 })

	# Central Storm-Glass Observatory Lift Spire (0, -24) with Translucent Energy Column & Concentric Halo Rings!
	var lift_p := _m(Vector2(0, -24))
	var unlocked := GameState != null and GameState.all_councilors_cleared()
	var lift_col := Color("#FFD048") if unlocked else Color("#3AD8FF")
	_add_cyl(stage, 1.38, 1.54, 0.22, 24, lift_p + Vector3(0.0, 0.11, 0.0), hub_dado)
	_add_cyl(stage, 1.12, 1.18, 0.10, 24, lift_p + Vector3(0.0, 0.26, 0.0), brass)
	var lift_mat := HD2DEnvironment.make_emissive_mat(lift_col, 0.92 if unlocked else 0.72)
	_add_cyl(stage, 0.92, 0.92, 0.04, 24, lift_p + Vector3(0.0, 0.32, 0.0), lift_mat, false)
	_add_cyl(stage, 0.56, 0.56, 0.048, 24, lift_p + Vector3(0.0, 0.325, 0.0), brass, false)
	_add_cyl(stage, 0.44, 0.44, 0.054, 24, lift_p + Vector3(0.0, 0.328, 0.0), lift_mat, false)
	# Translucent rising storm-glass energy shaft & 3 hollow Torus brass elevator halo rings!
	var shaft_glass := StandardMaterial3D.new()
	shaft_glass.albedo_color = Color(lift_col.r, lift_col.g, lift_col.b, 0.16 if unlocked else 0.11)
	shaft_glass.emission_enabled = true
	shaft_glass.emission = lift_col
	shaft_glass.emission_energy_multiplier = 0.44 if unlocked else 0.28
	shaft_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shaft_glass.roughness = 0.12
	_add_cyl(stage, 0.74, 0.74, 3.85, 20, lift_p + Vector3(0.0, 2.25, 0.0), shaft_glass, false)
	for ri in range(3):
		var ring_y := 1.40 + float(ri) * 1.12
		var ring_mi := MeshInstance3D.new()
		var rtm := TorusMesh.new()
		rtm.inner_radius = 0.78
		rtm.outer_radius = 0.90
		rtm.rings = 24
		ring_mi.mesh = rtm
		ring_mi.position = lift_p + Vector3(0.0, ring_y, 0.0)
		ring_mi.material_override = brass
		ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage.add_child(ring_mi)
		anims.append({ "kind": "bob_node", "node": ring_mi, "base_y": ring_y, "amp": 0.06, "speed": 2.2, "phase": float(ri) * 1.4 })
	anims.append({ "kind": "pulse_emissive", "mat": lift_mat, "base": 0.56 if unlocked else 0.44, "amp": 0.16, "speed": 3.2, "phase": 0.0 })
	HD2DEnvironment.add_omni_glow(stage, lift_p + Vector3(0.0, 1.75, 0.0), lift_col, 1.55, 6.2)

	# Soaring Cathedral Columns, Reception Kiosks (League Nurse & Quartermaster) & Monumental Braziers!
	for side: float in [-1.0, 1.0]:
		_add_cyl(stage, 0.30, 0.36, 4.45, 10, Vector3(side * 4.85, 2.225, -3.35), fluted_col)
		HD2DEnvironment.add_box(stage, Vector3(0.84, 0.18, 0.84), Vector3(side * 4.85, 0.09, -3.35), brass)
		HD2DEnvironment.add_box(stage, Vector3(0.84, 0.18, 0.84), Vector3(side * 4.85, 4.36, -3.35), brass)
		stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(side * 4.85, 0.0, 2.95), 1.00, true))
		stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(side * 1.62, 0.0, -3.28), 0.96, true))
		_add_framed_art(stage, Vector3(side * 5.56, 2.45, -0.45), Vector2(1.22, 0.86), "res://assets/interiors/dojo_honor_banner.png", pal, 90.0 if side < 0.0 else -90.0)
	# Compact Carved-Bronze League Reception Counters flanking South Entrance Carpet (Nurse West, Quartermaster East)
	var nurse_glow := HD2DEnvironment.make_emissive_mat(Color("#44E890"), 0.58)
	var mart_glow := HD2DEnvironment.make_emissive_mat(Color("#46C8FF"), 0.58)
	HD2DEnvironment.add_box(stage, Vector3(0.46, 0.64, 1.12), Vector3(-1.78, 0.32, 3.00), hub_dado)
	HD2DEnvironment.add_box(stage, Vector3(0.54, 0.08, 1.20), Vector3(-1.78, 0.66, 3.00), brass)
	HD2DEnvironment.add_box(stage, Vector3(0.06, 0.10, 0.88), Vector3(-1.53, 0.50, 3.00), nurse_glow, false)
	HD2DEnvironment.add_box(stage, Vector3(0.46, 0.64, 1.12), Vector3(1.78, 0.32, 3.00), hub_dado)
	HD2DEnvironment.add_box(stage, Vector3(0.54, 0.08, 1.20), Vector3(1.78, 0.66, 3.00), brass)
	HD2DEnvironment.add_box(stage, Vector3(0.06, 0.10, 0.88), Vector3(1.53, 0.50, 3.00), mart_glow, false)
	# Ceremonial Crimson-Gold North Heraldry Tapestries & Basalt Challenger Benches in SW/SE Foyer
	for side_b: float in [-1.0, 1.0]:
		HD2DEnvironment.add_box(stage, Vector3(0.76, 1.56, 0.06), Vector3(side_b * 3.85, 2.55, -3.76), pal["crimson"] as Material, false)
		HD2DEnvironment.add_box(stage, Vector3(0.84, 0.12, 0.10), Vector3(side_b * 3.85, 3.36, -3.75), brass, false)
		HD2DEnvironment.add_box(stage, Vector3(0.82, 0.08, 0.10), Vector3(side_b * 3.85, 1.76, -3.75), brass, false)
		HD2DEnvironment.add_box(stage, Vector3(0.50, 0.36, 1.30), Vector3(side_b * 5.20, 0.18, 1.40), hub_dado)
		HD2DEnvironment.add_box(stage, Vector3(0.56, 0.08, 1.38), Vector3(side_b * 5.20, 0.40, 1.40), pal["crimson"] as Material)
	var _u := extra_refs


# ==============================================================================
# 11. EPOCH COUNCIL CHAMBERS (4 COMPLETELY DISTINCT ELITE FOUR CHAMBERS!)
# ==============================================================================

static func _build_epoch_council_chamber(stage: Node3D, anims: Array[Dictionary], extra_refs: Dictionary) -> void:
	## Four unmistakable Pokémon Elite 4 architectural chambers (10.5m x 7.5m, Dais at (0, -56)):
	##  - Kaelen (Triassic Vanguard): Molten Volcanic Cathedral (Malva / Flint)
	##  - Lyra   (Jurassic Sylvan):   Bioluminescent Twilight Canopy Temple (Aaron / Caitlin)
	##  - Vance  (Cretaceous Tempest):Dark Storm-Glass Lightning Spire (Clemont / Marshal)
	##  - Petra  (Tectonic Archon):   Carved-Amber & Obsidian Monolith Vault (Bertha / Shauntal)
	var pal := _palette()
	var cid := str(extra_refs.get("councilor_id", "kaelen")).strip_edges().to_lower()
	match cid:
		"lyra":
			_build_council_chamber_lyra(stage, anims, pal)
		"vance":
			_build_council_chamber_vance(stage, anims, pal)
		"petra":
			_build_council_chamber_petra(stage, anims, pal)
		_:
			_build_council_chamber_kaelen(stage, anims, pal)


static func _build_council_chamber_kaelen(stage: Node3D, anims: Array[Dictionary], pal: Dictionary) -> void:
	## ELITE 4 #1: COUNCILOR KAELEN — MOLTEN VOLCANIC CATHEDRAL!
	var magma_floor := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#6A524C"), Vector3(4.6, 3.8, 1.0), 0.82, true)
	var caldera_wall := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#5C423E"), Vector3(4.5, 2.2, 1.0), 0.88, true)
	var pillar_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/pillar_fluted_petroglyph.png", Color("#86685E"), Vector3(1.8, 2.4, 1.0), 0.82, true)
	var lava_lake := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/magma_lake_seamless.png", Color("#FF6A20"), Vector3(3.6, 4.4, 1.0), 0.32, false, Color("#E84A12"), 0.80, false)
	var lava_fall := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/lava_cascade_flow.png", Color("#FF7C26"), Vector3(1.2, 2.2, 1.0), 0.28, false, Color("#E85414"), 0.74, false)
	var brass: Material = pal["brass"] as Material
	var flame_ring := HD2DEnvironment.make_emissive_mat(Color("#F0681E"), 0.62)

	_build_monumental_hall_shell(stage, 10.5, 7.5, 4.40, magma_floor, caldera_wall, brass, pillar_mat, Color("#FFB87C"), 0.98, false)
	# Sunken glowing magma moat beneath carved obsidian causeway & north battle terrace!
	HD2DEnvironment.add_box(stage, Vector3(10.8, 0.24, 7.8), Vector3(0.0, -0.44, 0.0), lava_lake, false)
	HD2DEnvironment.add_box(stage, Vector3(10.6, 0.46, 1.95), Vector3(0.0, -0.23, 2.85), magma_floor)
	HD2DEnvironment.add_box(stage, Vector3(3.15, 0.46, 5.40), Vector3(0.0, -0.23, -0.15), magma_floor)
	HD2DEnvironment.add_box(stage, Vector3(10.6, 0.46, 2.45), Vector3(0.0, -0.23, -2.55), magma_floor)
	for sx: float in [-1.62, 1.62]:
		HD2DEnvironment.add_box(stage, Vector3(0.16, 0.14, 3.30), Vector3(sx, 0.07, 0.25), brass)
	anims.append({ "kind": "pulse_emissive", "mat": lava_lake, "base": 1.05, "amp": 0.24, "speed": 2.4, "phase": 0.0 })

	# Stepped Volcanic Dais for Kaelen at (0, -56) -> Z = -1.75m, Y = 0.34m
	var dais_p := _m(Vector2(0, -56))
	_add_cyl(stage, 1.66, 1.84, 0.24, 16, dais_p + Vector3(0.0, 0.12, 0.0), pillar_mat)
	_add_cyl(stage, 1.38, 1.44, 0.09, 16, dais_p + Vector3(0.0, 0.285, 0.0), brass)
	_add_cyl(stage, 1.16, 1.16, 0.03, 16, dais_p + Vector3(0.0, 0.34, 0.0), flame_ring, false)
	_add_cyl(stage, 0.94, 0.94, 0.036, 16, dais_p + Vector3(0.0, 0.344, 0.0), magma_floor, false)
	anims.append({ "kind": "pulse_emissive", "mat": flame_ring, "base": 1.18, "amp": 0.30, "speed": 3.4, "phase": 0.0 })
	HD2DEnvironment.add_omni_glow(stage, dais_p + Vector3(0.0, 1.65, 0.25), Color("#FF8832"), 1.55, 6.2)

	# Twin Cascading Lava Falls on North Wall, Volcanic Pillars & Blazing Braziers!
	for side: float in [-1.0, 1.0]:
		HD2DEnvironment.add_box(stage, Vector3(1.48, 3.65, 0.24), Vector3(side * 2.95, 1.92, -3.62), pillar_mat)
		HD2DEnvironment.add_quad_screen(stage, Vector2(0.96, 3.40), Vector3(side * 2.95, 1.90, -3.48), lava_fall)
		HD2DEnvironment.add_omni_glow(stage, Vector3(side * 2.95, 1.65, -2.85), Color("#FF7024"), 1.25, 5.0)
		for cz: float in [-2.35, 2.25]:
			_add_cyl(stage, 0.30, 0.36, 4.10, 8, Vector3(side * 4.25, 2.05, cz), pillar_mat)
			HD2DEnvironment.add_box(stage, Vector3(0.84, 0.18, 0.84), Vector3(side * 4.25, 0.09, cz), brass)
		stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(side * 2.45, 0.0, -1.75), 1.06, true))
		stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(side * 2.25, 0.0, 2.25), 0.98, true))
	_add_framed_art(stage, Vector3(0.0, 2.58, -3.56), Vector2(1.52, 1.00), "res://assets/interiors/posters/poster_triassic_volcano.png", pal)


static func _build_council_chamber_lyra(stage: Node3D, anims: Array[Dictionary], pal: Dictionary) -> void:
	## ELITE 4 #2: COUNCILOR LYRA — BIOLUMINESCENT TWILIGHT CANOPY SANCTUARY!
	var mossy_floor := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/mossy_cobble_hd2d.png", Color("#6E8E78"), Vector3(4.5, 3.6, 1.0), 0.86, true)
	var canopy_wall := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/mossy_cobble_hd2d.png", Color("#446456"), Vector3(4.5, 2.2, 1.0), 0.90, true)
	var wood_dado := HD2DEnvironment.make_interior_wood_mat(Color("#4E3A26"), Vector3(4.0, 1.2, 1.0))
	var pool_water := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/water_bw2.png", Color("#1F7A5E"), Vector3(3.2, 4.2, 1.0), 0.20, false, Color("#24C878"), 0.42, false)
	var spore_glow := HD2DEnvironment.make_emissive_mat(Color("#3EE082"), 0.56)
	var brass: Material = pal["brass"] as Material

	_build_monumental_hall_shell(stage, 10.5, 7.5, 4.40, mossy_floor, canopy_wall, brass, wood_dado, Color("#A4F8C4"), 0.96, false)
	# Twin glowing bioluminescent reflection pools flanking a lush mossy stone walkway!
	HD2DEnvironment.add_box(stage, Vector3(10.8, 0.24, 7.8), Vector3(0.0, -0.34, 0.0), pool_water, false)
	HD2DEnvironment.add_box(stage, Vector3(10.6, 0.34, 1.95), Vector3(0.0, -0.17, 2.85), mossy_floor)
	HD2DEnvironment.add_box(stage, Vector3(3.20, 0.34, 5.40), Vector3(0.0, -0.17, -0.15), mossy_floor)
	HD2DEnvironment.add_box(stage, Vector3(10.6, 0.34, 2.45), Vector3(0.0, -0.17, -2.55), mossy_floor)
	for sx: float in [-1.64, 1.64]:
		HD2DEnvironment.add_box(stage, Vector3(0.14, 0.10, 3.30), Vector3(sx, 0.05, 0.25), brass)
	anims.append({ "kind": "pulse_emissive", "mat": pool_water, "base": 0.50, "amp": 0.16, "speed": 2.2, "phase": 0.0 })

	# Living Timber & Amber-Root Dais for Lyra at (0, -56)
	var dais_p := _m(Vector2(0, -56))
	_add_cyl(stage, 1.66, 1.84, 0.24, 20, dais_p + Vector3(0.0, 0.12, 0.0), wood_dado)
	_add_cyl(stage, 1.38, 1.44, 0.09, 20, dais_p + Vector3(0.0, 0.285, 0.0), brass)
	_add_cyl(stage, 1.16, 1.16, 0.03, 20, dais_p + Vector3(0.0, 0.34, 0.0), spore_glow, false)
	_add_cyl(stage, 0.94, 0.94, 0.036, 20, dais_p + Vector3(0.0, 0.344, 0.0), mossy_floor, false)
	anims.append({ "kind": "pulse_emissive", "mat": spore_glow, "base": 1.05, "amp": 0.26, "speed": 3.0, "phase": 0.0 })
	HD2DEnvironment.add_omni_glow(stage, dais_p + Vector3(0.0, 1.65, 0.25), Color("#62F8A0"), 1.45, 6.2)

	# Arched Twilight Canopy Conservatory Windows, Prehistoric Cycads & Floating Spore Lanterns!
	var canopy_win := _make_window_mat("res://assets/interiors/posters/poster_jurassic_canopy.png", Color("#64F0A4"), 0.62)
	for side: float in [-1.0, 1.0]:
		HD2DEnvironment.add_box(stage, Vector3(2.10, 2.38, 0.18), Vector3(side * 2.85, 2.52, -3.60), wood_dado)
		HD2DEnvironment.add_box(stage, Vector3(2.22, 0.12, 0.24), Vector3(side * 2.85, 1.32, -3.56), brass)
		HD2DEnvironment.add_quad_screen(stage, Vector2(1.86, 2.12), Vector3(side * 2.85, 2.52, -3.50), canopy_win)
		stage.add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(side * 2.85, 2.35, -2.50), 1.45, 4.0, Vector3(22.0, -8.0 if side < 0.0 else 8.0, 10.0), Color("#7CF8B8"), 0.12))
		stage.add_child(HD2DEnvironment.build_hd2d_tree("cycad", Vector3(side * 4.35, 0.0, -2.55), 0.96, 1 if side < 0.0 else 2))
		stage.add_child(HD2DEnvironment.build_hd2d_tree("cycad", Vector3(side * 4.45, 0.0, 2.35), 0.88, 3 if side < 0.0 else 4))
		stage.add_child(HD2DEnvironment.build_flower_bed(Vector3(side * 2.60, 0.02, -2.45), Vector2(1.5, 0.9)))
		for lz: float in [-1.10, 1.50]:
			_add_cyl(stage, 0.12, 0.15, 1.05, 8, Vector3(side * 1.95, 0.525, lz), wood_dado)
			var sp_orb := _add_cyl(stage, 0.20, 0.14, 0.28, 8, Vector3(side * 1.95, 1.20, lz), spore_glow, false)
			anims.append({ "kind": "bob_node", "node": sp_orb, "base_y": 1.20, "amp": 0.04, "speed": 2.8, "phase": lz + side })
			HD2DEnvironment.add_omni_glow(stage, Vector3(side * 1.95, 1.32, lz), Color("#6CFCA8"), 0.95, 4.2)
	_add_framed_art(stage, Vector3(0.0, 2.58, -3.56), Vector2(1.42, 0.94), "res://assets/interiors/posters/poster_jurassic_canopy.png", pal)


static func _build_council_chamber_vance(stage: Node3D, anims: Array[Dictionary], pal: Dictionary) -> void:
	## ELITE 4 #3: COUNCILOR VANCE — DARK STORM-GLASS LIGHTNING SPIRE!
	var storm_floor := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#4C5E7E"), Vector3(5.2, 3.8, 1.0), 0.50, true)
	var spire_wall := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#3E4E6E"), Vector3(4.5, 2.2, 1.0), 0.66, true)
	var steel_dado := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#2D3B56"), Vector3(4.0, 1.2, 1.0), 0.52, true)
	var copper := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.80, 0.46, 0.26), Vector3(2.0, 2.0, 1.0), 0.36, true, Color.BLACK, 0.0, false)
	copper.metallic = 0.46
	var cyan_arc := HD2DEnvironment.make_emissive_mat(Color("#22C4F4"), 0.58)
	var brass: Material = pal["brass"] as Material

	_build_monumental_hall_shell(stage, 10.5, 7.5, 4.50, storm_floor, spire_wall, brass, steel_dado, Color("#A4E6FF"), 1.02)

	# Luminous Cyan Storm-Circuit Floor Grid leading straight to Vance's Octagonal Storm-Core Dais!
	HD2DEnvironment.add_box(stage, Vector3(2.35, 0.024, 5.20), Vector3(0.0, 0.012, 0.70), steel_dado, false)
	for sx: float in [-1.02, 1.02]:
		HD2DEnvironment.add_box(stage, Vector3(0.10, 0.034, 5.00), Vector3(sx, 0.017, 0.70), cyan_arc, false)
	for bz: float in [-1.40, 0.45, 2.15]:
		HD2DEnvironment.add_box(stage, Vector3(7.6, 0.030, 0.09), Vector3(0.0, 0.015, bz), cyan_arc, false)
	anims.append({ "kind": "pulse_emissive", "mat": cyan_arc, "base": 1.15, "amp": 0.30, "speed": 4.0, "phase": 0.0 })

	# Octagonal Storm-Core Dais for Vance at (0, -56)
	var dais_p := _m(Vector2(0, -56))
	_add_cyl(stage, 1.68, 1.86, 0.24, 8, dais_p + Vector3(0.0, 0.12, 0.0), steel_dado)
	_add_cyl(stage, 1.40, 1.46, 0.09, 8, dais_p + Vector3(0.0, 0.285, 0.0), copper)
	_add_cyl(stage, 1.18, 1.18, 0.03, 8, dais_p + Vector3(0.0, 0.34, 0.0), cyan_arc, false)
	_add_cyl(stage, 0.94, 0.94, 0.036, 8, dais_p + Vector3(0.0, 0.344, 0.0), storm_floor, false)
	HD2DEnvironment.add_omni_glow(stage, dais_p + Vector3(0.0, 1.70, 0.25), Color("#46ECFF"), 1.55, 6.4)

	# Towering Storm-Glass Gothic Lancets & 6 Copper Tesla Conductor Spires!
	var storm_win := _make_window_mat("res://assets/tiles/legendary_shrines/skybox_polar_aurora_chasm.png", Color("#54E4FF"), 0.78)
	for wx: float in [-2.95, 0.0, 2.95]:
		var ww := 2.15 if wx == 0.0 else 1.75
		HD2DEnvironment.add_box(stage, Vector3(ww + 0.22, 2.55, 0.16), Vector3(wx, 2.56, -3.60), steel_dado)
		HD2DEnvironment.add_box(stage, Vector3(ww + 0.30, 0.12, 0.24), Vector3(wx, 1.28, -3.56), brass)
		HD2DEnvironment.add_quad_screen(stage, Vector2(ww, 2.28), Vector3(wx, 2.56, -3.50), storm_win)
		stage.add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(wx, 2.35, -2.50), 1.35, 4.1, Vector3(22.0, -8.0 if wx < 0.0 else (8.0 if wx > 0.0 else 0.0), 10.0), Color("#7CEEFF"), 0.12))
	for side: float in [-1.0, 1.0]:
		for ci in range(3):
			var cz := -1.85 + float(ci) * 1.95
			var cp := Vector3(side * 3.75, 0.0, cz)
			HD2DEnvironment.add_box(stage, Vector3(0.92, 0.26, 0.92), cp + Vector3(0.0, 0.13, 0.0), steel_dado)
			_add_cyl(stage, 0.24, 0.30, 1.95, 10, cp + Vector3(0.0, 1.20, 0.0), copper)
			for ry: float in [0.78, 1.28, 1.78]:
				_add_cyl(stage, 0.42, 0.42, 0.08, 12, cp + Vector3(0.0, ry, 0.0), brass)
			var orb := _add_cyl(stage, 0.22, 0.22, 0.32, 10, cp + Vector3(0.0, 2.40, 0.0), cyan_arc, false)
			anims.append({ "kind": "bob_node", "node": orb, "base_y": 2.40, "amp": 0.05, "speed": 4.4, "phase": float(ci) + side })
			HD2DEnvironment.add_omni_glow(stage, cp + Vector3(0.0, 2.42, 0.0), Color("#46ECFF"), 0.95, 4.2)


static func _build_council_chamber_petra(stage: Node3D, anims: Array[Dictionary], pal: Dictionary) -> void:
	## ELITE 4 #4: COUNCILOR PETRA — CARVED-AMBER & OBSIDIAN MONOLITH VAULT!
	var vault_floor := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#6C5E52"), Vector3(4.8, 3.6, 1.0), 0.66, true)
	var gold_zigg := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/floor_solar_ziggurat.png", Color("#D8AA4C"), Vector3(2.8, 3.4, 1.0), 0.44, true)
	var monolith_wall := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#584C44"), Vector3(4.5, 2.2, 1.0), 0.78, true)
	var petroglyph_col := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/pillar_fluted_petroglyph.png", Color("#94806A"), Vector3(1.8, 2.4, 1.0), 0.66, true)
	var amber_rune := HD2DEnvironment.make_emissive_mat(Color("#F0A82C"), 0.58)
	var brass: Material = pal["brass"] as Material

	_build_monumental_hall_shell(stage, 10.5, 7.5, 4.50, vault_floor, monolith_wall, brass, petroglyph_col, Color("#FFE4A8"), 1.00)

	# Carved Solar-Amber Promenade & Geometric Fossil Medallions!
	HD2DEnvironment.add_box(stage, Vector3(2.45, 0.024, 5.20), Vector3(0.0, 0.012, 0.70), gold_zigg, false)
	HD2DEnvironment.add_box(stage, Vector3(1.85, 0.030, 5.00), Vector3(0.0, 0.015, 0.70), vault_floor, false)
	for sx: float in [-1.18, 1.18]:
		HD2DEnvironment.add_box(stage, Vector3(0.09, 0.034, 4.90), Vector3(sx, 0.017, 0.70), amber_rune, false)
	anims.append({ "kind": "pulse_emissive", "mat": amber_rune, "base": 1.12, "amp": 0.28, "speed": 2.8, "phase": 0.0 })

	# Grand Terraced Obsidian-Gold Archon Dais for Petra at (0, -56)
	var dais_p := _m(Vector2(0, -56))
	HD2DEnvironment.add_box(stage, Vector3(4.15, 0.16, 2.55), dais_p + Vector3(0.0, 0.08, 0.0), petroglyph_col)
	_add_cyl(stage, 1.52, 1.66, 0.18, 12, dais_p + Vector3(0.0, 0.25, 0.0), brass)
	_add_cyl(stage, 1.24, 1.24, 0.03, 12, dais_p + Vector3(0.0, 0.34, 0.0), amber_rune, false)
	_add_cyl(stage, 0.98, 0.98, 0.036, 12, dais_p + Vector3(0.0, 0.344, 0.0), gold_zigg, false)
	HD2DEnvironment.add_omni_glow(stage, dais_p + Vector3(0.0, 1.72, 0.25), Color("#FFC64A"), 1.55, 6.4)

	# Four Hovering Golden Rune-Stone Monolith Obelisks & Twin Petroglyph Columns!
	var ob_pts: Array[Vector3] = [
		Vector3(-3.35, 0.0, -1.65), Vector3(3.35, 0.0, -1.65),
		Vector3(-3.35, 0.0, 1.45),  Vector3(3.35, 0.0, 1.45),
	]
	for oi in range(ob_pts.size()):
		var op := ob_pts[oi]
		HD2DEnvironment.add_box(stage, Vector3(0.96, 0.36, 0.96), op + Vector3(0.0, 0.18, 0.0), petroglyph_col)
		HD2DEnvironment.add_box(stage, Vector3(1.04, 0.08, 1.04), op + Vector3(0.0, 0.40, 0.0), brass)
		var ob := Node3D.new()
		ob.position = op + Vector3(0.0, 1.42, 0.0)
		stage.add_child(ob)
		_add_cyl(ob, 0.16, 0.34, 1.38, 4, Vector3.ZERO, petroglyph_col)
		_add_cyl(ob, 0.24, 0.24, 0.12, 4, Vector3(0.0, 0.0, 0.0), amber_rune, false)
		_add_cyl(ob, 0.06, 0.18, 0.32, 4, Vector3(0.0, 0.85, 0.0), amber_rune, false)
		anims.append({ "kind": "spin_bob", "node": ob, "base_y": 1.42, "amp": 0.07, "speed": 2.2, "rot_speed": 0.45, "phase": float(oi) * 1.2 })
		HD2DEnvironment.add_omni_glow(stage, op + Vector3(0.0, 1.65, 0.0), Color("#FFC044"), 1.05, 4.4)
	for side: float in [-1.0, 1.0]:
		stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(side * 2.15, 0.0, -1.75), 1.04, true))
		stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(side * 2.15, 0.0, 1.95), 0.96, true))
		stage.add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(side * 2.25, 2.55, -2.35), 1.40, 4.2, Vector3(22.0, -8.0 if side < 0.0 else 8.0, 10.0), Color("#FFE088"), 0.12))
	# Monumental Carved Gold-Basalt Relic Relief behind Petra
	HD2DEnvironment.add_box(stage, Vector3(2.35, 2.35, 0.20), Vector3(0.0, 2.48, -3.56), petroglyph_col)
	HD2DEnvironment.add_box(stage, Vector3(2.48, 0.14, 0.26), Vector3(0.0, 3.68, -3.52), brass)
	HD2DEnvironment.add_box(stage, Vector3(0.84, 0.84, 0.16), Vector3(0.0, 2.52, -3.44), amber_rune, false, Vector3(0.0, 0.0, 45.0))
	_add_framed_art(stage, Vector3(-3.65, 2.40, -3.56), Vector2(1.12, 0.82), "res://assets/interiors/posters/poster_lab_fossils.png", pal)
	_add_framed_art(stage, Vector3(3.65, 2.40, -3.56), Vector2(1.12, 0.82), "res://assets/interiors/dojo_honor_banner.png", pal)


# ==============================================================================
# 12. APEX OBSERVATORY SUMMIT (368 x 272 -> 11.5m x 8.5m) — CHAMPION CATHEDRAL!
# ==============================================================================

static func _build_apex_observatory(stage: Node3D, anims: Array[Dictionary], extra_refs: Dictionary) -> void:
	## Inspired by Cynthia's Sinnoh Hall × Iris's Unova Starlit Summit × Steven's Marble Dais:
	## Dark polished obsidian & gold-veined celestial marble floor, panoramic Triple-Arch Starlit
	## Aurora & Golden Horizon Storm-Glass Dome behind Champion Vex, smoking dual-ringed Prime
	## Sovereign Battle Arena, rotating Brass Astrolabe Armillary Columns, and royal Champion braziers!
	var pal := _palette()
	var star_marble := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#565E7E"), Vector3(5.8, 4.4, 1.0), 0.44, true)
	var gold_compass := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/floor_solar_ziggurat.png", Color("#DCAC50"), Vector3(3.2, 3.2, 1.0), 0.38, true)
	var cath_wall := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#464C68"), Vector3(4.5, 2.4, 1.0), 0.68, true)
	var cath_dado := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#363C54"), Vector3(4.5, 1.2, 1.0), 0.62, true)
	var fluted_col := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/pillar_fluted_petroglyph.png", Color("#8C90B0"), Vector3(1.8, 2.6, 1.0), 0.56, true)
	var crimson_royal := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#982230"), Vector3(2.0, 3.8, 1.0), 0.84, false)
	var brass: Material = pal["brass"] as Material
	var gold_glow := HD2DEnvironment.make_emissive_mat(Color("#F0AE30"), 0.62)
	var cyan_glow := HD2DEnvironment.make_emissive_mat(Color("#28C8F4"), 0.56)

	_build_monumental_hall_shell(stage, 11.5, 8.5, 4.85, star_marble, cath_wall, brass, cath_dado, Color("#FFE4B4"), 1.06)

	# Full-Width Panoramic Triple-Arch Starlit Aurora & Golden Celestial Dome Windows!
	var star_sky := _make_window_mat("res://assets/tiles/legendary_shrines/skybox_polar_aurora_chasm.png", Color("#A4DCFF"), 0.86)
	var sunset_rim := _make_window_mat("res://assets/interiors/lab_sunset_window.png", Color("#FFD074"), 0.72)
	for wx: float in [-3.30, 0.0, 3.30]:
		var w_span := 3.15 if wx == 0.0 else 2.55
		var w_h := 3.05 if wx == 0.0 else 2.65
		HD2DEnvironment.add_box(stage, Vector3(w_span + 0.28, w_h + 0.24, 0.18), Vector3(wx, 2.68, -4.16), cath_dado)
		HD2DEnvironment.add_box(stage, Vector3(w_span + 0.38, 0.14, 0.28), Vector3(wx, 1.12, -4.10), brass)
		HD2DEnvironment.add_box(stage, Vector3(w_span + 0.38, 0.16, 0.28), Vector3(wx, 2.68 + w_h * 0.5 + 0.06, -4.10), brass)
		HD2DEnvironment.add_quad_screen(stage, Vector2(w_span, w_h), Vector3(wx, 2.68, -4.05), star_sky)
		# Golden celestial horizon glow band across lower third of panoramic window
		HD2DEnvironment.add_quad_screen(stage, Vector2(w_span, w_h * 0.28), Vector3(wx, 1.62, -4.03), sunset_rim)
		stage.add_child(HD2DEnvironment.build_volumetric_light_shaft(
			Vector3(wx, 2.55, -2.75), 1.75, 4.5, Vector3(22.0, -10.0 if wx < 0.0 else (10.0 if wx > 0.0 else 0.0), 10.0), Color("#FFE2A6") if wx == 0.0 else Color("#A6E4FF"), 0.13
		))

	# Grand Ceremonial Approach Carpet & Golden Star-Compass Inlays
	HD2DEnvironment.add_box(stage, Vector3(2.04, 0.022, 3.10), Vector3(0.0, 0.011, 2.65), gold_compass, false)
	HD2DEnvironment.add_box(stage, Vector3(1.56, 0.030, 2.96), Vector3(0.0, 0.015, 2.65), crimson_royal, false)
	# Elevated Golden Overlook Step beneath Champion Vex (0, -96 -> Z = -3.00m)
	HD2DEnvironment.add_box(stage, Vector3(3.85, 0.08, 1.35), Vector3(0.0, 0.04, -3.05), gold_compass, false)
	HD2DEnvironment.add_box(stage, Vector3(3.55, 0.09, 1.12), Vector3(0.0, 0.045, -3.05), star_marble, false)

	# Grand Circular Scorched Prime Sovereign Champion Battle Ring (0, -18) + Dual Gold/Cyan Rings & Rising Smoke!
	var arena_c := _m(Vector2(0, -18))
	_add_cyl(stage, 2.62, 2.72, 0.04, 36, arena_c + Vector3(0.0, 0.02, 0.0), gold_compass, false)
	_add_cyl(stage, 2.40, 2.44, 0.05, 36, arena_c + Vector3(0.0, 0.025, 0.0), cath_dado, false)
	_add_cyl(stage, 1.88, 1.88, 0.064, 36, arena_c + Vector3(0.0, 0.032, 0.0), gold_glow, false)
	_add_cyl(stage, 1.74, 1.74, 0.070, 36, arena_c + Vector3(0.0, 0.035, 0.0), star_marble, false)
	_add_cyl(stage, 1.18, 1.18, 0.076, 32, arena_c + Vector3(0.0, 0.038, 0.0), cyan_glow, false)
	_add_cyl(stage, 1.06, 1.06, 0.082, 32, arena_c + Vector3(0.0, 0.041, 0.0), cath_dado, false)
	anims.append({ "kind": "pulse_emissive", "mat": gold_glow, "base": 0.58, "amp": 0.16, "speed": 2.8, "phase": 0.0 })
	anims.append({ "kind": "pulse_emissive", "mat": cyan_glow, "base": 0.52, "amp": 0.14, "speed": 3.4, "phase": 1.1 })
	var smoke := HD2DEnvironment.build_chimney_smoke_gpu(arena_c + Vector3(0.0, 0.20, 0.0), 0.98, true)
	stage.add_child(smoke)
	HD2DEnvironment.add_omni_glow(stage, arena_c + Vector3(0.0, 1.85, 0.0), Color("#FFD878"), 1.35, 6.8)

	# Flanking Brass Astrolabe Armillary Columns + 4 Monumental Champion Braziers!
	for side: float in [-1.0, 1.0]:
		var col_p := Vector3(side * 4.55, 0.0, -2.55)
		_add_cyl(stage, 0.32, 0.40, 3.05, 12, col_p + Vector3(0.0, 1.525, 0.0), fluted_col)
		HD2DEnvironment.add_box(stage, Vector3(0.92, 0.20, 0.92), col_p + Vector3(0.0, 0.10, 0.0), brass)
		HD2DEnvironment.add_box(stage, Vector3(0.84, 0.16, 0.84), col_p + Vector3(0.0, 3.08, 0.0), brass)
		# Rotating Hollow Torus Brass Astrolabe Armillary Sphere atop each Column!
		var astro := Node3D.new()
		astro.position = col_p + Vector3(0.0, 3.72, 0.0)
		stage.add_child(astro)
		for rot_a: Vector3 in [Vector3(28.0, 0.0, 22.0), Vector3(-34.0, 45.0, -26.0)]:
			var r_mi := MeshInstance3D.new()
			var atm := TorusMesh.new()
			atm.inner_radius = 0.38
			atm.outer_radius = 0.46
			atm.rings = 20
			r_mi.mesh = atm
			r_mi.rotation_degrees = rot_a
			r_mi.material_override = brass
			r_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			astro.add_child(r_mi)
		_add_cyl(astro, 0.14, 0.14, 0.24, 8, Vector3.ZERO, gold_glow, false)
		anims.append({ "kind": "spin_bob", "node": astro, "base_y": 3.72, "amp": 0.04, "speed": 1.8, "rot_speed": 0.65, "phase": side })
		# Second pair of fluted columns flanking south corners
		_add_cyl(stage, 0.28, 0.34, 4.35, 12, Vector3(side * 4.95, 2.175, 2.25), fluted_col)
		HD2DEnvironment.add_box(stage, Vector3(0.82, 0.18, 0.82), Vector3(side * 4.95, 0.09, 2.25), brass)
		# 4 Royal Champion Braziers
		stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(side * 3.25, 0.0, -2.65), 1.08, true))
		stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(side * 3.15, 0.0, 2.05), 1.00, true))
		_add_framed_art(stage, Vector3(side * 5.56, 2.55, -0.35), Vector2(1.24, 0.88), "res://assets/interiors/dojo_honor_banner.png", pal, 90.0 if side < 0.0 else -90.0)
	var _u := extra_refs


# ==============================================================================
# 13. HIDDEN GROTTO ("AMBER HOLLOWS": 240 x 176 -> 7.5m x 5.5m) — OVERWORLD-GRADE!
# ==============================================================================

static func _build_hidden_grotto(stage: Node3D, anims: Array[Dictionary], extra_refs: Dictionary) -> void:
	var pal := _palette()
	var era := str(extra_refs.get("era", "Triassic"))
	var floor_tex := "res://assets/tiles/bw2/lush_grass_hd2d.png"
	var floor_tint := Color("#6E9460")
	var beam_col := Color("#FFE294")
	var tree_style := "cycad"
	if era == "Triassic":
		floor_tint = Color("#867B52")
		beam_col = Color("#FFCA74")
	elif era == "Cretaceous":
		floor_tint = Color("#5C7E8A")
		beam_col = Color("#7EE8FF")
		tree_style = "pine"

	var ground_mat := HD2DEnvironment.make_pixel_mat(floor_tex, floor_tint, Vector3(6.5, 4.8, 1.0), 0.92, true)
	HD2DEnvironment.add_box(stage, Vector3(9.4, 0.26, 7.2), Vector3(0.0, -0.13, 0.0), ground_mat)

	# Organic Mossy Basalt Cliff Amphitheater Perimeter + Overhanging Cycads & Amber Veins
	var cliff_pts: Array[Vector3] = [
		Vector3(-3.8, 0.0, -2.85), Vector3(-2.1, 0.0, -3.05), Vector3(0.0, 0.0, -3.15),
		Vector3(2.1, 0.0, -3.05),  Vector3(3.8, 0.0, -2.85),
		Vector3(-4.15, 0.0, -1.1), Vector3(-4.20, 0.0, 0.95), Vector3(-3.85, 0.0, 2.35),
		Vector3(4.15, 0.0, -1.1),  Vector3(4.20, 0.0, 0.95),  Vector3(3.85, 0.0, 2.35),
	]
	for ci in range(cliff_pts.size()):
		stage.add_child(HD2DEnvironment.build_hex_basalt_cluster(cliff_pts[ci], 1.15 + float(ci % 2) * 0.22, ci % 2 == 0))
	for tp: Vector3 in [Vector3(-3.4, 0.0, -2.5), Vector3(3.4, 0.0, -2.5), Vector3(-3.6, 0.0, 1.8), Vector3(3.6, 0.0, 1.8)]:
		stage.add_child(HD2DEnvironment.build_hd2d_tree(tree_style, tp, 0.86, int(absf(tp.x * 3.0))))
	for ac: Vector3 in [Vector3(-2.55, 0.0, -2.15), Vector3(2.55, 0.0, -2.15), Vector3(-2.95, 0.0, 0.75), Vector3(2.95, 0.0, 0.75)]:
		stage.add_child(HD2DEnvironment.build_amber_crystal_cluster(ac, 0.62, true))
	for fp: Vector3 in [Vector3(-2.2, 0.0, -1.2), Vector3(2.2, 0.0, -1.2), Vector3(-2.4, 0.0, 1.5), Vector3(2.4, 0.0, 1.5)]:
		_add_sprite_prop(stage, "res://assets/props/mesozoic_fern.png", fp, 0.74, true, fp.x > 0.0, 0.42)

	# Central Carved Mossy Stone Shrine Pedestal (0, -18) under Golden Canopy Sunbeam
	var ped_p := _m(Vector2(0, -18))
	_add_cyl(stage, 0.92, 1.06, 0.16, 18, ped_p + Vector3(0.0, 0.08, 0.0), pal["masonry"])
	_add_cyl(stage, 0.72, 0.78, 0.10, 18, ped_p + Vector3(0.0, 0.20, 0.0), pal["brass"])
	stage.add_child(HD2DEnvironment.build_volumetric_light_shaft(ped_p + Vector3(0.0, 2.05, 0.0), 1.48, 4.1, Vector3(16.0, 0.0, 12.0), beam_col, 0.16))
	HD2DEnvironment.add_omni_glow(stage, ped_p + Vector3(0.0, 1.35, 0.0), beam_col, 1.35, 5.2)

	# Live 3D Creature or Amber-Tech Cache synced directly to GrottoSpawnNode!
	var gstate: Dictionary = extra_refs.get("grotto_state", {}) as Dictionary
	var spawn_nd: Node = extra_refs.get("spawn_node", null) as Node
	var status := str(gstate.get("status", "empty")).strip_edges().to_lower()
	if status == "creature":
		var sp_id := str(gstate.get("payload_id", gstate.get("species_id", ""))).strip_edges().to_lower()
		if sp_id.is_empty() and spawn_nd is GrottoSpawnNode:
			sp_id = (spawn_nd as GrottoSpawnNode).payload_id.strip_edges().to_lower()
		var is_sh := bool(gstate.get("is_shiny", false))
		if not is_sh and spawn_nd is GrottoSpawnNode:
			is_sh = (spawn_nd as GrottoSpawnNode).is_shiny
		var ded_sh: Texture2D = ShinyVisuals.load_dedicated_shiny_texture(sp_id) if (is_sh and not sp_id.is_empty()) else null
		var ctex: Texture2D = ded_sh
		if ctex == null and not sp_id.is_empty():
			ctex = FusionSpriteBuilder._resolve_base_texture(sp_id)
		if ctex == null and not sp_id.is_empty():
			ctex = BW2SpriteAtlas.get_species_texture(sp_id)
		if ctex != null:
			var cbb := HD2DSpriteBillboard.new()
			cbb.name = "HD2DGrottoCreature"
			cbb.set_meta("grotto_species_id", sp_id)
			cbb.set_meta("grotto_is_shiny", is_sh)
			cbb.set_creature_texture(ctex, 1.15, false, true, sp_id)
			if is_sh and cbb.sprite != null:
				ShinyVisuals.apply_to_sprite_3d(cbb.sprite, sp_id, true, false)
			cbb.position = ped_p + Vector3(0.0, 0.26, 0.0)
			stage.add_child(cbb)
			anims.append({ "kind": "sync_visible_bob", "node": cbb, "source": spawn_nd, "base_y": 0.26, "amp": 0.06, "speed": 3.0 })
	elif status == "visible_item":
		var orb := _add_sprite_prop(stage, "res://assets/tiles/bw2/bw2_itemball.png", ped_p + Vector3(0.0, 0.28, 0.0), 0.48, true, false, 0.0)
		if orb != null:
			anims.append({ "kind": "sync_visible_bob", "node": orb, "source": spawn_nd, "base_y": 0.28, "amp": 0.04, "speed": 3.4 })


# ==============================================================================
# 14. OBSIDIAN SYNDICATE HEADQUARTERS (448 x 288 -> 14.0m x 9.0m)
# ==============================================================================

static func _build_obsidian_syndicate_hq(stage: Node3D, anims: Array[Dictionary]) -> void:
	## Grand HD-2D Villain Corporate Headquarters matching Amber Epoch's warm sandstone,
	## carved volcanic basalt, aged bronze & sunlit golden skyline aesthetic (ZERO boxy placeholders!):
	##  - Warm obsidian-slate marble lobby floor + ceremonial crimson-gold carpet runner
	##  - Panoramic triple-arch city skyline sunset windows casting warm golden shafts
	##  - North Executive Command Dais (low 0.66m sculpted desk, crimson Syndicate crest mural, twin braziers, bookshelves)
	##  - West Tactical War Room (animated glowing Kindle Isles Holo-Map Table + Encrypted Intel Terminal)
	##  - East Paleo-Tech R&D Wing (3 glowing amber containment cylinders + Emerald Recovery Med-Pod + Vault Chest)
	##  - South Corporate Reception Desk & AmberBox PC Terminal
	var pal := _palette()
	var obs_floor := HD2DEnvironment.make_pixel_mat("res://assets/interiors/lab_center_stone_tile.png", Color("#727686"), Vector3(6.5, 4.2, 1.0), 0.78, true)
	var obs_wall := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#5A5662"), Vector3(4.5, 2.2, 1.0), 0.88, true)
	var obs_dark := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#323440"), Vector3(2.4, 1.8, 1.0), 0.86, true)
	var crimson_cloth := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#98222B"), Vector3(1.5, 2.2, 1.0), 0.84, false)
	var crimson_glow := HD2DEnvironment.make_emissive_mat(Color("#E6443A"), 0.48)
	var amber_glow := HD2DEnvironment.make_emissive_mat(Color("#F0A830"), 0.46)
	var cyan_holo := HD2DEnvironment.make_emissive_mat(Color("#32B8D8"), 0.36)
	var emerald_med := HD2DEnvironment.make_emissive_mat(Color("#36C478"), 0.40)

	_build_warm_room_shell(stage, 14.0, 9.0, 4.40, pal, obs_floor, obs_wall, true, [], "res://assets/interiors/lab_sunset_window.png")

	# Panoramic Golden City-Skyline Windows along North Executive Wall (matching Valencius Lab warmth!)
	var sky_mat := _make_window_mat("res://assets/interiors/lab_sunset_window.png", Color("#FFD68C"), 0.72)
	for wx: float in [-4.55, -2.05, 2.05, 4.55]:
		HD2DEnvironment.add_box(stage, Vector3(1.92, 2.15, 0.14), Vector3(wx, 2.48, -4.40), pal["walnut"])
		HD2DEnvironment.add_box(stage, Vector3(2.04, 0.12, 0.24), Vector3(wx, 1.38, -4.34), pal["brass"])
		HD2DEnvironment.add_quad_screen(stage, Vector2(1.70, 1.92), Vector3(wx, 2.48, -4.31), sky_mat)
		stage.add_child(HD2DEnvironment.build_volumetric_light_shaft(
			Vector3(wx, 2.30, -3.10), 1.25, 3.8, Vector3(20.0, -8.0 if wx < 0.0 else 8.0, 10.0), Color("#FFE2A0"), 0.085
		))

	# Center North Wall Monumental Obsidian Syndicate Crest Relief + Flanking Crimson Banners!
	HD2DEnvironment.add_box(stage, Vector3(1.88, 2.24, 0.18), Vector3(0.0, 2.44, -4.38), obs_dark)
	HD2DEnvironment.add_box(stage, Vector3(1.96, 0.10, 0.22), Vector3(0.0, 3.58, -4.35), pal["brass"])
	HD2DEnvironment.add_box(stage, Vector3(1.96, 0.10, 0.22), Vector3(0.0, 1.30, -4.35), pal["brass"])
	var hq_crest_ring := _add_cyl(stage, 0.56, 0.56, 0.14, 8, Vector3(0.0, 2.46, -4.26), pal["brass"], false)
	hq_crest_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	HD2DEnvironment.add_box(stage, Vector3(0.54, 0.54, 0.16), Vector3(0.0, 2.46, -4.22), crimson_glow, false, Vector3(0.0, 0.0, 45.0))
	HD2DEnvironment.add_box(stage, Vector3(0.26, 0.26, 0.18), Vector3(0.0, 2.46, -4.20), amber_glow, false, Vector3(0.0, 0.0, 45.0))
	for side: float in [-1.0, 1.0]:
		HD2DEnvironment.add_box(stage, Vector3(0.56, 1.92, 0.06), Vector3(side * 3.30, 2.46, -4.32), crimson_cloth, false)
		HD2DEnvironment.add_box(stage, Vector3(0.64, 0.08, 0.10), Vector3(side * 3.30, 3.44, -4.30), pal["brass"], false)
		HD2DEnvironment.add_box(stage, Vector3(0.58, 0.10, 0.08), Vector3(side * 3.30, 1.54, -4.30), pal["brass"], false)

	# Ceremonial Crimson & Gold Runner Carpet + Wing Carpets
	_add_woven_rug(stage, Vector3(0.0, 0.015, 1.25), Vector2(2.25, 6.45), pal, "crimson")
	_add_woven_rug(stage, Vector3(-4.12, 0.014, 0.20), Vector2(3.60, 3.20), pal, "teal")
	_add_woven_rug(stage, Vector3(4.12, 0.014, 0.20), Vector2(3.60, 3.20), pal, "teal")

	# 1. North Executive Command Dais & Low 0.66m Sculpted Executive Desk (0, -58)
	var dais_c := _m(Vector2(0, -68))
	HD2DEnvironment.add_box(stage, Vector3(5.40, 0.14, 2.65), dais_c + Vector3(0.0, 0.07, 0.0), obs_dark)
	HD2DEnvironment.add_box(stage, Vector3(5.52, 0.04, 2.75), dais_c + Vector3(0.0, 0.15, 0.0), pal["brass"], false)
	var exec_p := _m(Vector2(0, -58))
	HD2DEnvironment.add_box(stage, Vector3(2.85, 0.66, 0.72), exec_p + Vector3(0.0, 0.33, 0.0), obs_dark)
	HD2DEnvironment.add_box(stage, Vector3(2.96, 0.08, 0.80), exec_p + Vector3(0.0, 0.67, 0.0), pal["brass"])
	HD2DEnvironment.add_box(stage, Vector3(0.92, 0.34, 0.06), exec_p + Vector3(0.0, 0.34, 0.37), crimson_cloth, false)
	# Executive Brass Banker's Lamp + Textured Pixel-Art Executive Data Monitor (zero flat unshaded shapes!)
	var hq_pc_mat := HD2DEnvironment.make_pc_screen_mat()
	HD2DEnvironment.add_box(stage, Vector3(0.56, 0.36, 0.08), exec_p + Vector3(0.86, 0.88, -0.06), pal["obsidian"], false, Vector3(-12.0, -16.0, 0.0))
	HD2DEnvironment.add_quad_screen(stage, Vector2(0.46, 0.28), exec_p + Vector3(0.86, 0.89, -0.01), hq_pc_mat, Vector3(-12.0, -16.0, 0.0))
	_add_brass_desk_lamp(stage, exec_p + Vector3(-0.96, 0.71, 0.0), pal, Color("#FFC85E"))
	# Twin Carved Basalt Braziers flanking the Executive Dais (-84, -64) & (84, -64)
	stage.add_child(HD2DEnvironment.build_3d_stone_brazier(_m(Vector2(-84, -64)), 0.96, true))
	stage.add_child(HD2DEnvironment.build_3d_stone_brazier(_m(Vector2(84, -64)), 0.96, true))

	# 2. West Tactical War Room — Textured Kindle Isles Tactical Map + Translucent Holo-Ring (-132, 6) & Intel Terminal (-188, -62)
	var map_p := _m(Vector2(-132, 6))
	HD2DEnvironment.add_box(stage, Vector3(2.15, 0.68, 1.24), map_p + Vector3(0.0, 0.34, 0.0), obs_dark)
	HD2DEnvironment.add_box(stage, Vector3(2.26, 0.08, 1.34), map_p + Vector3(0.0, 0.70, 0.0), pal["brass"])
	var tac_map_mat := HD2DEnvironment.make_world_map_mat()
	tac_map_mat.emission_enabled = true
	tac_map_mat.emission = Color("#34A8D8")
	tac_map_mat.emission_energy_multiplier = 0.28
	HD2DEnvironment.add_quad_screen(stage, Vector2(1.92, 1.04), map_p + Vector3(0.0, 0.752, 0.0), tac_map_mat, Vector3(-90.0, 0.0, 0.0))
	# Translucent glass holo-ring + faceted amber core floating cleanly above the detailed Kindle Isles map!
	var holo_glass := StandardMaterial3D.new()
	holo_glass.albedo_color = Color(0.24, 0.84, 1.0, 0.36)
	holo_glass.emission_enabled = true
	holo_glass.emission = Color("#46DCFF")
	holo_glass.emission_energy_multiplier = 0.65
	holo_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	holo_glass.roughness = 0.16
	var holo_piv := Node3D.new()
	holo_piv.name = "SyndicateHoloMapCore"
	holo_piv.position = map_p + Vector3(0.0, 1.02, 0.0)
	stage.add_child(holo_piv)
	_add_cyl(holo_piv, 0.56, 0.62, 0.04, 18, Vector3.ZERO, holo_glass, false)
	var holo_spire := HD2DEnvironment.build_amber_crystal_cluster(Vector3(0.0, -0.06, 0.0), 0.36, false)
	holo_piv.add_child(holo_spire)
	for n_pt in [Vector3(-0.46, 0.08, 0.18), Vector3(0.46, 0.08, -0.16), Vector3(0.08, 0.08, 0.30)]:
		_add_cyl(holo_piv, 0.045, 0.045, 0.12, 8, n_pt, crimson_glow, false)
	anims.append({ "kind": "spin_bob", "node": holo_piv, "base_y": 1.02, "amp": 0.04, "speed": 2.0, "rot_speed": 0.75, "phase": 0.3 })
	HD2DEnvironment.add_omni_glow(stage, map_p + Vector3(0.0, 1.35, 0.0), Color("#62E8FF"), 0.80, 4.2)
	# Encrypted Intel Terminal (-188, -62) with real CRT screen + Wall Art & Sconces
	_add_pc_terminal(stage, _m(Vector2(-188, -62)), pal, anims)
	_add_framed_art(stage, Vector3(-6.88, 2.20, -0.60), Vector2(1.42, 1.12), "res://assets/interiors/posters/poster_lab_fossils.png", pal, 90.0)
	_add_framed_art(stage, Vector3(-6.88, 2.20, 1.60), Vector2(1.42, 1.12), "res://assets/interiors/posters/poster_triassic_volcano.png", pal, 90.0)
	_add_wall_sconce(stage, Vector3(-6.88, 2.20, 0.50), 90.0, pal, Color("#FFAA4A"), true)

	# 3. East Paleo-Tech R&D Wing — 3 Translucent Cryo-Amber Containment Tubes (138, -64) with inner crystal cores & bronze struts!
	var tube_base := _m(Vector2(138, -64))
	HD2DEnvironment.add_box(stage, Vector3(2.26, 0.42, 0.72), tube_base + Vector3(0.0, 0.21, 0.0), obs_dark)
	HD2DEnvironment.add_box(stage, Vector3(2.34, 0.08, 0.78), tube_base + Vector3(0.0, 0.44, 0.0), pal["brass"])
	var tube_glass_amber := StandardMaterial3D.new()
	tube_glass_amber.albedo_color = Color(0.96, 0.74, 0.34, 0.28)
	tube_glass_amber.emission_enabled = true
	tube_glass_amber.emission = Color("#FFAE36")
	tube_glass_amber.emission_energy_multiplier = 0.28
	tube_glass_amber.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tube_glass_amber.roughness = 0.14
	var tube_glass_crimson := StandardMaterial3D.new()
	tube_glass_crimson.albedo_color = Color(0.94, 0.34, 0.32, 0.30)
	tube_glass_crimson.emission_enabled = true
	tube_glass_crimson.emission = Color("#E84238")
	tube_glass_crimson.emission_energy_multiplier = 0.32
	tube_glass_crimson.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tube_glass_crimson.roughness = 0.14
	for ti in range(3):
		var tx := -0.72 + float(ti) * 0.72
		_add_cyl(stage, 0.26, 0.28, 0.10, 12, tube_base + Vector3(tx, 0.52, 0.0), obs_dark)
		_add_cyl(stage, 0.23, 0.23, 1.26, 14, tube_base + Vector3(tx, 1.18, 0.0), tube_glass_amber if ti != 1 else tube_glass_crimson, false)
		# Internal glowing prehistoric fossil/amber specimen suspended inside each glass containment tube!
		var core_sp := _add_sprite_prop(stage, "res://assets/interiors/lab_amber_showcase_fossil.png", tube_base + Vector3(tx, 0.78, 0.0), 0.74, true, ti == 1, 0.0)
		if core_sp != null:
			anims.append({ "kind": "bob_node", "node": core_sp, "base_y": 0.78, "amp": 0.04, "speed": 2.2, "phase": float(ti) * 1.1 })
		# Vertical bronze containment ribs & top cap
		for rib_x in [-0.22, 0.22]:
			HD2DEnvironment.add_box(stage, Vector3(0.035, 1.30, 0.04), tube_base + Vector3(tx + rib_x, 1.18, 0.10), pal["brass"], false)
		_add_cyl(stage, 0.27, 0.27, 0.12, 12, tube_base + Vector3(tx, 1.86, 0.0), pal["brass"])
		_add_cyl(stage, 0.18, 0.22, 0.08, 12, tube_base + Vector3(tx, 1.94, 0.0), obs_dark)
	HD2DEnvironment.add_omni_glow(stage, tube_base + Vector3(0.0, 1.35, 0.45), Color("#FFB448"), 0.85, 4.2)

	# Syndicate Recovery Med-Pod (174, 10) — Multi-Ring Sculpted Emerald-Brass Healing Cradle!
	var med_p := _m(Vector2(174, 10))
	HD2DEnvironment.add_box(stage, Vector3(1.18, 0.62, 0.82), med_p + Vector3(0.0, 0.31, 0.0), obs_dark)
	HD2DEnvironment.add_box(stage, Vector3(1.26, 0.08, 0.90), med_p + Vector3(0.0, 0.64, 0.0), pal["brass"])
	_add_cyl(stage, 0.42, 0.46, 0.10, 16, med_p + Vector3(0.0, 0.71, 0.0), obs_dark)
	_add_cyl(stage, 0.34, 0.34, 0.06, 16, med_p + Vector3(0.0, 0.76, 0.0), emerald_med, false)
	var med_dome := StandardMaterial3D.new()
	med_dome.albedo_color = Color(0.32, 0.94, 0.66, 0.28)
	med_dome.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	med_dome.roughness = 0.12
	_add_cyl(stage, 0.30, 0.36, 0.32, 14, med_p + Vector3(0.0, 0.92, 0.0), med_dome, false)
	_add_cyl(stage, 0.16, 0.20, 0.06, 12, med_p + Vector3(0.0, 1.10, 0.0), pal["brass"], false)
	HD2DEnvironment.add_omni_glow(stage, med_p + Vector3(0.0, 1.18, 0.0), Color("#58EC9A"), 0.78, 3.8)

	# Reinforced Obsidian & Gold Vault Supply Chest (188, -62) + East Wall Posters & Sconce
	var v_p := _m(Vector2(188, -62))
	HD2DEnvironment.add_box(stage, Vector3(0.84, 0.56, 0.58), v_p + Vector3(0.0, 0.28, 0.0), obs_dark)
	HD2DEnvironment.add_box(stage, Vector3(0.88, 0.10, 0.62), v_p + Vector3(0.0, 0.58, 0.0), pal["brass"])
	HD2DEnvironment.add_box(stage, Vector3(0.20, 0.18, 0.08), v_p + Vector3(0.0, 0.42, 0.30), amber_glow, false)
	_add_framed_art(stage, Vector3(6.88, 2.20, 0.40), Vector2(1.52, 1.16), "res://assets/interiors/lab_paleo_chart.png", pal, -90.0)
	_add_wall_sconce(stage, Vector3(6.88, 2.20, 1.85), -90.0, pal, Color("#FFAA4A"), true)

	# 4. South Corporate Reception Desk (-68, 86) with Textured CRT Monitor & AmberBox PC Terminal (74, 86)
	var rec_p := _m(Vector2(-68, 86))
	HD2DEnvironment.add_box(stage, Vector3(1.76, 0.66, 0.58), rec_p + Vector3(0.0, 0.33, 0.0), pal["walnut"])
	HD2DEnvironment.add_box(stage, Vector3(1.86, 0.07, 0.66), rec_p + Vector3(0.0, 0.67, 0.0), pal["brass"])
	HD2DEnvironment.add_box(stage, Vector3(0.54, 0.36, 0.10), rec_p + Vector3(0.44, 0.88, -0.06), pal["obsidian"], false)
	HD2DEnvironment.add_quad_screen(stage, Vector2(0.44, 0.28), rec_p + Vector3(0.44, 0.89, 0.00), hq_pc_mat)
	_add_brass_desk_lamp(stage, rec_p + Vector3(-0.58, 0.70, -0.02), pal, Color("#FFD274"))
	_add_pc_terminal(stage, _m(Vector2(74, 86)), pal, anims)

	# 5. Flanking Corporate Potted Triassic Cycads & Corner Masonry Columns (100% clear of Holo-Map & Containment Bay!)
	for side_c: float in [-1.0, 1.0]:
		_add_cyl(stage, 0.28, 0.34, 4.10, 10, Vector3(side_c * 5.65, 2.05, -2.95), pal["masonry"])
		HD2DEnvironment.add_box(stage, Vector3(0.76, 0.14, 0.76), Vector3(side_c * 5.65, 0.07, -2.95), pal["brass"])
		HD2DEnvironment.add_box(stage, Vector3(0.76, 0.14, 0.76), Vector3(side_c * 5.65, 3.96, -2.95), pal["brass"])
		_add_potted_fern(stage, Vector3(side_c * 5.95, 0.0, 3.55), 0.98)
		_add_potted_fern(stage, Vector3(side_c * 1.95, 0.0, 3.72), 0.88)

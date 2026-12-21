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
	_add_framed_art(stage, Vector3(3.84, 1.88, 1.15), Vector2(0.90, 0.66), "res://assets/interiors/posters/poster_fossil_evolution.png", pal, -90.0)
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
	_add_framed_art(stage, Vector3(5.84, 2.25, 1.45), Vector2(1.18, 0.84), "res://assets/interiors/posters/poster_amber_crystal.png", pal, -90.0)
	_add_wall_sconce(stage, Vector3(-5.84, 2.18, 0.25), 90.0, pal, Color("#FFCA6A"), true)
	_add_wall_sconce(stage, Vector3(5.84, 2.18, 0.25), -90.0, pal, Color("#FFCA6A"), true)
	_add_potted_fern(stage, Vector3(-5.35, 0.0, 3.20), 1.05)
	_add_potted_fern(stage, Vector3(5.35, 0.0, 3.20), 1.05)


# ==============================================================================
# 4. HALL OF EPOCHS (368 x 240 -> 11.5m x 7.5m)
# ==============================================================================

static func _build_hall_of_epochs(stage: Node3D, anims: Array[Dictionary]) -> void:
	var pal := _palette()
	_build_warm_room_shell(stage, 11.5, 7.5, 3.95, pal, pal["slate_tile"], pal["sandstone"], true, [-2.85, 2.85], "res://assets/interiors/lab_sunset_window.png")

	# Warm Oak Promenade Border + Royal Crimson Carpet Runner
	HD2DEnvironment.add_box(stage, Vector3(11.1, 0.015, 7.1), Vector3(0.0, 0.008, 0.0), pal["oak_floor"], false)
	HD2DEnvironment.add_box(stage, Vector3(8.8, 0.025, 5.2), Vector3(0.0, 0.013, -0.2), pal["slate_tile"], false)
	_add_woven_rug(stage, Vector3(0.0, 0.02, 1.45), Vector2(1.42, 4.10), pal, "crimson")

	# Centerpiece Grand Accord Pedestal (0, 4) with Ornate Brass Filigree Base & Eternal Amber Flame
	var gp := _m(Vector2(0, 4))
	_add_cyl(stage, 1.44, 1.54, 0.06, 28, gp + Vector3(0.0, 0.03, 0.0), pal["brass"], false)
	_add_cyl(stage, 1.24, 1.38, 0.24, 24, gp + Vector3(0.0, 0.14, 0.0), pal["masonry"])
	_add_cyl(stage, 0.88, 0.96, 0.56, 20, gp + Vector3(0.0, 0.54, 0.0), pal["walnut"])
	_add_cyl(stage, 0.96, 0.92, 0.12, 20, gp + Vector3(0.0, 0.86, 0.0), pal["brass"])
	var fl_tex := Pixel3DMaterials.get_pixel_flame_tex(Color("#FFB832"))
	var fl_sp := HD2DEnvironment.make_cutout_sprite(fl_tex, 0.96, gp + Vector3(0.0, 0.94, 0.0), false, true, false, 0.45)
	stage.add_child(fl_sp)
	var fl_light := HD2DEnvironment.add_omni_glow(stage, gp + Vector3(0.0, 1.55, 0.0), Color("#FFCC54"), 1.65, 6.8)
	anims.append({ "kind": "bob_node", "node": fl_sp, "base_y": 0.94, "amp": 0.04, "speed": 5.2, "phase": 0.0 })
	anims.append({ "kind": "flicker_light", "light": fl_light, "base": 1.65, "amp": 0.22, "speed": 6.0, "phase": 0.2 })

	# 10 Triple Fusion Boss Trophy Plaques — sculpted bronze-framed pixel crest tablets (zero plain grey slabs!)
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
	plaque_locked_mat.albedo_color = Color(0.32, 0.28, 0.34)
	var plaque_lit_mat := HD2DEnvironment.make_framed_poster_mat("res://assets/interiors/guild_crest_plaque.png")
	plaque_lit_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	plaque_lit_mat.albedo_color = Color(1.0, 0.92, 0.62)
	for i in range(boss_order.size()):
		var p3 := _m(positions[i])
		var cleared := GameState != null and bool(GameState.get_triple_boss_record(boss_order[i]).get("cleared", false))
		var rot_y := 0.0 if i < 6 else (90.0 if p3.x < 0.0 else -90.0)
		HD2DEnvironment.add_box(stage, Vector3(0.68, 0.88, 0.46), p3 + Vector3(0.0, 0.44, 0.0), pal["walnut"])
		HD2DEnvironment.add_box(stage, Vector3(0.74, 0.08, 0.52), p3 + Vector3(0.0, 0.90, 0.0), pal["brass"])
		var tablet := Node3D.new()
		tablet.position = p3 + Vector3(0.0, 1.18, 0.0)
		tablet.rotation_degrees = Vector3(0.0, rot_y, 0.0)
		stage.add_child(tablet)
		HD2DEnvironment.add_box(tablet, Vector3(0.46, 0.44, 0.10), Vector3.ZERO, pal["brass"], false)
		HD2DEnvironment.add_box(tablet, Vector3(0.40, 0.38, 0.11), Vector3.ZERO, pal["obsidian"], false)
		HD2DEnvironment.add_quad_screen(tablet, Vector2(0.36, 0.32), Vector3(0.0, 0.0, 0.062), plaque_lit_mat if cleared else plaque_locked_mat)
		if cleared:
			anims.append({ "kind": "bob_node", "node": tablet, "base_y": 1.18, "amp": 0.025, "speed": 3.0, "phase": float(i) * 0.7 })

	# Museum Era Murals, Side-Wall Tapestries, Fluted Gallery Pilasters, Wall Sconces & Corner Potted Ferns
	_add_framed_art(stage, Vector3(0.0, 2.38, -3.60), Vector2(1.22, 0.84), "res://assets/interiors/posters/poster_cretaceous_citadel.png", pal)
	_add_framed_art(stage, Vector3(-5.58, 2.15, -1.10), Vector2(1.12, 0.80), "res://assets/interiors/posters/poster_triassic_volcano.png", pal, 90.0)
	_add_framed_art(stage, Vector3(-5.58, 2.15, 1.30), Vector2(1.12, 0.80), "res://assets/interiors/dojo_honor_banner.png", pal, 90.0)
	_add_framed_art(stage, Vector3(5.58, 2.15, -1.10), Vector2(1.12, 0.80), "res://assets/interiors/posters/poster_jurassic_canopy.png", pal, -90.0)
	_add_framed_art(stage, Vector3(5.58, 2.15, 1.30), Vector2(1.12, 0.80), "res://assets/interiors/posters/poster_amber_crystal.png", pal, -90.0)
	for side_p: float in [-1.0, 1.0]:
		_add_wall_sconce(stage, Vector3(side_p * 5.58, 2.10, 0.10), 90.0 if side_p < 0.0 else -90.0, pal, Color("#FFD068"), true)
		_add_cyl(stage, 0.22, 0.26, 3.80, 10, Vector3(side_p * 5.38, 1.90, -3.25), pal["masonry"])
		HD2DEnvironment.add_box(stage, Vector3(0.56, 0.12, 0.56), Vector3(side_p * 5.38, 0.06, -3.25), pal["brass"])
	_add_potted_fern(stage, Vector3(-5.05, 0.0, 2.95), 1.0)
	_add_potted_fern(stage, Vector3(5.05, 0.0, 2.95), 1.0)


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
	_add_framed_art(stage, Vector3(4.34, 1.96, -0.35), Vector2(1.04, 0.76), "res://assets/interiors/posters/poster_fossil_evolution.png", pal, -90.0)
	_add_wall_sconce(stage, Vector3(-4.34, 2.00, 1.15), 90.0, pal, Color("#FFD274"), true)
	_add_wall_sconce(stage, Vector3(4.34, 2.00, 1.15), -90.0, pal, Color("#FFD274"), true)
	_add_potted_fern(stage, Vector3(3.75, 0.0, 1.95), 0.95, true)
	_add_potted_fern(stage, Vector3(-3.75, 0.0, 2.35), 0.90, false)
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
	_add_framed_art(stage, Vector3(-5.48, 2.04, -0.35), Vector2(1.06, 0.78), "res://assets/interiors/posters/poster_amber_crystal.png", pal, 90.0)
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
# 10. EPOCH CITADEL HUB (368 x 260 -> 11.5m x 8.125m)
# ==============================================================================

static func _build_epoch_citadel_hub(stage: Node3D, anims: Array[Dictionary], extra_refs: Dictionary) -> void:
	var pal := _palette()
	_build_warm_room_shell(stage, 11.5, 8.125, 4.35, pal, pal["slate_tile"], pal["sandstone"], true, [-3.0, 0.0, 3.0], "res://assets/interiors/lab_sunset_window.png")

	# Grand Ammonite Plaza Mosaic & Royal Crimson-Gold Approaches
	HD2DEnvironment.add_quad_screen(stage, Vector2(5.2, 5.2), Vector3(0.0, 0.022, -0.55), HD2DEnvironment.make_ammonite_plaza_mosaic_mat(), Vector3(-90.0, 0.0, 0.0))
	_add_woven_rug(stage, Vector3(0.0, 0.015, 2.45), Vector2(1.48, 2.8), pal, "crimson")

	# Four Ornate Era Council Portal Archways (1:1 with CHAMBER_SPECS!) with hanging crystal-and-brass lanterns & era runners!
	var portals: Array[Dictionary] = [
		{ "id": "kaelen", "pos": Vector2(-112, -56), "col": Color("#FF7028"), "rug": "crimson" },
		{ "id": "lyra",   "pos": Vector2(-112, 32),  "col": Color("#44E878"), "rug": "sage" },
		{ "id": "vance",  "pos": Vector2(112, -56),  "col": Color("#30E4FF"), "rug": "teal" },
		{ "id": "petra",  "pos": Vector2(112, 32),   "col": Color("#F5B83D"), "rug": "crimson" },
	]
	for pi in range(portals.size()):
		var pd := portals[pi]
		var p3 := _m(pd["pos"] as Vector2)
		var cleared := GameState != null and GameState.is_councilor_cleared(str(pd["id"]))
		var col: Color = Color("#FFD858") if cleared else (pd["col"] as Color)
		# Woven era runner bridging the central mosaic to each Council archway plinth!
		var side_sign := -1.0 if p3.x < 0.0 else 1.0
		_add_woven_rug(stage, Vector3(p3.x - side_sign * 1.32, 0.014, p3.z), Vector2(1.45, 0.92), pal, str(pd["rug"]))
		# Two-tier stepped octagonal stone plinth + glowing era rune inlay ring
		_add_cyl(stage, 0.98, 1.08, 0.14, 16, p3 + Vector3(0.0, 0.07, 0.0), pal["masonry"])
		_add_cyl(stage, 0.78, 0.84, 0.06, 16, p3 + Vector3(0.0, 0.17, 0.0), pal["brass"])
		var pmat := HD2DEnvironment.make_emissive_mat(col, 0.78 if cleared else 0.68)
		_add_cyl(stage, 0.58, 0.58, 0.025, 16, p3 + Vector3(0.0, 0.21, 0.0), pmat, false)
		# Fluted twin stone pillars with carved bronze plinth bases & capitals + double lintel pediment
		for sx: float in [-0.74, 0.74]:
			HD2DEnvironment.add_box(stage, Vector3(0.36, 0.20, 0.36), p3 + Vector3(sx, 0.22, -0.18), pal["brass"])
			HD2DEnvironment.add_box(stage, Vector3(0.24, 2.08, 0.24), p3 + Vector3(sx, 1.24, -0.18), pal["masonry"])
			HD2DEnvironment.add_box(stage, Vector3(0.34, 0.14, 0.34), p3 + Vector3(sx, 2.26, -0.18), pal["brass"])
		HD2DEnvironment.add_box(stage, Vector3(1.94, 0.20, 0.34), p3 + Vector3(0.0, 2.38, -0.18), pal["brass"])
		HD2DEnvironment.add_box(stage, Vector3(1.42, 0.14, 0.28), p3 + Vector3(0.0, 2.54, -0.18), pal["masonry"])
		HD2DEnvironment.add_box(stage, Vector3(0.32, 0.18, 0.24), p3 + Vector3(0.0, 2.68, -0.18), pal["brass"])
		# Hanging Ornate Era Crystal Lantern (brass chain + top/bottom bronze caps + faceted crystal prism!)
		_add_cyl(stage, 0.028, 0.028, 0.44, 6, p3 + Vector3(0.0, 2.08, -0.16), pal["brass"])
		var lantern := Node3D.new()
		lantern.name = "EraCrystalLantern_%d" % pi
		lantern.position = p3 + Vector3(0.0, 1.52, -0.16)
		stage.add_child(lantern)
		_add_cyl(lantern, 0.08, 0.22, 0.14, 8, Vector3(0.0, 0.26, 0.0), pal["brass"])
		_add_cyl(lantern, 0.14, 0.20, 0.22, 6, Vector3(0.0, 0.09, 0.0), pmat, false)
		_add_cyl(lantern, 0.20, 0.10, 0.22, 6, Vector3(0.0, -0.11, 0.0), pmat, false)
		_add_cyl(lantern, 0.24, 0.24, 0.05, 8, Vector3(0.0, 0.0, 0.0), pal["brass"])
		_add_cyl(lantern, 0.16, 0.05, 0.12, 8, Vector3(0.0, -0.26, 0.0), pal["brass"])
		HD2DEnvironment.add_omni_glow(stage, p3 + Vector3(0.0, 1.55, 0.25), col, 1.05, 4.6)
		anims.append({ "kind": "bob_node", "node": lantern, "base_y": 1.52, "amp": 0.05, "speed": 2.4, "phase": float(pi) * 1.1 })

	# Central Storm-Glass Observatory Lift Dais (0, -24) with concentric stepped bronze rings
	var lift_p := _m(Vector2(0, -24))
	var unlocked := GameState != null and GameState.all_councilors_cleared()
	var lift_col := Color("#F4B838") if unlocked else Color("#36B8DC")
	_add_cyl(stage, 1.32, 1.48, 0.22, 24, lift_p + Vector3(0.0, 0.11, 0.0), pal["masonry"])
	_add_cyl(stage, 1.06, 1.10, 0.10, 24, lift_p + Vector3(0.0, 0.26, 0.0), pal["brass"])
	var lift_mat := HD2DEnvironment.make_emissive_mat(lift_col, 0.72 if unlocked else 0.56)
	_add_cyl(stage, 0.88, 0.88, 0.04, 24, lift_p + Vector3(0.0, 0.32, 0.0), lift_mat, false)
	_add_cyl(stage, 0.54, 0.54, 0.048, 24, lift_p + Vector3(0.0, 0.325, 0.0), pal["brass"], false)
	_add_cyl(stage, 0.44, 0.44, 0.054, 24, lift_p + Vector3(0.0, 0.328, 0.0), lift_mat, false)
	anims.append({ "kind": "pulse_emissive", "mat": lift_mat, "base": 0.62 if unlocked else 0.48, "amp": 0.16, "speed": 3.2, "phase": 0.0 })
	HD2DEnvironment.add_omni_glow(stage, lift_p + Vector3(0.0, 1.65, 0.0), lift_col, 1.35, 5.8)

	# Flanking Braziers (Front + North Windows), Corner Potted Prehistoric Ferns & Framed Citadel Art
	stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(-2.15, 0.0, 2.75), 0.98, true))
	stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(2.15, 0.0, 2.75), 0.98, true))
	stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(-1.55, 0.0, -3.35), 0.90, true))
	stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(1.55, 0.0, -3.35), 0.90, true))
	var citadel_fern := HD2DEnvironment.load_pixel_tex("res://assets/interiors/house_plant_triassic_fern.png")
	if citadel_fern != null:
		var fern_px := 0.025
		var shadow_mat := StandardMaterial3D.new()
		shadow_mat.albedo_color = Color(0.06, 0.05, 0.09, 0.30)
		shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for fpos: Vector3 in [Vector3(-4.85, 0.0, 2.90), Vector3(4.85, 0.0, 2.90), Vector3(-5.45, 0.0, -3.10), Vector3(5.45, 0.0, -3.10)]:
			_add_cyl(stage, 0.32, 0.32, 0.006, 12, fpos + Vector3(0.0, 0.003, 0.0), shadow_mat, false)
			var sp3 := Sprite3D.new()
			sp3.texture = citadel_fern
			sp3.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			sp3.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			sp3.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			sp3.shaded = false
			sp3.pixel_size = fern_px
			sp3.position = fpos
			if PixelArtEnforcer != null:
				PixelArtEnforcer.anchor_sprite_3d_to_floor(sp3)
			sp3.set_meta("has_contact_shadow", true)
			stage.add_child(sp3)
	_add_framed_art(stage, Vector3(-4.55, 2.25, -3.92), Vector2(1.06, 0.74), "res://assets/interiors/posters/poster_cretaceous_citadel.png", pal)
	_add_framed_art(stage, Vector3(4.55, 2.25, -3.92), Vector2(1.06, 0.74), "res://assets/interiors/dojo_honor_banner.png", pal)
	var _u := extra_refs


# ==============================================================================
# 11. EPOCH COUNCIL CHAMBER (4 Elite Four Chambers: 336 x 240 -> 10.5m x 7.5m)
# ==============================================================================

static func _build_epoch_council_chamber(stage: Node3D, anims: Array[Dictionary], extra_refs: Dictionary) -> void:
	var pal := _palette()
	var cid := str(extra_refs.get("councilor_id", "kaelen")).strip_edges().to_lower()
	var era_col: Color = extra_refs.get("accent_color", Color("#FF7028")) as Color
	var rug_key := "crimson"
	var poster_p := "res://assets/interiors/posters/poster_triassic_volcano.png"
	match cid:
		"lyra":
			rug_key = "sage"
			poster_p = "res://assets/interiors/posters/poster_jurassic_canopy.png"
		"vance":
			rug_key = "teal"
			poster_p = "res://assets/interiors/posters/poster_cretaceous_citadel.png"
		"petra":
			rug_key = "crimson"
			poster_p = "res://assets/interiors/posters/poster_lab_fossils.png"

	_build_warm_room_shell(stage, 10.5, 7.5, 4.15, pal, pal["slate_tile"], pal["sandstone"], true, [-2.75, 2.75], "res://assets/interiors/lab_sunset_window.png")

	# Ceremonial Runner Carpet leading to Elevated Councilor Battle Dais (0, -56)
	_add_woven_rug(stage, Vector3(0.0, 0.015, 1.05), Vector2(1.65, 4.45), pal, rug_key)
	var dais_p := _m(Vector2(0, -56))
	_add_cyl(stage, 1.55, 1.72, 0.24, 24, dais_p + Vector3(0.0, 0.12, 0.0), pal["masonry"])
	_add_cyl(stage, 1.32, 1.36, 0.08, 24, dais_p + Vector3(0.0, 0.28, 0.0), pal["brass"])
	var halo_mat := HD2DEnvironment.make_emissive_mat(era_col, 1.45)
	_add_cyl(stage, 1.08, 1.08, 0.03, 24, dais_p + Vector3(0.0, 0.33, 0.0), halo_mat, false)
	anims.append({ "kind": "pulse_emissive", "mat": halo_mat, "base": 1.25, "amp": 0.35, "speed": 3.4, "phase": 0.0 })
	HD2DEnvironment.add_omni_glow(stage, dais_p + Vector3(0.0, 1.65, 0.25), era_col, 1.35, 5.8)

	# Fluted Stone Columns & Burning Braziers flanking the Ceremonial Aisle
	for side: float in [-1.0, 1.0]:
		for cz: float in [-2.05, 0.35, 2.35]:
			_add_cyl(stage, 0.30, 0.36, 3.85, 10, Vector3(side * 3.85, 1.925, cz), pal["masonry"])
			HD2DEnvironment.add_box(stage, Vector3(0.84, 0.20, 0.84), Vector3(side * 3.85, 0.10, cz), pal["brass"])
		stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(side * 2.35, 0.0, -1.55), 0.98, true))
		stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(side * 2.35, 0.0, 1.75), 0.94, true))

	# Era Tapestry & Honor Banners along North Wall
	_add_framed_art(stage, Vector3(0.0, 2.38, -3.60), Vector2(1.36, 0.92), poster_p, pal)
	_add_framed_art(stage, Vector3(-4.25, 2.15, -3.60), Vector2(0.88, 0.72), "res://assets/interiors/dojo_honor_banner.png", pal)
	_add_framed_art(stage, Vector3(4.25, 2.15, -3.60), Vector2(0.88, 0.72), "res://assets/interiors/dojo_honor_banner.png", pal)


# ==============================================================================
# 12. APEX OBSERVATORY SUMMIT (368 x 272 -> 11.5m x 8.5m)
# ==============================================================================

static func _build_apex_observatory(stage: Node3D, anims: Array[Dictionary], extra_refs: Dictionary) -> void:
	var pal := _palette()
	_build_warm_room_shell(stage, 11.5, 8.5, 4.45, pal, pal["slate_tile"], pal["sandstone"], true, [], "res://assets/interiors/lab_sunset_window.png")

	# Sweeping Panoramic Triple-Arch Storm-Glass Sky Window overlooking golden sunset clouds!
	var sky_mat := _make_window_mat("res://assets/interiors/lab_sunset_window.png", Color("#FFD488"), 0.78)
	for wx: float in [-3.10, 0.0, 3.10]:
		var w_span := 2.75 if wx == 0.0 else 2.25
		HD2DEnvironment.add_box(stage, Vector3(w_span + 0.22, 2.55, 0.16), Vector3(wx, 2.38, -4.16), pal["walnut"])
		HD2DEnvironment.add_box(stage, Vector3(w_span + 0.34, 0.14, 0.28), Vector3(wx, 1.08, -4.10), pal["brass"])
		HD2DEnvironment.add_quad_screen(stage, Vector2(w_span, 2.30), Vector3(wx, 2.38, -4.06), sky_mat)
		stage.add_child(HD2DEnvironment.build_volumetric_light_shaft(
			Vector3(wx, 2.35, -2.65), 1.65, 4.2, Vector3(22.0, -10.0 if wx < 0.0 else 10.0, 10.0), Color("#FFE2A0"), 0.12
		))

	# Grand Circular Scorched Champion Battle Arena Medallion (0, -18) + Rising Smoke Wisps
	var arena_c := _m(Vector2(0, -18))
	_add_cyl(stage, 2.35, 2.42, 0.05, 36, arena_c + Vector3(0.0, 0.025, 0.0), pal["brass"], false)
	_add_cyl(stage, 2.18, 2.20, 0.06, 36, arena_c + Vector3(0.0, 0.03, 0.0), pal["dark_masonry"], false)
	var ring_mat := HD2DEnvironment.make_emissive_mat(Color("#FFD058"), 1.35)
	_add_cyl(stage, 1.56, 1.56, 0.07, 32, arena_c + Vector3(0.0, 0.036, 0.0), ring_mat, false)
	_add_cyl(stage, 1.44, 1.44, 0.08, 32, arena_c + Vector3(0.0, 0.04, 0.0), pal["slate_tile"], false)
	anims.append({ "kind": "pulse_emissive", "mat": ring_mat, "base": 1.15, "amp": 0.35, "speed": 2.8, "phase": 0.0 })
	var smoke := HD2DEnvironment.build_chimney_smoke_gpu(arena_c + Vector3(0.0, 0.18, 0.0), 0.95, true)
	stage.add_child(smoke)

	# Flanking Brass Astrolabe Pillars & Braziers + Crimson Runner Carpet
	_add_woven_rug(stage, Vector3(0.0, 0.015, 2.55), Vector2(1.52, 2.95), pal, "crimson")
	for side: float in [-1.0, 1.0]:
		_add_cyl(stage, 0.32, 0.40, 4.10, 10, Vector3(side * 4.45, 2.05, -2.55), pal["masonry"])
		HD2DEnvironment.add_box(stage, Vector3(0.88, 0.18, 0.88), Vector3(side * 4.45, 0.09, -2.55), pal["brass"])
		stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(side * 3.15, 0.0, -2.65), 1.02, true))
		stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(side * 3.15, 0.0, 1.95), 0.96, true))
	_add_potted_fern(stage, Vector3(-4.95, 0.0, 3.10), 1.02)
	_add_potted_fern(stage, Vector3(4.95, 0.0, 3.10), 1.02)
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
	var status := str(gstate.get("status", "empty"))
	if status == "creature":
		var sp_id := str(gstate.get("species_id", "velorix")).strip_edges().to_lower()
		var ctex := BW2SpriteAtlas.get_species_texture(sp_id)
		if ctex != null:
			var cbb := HD2DSpriteBillboard.new()
			cbb.name = "HD2DGrottoCreature"
			cbb.set_creature_texture(ctex, 1.15, false, true, sp_id)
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
	_add_framed_art(stage, Vector3(-6.88, 2.20, -0.60), Vector2(1.42, 1.12), "res://assets/interiors/posters/poster_fossil_evolution.png", pal, 90.0)
	_add_framed_art(stage, Vector3(-6.88, 2.20, 1.60), Vector2(1.42, 1.12), "res://assets/interiors/posters/poster_amber_crystal.png", pal, 90.0)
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
	_add_framed_art(stage, Vector3(6.88, 2.20, 0.40), Vector2(1.52, 1.16), "res://assets/interiors/posters/poster_type_chart.png", pal, -90.0)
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

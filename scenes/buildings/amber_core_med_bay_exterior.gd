class_name AmberCoreMedBayExterior
extends Node3D

## Reusable Iconic HD-2D Amber-Core Med-Bay Exterior (Pokémon Center × Octopath Paleo-Tech).
## Features:
##  - Curved terraced amber-terracotta & hammered-bronze dome roof crowned by a glowing amber-glass skylight.
##  - Weathered warm sandstone walls & dark timber pillars with unified TEXTURE_FILTER_NEAREST texel density.
##  - Prominent glowing Amber-Crest Sign (Sprite3D + selective emissive mask, energy=1.6, #FFB84D) + 3.5m OmniLight3D.
##  - Animated sliding tinted-glass doors (MedBayDoor) with warm interior glow plane & door_open/door_close SFX.
##  - Curved basalt entrance steps, flanking porch lanterns, sandstone planters with swaying cycad ferns,
##    wooden side bench, stone Med-Bay signpost, and tight doorway-recessed StaticBody3D collision!

const CREST_ALBEDO_PATH: String = "res://assets/props/medbay_amber_crest_sign.png"
const CREST_EMISSIVE_PATH: String = "res://assets/props/medbay_amber_crest_emissive.png"
const DOME_ALBEDO_PATH: String = "res://assets/props/medbay_dome_paneled.png"
const DOME_EMISSIVE_PATH: String = "res://assets/props/medbay_dome_emissive.png"
const WARM_WINDOW_PATH: String = "res://assets/props/medbay_warm_window.png"
const CYCAD_FERN_PATH: String = "res://assets/props/medbay_cycad_fern.png"

@export var building_id: String = "amber_core_med_bay"
@export var interior_scene_path: String = "res://overworld/interiors/med_bay_interior.tscn"
@export var show_side_bench: bool = true
@export var show_side_signpost: bool = true
@export var show_building_label: bool = false
@export var building_title: String = "AMBER-CORE MED-BAY"

var door: MedBayDoor = null
var amber_crest_sign: Sprite3D = null
var crest_omni_light: OmniLight3D = null
var skylight_dome: MeshInstance3D = null
var collision_body: StaticBody3D = null
var dusk_lights: DuskLightController = null

var _swaying_ferns: Array[Sprite3D] = []
var _anim_t: float = 0.0
var _built: bool = false


func _ready() -> void:
	build_exterior()


func build_exterior() -> void:
	if _built:
		return
	_built = true
	_swaying_ferns.clear()

	dusk_lights = DuskLightController.new()
	dusk_lights.name = "DuskLightController"
	dusk_lights.enable_warm_flicker = false
	add_child(dusk_lights)

	# Unified Texel-Density Octopath × BW2 Warm Paleo-Tech Materials (TEXTURE_FILTER_NEAREST, roughness 0.86-0.92!)
	var sandstone_mat := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/carved_masonry_hd2d.png",
		Color(0.84, 0.77, 0.65),
		Vector3(2.4, 1.35, 1.0),
		0.88,
		true
	)
	var sandstone_trim := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/carved_masonry_hd2d.png",
		Color(0.76, 0.69, 0.58),
		Vector3(1.6, 0.9, 1.0),
		0.90,
		true
	)
	var basalt_step_mat := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/mossy_cobble_hd2d.png",
		Color(0.56, 0.53, 0.48),
		Vector3(2.2, 1.2, 1.0),
		0.92,
		true
	)
	var plaster_mat := HD2DEnvironment.make_interior_plaster_mat(Color(0.91, 0.86, 0.76))
	var dark_timber := HD2DEnvironment.make_interior_wood_mat(Color(0.28, 0.18, 0.10), Vector3(2.0, 2.0, 1.0))
	var warm_oak := HD2DEnvironment.make_interior_wood_mat(Color(0.52, 0.34, 0.18), Vector3(2.0, 2.0, 1.0))
	var bronze_mat := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/stone_ruin_bw2.png",
		Color(0.32, 0.23, 0.15),
		Vector3(1.5, 1.5, 1.0),
		0.56,
		true
	)
	bronze_mat.metallic = 0.38

	var trade: Array = preload("res://scripts/hd2d/town_craft.gd").PLACES.get(building_id, [])
	var enamel := Color(trade[2]) if trade else Color("eb5342")
	var skin := "res://assets/tiles/bw2/carved_masonry_hd2d.png" if trade else "res://assets/tiles/bw2/terracotta_roof_hd2d.png"
	# Warm Terracotta Roof (rich iconic Pokémon Center crimson-terracotta fused with weathered Meso clay!)
	var terracotta_roof := HD2DEnvironment.make_pixel_mat(
		skin,
		enamel.lightened(.19),
		Vector3(3.0, 1.8, 1.0),
		0.80,
		true
	)
	var terracotta_trim := HD2DEnvironment.make_pixel_mat(
		skin,
		enamel,
		Vector3(2.4, 1.0, 1.0),
		0.84,
		true
	)

	# Crisp Pixel-Art Paneled & Dithered Amber-Cream Roof Dome (TEXTURE_FILTER_NEAREST, matching red pixel roof tiles!)
	var skylight_mat := StandardMaterial3D.new()
	var dome_albedo: Texture2D = HD2DEnvironment.load_pixel_tex(DOME_ALBEDO_PATH)
	var dome_emissive: Texture2D = HD2DEnvironment.load_pixel_tex(DOME_EMISSIVE_PATH)
	if dome_albedo != null:
		skylight_mat.albedo_texture = dome_albedo
	skylight_mat.albedo_color = Color(1.0, 0.96, 0.90, 1.0)
	skylight_mat.uv1_scale = Vector3(2.0, 1.0, 1.0)
	skylight_mat.emission_enabled = true
	skylight_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	if dome_emissive != null:
		skylight_mat.emission_texture = dome_emissive
	skylight_mat.emission = Color("#FFB84D")
	skylight_mat.emission_energy_multiplier = 0.62
	skylight_mat.roughness = 0.52
	skylight_mat.metallic = 0.14
	skylight_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	dusk_lights.register_emissive_material(skylight_mat, 0.55, 1.35)

	# Warm-Lit Recessed Clinic Windows with soft interior silhouettes
	var win_mat := StandardMaterial3D.new()
	if ResourceLoader.exists(WARM_WINDOW_PATH):
		win_mat.albedo_texture = ResourceLoader.load(WARM_WINDOW_PATH) as Texture2D
		win_mat.emission_texture = win_mat.albedo_texture
	win_mat.albedo_color = Color(1.0, 0.94, 0.84)
	win_mat.emission_enabled = true
	win_mat.emission = Color(0.98, 0.78, 0.42)
	win_mat.emission_energy_multiplier = 0.34
	win_mat.roughness = 0.35
	win_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	dusk_lights.register_emissive_material(win_mat, 0.30, 1.50)

	# ==========================================================================
	# 1. Grounded Foundation Plinth & Warm Sandstone / Half-Timbered Body
	# ==========================================================================
	HD2DEnvironment.add_ground_shadow_decal(self, Vector3(0.0, 0.0, 0.05), Vector2(6.2, 4.8), 0.56)

	# Stepped basalt foundation base
	HD2DEnvironment.add_box(self, Vector3(5.32, 0.24, 3.88), Vector3(0.0, 0.12, 0.0), basalt_step_mat, true)
	# Lower weathered warm sandstone masonry story — SPLIT cleanly around the recessed center doorway so sliding doors open into warm interior glow!
	HD2DEnvironment.add_box(self, Vector3(4.94, 1.16, 2.38), Vector3(0.0, 0.82, -0.59), sandstone_mat, true)
	HD2DEnvironment.add_box(self, Vector3(1.72, 1.16, 1.10), Vector3(-1.61, 0.82, 1.12), sandstone_mat, true)
	HD2DEnvironment.add_box(self, Vector3(1.72, 1.16, 1.10), Vector3(1.61, 0.82, 1.12), sandstone_mat, true)
	# Warm cream plaster upper story + sandstone belt course — SPLIT cleanly over the center doorway so nothing cuts across the open entrance!
	HD2DEnvironment.add_box(self, Vector3(5.06, 0.14, 2.40), Vector3(0.0, 1.44, -0.63), sandstone_trim, true)
	HD2DEnvironment.add_box(self, Vector3(1.74, 0.14, 1.18), Vector3(-1.66, 1.44, 1.16), sandstone_trim, true)
	HD2DEnvironment.add_box(self, Vector3(1.74, 0.14, 1.18), Vector3(1.66, 1.44, 1.16), sandstone_trim, true)
	HD2DEnvironment.add_box(self, Vector3(4.98, 0.84, 3.48), Vector3(0.0, 2.01, -0.04), plaster_mat, true)
	# Heavy dark-timber roof cornice band + crisp ivory Pokémon Center fascia trim collar!
	HD2DEnvironment.add_box(self, Vector3(5.18, 0.15, 3.68), Vector3(0.0, 2.48, -0.04), dark_timber, true)
	var ivory_fascia := HD2DEnvironment.make_interior_plaster_mat(Color(0.96, 0.93, 0.87))
	HD2DEnvironment.add_box(self, Vector3(5.36, 0.14, 3.88), Vector3(0.0, 2.57, -0.04), ivory_fascia, true)

	# Dark-timber structural corner pillars & mid-bay vertical pilasters (casting crisp shadows!)
	for px in [-2.48, -1.04, 1.04, 2.48]:
		HD2DEnvironment.add_box(self, Vector3(0.20, 2.34, 0.20), Vector3(px, 1.35, 1.66), dark_timber, true)
		HD2DEnvironment.add_box(self, Vector3(0.20, 2.34, 0.20), Vector3(px, 1.35, -1.74), dark_timber, true)
	for pz in [-0.55, 0.55]:
		HD2DEnvironment.add_box(self, Vector3(0.18, 2.34, 0.18), Vector3(-2.48, 1.35, pz), dark_timber, true)
		HD2DEnvironment.add_box(self, Vector3(0.18, 2.34, 0.18), Vector3(2.48, 1.35, pz), dark_timber, true)

	# Warm-lit recessed side & front clinic windows showing soft interior silhouettes
	for wx in [-1.76, 1.76]:
		HD2DEnvironment.add_box(self, Vector3(1.06, 0.86, 0.12), Vector3(wx, 1.10, 1.66), dark_timber, true)
		HD2DEnvironment.add_box(self, Vector3(0.90, 0.70, 0.14), Vector3(wx, 1.10, 1.68), win_mat, false)
		HD2DEnvironment.add_box(self, Vector3(1.16, 0.10, 0.24), Vector3(wx, 0.64, 1.72), sandstone_trim, true)
		# Small upper clerestory panes on 2F fascia
		HD2DEnvironment.add_box(self, Vector3(0.86, 0.44, 0.12), Vector3(wx, 1.98, 1.68), dark_timber, true)
		HD2DEnvironment.add_box(self, Vector3(0.72, 0.30, 0.14), Vector3(wx, 1.98, 1.70), win_mat, false)
	# Side wall windows (East & West flanks)
	for side_x in [-2.49, 2.49]:
		HD2DEnvironment.add_box(self, Vector3(0.12, 0.84, 1.24), Vector3(side_x, 1.12, 0.0), dark_timber, true)
		HD2DEnvironment.add_box(self, Vector3(0.14, 0.68, 1.06), Vector3(side_x, 1.12, 0.0), win_mat, false)

	# ==========================================================================
	# 2. Iconic Domed / Curved Amber-Terracotta Roof & Translucent Skylight Dome
	# ==========================================================================
	# Wide terraced terracotta roof collar wrapping the building perimeter cleanly
	HD2DEnvironment.add_box(self, Vector3(5.58, 0.28, 4.10), Vector3(0.0, 2.66, -0.04), terracotta_trim, true)
	HD2DEnvironment.add_box(self, Vector3(5.26, 0.30, 3.74), Vector3(0.0, 2.94, -0.04), terracotta_roof, true)

	# Curved Domed Terracotta Rotunda Roof (3 gracefully tapering cylindrical/domed tiers!)
	var dome_tiers: Array[Array] = [
		[2.38, 2.66, 0.44, 3.16, terracotta_roof],
		[1.92, 2.36, 0.42, 3.56, terracotta_roof],
		[1.36, 1.90, 0.36, 3.92, terracotta_trim],
	]
	for dt in dome_tiers:
		var mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = float(dt[0])
		cyl.bottom_radius = float(dt[1])
		cyl.height = float(dt[2])
		cyl.radial_segments = (8 if trade[1] in ["relay","lens","helix","kiln"] else (6 if trade[1] in ["lodge","camp","bone"] else 18)) if trade else 16
		mi.mesh = cyl
		mi.scale = Vector3(1.06, 1.0, 0.78) # Gentle oval dome matching the rectangular hall!
		mi.position = Vector3(0.0, float(dt[3]), -0.04)
		mi.material_override = dt[4] as StandardMaterial3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mi)

	# Hammered-Bronze Structural Dome Ribs & Skylight Collar Ring
	var collar := MeshInstance3D.new()
	var collar_m := CylinderMesh.new()
	collar_m.top_radius = 1.38
	collar_m.bottom_radius = 1.44
	collar_m.height = 0.16
	collar_m.radial_segments = 16
	collar.mesh = collar_m
	collar.scale = Vector3(1.04, 1.0, 0.80)
	collar.position = Vector3(0.0, 4.12, -0.04)
	collar.material_override = bronze_mat
	collar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(collar)

	for rib_i in range(6):
		var ang := float(rib_i) * (PI / 3.0)
		var rib := HD2DEnvironment.add_box(self, Vector3(0.11, 1.15, 0.11), Vector3(cos(ang) * 1.95, 3.55, -0.04 + sin(ang) * 1.48), bronze_mat, true)
		rib.look_at(Vector3(0.0, 4.65, -0.04), Vector3.UP)

	# Crown: Translucent Glowing Amber-Glass Skylight Dome!
	skylight_dome = MeshInstance3D.new()
	skylight_dome.name = "AmberSkylightDome"
	var sph := SphereMesh.new()
	sph.radius = 1.24
	sph.height = 1.42
	sph.radial_segments = 16
	sph.rings = 8
	sph.is_hemisphere = true
	skylight_dome.mesh = sph
	skylight_dome.scale = Vector3(1.04, 0.92, 0.80)
	skylight_dome.position = Vector3(0.0, 4.16, -0.04)
	skylight_dome.material_override = skylight_mat
	skylight_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(skylight_dome)

	# Bronze apex cap & subtle interior warm skylight bounce
	var cap := MeshInstance3D.new()
	var cap_m := CylinderMesh.new()
	cap_m.top_radius = 0.22
	cap_m.bottom_radius = 0.34
	cap_m.height = 0.18
	cap_m.radial_segments = 10
	cap.mesh = cap_m
	cap.position = Vector3(0.0, 4.86, -0.04)
	cap.material_override = bronze_mat
	add_child(cap)
	HD2DEnvironment.add_omni_glow(self, Vector3(0.0, 4.55, -0.04), Color("#FFB84D"), 0.72, 3.4)

	# Cozy Sandstone Clinic Hearth Flue & Rising Chimney Smoke Wisps (GPUParticles3D!)
	HD2DEnvironment.add_box(self, Vector3(0.56, 1.38, 0.56), Vector3(-1.78, 3.65, -0.92), sandstone_mat, true)
	HD2DEnvironment.add_box(self, Vector3(0.66, 0.14, 0.66), Vector3(-1.78, 4.38, -0.92), bronze_mat, true)
	var med_smoke := HD2DEnvironment.build_chimney_smoke_gpu(Vector3(-1.78, 4.50, -0.92), 0.92, false)
	med_smoke.name = "MedBayChimneySmokeGPU"
	add_child(med_smoke)

	# ==========================================================================
	# 3. Curved Basalt Entrance Steps, Timber Awning, Welcome Mat & Sliding Doors
	# ==========================================================================
	# Two curved semicircular basalt entrance steps (walkable!)
	for step_spec in [[1.52, 0.10, 0.05, 1.88], [1.24, 0.16, 0.08, 1.72]]:
		var st_mi := MeshInstance3D.new()
		var scyl := CylinderMesh.new()
		scyl.top_radius = float(step_spec[0])
		scyl.bottom_radius = float(step_spec[0]) + 0.06
		scyl.height = float(step_spec[1])
		scyl.radial_segments = 16
		st_mi.mesh = scyl
		st_mi.scale = Vector3(1.12, 1.0, 0.56)
		st_mi.position = Vector3(0.0, float(step_spec[2]), float(step_spec[3]))
		st_mi.material_override = basalt_step_mat
		st_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(st_mi)

	# Classic crimson-amber woven welcome mat centered on the front step
	var mat_m := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.76, 0.24, 0.20), Vector3.ONE, 0.94, false)
	var mat_border := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.94, 0.74, 0.28), Vector3.ONE, 0.90, false)
	HD2DEnvironment.add_box(self, Vector3(1.42, 0.024, 0.68), Vector3(0.0, 0.165, 2.04), mat_border, false)
	HD2DEnvironment.add_box(self, Vector3(1.26, 0.028, 0.54), Vector3(0.0, 0.168, 2.04), mat_m, false)

	# Protective Timber-and-Terracotta Porch Overhang + Twin Timber Porch Columns
	for cx_col in [-1.02, 1.02]:
		HD2DEnvironment.add_box(self, Vector3(0.16, 1.88, 0.16), Vector3(cx_col, 1.04, 2.20), dark_timber, true)
		HD2DEnvironment.add_box(self, Vector3(0.24, 0.20, 0.24), Vector3(cx_col, 0.18, 2.20), sandstone_trim, true)
	# Awning timber frame & pitched terracotta canopy
	HD2DEnvironment.add_box(self, Vector3(2.44, 0.12, 0.88), Vector3(0.0, 1.98, 2.04), dark_timber, true)
	HD2DEnvironment.add_box(self, Vector3(2.58, 0.16, 0.96), Vector3(0.0, 2.10, 2.04), terracotta_roof, true, Vector3(14.0, 0.0, 0.0))
	HD2DEnvironment.add_box(self, Vector3(2.62, 0.07, 0.12), Vector3(0.0, 2.00, 2.50), bronze_mat, true)

	# Responsive Sliding Glass Doors (MedBayDoor.gd) mounted in the entrance recess
	door = get_node_or_null("MedBayDoor") as MedBayDoor
	if door == null:
		door = MedBayDoor.new()
		door.name = "MedBayDoor"
		add_child(door)
	door.building_id = building_id
	door.interior_scene_path = interior_scene_path
	door.position = Vector3(0.0, 0.14, 1.72)

	# ==========================================================================
	# 4. Prominent Glowing Amber-Crest Sign + Localized 3.5m Warm OmniLight3D
	# ==========================================================================
	# Bronze backing bracket & mounting struts
	HD2DEnvironment.add_box(self, Vector3(0.10, 0.50, 0.16), Vector3(-0.34, 2.48, 2.06), bronze_mat, true)
	HD2DEnvironment.add_box(self, Vector3(0.10, 0.50, 0.16), Vector3(0.34, 2.48, 2.06), bronze_mat, true)

	amber_crest_sign = Sprite3D.new()
	amber_crest_sign.name = "AmberCrestSign"
	amber_crest_sign.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	amber_crest_sign.pixel_size = 1.24 / 64.0
	amber_crest_sign.position = Vector3(0.0, 2.86, 2.26)
	amber_crest_sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	var crest_albedo: Texture2D = ResourceLoader.load(CREST_ALBEDO_PATH) as Texture2D if ResourceLoader.exists(CREST_ALBEDO_PATH) else null
	var crest_emissive: Texture2D = ResourceLoader.load(CREST_EMISSIVE_PATH) as Texture2D if ResourceLoader.exists(CREST_EMISSIVE_PATH) else null
	amber_crest_sign.texture = crest_albedo

	var crest_mat := StandardMaterial3D.new()
	crest_mat.albedo_texture = crest_albedo
	crest_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	crest_mat.alpha_scissor_threshold = 0.35
	crest_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	crest_mat.roughness = 0.48
	crest_mat.metallic = 0.32
	crest_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	crest_mat.emission_enabled = true
	crest_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	crest_mat.emission = Color("#FFC664")
	crest_mat.emission_energy_multiplier = 1.65
	if crest_emissive != null:
		crest_mat.emission_texture = crest_emissive
	amber_crest_sign.material_override = crest_mat
	add_child(amber_crest_sign)
	dusk_lights.register_emissive_material(crest_mat, 1.35, 2.55)

	# Dedicated soft warm micro-OmniLight3D right at the Poké Ball center button so its glow pops cleanly at dusk/night!
	var button_glow := OmniLight3D.new()
	button_glow.name = "CrestButtonGlowLight"
	button_glow.position = Vector3(0.0, 2.86, 2.42)
	button_glow.light_color = Color("#FFCA62")
	button_glow.light_energy = 0.28
	button_glow.omni_range = 1.55
	button_glow.omni_attenuation = 1.65
	button_glow.shadow_enabled = false
	add_child(button_glow)
	if is_instance_valid(dusk_lights):
		dusk_lights.register_light(button_glow, 1.05, 0.22, 0.04)

	# Localized 3.5m Warm Amber OmniLight3D positioned just under the awning to pool warm light onto steps & path without washing out the bronze crest!
	crest_omni_light = OmniLight3D.new()
	crest_omni_light.name = "CrestWarmLight"
	crest_omni_light.position = Vector3(0.0, 2.02, 2.62)
	crest_omni_light.light_color = Color("#FFB84D")
	crest_omni_light.light_energy = 1.35
	crest_omni_light.omni_range = 3.5
	crest_omni_light.omni_attenuation = 1.45
	crest_omni_light.shadow_enabled = false
	add_child(crest_omni_light)
	if is_instance_valid(dusk_lights):
		dusk_lights.register_light(crest_omni_light, 1.75, 0.38, 0.0)

	# ==========================================================================
	# 5. Grounded Exterior Props: Porch Lanterns, Swaying Fern Planters, Bench & Signpost
	# ==========================================================================
	var lantern_glow_mat := HD2DEnvironment.make_emissive_mat(Color("#FFB84D"), 0.35).duplicate() as StandardMaterial3D
	dusk_lights.register_emissive_material(lantern_glow_mat, 0.32, 1.65)
	for lx in [-1.02, 1.02]:
		# Wall-mounted bronze lantern bracket + glowing amber glass housing
		HD2DEnvironment.add_box(self, Vector3(0.08, 0.08, 0.24), Vector3(lx, 1.54, 2.30), bronze_mat, true)
		HD2DEnvironment.add_box(self, Vector3(0.18, 0.24, 0.18), Vector3(lx, 1.40, 2.38), lantern_glow_mat, false)
		HD2DEnvironment.add_box(self, Vector3(0.22, 0.06, 0.22), Vector3(lx, 1.54, 2.38), bronze_mat, true)
		HD2DEnvironment.add_box(self, Vector3(0.20, 0.05, 0.20), Vector3(lx, 1.26, 2.38), bronze_mat, true)
		var med_porch_lt := HD2DEnvironment.add_omni_glow(self, Vector3(lx, 1.38, 2.52), Color("#FFB84D"), 0.0, 3.6)
		dusk_lights.register_light(med_porch_lt, 1.55, 0.0, 0.05)

	# Two Sandstone Planters with Swaying Pixel-Art Cycad Ferns flanking the steps!
	var fern_tex: Texture2D = ResourceLoader.load(CYCAD_FERN_PATH) as Texture2D if ResourceLoader.exists(CYCAD_FERN_PATH) else null
	var soil_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/mossy_cobble_hd2d.png", Color(0.26, 0.18, 0.11), Vector3.ONE, 0.96, false)
	for f_idx in range(2):
		var fx: float = -1.62 if f_idx == 0 else 1.62
		var fpos := Vector3(fx, 0.0, 2.06)
		HD2DEnvironment.add_box(self, Vector3(0.68, 0.42, 0.62), fpos + Vector3(0.0, 0.21, 0.0), sandstone_trim, true)
		HD2DEnvironment.add_box(self, Vector3(0.76, 0.08, 0.70), fpos + Vector3(0.0, 0.44, 0.0), sandstone_mat, true)
		HD2DEnvironment.add_box(self, Vector3(0.56, 0.06, 0.50), fpos + Vector3(0.0, 0.45, 0.0), soil_mat, false)
		if fern_tex != null:
			var fsp := Sprite3D.new()
			fsp.name = "PorchCycadFern_%d" % f_idx
			fsp.texture = fern_tex
			fsp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			fsp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			fsp.alpha_scissor_threshold = 0.50
			fsp.shaded = true
			fsp.double_sided = true
			fsp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			fsp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			fsp.pixel_size = 0.88 / 32.0
			fsp.offset = Vector2(0.0, 15.0)
			fsp.flip_h = (f_idx == 1)
			fsp.position = fpos + Vector3(0.0, 0.45, 0.0)
			add_child(fsp)
			_swaying_ferns.append(fsp)

	# Side Wooden Bench (left wing terrace) & Stone Med-Bay Signpost (right of steps; ZERO floating Label3D!)
	if show_side_bench:
		add_child(HD2DEnvironment.build_3d_park_bench(Vector3(-2.15, 0.0, 2.38), 0.0))
	if show_side_signpost:
		_build_stone_medbay_signpost(Vector3(2.38, 0.0, 2.34), sandstone_trim, bronze_mat, warm_oak)

	# Architectural Sprite3D seam accents (corner quoins, hanging vines & foundation grass tufts!)
	HD2DEnvironment.add_architectural_seam_accents(self, 5.18, 3.68, 2.44, true)

	# ==========================================================================
	# 6. Tight StaticBody3D Collision (leaves front steps & doorway recess walkable!)
	# ==========================================================================
	collision_body = get_node_or_null("BuildingCollision3D") as StaticBody3D
	if collision_body == null:
		collision_body = StaticBody3D.new()
		collision_body.name = "BuildingCollision3D"
		add_child(collision_body)
	if collision_body.get_child_count() == 0:
		# Rear solid hall core (behind the recessed sliding doorway!)
		_add_col_box(collision_body, "RearHallCol", Vector3(5.20, 3.0, 2.95), Vector3(0.0, 1.5, -0.35))
		# Left & Right front wall wings framing the open recessed doorway cleanly
		_add_col_box(collision_body, "FrontLeftWingCol", Vector3(1.80, 2.6, 0.72), Vector3(-1.72, 1.3, 1.44))
		_add_col_box(collision_body, "FrontRightWingCol", Vector3(1.80, 2.6, 0.72), Vector3(1.72, 1.3, 1.44))


func _build_stone_medbay_signpost(pos: Vector3, stone_mat: StandardMaterial3D, bronze_mat: StandardMaterial3D, wood_mat: StandardMaterial3D) -> void:
	var sign_root := Node3D.new()
	sign_root.name = "MedBayStoneSignpost3D"
	sign_root.position = pos
	HD2DEnvironment.add_ground_shadow_decal(sign_root, Vector3.ZERO, Vector2(0.85, 0.62), 0.45)
	# Carved sandstone pillar & plaque cap
	HD2DEnvironment.add_box(sign_root, Vector3(0.46, 0.16, 0.34), Vector3(0.0, 0.08, 0.0), stone_mat, true)
	HD2DEnvironment.add_box(sign_root, Vector3(0.30, 0.72, 0.22), Vector3(0.0, 0.48, 0.0), stone_mat, true)
	HD2DEnvironment.add_box(sign_root, Vector3(0.76, 0.44, 0.14), Vector3(0.0, 0.94, 0.02), bronze_mat, true)
	var sign_mat := StandardMaterial3D.new()
	var crest_t := HD2DEnvironment.load_pixel_tex("res://assets/interiors/medbay_wall_crest_plaque.png")
	if crest_t != null:
		sign_mat.albedo_texture = crest_t
	sign_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sign_mat.roughness = 0.68
	HD2DEnvironment.add_quad_screen(sign_root, Vector2(0.68, 0.36), Vector3(0.0, 0.94, 0.10), sign_mat)
	add_child(sign_root)


func _add_col_box(parent: StaticBody3D, col_name: String, sz: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.name = col_name
	var b := BoxShape3D.new()
	b.size = sz
	cs.shape = b
	cs.position = pos
	parent.add_child(cs)


func _process(delta: float) -> void:
	_anim_t += delta
	# Gentle organic breeze swaying the porch cycad ferns!
	for i in range(_swaying_ferns.size()):
		var sp := _swaying_ferns[i]
		if is_instance_valid(sp):
			sp.rotation.z = sin(_anim_t * 2.2 + float(i) * 1.45) * 0.055
	# Subtle living lantern warmth pulse on the glowing Amber-Crest light (scales brightly at Dusk & Night!)
	if is_instance_valid(crest_omni_light):
		var night_b: float = dusk_lights.get_blend_factor() if is_instance_valid(dusk_lights) else 0.0
		crest_omni_light.light_energy = lerpf(0.38, 1.75, night_b) + sin(_anim_t * 2.4) * lerpf(0.04, 0.12, night_b)

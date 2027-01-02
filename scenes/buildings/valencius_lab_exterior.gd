class_name ValenciusLabExterior
extends Node3D

## Reusable Landmark HD-2D Exterior for Professor Von Valencius's Paleo-Research Lab
## (Octopath Traveler × Pokémon Black 2 & White 2 Paleo-Tech Aesthetic).
## Features:
##  - Two-story weathered sandstone & dark basalt masonry with hammered-bronze brackets, dark timber beams,
##    overhanging 2F research floor with corbels, recessed warm (#FFE2A8) observation windows & rotating rooftop weather vane.
##  - Angled dark-indigo/bronze Paleo-Tech Solar Panel Arrays (roughness = 0.35) along the south roof pitch.
##  - Segmented glowing bronze-and-amber energy conduits (#FFA826, energy = 1.45, slow sine pulse) running from
##    the solar banks down the exterior masonry into a grounded Amber-Core Relay Box + warm OmniLight3D.
##  - Attached East-side Greenhouse Wing (Mesozoic Conservatory) with arched timber/bronze framing, translucent
##    paned glass (alpha = 0.48), layered interior giant cycad ferns, glowing amber-moss & prehistoric palms lit
##    by a warm-gold interior grow-lamp OmniLight3D, plus exterior potting bench, terracotta planters & rainwater barrel.
##  - Stepped basalt porch with bronze handrails, flanking warm lanterns, mounted Lab Plaque,
##    responsive animated LabDoor sliding glass doors, and tight walkable-porch StaticBody3D collision!

const SOLAR_PANEL_TEX_PATH: String = "res://assets/props/lab_solar_panel_array.png"
const OBS_WINDOW_TEX_PATH: String = "res://assets/props/lab_observation_window.png"
const GREENHOUSE_GLASS_TEX_PATH: String = "res://assets/props/lab_greenhouse_glass.png"
const CONSERVATORY_FLORA_TEX_PATH: String = "res://assets/props/lab_conservatory_flora.png"
const CYCAD_FERN_TEX_PATH: String = "res://assets/props/medbay_cycad_fern.png"
const LAB_PLAQUE_TEX_PATH: String = "res://assets/props/lab_amber_crest_plaque.png"

@export var building_id: String = "basalt_valencius_lab"
@export var interior_scene_path: String = "res://overworld/valencius_lab_interior.tscn"
@export var building_title: String = "VON VALENCIUS LAB"
@export var show_greenhouse_wing: bool = true
@export var show_mounted_plaque: bool = true

var door: LabDoor = null
var weather_vane_pivot: Node3D = null
var solar_array_root: Node3D = null
var amber_conduit_mat: StandardMaterial3D = null
var relay_box: Node3D = null
var relay_omni_light: OmniLight3D = null
var greenhouse_wing: Node3D = null
var greenhouse_grow_light: OmniLight3D = null
var lab_plaque_stand: Node3D = null
var collision_body: StaticBody3D = null
var dusk_lights: DuskLightController = null

var _swaying_flora: Array[Sprite3D] = []
var _anemometer_spinner: Node3D = null
var _anim_t: float = 0.0
var _built: bool = false


func _ready() -> void:
	build_exterior()


func build_exterior() -> void:
	if _built:
		return
	_built = true
	_swaying_flora.clear()

	dusk_lights = DuskLightController.new()
	dusk_lights.name = "DuskLightController"
	dusk_lights.enable_warm_flicker = false # Smooth custom living pulse handled cleanly below!
	add_child(dusk_lights)

	# ==========================================================================
	# Crisp Paleo-Research Institute Architecture (Alabaster Stone + Brushed Slate-Steel + Steel-Teal Roof!)
	# Zero rustic cabin wood — reads unmistakably as an iconic Pokémon Research Laboratory!
	# ==========================================================================
	var sandstone_mat := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/carved_masonry_hd2d.png",
		Color(0.87, 0.90, 0.94),
		Vector3(2.4, 1.4, 1.0),
		0.84,
		true
	)
	var sandstone_trim := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/carved_masonry_hd2d.png",
		Color(0.76, 0.81, 0.87),
		Vector3(1.6, 0.9, 1.0),
		0.86,
		true
	)
	var basalt_mat := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/cliff_rock_bw2.png",
		Color(0.26, 0.30, 0.37),
		Vector3(2.4, 1.2, 1.0),
		0.86,
		true
	)
	var basalt_step_mat := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/mossy_cobble_hd2d.png",
		Color(0.46, 0.50, 0.55),
		Vector3(2.0, 1.2, 1.0),
		0.88,
		true
	)
	var plaster_mat := HD2DEnvironment.make_interior_plaster_mat(Color(0.92, 0.94, 0.97))
	# Brushed Architectural Slate-Steel structural pillars, lintels & window mullions (replaces cabin brown timber!)
	var dark_timber := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/cliff_rock_bw2.png",
		Color(0.24, 0.30, 0.38),
		Vector3(2.0, 2.0, 1.0),
		0.48,
		true
	)
	dark_timber.metallic = 0.42
	var warm_oak := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/stone_ruin_bw2.png",
		Color(0.62, 0.68, 0.74),
		Vector3(2.0, 2.0, 1.0),
		0.46,
		true
	)
	warm_oak.metallic = 0.36
	var bronze_mat := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/stone_ruin_bw2.png",
		Color(0.56, 0.44, 0.26),
		Vector3(1.5, 1.5, 1.0),
		0.46,
		true
	)
	bronze_mat.metallic = 0.48

	var slate_roof_mat := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/carved_masonry_hd2d.png",
		Color(0.20, 0.34, 0.46),
		Vector3(3.2, 1.8, 1.0),
		0.72,
		true
	)
	slate_roof_mat.metallic = 0.22
	var slate_trim_mat := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/carved_masonry_hd2d.png",
		Color(0.16, 0.26, 0.36),
		Vector3(2.2, 1.2, 1.0),
		0.76,
		true
	)
	slate_trim_mat.metallic = 0.24

	# Glowing Amber Conduits Material (#FFA826, rich golden-amber glow without pure-white blowout!)
	amber_conduit_mat = StandardMaterial3D.new()
	amber_conduit_mat.albedo_color = Color(0.92, 0.54, 0.12, 1.0)
	amber_conduit_mat.emission_enabled = true
	amber_conduit_mat.emission = Color("#F5961C")
	amber_conduit_mat.emission_energy_multiplier = 1.18
	amber_conduit_mat.roughness = 0.30
	amber_conduit_mat.metallic = 0.14
	amber_conduit_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST

	# Recessed Bright Laboratory Observation Window Material (cool sky-cyan lab glow by day, warm lab light at dusk!)
	var obs_win_mat := StandardMaterial3D.new()
	if ResourceLoader.exists(OBS_WINDOW_TEX_PATH):
		obs_win_mat.albedo_texture = ResourceLoader.load(OBS_WINDOW_TEX_PATH) as Texture2D
		obs_win_mat.emission_texture = obs_win_mat.albedo_texture
	obs_win_mat.albedo_color = Color(0.82, 0.94, 1.0)
	obs_win_mat.emission_enabled = true
	obs_win_mat.emission = Color("#A8E4FF")
	obs_win_mat.emission_energy_multiplier = 0.38
	obs_win_mat.roughness = 0.22
	obs_win_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	dusk_lights.register_emissive_material(obs_win_mat, 0.36, 1.48)

	# ==========================================================================
	# 1. Ground Contact Shadow, Basalt Plinth & Two-Story Main Paleo-Tech Lab
	# ==========================================================================
	var shadow_w := 9.2 if show_greenhouse_wing else 6.6
	var shadow_x := 1.20 if show_greenhouse_wing else 0.0
	HD2DEnvironment.add_ground_shadow_decal(self, Vector3(shadow_x, 0.0, 0.10), Vector2(shadow_w, 5.15), 0.56)

	# Stepped Basalt Foundation Plinth
	HD2DEnvironment.add_box(self, Vector3(5.68, 0.28, 4.02), Vector3(0.0, 0.14, 0.0), basalt_mat, true)

	# 1F Weathered Sandstone + Basalt Dado Story — SPLIT cleanly around the recessed center doorway!
	# Rear solid masonry core (z: -1.87..+0.65)
	HD2DEnvironment.add_box(self, Vector3(5.36, 1.42, 2.52), Vector3(0.0, 0.99, -0.61), sandstone_mat, true)
	# Left & Right 1F front wings (leaving x: -0.82..+0.82 open for recessed sliding doors!)
	HD2DEnvironment.add_box(self, Vector3(1.86, 1.42, 1.24), Vector3(-1.75, 0.99, 1.25), sandstone_mat, true)
	HD2DEnvironment.add_box(self, Vector3(1.86, 1.42, 1.24), Vector3(1.75, 0.99, 1.25), sandstone_mat, true)
	# Dark Basalt Lower Masonry Dado Band wrapping the 1F base
	HD2DEnvironment.add_box(self, Vector3(5.44, 0.42, 2.58), Vector3(0.0, 0.49, -0.61), basalt_mat, true)
	HD2DEnvironment.add_box(self, Vector3(1.92, 0.42, 1.30), Vector3(-1.76, 0.49, 1.26), basalt_mat, true)
	HD2DEnvironment.add_box(self, Vector3(1.92, 0.42, 1.30), Vector3(1.76, 0.49, 1.26), basalt_mat, true)

	# Dark-Timber Columns & Hammered-Bronze Corner Reinforcement Brackets on 1F
	for cx in [-2.68, 2.68]:
		for cz in [-1.86, 1.86]:
			HD2DEnvironment.add_box(self, Vector3(0.22, 1.46, 0.22), Vector3(cx, 1.00, cz), dark_timber, true)
			# Hammered-bronze structural corner brackets (lower, mid & upper gusset plates!)
			for by in [0.46, 1.04, 1.58]:
				HD2DEnvironment.add_box(self, Vector3(0.30, 0.16, 0.30), Vector3(cx, by, cz), bronze_mat, true)
	for mid_x in [-1.00, 1.00]:
		HD2DEnvironment.add_box(self, Vector3(0.18, 1.46, 0.18), Vector3(mid_x, 1.00, 1.86), dark_timber, true)

	# 2F Overhanging Research Floor (projects cleanly +0.19m beyond 1F walls on carved timber/bronze corbels!)
	for corb_x in [-2.58, -1.66, -0.88, 0.88, 1.66, 2.58]:
		HD2DEnvironment.add_box(self, Vector3(0.16, 0.22, 0.26), Vector3(corb_x, 1.62, 1.94), dark_timber, true)
		HD2DEnvironment.add_box(self, Vector3(0.20, 0.08, 0.28), Vector3(corb_x, 1.72, 1.96), bronze_mat, true)
	for corb_z in [-1.52, -0.52, 0.52, 1.52]:
		HD2DEnvironment.add_box(self, Vector3(0.26, 0.22, 0.16), Vector3(-2.76, 1.62, corb_z), dark_timber, true)
		HD2DEnvironment.add_box(self, Vector3(0.26, 0.22, 0.16), Vector3(2.76, 1.62, corb_z), dark_timber, true)

	# Heavy 2F Belt Course + Overhanging Sandstone/Cream Research Story + Roof Eaves Cornice
	HD2DEnvironment.add_box(self, Vector3(5.86, 0.16, 4.18), Vector3(0.0, 1.76, 0.0), dark_timber, true)
	HD2DEnvironment.add_box(self, Vector3(5.74, 1.28, 4.08), Vector3(0.0, 2.44, 0.0), plaster_mat, true)
	HD2DEnvironment.add_box(self, Vector3(5.80, 0.34, 4.14), Vector3(0.0, 1.98, 0.0), sandstone_trim, true)
	HD2DEnvironment.add_box(self, Vector3(5.96, 0.16, 4.28), Vector3(0.0, 3.12, 0.0), dark_timber, true)

	# 2F Timber Pillars & Hammered-Bronze Corner Brackets
	for cx2 in [-2.86, -1.04, 1.04, 2.86]:
		HD2DEnvironment.add_box(self, Vector3(0.20, 1.32, 0.20), Vector3(cx2, 2.44, 2.02), dark_timber, true)
		HD2DEnvironment.add_box(self, Vector3(0.20, 1.32, 0.20), Vector3(cx2, 2.44, -2.02), dark_timber, true)
	for cx_b in [-2.86, 2.86]:
		for cz_b in [-2.02, 2.02]:
			HD2DEnvironment.add_box(self, Vector3(0.28, 0.18, 0.28), Vector3(cx_b, 2.98, cz_b), bronze_mat, true)
			HD2DEnvironment.add_box(self, Vector3(0.28, 0.18, 0.28), Vector3(cx_b, 1.88, cz_b), bronze_mat, true)

	# Recessed Warm Laboratory Observation Windows (#FFE2A8 glow!)
	# 1F Left Wide Research Window + 1F Right Upper Clerestory Pane (above Relay Box)
	_add_recessed_window(Vector3(-1.82, 1.12, 1.87), Vector2(1.18, 0.78), dark_timber, bronze_mat, sandstone_trim, obs_win_mat)
	_add_recessed_window(Vector3(1.82, 1.30, 1.87), Vector2(0.96, 0.44), dark_timber, bronze_mat, sandstone_trim, obs_win_mat)
	# 2F Panoramic Tri-Bay Observation Windows across front overhang!
	for wx2 in [-1.94, 0.0, 1.94]:
		var ww2 := 1.24 if absf(wx2) > 0.5 else 1.48
		_add_recessed_window(Vector3(wx2, 2.48, 2.04), Vector2(ww2, 0.78), dark_timber, bronze_mat, sandstone_trim, obs_win_mat)
	# West Flank Observation Windows (1F & 2F)
	for wy_side in [1.10, 2.48]:
		var side_x := -2.69 if wy_side < 1.5 else -2.87
		HD2DEnvironment.add_box(self, Vector3(0.14, 0.84, 1.34), Vector3(side_x, wy_side, 0.0), dark_timber, true)
		HD2DEnvironment.add_box(self, Vector3(0.16, 0.68, 1.14), Vector3(side_x - 0.01, wy_side, 0.0), obs_win_mat, false)

	# ==========================================================================
	# 2. Pitched Slate Roof, Rotating Weather Vane & Paleo-Tech Solar Arrays
	# ==========================================================================
	# Solid Stepped Gable Masonry Core strictly bounded inside the 31-degree pitched roof slopes (zero roof/solar clipping!)
	HD2DEnvironment.add_box(self, Vector3(5.68, 0.40, 2.84), Vector3(0.0, 3.32, 0.0), sandstone_trim, true)
	HD2DEnvironment.add_box(self, Vector3(5.64, 0.40, 1.54), Vector3(0.0, 3.72, 0.0), sandstone_mat, true)
	HD2DEnvironment.add_box(self, Vector3(5.60, 0.36, 0.52), Vector3(0.0, 4.10, 0.0), basalt_mat, true)

	# Pitched Double-Slope Weathered Slate Roof Slabs (31-degree south & north slopes!)
	HD2DEnvironment.add_box(self, Vector3(6.22, 0.24, 2.60), Vector3(0.0, 3.88, 1.08), slate_roof_mat, true, Vector3(31.0, 0.0, 0.0))
	HD2DEnvironment.add_box(self, Vector3(6.22, 0.24, 2.60), Vector3(0.0, 3.88, -1.08), slate_trim_mat, true, Vector3(-31.0, 0.0, 0.0))
	# Hammered-Bronze Roof Ridge Beam & Gable Fascia Trim
	HD2DEnvironment.add_box(self, Vector3(6.30, 0.20, 0.28), Vector3(0.0, 4.60, 0.0), bronze_mat, true)
	for gx in [-3.08, 3.08]:
		HD2DEnvironment.add_box(self, Vector3(0.14, 0.28, 2.66), Vector3(gx, 3.90, 1.08), bronze_mat, true, Vector3(31.0, 0.0, 0.0))
		HD2DEnvironment.add_box(self, Vector3(0.14, 0.28, 2.66), Vector3(gx, 3.90, -1.08), bronze_mat, true, Vector3(-31.0, 0.0, 0.0))

	# Paleo-Tech Solar Panel Arrays (mounted proudly along the south-facing roof pitch, roughness = 0.35!)
	if building_id != "fernhollow_ginkgo_lab":
		_build_solar_panel_arrays(bronze_mat)
	if building_id != "fusion_splice_lab":
		_build_rooftop_weather_vane(bronze_mat)
	if building_id not in ["cycad_fuse_crucible_lab","fusion_splice_lab"]:
		_build_observatory_cupola(bronze_mat, slate_trim_mat)
	if building_id != "fernhollow_ginkgo_lab":
		_build_rooftop_telemetry_dish(bronze_mat, dark_timber)
	_build_branch_crest()

	# ==========================================================================
	# 3. Glowing Amber Conduits & Grounded Amber-Core Relay Box
	# ==========================================================================
	_build_amber_conduits_and_relay_box(basalt_mat, bronze_mat)

	# ==========================================================================
	# 4. Stepped Basalt Porch, Bronze Handrails, Lanterns, Plaque & LabDoor
	# ==========================================================================
	_build_entrance_porch_and_door(basalt_step_mat, sandstone_trim, dark_timber, bronze_mat)

	# ==========================================================================
	# 5. Attached East-Side Greenhouse Wing (Mesozoic Conservatory) & Dressing
	# ==========================================================================
	if show_greenhouse_wing:
		_build_greenhouse_wing(basalt_mat, sandstone_mat, sandstone_trim, dark_timber, warm_oak, bronze_mat)

	# Architectural Sprite3D seam accents (corner quoins, hanging vines & foundation grass tufts!)
	HD2DEnvironment.add_architectural_seam_accents(self, 5.68, 4.02, 3.06, true)

	# ==========================================================================
	# 6. Grounded StaticBody3D Collision (leaves porch steps & doorway walkable!)
	# ==========================================================================
	collision_body = get_node_or_null("BuildingCollision3D") as StaticBody3D
	if collision_body == null:
		collision_body = StaticBody3D.new()
		collision_body.name = "BuildingCollision3D"
		add_child(collision_body)
	if collision_body.get_child_count() == 0:
		# Main lab rear core behind recessed sliding doors
		_add_col_box(collision_body, "RearMainLabCol", Vector3(5.54, 3.4, 2.86), Vector3(0.0, 1.7, -0.44))
		# Front-left wall wing (framing open doorway & plaque alcove)
		_add_col_box(collision_body, "FrontLeftWingCol", Vector3(1.94, 3.0, 0.90), Vector3(-1.80, 1.5, 1.44))
		# Front-right wall wing + Amber-Core Relay Box footprint
		_add_col_box(collision_body, "FrontRightAndRelayCol", Vector3(2.04, 3.0, 1.24), Vector3(1.86, 1.5, 1.62))
		# Attached East Greenhouse Wing + Exterior Potting Bench & Rainwater Barrel
		if show_greenhouse_wing:
			_add_col_box(collision_body, "GreenhouseWingCol", Vector3(2.68, 2.6, 3.24), Vector3(3.98, 1.3, 0.24))


func _add_recessed_window(
	pos: Vector3,
	sz: Vector2,
	frame_mat: StandardMaterial3D,
	bronze_mat: StandardMaterial3D,
	sill_mat: StandardMaterial3D,
	glass_mat: StandardMaterial3D
) -> void:
	# Outer dark timber frame + bronze top lintel + recessed glowing lab window quad + sandstone sill
	HD2DEnvironment.add_box(self, Vector3(sz.x + 0.18, sz.y + 0.18, 0.14), pos, frame_mat, true)
	HD2DEnvironment.add_box(self, Vector3(sz.x + 0.24, 0.08, 0.18), pos + Vector3(0.0, sz.y * 0.5 + 0.10, 0.02), bronze_mat, true)
	HD2DEnvironment.add_box(self, Vector3(sz.x + 0.26, 0.10, 0.24), pos + Vector3(0.0, -sz.y * 0.5 - 0.10, 0.05), sill_mat, true)
	HD2DEnvironment.add_quad_screen(self, sz, pos + Vector3(0.0, 0.0, 0.078), glass_mat)


func _build_branch_crest() -> void:
	const Craft = preload("res://scripts/hd2d/town_craft.gd")
	if not Craft.PLACES.has(building_id):
		return
	var trim := Craft.new()
	add_child(trim)
	trim.prepare(building_id)
	var plaque := Label3D.new()
	plaque.text = {
		"bone":"VON VALENCIUS", "helix":"CRUCIBLE",
		"fern":"GINKGO", "relay":"SPLICE"
	}.get(trim.theme, "LAB")
	plaque.font_size = 52
	plaque.outline_size = 4
	plaque.pixel_size = .0038
	plaque.position = Vector3(0,2.34,2.56)
	plaque.modulate = Color("ffe3a3")
	trim.add_child(plaque)
	match trim.theme:
		"bone":
			trim.mark(Vector3(0,4.64,1.07),1.02)
			trim.bar(Vector3(0,4.66,0),Vector3(0,4.66,1.06),.081,trim.brass)
		"fern":
			for d in [-1,1]:
				for j in 4:
					var base := Vector3(d*(.61+.54*j),3.36,2.16)
					trim.bar(base,base+Vector3(0,1.34,-2.15),.056,trim.brass)
					trim.mark(base+Vector3.UP*.19,.68+.16*(j%2))
			trim.mark(Vector3(2.26,5.13,0),1.13)
		"helix","relay":
			for i in ([-1,0,1] if trim.theme == "relay" else [0]):
				var point := Vector3(i*1.09,4.72,0)
				var h := 1.73 if i == 0 else .91
				trim.bar(point-Vector3.UP*.08,point+Vector3.UP*.11,.43,trim.dark)
				trim.mark(point+Vector3.UP*h*.58,h)
				trim.arc(point+Vector3.UP*h*.58,h*.54,h*.57,.028,trim.gleam,true)


func _build_solar_panel_arrays(bronze_mat: StandardMaterial3D) -> void:
	solar_array_root = Node3D.new()
	solar_array_root.name = "PaleoTechSolarArrays"
	add_child(solar_array_root)

	var solar_mat := StandardMaterial3D.new()
	if ResourceLoader.exists(SOLAR_PANEL_TEX_PATH):
		solar_mat.albedo_texture = ResourceLoader.load(SOLAR_PANEL_TEX_PATH) as Texture2D
	solar_mat.albedo_color = Color(0.95, 0.97, 1.0)
	solar_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	solar_mat.roughness = 0.35 # Crisp sunlit specular glint across dark-indigo silicon cells!
	solar_mat.metallic = 0.24

	for sx in [-1.42, 1.42]:
		var bank := Node3D.new()
		bank.name = "SolarBank_%s" % ("West" if sx < 0.0 else "East")
		bank.position = Vector3(sx, 4.02, 1.18)
		bank.rotation_degrees = Vector3(31.0, 0.0, 0.0)
		solar_array_root.add_child(bank)

		# Bronze mounting stanchions holding the array cleanly proud of the slate roof
		for rx in [-0.88, 0.88]:
			for rz in [-0.52, 0.52]:
				HD2DEnvironment.add_box(bank, Vector3(0.10, 0.22, 0.10), Vector3(rx, -0.10, rz), bronze_mat, true)

		# Hammered-bronze structural backing tray
		HD2DEnvironment.add_box(bank, Vector3(2.30, 0.09, 1.56), Vector3(0.0, 0.0, 0.0), bronze_mat, true)
		# Crisp pixel-art dark-indigo photovoltaic panel surface facing sky & sun!
		var face := MeshInstance3D.new()
		face.name = "SolarCellsFace"
		var qm := QuadMesh.new()
		qm.size = Vector2(2.18, 1.44)
		face.mesh = qm
		face.position = Vector3(0.0, 0.052, 0.0)
		face.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		face.material_override = solar_mat
		face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bank.add_child(face)
		# Subtle amber junction box on bottom center edge of each solar array
		HD2DEnvironment.add_box(bank, Vector3(0.32, 0.10, 0.12), Vector3(0.0, 0.03, 0.78), bronze_mat, true)
		HD2DEnvironment.add_box(bank, Vector3(0.20, 0.06, 0.06), Vector3(0.0, 0.05, 0.83), amber_conduit_mat, false)


func _build_rooftop_weather_vane(bronze_mat: StandardMaterial3D) -> void:
	var mast_root := Node3D.new()
	mast_root.name = "AtmosphericSensorMast"
	mast_root.position = Vector3(-2.46, 4.54, 0.08)
	add_child(mast_root)

	# Heavy hammered-bronze roof saddle & vertical mast pole
	HD2DEnvironment.add_box(mast_root, Vector3(0.42, 0.14, 0.42), Vector3(0.0, 0.07, 0.0), bronze_mat, true)
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.045
	pm.bottom_radius = 0.065
	pm.height = 0.88
	pm.radial_segments = 8
	pole.mesh = pm
	pole.position = Vector3(0.0, 0.50, 0.0)
	pole.material_override = bronze_mat
	pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mast_root.add_child(pole)

	# Cardinal compass cross-arms (N/S/E/W)
	HD2DEnvironment.add_box(mast_root, Vector3(0.76, 0.04, 0.04), Vector3(0.0, 0.58, 0.0), bronze_mat, true)
	HD2DEnvironment.add_box(mast_root, Vector3(0.04, 0.04, 0.76), Vector3(0.0, 0.58, 0.0), bronze_mat, true)

	# Gently Rotating Weather Vane Pivot (arrow + tail fin + glowing amber atmospheric bead!)
	weather_vane_pivot = Node3D.new()
	weather_vane_pivot.name = "WeatherVanePivot"
	weather_vane_pivot.position = Vector3(0.0, 0.80, 0.0)
	mast_root.add_child(weather_vane_pivot)
	HD2DEnvironment.add_box(weather_vane_pivot, Vector3(0.92, 0.05, 0.05), Vector3(0.0, 0.0, 0.0), bronze_mat, true)
	HD2DEnvironment.add_box(weather_vane_pivot, Vector3(0.24, 0.18, 0.03), Vector3(-0.38, 0.04, 0.0), bronze_mat, true)
	HD2DEnvironment.add_box(weather_vane_pivot, Vector3(0.18, 0.14, 0.05), Vector3(0.44, 0.0, 0.0), amber_conduit_mat, false)

	# Spinning 3-Cup Anemometer Crown at the very top!
	_anemometer_spinner = Node3D.new()
	_anemometer_spinner.name = "AnemometerSpinner"
	_anemometer_spinner.position = Vector3(0.0, 0.96, 0.0)
	mast_root.add_child(_anemometer_spinner)
	HD2DEnvironment.add_box(_anemometer_spinner, Vector3(0.12, 0.12, 0.12), Vector3.ZERO, amber_conduit_mat, false)
	for ci in range(3):
		var ang := float(ci) * (TAU / 3.0)
		var arm := Node3D.new()
		arm.rotation.y = ang
		_anemometer_spinner.add_child(arm)
		HD2DEnvironment.add_box(arm, Vector3(0.32, 0.03, 0.03), Vector3(0.16, 0.0, 0.0), bronze_mat, false)
		HD2DEnvironment.add_box(arm, Vector3(0.09, 0.10, 0.09), Vector3(0.32, 0.0, 0.0), bronze_mat, true)


func _build_observatory_cupola(bronze_mat: StandardMaterial3D, slate_trim_mat: StandardMaterial3D) -> void:
	## Sculpted Pokémon Research Lab Glass-Teal & Bronze Observatory Dome crowning the ridge (framed cleanly in viewport!).
	var cup := Node3D.new()
	cup.name = "LabObservatoryCupola"
	cup.position = Vector3(0.0, 4.28, -0.04)
	add_child(cup)

	var drum := MeshInstance3D.new()
	var dcyl := CylinderMesh.new()
	dcyl.top_radius = 1.06
	dcyl.bottom_radius = 1.12
	dcyl.height = 0.38
	dcyl.radial_segments = 16
	drum.mesh = dcyl
	drum.position = Vector3(0.0, 0.16, 0.0)
	drum.material_override = slate_trim_mat
	drum.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	cup.add_child(drum)

	var ring := MeshInstance3D.new()
	var rcyl := CylinderMesh.new()
	rcyl.top_radius = 1.14
	rcyl.bottom_radius = 1.14
	rcyl.height = 0.12
	rcyl.radial_segments = 16
	ring.mesh = rcyl
	ring.position = Vector3(0.0, 0.36, 0.0)
	ring.material_override = bronze_mat
	cup.add_child(ring)

	var dome_mat := StandardMaterial3D.new()
	dome_mat.albedo_color = Color(0.28, 0.58, 0.72, 0.94)
	dome_mat.emission_enabled = true
	dome_mat.emission = Color("#3ABCE0")
	dome_mat.emission_energy_multiplier = 0.34
	dome_mat.roughness = 0.24
	dome_mat.metallic = 0.28
	dome_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if is_instance_valid(dusk_lights):
		dusk_lights.register_emissive_material(dome_mat, 0.32, 1.18)

	var dome := MeshInstance3D.new()
	var dsph := SphereMesh.new()
	dsph.radius = 0.98
	dsph.height = 1.12
	dsph.radial_segments = 16
	dsph.rings = 8
	dsph.is_hemisphere = true
	dome.mesh = dsph
	dome.position = Vector3(0.0, 0.40, 0.0)
	dome.material_override = dome_mat
	cup.add_child(dome)

	# High-contrast Observatory Shutter Arch & Meridional Ribs + Compact Amber Beacon Finial
	var shutter := MeshInstance3D.new()
	var storus := TorusMesh.new()
	storus.inner_radius = 0.88
	storus.outer_radius = 1.03
	storus.rings = 20
	storus.ring_segments = 8
	shutter.mesh = storus
	shutter.position = Vector3(0.0, 0.40, 0.0)
	shutter.rotation_degrees = Vector3(0.0, 90.0, 90.0)
	shutter.material_override = slate_trim_mat
	cup.add_child(shutter)
	var rib_ew := MeshInstance3D.new()
	var rtorus := TorusMesh.new()
	rtorus.inner_radius = 0.91
	rtorus.outer_radius = 1.01
	rtorus.rings = 20
	rtorus.ring_segments = 6
	rib_ew.mesh = rtorus
	rib_ew.position = Vector3(0.0, 0.40, 0.0)
	rib_ew.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	rib_ew.material_override = bronze_mat
	cup.add_child(rib_ew)

	var finial := MeshInstance3D.new()
	var fcyl := CylinderMesh.new()
	fcyl.top_radius = 0.04
	fcyl.bottom_radius = 0.18
	fcyl.height = 0.36
	fcyl.radial_segments = 8
	finial.mesh = fcyl
	finial.position = Vector3(0.0, 1.06, 0.0)
	finial.material_override = bronze_mat
	cup.add_child(finial)
	var orb := MeshInstance3D.new()
	var osph := SphereMesh.new()
	osph.radius = 0.11
	osph.height = 0.22
	osph.radial_segments = 8
	osph.rings = 6
	orb.mesh = osph
	orb.position = Vector3(0.0, 1.28, 0.0)
	orb.material_override = amber_conduit_mat
	cup.add_child(orb)


func _build_rooftop_telemetry_dish(bronze_mat: StandardMaterial3D, steel_mat: StandardMaterial3D) -> void:
	## Angled Amber-Grid Telemetry Satellite Dish on East Roof Ridge (balances west anemometer mast!).
	var dish_root := Node3D.new()
	dish_root.name = "AmberGridTelemetryDish"
	dish_root.position = Vector3(2.38, 4.54, -0.04)
	add_child(dish_root)

	HD2DEnvironment.add_box(dish_root, Vector3(0.46, 0.14, 0.46), Vector3(0.0, 0.07, 0.0), steel_mat, true)
	var stalk := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.07
	sm.bottom_radius = 0.10
	sm.height = 0.56
	sm.radial_segments = 8
	stalk.mesh = sm
	stalk.position = Vector3(0.0, 0.36, 0.0)
	stalk.material_override = steel_mat
	dish_root.add_child(stalk)

	var dish_pivot := Node3D.new()
	dish_pivot.position = Vector3(0.0, 0.68, 0.0)
	dish_pivot.rotation_degrees = Vector3(-34.0, -24.0, 0.0)
	dish_root.add_child(dish_pivot)

	var dish_mi := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.64
	dm.bottom_radius = 0.18
	dm.height = 0.22
	dm.radial_segments = 14
	dish_mi.mesh = dm
	dish_mi.material_override = HD2DEnvironment.make_interior_plaster_mat(Color(0.86, 0.90, 0.94))
	dish_pivot.add_child(dish_mi)
	var rim_mi := MeshInstance3D.new()
	var rtm := TorusMesh.new()
	rtm.inner_radius = 0.58
	rtm.outer_radius = 0.66
	rtm.rings = 14
	rtm.ring_segments = 6
	rim_mi.mesh = rtm
	rim_mi.position = Vector3(0.0, 0.11, 0.0)
	rim_mi.material_override = bronze_mat
	dish_pivot.add_child(rim_mi)
	HD2DEnvironment.add_box(dish_pivot, Vector3(0.05, 0.42, 0.05), Vector3(0.0, 0.26, 0.0), bronze_mat, false)
	HD2DEnvironment.add_box(dish_pivot, Vector3(0.11, 0.11, 0.11), Vector3(0.0, 0.48, 0.0), amber_conduit_mat, false)


func _build_amber_conduits_and_relay_box(basalt_mat: StandardMaterial3D, bronze_mat: StandardMaterial3D) -> void:
	var cond_root := Node3D.new()
	cond_root.name = "AmberConduits"
	add_child(cond_root)

	# 1. Horizontal Rooftop Collector Pipe linking West & East Solar Arrays clearly along the front eaves (y=3.18, z=2.26)!
	_add_segmented_pipe(cond_root, Vector3(-1.42, 3.18, 2.26), Vector3(2.50, 3.18, 2.26), 0.068, bronze_mat, 6)
	# Drop risers from each solar panel junction box cleanly into the collector manifold
	_add_segmented_pipe(cond_root, Vector3(-1.42, 3.60, 1.88), Vector3(-1.42, 3.18, 2.26), 0.056, bronze_mat, 1)
	_add_segmented_pipe(cond_root, Vector3(1.42, 3.60, 1.88), Vector3(1.42, 3.18, 2.26), 0.056, bronze_mat, 1)

	# 2. Twin Parallel Segmented Bronze-and-Amber Energy Pipes descending the exterior east-front masonry!
	for px_off in [2.38, 2.54]:
		# Jog neatly from front eave manifold onto 2F exterior masonry (z: 2.26 -> 2.10)
		_add_segmented_pipe(cond_root, Vector3(px_off, 3.18, 2.26), Vector3(px_off, 3.14, 2.10), 0.056, bronze_mat, 1)
		# Upper 2F descent (y: 3.14 -> 1.76, z = 2.10)
		_add_segmented_pipe(cond_root, Vector3(px_off, 3.14, 2.10), Vector3(px_off, 1.76, 2.10), 0.058, bronze_mat, 3)
		# Overhang jog inward under 2F corbel (z: 2.10 -> 1.94)
		_add_segmented_pipe(cond_root, Vector3(px_off, 1.76, 2.10), Vector3(px_off, 1.70, 1.94), 0.055, bronze_mat, 1)
		# Lower 1F descent (y: 1.70 -> 0.86, z = 1.94)
		_add_segmented_pipe(cond_root, Vector3(px_off, 1.70, 1.94), Vector3(px_off, 0.86, 1.94), 0.058, bronze_mat, 2)
		# Horizontal feeder elbow straight into the grounded Amber-Core Relay Box!
		_add_segmented_pipe(cond_root, Vector3(px_off, 0.86, 1.94), Vector3(2.12, 0.86, 1.98), 0.055, bronze_mat, 1)

	# Secondary Amber Conduit Branch feeding power from main lab directly into the East Greenhouse grow-lamp!
	if show_greenhouse_wing:
		_add_segmented_pipe(cond_root, Vector3(2.54, 1.62, 1.94), Vector3(2.84, 1.62, 1.32), 0.052, bronze_mat, 2)

	# 3. Grounded Amber-Core Relay Box beside the right entrance porch!
	relay_box = Node3D.new()
	relay_box.name = "AmberCoreRelayBox"
	relay_box.position = Vector3(1.94, 0.0, 2.04)
	add_child(relay_box)

	HD2DEnvironment.add_ground_shadow_decal(relay_box, Vector3(0.0, 0.0, 0.06), Vector2(1.26, 0.92), 0.48)
	# Basalt concrete mounting plinth
	HD2DEnvironment.add_box(relay_box, Vector3(1.02, 0.14, 0.72), Vector3(0.0, 0.07, 0.0), basalt_mat, true)
	# Hammered-bronze heavy transformer housing & weathered angled rain hood
	HD2DEnvironment.add_box(relay_box, Vector3(0.84, 0.94, 0.54), Vector3(0.0, 0.60, 0.0), bronze_mat, true)
	HD2DEnvironment.add_box(relay_box, Vector3(0.92, 0.12, 0.62), Vector3(0.0, 1.10, 0.02), bronze_mat, true, Vector3(10.0, 0.0, 0.0))
	# Side cooling fins
	for fy in [0.40, 0.58, 0.76]:
		HD2DEnvironment.add_box(relay_box, Vector3(0.92, 0.06, 0.42), Vector3(0.0, fy, 0.0), basalt_mat, true)
	# Recessed glowing Amber-Core Glass Cylinder + 3 Vertical Charge Indicator Bars on the front face!
	var core_cyl := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.14
	cm.bottom_radius = 0.14
	cm.height = 0.58
	cm.radial_segments = 10
	core_cyl.mesh = cm
	core_cyl.position = Vector3(-0.16, 0.62, 0.25)
	core_cyl.material_override = amber_conduit_mat
	core_cyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	relay_box.add_child(core_cyl)
	# Bronze protective guard rings around the glowing Amber Core cylinder
	for gy in [0.38, 0.62, 0.86]:
		HD2DEnvironment.add_box(relay_box, Vector3(0.36, 0.045, 0.08), Vector3(-0.16, gy, 0.28), bronze_mat, false)
	# 3 stepped glowing Amber-Grid charge bars on the right half of the relay panel
	for bi in range(3):
		HD2DEnvironment.add_box(relay_box, Vector3(0.24, 0.10, 0.05), Vector3(0.20, 0.44 + float(bi) * 0.18, 0.27), amber_conduit_mat, false)

	# Localized warm OmniLight3D pooling amber glow from the Relay Box onto the porch stone & grass!
	relay_omni_light = OmniLight3D.new()
	relay_omni_light.name = "RelayBoxWarmLight"
	relay_omni_light.position = Vector3(1.94, 0.82, 2.52)
	relay_omni_light.light_color = Color("#FFA826")
	relay_omni_light.light_energy = 1.25
	relay_omni_light.omni_range = 3.4
	relay_omni_light.omni_attenuation = 1.42
	relay_omni_light.shadow_enabled = false
	add_child(relay_omni_light)
	if is_instance_valid(dusk_lights):
		dusk_lights.register_light(relay_omni_light, 1.72, 0.35, 0.0)
		dusk_lights.register_emissive_material(amber_conduit_mat, 1.42, 1.76)


func _add_segmented_pipe(
	parent: Node3D,
	p0: Vector3,
	p1: Vector3,
	radius: float,
	collar_mat: StandardMaterial3D,
	segments: int
) -> void:
	var delta := p1 - p0
	var length := delta.length()
	if length < 0.01:
		return
	var mid := (p0 + p1) * 0.5
	var pipe := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = length
	cyl.radial_segments = 8
	pipe.mesh = cyl
	pipe.material_override = amber_conduit_mat
	pipe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pipe.position = mid
	# Align cylinder's Y-axis along delta cleanly
	var dir := delta.normalized()
	if absf(dir.dot(Vector3.UP)) > 0.999:
		pipe.rotation = Vector3.ZERO
	else:
		var up_axis := dir
		var right_axis := Vector3.UP.cross(up_axis).normalized()
		if right_axis.length_squared() < 0.001:
			right_axis = Vector3.RIGHT
		var fwd_axis := right_axis.cross(up_axis).normalized()
		pipe.basis = Basis(right_axis, up_axis, fwd_axis)
	parent.add_child(pipe)

	# Hammered-bronze clamping collars spaced cleanly along the glowing amber conduit!
	var count := maxi(1, segments)
	for i in range(count + 1):
		var t := float(i) / float(count)
		var cpos := p0.lerp(p1, t)
		var col := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = radius * 1.48
		cm.bottom_radius = radius * 1.48
		cm.height = 0.085
		cm.radial_segments = 8
		col.mesh = cm
		col.material_override = collar_mat
		col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		col.position = cpos
		col.basis = pipe.basis
		parent.add_child(col)


func _build_entrance_porch_and_door(
	basalt_step_mat: StandardMaterial3D,
	sandstone_trim: StandardMaterial3D,
	dark_timber: StandardMaterial3D,
	bronze_mat: StandardMaterial3D
) -> void:
	# 1. Wide Stepped Basalt Entrance Porch (3 walkable stone tiers descending south!)
	HD2DEnvironment.add_box(self, Vector3(2.38, 0.24, 0.68), Vector3(0.0, 0.12, 2.02), basalt_step_mat, false)
	HD2DEnvironment.add_box(self, Vector3(2.58, 0.16, 0.36), Vector3(0.0, 0.08, 2.42), basalt_step_mat, false)
	HD2DEnvironment.add_box(self, Vector3(2.76, 0.09, 0.34), Vector3(0.0, 0.045, 2.72), basalt_step_mat, false)
	# Subtle hammered-bronze step nosing strips
	HD2DEnvironment.add_box(self, Vector3(2.38, 0.03, 0.04), Vector3(0.0, 0.24, 2.35), bronze_mat, false)
	HD2DEnvironment.add_box(self, Vector3(2.58, 0.03, 0.04), Vector3(0.0, 0.16, 2.59), bronze_mat, false)

	# 2. Brushed-Bronze Tubular Handrails flanking both sides of the porch steps!
	for rx in [-1.14, 1.14]:
		# Upper & lower bronze handrail stanchion posts
		HD2DEnvironment.add_box(self, Vector3(0.09, 0.72, 0.09), Vector3(rx, 0.56, 2.28), bronze_mat, true)
		HD2DEnvironment.add_box(self, Vector3(0.09, 0.58, 0.09), Vector3(rx, 0.34, 2.84), bronze_mat, true)
		# Sloped bronze top rail + lower safety bar
		HD2DEnvironment.add_box(self, Vector3(0.08, 0.07, 0.68), Vector3(rx, 0.76, 2.56), bronze_mat, true, Vector3(22.0, 0.0, 0.0))
		HD2DEnvironment.add_box(self, Vector3(0.05, 0.05, 0.64), Vector3(rx, 0.54, 2.56), bronze_mat, false, Vector3(22.0, 0.0, 0.0))
		# Heavy dark-timber portico support columns anchored on sandstone pedestals
		HD2DEnvironment.add_box(self, Vector3(0.24, 0.24, 0.24), Vector3(rx, 0.34, 2.28), sandstone_trim, true)
		HD2DEnvironment.add_box(self, Vector3(0.16, 1.72, 0.16), Vector3(rx, 1.24, 2.28), dark_timber, true)

	# 3. Protective Timber & Brushed-Bronze Entrance Portico Canopy
	HD2DEnvironment.add_box(self, Vector3(2.64, 0.12, 0.92), Vector3(0.0, 2.04, 2.12), dark_timber, true)
	HD2DEnvironment.add_box(self, Vector3(2.76, 0.14, 1.00), Vector3(0.0, 2.14, 2.14), bronze_mat, true, Vector3(12.0, 0.0, 0.0))

	# Prominent Hammered-Bronze "VON VALENCIUS LAB" Facade Crest Sign mounted over the portico lip!
	var plaque_mat := StandardMaterial3D.new()
	if ResourceLoader.exists(LAB_PLAQUE_TEX_PATH):
		plaque_mat.albedo_texture = ResourceLoader.load(LAB_PLAQUE_TEX_PATH) as Texture2D
	plaque_mat.albedo_color = Color.WHITE
	plaque_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	plaque_mat.roughness = 0.52
	plaque_mat.metallic = 0.36
	HD2DEnvironment.add_box(self, Vector3(2.44, 0.44, 0.10), Vector3(0.0, 2.34, 2.48), bronze_mat, true)
	HD2DEnvironment.add_quad_screen(self, Vector2(2.38, 0.40), Vector3(0.0, 2.34, 2.54), plaque_mat)

	# 4. Flanking Warm Porch Lanterns (DuskLightController managed OmniLight3D!)
	var lantern_glow := HD2DEnvironment.make_emissive_mat(Color("#FFB84D"), 0.35).duplicate() as StandardMaterial3D
	dusk_lights.register_emissive_material(lantern_glow, 0.32, 1.62)
	for lx in [-1.14, 1.14]:
		HD2DEnvironment.add_box(self, Vector3(0.08, 0.08, 0.24), Vector3(lx, 1.62, 2.40), bronze_mat, true)
		HD2DEnvironment.add_box(self, Vector3(0.18, 0.24, 0.18), Vector3(lx, 1.48, 2.48), lantern_glow, false)
		HD2DEnvironment.add_box(self, Vector3(0.22, 0.06, 0.22), Vector3(lx, 1.62, 2.48), bronze_mat, true)
		HD2DEnvironment.add_box(self, Vector3(0.20, 0.05, 0.20), Vector3(lx, 1.34, 2.48), bronze_mat, true)
		var porch_lt := HD2DEnvironment.add_omni_glow(self, Vector3(lx, 1.46, 2.62), Color("#FFB84D"), 0.0, 3.6)
		dusk_lights.register_light(porch_lt, 1.55, 0.0, 0.05)

	# 5. Mounted Lab Plaque Pedestal beside the west porch steps ([E]: Fossil Revival & Amber-Grid Studies)
	if show_mounted_plaque:
		lab_plaque_stand = Node3D.new()
		lab_plaque_stand.name = "MountedLabPlaque3D"
		lab_plaque_stand.position = Vector3(-1.82, 0.0, 2.32)
		add_child(lab_plaque_stand)
		HD2DEnvironment.add_ground_shadow_decal(lab_plaque_stand, Vector3.ZERO, Vector2(0.86, 0.62), 0.44)
		HD2DEnvironment.add_box(lab_plaque_stand, Vector3(0.46, 0.16, 0.34), Vector3(0.0, 0.08, 0.0), basalt_step_mat, true)
		HD2DEnvironment.add_box(lab_plaque_stand, Vector3(0.24, 0.66, 0.20), Vector3(0.0, 0.46, 0.0), sandstone_trim, true)
		HD2DEnvironment.add_box(lab_plaque_stand, Vector3(0.82, 0.38, 0.10), Vector3(0.0, 0.88, 0.04), bronze_mat, true, Vector3(-14.0, 0.0, 0.0))
		HD2DEnvironment.add_quad_screen(lab_plaque_stand, Vector2(0.76, 0.32), Vector3(0.0, 0.89, 0.10), plaque_mat, Vector3(-14.0, 0.0, 0.0))

	# 6. Responsive Paleo-Tech Sliding Glass Doors (LabDoor.gd) mounted in the entrance recess!
	door = get_node_or_null("LabDoor") as LabDoor
	if door == null:
		door = LabDoor.new()
		door.name = "LabDoor"
		add_child(door)
	door.building_id = building_id
	door.interior_scene_path = interior_scene_path
	door.position = Vector3(0.0, 0.24, 1.82)


func _build_greenhouse_wing(
	basalt_mat: StandardMaterial3D,
	sandstone_mat: StandardMaterial3D,
	sandstone_trim: StandardMaterial3D,
	dark_timber: StandardMaterial3D,
	warm_oak: StandardMaterial3D,
	bronze_mat: StandardMaterial3D
) -> void:
	## Attached Mesozoic Conservatory Wing mounted flush along the East (+X) side of the main lab!
	greenhouse_wing = Node3D.new()
	greenhouse_wing.name = "MesozoicGreenhouseWing"
	greenhouse_wing.position = Vector3(3.88, 0.0, 0.05) # Spans local x: +2.65..+5.11, z: -1.30..+1.40!
	add_child(greenhouse_wing)

	var gw: float = 2.46
	var gd: float = 2.66
	var half_w := gw * 0.5
	var half_d := gd * 0.5

	# Semi-Translucent Paned Conservatory Glass Material (crisp diagonal streaks & clear visibility of interior ferns!)
	var gh_glass_mat := StandardMaterial3D.new()
	gh_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if ResourceLoader.exists(GREENHOUSE_GLASS_TEX_PATH):
		gh_glass_mat.albedo_texture = ResourceLoader.load(GREENHOUSE_GLASS_TEX_PATH) as Texture2D
		gh_glass_mat.albedo_color = Color(0.84, 0.94, 0.88, 0.72)
	else:
		gh_glass_mat.albedo_color = Color(0.68, 0.86, 0.80, 0.48)
	gh_glass_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	gh_glass_mat.roughness = 0.22
	gh_glass_mat.metallic = 0.10
	gh_glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var soil_mat := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/mossy_cobble_hd2d.png",
		Color(0.24, 0.17, 0.11),
		Vector3(2.0, 2.0, 1.0),
		0.96,
		false
	)
	var moss_glow_mat := HD2DEnvironment.make_emissive_mat(Color("#FFB838"), 1.18)

	# 1. Foundation Plinth & Low Sandstone/Basalt Conservatory Kneewall (height = 0.58m)
	HD2DEnvironment.add_box(greenhouse_wing, Vector3(gw + 0.16, 0.20, gd + 0.16), Vector3(0.0, 0.10, 0.0), basalt_mat, true)
	# South, North & East sandstone kneewalls + oak sill ledges
	HD2DEnvironment.add_box(greenhouse_wing, Vector3(gw, 0.44, 0.18), Vector3(0.0, 0.36, half_d - 0.09), sandstone_mat, true)
	HD2DEnvironment.add_box(greenhouse_wing, Vector3(gw, 0.44, 0.18), Vector3(0.0, 0.36, -half_d + 0.09), sandstone_mat, true)
	HD2DEnvironment.add_box(greenhouse_wing, Vector3(0.18, 0.44, gd), Vector3(half_w - 0.09, 0.36, 0.0), sandstone_mat, true)
	HD2DEnvironment.add_box(greenhouse_wing, Vector3(gw + 0.08, 0.08, 0.24), Vector3(0.0, 0.60, half_d - 0.08), dark_timber, true)
	HD2DEnvironment.add_box(greenhouse_wing, Vector3(gw + 0.08, 0.08, 0.24), Vector3(0.0, 0.60, -half_d + 0.08), dark_timber, true)
	HD2DEnvironment.add_box(greenhouse_wing, Vector3(0.24, 0.08, gd + 0.08), Vector3(half_w - 0.08, 0.60, 0.0), dark_timber, true)

	# 2. Visible Interior Raised Planting Beds, Layered Prehistoric Flora & Glowing Amber-Moss!
	HD2DEnvironment.add_box(greenhouse_wing, Vector3(gw - 0.36, 0.36, gd - 0.46), Vector3(-0.04, 0.24, 0.0), sandstone_trim, false)
	HD2DEnvironment.add_box(greenhouse_wing, Vector3(gw - 0.48, 0.08, gd - 0.58), Vector3(-0.04, 0.44, 0.0), soil_mat, false)

	var flora_tex: Texture2D = ResourceLoader.load(CONSERVATORY_FLORA_TEX_PATH) as Texture2D if ResourceLoader.exists(CONSERVATORY_FLORA_TEX_PATH) else null
	var fern_tex: Texture2D = ResourceLoader.load(CYCAD_FERN_TEX_PATH) as Texture2D if ResourceLoader.exists(CYCAD_FERN_TEX_PATH) else null
	var flora_specs: Array[Array] = [
		[Vector3(-0.42, 0.46, -0.35), flora_tex, 1.66, false],
		[Vector3(0.36, 0.46, -0.18), flora_tex, 1.56, true],
		[Vector3(-0.04, 0.46, 0.36), flora_tex, 1.44, false],
		[Vector3(-0.68, 0.46, 0.50), fern_tex, 1.08, false],
		[Vector3(0.62, 0.46, 0.48), fern_tex, 1.14, true],
	]
	for fs_i in range(flora_specs.size()):
		var spec := flora_specs[fs_i]
		var t_tex := spec[1] as Texture2D
		if t_tex == null:
			continue
		var sp := Sprite3D.new()
		sp.name = "ConservatoryFlora_%d" % fs_i
		sp.texture = t_tex
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.alpha_scissor_threshold = 0.50
		sp.shaded = true
		sp.double_sided = true
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp.modulate = Color(1.06, 1.12, 0.96)
		var th := maxf(1.0, float(t_tex.get_height()))
		sp.pixel_size = float(spec[2]) / th
		sp.offset = Vector2(0.0, th * 0.46)
		sp.flip_h = bool(spec[3])
		sp.position = spec[0] as Vector3
		greenhouse_wing.add_child(sp)
		_swaying_flora.append(sp)

	# Glowing amber-moss tufts nestled around the interior fern roots
	for mpos in [Vector3(-0.46, 0.50, 0.56), Vector3(0.18, 0.50, 0.62), Vector3(0.56, 0.50, -0.42)]:
		HD2DEnvironment.add_box(greenhouse_wing, Vector3(0.26, 0.10, 0.22), mpos, moss_glow_mat, false)

	# Interior Hanging Brass Grow-Lamp Fixture + Soft Warm-Gold OmniLight3D Terrarium Glow!
	HD2DEnvironment.add_box(greenhouse_wing, Vector3(1.42, 0.07, 0.14), Vector3(0.0, 2.26, 0.0), bronze_mat, false)
	HD2DEnvironment.add_box(greenhouse_wing, Vector3(1.26, 0.06, 0.10), Vector3(0.0, 2.21, 0.0), moss_glow_mat, false)
	greenhouse_grow_light = OmniLight3D.new()
	greenhouse_grow_light.name = "GreenhouseGrowLight"
	greenhouse_grow_light.position = Vector3(0.0, 1.92, 0.18)
	greenhouse_grow_light.light_color = Color("#FFD278")
	greenhouse_grow_light.light_energy = 1.55
	greenhouse_grow_light.omni_range = 4.4
	greenhouse_grow_light.omni_attenuation = 1.35
	greenhouse_grow_light.shadow_enabled = false
	greenhouse_wing.add_child(greenhouse_grow_light)
	if is_instance_valid(dusk_lights):
		dusk_lights.register_light(greenhouse_grow_light, 2.05, 0.65, 0.0)

	# 3. Arched Dark-Timber & Bronze Conservatory Framing + Semi-Translucent Glass Enclosure!
	# Vertical perimeter frame columns
	for gx in [-half_w + 0.08, 0.0, half_w - 0.08]:
		HD2DEnvironment.add_box(greenhouse_wing, Vector3(0.10, 1.32, 0.10), Vector3(gx, 1.26, half_d - 0.08), dark_timber, true)
		HD2DEnvironment.add_box(greenhouse_wing, Vector3(0.10, 1.32, 0.10), Vector3(gx, 1.26, -half_d + 0.08), dark_timber, true)
	HD2DEnvironment.add_box(greenhouse_wing, Vector3(0.10, 1.32, 0.10), Vector3(half_w - 0.08, 1.26, 0.0), dark_timber, true)
	# Eave perimeter beams
	HD2DEnvironment.add_box(greenhouse_wing, Vector3(gw + 0.06, 0.10, 0.12), Vector3(0.0, 1.90, half_d - 0.08), bronze_mat, true)
	HD2DEnvironment.add_box(greenhouse_wing, Vector3(gw + 0.06, 0.10, 0.12), Vector3(0.0, 1.90, -half_d + 0.08), bronze_mat, true)
	HD2DEnvironment.add_box(greenhouse_wing, Vector3(0.12, 0.10, gd + 0.06), Vector3(half_w - 0.08, 1.90, 0.0), bronze_mat, true)

	# Arched Transverse Bronze-and-Timber Roof Ribs + Crown Ridge Bar!
	HD2DEnvironment.add_box(greenhouse_wing, Vector3(gw + 0.12, 0.11, 0.14), Vector3(0.0, 2.58, 0.0), bronze_mat, true)
	for rx in [-half_w + 0.10, -0.40, 0.40, half_w - 0.10]:
		# Graceful 2-segment arched rafters sloping smoothly up to the ridge at y=2.58!
		HD2DEnvironment.add_box(greenhouse_wing, Vector3(0.09, 0.10, 1.48), Vector3(rx, 2.24, 0.65), dark_timber, true, Vector3(28.0, 0.0, 0.0))
		HD2DEnvironment.add_box(greenhouse_wing, Vector3(0.09, 0.10, 1.48), Vector3(rx, 2.24, -0.65), dark_timber, true, Vector3(-28.0, 0.0, 0.0))

	# Translucent Paned Glass Walls (South, East, North) & Sloped Glass Vault Roof!
	# South front glass wall
	var gh_south := HD2DEnvironment.add_quad_screen(greenhouse_wing, Vector2(gw - 0.14, 1.26), Vector3(0.0, 1.26, half_d - 0.07), gh_glass_mat)
	gh_south.name = "GreenhouseGlassSouth"
	# East flank glass wall
	var gh_east := HD2DEnvironment.add_quad_screen(greenhouse_wing, Vector2(gd - 0.14, 1.26), Vector3(half_w - 0.07, 1.26, 0.0), gh_glass_mat, Vector3(0.0, 90.0, 0.0))
	gh_east.name = "GreenhouseGlassEast"
	# North back glass wall
	HD2DEnvironment.add_quad_screen(greenhouse_wing, Vector2(gw - 0.14, 1.26), Vector3(0.0, 1.26, -half_d + 0.07), gh_glass_mat, Vector3(0.0, 180.0, 0.0))
	# South & North arched sloped conservatory glass roof panels
	var roof_s := MeshInstance3D.new()
	var rsqm := QuadMesh.new()
	rsqm.size = Vector2(gw - 0.06, 1.46)
	roof_s.mesh = rsqm
	roof_s.position = Vector3(0.0, 2.26, 0.64)
	roof_s.rotation_degrees = Vector3(-62.0, 0.0, 0.0)
	roof_s.material_override = gh_glass_mat
	roof_s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	greenhouse_wing.add_child(roof_s)

	var roof_n := MeshInstance3D.new()
	roof_n.mesh = rsqm
	roof_n.position = Vector3(0.0, 2.26, -0.64)
	roof_n.rotation_degrees = Vector3(-118.0, 0.0, 0.0)
	roof_n.material_override = gh_glass_mat
	roof_n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	greenhouse_wing.add_child(roof_n)

	# 4. Exterior Dressing along Greenhouse Outer Wall: Potting Bench, Terracotta Planters & Rainwater Barrel!
	# Wooden Potting Bench (front-west along outer south wall of conservatory)
	var bench := Node3D.new()
	bench.name = "GreenhousePottingBench"
	bench.position = Vector3(-0.34, 0.0, half_d + 0.34)
	greenhouse_wing.add_child(bench)
	HD2DEnvironment.add_box(bench, Vector3(1.06, 0.07, 0.46), Vector3(0.0, 0.64, 0.0), warm_oak, true)
	HD2DEnvironment.add_box(bench, Vector3(0.96, 0.05, 0.38), Vector3(0.0, 0.24, 0.0), dark_timber, true)
	for blx in [-0.46, 0.46]:
		for blz in [-0.18, 0.18]:
			HD2DEnvironment.add_box(bench, Vector3(0.07, 0.64, 0.07), Vector3(blx, 0.32, blz), dark_timber, true)
	# Crisp pixel-art terracotta seedling pots sitting neatly on the potting bench (zero CylinderMesh/BoxMesh sprouts!)
	var pot_xs: Array[float] = [-0.30, 0.0, 0.28]
	for pi_b in range(pot_xs.size()):
		var p_sp := HD2DEnvironment.make_cutout_sprite(
			HD2DEnvironment.get_potted_fern_cutout_tex(pi_b),
			0.34,
			Vector3(pot_xs[pi_b], 0.67, 0.02),
			(pi_b % 2 == 1),
			true,
			true,
			0.46
		)
		p_sp.name = "BenchSeedlingPot_%d" % pi_b
		bench.add_child(p_sp)
		_swaying_flora.append(p_sp)

	# Pair of Grounded Pixel-Art Terracotta Fern Planters beside the potting bench (zero CylinderMesh!)
	for p_idx in range(2):
		var ppos := Vector3(0.46 + float(p_idx) * 0.36, 0.0, half_d + 0.32 + float(p_idx) * 0.10)
		var efsp := HD2DEnvironment.make_cutout_sprite(
			HD2DEnvironment.get_potted_fern_cutout_tex(p_idx),
			0.82 if p_idx == 0 else 0.70,
			ppos,
			(p_idx == 1),
			true,
			true,
			0.46
		)
		efsp.name = "GreenhouseTerracottaFern_%d" % p_idx
		greenhouse_wing.add_child(efsp)
		HD2DEnvironment.add_ground_shadow_decal(greenhouse_wing, ppos, Vector2(0.56, 0.42), 0.44)
		_swaying_flora.append(efsp)

	# Crisp pixel-art Oak Rainwater Barrel with Iron Hoops & Bronze Gutter Downspout tucked at the SE greenhouse corner!
	var barrel_root := Node3D.new()
	barrel_root.name = "RainwaterBarrel"
	barrel_root.position = Vector3(half_w + 0.12, 0.0, half_d - 0.06)
	greenhouse_wing.add_child(barrel_root)
	var b_sp := HD2DEnvironment.make_cutout_sprite(
		HD2DEnvironment.get_oak_barrel_cutout_tex(true),
		0.72,
		Vector3.ZERO,
		false,
		true,
		true,
		0.46
	)
	b_sp.name = "RainwaterBarrelSprite"
	barrel_root.add_child(b_sp)
	HD2DEnvironment.add_ground_shadow_decal(barrel_root, Vector3.ZERO, Vector2(0.62, 0.46), 0.46)
	HD2DEnvironment.add_box(barrel_root, Vector3(0.06, 1.32, 0.06), Vector3(-0.14, 1.24, -0.04), bronze_mat, true)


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
	# 1. Rooftop Weather Vane & Anemometer gentle rotation!
	if is_instance_valid(weather_vane_pivot):
		weather_vane_pivot.rotation.y = sin(_anim_t * 0.55) * 0.42 + _anim_t * 0.24
	if is_instance_valid(_anemometer_spinner):
		_anemometer_spinner.rotation.y += delta * 2.15

	# 2. Slow, warm sine-wave Amber-Grid energy pulse across all Amber Conduits, Relay Box & Conservatory Grow-Lamp!
	var night_b: float = dusk_lights.get_blend_factor() if is_instance_valid(dusk_lights) else 0.0
	var pulse := sin(_anim_t * 1.85)
	if amber_conduit_mat != null:
		amber_conduit_mat.emission_energy_multiplier = lerpf(1.42, 1.76, night_b) + pulse * 0.20
	if is_instance_valid(relay_omni_light):
		relay_omni_light.light_energy = lerpf(0.35, 1.72, night_b) + pulse * lerpf(0.06, 0.18, night_b)
	if is_instance_valid(greenhouse_grow_light):
		greenhouse_grow_light.light_energy = lerpf(0.65, 2.05, night_b) + sin(_anim_t * 1.15 + 0.8) * 0.10

	# 3. Subtle living breeze sway on conservatory & planter flora
	for i in range(_swaying_flora.size()):
		var sp := _swaying_flora[i]
		if is_instance_valid(sp):
			sp.rotation.z = sin(_anim_t * 1.9 + float(i) * 1.25) * 0.042

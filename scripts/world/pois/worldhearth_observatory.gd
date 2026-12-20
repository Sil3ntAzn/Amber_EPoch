class_name WorldhearthObservatory
extends LandmarkStageBase

## Side-Mission POI #1 — Worldhearth Observatory (res://scenes/pois/WorldhearthObservatory.tscn).
## Domed paleo-tech astrolabe tower:
##  - Side Quest (`side_worldhearth_observatory`): track incoming meteoroid on the bronze
##    astrolabe console, collect 3 Meteorite Shards from volcanic craters, and unlock a rooftop
##    Cosmic Legendary encounter (Jirachi / Deoxys) routed via LegendaryEncounterDirector!
## Target Capture: _visual_check/80c_worldhearth_observatory.png

signal meteoroid_tracked
signal meteorite_shard_collected(shard_index: int, total_collected: int)
signal cosmic_legendary_awakened(species_id: String, is_shiny: bool, battle_context: Dictionary)
signal ultra_rift_breach_entered(species_id: String, battle_context: Dictionary)
signal fractured_sky_opening_triggered(result: Dictionary)
signal fractured_sky_summit_triggered(result: Dictionary)
signal fractured_sky_climax_completed(result: Dictionary)

var director: LegendaryEncounterDirector = null
var cosmic_data: Resource = null
var meteoroid_locked: bool = false
var meteorite_shards_collected: int = 0
var cosmic_unlocked: bool = false
@export var auto_trigger_roamer_cutscene: bool = true
@export var auto_trigger_fractured_sky: bool = true

var _astrolabe_outer: MeshInstance3D = null
var _astrolabe_mid: MeshInstance3D = null
var _astrolabe_inner: MeshInstance3D = null
var _meteor_orb: MeshInstance3D = null
var _shard_pedestal_orbs: Array[MeshInstance3D] = []
var _cosmic_sprite: Sprite3D = null
var _astronomer_sprite: Sprite3D = null
var meteorite_pedestal: MeteoritePedestal = null
var ultra_rift_portal: Node3D = null
var _ultra_rift_outer_ring: MeshInstance3D = null
var _ultra_rift_inner_ring: MeshInstance3D = null
var _ultra_rift_core: MeshInstance3D = null
var _ultra_rift_light: OmniLight3D = null
var _ultra_rift_flash_layer: CanvasLayer = null
var _ultra_rift_time: float = 0.0
var _skylight_rift_root: Node3D = null
var _skylight_outer_ring: MeshInstance3D = null
var _skylight_inner_ring: MeshInstance3D = null
var _skylight_beam: MeshInstance3D = null
var _ginkgo_sprite: Sprite3D = null
var _vex_sprite: Sprite3D = null
var _nihilego_cutscene_sprite: Sprite3D = null
var _guzzlord_summit_sprite: Sprite3D = null
var _sky_rift_layer: CanvasLayer = null
var observatory_sky_rift: ObservatorySkyRift = null


func _ready() -> void:
	landmark_id = "worldhearth_observatory"
	landmark_title = "WORLDHEARTH OBSERVATORY"
	landmark_subtitle = "SIDE POI · PALEO-TECH ASTROLABE TOWER"
	super._ready()
	_build_cosmic_encounter_data()
	if QuestManager != null:
		meteoroid_locked = bool(QuestManager.get_poi_flag("observatory_meteoroid_locked", false))
		meteorite_shards_collected = int(QuestManager.get_poi_flag("observatory_meteorite_shards", 0))
		cosmic_unlocked = bool(QuestManager.get_poi_flag("observatory_cosmic_unlocked", false))
		_refresh_shard_visuals()
	if auto_trigger_roamer_cutscene:
		call_deferred("_try_auto_roamer_cutscene")
	if auto_trigger_fractured_sky:
		call_deferred("_try_auto_fractured_sky_opening")
	refresh_fractured_sky_visuals()


func _try_auto_fractured_sky_opening() -> void:
	if SideStoryManager != null and SideStoryManager.can_trigger_fractured_sky_opening():
		play_fractured_sky_opening_cutscene(false, false)


func _try_auto_roamer_cutscene() -> void:
	if RoamingCutsceneDirector != null and bool(RoamingCutsceneDirector.can_trigger_cutscene("event_sinnoh_roamers", "cresselia").get("ok", false)):
		await trigger_roamer_cutscene()


func trigger_roamer_cutscene(options: Dictionary = {}) -> Dictionary:
	if RoamingCutsceneDirector == null:
		return { "ok": false, "reason": "no_director" }
	var opts := options.duplicate(true)
	opts["sub_key"] = "cresselia"
	return await RoamingCutsceneDirector.play_cutscene("event_sinnoh_roamers", self, opts)


func _get_default_camera_pose() -> Dictionary:
	return { "pos": Vector3(0.0, 6.4, 10.6), "rot": Vector3(-24.0, 0.0, 0.0), "fov": 38.0 }


func _get_default_env_colors() -> Dictionary:
	return {
		"bg": Color("#090C1C"),
		"ambient": Color("#384878"),
		"ambient_energy": 0.94,
		"sun_color": Color("#B8D4FF"),
		"sun_energy": 1.15,
		"sun_rot": Vector3(-36.0, -28.0, 0.0),
		"fog_enabled": true,
		"fog_color": Color("#0F152E"),
		"fog_density": 0.009,
		"glow_intensity": 0.72,
	}


func _build_cosmic_encounter_data() -> void:
	var d: Resource = EncounterDataScript.new()
	d.set("species_id", "jirachi")
	d.set("display_name", "Jirachi")
	d.set("level", 70)
	d.set("title_tag", "STARFALL COSMIC ANOMALY")
	d.set("roar_dialogue_line", "CHIII-RAAH!! Starlight pours through the observatory dome as Jirachi awakens from the meteoroid's resonance!")
	d.set("cry_sfx", "jirachi")
	d.set("encounter_bgm", "bgm_battle_legendary_psychic")
	d.set("arena_environment_id", "epoch_observatory")
	d.set("cinematic_style", 0)
	d.set("element_color", Color("#70E8FF"))
	d.set("secondary_color", Color("#FFE474"))
	d.set("lighting_mood", "void_eclipse")
	d.set("encounter_flag", "poi_worldhearth_observatory_cosmic")
	cosmic_data = d

	director = DirectorScript.new()
	director.name = "ObservatoryEncounterDirector"
	add_child(director)


func _build_landmark_geometry() -> void:
	var floor_mat := make_pixel_preset_mat("star_chart_floor", Color("#BACCEE"), Vector3(7.0, 7.0, 1.0))
	var stone_mat := make_pixel_preset_mat("slate_cracked_tiles", Color("#8E9CC0"), Vector3(2.0, 2.5, 1.0))
	var bronze_mat := make_pixel_preset_mat("astrolabe_bronze_engraved", Color("#E6C486"), Vector3(4.0, 1.0, 1.0), true)
	var tele_bronze := make_pixel_preset_mat("astrolabe_bronze_engraved", Color("#E6C486"), Vector3(2.0, 4.0, 1.0), true)
	var bronze_rib := make_pixel_preset_mat("astrolabe_bronze_engraved", Color("#E2BC7E"), Vector3(1.2, 2.2, 1.0), true, Color(0, 0, 0, 0), 0.0, true)
	var astro_gold := make_pixel_preset_mat("astrolabe_bronze_engraved", Color("#FFE896"), Vector3(6.0, 1.0, 1.0), true, Color("#F4A236"), 0.62)
	var gold_glow := make_pixel_preset_mat("crystal_faceted_amber", Color("#FFE278"), Vector3(3.0, 1.0, 1.0), false, Color("#F4A236"), 1.15)
	gold_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var star_cyan := make_pixel_preset_mat("crystal_faceted_cyan", Color("#8CF6FF"), Vector3(2.0, 2.0, 1.0), false, Color("#3AD8FF"), 1.25)
	star_cyan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# 1. Deep Starry Aurora Observatory Sky Dome Backdrop
	var sky_cyl := MeshInstance3D.new()
	var scm := CylinderMesh.new()
	scm.top_radius = 24.0
	scm.bottom_radius = 24.0
	scm.height = 22.0
	scm.radial_segments = 24
	scm.cap_top = false
	scm.cap_bottom = false
	sky_cyl.mesh = scm
	sky_cyl.position = Vector3(0.0, 6.8, -3.5)
	var smat := StandardMaterial3D.new()
	var sky_p := "res://assets/tiles/legendary_shrines/skybox_polar_aurora_chasm.png"
	if ResourceLoader.exists(sky_p):
		smat.albedo_texture = ResourceLoader.load(sky_p) as Texture2D
		smat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	smat.albedo_color = Color("#7294DC")
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	smat.disable_fog = true
	sky_cyl.material_override = smat
	stage_root.add_child(sky_cyl)

	# 2. Circular Carved-Stone Observatory Floor + Gilded Zodiac/Constellation Rings
	add_cyl(stage_root, 7.6, 8.0, 0.5, 36, Vector3(0.0, -0.25, -1.5), floor_mat)
	for rad: float in [2.6, 4.8, 6.9]:
		var cr := MeshInstance3D.new()
		var ctm := TorusMesh.new()
		ctm.inner_radius = rad - 0.05
		ctm.outer_radius = rad + 0.05
		ctm.rings = 48
		cr.mesh = ctm
		cr.position = Vector3(0.0, 0.03, -1.5)
		cr.material_override = astro_gold if rad < 5.0 else bronze_mat
		stage_root.add_child(cr)

	# 3. Domed Paleo-Tech Engraved Bronze Ribs curving overhead + Giant Brass Telescope!
	for ai in range(6):
		var ang := -1.25 + float(ai) * 0.50
		var rx := sin(ang) * 7.2
		var rz := -1.5 - cos(ang) * 7.2
		add_cyl(stage_root, 0.36, 0.44, 5.2, 8, Vector3(rx, 2.6, rz), stone_mat)
		add_box(stage_root, Vector3(0.30, 4.4, 0.34), Vector3(rx * 0.72, 5.5, -1.5 + (rz + 1.5) * 0.72), bronze_rib, Vector3(36.0 * cos(ang), rad_to_deg(-ang), 0.0))

	# Giant Angled Engraved-Bronze Paleo-Tech Telescope aiming out the open roof slit!
	var tele_root := Node3D.new()
	tele_root.position = Vector3(4.2, 0.0, -3.4)
	stage_root.add_child(tele_root)
	add_cyl(tele_root, 0.55, 0.72, 1.4, 10, Vector3(0.0, 0.7, 0.0), stone_mat)
	add_cyl(tele_root, 0.48, 0.34, 4.4, 12, Vector3(-0.4, 2.7, -0.8), tele_bronze, Vector3(-42.0, 24.0, 0.0))
	add_cyl(tele_root, 0.48, 0.48, 0.24, 12, Vector3(-0.78, 3.32, -1.28), bronze_mat, Vector3(-42.0, 24.0, 0.0))
	add_cyl(tele_root, 0.52, 0.52, 0.14, 12, Vector3(-1.35, 4.25, -2.0), star_cyan, Vector3(-42.0, 24.0, 0.0), false)

	# 4. Monumental Rotating Engraved Golden-Bronze 3D Astrolabe Orrery Centerpiece!
	var astro_c := Vector3(0.0, 2.55, -2.1)
	add_cyl(stage_root, 1.45, 1.72, 0.52, 16, Vector3(0.0, 0.26, -2.1), bronze_mat)
	_astrolabe_outer = MeshInstance3D.new()
	var tm1 := TorusMesh.new()
	tm1.inner_radius = 1.82
	tm1.outer_radius = 1.98
	tm1.rings = 32
	_astrolabe_outer.mesh = tm1
	_astrolabe_outer.position = astro_c
	_astrolabe_outer.rotation_degrees = Vector3(24.0, 0.0, 18.0)
	_astrolabe_outer.material_override = bronze_mat
	stage_root.add_child(_astrolabe_outer)

	_astrolabe_mid = MeshInstance3D.new()
	var tm2 := TorusMesh.new()
	tm2.inner_radius = 1.32
	tm2.outer_radius = 1.44
	tm2.rings = 28
	_astrolabe_mid.mesh = tm2
	_astrolabe_mid.position = astro_c
	_astrolabe_mid.rotation_degrees = Vector3(-48.0, 25.0, -16.0)
	_astrolabe_mid.material_override = astro_gold
	stage_root.add_child(_astrolabe_mid)

	_astrolabe_inner = MeshInstance3D.new()
	var tm3 := TorusMesh.new()
	tm3.inner_radius = 0.84
	tm3.outer_radius = 0.92
	tm3.rings = 32
	_astrolabe_inner.mesh = tm3
	_astrolabe_inner.position = astro_c
	_astrolabe_inner.rotation_degrees = Vector3(68.0, -30.0, 32.0)
	_astrolabe_inner.material_override = star_cyan
	stage_root.add_child(_astrolabe_inner)

	_meteor_orb = MeshInstance3D.new()
	var osm := SphereMesh.new()
	osm.radius = 0.34
	osm.height = 0.68
	_meteor_orb.mesh = osm
	_meteor_orb.position = astro_c
	_meteor_orb.material_override = star_cyan
	stage_root.add_child(_meteor_orb)
	add_omni(stage_root, astro_c, Color("#6AE8FF"), 2.4, 11.0)

	# 5. Three Meteorite Shard Pedestals flanking the Astrolabe
	var shard_positions: Array[Vector3] = [
		Vector3(-3.2, 0.0, 0.4),
		Vector3(0.0, 0.0, 1.15),
		Vector3(3.2, 0.0, 0.4),
	]
	for si in range(shard_positions.size()):
		var sp := shard_positions[si]
		add_cyl(stage_root, 0.34, 0.44, 0.95, 10, sp + Vector3(0.0, 0.48, 0.0), stone_mat)
		add_cyl(stage_root, 0.42, 0.38, 0.10, 10, sp + Vector3(0.0, 0.98, 0.0), bronze_mat)
		var orb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.18
		sm.height = 0.36
		orb.mesh = sm
		orb.position = sp + Vector3(0.0, 1.32, 0.0)
		orb.material_override = gold_glow if si != 1 else star_cyan
		orb.visible = false
		stage_root.add_child(orb)
		_shard_pedestal_orbs.append(orb)
		_floating_nodes.append({ "node": orb, "base_y": 1.32, "amp": 0.08, "speed": 3.1, "phase": float(si) * 1.4 })

	# 6. Interactive Deoxys Cosmic Meteorite Pedestal (Normal / Attack / Defense / Speed Forme Swapper!)
	meteorite_pedestal = stage_root.get_node_or_null("MeteoritePedestal") as MeteoritePedestal
	if meteorite_pedestal == null:
		meteorite_pedestal = get_node_or_null("MeteoritePedestal") as MeteoritePedestal
		if meteorite_pedestal != null:
			meteorite_pedestal.reparent(stage_root, false)
	if meteorite_pedestal == null:
		meteorite_pedestal = MeteoritePedestal.new()
		meteorite_pedestal.name = "MeteoritePedestal"
		stage_root.add_child(meteorite_pedestal)
	meteorite_pedestal.position = Vector3(-2.85, 0.0, 2.55)

	# 6b. Post-Game Pulsing Violet-Gold Ultra Rift Breach Portal (cycles uncaught Ultra Beasts!)
	_build_ultra_rift_portal(stone_mat, bronze_mat)
	# 6c. Post-Act 3 Skylight Violet-Gold Rift (The Fractured Sky Opening Cutscene!)
	_build_skylight_rift()
	# 6d. Persistent 6-FPS Pixel ObservatorySkyRift Overlay above the Dome (shattered && fractured_sky < 4)
	_sky_rift_layer = CanvasLayer.new()
	_sky_rift_layer.name = "ObservatorySkyRiftLayer"
	_sky_rift_layer.layer = 25
	add_child(_sky_rift_layer)
	observatory_sky_rift = ObservatorySkyRift.new()
	observatory_sky_rift.name = "ObservatorySkyRift"
	observatory_sky_rift.position = Vector2(192.0, 32.0)
	_sky_rift_layer.add_child(observatory_sky_rift)

	# 7. Actors: Player, Astronomer Lyra, Prof. Ginkgo, Rival Vex, Nihilego, Guzzlord & Rooftop Jirachi!
	spawn_player_at(Vector3(-1.4, 0.0, 3.8), 3)
	_astronomer_sprite = spawn_character_3d("trial_guide", Vector3(2.4, 0.0, 2.8), 0, 1.50)
	_ginkgo_sprite = spawn_character_3d("prof_ginkgo", Vector3(-1.85, 0.0, 1.45), 3, 1.54)
	_ginkgo_sprite.visible = false
	_vex_sprite = spawn_character_3d("rival_vex", Vector3(1.85, 0.0, 1.55), 0, 1.52)
	_vex_sprite.visible = false
	_nihilego_cutscene_sprite = spawn_creature_3d("nihilego", Vector3(0.0, 2.25, -0.55), 2.15, false, false, 0.09)
	_nihilego_cutscene_sprite.visible = false
	_guzzlord_summit_sprite = spawn_creature_3d("guzzlord", Vector3(0.0, 0.55, -0.85), 2.95, false, false, 0.06)
	_guzzlord_summit_sprite.visible = false
	_cosmic_sprite = spawn_creature_3d("jirachi", Vector3(0.0, 2.38, -1.85), 2.15, false, false, 0.12)
	_cosmic_sprite.visible = false

	# Twinkling Starlight Motes filling the dome
	var gp := GPUParticles3D.new()
	gp.position = Vector3(0.0, 2.8, -1.8)
	gp.amount = 46
	gp.lifetime = 3.2
	gp.preprocess = 1.6
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(6.8, 3.0, 5.2)
	pm.gravity = Vector3(0.0, 0.25, 0.0)
	gp.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.18, 0.18)
	var qmat := StandardMaterial3D.new()
	qmat.albedo_texture = ShinyVisuals.get_star_particle_texture()
	qmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = qmat
	gp.draw_pass_1 = qm
	stage_root.add_child(gp)


func _build_ultra_rift_portal(stone_mat: Material, bronze_mat: Material) -> void:
	ultra_rift_portal = Node3D.new()
	ultra_rift_portal.name = "UltraRiftBreachPortal"
	ultra_rift_portal.position = Vector3(3.15, 0.0, -0.45)
	stage_root.add_child(ultra_rift_portal)

	var rift_violet := make_px_mat("", Color("#C46AFF"), Vector3.ONE, 0.18, Color("#9A32FF"), 2.4)
	rift_violet.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var rift_gold := make_px_mat("", Color("#FFE278"), Vector3.ONE, 0.18, Color("#F4A236"), 2.2)
	rift_gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var rift_core_mat := make_px_mat("", Color("#1C0A36"), Vector3.ONE, 0.12, Color("#6822CC"), 1.65)
	rift_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# Carved paleo-tech stabilizer base anchoring the breach
	add_cyl(ultra_rift_portal, 0.72, 0.92, 0.34, 12, Vector3(0.0, 0.17, 0.0), stone_mat)
	add_cyl(ultra_rift_portal, 0.80, 0.76, 0.08, 12, Vector3(0.0, 0.36, 0.0), bronze_mat)

	var center := Vector3(0.0, 1.68, 0.0)
	_ultra_rift_outer_ring = MeshInstance3D.new()
	var or_m := TorusMesh.new()
	or_m.inner_radius = 0.94
	or_m.outer_radius = 1.08
	or_m.rings = 36
	_ultra_rift_outer_ring.mesh = or_m
	_ultra_rift_outer_ring.position = center
	_ultra_rift_outer_ring.rotation_degrees = Vector3(90.0, -18.0, 0.0)
	_ultra_rift_outer_ring.material_override = rift_violet
	ultra_rift_portal.add_child(_ultra_rift_outer_ring)

	_ultra_rift_inner_ring = MeshInstance3D.new()
	var ir_m := TorusMesh.new()
	ir_m.inner_radius = 0.62
	ir_m.outer_radius = 0.72
	ir_m.rings = 28
	_ultra_rift_inner_ring.mesh = ir_m
	_ultra_rift_inner_ring.position = center
	_ultra_rift_inner_ring.rotation_degrees = Vector3(78.0, 22.0, 15.0)
	_ultra_rift_inner_ring.material_override = rift_gold
	ultra_rift_portal.add_child(_ultra_rift_inner_ring)

	_ultra_rift_core = MeshInstance3D.new()
	var core_m := SphereMesh.new()
	core_m.radius = 0.56
	core_m.height = 1.12
	_ultra_rift_core.mesh = core_m
	_ultra_rift_core.position = center
	_ultra_rift_core.scale = Vector3(0.95, 1.12, 0.34)
	_ultra_rift_core.material_override = rift_core_mat
	ultra_rift_portal.add_child(_ultra_rift_core)

	_ultra_rift_light = add_omni(ultra_rift_portal, center + Vector3(0.0, 0.0, 0.35), Color("#C266FF"), 2.5, 8.2)

	# Nearest-neighbor cosmic rift sparks
	var r_gp := GPUParticles3D.new()
	r_gp.position = center
	r_gp.amount = 24
	r_gp.lifetime = 1.6
	r_gp.preprocess = 0.8
	var r_pm := ParticleProcessMaterial.new()
	r_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	r_pm.emission_ring_radius = 1.05
	r_pm.emission_ring_inner_radius = 0.55
	r_pm.emission_ring_height = 0.25
	r_pm.gravity = Vector3(0.0, 0.35, 0.0)
	r_gp.process_material = r_pm
	var r_qm := QuadMesh.new()
	r_qm.size = Vector2(0.16, 0.16)
	var r_qmat := StandardMaterial3D.new()
	r_qmat.albedo_texture = ShinyVisuals.get_star_particle_texture()
	r_qmat.albedo_color = Color("#E89BFF")
	r_qmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	r_qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	r_qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	r_qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	r_qm.material = r_qmat
	r_gp.draw_pass_1 = r_qm
	ultra_rift_portal.add_child(r_gp)

	refresh_ultra_rift_visibility()


func _build_skylight_rift() -> void:
	## Overhead violet-gold skylight fracture for Side Story 1: THE FRACTURED SKY!
	_skylight_rift_root = Node3D.new()
	_skylight_rift_root.name = "FracturedSkySkylightRift"
	_skylight_rift_root.position = Vector3(0.0, 4.65, -0.55)
	_skylight_rift_root.visible = false
	stage_root.add_child(_skylight_rift_root)

	var sky_violet := make_px_mat("", Color("#CC74FF"), Vector3.ONE, 0.18, Color("#9F38FF"), 2.6)
	sky_violet.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var sky_gold := make_px_mat("", Color("#FFE87C"), Vector3.ONE, 0.18, Color("#F4A236"), 2.4)
	sky_gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color(0.76, 0.44, 1.0, 0.30)
	beam_mat.emission_enabled = true
	beam_mat.emission = Color("#C268FF")
	beam_mat.emission_energy_multiplier = 1.65
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_skylight_outer_ring = MeshInstance3D.new()
	var s_or := TorusMesh.new()
	s_or.inner_radius = 1.62
	s_or.outer_radius = 1.84
	s_or.rings = 40
	_skylight_outer_ring.mesh = s_or
	_skylight_outer_ring.material_override = sky_violet
	_skylight_rift_root.add_child(_skylight_outer_ring)

	_skylight_inner_ring = MeshInstance3D.new()
	var s_ir := TorusMesh.new()
	s_ir.inner_radius = 1.04
	s_ir.outer_radius = 1.18
	s_ir.rings = 32
	_skylight_inner_ring.mesh = s_ir
	_skylight_inner_ring.position = Vector3(0.0, -0.14, 0.0)
	_skylight_inner_ring.material_override = sky_gold
	_skylight_rift_root.add_child(_skylight_inner_ring)

	_skylight_beam = add_cyl(_skylight_rift_root, 1.18, 0.68, 4.4, 20, Vector3(0.0, -2.25, 0.0), beam_mat, Vector3.ZERO, false)
	add_omni(_skylight_rift_root, Vector3(0.0, -0.6, 0.4), Color("#D27CFF"), 3.1, 12.5)
	add_omni(_skylight_rift_root, Vector3(0.0, -2.6, 0.6), Color("#FFE278"), 2.2, 9.5)


func refresh_fractured_sky_visuals() -> void:
	refresh_ultra_rift_visibility()
	if is_instance_valid(observatory_sky_rift):
		observatory_sky_rift.refresh_rift_state()
	if SideStoryManager == null:
		return
	var step := SideStoryManager.get_step(SideStoryManager.STORY_FRACTURED_SKY)
	if is_instance_valid(_vex_sprite):
		_vex_sprite.visible = (step == 2)
	if is_instance_valid(_guzzlord_summit_sprite):
		_guzzlord_summit_sprite.visible = (step == 2 or step == 3)
	if is_instance_valid(_skylight_rift_root):
		if step >= 4:
			_skylight_rift_root.visible = false
		elif step >= 2:
			_skylight_rift_root.visible = true


func play_fractured_sky_opening_cutscene(instant_showcase: bool = false, do_scene_change: bool = false) -> Dictionary:
	## Step 0 -> 1 opening cutscene: Prof. Ginkgo + violet-gold skylight rift + descending Nihilego
	## + 5x Beast Orb grant + carved-bronze Side Story Updated banner + Nihilego battle context!
	if SideStoryManager == null:
		return { "ok": false, "reason": "no_side_story_manager" }
	var res := SideStoryManager.trigger_fractured_sky_opening(false, instant_showcase)
	if not bool(res.get("ok", false)):
		return res
	if is_instance_valid(_skylight_rift_root):
		_skylight_rift_root.visible = true
	if is_instance_valid(_ginkgo_sprite):
		_ginkgo_sprite.visible = true
	if is_instance_valid(_nihilego_cutscene_sprite):
		_nihilego_cutscene_sprite.visible = true
		if not instant_showcase:
			_nihilego_cutscene_sprite.position.y = 4.35
			var tw := create_tween()
			tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(_nihilego_cutscene_sprite, "position:y", 2.25, 0.55)
		else:
			_nihilego_cutscene_sprite.position.y = 2.25
	spawn_shiny_starburst_at(Vector3(0.0, 2.85, -0.55), 1.15, instant_showcase)
	if AudioManager != null:
		AudioManager.play_sfx("sfx_shrine_awaken", 0.02, -2.0)

	var ginkgo_portrait := SideStoryManager.get_portrait_texture(SideStoryManager.STORY_FRACTURED_SKY, "ginkgo")
	var dlgs: Array = res.get("dialogue", []) as Array
	var show_line: Dictionary = (dlgs[dlgs.size() - 1] as Dictionary) if not dlgs.is_empty() else {}
	show_bronze_dialogue(
		str(show_line.get("speaker", "PROF. GINKGO")),
		str(show_line.get("title_tag", "ULTRA RIFT ALERT · +5 BEAST ORBS")),
		str(show_line.get("text", "A violet-gold skylight rift just opened—Nihilego is descending! Take these 5 Beast Orbs!")),
		ginkgo_portrait
	)
	refresh_ultra_rift_visibility()
	var bctx: Dictionary = res.get("battle_context", {}) as Dictionary
	bctx["landmark_id"] = landmark_id
	launch_landmark_battle(bctx, do_scene_change)
	fractured_sky_opening_triggered.emit(res.duplicate(true))
	return res


func trigger_vex_poipole_gift_scene(pin_banner: bool = false) -> Dictionary:
	if SideStoryManager == null:
		return { "ok": false, "reason": "no_side_story_manager" }
	var res := SideStoryManager.record_ultra_rift_breach_sealed("xurkitree", false, pin_banner)
	refresh_fractured_sky_visuals()
	if bool(res.get("vex_triggered", false)):
		var vex_portrait := SideStoryManager.get_portrait_texture(SideStoryManager.STORY_FRACTURED_SKY, "vex")
		var dlgs: Array = res.get("dialogue", []) as Array
		var ln: Dictionary = (dlgs[dlgs.size() - 1] as Dictionary) if not dlgs.is_empty() else {}
		show_bronze_dialogue(
			str(ln.get("speaker", "RIVAL VEX")),
			str(ln.get("title_tag", "RECEIVED LV.60 POIPOLE!")),
			str(ln.get("text", "Take this Lv. 60 Poipole—and brace yourself for the summit Guzzlord breach!")),
			vex_portrait
		)
	return res


func trigger_guzzlord_summit_encounter(do_scene_change: bool = false, pin_banner: bool = false) -> Dictionary:
	if SideStoryManager == null:
		return { "ok": false, "reason": "no_side_story_manager" }
	var res := SideStoryManager.start_guzzlord_summit_boss(false, pin_banner)
	if not bool(res.get("ok", false)):
		return res
	refresh_fractured_sky_visuals()
	var ginkgo_portrait := SideStoryManager.get_portrait_texture(SideStoryManager.STORY_FRACTURED_SKY, "ginkgo")
	var dlgs: Array = res.get("dialogue", []) as Array
	var ln: Dictionary = (dlgs[0] as Dictionary) if not dlgs.is_empty() else {}
	show_bronze_dialogue(
		str(ln.get("speaker", "PROF. GINKGO")),
		str(ln.get("title_tag", "SUMMIT BREACH BOSS · GUZZLORD")),
		str(ln.get("text", "UB-05 Glutton, Guzzlord, is devouring the skylight distortion! Bring it down!")),
		ginkgo_portrait
	)
	var bctx: Dictionary = res.get("battle_context", {}) as Dictionary
	bctx["landmark_id"] = landmark_id
	launch_landmark_battle(bctx, do_scene_change)
	fractured_sky_summit_triggered.emit(res.duplicate(true))
	return res


func play_fractured_sky_climax_cutscene(options: Dictionary = {}) -> Dictionary:
	## Runs the full post-Guzzlord Observatory Climax cutscene via SideStoryManager:
	## reveals Prof. Ginkgo & Rival Vex, hides Guzzlord, fires the amber-dish resonance pillar,
	## collapses both the 3D skylight rings and the persistent ObservatorySkyRift, awards +15
	## Relic Shards + Trophy Room plaque record, and displays the carved-bronze completion banner!
	if SideStoryManager == null:
		return { "ok": false, "reason": "no_side_story_manager" }
	if is_instance_valid(_guzzlord_summit_sprite):
		_guzzlord_summit_sprite.visible = false
	if is_instance_valid(_ginkgo_sprite):
		_ginkgo_sprite.visible = true
	if is_instance_valid(_vex_sprite):
		_vex_sprite.visible = true

	var opts := options.duplicate(true)
	opts["scene_node"] = self
	opts["on_collapse_3d_rift"] = func() -> void:
		if is_instance_valid(_skylight_rift_root) and _skylight_rift_root.visible:
			var rtw := create_tween()
			rtw.tween_property(_skylight_rift_root, "scale", Vector3(1.15, 0.06, 1.15), 0.22).set_trans(Tween.TRANS_QUAD)
			rtw.tween_property(_skylight_rift_root, "scale", Vector3.ZERO, 0.16).set_trans(Tween.TRANS_BACK)
			rtw.tween_callback(func() -> void:
				if is_instance_valid(_skylight_rift_root):
					_skylight_rift_root.visible = false
					_skylight_rift_root.scale = Vector3.ONE
			)

	var res: Dictionary = await SideStoryManager.play_fractured_sky_climax(
		self,
		_ginkgo_sprite,
		_vex_sprite,
		observatory_sky_rift,
		camera,
		opts
	)
	refresh_fractured_sky_visuals()
	if bool(res.get("ok", false)):
		# Keep Prof. Ginkgo & Rival Vex visible in the Observatory right after sealing the sky tear
		if is_instance_valid(_ginkgo_sprite):
			_ginkgo_sprite.visible = true
		if is_instance_valid(_vex_sprite):
			_vex_sprite.visible = true
		fractured_sky_climax_completed.emit(res.duplicate(true))
	return res


func refresh_ultra_rift_visibility() -> bool:
	var unlocked: bool = (ChronoRiftManager != null and ChronoRiftManager.is_postgame_unlocked())
	if is_instance_valid(ultra_rift_portal):
		ultra_rift_portal.visible = unlocked
	return unlocked


func _play_cosmic_rift_flash(instant_mode: bool = false) -> void:
	if is_instance_valid(_ultra_rift_flash_layer):
		_ultra_rift_flash_layer.queue_free()
		_ultra_rift_flash_layer = null
	var cl := CanvasLayer.new()
	cl.name = "UltraRiftCosmicFlash"
	cl.layer = 96
	add_child(cl)
	_ultra_rift_flash_layer = cl

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(root)

	# Distorted violet-gold scan bands + bright cosmic core flash
	var veil := ColorRect.new()
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.color = Color("#3A106E", 0.72)
	root.add_child(veil)

	var stripe_colors: Array[Color] = [
		Color("#FFDF6E", 0.85),
		Color("#C664FF", 0.78),
		Color("#FFF6D4", 0.92),
		Color("#8E34FF", 0.75),
	]
	for si in range(6):
		var band := ColorRect.new()
		band.position = Vector2(0.0, float(si * 40 + (si % 2) * 8))
		band.size = Vector2(384.0, float(6 + (si % 3) * 4))
		band.color = stripe_colors[si % stripe_colors.size()]
		root.add_child(band)

	if AudioManager != null:
		AudioManager.play_sfx("sfx_shrine_awaken", 0.04, -2.0)

	if not instant_mode and is_inside_tree():
		var tw := create_tween()
		tw.tween_property(root, "modulate:a", 0.0, 0.35).set_delay(0.14)
		tw.tween_callback(func() -> void:
			if is_instance_valid(cl):
				cl.queue_free()
		)


func enter_ultra_rift_breach(species_override: String = "", do_scene_change: bool = false, instant_flash: bool = false) -> Dictionary:
	## Steps into the Post-Game Worldhearth Observatory Ultra Rift breach, cycling uncaught Ultra Beasts
	## with a distorted violet-gold cosmic intro flash before transitioning to BattleArena!
	if ChronoRiftManager == null:
		return { "ok": false, "reason": "missing_chrono_rift_manager" }
	refresh_ultra_rift_visibility()
	var sp := species_override.strip_edges().to_lower()
	if sp.is_empty():
		sp = ChronoRiftManager.get_next_uncaught_ultra_beast(true)
	_play_cosmic_rift_flash(instant_flash)
	var bctx: Dictionary = ChronoRiftManager.build_ultra_beast_battle_context(sp, 70)
	bctx["landmark_id"] = landmark_id
	ultra_rift_breach_entered.emit(sp, bctx.duplicate(true))
	return launch_landmark_battle(bctx, do_scene_change)


func _on_landmark_process(delta: float) -> void:
	if is_instance_valid(_astrolabe_outer):
		_astrolabe_outer.rotation.y += delta * 0.45
	if is_instance_valid(_astrolabe_mid):
		_astrolabe_mid.rotation.y -= delta * 0.72
		_astrolabe_mid.rotation.x += delta * 0.30
	if is_instance_valid(_astrolabe_inner):
		_astrolabe_inner.rotation.z += delta * 0.95
	if is_instance_valid(ultra_rift_portal) and ultra_rift_portal.visible:
		_ultra_rift_time += delta
		if is_instance_valid(_ultra_rift_outer_ring):
			_ultra_rift_outer_ring.rotation.z += delta * 1.45
		if is_instance_valid(_ultra_rift_inner_ring):
			_ultra_rift_inner_ring.rotation.z -= delta * 2.15
			_ultra_rift_inner_ring.rotation.y += delta * 0.85
		if is_instance_valid(_ultra_rift_core):
			var p := 1.0 + sin(_ultra_rift_time * 4.2) * 0.08
			_ultra_rift_core.scale = Vector3(0.95 * p, 1.12 * p, 0.34)
		if is_instance_valid(_ultra_rift_light):
			_ultra_rift_light.light_energy = 2.3 + sin(_ultra_rift_time * 3.8) * 0.65
	if is_instance_valid(_skylight_rift_root) and _skylight_rift_root.visible:
		if is_instance_valid(_skylight_outer_ring):
			_skylight_outer_ring.rotation.y += delta * 0.95
		if is_instance_valid(_skylight_inner_ring):
			_skylight_inner_ring.rotation.y -= delta * 1.65


func _refresh_shard_visuals() -> void:
	for i in range(_shard_pedestal_orbs.size()):
		if is_instance_valid(_shard_pedestal_orbs[i]):
			_shard_pedestal_orbs[i].visible = (i < meteorite_shards_collected)
	if is_instance_valid(_cosmic_sprite):
		_cosmic_sprite.visible = cosmic_unlocked
	if is_instance_valid(_meteor_orb):
		_meteor_orb.visible = not cosmic_unlocked


func track_incoming_meteoroid() -> Dictionary:
	meteoroid_locked = true
	if QuestManager != null:
		QuestManager.start_quest("side_worldhearth_observatory", false)
		QuestManager.set_poi_flag("observatory_meteoroid_locked", true)
		QuestManager.set_quest_progress("side_worldhearth_observatory", 1, 1, true)
	meteoroid_tracked.emit()
	return { "ok": true, "meteoroid_locked": true }


func collect_meteorite_shard(shard_idx: int) -> Dictionary:
	meteorite_shards_collected = clampi(maxi(meteorite_shards_collected + 1, shard_idx + 1), 0, 3)
	if QuestManager != null:
		if not QuestManager.is_quest_active("side_worldhearth_observatory") and not QuestManager.is_quest_completed("side_worldhearth_observatory"):
			QuestManager.start_quest("side_worldhearth_observatory", false)
		QuestManager.set_poi_flag("observatory_meteorite_shards", meteorite_shards_collected)
		if meteorite_shards_collected >= 3:
			cosmic_unlocked = true
			QuestManager.set_poi_flag("observatory_cosmic_unlocked", true)
			QuestManager.set_quest_progress("side_worldhearth_observatory", 2, 2, true)
		else:
			QuestManager.set_quest_progress("side_worldhearth_observatory", 1, 1, true)
	_refresh_shard_visuals()
	meteorite_shard_collected.emit(shard_idx, meteorite_shards_collected)
	return { "ok": true, "shards": meteorite_shards_collected, "cosmic_unlocked": cosmic_unlocked }


func trigger_cosmic_legendary_encounter(force_shiny: bool = false, instant_showcase: bool = false) -> Dictionary:
	## Routes rooftop Cosmic Legendary reveal cleanly through LegendaryEncounterDirector!
	cosmic_unlocked = true
	_refresh_shard_visuals()
	var roll: Dictionary = cosmic_data.call("roll_encounter_shiny", null, force_shiny) as Dictionary
	var is_sh: bool = bool(roll.get("is_shiny", false))
	if is_instance_valid(_cosmic_sprite) and is_sh:
		ShinyVisuals.apply_to_sprite_3d(_cosmic_sprite, "jirachi", true, false)
	spawn_shiny_starburst_at(Vector3(0.0, 2.4, -1.8), 1.1, instant_showcase)
	var bctx: Dictionary = cosmic_data.call("build_battle_context", roll) as Dictionary
	if is_instance_valid(director):
		director._show_carved_bronze_dialogue(
			"Jirachi",
			"jirachi",
			70,
			"[STARFALL COSMIC ANOMALY]",
			"CHIII-RAAH!! All three Meteorite Shards resonate inside the bronze astrolabe—Jirachi descends from the starlit dome!",
			is_sh,
			cosmic_data
		)
	if QuestManager != null:
		QuestManager.complete_quest("side_worldhearth_observatory", not instant_showcase)
	cosmic_legendary_awakened.emit("jirachi", is_sh, bctx.duplicate(true))
	landmark_legendary_triggered.emit("jirachi", is_sh)
	return launch_landmark_battle(bctx, false)


func interact_meteorite_pedestal(auto_save: bool = true) -> Dictionary:
	## Interacts with the Worldhearth Observatory Cosmic Meteorite Pedestal to open DeoxysFormModal.
	if not is_instance_valid(meteorite_pedestal):
		return { "ok": false, "reason": "missing_pedestal" }
	return meteorite_pedestal.interact(self, auto_save)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_E:
			if is_instance_valid(meteorite_pedestal) and not is_instance_valid(meteorite_pedestal._active_modal):
				var res := interact_meteorite_pedestal(true)
				if bool(res.get("opened_modal", false)):
					get_viewport().set_input_as_handled()
		elif kc == KEY_R:
			if is_instance_valid(ultra_rift_portal) and ultra_rift_portal.visible:
				get_viewport().set_input_as_handled()
				enter_ultra_rift_breach("", true, false)


func stage_observatory_showcase() -> void:
	## Deterministic framing for 80c_worldhearth_observatory.png!
	meteoroid_locked = true
	meteorite_shards_collected = 3
	cosmic_unlocked = true
	_refresh_shard_visuals()
	trigger_cosmic_legendary_encounter(false, true)
	if QuestManager != null:
		QuestManager.show_quest_toast_pinned(
			"STARFALL OVER WORLDHEARTH",
			"Meteorite Shards (3/3) — Cosmic Legendary awakened!",
			"SIDE",
			true
		)

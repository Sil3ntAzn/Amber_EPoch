class_name RimwatchSummit
extends LandmarkStageBase

## Post-Game — Rimwatch Summit Weather Beacon (res://scenes/landmarks/RimwatchSummit.tscn).
## High-altitude volcanic caldera peak crowned with an aged-bronze weather beacon outpost where
## the Outpost Ranger warns of a barometric crash right as Tornadus & Thundurus clash overhead!
## Target Capture: _visual_check/88c_forces_of_nature_storm_cutscene.png

signal forces_of_nature_released(unlocked_species: Array[String])

@export var auto_trigger_roamer_cutscene: bool = true

var _ranger_sprite: Sprite3D = null
var _vane_spinner: Node3D = null
var _beacon_light: OmniLight3D = null
var _storm_particles: GPUParticles3D = null


func _ready() -> void:
	landmark_id = "rimwatch_summit"
	landmark_title = "RIMWATCH SUMMIT"
	landmark_subtitle = "POST-GAME · CALDERA WEATHER BEACON"
	super._ready()
	if auto_trigger_roamer_cutscene:
		call_deferred("_try_auto_roamer_cutscene")


func _get_default_camera_pose() -> Dictionary:
	return { "pos": Vector3(0.0, 5.1, 9.6), "rot": Vector3(-21.0, 0.0, 0.0), "fov": 40.0 }


func _get_default_env_colors() -> Dictionary:
	return {
		"bg": Color("#111A2C"),
		"ambient": Color("#385468"),
		"ambient_energy": 0.92,
		"sun_color": Color("#B6E2FF"),
		"sun_energy": 1.25,
		"sun_rot": Vector3(-34.0, -32.0, 0.0),
		"fog_enabled": true,
		"fog_color": Color("#18263A"),
		"fog_density": 0.011,
		"glow_intensity": 0.78,
	}


func _build_landmark_geometry() -> void:
	var summit_mat := make_px_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#464A58"), Vector3(5.0, 5.0, 1.0), 0.84)
	var crag_mat := make_px_mat("res://assets/tiles/legendary_shrines/pillar_carved_basalt.png", Color("#262A36"), Vector3(2.0, 2.5, 1.0), 0.88)
	var lava_mat := make_px_mat("res://assets/tiles/legendary_shrines/magma_lake_seamless.png", Color("#E4581C"), Vector3(10.0, 10.0, 1.0), 0.25, Color("#FF4612"), 1.35)
	var bronze_mat := make_px_mat("", Color("#9E7242"), Vector3.ONE, 0.36, Color(0, 0, 0, 0), 0.0, 0.60)
	var timber_mat := make_px_mat("", Color("#4D3526"), Vector3.ONE, 0.86)
	var storm_amber := make_px_mat("", Color("#FFE258"), Vector3.ONE, 0.20, Color("#F4A236"), 2.5)
	storm_amber.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var gale_green := make_px_mat("", Color("#52F29E"), Vector3.ONE, 0.20, Color("#30DC82"), 2.2)
	gale_green.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# Storm-Indigo Panoramic Skybox Cylinder (crisp pixel clouds, zero blur!)
	var sky_cyl := MeshInstance3D.new()
	var scm := CylinderMesh.new()
	scm.top_radius = 28.0
	scm.bottom_radius = 28.0
	scm.height = 24.0
	scm.radial_segments = 24
	scm.cap_top = false
	scm.cap_bottom = false
	sky_cyl.mesh = scm
	sky_cyl.position = Vector3(0.0, 7.2, -4.0)
	var smat := StandardMaterial3D.new()
	var sky_p := "res://assets/tiles/legendary_shrines/skybox_polar_aurora_chasm.png"
	if ResourceLoader.exists(sky_p):
		smat.albedo_texture = ResourceLoader.load(sky_p) as Texture2D
		smat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	smat.albedo_color = Color("#4E7296")
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	smat.disable_fog = true
	sky_cyl.material_override = smat
	sky_cyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage_root.add_child(sky_cyl)

	# Glowing Molten Caldera Abyss far below the Rimwatch Peak!
	add_plane(stage_root, Vector2(46.0, 40.0), Vector3(0.0, -2.8, -4.0), lava_mat)

	# Stepped Obsidian & Carved-Masonry Summit Ridge Plateau
	add_cyl(stage_root, 6.2, 7.0, 1.4, 14, Vector3(0.0, -0.7, -0.4), summit_mat)
	add_cyl(stage_root, 4.4, 4.8, 0.28, 24, Vector3(0.0, 0.14, -1.6), crag_mat)

	# Jagged Basalt Spire Teeth framing the Caldera Rim
	for side: float in [-1.0, 1.0]:
		for i in range(3):
			var cx := side * (5.6 + float(i) * 1.1)
			var cz := 1.4 - float(i) * 2.8
			var ch := 3.2 + float((i + 1) % 2) * 1.9
			add_cyl(stage_root, 0.25, 1.15, ch, 6, Vector3(cx, ch * 0.45 - 0.6, cz), crag_mat, Vector3(4.0, float(i) * 38.0, side * -8.0))

	# West Outpost Bronze & Timber Weather-Beacon Tower + Rotating Gale Anemometer!
	var tower := Node3D.new()
	tower.name = "RimwatchWeatherBeacon"
	tower.position = Vector3(-4.0, 0.0, -0.5)
	stage_root.add_child(tower)
	add_box(tower, Vector3(1.65, 0.45, 1.65), Vector3(0.0, 0.22, 0.0), crag_mat)
	add_box(tower, Vector3(1.15, 2.55, 1.15), Vector3(0.0, 1.68, 0.0), timber_mat)
	add_box(tower, Vector3(1.42, 0.26, 1.42), Vector3(0.0, 3.05, 0.0), bronze_mat)
	add_cyl(tower, 0.14, 0.24, 1.55, 8, Vector3(0.0, 3.92, 0.0), bronze_mat)
	add_box(tower, Vector3(0.46, 0.46, 0.46), Vector3(0.0, 4.78, 0.0), storm_amber, Vector3(0.0, 45.0, 0.0), false)
	_beacon_light = add_omni(tower, Vector3(0.0, 4.9, 0.4), Color("#FFD84A"), 2.4, 10.5)

	_vane_spinner = Node3D.new()
	_vane_spinner.position = Vector3(0.0, 4.25, 0.0)
	tower.add_child(_vane_spinner)
	add_box(_vane_spinner, Vector3(1.55, 0.10, 0.10), Vector3.ZERO, bronze_mat)
	add_box(_vane_spinner, Vector3(0.10, 0.10, 1.55), Vector3.ZERO, bronze_mat)
	add_box(_vane_spinner, Vector3(0.24, 0.24, 0.24), Vector3(0.78, 0.0, 0.0), gale_green, Vector3.ZERO, false)
	add_box(_vane_spinner, Vector3(0.24, 0.24, 0.24), Vector3(-0.78, 0.0, 0.0), storm_amber, Vector3.ZERO, false)

	# East Bronze Telemetry Pillar + Wind-Swept Storm Braziers
	add_brazier(stage_root, Vector3(4.1, 0.0, 0.6), Color("#54F09E"), 1.35)
	add_brazier(stage_root, Vector3(3.6, 0.0, -3.4), Color("#FFE24A"), 1.35)

	# Whipping Gale Rain & Static Storm Particles!
	_storm_particles = GPUParticles3D.new()
	_storm_particles.position = Vector3(0.0, 3.8, -1.2)
	_storm_particles.amount = 64
	_storm_particles.lifetime = 1.4
	_storm_particles.preprocess = 0.8
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(7.6, 2.8, 5.2)
	pm.gravity = Vector3(-5.8, -4.6, 0.0)
	pm.initial_velocity_min = 2.4
	pm.initial_velocity_max = 4.8
	_storm_particles.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.08, 0.34)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.68, 0.94, 1.0, 0.72)
	rmat.emission_enabled = true
	rmat.emission = Color("#74E8FF")
	rmat.emission_energy_multiplier = 1.6
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = rmat
	_storm_particles.draw_pass_1 = qm
	stage_root.add_child(_storm_particles)

	# Actors: Player + Follower bracing on the Summit + Outpost Ranger warning beside the Beacon!
	spawn_player_at(Vector3(0.35, 0.0, 3.35), 3)
	follower_sprite = spawn_creature_3d("kindlony", Vector3(1.85, 0.0, 3.65), 1.32, false, true, 0.04)
	_ranger_sprite = spawn_character_3d("trial_guide", Vector3(-2.35, 0.0, 2.25), 2, 1.52)


func _on_landmark_process(delta: float) -> void:
	if is_instance_valid(_vane_spinner):
		_vane_spinner.rotation.y += delta * 6.5
	if is_instance_valid(_beacon_light):
		_beacon_light.light_energy = 2.0 + sin(_anim_t * 6.2) * 0.75


func _try_auto_roamer_cutscene() -> void:
	if RoamingCutsceneDirector == null:
		return
	var elig := RoamingCutsceneDirector.can_trigger_cutscene("event_forces_of_nature")
	if bool(elig.get("ok", false)):
		await trigger_roamer_cutscene()


func trigger_roamer_cutscene(options: Dictionary = {}) -> Dictionary:
	if RoamingCutsceneDirector == null:
		return { "ok": false, "reason": "no_director" }
	var res := await RoamingCutsceneDirector.play_cutscene("event_forces_of_nature", self, options)
	if bool(res.get("ok", false)):
		var sp_arr: Array[String] = []
		for raw_s in (res.get("unlocked_species", []) as Array):
			sp_arr.append(str(raw_s))
		forces_of_nature_released.emit(sp_arr)
	return res

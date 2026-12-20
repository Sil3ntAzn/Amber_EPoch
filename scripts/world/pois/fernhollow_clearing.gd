class_name FernhollowClearing
extends LandmarkStageBase

## Post-Game (100 Paleodex Entries) — Fernhollow Clearing (res://scenes/pois/FernhollowClearing.tscn).
## Sun-dappled prehistoric cycad glade hidden behind Fernhollow where Prof. Ginkgo delivers the
## Old Amber Chart and Mew peeks mischievously from behind a giant cycad before blinking out!

signal mew_sighting_completed(unlocked_species: Array[String])

@export var auto_trigger_roamer_cutscene: bool = true

var _ginkgo_sprite: Sprite3D = null


func _ready() -> void:
	landmark_id = "fernhollow_clearing"
	landmark_title = "FERNHOLLOW CLEARING"
	landmark_subtitle = "HIDDEN CYCAD SANCTUARY"
	super._ready()
	if auto_trigger_roamer_cutscene:
		call_deferred("_try_auto_roamer_cutscene")


func _get_default_camera_pose() -> Dictionary:
	return { "pos": Vector3(0.0, 5.2, 9.5), "rot": Vector3(-24.0, 0.0, 0.0), "fov": 38.0 }


func _get_default_env_colors() -> Dictionary:
	return {
		"bg": Color("#13281E"),
		"ambient": Color("#466C52"),
		"ambient_energy": 0.96,
		"sun_color": Color("#FFE8B2"),
		"sun_energy": 1.44,
		"sun_rot": Vector3(-40.0, -24.0, 0.0),
		"fog_enabled": true,
		"fog_color": Color("#1C3428"),
		"fog_density": 0.010,
		"glow_intensity": 0.62,
	}


func _build_landmark_geometry() -> void:
	## Lush Sun-Dappled Overworld-grade Cycad Glade (zero blocky box-frond trees!).
	var grass_mat := make_px_mat("res://assets/tiles/bw2/lush_grass_hd2d.png", Color("#6E945A"), Vector3(11.0, 9.5, 1.0), 0.90)
	var stone_mat := make_px_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#8E8A7C"), Vector3(2.4, 2.4, 1.0), 0.86)
	var amber_glow := make_px_mat("", Color("#FFD874"), Vector3.ONE, 0.22, Color("#F4A236"), 1.65)
	amber_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	add_plane(stage_root, Vector2(30.0, 26.0), Vector3(0.0, 0.0, -1.0), grass_mat)
	# Ancient Mossy Ammonite Stone Circle in the Glade Center
	add_cyl(stage_root, 3.2, 3.4, 0.14, 24, Vector3(0.0, 0.07, -1.4), stone_mat)
	HD2DEnvironment.add_quad_screen(stage_root, Vector2(4.6, 4.6), Vector3(0.0, 0.155, -1.4), HD2DEnvironment.make_ammonite_plaza_mosaic_mat(), Vector3(-90.0, 0.0, 0.0))
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.6
	tm.outer_radius = 2.75
	tm.rings = 32
	ring.mesh = tm
	ring.position = Vector3(0.0, 0.16, -1.4)
	ring.material_override = amber_glow
	stage_root.add_child(ring)

	# Handcrafted HD2D Cycad Ring — with the Signature Giant Eastern Cycad at (2.8, 0.0, -2.5) where Mew peeks!
	var cycad_positions: Array[Vector3] = [
		Vector3(-4.8, 0.0, -2.4),
		Vector3(-3.6, 0.0, -4.6),
		Vector3(-0.6, 0.0, -5.2),
		Vector3(2.8, 0.0, -2.5),
		Vector3(4.8, 0.0, -1.2),
		Vector3(-4.4, 0.0, 1.6),
		Vector3(4.6, 0.0, 2.0),
	]
	var fern_tex := HD2DEnvironment.load_pixel_tex("res://assets/props/mesozoic_fern.png")
	for ci in range(cycad_positions.size()):
		var cp := cycad_positions[ci]
		var is_mew_cycad := cp.distance_to(Vector3(2.8, 0.0, -2.5)) < 0.2
		stage_root.add_child(HD2DEnvironment.build_hd2d_tree("cycad", cp, 1.32 if is_mew_cycad else 1.02, ci))
		if fern_tex != null:
			add_pixel_prop_sprite(stage_root, fern_tex, cp + Vector3(-0.75 if cp.x > 0.0 else 0.75, 0.0, 0.65), 0.92)
	for bp: Vector3 in [Vector3(-3.2, 0.0, -0.4), Vector3(3.8, 0.0, 0.4), Vector3(-2.0, 0.0, -4.2)]:
		stage_root.add_child(HD2DEnvironment.build_mossy_basalt_boulder(bp, 0.95, int(absf(bp.x))))
	stage_root.add_child(HD2DEnvironment.build_amber_crystal_cluster(Vector3(-2.75, 0.0, -2.35), 0.72, true))
	stage_root.add_child(HD2DEnvironment.build_flower_bed(Vector3(-2.6, 0.02, 1.4), Vector2(2.0, 1.0)))
	stage_root.add_child(HD2DEnvironment.build_flower_bed(Vector3(2.6, 0.02, 1.2), Vector2(2.0, 1.0)))
	stage_root.add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(0.0, 3.6, -1.4), 2.5, 6.2, Vector3(16.0, 0.0, 10.0), Color("#FFE6A4"), 0.14))
	add_omni(stage_root, Vector3(2.4, 1.8, -2.1), Color("#FFA6E8"), 1.45, 6.5)
	add_omni(stage_root, Vector3(0.0, 3.2, -1.4), Color("#FFE49C"), 1.75, 9.5)

	spawn_player_at(Vector3(0.0, 0.0, 3.0), 3)
	follower_sprite = spawn_creature_3d("kindlony", Vector3(-1.3, 0.0, 3.4), 1.30, false, false, 0.04)
	_ginkgo_sprite = spawn_character_3d("professor", Vector3(-1.95, 0.0, 1.55), 2, 1.50)


func _try_auto_roamer_cutscene() -> void:
	if RoamingCutsceneDirector == null:
		return
	var elig := RoamingCutsceneDirector.can_trigger_cutscene("event_mew_clearing")
	if bool(elig.get("ok", false)):
		await trigger_roamer_cutscene()


func trigger_roamer_cutscene(options: Dictionary = {}) -> Dictionary:
	if RoamingCutsceneDirector == null:
		return { "ok": false, "reason": "no_director" }
	var res := await RoamingCutsceneDirector.play_cutscene("event_mew_clearing", self, options)
	if bool(res.get("ok", false)):
		var sp_arr: Array[String] = []
		for raw_s in (res.get("unlocked_species", []) as Array):
			sp_arr.append(str(raw_s))
		mew_sighting_completed.emit(sp_arr)
	return res

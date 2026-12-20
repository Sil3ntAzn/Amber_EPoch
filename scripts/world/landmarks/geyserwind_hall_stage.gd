class_name GeyserwindHallStage
extends LandmarkStageBase

## Post-Act 2 — Geyserwind Hall Open-Arch Gallery (res://scenes/landmarks/GeyserwindHall.tscn).
## Soaring windswept bronze-and-basalt hall framed by tri-color elemental crystal arches where
## Articuno, Zapdos, and Moltres carve frost, lightning, and flame contrails across the skylight!

signal kanto_birds_released(unlocked_species: Array[String])

@export var auto_trigger_roamer_cutscene: bool = true


func _ready() -> void:
	landmark_id = "geyserwind_hall"
	landmark_title = "GEYSERWIND HALL"
	landmark_subtitle = "OPEN-ARCH SKY GALLERY"
	super._ready()
	if auto_trigger_roamer_cutscene:
		call_deferred("_try_auto_roamer_cutscene")


func _get_default_camera_pose() -> Dictionary:
	return { "pos": Vector3(0.0, 5.4, 10.2), "rot": Vector3(-22.0, 0.0, 0.0), "fov": 40.0 }


func _get_default_env_colors() -> Dictionary:
	return {
		"bg": Color("#132036"),
		"ambient": Color("#486484"),
		"ambient_energy": 0.94,
		"sun_color": Color("#FFE6BC"),
		"sun_energy": 1.38,
		"sun_rot": Vector3(-32.0, -26.0, 0.0),
		"fog_enabled": true,
		"fog_color": Color("#1B2C46"),
		"fog_density": 0.009,
		"glow_intensity": 0.68,
	}


func _build_landmark_geometry() -> void:
	var floor_mat := make_px_mat("res://assets/tiles/legendary_shrines/floor_sky_pillar.png", Color("#8C9AB0"), Vector3(6.0, 6.0, 1.0), 0.78)
	var pillar_mat := make_px_mat("res://assets/tiles/legendary_shrines/pillar_carved_basalt.png", Color("#3E4658"), Vector3(1.5, 2.4, 1.0), 0.84)
	var bronze_mat := make_px_mat("", Color("#A87A46"), Vector3.ONE, 0.36, Color(0, 0, 0, 0), 0.0, 0.60)
	var ice_glow := make_px_mat("", Color("#78EEFF"), Vector3.ONE, 0.2, Color("#40D8FF"), 2.1)
	ice_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var zap_glow := make_px_mat("", Color("#FFE24A"), Vector3.ONE, 0.2, Color("#FFCC24"), 2.1)
	zap_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var fire_glow := make_px_mat("", Color("#FF6A38"), Vector3.ONE, 0.2, Color("#FF4618"), 2.1)
	fire_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	add_box(stage_root, Vector3(16.0, 1.2, 16.0), Vector3(0.0, -0.6, -1.0), floor_mat)
	# Tri-Elemental Open Sky Arches
	var mats: Array[Material] = [ice_glow, zap_glow, fire_glow]
	var cols: Array[Color] = [Color("#78EEFF"), Color("#FFE24A"), Color("#FF6A38")]
	for i in range(3):
		var az := 1.6 - float(i) * 3.4
		for side: float in [-1.0, 1.0]:
			add_cyl(stage_root, 0.45, 0.58, 6.2, 8, Vector3(side * 5.2, 3.1, az), pillar_mat)
			add_box(stage_root, Vector3(0.32, 2.2, 0.32), Vector3(side * 4.4, 3.8, az), mats[i], Vector3.ZERO, false)
		add_box(stage_root, Vector3(11.4, 0.46, 0.56), Vector3(0.0, 6.2, az), bronze_mat)
		add_omni(stage_root, Vector3(0.0, 4.4, az), cols[i], 1.75, 8.5)

	spawn_player_at(Vector3(0.0, 0.0, 3.8), 3)
	follower_sprite = spawn_creature_3d("kindlony", Vector3(-1.5, 0.0, 4.1), 1.32, false, false, 0.04)

	# Act 2 Wind Tap Staging (visible while syndicate_story_step <= 2): Admin Voss + 2 Grunts siphoning the wind-wheels!
	if SyndicateStoryDirector == null or SyndicateStoryDirector.get_step() <= 2:
		spawn_character_3d("admin_voss", Vector3(0.0, 0.0, -1.6), 0, 1.56)
		var g_west := spawn_character_3d("syndicate_grunt", Vector3(-2.4, 0.0, -2.0), 0, 1.46)
		var g_east := spawn_character_3d("syndicate_grunt", Vector3(2.4, 0.0, -2.0), 0, 1.46)
		register_battleable_raid_grunt("grunt_geyserwind_relay_a", g_west)
		register_battleable_raid_grunt("grunt_geyserwind_relay_b", g_east)


func trigger_syndicate_geyserwind_tap(options: Dictionary = {}) -> Dictionary:
	if SyndicateStoryDirector == null:
		return { "ok": false, "reason": "no_syndicate_director" }
	return await SyndicateStoryDirector.play_act2_geyserwind_tap(self, options)


func _try_auto_roamer_cutscene() -> void:
	if RoamingCutsceneDirector == null:
		return
	var elig := RoamingCutsceneDirector.can_trigger_cutscene("event_kanto_birds")
	if bool(elig.get("ok", false)):
		await trigger_roamer_cutscene()


func trigger_roamer_cutscene(options: Dictionary = {}) -> Dictionary:
	if RoamingCutsceneDirector == null:
		return { "ok": false, "reason": "no_director" }
	var res := await RoamingCutsceneDirector.play_cutscene("event_kanto_birds", self, options)
	if bool(res.get("ok", false)):
		var sp_arr: Array[String] = []
		for raw_s in (res.get("unlocked_species", []) as Array):
			sp_arr.append(str(raw_s))
		kanto_birds_released.emit(sp_arr)
	return res

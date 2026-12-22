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
	_refresh_geyserwind_hint_bar()
	if auto_trigger_roamer_cutscene:
		call_deferred("_try_auto_roamer_cutscene")


func _refresh_geyserwind_hint_bar() -> void:
	if not get_undefeated_raid_grunt_ids().is_empty():
		add_action_hint_bar("[E] BATTLE RELAY GRUNTS  ·  [ESC] EXIT TO GEYSERWIND")
	elif SyndicateStoryDirector != null and SyndicateStoryDirector.get_step() < 3:
		add_action_hint_bar("[E] CONFRONT ADMIN VOSS  ·  [ESC] EXIT TO GEYSERWIND")
	else:
		add_action_hint_bar("[E] INSPECT SKY GALLERY  ·  [ESC] EXIT TO GEYSERWIND")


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

	# Panoramic Twilight Skybox Cylinder behind the Open-Arch Sky Gallery (matches Drakeperch Spire!)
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
	smat.albedo_color = Color("#5A7EA6")
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	smat.disable_fog = true
	sky_cyl.material_override = smat
	sky_cyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage_root.add_child(sky_cyl)

	add_box(stage_root, Vector3(16.0, 1.2, 16.0), Vector3(0.0, -0.6, -1.0), floor_mat)
	# Royal woven sky-gallery runner carpet & carved stone perimeter balustrades!
	var runner_mat := make_pixel_preset_mat("woven_runner_rug", Color("#D8DCE8"), Vector3(1.0, 4.5, 1.0))
	add_plane(stage_root, Vector2(3.2, 13.4), Vector3(0.0, 0.02, -0.6), runner_mat)
	for side: float in [-1.0, 1.0]:
		add_box(stage_root, Vector3(0.45, 0.82, 14.8), Vector3(side * 6.8, 0.41, -0.8), pillar_mat)
		add_box(stage_root, Vector3(0.58, 0.14, 15.0), Vector3(side * 6.8, 0.86, -0.8), bronze_mat)
		add_brazier(stage_root, Vector3(side * 5.8, 0.0, 4.2), Color("#FFB844"), 1.35)
		add_brazier(stage_root, Vector3(side * 5.8, 0.0, -6.4), Color("#6CE6FF"), 1.35)
	var fern_tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/house_plant_triassic_fern.png")
	if fern_tex != null:
		add_pixel_prop_sprite(stage_root, fern_tex, Vector3(-5.8, 0.0, 0.0), 1.38)
		add_pixel_prop_sprite(stage_root, fern_tex, Vector3(5.8, 0.0, 0.0), 1.38)

	# Tri-Elemental Open Sky Arches with carved cornices & hanging honor banners
	var mats: Array[Material] = [ice_glow, zap_glow, fire_glow]
	var cols: Array[Color] = [Color("#78EEFF"), Color("#FFE24A"), Color("#FF6A38")]
	for i in range(3):
		var az := 1.6 - float(i) * 3.4
		for side: float in [-1.0, 1.0]:
			add_box(stage_root, Vector3(1.22, 0.34, 1.22), Vector3(side * 5.2, 0.17, az), bronze_mat)
			add_cyl(stage_root, 0.45, 0.58, 6.2, 8, Vector3(side * 5.2, 3.1, az), pillar_mat)
			add_box(stage_root, Vector3(0.32, 2.2, 0.32), Vector3(side * 4.4, 3.8, az), mats[i], Vector3.ZERO, false)
			HD2DEnvironment.add_quad_screen(stage_root, Vector2(0.82, 1.35), Vector3(side * 5.2, 4.55, az + 0.52), HD2DEnvironment.make_framed_poster_mat("res://assets/interiors/dojo_honor_banner.png"))
		add_box(stage_root, Vector3(11.4, 0.46, 0.56), Vector3(0.0, 6.2, az), bronze_mat)
		add_box(stage_root, Vector3(12.2, 0.24, 0.78), Vector3(0.0, 6.52, az), pillar_mat)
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


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_dialogue_layer):
		super._unhandled_input(event)
		return
	if input_locked or is_instance_valid(_modal_layer):
		return
	if SyndicateStoryDirector != null and SyndicateStoryDirector.is_playing():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return_to_overworld_zone("res://scenes/overworld/geyserwind_hall.tscn")
		return
	var is_interact := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact")) or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_E)
	if is_interact:
		get_viewport().set_input_as_handled()
		var live_sc := perform_scene_change or DisplayServer.get_name() != "headless"
		if not get_undefeated_raid_grunt_ids().is_empty():
			challenge_raid_grunt("", live_sc)
			_refresh_geyserwind_hint_bar()
			return
		if SyndicateStoryDirector != null and SyndicateStoryDirector.get_step() < 3:
			var vres := await trigger_syndicate_geyserwind_tap({ "fast_mode": DisplayServer.get_name() == "headless" })
			if bool(vres.get("ok", false)) and vres.get("battle_context") is Dictionary:
				launch_landmark_battle(vres["battle_context"] as Dictionary, live_sc)
			_refresh_geyserwind_hint_bar()
			return
		show_bronze_dialogue("GEYSERWIND SKY GALLERY", "[WINDS AT PEACE]", "The Syndicate's storm-siphon relays are silent. The sky-arches hum softly with the wake of Articuno, Zapdos, and Moltres.")

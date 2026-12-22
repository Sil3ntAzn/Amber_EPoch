class_name SparkcragSanctum
extends LandmarkStageBase

## Post-Act 1 — Sparkcrag Sanctum (res://scenes/landmarks/SparkcragSanctum.tscn).
## Sunken volcanic basalt shrine inspired by Johto's Burned Tower where Raikou, Entei, and
## Suicune slumber atop a carved First Accord basalt dais until awakened by the player!
## Target Capture: _visual_check/88b_johto_beasts_sanctum_cutscene.png

signal beasts_awakened(unlocked_species: Array[String])
signal ruin_volcarona_triggered(payload: Dictionary)

@export var auto_trigger_roamer_cutscene: bool = true

var _dais_glow_rings: Array[MeshInstance3D] = []
var _ember_particles: GPUParticles3D = null
var volcarona_sprite: Sprite3D = null
var volcarona_area: Area3D = null
var volcarona_light: OmniLight3D = null
var _volcarona_busy: bool = false


func _ready() -> void:
	landmark_id = "sparkcrag_sanctum"
	landmark_title = "SPARKCRAG SANCTUM"
	landmark_subtitle = "ASHEN BASALT DAIS"
	super._ready()
	if GameState != null and not GameState.homage_event_resolved.is_connected(_on_homage_resolved):
		GameState.homage_event_resolved.connect(_on_homage_resolved)
	refresh_ruin_volcarona()
	_refresh_sanctum_hint_bar()
	if auto_trigger_roamer_cutscene:
		call_deferred("_try_auto_roamer_cutscene")


func _refresh_sanctum_hint_bar() -> void:
	var act1_ready := SyndicateStoryDirector != null and SyndicateStoryDirector.get_step() == 0 and (GameState == null or GameState.main_story_act <= 1)
	if act1_ready:
		if not get_undefeated_raid_grunt_ids().is_empty():
			add_action_hint_bar("[E] BATTLE SYNDICATE GRUNTS  ·  [V] ANCIENT VOLCARONA  ·  [ESC] EXIT")
		else:
			add_action_hint_bar("[E] CONFRONT ADMIN PETRA  ·  [V] ANCIENT VOLCARONA  ·  [ESC] EXIT")
	else:
		add_action_hint_bar("[E / V] ANCIENT VOLCARONA  ·  [ESC] EXIT TO SPARKCRAG")


func _exit_tree() -> void:
	if GameState != null and GameState.homage_event_resolved.is_connected(_on_homage_resolved):
		GameState.homage_event_resolved.disconnect(_on_homage_resolved)
	super._exit_tree()


func _on_homage_resolved(event_id: String, _outcome: String, _summary: Dictionary) -> void:
	if event_id == "ruin_volcarona":
		refresh_ruin_volcarona()


func _get_default_camera_pose() -> Dictionary:
	return { "pos": Vector3(0.0, 5.2, 9.4), "rot": Vector3(-23.0, 0.0, 0.0), "fov": 38.0 }


func _get_default_env_colors() -> Dictionary:
	return {
		"bg": Color("#140D12"),
		"ambient": Color("#543A34"),
		"ambient_energy": 0.94,
		"sun_color": Color("#FFD292"),
		"sun_energy": 1.38,
		"sun_rot": Vector3(-46.0, -22.0, 0.0),
		"fog_enabled": true,
		"fog_color": Color("#1F1316"),
		"fog_density": 0.011,
		"glow_intensity": 0.70,
	}


func _build_landmark_geometry() -> void:
	var floor_mat := make_px_mat("res://assets/tiles/legendary_shrines/floor_ancient_ruin.png", Color("#4A4448"), Vector3(6.0, 6.0, 1.0), 0.84)
	var dais_mat := make_px_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#343038"), Vector3(3.0, 3.0, 1.0), 0.82)
	var pillar_mat := make_px_mat("res://assets/tiles/legendary_shrines/pillar_carved_basalt.png", Color("#2D2830"), Vector3(1.5, 2.5, 1.0), 0.88)
	var bronze_mat := make_px_mat("", Color("#9C6F3F"), Vector3.ONE, 0.38, Color(0, 0, 0, 0), 0.0, 0.58)
	var ember_pit := make_px_mat("res://assets/tiles/legendary_shrines/magma_lake_seamless.png", Color("#E85820"), Vector3(6.0, 6.0, 1.0), 0.30, Color("#FF4612"), 1.35)
	var gold_glow := make_px_mat("", Color("#FFE074"), Vector3.ONE, 0.22, Color("#F4A236"), 2.0)
	gold_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var cyan_glow := make_px_mat("", Color("#72F0FF"), Vector3.ONE, 0.22, Color("#3AD8FF"), 2.1)
	cyan_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var spark_glow := make_px_mat("", Color("#FFE85A"), Vector3.ONE, 0.22, Color("#FFD230"), 2.1)
	spark_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var flame_glow := make_px_mat("", Color("#FF7442"), Vector3.ONE, 0.22, Color("#FF4A1A"), 2.1)
	flame_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# Deep Volcanic Subfloor & Enclosing Charred Basalt Sanctum Walls (Burned-Tower atmosphere!)
	add_plane(stage_root, Vector2(38.0, 32.0), Vector3(0.0, -1.6, -2.0), ember_pit)
	add_box(stage_root, Vector3(16.0, 1.6, 15.0), Vector3(0.0, -0.8, -0.4), floor_mat)
	add_box(stage_root, Vector3(22.0, 10.0, 1.2), Vector3(0.0, 3.6, -8.2), pillar_mat)
	add_box(stage_root, Vector3(1.2, 10.0, 18.0), Vector3(-8.4, 3.6, -0.8), pillar_mat)
	add_box(stage_root, Vector3(1.2, 10.0, 18.0), Vector3(8.4, 3.6, -0.8), pillar_mat)

	# Stepped Circular Carved-Basalt Dais for the Three Awakening Guardians!
	add_cyl(stage_root, 4.7, 5.1, 0.28, 32, Vector3(0.0, 0.14, -2.0), dais_mat)
	add_cyl(stage_root, 3.7, 3.95, 0.22, 32, Vector3(0.0, 0.36, -2.0), floor_mat)
	# Approach basalt stairs from the player side
	add_box(stage_root, Vector3(2.8, 0.16, 0.85), Vector3(0.0, 0.08, 2.75), dais_mat)
	add_box(stage_root, Vector3(2.4, 0.26, 0.65), Vector3(0.0, 0.13, 2.10), dais_mat)

	# Glowing Concentric Bronze & Amber Accord Rings etched into the Dais
	for rad: float in [3.55, 2.35]:
		var tr := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = rad - 0.06
		tm.outer_radius = rad + 0.06
		tm.rings = 40
		tr.mesh = tm
		tr.position = Vector3(0.0, 0.49, -2.0)
		tr.material_override = gold_glow
		stage_root.add_child(tr)
		_dais_glow_rings.append(tr)

	# Three Elemental Slumber Plinths: West (Raikou Gold), Center-Front (Suicune Cyan), East (Entei Crimson)
	var plinth_specs := [
		{ "pos": Vector3(-2.35, 0.42, -2.2), "mat": spark_glow, "col": Color("#FFE044") },
		{ "pos": Vector3(0.0, 0.46, -1.65), "mat": cyan_glow, "col": Color("#56E0FF") },
		{ "pos": Vector3(2.35, 0.42, -2.2), "mat": flame_glow, "col": Color("#FF6A32") },
	]
	for ps in plinth_specs:
		var pp: Vector3 = ps["pos"] as Vector3
		add_cyl(stage_root, 0.78, 0.92, 0.16, 16, pp - Vector3(0.0, 0.04, 0.0), dais_mat)
		var ring := MeshInstance3D.new()
		var rtm := TorusMesh.new()
		rtm.inner_radius = 0.68
		rtm.outer_radius = 0.78
		rtm.rings = 24
		ring.mesh = rtm
		ring.position = pp + Vector3(0.0, 0.06, 0.0)
		ring.material_override = ps["mat"] as Material
		stage_root.add_child(ring)
		add_omni(stage_root, pp + Vector3(0.0, 1.1, 0.2), ps["col"] as Color, 1.85, 5.8)

	# Six Fractured Charred Basalt Columns + Aged-Bronze Sanctuary Braziers + Overhead Broken Arch
	for side: float in [-1.0, 1.0]:
		for i in range(3):
			var cz := 2.4 - float(i) * 3.1
			var h := 4.8 + float(i % 2) * 1.1
			add_cyl(stage_root, 0.48, 0.62, h, 8, Vector3(side * 5.8, h * 0.5, cz), pillar_mat)
			add_box(stage_root, Vector3(1.18, 0.24, 1.18), Vector3(side * 5.8, 0.12, cz), bronze_mat)
			if i != 1:
				add_brazier(stage_root, Vector3(side * 4.45, 0.0, cz + 0.55), Color("#FF882A"), 1.35)
		# Overhead Charred Roof Beams framing the skylight shaft
		add_box(stage_root, Vector3(3.4, 0.42, 0.52), Vector3(side * 4.2, 5.6, -2.0), bronze_mat, Vector3(0.0, 0.0, side * -12.0))

	# Twin Sunlit Skylight God-Rays descending from the Collapsed Oculus onto the Dais!
	var ray_mat := StandardMaterial3D.new()
	ray_mat.albedo_color = Color(1.0, 0.86, 0.56, 0.10)
	ray_mat.emission_enabled = true
	ray_mat.emission = Color("#FFC66E")
	ray_mat.emission_energy_multiplier = 0.85
	ray_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ray_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for sx: float in [-1.35, 1.35]:
		add_cyl(stage_root, 1.15, 2.25, 9.2, 16, Vector3(sx, 4.4, -2.1), ray_mat, Vector3(0.0, 0.0, sx * -6.0), false)

	# Floating Pixel Ash & Ember Motes
	_ember_particles = GPUParticles3D.new()
	_ember_particles.position = Vector3(0.0, 1.2, -1.6)
	_ember_particles.amount = 36
	_ember_particles.lifetime = 3.2
	_ember_particles.preprocess = 1.6
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(6.2, 2.2, 4.6)
	pm.gravity = Vector3(0.0, 0.55, 0.0)
	pm.initial_velocity_min = 0.15
	pm.initial_velocity_max = 0.55
	_ember_particles.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.11, 0.11)
	var emat := StandardMaterial3D.new()
	emat.albedo_color = Color("#FFBA4A")
	emat.emission_enabled = true
	emat.emission = Color("#FF8628")
	emat.emission_energy_multiplier = 2.4
	emat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	emat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = emat
	_ember_particles.draw_pass_1 = qm
	stage_root.add_child(_ember_particles)

	# Player + Follower standing on the south sanctum flagstones facing the Basalt Dais!
	spawn_player_at(Vector3(0.0, 0.0, 3.6), 3)
	follower_sprite = spawn_creature_3d("kindlony", Vector3(-1.45, 0.0, 3.9), 1.32, false, false, 0.04)

	# Deepest Chamber Relic Castle Homage: Static Ancient Ruin Volcarona (Lv. 35 -> Lv. 65 Post-League Respawn)
	add_cyl(stage_root, 1.15, 1.35, 0.24, 16, Vector3(0.0, 0.12, -5.25), dais_mat)
	volcarona_sprite = spawn_creature_3d("volcarona", Vector3(0.0, 0.56, -5.25), 2.15, false, false, 0.09)
	volcarona_sprite.name = "AncientRuinVolcaronaSprite"
	volcarona_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	volcarona_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	volcarona_light = add_omni(stage_root, Vector3(0.0, 1.85, -4.95), Color("#FF9436"), 2.25, 7.2)
	volcarona_area = Area3D.new()
	volcarona_area.name = "AncientRuinVolcaronaArea"
	volcarona_area.position = Vector3(0.0, 0.95, -5.25)
	var vcol := CollisionShape3D.new()
	var vshp := SphereShape3D.new()
	vshp.radius = 1.55
	vcol.shape = vshp
	volcarona_area.add_child(vcol)
	stage_root.add_child(volcarona_area)

	# Act 1 Obsidian Syndicate Siphon Staging (visible ONLY in Act 1 while syndicate_story_step == 0):
	# Admin Petra + 2 Syndicate Grunts drilling into the basalt dais + Rival Vex backing you up!
	var act1_syndicate_active := (GameState == null or GameState.main_story_act <= 1) and (SyndicateStoryDirector == null or SyndicateStoryDirector.get_step() == 0)
	if act1_syndicate_active:
		var syn_group := Node3D.new()
		syn_group.name = "Act1SyndicateStaging"
		stage_root.add_child(syn_group)
		var drill_mat := make_px_mat("", Color("#2C2632"), Vector3.ONE, 0.60, Color(0, 0, 0, 0), 0.0, 0.52)
		var drill_glow := make_px_mat("", Color("#FF9838"), Vector3.ONE, 0.22, Color("#F4A236"), 2.2)
		drill_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var drill_root := Node3D.new()
		drill_root.name = "SyndicateBasaltDrill"
		drill_root.position = Vector3(0.0, 0.46, -0.55)
		syn_group.add_child(drill_root)
		add_cyl(drill_root, 0.42, 0.14, 1.35, 8, Vector3(0.0, 0.68, 0.0), drill_mat)
		add_cyl(drill_root, 0.48, 0.48, 0.16, 8, Vector3(0.0, 1.24, 0.0), drill_glow, Vector3.ZERO, false)
		var p_sp := spawn_character_3d("admin_petra", Vector3(0.0, 0.46, 0.45), 0, 1.54)
		var g1_sp := spawn_character_3d("syndicate_grunt", Vector3(-1.85, 0.36, -0.25), 0, 1.46)
		var g2_sp := spawn_character_3d("syndicate_grunt", Vector3(1.85, 0.36, -0.25), 0, 1.46)
		var v_sp := spawn_character_3d("vex", Vector3(1.55, 0.0, 3.85), 3, 1.50)
		for s in [p_sp, g1_sp, g2_sp, v_sp]:
			if is_instance_valid(s):
				s.reparent(syn_group, true)
		register_battleable_raid_grunt("grunt_sanctum_drill_a", g1_sp)
		register_battleable_raid_grunt("grunt_sanctum_drill_b", g2_sp)


func trigger_syndicate_sparkcrag_siphon(options: Dictionary = {}) -> Dictionary:
	if SyndicateStoryDirector == null:
		return { "ok": false, "reason": "no_syndicate_director" }
	return await SyndicateStoryDirector.play_act1_sparkcrag_siphon(self, options)


func _on_landmark_process(_delta: float) -> void:
	for i in range(_dais_glow_rings.size()):
		var r := _dais_glow_rings[i]
		if is_instance_valid(r):
			r.rotation.y += _delta * (0.28 if i == 0 else -0.36)


func _try_auto_roamer_cutscene() -> void:
	if RoamingCutsceneDirector == null:
		return
	var elig := RoamingCutsceneDirector.can_trigger_cutscene("event_johto_beasts")
	if bool(elig.get("ok", false)):
		await trigger_roamer_cutscene()


func trigger_roamer_cutscene(options: Dictionary = {}) -> Dictionary:
	if RoamingCutsceneDirector == null:
		return { "ok": false, "reason": "no_director" }
	var syn_grp := stage_root.get_node_or_null("Act1SyndicateStaging") if is_instance_valid(stage_root) else null
	if is_instance_valid(syn_grp):
		syn_grp.visible = false
	var res := await RoamingCutsceneDirector.play_cutscene("event_johto_beasts", self, options)
	if bool(res.get("ok", false)):
		var sp_arr: Array[String] = []
		for raw_s in (res.get("unlocked_species", []) as Array):
			sp_arr.append(str(raw_s))
		beasts_awakened.emit(sp_arr)
	return res


func refresh_ruin_volcarona() -> bool:
	var vis := GameState == null or GameState.is_ruin_volcarona_visible()
	if is_instance_valid(volcarona_sprite):
		volcarona_sprite.visible = vis
	if is_instance_valid(volcarona_light):
		volcarona_light.visible = vis
	if is_instance_valid(volcarona_area):
		volcarona_area.set_deferred("monitoring", vis)
		volcarona_area.set_deferred("monitorable", vis)
	return vis


func interact_ruin_volcarona(do_scene_change: bool = false) -> Dictionary:
	if _volcarona_busy or not refresh_ruin_volcarona():
		return { "ok": false, "reason": "volcarona_unavailable" }
	_volcarona_busy = true
	ClassicHomagePayloads.play_official_cry("volcarona")
	spawn_shiny_starburst_at(Vector3(0.0, 1.65, -5.15), 1.05, true)
	var lv: int = GameState.get_ruin_volcarona_level() if GameState != null else 35
	var msg := "SHREEE-AAHH!! Solar embers erupt across the sunken sanctum as an ancient Lv.%d Volcarona spreads its six blazing wings!" % lv
	if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
		HUDToastManager.show_toast(msg)
	show_bronze_dialogue(
		"ANCIENT VOLCARONA",
		"[SUNKEN SANCTUM · LV.%d]" % lv,
		msg,
		volcarona_sprite.texture if is_instance_valid(volcarona_sprite) else null,
		false
	)
	var payload := ClassicHomagePayloads.build_ruin_volcarona_payload()
	ruin_volcarona_triggered.emit(payload)
	launch_landmark_battle(payload, do_scene_change)
	_volcarona_busy = false
	return { "ok": true, "level": lv, "payload": payload }


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_dialogue_layer):
		super._unhandled_input(event)
		return
	if input_locked or _volcarona_busy or is_instance_valid(_modal_layer):
		return
	if SyndicateStoryDirector != null and SyndicateStoryDirector.is_playing():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return_to_overworld_zone("res://scenes/overworld/sparkcrag_city.tscn")
		return
	var is_volc_key := event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_V
	var is_interact := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact")) or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_E)
	if is_interact and not get_undefeated_raid_grunt_ids().is_empty():
		super._unhandled_input(event)
		_refresh_sanctum_hint_bar()
		return
	if is_interact and not is_volc_key and SyndicateStoryDirector != null and SyndicateStoryDirector.get_step() == 0 and (GameState == null or GameState.main_story_act <= 1):
		get_viewport().set_input_as_handled()
		var live_sc := perform_scene_change or DisplayServer.get_name() != "headless"
		var sres := await trigger_syndicate_sparkcrag_siphon({ "fast_mode": DisplayServer.get_name() == "headless" })
		if bool(sres.get("ok", false)) and sres.get("battle_context") is Dictionary:
			launch_landmark_battle(sres["battle_context"] as Dictionary, live_sc)
		_refresh_sanctum_hint_bar()
		return
	if is_volc_key or is_interact:
		get_viewport().set_input_as_handled()
		if refresh_ruin_volcarona():
			interact_ruin_volcarona(perform_scene_change or DisplayServer.get_name() != "headless")
		elif GameState != null and GameState.ruin_volcarona_fled_or_ko and not GameState.ruin_volcarona_caught:
			show_bronze_dialogue(
				"ANCIENT VOLCARONA ALTAR",
				"[ASHEN EMBERS]",
				"The ancient Volcarona vanished into the embers... (Hint: Become the Kindle Isles Champion and return to Sparkcrag Sanctum—it will reawaken at Lv. 65!)"
			)
		else:
			show_bronze_dialogue(
				"ANCIENT VOLCARONA ALTAR",
				"[SANCTUM CLEARED]",
				"The ancient solar pedestal rests warm and still."
			)

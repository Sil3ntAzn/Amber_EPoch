class_name BasaltHavenFuseCrucible
extends LandmarkStageBase

## Act 1 — The Fuse Crucible (res://scenes/landmarks/BasaltHaven_FuseCrucible.tscn).
## Professor Buckland's paleo-tech Fusion Crucible lab:
##  - Triggers Preservation Society's early raid to steal the Ancient Spark Core
##  - Introduces the first Fusion Anomaly encounter (Kindlony + Velorix)
##  - Runs a 2-Stage Rival Rory Team-Up sequence (Stage 1: 2v2 vs Talon Grunts,
##    Stage 2: Stabilize/Battle the Fusion Anomaly) persisting cleanly in QuestManager!

signal raid_stage_changed(stage_index: int)
signal fusion_anomaly_awakened(battle_context: Dictionary)

var raid_stage: int = 0 # 0 = idle, 1 = Talon Raid / Vex Team-Up Stage 1, 2 = Fusion Anomaly Stage 2, 3 = cleared
var _spark_core_node: MeshInstance3D = null
var _helix_ring_a: MeshInstance3D = null
var _helix_ring_b: MeshInstance3D = null
var _anomaly_sprite: Sprite3D = null
var _vex_sprite: Sprite3D = null
var _ginkgo_sprite: Sprite3D = null
var _grunt_sprites: Array[Sprite3D] = []


func _ready() -> void:
	landmark_id = "basalt_haven_fuse_crucible"
	landmark_title = "THE FUSE CRUCIBLE"
	landmark_subtitle = "PROF. VON VALENCIUS'S PALEO-TECH LAB"
	super._ready()
	if QuestManager != null:
		raid_stage = int(QuestManager.get_poi_flag("fuse_crucible_raid_stage", 0))
		if raid_stage == 2 and GameState != null and bool(GameState.get_flag("fuse_crucible_stage2_cleared", false)) and not bool(QuestManager.get_poi_flag("fuse_crucible_cleared", false)):
			complete_crucible_raid()
			_show_core_secured()
		elif raid_stage == 0 and not QuestManager.is_quest_completed("msq_act1_fuse_crucible"):
			QuestManager.start_quest("msq_act1_fuse_crucible", false)
	_refresh_crucible_hint_bar()


func _show_core_secured() -> void:
	var clue := "The core is safe. Follow the road east out of Galvona City. That drill in the Storm-Glass Caverns is still running."
	if QuestManager != null and QuestManager.is_quest_completed("msq_act1_sparkcrag_caverns"):
		clue = "No tremor from the caverns. No whine from the core. I'd forgotten I could hear the clock in here."
	show_bronze_dialogue("PROF. VON VALENCIUS", "[CRUCIBLE STABILIZED]", clue)


func _refresh_crucible_hint_bar() -> void:
	for raider in _grunt_sprites:
		if is_instance_valid(raider):
			raider.visible = raid_stage <= 0
	var step_txt := "[E] REPEL SOCIETY RAID" if raid_stage <= 0 else ("[E] STABILIZE FUSION ANOMALY" if raid_stage == 1 else ("[E] SECURE SPARK CORE" if raid_stage == 2 else "[E] INSPECT SPARK CORE"))
	add_action_hint_bar("%s  ·  [T] EVIOLITE CHEST  ·  [ESC] EXIT" % step_txt)


func _get_default_camera_pose() -> Dictionary:
	return { "pos": Vector3(0.0, 6.2, 9.8), "rot": Vector3(-26.0, 0.0, 0.0), "fov": 35.0 }


func _get_default_env_colors() -> Dictionary:
	return {
		"bg": Color("#201B18"),
		"ambient": Color("#6E6458"),
		"ambient_energy": 0.94,
		"sun_color": Color("#FFE8C6"),
		"sun_energy": 1.32,
		"sun_rot": Vector3(-44.0, -24.0, 0.0),
		"fog_enabled": false,
		"fog_color": Color("#221E1A"),
		"fog_density": 0.0,
		"glow_intensity": 0.46,
	}


func _build_landmark_geometry() -> void:
	## Prof. Buckland's Warm Sunlit Paleo-Tech Fuse Crucible Lab — unified with Prof. Valencius's Lab!
	var oak_mat := make_px_mat("res://assets/interiors/house_soft_oak_floor.png", Color("#F2E6D2"), Vector3(6.5, 5.2, 1.0), 0.88)
	var deck_mat := make_px_mat("res://assets/interiors/lab_center_stone_tile.png", Color("#D8D4CC"), Vector3(4.5, 3.8, 1.0), 0.86)
	var wall_mat := HD2DEnvironment.make_interior_plaster_mat(Color(0.84, 0.78, 0.68))
	var wainscot := make_pixel_preset_mat("wood_plank_grain", Color("#8A5B36"), Vector3(2.4, 1.0, 1.0), false, Color(0, 0, 0, 0), 0.0, true)
	var walnut := make_pixel_preset_mat("wood_plank_grain", Color("#52341E"), Vector3(1.8, 1.4, 1.0), false, Color(0, 0, 0, 0), 0.0, true)
	var masonry := make_pixel_preset_mat("hearth_stone_masonry", Color("#74727A"), Vector3(2.0, 2.0, 1.0))
	var bronze_mat := make_pixel_preset_mat("bronze_riveted_band", Color("#D8AE68"), Vector3(1.6, 1.0, 1.0), true)
	var cyan_glow := make_px_mat("", Color("#52F2FF"), Vector3.ONE, 0.20, Color("#2AD8FF"), 1.85)
	cyan_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var amber_glow := make_px_mat("", Color("#FFD054"), Vector3.ONE, 0.20, Color("#F4A236"), 1.95)
	amber_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# 1. Warm Honey-Oak Lab Floor, Recessed Carved Stone Crucible Deck & Timber-Framed Sandstone Walls
	add_plane(stage_root, Vector2(18.4, 15.2), Vector3(0.0, 0.0, -1.0), oak_mat)
	add_box(stage_root, Vector3(10.8, 0.05, 8.8), Vector3(0.0, 0.025, -2.0), bronze_mat, Vector3.ZERO, false)
	add_box(stage_root, Vector3(10.4, 0.07, 8.4), Vector3(0.0, 0.035, -2.0), deck_mat, Vector3.ZERO, false)
	add_box(stage_root, Vector3(18.0, 4.8, 0.55), Vector3(0.0, 2.4, -7.2), wall_mat)
	add_box(stage_root, Vector3(0.55, 4.8, 15.0), Vector3(-9.0, 2.4, 0.0), wall_mat)
	add_box(stage_root, Vector3(0.55, 4.8, 15.0), Vector3(9.0, 2.4, 0.0), wall_mat)
	add_box(stage_root, Vector3(17.8, 1.10, 0.62), Vector3(0.0, 0.55, -7.14), wainscot)
	add_box(stage_root, Vector3(0.62, 1.10, 14.8), Vector3(-8.92, 0.55, 0.0), wainscot)
	add_box(stage_root, Vector3(0.62, 1.10, 14.8), Vector3(8.92, 0.55, 0.0), wainscot)
	add_box(stage_root, Vector3(18.0, 0.20, 0.68), Vector3(0.0, 4.72, -7.14), walnut)

	# Twin Sunlit Conservatory Lab Windows + Framed Paleo-Tech Charts + Bookshelves + Potted Ferns
	var win_tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/lab_sunset_window.png")
	var wmat := StandardMaterial3D.new()
	if win_tex != null:
		wmat.albedo_texture = win_tex
		wmat.emission_texture = win_tex
	wmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	wmat.emission_enabled = true
	wmat.emission = Color("#FFE2A6")
	wmat.emission_energy_multiplier = 0.56
	for wx: float in [-5.8, 5.8]:
		add_box(stage_root, Vector3(2.2, 1.72, 0.14), Vector3(wx, 2.85, -6.88), walnut)
		HD2DEnvironment.add_quad_screen(stage_root, Vector2(1.94, 1.50), Vector3(wx, 2.85, -6.78), wmat)
		stage_root.add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(wx, 2.45, -5.2), 1.55, 3.8, Vector3(22.0, -12.0 if wx < 0.0 else 12.0, 12.0), Color("#FFE4A8"), 0.12))
	add_box(stage_root, Vector3(2.12, 1.48, 0.10), Vector3(-2.4, 2.72, -6.92), walnut)
	HD2DEnvironment.add_quad_screen(stage_root, Vector2(1.90, 1.28), Vector3(-2.4, 2.72, -6.84), HD2DEnvironment.make_framed_poster_mat("res://assets/interiors/lab_paleo_chart.png"))
	add_box(stage_root, Vector3(2.12, 1.48, 0.10), Vector3(2.4, 2.72, -6.92), walnut)
	HD2DEnvironment.add_quad_screen(stage_root, Vector2(1.90, 1.28), Vector3(2.4, 2.72, -6.84), HD2DEnvironment.make_framed_poster_mat("res://assets/interiors/posters/poster_lab_fossils.png"))
	for sx_b: float in [-7.6, 7.6]:
		add_box(stage_root, Vector3(1.55, 2.15, 0.65), Vector3(sx_b, 1.075, -6.42), walnut)
		HD2DEnvironment.add_quad_screen(stage_root, Vector2(1.36, 1.92), Vector3(sx_b, 1.10, -6.08), HD2DEnvironment.make_framed_poster_mat("res://assets/interiors/house_1f/bookshelf_tall.png"))
	# Research desks & amber specimen cases along west/east flanks
	for sd: float in [-1.0, 1.0]:
		add_box(stage_root, Vector3(1.15, 0.86, 2.45), Vector3(sd * 7.6, 0.43, -1.6), walnut)
		add_box(stage_root, Vector3(1.22, 0.10, 2.55), Vector3(sd * 7.6, 0.88, -1.6), bronze_mat)
		var fc_tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/lab_amber_showcase_fossil.png")
		if fc_tex != null:
			add_pixel_prop_sprite(stage_root, fc_tex, Vector3(sd * 7.45, 0.94, -1.6), 0.96)
	var fern_tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/house_plant_triassic_fern.png")
	if fern_tex != null:
		add_pixel_prop_sprite(stage_root, fern_tex, Vector3(-7.4, 0.0, 3.8), 1.42)
		add_pixel_prop_sprite(stage_root, fern_tex, Vector3(7.4, 0.0, 3.8), 1.42)

	# 2. Central Ancient Spark Crucible Chamber (Stepped Masonry & Brass Pedestal + Twin Helix Rings + Core)
	add_cyl(stage_root, 2.45, 2.70, 0.34, 24, Vector3(0.0, 0.17, -2.4), masonry)
	add_cyl(stage_root, 1.65, 1.85, 0.42, 24, Vector3(0.0, 0.55, -2.4), bronze_mat)
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.48
	sm.height = 0.96
	core.mesh = sm
	core.position = Vector3(0.0, 1.95, -2.4)
	core.material_override = amber_glow
	stage_root.add_child(core)
	_spark_core_node = core
	_floating_nodes.append({ "node": core, "base_y": 1.95, "amp": 0.12, "speed": 3.0, "phase": 0.0 })

	_helix_ring_a = MeshInstance3D.new()
	var t1 := TorusMesh.new()
	t1.inner_radius = 1.05
	t1.outer_radius = 1.14
	t1.rings = 32
	_helix_ring_a.mesh = t1
	_helix_ring_a.position = Vector3(0.0, 1.95, -2.4)
	_helix_ring_a.rotation_degrees = Vector3(38.0, 0.0, 20.0)
	_helix_ring_a.material_override = cyan_glow
	stage_root.add_child(_helix_ring_a)

	_helix_ring_b = MeshInstance3D.new()
	_helix_ring_b.mesh = t1
	_helix_ring_b.position = Vector3(0.0, 1.95, -2.4)
	_helix_ring_b.rotation_degrees = Vector3(-38.0, 45.0, -20.0)
	_helix_ring_b.material_override = amber_glow
	stage_root.add_child(_helix_ring_b)

	add_omni(stage_root, Vector3(0.0, 2.3, -2.4), Color("#FFB844"), 2.2, 9.5)

	# 3. Twin Brass-Capped Glass Containment Coils & Warm Laboratory Lighting
	var glass_tube := StandardMaterial3D.new()
	glass_tube.albedo_color = Color(0.42, 0.94, 1.0, 0.36)
	glass_tube.emission_enabled = true
	glass_tube.emission = Color("#36E4FF")
	glass_tube.emission_energy_multiplier = 0.95
	glass_tube.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for sx: float in [-4.4, 4.4]:
		add_cyl(stage_root, 0.72, 0.80, 0.42, 16, Vector3(sx, 0.21, -4.4), walnut)
		add_cyl(stage_root, 0.76, 0.76, 0.10, 16, Vector3(sx, 0.45, -4.4), bronze_mat)
		add_cyl(stage_root, 0.54, 0.54, 2.75, 16, Vector3(sx, 1.85, -4.4), glass_tube, Vector3.ZERO, false)
		add_cyl(stage_root, 0.18, 0.18, 2.50, 10, Vector3(sx, 1.85, -4.4), cyan_glow, Vector3.ZERO, false)
		add_cyl(stage_root, 0.72, 0.72, 0.28, 16, Vector3(sx, 3.35, -4.4), bronze_mat)
		add_omni(stage_root, Vector3(sx, 2.0, -4.4), Color("#3CE8FF"), 1.35, 6.2)

	# Overworld Relic Chest: Eviolite (Amber Nucleus) vaulted in the east paleo-tech alcove!
	spawn_relic_chest("eviolite", "chest_fuse_crucible_eviolite", Vector3(4.2, 0.0, 1.8))

	# Actors: Player, Rival Rory, Prof. Buckland, Preservation Society Grunts, and First Fusion Anomaly!
	spawn_player_at(Vector3(-1.3, 0.0, 2.4), 3)
	_vex_sprite = spawn_character_3d("rival_vex", Vector3(1.3, 0.0, 2.4), 3, 1.50)
	_ginkgo_sprite = spawn_character_3d("prof_ginkgo", Vector3(-3.2, 0.0, -1.2), 0, 1.52)
	_grunt_sprites.append(spawn_character_3d("team_talon_grunt", Vector3(-2.1, 0.0, -0.4), 0, 1.48))
	_grunt_sprites.append(spawn_character_3d("team_talon_grunt", Vector3(2.1, 0.0, -0.4), 0, 1.48))
	_anomaly_sprite = spawn_creature_3d("velorix", Vector3(0.0, 0.75, -0.8), 1.95, false, false, 0.08)
	_anomaly_sprite.visible = false


func _on_landmark_process(delta: float) -> void:
	if is_instance_valid(_helix_ring_a):
		_helix_ring_a.rotation.y += delta * 1.4
	if is_instance_valid(_helix_ring_b):
		_helix_ring_b.rotation.y -= delta * 1.1


func trigger_talon_raid_stage_1(do_scene_change: bool = false) -> Dictionary:
	## Stage 1 of the Rival Rory Team-Up: 2v2 defense vs Preservation Society Raiders targeting the Ancient Spark Core!
	if not do_scene_change:
		raid_stage = maxi(raid_stage, 1)
		if QuestManager != null:
			QuestManager.set_poi_flag("fuse_crucible_raid_stage", 1)
			QuestManager.set_quest_progress("msq_act1_fuse_crucible", 1, 1, true)
	var rname: String = GameState.get_rival_name() if GameState != null else "Rory"
	var line := "They're after the professor's Spark Core. Take the one by the door. I'll keep the other off the generator."
	if QuestManager != null and QuestManager.is_quest_completed("msq_syndicate_hq_tower"):
		line = "You beat Briggs upstairs and his crew sneaks into our lab through a window. You take the door. I'll take the window."
	show_bronze_dialogue("RIVAL %s" % rname.to_upper(), "[TEAM-UP STAGE 1 / 2]", line)
	var bctx := {
		"mode": "trainer",
		"is_doubles": true,
		"trainer_id": "talon_crucible_raid_stage1",
		"trainer_name": "Preservation Society Raiders (with Rival %s)" % rname,
		"partner_name": "Rival %s" % rname,
		"arena_theme": "storm_glass_deck",
		"battle_bgm": "battle_syndicate_grunt",
		"party_roster": [
			GameState.create_creature("velorix", 14),
			GameState.create_creature("trilobug", 14),
		],
		"landmark_id": landmark_id,
		"raid_stage": 1,
		"poi_flag_max_on_victory": { "fuse_crucible_raid_stage": 1 },
		"quest_progress_on_victory": { "quest_id": "msq_act1_fuse_crucible", "step": 1, "target": 1 },
	}
	if not do_scene_change:
		raid_stage_changed.emit(1)
	_refresh_crucible_hint_bar()
	return launch_landmark_battle(bctx, do_scene_change)


func trigger_fusion_anomaly_stage_2(do_scene_change: bool = false) -> Dictionary:
	## Stage 2 of the Rival Rory Team-Up: Society siphon ruptures -> First Fusion Anomaly unleashed!
	if is_instance_valid(_anomaly_sprite):
		_anomaly_sprite.visible = true
	if not do_scene_change:
		raid_stage = maxi(raid_stage, 2)
		if QuestManager != null:
			QuestManager.set_poi_flag("fuse_crucible_raid_stage", 2)
			QuestManager.set_quest_progress("msq_act1_fuse_crucible", 2, 2, true)
	var rname2: String = GameState.get_rival_name() if GameState != null else "Rory"
	show_bronze_dialogue(
		"PROF. VON VALENCIUS",
		"[FIRST FUSION ANOMALY]",
		"The Crucible's resonance overloaded! That's a wild Kindlony–Velorix Fusion Anomaly—stabilize it with %s!" % rname2
	)
	var fused_mon := GameState.create_creature("kindlony", 16)
	fused_mon["is_fused"] = true
	fused_mon["head_species_id"] = "kindlony"
	fused_mon["body_species_id"] = "velorix"
	fused_mon["display_name"] = "Kindlorix (Fusion Anomaly)"
	fused_mon["types"] = ["Fire", "Dark"]
	var bctx := {
		"mode": "wild",
		"is_legendary": false,
		"is_anomaly_boss": true,
		"can_catch": true,
		"arena_theme": "storm_glass_deck",
		"battle_bgm": "battle_syndicate",
		"enemy_creature": fused_mon,
		"landmark_id": landmark_id,
		"raid_stage": 2,
		"flag_on_victory": "fuse_crucible_stage2_cleared",
		"poi_flag_max_on_victory": { "fuse_crucible_raid_stage": 2 },
		"quest_progress_on_victory": { "quest_id": "msq_act1_fuse_crucible", "step": 2, "target": 2 },
	}
	if not do_scene_change:
		raid_stage_changed.emit(2)
	fusion_anomaly_awakened.emit(bctx.duplicate(true))
	_refresh_crucible_hint_bar()
	return launch_landmark_battle(bctx, do_scene_change)


func complete_crucible_raid() -> Dictionary:
	raid_stage = 3
	if QuestManager != null:
		QuestManager.set_poi_flag("fuse_crucible_raid_stage", 3)
		QuestManager.set_poi_flag("fuse_crucible_cleared", true)
		var res := QuestManager.complete_quest("msq_act1_fuse_crucible", true)
		QuestManager.start_quest("msq_act1_sparkcrag_caverns", false)
		raid_stage_changed.emit(3)
		_refresh_crucible_hint_bar()
		return res
	_refresh_crucible_hint_bar()
	return { "ok": true }


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_dialogue_layer):
		super._unhandled_input(event)
		return
	if input_locked or is_instance_valid(_modal_layer):
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return_to_overworld_zone("res://scenes/overworld/basalt_haven.tscn")
		return
	var live_sc := perform_scene_change or is_live_standalone_scene()
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_T:
		get_viewport().set_input_as_handled()
		if is_instance_valid(relic_chest) and not relic_chest.is_collected:
			relic_chest.collect(true)
		else:
			show_bronze_dialogue("THE FUSE CRUCIBLE", "[VAULT CLEARED]", "You already claimed the Eviolite (Amber Nucleus) Relic Chest from this alcove.")
		return
	var is_interact := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact")) or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_E)
	if is_interact:
		get_viewport().set_input_as_handled()
		if raid_stage <= 0:
			trigger_talon_raid_stage_1(live_sc)
		elif raid_stage == 1:
			trigger_fusion_anomaly_stage_2(live_sc)
		elif raid_stage == 2:
			complete_crucible_raid()
			_show_core_secured()
		else:
			show_bronze_dialogue("ANCIENT SPARK CORE", "[RESONANCE NOMINAL]", "Twin paleo-tech rings orbit the Ancient Spark Core in warm, steady harmony.")
		return
	super._unhandled_input(event)

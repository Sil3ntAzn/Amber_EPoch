class_name BasaltHavenFuseCrucible
extends LandmarkStageBase

## Act 1 — The Fuse Crucible (res://scenes/landmarks/BasaltHaven_FuseCrucible.tscn).
## Professor Ginkgo's paleo-tech Fusion Crucible lab:
##  - Triggers Team Talon's early raid to steal the Ancient Spark Core
##  - Introduces the first Fusion Anomaly encounter (Kindlony + Velorix)
##  - Runs a 2-Stage Rival Vex Team-Up sequence (Stage 1: 2v2 vs Talon Grunts,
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
	landmark_subtitle = "ACT 1 · PROF. GINKGO'S PALEO-TECH LAB"
	super._ready()
	if QuestManager != null:
		raid_stage = int(QuestManager.get_poi_flag("fuse_crucible_raid_stage", 0))
		if raid_stage == 0 and not QuestManager.is_quest_completed("msq_act1_fuse_crucible"):
			QuestManager.start_quest("msq_act1_fuse_crucible", false)


func _get_default_camera_pose() -> Dictionary:
	return { "pos": Vector3(0.0, 6.2, 9.8), "rot": Vector3(-26.0, 0.0, 0.0), "fov": 35.0 }


func _get_default_env_colors() -> Dictionary:
	return {
		"bg": Color("#101420"),
		"ambient": Color("#46546E"),
		"ambient_energy": 0.92,
		"sun_color": Color("#FFE8C6"),
		"sun_energy": 1.25,
		"sun_rot": Vector3(-48.0, -24.0, 0.0),
		"fog_enabled": true,
		"fog_color": Color("#141928"),
		"fog_density": 0.010,
		"glow_intensity": 0.62,
	}


func _build_landmark_geometry() -> void:
	var deck_mat := make_px_mat("res://assets/tiles/bw2/lab_obsidian_deck.png", Color("#6A748A"), Vector3(10.0, 10.0, 1.0), 0.42)
	var wall_mat := make_px_mat("res://assets/tiles/bw2/temple_wall_bw2.png", Color("#3A4052"), Vector3(6.0, 2.0, 1.0), 0.78)
	var bronze_mat := make_px_mat("", Color("#9A6D3F"), Vector3.ONE, 0.40, Color(0, 0, 0, 0), 0.0, 0.58)
	var cyan_glow := make_px_mat("", Color("#52F2FF"), Vector3.ONE, 0.20, Color("#2AD8FF"), 2.1)
	cyan_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var amber_glow := make_px_mat("", Color("#FFD054"), Vector3.ONE, 0.20, Color("#F4A236"), 2.2)
	amber_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# Lab Floor & Curved Basalt Walls
	add_plane(stage_root, Vector2(20.0, 16.0), Vector3(0.0, 0.0, -1.0), deck_mat)
	add_box(stage_root, Vector3(18.0, 4.8, 0.6), Vector3(0.0, 2.4, -7.2), wall_mat)
	add_box(stage_root, Vector3(0.6, 4.8, 15.0), Vector3(-9.0, 2.4, 0.0), wall_mat)
	add_box(stage_root, Vector3(0.6, 4.8, 15.0), Vector3(9.0, 2.4, 0.0), wall_mat)

	# Central Ancient Spark Crucible Chamber (Stepped Bronze Pedestal + Twin Helix Rings + Core)
	add_cyl(stage_root, 2.45, 2.70, 0.34, 24, Vector3(0.0, 0.17, -2.4), wall_mat)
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

	add_omni(stage_root, Vector3(0.0, 2.3, -2.4), Color("#FFB844"), 2.4, 9.5)

	# Twin Glass Containment Coils & Instrument Consoles
	for sx: float in [-4.4, 4.4]:
		add_cyl(stage_root, 0.72, 0.80, 0.42, 16, Vector3(sx, 0.21, -4.4), bronze_mat)
		add_cyl(stage_root, 0.56, 0.56, 2.85, 16, Vector3(sx, 1.85, -4.4), cyan_glow, Vector3.ZERO, false)
		add_cyl(stage_root, 0.72, 0.72, 0.28, 16, Vector3(sx, 3.35, -4.4), bronze_mat)
		add_omni(stage_root, Vector3(sx, 2.0, -4.4), Color("#3CE8FF"), 1.6, 6.5)

	# Overworld Relic Chest: Eviolite (Amber Nucleus) vaulted in the east paleo-tech alcove!
	spawn_relic_chest("eviolite", "chest_fuse_crucible_eviolite", Vector3(4.2, 0.0, 1.8))

	# Actors: Player, Rival Vex, Prof. Ginkgo, Team Talon Grunts, and First Fusion Anomaly!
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


func trigger_talon_raid_stage_1() -> Dictionary:
	## Stage 1 of the Rival Vex Team-Up: 2v2 defense vs Team Talon Grunts raiding the Ancient Spark Core!
	raid_stage = 1
	if QuestManager != null:
		QuestManager.set_poi_flag("fuse_crucible_raid_stage", 1)
		QuestManager.set_quest_progress("msq_act1_fuse_crucible", 1, 1, true)
	show_bronze_dialogue(
		"RIVAL VEX",
		"[TEAM-UP STAGE 1 / 2]",
		"Team Talon's after Prof. Ginkgo's Ancient Spark Core! Back me up—let's drop these grunts together!"
	)
	var bctx := {
		"mode": "trainer",
		"is_doubles": true,
		"trainer_id": "talon_crucible_raid_stage1",
		"trainer_name": "Team Talon Raiders (with Rival Vex)",
		"partner_name": "Rival Vex",
		"arena_theme": "storm_glass_deck",
		"battle_bgm": "battle_syndicate_grunt",
		"party_roster": [
			GameState.create_creature("velorix", 14),
			GameState.create_creature("trilobug", 14),
		],
		"landmark_id": landmark_id,
		"raid_stage": 1,
	}
	raid_stage_changed.emit(1)
	return launch_landmark_battle(bctx, false)


func trigger_fusion_anomaly_stage_2() -> Dictionary:
	## Stage 2 of the Rival Vex Team-Up: Talon's siphon ruptures -> First Fusion Anomaly unleashed!
	raid_stage = 2
	if is_instance_valid(_anomaly_sprite):
		_anomaly_sprite.visible = true
	if QuestManager != null:
		QuestManager.set_poi_flag("fuse_crucible_raid_stage", 2)
		QuestManager.set_quest_progress("msq_act1_fuse_crucible", 2, 2, true)
	show_bronze_dialogue(
		"PROF. GINKGO",
		"[FIRST FUSION ANOMALY]",
		"The Crucible's resonance overloaded! That's a wild Kindlony–Velorix Fusion Anomaly—stabilize it with Vex!"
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
	}
	raid_stage_changed.emit(2)
	fusion_anomaly_awakened.emit(bctx.duplicate(true))
	return launch_landmark_battle(bctx, false)


func complete_crucible_raid() -> Dictionary:
	raid_stage = 3
	if QuestManager != null:
		QuestManager.set_poi_flag("fuse_crucible_raid_stage", 3)
		QuestManager.set_poi_flag("fuse_crucible_cleared", true)
		var res := QuestManager.complete_quest("msq_act1_fuse_crucible", true)
		QuestManager.start_quest("msq_act1_sparkcrag_caverns", false)
		raid_stage_changed.emit(3)
		return res
	return { "ok": true }

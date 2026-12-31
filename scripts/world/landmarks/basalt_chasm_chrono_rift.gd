class_name BasaltChasmChronoRift
extends Node2D

## Operation Synapse — Act III & IV 3-Chamber Post-Game Sanctuary:
## Basalt Chasm Chrono-Rift (res://scenes/landmarks/BasaltChasmChronoRift.tscn).
## Full 3D HD-2D Sanctuary Stage matching Sky Pillar Summit, Hall of Origin, and Distortion Spire Sanctum:
##   - Handcrafted panoramic volcanic-chasm Chrono-Rift sky breach backdrop (bg_basalt_chasm_rift.png)
##   - Sculpted 64-segment circular Rift Heart Amphitheater dais (altar_basalt_chasm_rift.png)
##   - Towering carved volcanic bio-chitin monolith pillars (prop_synapse_spire_monolith.png)
##   - 3 Synapse Spire alcoves guarded by handcrafted 128x128 Gen 5 Exocrine, Maleceptor & Toxicrene
##   - Elevated Rift Heart throne housing Climax Boss #093 Swarmlord (Lv. 85)
##   - Gated by Key Item: Synapse Dampener (synthesized after registering >= 10 Swarm bio-forms)

signal rift_ready
signal entrance_blocked_no_dampener
signal spire_severed(spire_id: String, severed_count: int)
signal swarmlord_encounter_triggered(payload: Dictionary)

const EXIT_SCENE_PATH: String = "res://scenes/overworld/basalt_haven.tscn"
const EXIT_SPAWN_ID: String = "FromPlayerHouse"

const BG_RIFT_PATH: String = "res://assets/tiles/legendary_domains/bg_basalt_chasm_rift.png"
const ALTAR_RIFT_PATH: String = "res://assets/tiles/legendary_domains/altar_basalt_chasm_rift.png"
const MONOLITH_PROP_PATH: String = "res://assets/tiles/legendary_domains/prop_synapse_spire_monolith.png"
const VOLUMETRIC_BEAM_PATH: String = "res://assets/tiles/legendary_domains/vfx_volumetric_beam.png"
const FLOOR_RUIN_PATH: String = "res://assets/tiles/legendary_shrines/floor_ancient_ruin.png"
const STEP_RISER_PATH: String = "res://assets/tiles/legendary_shrines/altar_step_riser.png"

const SPIRE_SPECS: Array[Dictionary] = [
	{
		"spire_id": "synapse_spire_alpha",
		"label": "SYNAPSE SPIRE ALPHA",
		"pos": Vector2(114, 130),
		"pos_3d": Vector3(-3.05, 0.24, -0.35),
		"monolith_offset_3d": Vector3(-0.78, 0.0, -0.70),
		"flip_guardian": true,
		"accent": Color("#FF9438"),




	},
	{
		"spire_id": "synapse_spire_beta",
		"label": "SYNAPSE SPIRE BETA",
		"pos": Vector2(192, 160),
		"pos_3d": Vector3(0.0, 0.24, 1.38),
		"monolith_offset_3d": Vector3(0.0, 0.0, -0.78),
		"flip_guardian": false,
		"accent": Color("#5EE6FF"),




	},
	{
		"spire_id": "synapse_spire_gamma",
		"label": "SYNAPSE SPIRE GAMMA",
		"pos": Vector2(270, 130),
		"pos_3d": Vector3(3.05, 0.24, -0.35),
		"monolith_offset_3d": Vector3(0.78, 0.0, -0.70),
		"flip_guardian": false,
		"accent": Color("#70E858"),




	},
]

const ROAMING_POOL: Array[Dictionary] = [
	{ "species_id": "tervigon", "level": 75 },
	{ "species_id": "toxicrene", "level": 79 },
	{ "species_id": "tyrant_guard", "level": 74 },
	{ "species_id": "exocrine", "level": 76 },
	{ "species_id": "haruspex", "level": 75 },
	{ "species_id": "maleceptor", "level": 78 },
	{ "species_id": "psychophage", "level": 77 },
	{ "species_id": "screamer_killer", "level": 81 },
]

var player: OverworldPlayer = null
var ysort_entities: Node2D = null
var dialogue_box: HD2DDialogueBox = null
var pause_menu: OverworldPauseMenu = null
var swarmlord_node: Node2D = null
var hd2d_stage: Node3D = null

var _spire_nodes: Dictionary = {}
var _spire_visuals_3d: Dictionary = {}
var _camera_3d: Camera3D = null
var _world_env: WorldEnvironment = null
var _swarmlord_sprite_3d: Sprite3D = null
var _swarmlord_shadow_3d: MeshInstance3D = null
var _swarmlord_seal_ring_3d: MeshInstance3D = null
var _swarmlord_light_3d: OmniLight3D = null
var _rift_beam_3d: Sprite3D = null
var _player_sprite_3d: Sprite3D = null
var _player_shadow_3d: MeshInstance3D = null
var _follower_sprite_3d: Sprite3D = null
var _e_keycap_3d: Node3D = null
var _anim_t: float = 0.0
var _approach_blend: float = 0.0
var _pixel_mote_tex: ImageTexture = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("overworld_zones"):
		add_to_group("overworld_zones")
	if not is_in_group("building_interiors"):
		add_to_group("building_interiors")
	_build_chambers_and_entities()
	_setup_player_and_camera()
	_build_hd2d_stage_3d()
	_setup_hud()
	_mount_pause_menu()
	_refresh_spire_and_boss_states()
	if GameState != null:
		GameState.current_habitat_id = "obsidian_badlands"
	if AudioManager != null:
		AudioManager.enter_scenario("CHRONO_RIFT", AudioManager.DEFAULT_BGM_FADE_SEC, true)
	var report := str(GameState.get_flag("synapse_field_report", ""))
	if not report.is_empty():
		GameState.set_flag("synapse_field_report", "", false)
		_show_rift_dialogue("RORY  /  FIELD RADIO", PackedStringArray([report]))
	rift_ready.emit()


func _mount_pause_menu() -> void:
	pause_menu = get_node_or_null("OverworldPauseMenu") as OverworldPauseMenu
	if pause_menu == null:
		pause_menu = OverworldPauseMenu.new()
		pause_menu.name = "OverworldPauseMenu"
		add_child(pause_menu)


func is_blocking_pause_menu() -> bool:
	if is_instance_valid(dialogue_box) and dialogue_box.visible:
		return true
	if is_instance_valid(player) and player.is_input_locked() and not player.is_sitting:
		return true
	return false


func _process(delta: float) -> void:
	_anim_t += delta
	_sync_3d_actors_and_vfx(delta)


func try_enter_inner_chambers() -> bool:
	## Enforces the Synapse Dampener key-item gate cleanly.
	if OperationSynapseManager.can_enter_chrono_rift():
		return true
	entrance_blocked_no_dampener.emit()
	_show_rift_dialogue("PSYCHIC STATIC BARRIER", PackedStringArray([
		"A crushing alien telepathic wave repels your steps! The Shadow in the Amber is far too dense without protection.",
		"Register at least 10 Swarm bio-forms in your Paleodex and visit Prof. von Valencius in Basalt Haven to synthesize the SYNAPSE DAMPENER.",
	]))
	return false


func interact_spire(spire_id: String, launch_battle: bool = false) -> Dictionary:
	if not try_enter_inner_chambers():
		return { "ok": false, "reason": "missing_synapse_dampener" }
	var clean := spire_id.strip_edges().to_lower()
	var spec := _find_spire_spec(clean)
	if spec.is_empty():
		return { "ok": false, "reason": "unknown_spire" }
	var guardian := OperationSynapseManager.next_guardian(clean)
	if guardian.is_empty():
		return { "ok": false, "reason": "already_severed" }
	var payload := OperationSynapseManager.build_boss_encounter_payload(
		str(guardian.species_id), int(guardian.level), 1, "", scene_file_path
	)
	payload["synapse_spire_id"] = clean
	if launch_battle:
		GameState.launch_battle(payload, player)
	return { "ok": true, "payload": payload }


func trigger_swarmlord_boss(launch_battle: bool = false) -> Dictionary:
	if OperationSynapseManager.is_swarmlord_resolved():
		return { "ok": false, "reason": "already_resolved" }
	if not OperationSynapseManager.is_rift_heart_unlocked():
		_show_rift_dialogue("RIFT HEART SEALED", PackedStringArray([
			"The crystalline Rift Heart remains locked behind active Hive nodes. Sever all 3 Synapse Spires first (%d/3 severed)." % OperationSynapseManager.get_severed_spires().size(),
		]))
		return { "ok": false, "reason": "spires_remaining" }
	var payload := OperationSynapseManager.build_boss_encounter_payload(
		"swarmlord", 85, 2, "rift_heart_swarmlord", "res://scenes/landmarks/BasaltChasmChronoRift.tscn"
	)
	swarmlord_encounter_triggered.emit(payload)
	if launch_battle and GameState != null and is_inside_tree():
		GameState.launch_battle(payload, player, "res://scenes/arena_battle.tscn")
	return { "ok": true, "payload": payload }


func roll_roaming_crusher_encounter() -> Dictionary:
	var pick: Dictionary = ROAMING_POOL[randi() % ROAMING_POOL.size()]
	return OperationSynapseManager.build_boss_encounter_payload(str(pick["species_id"]), int(pick["level"]), 1, "", "res://scenes/landmarks/BasaltChasmChronoRift.tscn")


func trigger_rift_crusher_patrol(launch_battle: bool = true) -> Dictionary:
	if not try_enter_inner_chambers():
		return { "ok": false, "reason": "missing_synapse_dampener" }
	var payload := roll_roaming_crusher_encounter()
	if launch_battle and GameState != null and is_inside_tree():
		GameState.launch_battle(payload, player, "res://scenes/arena_battle.tscn")
	return { "ok": true, "payload": payload }


func _find_spire_spec(spire_id: String) -> Dictionary:
	for s in SPIRE_SPECS:
		if str(s["spire_id"]) == spire_id:
			return s
	return {}


func _build_chambers_and_entities() -> void:
	# 2D logic & collision layer (mirrored in crisp 3D HD-2D by hd2d_stage)
	ysort_entities = Node2D.new()
	ysort_entities.name = "YSortEntities"
	ysort_entities.y_sort_enabled = true
	ysort_entities.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ysort_entities.visible = false
	add_child(ysort_entities)

	for spec in SPIRE_SPECS:
		var sid := str(spec["spire_id"])
		var sp_node := _RiftInteractable.new()
		sp_node.name = sid
		sp_node.position = (spec["pos"] as Vector2).round()
		sp_node.on_interact_cb = func() -> void: interact_spire(sid, true)

		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(26, 20)
		col.shape = sh
		sp_node.add_child(col)
		ysort_entities.add_child(sp_node)
		_spire_nodes[sid] = sp_node

	# Rift Heart Climax Boss: #093 Swarmlord (Lv. 85)
	var boss := _RiftInteractable.new()
	boss.name = "SwarmlordRiftBoss"
	boss.position = Vector2(192, 82)
	boss.on_interact_cb = func() -> void: trigger_swarmlord_boss(true)

	var bcol := CollisionShape2D.new()
	var bsh := RectangleShape2D.new()
	bsh.size = Vector2(32, 22)
	bcol.shape = bsh
	boss.add_child(bcol)
	ysort_entities.add_child(boss)
	swarmlord_node = boss

	# Bio-Trench Crusher Patrol Trigger (lets players hunt & catch Exocrine, Haruspex, Maleceptor, Screamer-Killer & farm Rift Biomass!)
	var patrol := _RiftInteractable.new()
	patrol.name = "BioTrenchCrusherPatrol"
	patrol.position = Vector2(238, 102)
	patrol.on_interact_cb = func() -> void: trigger_rift_crusher_patrol(true)
	var pcol := CollisionShape2D.new()
	var psh := RectangleShape2D.new()
	psh.size = Vector2(24, 18)
	pcol.shape = psh
	patrol.add_child(pcol)
	ysort_entities.add_child(patrol)

	# Keep the physical player inside the visible dais. The southern warp
	# remains inside the boundary so walking off the steps returns home.
	var rim := StaticBody2D.new()
	rim.name = "RiftRim"
	add_child(rim)
	for rect in [Rect2(80, 60, 224, 10), Rect2(80, 70, 12, 156), Rect2(292, 70, 12, 156), Rect2(80, 222, 224, 10)]:
		var edge := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		edge.shape = shape
		edge.position = rect.get_center()
		rim.add_child(edge)

	# At the south edge the round dais narrows to a stone causeway.
	for side in [-1, 1]:
		var rail := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(64, 26)
		rail.position = Vector2(192 + side * 80, 212)
		rail.shape = shape
		rim.add_child(rail)

	# Exit portal back to Basalt Haven
	var exit_warp := OverworldWarp.new()
	exit_warp.name = "RiftExitToBasaltHaven"
	exit_warp.position = Vector2(192, 212)
	exit_warp.target_scene_path = EXIT_SCENE_PATH
	exit_warp.target_spawn_id = EXIT_SPAWN_ID
	exit_warp.target_habitat_id = "basalt_haven"
	var ecol := CollisionShape2D.new()
	var esh := RectangleShape2D.new()
	esh.size = Vector2(48, 18)
	ecol.shape = esh
	exit_warp.add_child(ecol)
	add_child(exit_warp)


func _setup_player_and_camera() -> void:
	var spawns := Node2D.new()
	spawns.name = "SpawnMarkers"
	add_child(spawns)
	var entry := Marker2D.new()
	entry.name = "EntrySpawn"
	entry.position = Vector2(158, 186)
	spawns.add_child(entry)

	player = OverworldPlayer.new()
	player.name = "OverworldPlayer"
	player.position = entry.position
	var bookmark := GameState.consume_overworld_return_state(scene_file_path)
	player.position = bookmark.get("position", entry.position)
	player.facing_dir = bookmark.get("facing_dir", Vector2.UP)
	player.use_3d_interact_prompt = true
	player.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(12, 10)
	col.shape = sh
	player.add_child(col)
	ysort_entities.add_child(player)


# ==============================================================================
# TRUE 3D HD-2D SANCTUARY STAGE (Matches Distortion Spire / Sky Pillar / Hall of Origin)
# ==============================================================================

func _build_hd2d_stage_3d() -> void:
	hd2d_stage = Node3D.new()
	hd2d_stage.name = "BasaltChasmHD2DStage"
	add_child(hd2d_stage)

	# 1. WorldEnvironment (ACES tonemap, soft bloom, deep chasm indigo-violet fog)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#080412")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8D6BB8")
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.06
	env.glow_enabled = true
	env.glow_intensity = 0.50
	env.glow_strength = 0.72
	env.glow_bloom = 0.22
	env.glow_hdr_threshold = 0.90
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color("#1F1136")
	env.fog_light_energy = 0.90
	env.fog_density = 0.011
	env.fog_aerial_perspective = 0.18

	_world_env = WorldEnvironment.new()
	_world_env.name = "BasaltChasmWorldEnv"
	_world_env.environment = env
	hd2d_stage.add_child(_world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "RiftKeyLight"
	sun.light_color = Color("#DFC4FF")
	sun.light_energy = 0.85
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-46.0, 22.0, 0.0)
	hd2d_stage.add_child(sun)

	_camera_3d = Camera3D.new()
	_camera_3d.name = "BasaltChasmHD2DCamera"
	_camera_3d.fov = 32.0
	_camera_3d.position = Vector3(0.0, 6.2, 11.4)
	_camera_3d.rotation_degrees = Vector3(-23.5, 0.0, 0.0)
	_camera_3d.current = true
	hd2d_stage.add_child(_camera_3d)
	if PixelArtEnforcer != null:
		PixelArtEnforcer.attach_gen5_pixel_outline_pass(hd2d_stage, Vector2(384.0, 240.0), 0.34, 0.08, -1)

	# 2. Full-bleed Panoramic 16-bit HD-2D Chasm & Swirling Sky Vortex Backdrop
	var bg_tex := _load_tex(BG_RIFT_PATH)
	if bg_tex != null:
		var bg_quad := MeshInstance3D.new()
		bg_quad.name = "BasaltChasmHD2DBackdrop"
		var qm := QuadMesh.new()
		qm.size = Vector2(34.0, 19.125)
		bg_quad.mesh = qm
		bg_quad.position = Vector3(0.0, -5.8, -14.2)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_texture = bg_tex
		bmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.disable_fog = true
		bg_quad.material_override = bmat
		bg_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hd2d_stage.add_child(bg_quad)

	# 3. Sculpted Stepped Ancient Obsidian Causeway & Multi-Tiered Circular Amphitheater Dais (ZERO BoxMesh!)
	var floor_mat := _make_pixel_mat(FLOOR_RUIN_PATH, Color("#B4A8C8"), Vector3(2.4, 2.4, 1.0), 0.90)
	var riser_mat := _make_pixel_mat(STEP_RISER_PATH, Color("#9E92B2"), Vector3(8.0, 1.0, 1.0), 0.88)
	var bronze_mat := _make_pixel_mat("", Color("#986A3B"), Vector3.ONE, 0.45)
	bronze_mat.metallic = 0.54
	var amber_glow_mat := _make_pixel_mat("", Color("#E89A32"), Vector3.ONE, 0.35, Color("#E0841F"), 0.85)
	var violet_glow_mat := _make_pixel_mat("", Color("#A854F0"), Vector3.ONE, 0.35, Color("#9840E8"), 0.95)
	violet_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	violet_glow_mat.albedo_color = Color(0.70, 0.36, 0.96, 0.72)

	# Stepped stone causeway deck stopping cleanly at the circular dais edge (z = 3.8..7.2)
	var causeway := MeshInstance3D.new()
	causeway.name = "ObsidianCausewayDeck"
	var cpm := PlaneMesh.new()
	cpm.size = Vector2(3.8, 3.6)
	causeway.mesh = cpm
	causeway.position = Vector3(0.0, 0.14, 5.45)
	causeway.material_override = floor_mat
	causeway.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hd2d_stage.add_child(causeway)

	for sx: float in [-1.92, 1.92]:
		var rail := MeshInstance3D.new()
		var rcm := CylinderMesh.new()
		rcm.top_radius = 0.08
		rcm.bottom_radius = 0.10
		rcm.height = 3.1
		rcm.radial_segments = 12
		rail.mesh = rcm
		rail.position = Vector3(sx, 0.18, 5.55)
		rail.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		rail.material_override = bronze_mat
		hd2d_stage.add_child(rail)

		var seam := MeshInstance3D.new()
		var scm := CylinderMesh.new()
		scm.top_radius = 0.03
		scm.bottom_radius = 0.03
		scm.height = 2.9
		scm.radial_segments = 8
		seam.mesh = scm
		seam.position = Vector3(sx * 0.90, 0.165, 5.55)
		seam.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		seam.material_override = amber_glow_mat
		hd2d_stage.add_child(seam)

	# Circular Rift Heart Amphitheater Foundation (64-segment smooth carved stone cylinder)
	var dais_center := Vector3(0.0, 0.0, -0.75)
	_add_cyl(hd2d_stage, 4.88, 5.22, 0.56, 64, dais_center + Vector3(0.0, -0.06, 0.0), riser_mat, false)

	var outer_bronze_rim := MeshInstance3D.new()
	outer_bronze_rim.name = "DaisOuterBronzeRim"
	var ob_tm := TorusMesh.new()
	ob_tm.inner_radius = 4.76
	ob_tm.outer_radius = 4.96
	ob_tm.rings = 64
	ob_tm.ring_segments = 14
	outer_bronze_rim.mesh = ob_tm
	outer_bronze_rim.position = dais_center + Vector3(0.0, 0.22, 0.0)
	outer_bronze_rim.material_override = bronze_mat
	hd2d_stage.add_child(outer_bronze_rim)

	# Bespoke handcrafted 256x256 Rift Heart Ritual Altar Disc (altar_basalt_chasm_rift.png)
	var altar_tex := _load_tex(ALTAR_RIFT_PATH)
	if altar_tex != null:
		var altar_disc := MeshInstance3D.new()
		altar_disc.name = "BasaltChasmCircularAltarDisc"
		var apm := PlaneMesh.new()
		apm.size = Vector2(9.6, 9.6)
		altar_disc.mesh = apm
		altar_disc.position = dais_center + Vector3(0.0, 0.242, 0.0)
		var amat := StandardMaterial3D.new()
		amat.albedo_texture = altar_tex
		amat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		amat.disable_fog = true
		altar_disc.material_override = amat
		altar_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hd2d_stage.add_child(altar_disc)

	# Northern Rift Heart Position for #093 Swarmlord (standing cleanly atop the carved altar runes!)
	var throne_pos := Vector3(0.0, 0.245, -2.95)

	# Delicate Rotating Violet Containment Seal Ring around Swarmlord (vanishes once all 3 Spires are severed!)
	_swarmlord_seal_ring_3d = MeshInstance3D.new()
	_swarmlord_seal_ring_3d.name = "RiftHeartSealRing"
	var sr_tm := TorusMesh.new()
	sr_tm.inner_radius = 1.24
	sr_tm.outer_radius = 1.31
	sr_tm.rings = 48
	sr_tm.ring_segments = 10
	_swarmlord_seal_ring_3d.mesh = sr_tm
	_swarmlord_seal_ring_3d.position = throne_pos + Vector3(0.0, 0.04, 0.0)
	_swarmlord_seal_ring_3d.material_override = violet_glow_mat
	hd2d_stage.add_child(_swarmlord_seal_ring_3d)

	# 4. Towering Flanking Volcanic Bio-Chitin Monolith Pillars (HD-2D Parallax Framing)
	var mono_tex := _load_tex(MONOLITH_PROP_PATH)
	if mono_tex != null:
		var frame_specs := [
			{ "pos": Vector3(-4.65, 2.50, 1.05), "h": 5.3, "flip": false },
			{ "pos": Vector3(4.65, 2.50, 1.05), "h": 5.3, "flip": true },
			{ "pos": Vector3(-5.15, 2.30, -3.90), "h": 4.5, "flip": true },
			{ "pos": Vector3(5.15, 2.30, -3.90), "h": 4.5, "flip": false },
		]
		for fspec in frame_specs:
			var msp := Sprite3D.new()
			msp.name = "ChasmFlankMonolith"
			msp.set_meta("no_contact_shadow", true)
			msp.texture = mono_tex
			msp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			msp.shaded = false
			msp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			msp.flip_h = bool(fspec["flip"])
			msp.pixel_size = float(fspec["h"]) / maxf(1.0, float(mono_tex.get_height()))
			msp.position = fspec["pos"] as Vector3
			msp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			hd2d_stage.add_child(msp)

	# 5. Volumetric Rift Sky-Beam descending from the swirling vortex onto Swarmlord's altar
	var beam_tex := _load_tex(VOLUMETRIC_BEAM_PATH)
	if beam_tex != null:
		_rift_beam_3d = Sprite3D.new()
		_rift_beam_3d.name = "ChronoRiftVolumetricBeam"
		_rift_beam_3d.set_meta("no_contact_shadow", true)
		_rift_beam_3d.texture = beam_tex
		_rift_beam_3d.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_rift_beam_3d.shaded = false
		_rift_beam_3d.modulate = Color(0.84, 0.56, 1.0, 0.34)
		_rift_beam_3d.pixel_size = 7.4 / maxf(1.0, float(beam_tex.get_height()))
		_rift_beam_3d.position = Vector3(0.0, 3.65, -3.45)
		var b_mat := StandardMaterial3D.new()
		b_mat.albedo_texture = beam_tex
		b_mat.albedo_color = Color(0.84, 0.56, 1.0, 0.34)
		b_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		b_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		b_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		b_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		b_mat.disable_fog = true
		_rift_beam_3d.material_override = b_mat
		_rift_beam_3d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hd2d_stage.add_child(_rift_beam_3d)

	# 6. 3 Synapse Spire Alcoves + Handcrafted 128x128 Gen 5 Guardians (Exocrine, Maleceptor, Toxicrene)
	var patrol_marker := Sprite3D.new()
	patrol_marker.name = "CrusherPatrol"
	patrol_marker.texture = BW2SpriteAtlas.get_species_texture("tyrant_guard")
	patrol_marker.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	patrol_marker.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	patrol_marker.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	patrol_marker.pixel_size = 1.0 / maxf(1.0, patrol_marker.texture.get_height())
	patrol_marker.position = Vector3(1.80, 0.74, -1.95)
	hd2d_stage.add_child(patrol_marker)
	_spire_visuals_3d.clear()
	for spec in SPIRE_SPECS:
		var sid := str(spec["spire_id"])
		var base_p: Vector3 = spec["pos_3d"] as Vector3
		var mono_off: Vector3 = spec["monolith_offset_3d"] as Vector3
		var acc_col: Color = spec["accent"] as Color

		var root_3d := Node3D.new()
		root_3d.name = "Spire3D_" + sid
		root_3d.position = base_p
		hd2d_stage.add_child(root_3d)

		# Subtle elemental rune sigil ring flush with the carved altar stone (no harsh white HDR clip!)
		var ring := MeshInstance3D.new()
		var rtm := TorusMesh.new()
		rtm.inner_radius = 0.72
		rtm.outer_radius = 0.77
		rtm.rings = 32
		rtm.ring_segments = 8
		ring.mesh = rtm
		ring.position = Vector3(0.0, 0.025, 0.04)
		var ring_mat := _make_pixel_mat("", acc_col.darkened(0.15), Vector3.ONE, 0.35, acc_col, 0.85)
		ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring_mat.albedo_color = Color(acc_col.r, acc_col.g, acc_col.b, 0.72)
		ring.material_override = ring_mat
		root_3d.add_child(ring)

		# Flanking monoliths frame the amphitheater cleanly; keep inner guardian silhouettes 100% unobstructed
		var obelisk_sp: Sprite3D = null

		# Grounded Contact Shadow + Handcrafted 128x128 Gen 5 Guardian Sprite3D
		var g_shadow := _make_ground_shadow_disc(0.76, 0.52)
		g_shadow.position = Vector3(0.0, 0.015, 0.04)
		root_3d.add_child(g_shadow)

		var guardian := OperationSynapseManager.next_guardian(sid)
		var species := str(guardian.get("species_id", "exocrine"))
		var g_sp := Sprite3D.new()
		g_sp.name = "Guardian3D_" + species
		g_sp.set_meta("no_contact_shadow", true)
		var g_tex := BW2SpriteAtlas.get_species_texture(species)
		g_sp.texture = g_tex
		g_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		g_sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		g_sp.shaded = false
		g_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		g_sp.flip_h = bool(spec.get("flip_guardian", false))
		var g_h := 1.72 if species != "maleceptor" else 1.54
		g_sp.pixel_size = g_h / maxf(1.0, float(g_tex.get_height()) if g_tex != null else 128.0)
		g_sp.position = Vector3(0.0, g_h * 0.49, 0.04)
		g_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root_3d.add_child(g_sp)

		var sp_light := OmniLight3D.new()
		sp_light.light_color = acc_col
		sp_light.light_energy = 1.15
		sp_light.omni_range = 3.4
		sp_light.position = Vector3(0.0, 1.05, 0.2)
		root_3d.add_child(sp_light)

		_spire_visuals_3d[sid] = {
			"root": root_3d,
			"guardian": g_sp,
			"shadow": g_shadow,
			"obelisk": obelisk_sp,
			"ring": ring,
			"light": sp_light,
			"base_y": g_sp.position.y,
			"phase": float(_spire_visuals_3d.size()) * 1.9,
		}

	# 7. Climax Boss: #093 SWARMLORD atop the Northern Rift Heart Altar
	_swarmlord_shadow_3d = _make_ground_shadow_disc(1.10, 0.72)
	_swarmlord_shadow_3d.position = throne_pos + Vector3(0.0, 0.015, 0.0)
	hd2d_stage.add_child(_swarmlord_shadow_3d)

	_swarmlord_sprite_3d = Sprite3D.new()
	_swarmlord_sprite_3d.name = "SwarmlordBossSprite3D"
	_swarmlord_sprite_3d.set_meta("no_contact_shadow", true)
	var sw_tex := BW2SpriteAtlas.get_species_texture("swarmlord")
	_swarmlord_sprite_3d.texture = sw_tex
	_swarmlord_sprite_3d.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_swarmlord_sprite_3d.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_swarmlord_sprite_3d.shaded = false
	_swarmlord_sprite_3d.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	var sw_h := 2.55
	_swarmlord_sprite_3d.pixel_size = sw_h / maxf(1.0, float(sw_tex.get_height()) if sw_tex != null else 128.0)
	_swarmlord_sprite_3d.position = throne_pos + Vector3(0.0, sw_h * 0.49, 0.0)
	_swarmlord_sprite_3d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hd2d_stage.add_child(_swarmlord_sprite_3d)

	_swarmlord_light_3d = OmniLight3D.new()
	_swarmlord_light_3d.name = "RiftHeartAltarLight"
	_swarmlord_light_3d.light_color = Color("#D882FF")
	_swarmlord_light_3d.light_energy = 2.6
	_swarmlord_light_3d.omni_range = 7.5
	_swarmlord_light_3d.position = throne_pos + Vector3(0.0, 1.85, 0.45)
	hd2d_stage.add_child(_swarmlord_light_3d)

	var amber_key := OmniLight3D.new()
	amber_key.name = "ChasmAmberUnderglow"
	amber_key.light_color = Color("#FFAE42")
	amber_key.light_energy = 1.65
	amber_key.omni_range = 8.5
	amber_key.position = Vector3(0.0, 1.1, 2.2)
	hd2d_stage.add_child(amber_key)

	# 8. Grounded 3D Player & Lead Companion Follower
	_player_shadow_3d = _make_ground_shadow_disc(0.42, 0.30)
	_player_shadow_3d.position = Vector3(0.0, 0.16, 4.15)
	hd2d_stage.add_child(_player_shadow_3d)

	_player_sprite_3d = Sprite3D.new()
	_player_sprite_3d.name = "RiftPlayerSprite3D"
	_player_sprite_3d.set_meta("no_contact_shadow", true)
	_player_sprite_3d.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_player_sprite_3d.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_player_sprite_3d.shaded = false
	_player_sprite_3d.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_player_sprite_3d.position = Vector3(0.0, 0.72, 4.15)
	_player_sprite_3d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hd2d_stage.add_child(_player_sprite_3d)

	_follower_sprite_3d = Sprite3D.new()
	_follower_sprite_3d.name = "RiftFollowerSprite3D"
	_follower_sprite_3d.set_meta("no_contact_shadow", true)
	_follower_sprite_3d.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_follower_sprite_3d.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_follower_sprite_3d.shaded = false
	_follower_sprite_3d.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_follower_sprite_3d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rift_lead := GameState.get_first_non_egg_party_member(false) if GameState != null else {}
	if not rift_lead.is_empty():
		var lead_sp := str(rift_lead.get("species_id", "kindlony")).strip_edges().to_lower()
		var f_tex := BW2SpriteAtlas.get_species_texture(lead_sp)
		if f_tex != null:
			_follower_sprite_3d.texture = f_tex
			_follower_sprite_3d.pixel_size = 0.88 / maxf(1.0, float(f_tex.get_height()))
			ShinyVisuals.apply_to_sprite_3d(_follower_sprite_3d, lead_sp, bool(rift_lead.get("is_shiny", false)), false)
	else:
		_follower_sprite_3d.visible = false
	hd2d_stage.add_child(_follower_sprite_3d)

	# 9. Floating 3D [E] Interact Prompt (appears cleanly above nearby Spire or Swarmlord!)
	_e_keycap_3d = HD2DEnvironment.make_floating_e_keycap_indicator()
	_e_keycap_3d.visible = false
	hd2d_stage.add_child(_e_keycap_3d)

	# 10. Atmospheric Drifting Volcanic Amber Embers + Bioluminescent Violet Synaptic Spores
	_spawn_rift_particles(Color("#B86BFF", 0.88), Vector3(0.0, 1.8, -1.2), Vector3(5.6, 2.2, 4.8), 38, 0.35)
	_spawn_rift_particles(Color("#FFB84D", 0.85), Vector3(0.0, 0.9, 0.5), Vector3(5.2, 1.4, 5.2), 28, 0.65)

	_sync_3d_actors_and_vfx(0.0)


func _spawn_rift_particles(col: Color, center: Vector3, extents: Vector3, count: int, rise_vel: float) -> void:
	if _pixel_mote_tex == null:
		var img := Image.create(5, 5, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		# Crisp 5x5 pixel diamond sparkle mote (zero giant flat squares!)
		for p: Vector2i in [
			Vector2i(2, 0), Vector2i(2, 4), Vector2i(0, 2), Vector2i(4, 2),
			Vector2i(2, 1), Vector2i(2, 3), Vector2i(1, 2), Vector2i(3, 2),
			Vector2i(2, 2),
		]:
			var a := 1.0 if p == Vector2i(2, 2) else (0.78 if (absi(p.x - 2) + absi(p.y - 2) == 1) else 0.42)
			img.set_pixelv(p, Color(1.0, 1.0, 1.0, a))
		_pixel_mote_tex = ImageTexture.create_from_image(img)

	var gp := GPUParticles3D.new()
	gp.name = "RiftAmbientMotes"
	gp.amount = count
	gp.lifetime = 3.2
	gp.preprocess = 1.6
	gp.position = center

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 28.0
	pm.initial_velocity_min = rise_vel * 0.6
	pm.initial_velocity_max = rise_vel * 1.35
	pm.gravity = Vector3(0.0, 0.08, 0.0)
	pm.scale_min = 0.7
	pm.scale_max = 1.35
	pm.color = col
	gp.process_material = pm

	var qm := QuadMesh.new()
	qm.size = Vector2(0.11, 0.11)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _pixel_mote_tex
	mat.albedo_color = col
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.disable_fog = true
	qm.material = mat
	gp.draw_pass_1 = qm
	hd2d_stage.add_child(gp)


func _sync_3d_actors_and_vfx(delta: float) -> void:
	if not is_instance_valid(hd2d_stage):
		return

	# Sync Player 2D -> 3D causeway/amphitheater coordinates
	var px_3d := 0.0
	var pz_3d := 4.15
	if is_instance_valid(player):
		px_3d = clampf((player.position.x - 192.0) / 25.6, -3.7, 3.7)
		pz_3d = clampf((player.position.y - 136.0) / 17.5, -3.6, 4.8)
		if is_instance_valid(_player_sprite_3d):
			var floor_y := 0.24 if pz_3d < 3.4 else 0.15
			_player_sprite_3d.position = Vector3(px_3d, floor_y + 0.56, pz_3d)
			if is_instance_valid(_player_shadow_3d):
				_player_shadow_3d.position = Vector3(px_3d, floor_y + 0.015, pz_3d)
			var p_spr := player.find_child("AnimatedSprite2D", true, false) as AnimatedSprite2D
			if is_instance_valid(p_spr) and p_spr.sprite_frames != null and p_spr.sprite_frames.has_animation(p_spr.animation):
				var cur_tex := p_spr.sprite_frames.get_frame_texture(p_spr.animation, p_spr.frame)
				if cur_tex != null:
					_player_sprite_3d.hframes = 1
					_player_sprite_3d.vframes = 1
					_player_sprite_3d.texture = cur_tex
					_player_sprite_3d.pixel_size = clampf(1.18 / maxf(1.0, float(cur_tex.get_height())), 0.022, 0.052)
					_player_sprite_3d.flip_h = p_spr.flip_h
			else:
				if _player_sprite_3d.texture == null:
					var role_id := OverworldPlayer.resolve_active_player_role(false)
					var sp_path := BW2CharacterSprite.resolve_sheet_path(role_id)
					if not sp_path.is_empty() and ResourceLoader.exists(sp_path):
						var sheet := ResourceLoader.load(sp_path) as Texture2D
						if sheet != null:
							_player_sprite_3d.texture = sheet
							_player_sprite_3d.hframes = 4
							_player_sprite_3d.vframes = 4
							_player_sprite_3d.pixel_size = 1.24 / maxf(1.0, float(sheet.get_height()) / 4.0)
				if _player_sprite_3d.texture != null and _player_sprite_3d.vframes == 4:
					var fdir := player.facing_dir
					var row := 3 # Facing North toward Swarmlord & Rift Heart
					if absf(fdir.x) > absf(fdir.y):
						row = 1 if fdir.x < 0.0 else 2
					elif fdir.y > 0.1:
						row = 0
					_player_sprite_3d.frame_coords = Vector2i(0, row)

		if is_instance_valid(_follower_sprite_3d) and _follower_sprite_3d.texture != null:
			var f_floor_y := 0.24 if (pz_3d + 0.55) < 3.4 else 0.15
			_follower_sprite_3d.position = Vector3(px_3d - 0.92, f_floor_y + 0.44 + absf(sin(_anim_t * 4.2)) * 0.05, pz_3d + 0.55)

	# Smooth approach camera tracking framing the Rift Heart vortex + amphitheater
	if is_instance_valid(_camera_3d):
		var tgt_app := clampf((3.6 - pz_3d) / 3.4, 0.0, 1.0)
		_approach_blend = lerpf(_approach_blend, tgt_app, minf(1.0, delta * 3.8)) if delta > 0.0 else tgt_app
		var cam_pos := Vector3(px_3d * 0.20, lerpf(6.25, 5.55, _approach_blend), lerpf(11.45, 9.85, _approach_blend))
		var cam_pitch := lerpf(-23.5, -20.5, _approach_blend)
		_camera_3d.position = cam_pos
		_camera_3d.rotation_degrees = Vector3(cam_pitch, 0.0, 0.0)

	# Animate Swarmlord breathing hover, seal ring rotation, and volumetric Rift light
	if is_instance_valid(_swarmlord_sprite_3d) and _swarmlord_sprite_3d.visible:
		_swarmlord_sprite_3d.position.y = 1.50 + sin(_anim_t * 2.2) * 0.055
	if is_instance_valid(_swarmlord_seal_ring_3d) and _swarmlord_seal_ring_3d.visible:
		_swarmlord_seal_ring_3d.rotation.y = _anim_t * 0.85
		var s := 1.0 + sin(_anim_t * 3.0) * 0.035
		_swarmlord_seal_ring_3d.scale = Vector3(s, 1.0, s)
	if is_instance_valid(_swarmlord_light_3d):
		_swarmlord_light_3d.light_energy = 2.45 + sin(_anim_t * 3.1) * 0.35
	if is_instance_valid(_rift_beam_3d):
		var bm := _rift_beam_3d.material_override as StandardMaterial3D
		if bm != null:
			bm.albedo_color.a = 0.28 + sin(_anim_t * 2.4) * 0.07

	# Animate Synapse Guardian idle breathing & show floating [E] indicator above nearest active target
	var nearest_pos := Vector3.ZERO
	var target := player.get_current_interactable()
	var has_nearest := false
	for sid in _spire_visuals_3d.keys():
		var vd: Dictionary = _spire_visuals_3d[sid] as Dictionary
		var g_sp := vd.get("guardian") as Sprite3D
		var root_3d := vd.get("root") as Node3D
		if is_instance_valid(g_sp) and g_sp.visible:
			var ph := float(vd.get("phase", 0.0))
			g_sp.position.y = float(vd.get("base_y", 0.85)) + sin(_anim_t * 2.7 + ph) * 0.045
			if is_instance_valid(root_3d) and target == _spire_nodes[sid]:
				nearest_pos = root_3d.position + Vector3(0.0, 2.05, 0.0)
				has_nearest = true
	if target == swarmlord_node and swarmlord_node.visible:
		nearest_pos = Vector3(0.0, 3.15, -3.10)
		has_nearest = true
	elif target == ysort_entities.get_node("BioTrenchCrusherPatrol"):
		nearest_pos = Vector3(1.80, 1.65, -1.95)
		has_nearest = true
	if is_instance_valid(_e_keycap_3d):
		_e_keycap_3d.visible = has_nearest
		if has_nearest:
			_e_keycap_3d.position = nearest_pos + Vector3(0.0, sin(_anim_t * 5.0) * 0.07, 0.0)


func _setup_hud() -> void:
	var hud := CanvasLayer.new()
	hud.name = "ChronoRiftHUD"
	hud.layer = 40
	add_child(hud)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)
	var ribbon := ZoneBannerRibbon.new()
	ribbon.name = "ZoneLocationRibbon"
	root.add_child(ribbon)
	ribbon.setup_banner("BASALT CHASM", "CHRONO-RIFT · SYNAPSE HEART", Color("#B858FF"), true, "rift")

	var hint_bar := ZoneBannerRibbon.create_control_hint_bar(
		"Spires %d/3  •  [E] Interact  •  South to exit" % OperationSynapseManager.get_severed_spires().size()
	)
	hint_bar.name = "RiftControlsHintBar"
	root.add_child(hint_bar)


func _refresh_spire_and_boss_states() -> void:
	var severed := OperationSynapseManager.get_severed_spires()
	for sid in _spire_nodes.keys():
		var nd := _spire_nodes[sid] as Node2D
		var is_done := severed.has(sid)
		if is_instance_valid(nd):
			nd.visible = not is_done
			nd.set_deferred("collision_layer", 0 if is_done else 2)
		if _spire_visuals_3d.has(sid):
			var vd: Dictionary = _spire_visuals_3d[sid] as Dictionary
			var g_sp := vd.get("guardian") as Sprite3D
			var sh_3d := vd.get("shadow") as MeshInstance3D
			var ob_sp := vd.get("obelisk") as Sprite3D
			var ring_3d := vd.get("ring") as MeshInstance3D
			var lt_3d := vd.get("light") as OmniLight3D
			if is_instance_valid(g_sp):
				g_sp.visible = not is_done
			if is_instance_valid(sh_3d):
				sh_3d.visible = not is_done
			if is_instance_valid(ob_sp):
				ob_sp.modulate = Color(0.36, 0.32, 0.44, 0.85) if is_done else Color.WHITE
			if is_instance_valid(ring_3d):
				ring_3d.visible = not is_done
			if is_instance_valid(lt_3d):
				lt_3d.light_energy = 0.25 if is_done else 1.55

	var sw_vis := not OperationSynapseManager.is_swarmlord_resolved()
	if is_instance_valid(swarmlord_node):
		swarmlord_node.visible = sw_vis
		swarmlord_node.set_deferred("collision_layer", 2 if sw_vis else 0)
	if is_instance_valid(_swarmlord_sprite_3d):
		_swarmlord_sprite_3d.visible = sw_vis
	if is_instance_valid(_swarmlord_shadow_3d):
		_swarmlord_shadow_3d.visible = sw_vis
	if is_instance_valid(_swarmlord_seal_ring_3d):
		_swarmlord_seal_ring_3d.visible = sw_vis and (not OperationSynapseManager.is_rift_heart_unlocked())


func _show_rift_dialogue(speaker: String, lines: PackedStringArray) -> void:
	if not is_instance_valid(dialogue_box):
		dialogue_box = HD2DDialogueBox.instantiate_in(self)
	dialogue_box.open_dialogue(speaker, lines, Callable(), null, "", player, null)


func _load_tex(path: String) -> Texture2D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return ResourceLoader.load(path) as Texture2D


func _make_pixel_mat(tex_path: String, tint: Color, uv_scale: Vector3, roughness: float, emissive_col: Color = Color(0, 0, 0, 0), emissive_energy: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	if not tex_path.is_empty():
		var t := _load_tex(tex_path)
		if t != null:
			mat.albedo_texture = t
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_scale = uv_scale
	mat.roughness = roughness
	mat.metallic = 0.06
	if emissive_energy > 0.01:
		mat.emission_enabled = true
		mat.emission = emissive_col
		mat.emission_energy_multiplier = emissive_energy
	return mat


func _add_cyl(parent: Node3D, r_top: float, r_bot: float, h: float, segs: int, pos: Vector3, mat: Material, cast_sh: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _make_ground_shadow_disc(rx: float, rz: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.01
	cm.radial_segments = 24
	mi.mesh = cm
	mi.scale = Vector3(rx, 1.0, rz)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.03, 0.01, 0.06, 0.54)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


class _RiftInteractable extends StaticBody2D:
	var on_interact_cb: Callable = Callable()

	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		if not is_in_group("interactables"):
			add_to_group("interactables")

	func interact(_player: OverworldPlayer = null) -> void:
		if on_interact_cb.is_valid():
			on_interact_cb.call()

class_name GildedAnomalyOutskirts
extends LandmarkStageBase

## Side-Mission POI #6 — The Gilded Anomaly (Basalt Haven Outskirts)
## (res://scenes/pois/GildedAnomalyOutskirts.tscn).
## Scout NPC side quest (`side_gilded_anomaly`): follow glowing golden footprint decals
## along the sunset basalt trail to trigger a GUARANTEED Static Shiny Encounter
## (`debug_force_shiny = true` / `is_shiny = true`, routed via LegendaryEncounterData +
## LegendaryEncounterDirector with full 4-point & 8-point golden-cyan pixel star burst + chime!).
## Target Capture: _visual_check/80e_gilded_anomaly_shiny_quest.png

signal footprint_inspected(index: int, total_inspected: int)
signal gilded_shiny_encounter_triggered(battle_context: Dictionary)

var director: LegendaryEncounterDirector = null
var gilded_encounter_data: Resource = null
var amber_lift: DormantAmberLift = null
var footprints_followed: int = 0
var shiny_triggered: bool = false

var _footprint_nodes: Array[MeshInstance3D] = []
var _scout_sprite: Sprite3D = null
var _gilded_sprite: Sprite3D = null


func _ready() -> void:
	landmark_id = "gilded_anomaly_outskirts"
	landmark_title = "BASALT HAVEN OUTSKIRTS"
	landmark_subtitle = "THE GILDED ANOMALY TRAIL"
	super._ready()
	_build_gilded_encounter_data()
	if GameState.get_flag("gilded_trail_caught", false):
		_gilded_sprite.hide()
	add_action_hint_bar("[E] GOLDEN TRACKS  ·  [L] LIFT  ·  [ESC] EXIT")
	if QuestManager != null:
		footprints_followed = int(QuestManager.get_poi_flag("gilded_footprints_followed", 0))
		shiny_triggered = bool(QuestManager.get_poi_flag("gilded_anomaly_triggered", false))
		if not QuestManager.is_quest_completed("side_gilded_anomaly") and not QuestManager.is_quest_active("side_gilded_anomaly"):
			QuestManager.start_quest("side_gilded_anomaly", false)


func _get_default_camera_pose() -> Dictionary:
	return { "pos": Vector3(-0.3, 6.2, 10.6), "rot": Vector3(-26.0, 2.0, 0.0), "fov": 36.0 }


func _get_default_env_colors() -> Dictionary:
	return {
		"bg": Color("#241928"),
		"ambient": Color("#6A5248"),
		"ambient_energy": 0.94,
		"sun_color": Color("#FFC87A"),
		"sun_energy": 1.48,
		"sun_rot": Vector3(-28.0, -34.0, 0.0),
		"fog_enabled": true,
		"fog_color": Color("#322230"),
		"fog_density": 0.009,
		"glow_intensity": 0.65,
	}


func _build_gilded_encounter_data() -> void:
	var d: Resource = EncounterDataScript.new()
	d.set("species_id", "gildodon")
	d.set("display_name", "Gilded Gildodon")
	d.set("level", 26)
	d.set("title_tag", "GILDED SHINY ANOMALY")
	d.set("roar_dialogue_line", "SHING-RAAWR!! Blinding golden-cyan starlight erupts as the legendary Gilded Anomaly steps from the glowing footprints!")
	d.set("cry_sfx", "gildodon")
	d.set("encounter_bgm", "battle_wild")
	d.set("arena_environment_id", "meadow_clearing")
	d.set("element_color", Color("#FFD84E"))
	d.set("secondary_color", Color("#72F6FF"))
	d.set("lighting_mood", "volcanic_crimson")
	d.set("encounter_flag", "poi_gilded_anomaly_basalt_outskirts")
	# Guaranteed Static Shiny per spec!
	d.set("debug_force_shiny", true)
	gilded_encounter_data = d

	director = DirectorScript.new()
	director.name = "GildedAnomalyDirector"
	add_child(director)


func _build_landmark_geometry() -> void:
	var grass_mat := make_px_mat("res://assets/tiles/bw2/lush_grass_hd2d.png", Color("#6C8E56"), Vector3(12.0, 10.0, 1.0), 1.0)
	var trail_mat := make_px_mat("res://assets/tiles/bw2/mossy_cobble_hd2d.png", Color("#A4906E"), Vector3(4.0, 8.0, 1.0), 1.0)
	var cliff_mat := make_pixel_preset_mat("basalt_mossy_cliff", Color("#C4C8CE"), Vector3(0.9, 0.9, 1.0), false, Color(0, 0, 0, 0), 0.0, true)
	var bark_mat := make_pixel_preset_mat("bark_pixel_trunk", Color("#CEAF8E"), Vector3(2.0, 2.2, 1.0))
	var print_glow := make_pixel_preset_mat("crystal_faceted_amber", Color("#FFE472"), Vector3(1.5, 1.5, 1.0), false, Color("#F4A236"), 1.25)
	print_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# Sunset Basalt Outskirts Meadow & Cobble Cliffside Trail
	add_plane(stage_root, Vector2(30.0, 24.0), Vector3(0.0, 0.0, -2.0), grass_mat)
	add_box(stage_root, Vector3(4.6, 0.08, 12.8), Vector3(0.0, 0.02, -0.4), trail_mat)

	# Mossy Basalt Cliff Walls, Bark-Textured Prehistoric Trees & 2D Pixel Ferns!
	var fern_tex := ResourceLoader.load("res://assets/tiles/bw2/bw2_fern_prop.png") as Texture2D if ResourceLoader.exists("res://assets/tiles/bw2/bw2_fern_prop.png") else null
	for side: float in [-1.0, 1.0]:
		# Stepped mossy basalt cliff ridge framing the back-outer border of the outskirts trail
		for ci in range(4):
			var cz := 3.6 - float(ci) * 3.0
			var ch := 2.6 + float(ci % 2) * 1.15
			add_box(stage_root, Vector3(2.4, ch, 2.8), Vector3(side * 6.5, ch * 0.5 - 0.1, cz), cliff_mat)
		for i in range(4):
			var pz := 3.6 - float(i) * 3.0
			# Pixelated bark-textured tree trunk topped with tiered pixel-art conifer crown!
			var trunk_h := 2.05 + float(i % 2) * 0.40
			var tx := side * (5.15 + (0.35 if i % 2 == 1 else 0.0))
			add_cyl(stage_root, 0.28, 0.42, trunk_h, 8, Vector3(tx, trunk_h * 0.5, pz - 0.15), bark_mat)
			add_pixel_prop_sprite(
				stage_root,
				Pixel3DMaterials.get_pine_canopy_tex(i % 2),
				Vector3(tx, trunk_h - 0.18, pz - 0.15),
				2.75 + float(i % 2) * 0.35
			)
			if fern_tex != null:
				var fsp := Sprite3D.new()
				fsp.texture = fern_tex
				fsp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				fsp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
				fsp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
				fsp.shaded = false
				fsp.pixel_size = 0.044
				fsp.position = Vector3(side * 3.25, 0.52, pz + 0.35)
				stage_root.add_child(fsp)

	# 6 Glowing Golden Footprint Decals winding up the outskirts trail toward the clearing!
	var print_positions: Array[Vector3] = [
		Vector3(-0.75, 0.08, 3.6),
		Vector3(0.55, 0.08, 2.55),
		Vector3(-0.55, 0.08, 1.45),
		Vector3(0.65, 0.08, 0.35),
		Vector3(-0.40, 0.08, -0.75),
		Vector3(0.35, 0.08, -1.85),
	]
	for pi in range(print_positions.size()):
		var pp := print_positions[pi]
		var fp := MeshInstance3D.new()
		fp.name = "GlowingFootprintDecal_%d" % pi
		var cm := CylinderMesh.new()
		cm.top_radius = 0.34
		cm.bottom_radius = 0.34
		cm.height = 0.04
		cm.radial_segments = 8
		fp.mesh = cm
		fp.position = pp
		fp.material_override = print_glow
		stage_root.add_child(fp)
		# Three glowing dinosaur toe claw pads ahead of the main pad!
		for toe_x: float in [-0.22, 0.0, 0.22]:
			var toe := add_cyl(stage_root, 0.09, 0.11, 0.04, 6, pp + Vector3(toe_x, 0.0, -0.34), print_glow, Vector3.ZERO, false)
			toe.name = "FootprintToe_%d_%d" % [pi, int(toe_x * 10.0)]
		add_omni(stage_root, pp + Vector3(0.0, 0.35, 0.0), Color("#FFD84E"), 0.85, 3.2)
		_footprint_nodes.append(fp)

	# Dormant Amber-Lift #3 (Cycad / Outskirts shortcut) tucked by the east cliff
	amber_lift = DormantAmberLift.new()
	amber_lift.name = "LiftCycadDrakeperch"
	amber_lift.lift_id = "lift_cycad_drakeperch"
	amber_lift.display_name = "Cycad–Pteros Peak Cliff Lift"
	amber_lift.destination_zone_id = "drakeperch"
	amber_lift.position = Vector3(4.6, 0.0, 2.2)
	stage_root.add_child(amber_lift)

	# Actors: Player + Scout NPC + Shimmering Guaranteed-Shiny Gilded Anomaly at trail's end!
	spawn_player_at(Vector3(-1.35, 0.06, 4.2), 3)
	_scout_sprite = spawn_character_3d("youngster", Vector3(2.15, 0.06, 3.6), 1, 1.44)
	_gilded_sprite = spawn_creature_3d("gildodon", Vector3(0.0, 0.06, -3.1), 2.55, true, false, 0.06)
	# Balanced golden backlight so Gildodon's crisp pixel outlines & golden plates pop cleanly under ACES!
	if is_instance_valid(_gilded_sprite) and _gilded_sprite.material_override is ShaderMaterial:
		(_gilded_sprite.material_override as ShaderMaterial).set_shader_parameter("val_mult", 0.96)
		(_gilded_sprite.material_override as ShaderMaterial).set_shader_parameter("shimmer_strength", 0.06)
	add_omni(stage_root, Vector3(0.0, 1.85, -3.4), Color("#FFD254"), 1.05, 7.2)


func inspect_footprint_decal(idx: int) -> Dictionary:
	footprints_followed = clampi(maxi(footprints_followed + 1, idx + 1), 0, _footprint_nodes.size())
	if QuestManager != null:
		QuestManager.set_poi_flag("gilded_footprints_followed", footprints_followed)
		QuestManager.set_quest_progress("side_gilded_anomaly", 1, 1, false)
	footprint_inspected.emit(idx, footprints_followed)
	return { "ok": true, "footprints_followed": footprints_followed }


func get_exit_destination() -> Dictionary:
	return {
		"scene_path": "res://scenes/overworld/basalt_haven.tscn",
		"spawn_id": "BasaltHavenSpawn",
		"label": "Basalt Haven",
	}


func _trail_level() -> int:
	var level := 6
	for mon in GameState.party:
		level = maxi(level, int(mon.get("level", 1)) + 1)
	return mini(level, 26)


func _follow_tracks() -> void:
	if GameState.get_flag("gilded_trail_caught", false):
		show_bronze_dialogue("SCOUT", "[GOLDEN TRACKS]", "A print for each foot and a long stripe for its tail. I still remember the day you followed them.")
		return
	if footprints_followed >= _footprint_nodes.size():
		trigger_gilded_shiny_encounter(false, perform_scene_change or is_live_standalone_scene())
		return
	var step := footprints_followed
	inspect_footprint_decal(step)
	var at := _footprint_nodes[step].position
	var tw := create_tween()
	tw.tween_property(player_sprite, "position", Vector3(at.x, player_sprite.position.y, at.z), 0.16)
	if step == 0:
		show_bronze_dialogue("SCOUT", "[GOLDEN TRACKS]", "See the flecks in the mud? Gildodon sheds a little gold with every step. Follow the three-toed tracks.")
	elif footprints_followed == _footprint_nodes.size():
		show_bronze_dialogue("SCOUT", "[GILDODON   Lv.%d]" % _trail_level(), "There! Its tail stopped swaying. It knows we're here. Press E again to battle or Esc to head back.")


func _unhandled_input(event: InputEvent) -> void:
	if handle_lift_key(event, amber_lift):
		return
	if not is_instance_valid(_dialogue_layer) and not is_instance_valid(_modal_layer) and not input_locked:
		var pressed := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
		if not pressed and event is InputEventKey:
			var k := event as InputEventKey
			if k.pressed and not k.echo and k.keycode == KEY_E:
				pressed = true
		if pressed:
			get_viewport().set_input_as_handled()
			_follow_tracks()
			return
	super._unhandled_input(event)


func trigger_gilded_shiny_encounter(instant_showcase: bool = false, do_scene_change: bool = false) -> Dictionary:
	## Guaranteed Static Shiny trigger (`debug_force_shiny = true` -> `is_shiny = true`)
	## with full 4-point & 8-point golden-cyan pixel star burst + metallic Shiny Chime SFX!
	shiny_triggered = true
	var level := 26 if instant_showcase or not do_scene_change else _trail_level()
	gilded_encounter_data.set("level", level)
	var roll: Dictionary = gilded_encounter_data.call("roll_encounter_shiny", null, true) as Dictionary
	var is_sh: bool = bool(roll.get("is_shiny", true))
	spawn_shiny_starburst_at(Vector3(0.0, 1.55, -2.85), 1.18, instant_showcase)
	var bctx: Dictionary = gilded_encounter_data.call("build_battle_context", roll) as Dictionary
	bctx["is_shiny"] = true
	bctx["flag_on_capture"] = "gilded_trail_caught"
	if bctx.get("enemy_creature") is Dictionary:
		(bctx["enemy_creature"] as Dictionary)["is_shiny"] = true

	if is_instance_valid(director):
		director._show_carved_bronze_dialogue(
			"Gildodon",
			"gildodon",
			level,
			"[GILDED ANOMALY]",
			"SHING-RAAWR!! Following the glowing golden footprints paid off—a dazzling, golden-hued Gildodon gleams before you!",
			true,
			gilded_encounter_data
		)
	if QuestManager != null:
		QuestManager.set_poi_flag("gilded_anomaly_triggered", true)
		QuestManager.complete_quest("side_gilded_anomaly", not instant_showcase)
	gilded_shiny_encounter_triggered.emit(bctx.duplicate(true))
	landmark_legendary_triggered.emit("gildodon", is_sh)
	return launch_landmark_battle(bctx, do_scene_change)


func stage_gilded_anomaly_showcase() -> void:
	## Deterministic framing for 80e_gilded_anomaly_shiny_quest.png!
	footprints_followed = _footprint_nodes.size()
	trigger_gilded_shiny_encounter(true)
	if QuestManager != null:
		QuestManager.show_quest_toast_pinned(
			"THE GILDED ANOMALY",
			"Glowing trail followed — a dazzling golden Gildodon appeared!",
			"SHINY",
			true
		)

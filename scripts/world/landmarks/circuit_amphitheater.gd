class_name CircuitAmphitheater
extends LandmarkStageBase

## Act 3 — The Circuit Amphitheater (res://scenes/landmarks/CircuitAmphitheater.tscn).
## Open-air carved-stone colosseum overlooking the Kindle Isles archipelago for the
## Circuit Council gauntlet and Prime Sovereign Champion Climax!

signal council_bout_started(councilor_idx: int, battle_context: Dictionary)
signal champion_climax_started(battle_context: Dictionary)
signal champion_crowned(completion_result: Dictionary)

const COUNCIL_ROSTER: Array[Dictionary] = [
	{ "id": "council_petra", "name": "Councilor Petra", "specialty": "Rock / Ground", "ace": "tyrantrum", "lv": 70 },
	{ "id": "council_lyra", "name": "Councilor Lyra", "specialty": "Water / Ice", "ace": "monsoodon", "lv": 72 },
	{ "id": "council_kaelen", "name": "Councilor Kaelen", "specialty": "Electric / Steel", "ace": "fulgurops", "lv": 74 },
	{ "id": "council_vance", "name": "Councilor Vance", "specialty": "Dragon / Fire", "ace": "ashenmaw", "lv": 76 },
]

var cleared_councilors: int = 0


func _ready() -> void:
	landmark_id = "circuit_amphitheater"
	landmark_title = "THE CIRCUIT AMPHITHEATER"
	landmark_subtitle = "OPEN-AIR ARCHIPELAGO COLOSSEUM"
	super._ready()
	if QuestManager != null:
		cleared_councilors = int(QuestManager.get_poi_flag("amphitheater_council_cleared", 0))
	_refresh_amphitheater_hint_bar()


func _refresh_amphitheater_hint_bar() -> void:
	var nxt := "[E] COUNCILOR %d/4" % (cleared_councilors + 1) if cleared_councilors < COUNCIL_ROSTER.size() else "[E] CHAMPION VEX FINALE"
	add_action_hint_bar("%s  ·  [ESC] EXIT TO RIMWATCH" % nxt)


func _get_default_camera_pose() -> Dictionary:
	return { "pos": Vector3(0.0, 7.6, 12.2), "rot": Vector3(-28.0, 0.0, 0.0), "fov": 38.0 }


func _get_default_env_colors() -> Dictionary:
	return {
		"bg": Color("#2A1E2E"),
		"ambient": Color("#765B6C"),
		"ambient_energy": 0.96,
		"sun_color": Color("#FFD492"),
		"sun_energy": 1.52,
		"sun_rot": Vector3(-26.0, -32.0, 0.0),
		"fog_enabled": true,
		"fog_color": Color("#38283E"),
		"fog_density": 0.008,
		"glow_intensity": 0.62,
	}


func _build_landmark_geometry() -> void:
	var arena_mat := make_px_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#9E8E76"), Vector3(8.0, 8.0, 1.0), 0.84)
	var tier_mat := make_px_mat("res://assets/tiles/legendary_shrines/pillar_carved_basalt.png", Color("#5C524E"), Vector3(4.0, 2.0, 1.0), 0.88)
	var ocean_mat := make_px_mat("res://assets/tiles/bw2/water_bw2.png", Color("#22568A"), Vector3(24.0, 24.0, 1.0), 0.28, Color("#184472"), 0.45)
	var gold_mat := make_px_mat("", Color("#E6B44A"), Vector3.ONE, 0.35, Color("#F4A236"), 1.35, 0.55)

	# Sparkling Archipelago Sea far below the clifftop colosseum
	add_plane(stage_root, Vector2(96.0, 80.0), Vector3(0.0, -4.5, -12.0), ocean_mat)

	# Grand Circular Carved-Stone Colosseum Floor + Golden Circuit Ring
	add_cyl(stage_root, 7.8, 8.4, 0.8, 40, Vector3(0.0, -0.4, -1.5), arena_mat)
	var center_ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 4.4
	tm.outer_radius = 4.62
	tm.rings = 48
	center_ring.mesh = tm
	center_ring.position = Vector3(0.0, 0.04, -1.5)
	center_ring.material_override = gold_mat
	stage_root.add_child(center_ring)

	# Tiered Open-Air Colosseum Spectator Arcs + 8 Blazing Olympic Braziers
	for ti in range(3):
		var r := 8.6 + float(ti) * 1.45
		var y := 0.55 + float(ti) * 0.85
		for seg in range(-5, 6):
			var ang := float(seg) * 0.24
			var px := sin(ang) * r
			var pz := -1.5 - cos(ang) * r
			add_box(stage_root, Vector3(2.2, 0.72, 1.35), Vector3(px, y, pz), tier_mat, Vector3(0.0, rad_to_deg(-ang), 0.0))

	for bi in range(6):
		var bang := -1.15 + float(bi) * 0.46
		add_brazier(stage_root, Vector3(sin(bang) * 7.6, 0.0, -1.5 - cos(bang) * 7.6), Color("#FF942C"), 1.85)

	# Actors: Challenger (Player), Champion Rival Vex atop North Dais, and Council Flanking Podiums
	spawn_player_at(Vector3(0.0, 0.0, 3.6), 3)
	spawn_character_3d("rival_vex", Vector3(0.0, 0.0, -5.2), 0, 1.56)
	spawn_character_3d("warden_taro", Vector3(-4.6, 0.0, -2.4), 0, 1.52)
	spawn_character_3d("prof_ginkgo", Vector3(4.6, 0.0, -2.4), 0, 1.52)


func start_council_bout(councilor_idx: int, do_scene_change: bool = false) -> Dictionary:
	var c := COUNCIL_ROSTER[clampi(councilor_idx, 0, COUNCIL_ROSTER.size() - 1)]
	var bctx := {
		"mode": "trainer",
		"is_trainer_battle": true,
		"trainer_id": str(c["id"]),
		"trainer_name": str(c["name"]),
		"arena_theme": "triassic_stadium",
		"battle_bgm": "battle_apex_warden",
		"show_spectators": true,
		"party_roster": [
			GameState.create_creature(str(c["ace"]), int(c["lv"])),
			GameState.create_creature("gildodon", int(c["lv"]) - 1),
		],
		"landmark_id": landmark_id,
	}
	cleared_councilors = maxi(cleared_councilors, councilor_idx + 1)
	if QuestManager != null:
		QuestManager.set_poi_flag("amphitheater_council_cleared", cleared_councilors)
	council_bout_started.emit(councilor_idx, bctx.duplicate(true))
	_refresh_amphitheater_hint_bar()
	return launch_landmark_battle(bctx, do_scene_change)


func start_champion_climax(do_scene_change: bool = false) -> Dictionary:
	show_bronze_dialogue(
		"CHAMPION VEX",
		"[CIRCUIT AMPHITHEATER FINALE]",
		"The entire Kindle Isles archipelago is watching from these cliffs! Show me everything we built from Fernhollow to Worldhearth!"
	)
	var bctx := {
		"mode": "trainer",
		"is_trainer_battle": true,
		"is_champion_battle": true,
		"trainer_id": "champion_vex_amphitheater",
		"trainer_name": "Prime Sovereign Vex",
		"arena_theme": "triassic_stadium",
		"arena_hazard_preset": "tri_era_conduit_shift",
		"battle_bgm": "bgm_champion_vex",
		"show_spectators": true,
		"party_roster": [
			GameState.create_creature("pyrodon", 78),
			GameState.create_creature("tidalyx", 78),
			GameState.create_creature("verdalo", 78),
			GameState.create_creature("fulgurops", 79),
			GameState.create_creature("tyrantrum", 80),
		],
		"landmark_id": landmark_id,
		"flag_on_victory": "act3_apex_cup_champion",
	}
	champion_climax_started.emit(bctx.duplicate(true))
	return launch_landmark_battle(bctx, do_scene_change)


func complete_champion_climax() -> Dictionary:
	if GameState != null:
		GameState.is_prime_sovereign = true
		GameState.set_flag("act3_apex_cup_champion", true, false)
	var res := QuestManager.complete_quest("msq_act3_circuit_amphitheater", true) if QuestManager != null else { "ok": true }
	if QuestManager != null:
		QuestManager.set_poi_flag("amphitheater_champion_crowned", true)
	champion_crowned.emit(res)
	_refresh_amphitheater_hint_bar()
	return res


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_dialogue_layer):
		super._unhandled_input(event)
		return
	if input_locked or is_instance_valid(_modal_layer):
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return_to_overworld_zone("res://scenes/overworld/rimwatch_camp.tscn")
		return
	var is_interact := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact")) or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_E)
	if is_interact:
		get_viewport().set_input_as_handled()
		var live_sc := perform_scene_change or is_live_standalone_scene()
		if cleared_councilors < COUNCIL_ROSTER.size():
			start_council_bout(cleared_councilors, live_sc)
		else:
			start_champion_climax(live_sc)
		return
	super._unhandled_input(event)

class_name CircuitAmphitheater
extends LandmarkStageBase

## Act 3 — The Circuit Amphitheater (res://scenes/landmarks/CircuitAmphitheater.tscn).
## Open-air carved-stone colosseum overlooking the Kindle Isles archipelago for the
## Circuit Council exhibitions and an open-air final with Rory.

signal council_bout_started(councilor_idx: int, battle_context: Dictionary)
signal champion_climax_started(battle_context: Dictionary)
signal champion_crowned(completion_result: Dictionary)

const COUNCIL_ROSTER: Array[Dictionary] = [
	{ "id": "council_kaelen", "name": "Councilor Magnus Booker", "specialty": "Fire / Triassic",    "ace": "pyrodon",   "lv": 70 },
	{ "id": "council_lyra",   "name": "Councilor Pearl Okafor",   "specialty": "Grass / Jurassic",   "ace": "verdalo",   "lv": 72 },
	{ "id": "council_vance",  "name": "Councilor Hugo Bellamy",  "specialty": "Electric / Tempest", "ace": "fulgurops", "lv": 74 },
	{ "id": "council_petra",  "name": "Councilor Dolores",  "specialty": "Rock / Tectonic",    "ace": "tyrantrum", "lv": 76 },
]

var cleared_councilors: int = 0


func _ready() -> void:
	landmark_id = "circuit_amphitheater"
	landmark_title = "THE CIRCUIT AMPHITHEATER"
	landmark_subtitle = "OPEN-AIR ARCHIPELAGO COLOSSEUM"
	super._ready()
	if QuestManager != null:
		cleared_councilors = int(QuestManager.get_poi_flag("amphitheater_council_cleared", 0))
		if GameState != null and bool(GameState.get_flag("rimwatch_exhibition_won", false)) and not bool(QuestManager.get_poi_flag("rimwatch_exhibition_recorded", false)):
			complete_champion_climax()
	_refresh_amphitheater_hint_bar()


func _refresh_amphitheater_hint_bar() -> void:
	var crowned := QuestManager != null and bool(QuestManager.get_poi_flag("rimwatch_exhibition_recorded", false))
	var nxt := "[E] EXHIBITION PLAQUE" if crowned else ("[E] COUNCILOR %d/4" % (cleared_councilors + 1) if cleared_councilors < COUNCIL_ROSTER.size() else "[E] EXHIBITION FINAL")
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
	var arena_mat := make_px_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#A4947A"), Vector3(8.0, 8.0, 1.0), 0.84)
	var dais_mat := make_px_mat("res://assets/tiles/legendary_shrines/floor_solar_ziggurat.png", Color("#CCA04E"), Vector3(3.0, 3.0, 1.0), 0.48)
	var tier_mat := make_px_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#988266"), Vector3(3.0, 1.4, 1.0), 0.86)
	var col_mat := make_px_mat("res://assets/tiles/legendary_shrines/pillar_fluted_petroglyph.png", Color("#B69C78"), Vector3(1.5, 2.2, 1.0), 0.78)
	var bronze_trim := make_px_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#B88940"), Vector3(2.0, 1.0, 1.0), 0.46, Color.BLACK, 0.0, 0.35)
	var crimson_flag := make_px_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#A8222E"), Vector3(1.0, 2.0, 1.0), 0.84)
	var gold_flag := make_px_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#D89A2C"), Vector3(1.0, 2.0, 1.0), 0.78)
	var ocean_mat := make_px_mat("res://assets/tiles/bw2/water_bw2.png", Color("#22568A"), Vector3(24.0, 24.0, 1.0), 0.28, Color("#184472"), 0.45)
	var gold_mat := make_px_mat("", Color("#E6B44A"), Vector3.ONE, 0.35, Color("#F4A236"), 1.35, 0.55)
	var beacon_mat := make_px_mat("", Color("#FFE074"), Vector3.ONE, 0.20, Color("#FFB838"), 1.55)

	# Sparkling Archipelago Sea far below the clifftop colosseum
	add_plane(stage_root, Vector2(96.0, 80.0), Vector3(0.0, -4.5, -12.0), ocean_mat)

	# Grand Circular Carved-Stone Colosseum Floor + Golden Solar Circuit Ring & Center Crest
	add_cyl(stage_root, 7.8, 8.4, 0.8, 40, Vector3(0.0, -0.4, -1.5), arena_mat)
	add_cyl(stage_root, 7.95, 8.05, 0.14, 40, Vector3(0.0, 0.02, -1.5), bronze_trim)
	add_cyl(stage_root, 7.55, 7.55, 0.16, 40, Vector3(0.0, 0.02, -1.5), arena_mat)
	var center_ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 4.4
	tm.outer_radius = 4.62
	tm.rings = 48
	center_ring.mesh = tm
	center_ring.position = Vector3(0.0, 0.06, -1.5)
	center_ring.material_override = gold_mat
	stage_root.add_child(center_ring)
	# Elevated Carved Champion Podium on North Edge under Rory (0, 0, -5.2)
	add_cyl(stage_root, 1.55, 1.72, 0.26, 20, Vector3(0.0, 0.13, -5.2), dais_mat)
	add_cyl(stage_root, 1.32, 1.36, 0.08, 20, Vector3(0.0, 0.29, -5.2), bronze_trim)

	# Sculpted Warm-Sandstone & Bronze-Rimmed Colosseum Spectator Tiers + Pillared Colonnade & Heraldry Banners!
	for ti in range(3):
		var r := 8.55 + float(ti) * 1.42
		var y := 0.50 + float(ti) * 0.86
		for seg in range(-5, 6):
			var ang := float(seg) * 0.24
			var px := sin(ang) * r
			var pz := -1.5 - cos(ang) * r
			var rot := Vector3(0.0, rad_to_deg(-ang), 0.0)
			add_box(stage_root, Vector3(2.15, 0.72, 1.28), Vector3(px, y, pz), tier_mat, rot)
			add_box(stage_root, Vector3(2.22, 0.10, 1.36), Vector3(px, y + 0.38, pz), bronze_trim, rot)
			# Upper Colonnade Pillars & Alternating Crimson/Gold League Heraldry Banners!
			if ti == 2 and (seg % 2 == 0):
				add_cyl(stage_root, 0.22, 0.28, 2.25, 10, Vector3(px, y + 1.50, pz), col_mat)
				add_box(stage_root, Vector3(0.62, 0.16, 0.62), Vector3(px, y + 2.66, pz), bronze_trim, rot)
				var b_x := sin(ang) * (r - 0.56)
				var b_z := -1.5 - cos(ang) * (r - 0.56)
				add_box(stage_root, Vector3(0.68, 1.32, 0.08), Vector3(b_x, y + 1.55, b_z), crimson_flag if abs(seg) % 4 == 0 else gold_flag, rot)
				add_box(stage_root, Vector3(0.76, 0.10, 0.12), Vector3(b_x, y + 2.24, b_z), bronze_trim, rot)

	# 6 Blazing Olympic Braziers + Glowing Arena Rim Beacons
	for bi in range(6):
		var bang := -1.15 + float(bi) * 0.46
		var bp := Vector3(sin(bang) * 7.55, 0.0, -1.5 - cos(bang) * 7.55)
		add_brazier(stage_root, bp, Color("#FF942C"), 1.85)
		add_cyl(stage_root, 0.14, 0.18, 0.22, 8, Vector3(sin(bang) * 8.10, 0.98, -1.5 - cos(bang) * 8.10), beacon_mat)

	# Actors: Challenger (Player), Champion Rival Rory atop North Dais, and Council Flanking Podiums
	spawn_player_at(Vector3(0.0, 0.0, 3.6), 3)
	spawn_character_3d("rival_vex", Vector3(0.0, 0.34, -5.2), 0, 1.56)
	spawn_character_3d("warden_taro", Vector3(-4.6, 0.0, -2.4), 0, 1.52)
	spawn_character_3d("prof_ginkgo", Vector3(4.6, 0.0, -2.4), 0, 1.52)


func start_council_bout(councilor_idx: int, do_scene_change: bool = false) -> Dictionary:
	var c := COUNCIL_ROSTER[clampi(councilor_idx, 0, COUNCIL_ROSTER.size() - 1)]
	var bctx := {
		"mode": "trainer",
		"is_trainer_battle": true,
		"trainer_id": str(c["id"]),
		"dialogue_encounter_id": "rimwatch_exhibition_" + str(c["id"]).trim_prefix("council_"),
		"trainer_name": str(c["name"]),
		"arena_theme": "triassic_stadium",
		"battle_bgm": "battle_apex_warden",
		"show_spectators": true,
		"party_roster": [
			GameState.create_creature(str(c["ace"]), int(c["lv"])),
			GameState.create_creature(["houndoom", "cycadwing", "galvantula", "gildodon"][councilor_idx], int(c["lv"]) - 1),
		],
		"landmark_id": landmark_id,
		"poi_flag_max_on_victory": { "amphitheater_council_cleared": councilor_idx + 1 },
	}
	if not do_scene_change:
		cleared_councilors = maxi(cleared_councilors, councilor_idx + 1)
		if QuestManager != null:
			QuestManager.set_poi_flag("amphitheater_council_cleared", cleared_councilors)
	council_bout_started.emit(councilor_idx, bctx.duplicate(true))
	_refresh_amphitheater_hint_bar()
	return launch_landmark_battle(bctx, do_scene_change)


func start_champion_climax(do_scene_change: bool = false) -> Dictionary:
	show_bronze_dialogue(
		GameState.get_rival_name().to_upper(),
		"[CIRCUIT AMPHITHEATER FINALE]",
		"They put my name on the loudspeaker and my knees went soft. Tell anyone and I’ll deny it. One match. Let’s give the cheap seats a show."
	)
	var bctx := {
		"mode": "trainer",
		"is_trainer_battle": true,
		"is_exhibition_final": true,
		"trainer_id": "rimwatch_exhibition_rory",
		"trainer_name": GameState.get_rival_name(),
		"dialogue_encounter_id": "rimwatch_exhibition_rory",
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
		"flag_on_victory": "rimwatch_exhibition_won",
	}
	champion_climax_started.emit(bctx.duplicate(true))
	return launch_landmark_battle(bctx, do_scene_change)


func complete_champion_climax() -> Dictionary:
	# This is the public exhibition. Only the Observatory awards the title,
	# opens the postgame and completes the Citadel objective.
	if GameState == null or not GameState.get_flag("rimwatch_exhibition_won", false):
		return { "ok": false }
	if QuestManager != null and not QuestManager.get_poi_flag("rimwatch_exhibition_recorded", false):
		QuestManager.set_poi_flag("rimwatch_exhibition_recorded", true)
		GameState.add_item("full_restore", 3)
		if is_live_standalone_scene():
			var line := "You heard them chant your name? I did. Save these for the Citadel. It’s north through Geyserwind Hall."
			if GameState.get_flag("champion_cleared", false):
				line = "Kid in the red scarf gets a soda. You get three Full Restores. I get to hear about this all the way home, Champ."
			show_bronze_dialogue(GameState.get_rival_name().to_upper(), "[THREE FULL RESTORES]", line)
	var res := { "ok": true }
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
		if QuestManager != null and bool(QuestManager.get_poi_flag("rimwatch_exhibition_recorded", false)):
			var inscription := "Your name sits beside the first trainers who climbed the rim."
			if not GameState.get_flag("champion_cleared", false):
				inscription += " The League challenge awaits in the Citadel, north of Geyserwind Hall."
			show_bronze_dialogue("CIRCUIT AMPHITHEATER", "[EXHIBITION WINNER]", inscription)
		elif cleared_councilors < COUNCIL_ROSTER.size():
			start_council_bout(cleared_councilors, live_sc)
		else:
			start_champion_climax(live_sc)
		return
	super._unhandled_input(event)

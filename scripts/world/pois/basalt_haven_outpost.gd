class_name BasaltHavenOutpost
extends LandmarkStageBase

## Side-Mission POI #8 — Basalt Haven Outpost (res://scenes/pois/BasaltHavenOutpost.tscn).
## Customizable personal cabin synced with SecretBaseManager + GameState Paleodex & Apex Crest
## milestones: automatically unlocks cabin furniture, mounted fossil trophies, Apex Crest racks,
## and visiting NPC guests (Prof. Ginkgo, Rival Vex, Warden Taro, Master Cog) as milestones are hit!

signal outpost_milestones_synced(unlocked_items: Array[String], visitors: Array[String])

const MILESTONE_UNLOCKS: Array[Dictionary] = [
	{ "id": "camp_bed", "label": "Field Camp Bed (Free Party Heal)", "dex_req": 0, "crest_req": 0, "visitor": "" },
	{ "id": "kindlony_plush", "label": "Starter Plush Shelf", "dex_req": 3, "crest_req": 0, "visitor": "prof_ginkgo" },
	{ "id": "fossil_pedestal", "label": "Excavated Fossil Mount", "dex_req": 6, "crest_req": 1, "visitor": "warden_taro" },
	{ "id": "trophy_plaque", "label": "Apex Crest Wall Rack", "dex_req": 10, "crest_req": 2, "visitor": "rival_vex" },
	{ "id": "apex_legend_statue", "label": "Golden Worldhearth Statue", "dex_req": 15, "crest_req": 4, "visitor": "master_cog" },
]

const SUPERBOSS_OUTPOST_UNLOCKS: Array[Dictionary] = [
	{ "id": "outpost_summit_lantern", "trainer_key": "red", "label": "Worldhearth Summit Lantern", "jukebox_track": "red_battle", "jukebox_label": "Red — Champion Summit Theme", "color": "#E63B3B", "pos": Vector3(-5.0, 0.0, -1.2) },
	{ "id": "outpost_cynthia_piano", "trainer_key": "cynthia", "label": "Tideglass Grand Piano", "jukebox_track": "cynthia_encounter", "jukebox_label": "Cynthia — Seaside Villa Piano", "color": "#26232C", "pos": Vector3(-3.6, 0.0, -0.2) },
	{ "id": "outpost_monarch_trophy", "trainer_key": "ash", "label": "World Monarch Cap Stand", "jukebox_track": "ash_battle", "jukebox_label": "Ash — World Monarch Theme", "color": "#3C9CFF", "pos": Vector3(5.0, 0.0, -1.2) },
	{ "id": "outpost_meteorite_case", "trainer_key": "steven", "label": "Hoenn Star-Iron Display", "jukebox_track": "steven_battle", "jukebox_label": "Steven — Champion Theme", "color": "#8EC8EA", "pos": Vector3(3.6, 0.0, -0.2) },
	{ "id": "outpost_ferris_prism", "trainer_key": "n", "label": "Harmonia Accord Prism Lamp", "jukebox_track": "n_battle", "jukebox_label": "N — Hero of Ideals Theme", "color": "#5AE6A0", "pos": Vector3(-5.0, 0.0, 1.1) },
	{ "id": "outpost_kanto_banner", "trainer_key": "blue", "label": "Kanto Champion Pennant", "jukebox_track": "blue_battle", "jukebox_label": "Blue — Kanto Legend Theme", "color": "#D89A48", "pos": Vector3(-3.0, 2.2, -4.84) },
	{ "id": "outpost_dragon_standard", "trainer_key": "lance", "label": "Drakeperch Dragon Standard", "jukebox_track": "lance_battle", "jukebox_label": "Lance — Dragon Master Theme", "color": "#D9383A", "pos": Vector3(3.0, 2.2, -4.84) },
]

var unlocked_decor_ids: Array[String] = []
var unlocked_superboss_decor_ids: Array[String] = []
var unlocked_jukebox_tracks: Array[String] = []
var active_visitor_ids: Array[String] = []
var _decor_meshes: Dictionary = {}
var _superboss_decor_meshes: Dictionary = {}
var _visitor_sprites: Dictionary = {}


func _ready() -> void:
	landmark_id = "basalt_haven_outpost"
	landmark_title = "BASALT HAVEN OUTPOST"
	landmark_subtitle = "PERSONAL CABIN · MILESTONE TROPHIES & GUESTS"
	super._ready()
	sync_milestone_unlocks()


func _build_landmark_geometry() -> void:
	var floor_mat := make_px_mat("res://assets/tiles/bw2/bridge_planks_bw2.png", Color("#7C5636"), Vector3(6.0, 6.0, 1.0), 0.80)
	var wall_mat := make_px_mat("res://assets/tiles/legendary_shrines/pillar_carved_basalt.png", Color("#3E3630"), Vector3(5.0, 2.2, 1.0), 0.86)
	var bronze_mat := make_px_mat("", Color("#A27542"), Vector3.ONE, 0.38, Color(0, 0, 0, 0), 0.0, 0.56)
	var gold_mat := make_px_mat("", Color("#FFD858"), Vector3.ONE, 0.25, Color("#F4A236"), 1.65)
	var red_mat := make_px_mat("", Color("#C84C3E"), Vector3.ONE, 0.82)

	add_plane(stage_root, Vector2(16.0, 13.0), Vector3(0.0, 0.0, -0.5), floor_mat)
	add_box(stage_root, Vector3(14.0, 4.4, 0.6), Vector3(0.0, 2.2, -5.2), wall_mat)

	# Milestone Decor Props (toggled automatically by Paleodex & Crest counts!)
	_decor_meshes["camp_bed"] = add_box(stage_root, Vector3(2.2, 0.52, 1.2), Vector3(-4.2, 0.26, -3.2), red_mat)
	_decor_meshes["kindlony_plush"] = add_box(stage_root, Vector3(1.1, 0.85, 0.7), Vector3(-1.8, 0.42, -4.0), bronze_mat)
	_decor_meshes["fossil_pedestal"] = add_cyl(stage_root, 0.55, 0.65, 1.25, 10, Vector3(1.8, 0.62, -4.0), bronze_mat)
	_decor_meshes["trophy_plaque"] = add_box(stage_root, Vector3(2.4, 1.1, 0.16), Vector3(0.0, 2.4, -4.82), gold_mat)
	_decor_meshes["apex_legend_statue"] = add_cyl(stage_root, 0.48, 0.62, 1.65, 12, Vector3(4.2, 0.82, -3.4), gold_mat)

	# Superboss Commemorative Cabin Decor & Jukebox Unlocks (hidden until each Legend is defeated)
	for sb in SUPERBOSS_OUTPOST_UNLOCKS:
		var uid := str(sb["id"])
		var col := Color(str(sb["color"]))
		var pos: Vector3 = sb["pos"] as Vector3
		var sb_mat := make_px_mat("", col, Vector3.ONE, 0.42, col.lightened(0.15), 0.35, 0.25)
		var prop_node: Node3D
		if uid == "outpost_cynthia_piano":
			prop_node = add_box(stage_root, Vector3(1.15, 0.72, 0.85), pos + Vector3(0.0, 0.36, 0.0), sb_mat)
		elif uid == "outpost_kanto_banner" or uid == "outpost_dragon_standard":
			prop_node = add_box(stage_root, Vector3(0.95, 1.35, 0.10), pos, sb_mat)
		else:
			prop_node = add_cyl(stage_root, 0.32, 0.38, 1.05, 8, pos + Vector3(0.0, 0.52, 0.0), sb_mat)
		prop_node.name = "SuperbossOutpostProp_%s" % uid
		prop_node.visible = false
		_superboss_decor_meshes[uid] = prop_node

	add_omni(stage_root, Vector3(0.0, 2.8, -1.6), Color("#FFD892"), 2.1, 10.5)
	spawn_player_at(Vector3(0.0, 0.0, 2.6), 3)

	_visitor_sprites["prof_ginkgo"] = spawn_character_3d("prof_ginkgo", Vector3(-2.6, 0.0, -0.8), 0, 1.50)
	_visitor_sprites["warden_taro"] = spawn_character_3d("warden_taro", Vector3(2.6, 0.0, -0.8), 0, 1.50)
	_visitor_sprites["rival_vex"] = spawn_character_3d("rival_vex", Vector3(0.0, 0.0, -2.2), 0, 1.50)


func sync_milestone_unlocks() -> Dictionary:
	## Automatically unlocks furniture, fossil mounts & NPC visitors from Paleodex & Apex Crest progress!
	var caught_cnt := 0
	var crest_cnt := 0
	if GameState != null:
		for raw_sp in GameState.paleodex.keys():
			var entry: Variant = GameState.paleodex[raw_sp]
			if entry is Dictionary and bool((entry as Dictionary).get("caught", false)):
				caught_cnt += 1
		crest_cnt = GameState.get_cleared_trials_count()

	unlocked_decor_ids.clear()
	active_visitor_ids.clear()
	for m in MILESTONE_UNLOCKS:
		var ok := caught_cnt >= int(m["dex_req"]) and crest_cnt >= int(m["crest_req"])
		var mid := str(m["id"])
		if ok:
			unlocked_decor_ids.append(mid)
			var vis := str(m["visitor"])
			if not vis.is_empty():
				active_visitor_ids.append(vis)
		if _decor_meshes.has(mid) and is_instance_valid(_decor_meshes[mid]):
			(_decor_meshes[mid] as Node3D).visible = ok

	for v_key in _visitor_sprites.keys():
		if is_instance_valid(_visitor_sprites[v_key]):
			(_visitor_sprites[v_key] as Sprite3D).visible = active_visitor_ids.has(str(v_key))

	# Sync Superboss Decor & Jukebox Unlocks from GameState.defeated_superbosses
	unlocked_superboss_decor_ids.clear()
	unlocked_jukebox_tracks.clear()
	for sb in SUPERBOSS_OUTPOST_UNLOCKS:
		var uid := str(sb["id"])
		var owned := GameState != null and GameState.is_outpost_superboss_unlock_owned(uid)
		if owned:
			unlocked_superboss_decor_ids.append(uid)
			unlocked_jukebox_tracks.append(str(sb["jukebox_track"]))
			if not unlocked_decor_ids.has(uid):
				unlocked_decor_ids.append(uid)
		if _superboss_decor_meshes.has(uid) and is_instance_valid(_superboss_decor_meshes[uid]):
			(_superboss_decor_meshes[uid] as Node3D).visible = owned

	if QuestManager != null:
		QuestManager.set_poi_flag("outpost_unlocked_decor", unlocked_decor_ids.duplicate())
		QuestManager.set_poi_flag("outpost_superboss_decor", unlocked_superboss_decor_ids.duplicate())
		QuestManager.set_poi_flag("outpost_jukebox_tracks", unlocked_jukebox_tracks.duplicate())
		QuestManager.set_poi_flag("outpost_active_visitors", active_visitor_ids.duplicate())
		if unlocked_decor_ids.size() >= 2:
			QuestManager.complete_quest("side_basalt_haven_outpost", false)

	outpost_milestones_synced.emit(unlocked_decor_ids.duplicate(), active_visitor_ids.duplicate())
	return {
		"caught_count": caught_cnt,
		"crest_count": crest_cnt,
		"unlocked_decor": unlocked_decor_ids.duplicate(),
		"superboss_decor": unlocked_superboss_decor_ids.duplicate(),
		"jukebox_tracks": unlocked_jukebox_tracks.duplicate(),
		"visitors": active_visitor_ids.duplicate(),
	}


static func get_superboss_unlock_display_name(unlock_id: String) -> String:
	var norm := unlock_id.strip_edges().to_lower()
	for sb in SUPERBOSS_OUTPOST_UNLOCKS:
		if str(sb["id"]) == norm:
			return "%s + Jukebox" % str(sb["label"])
	return unlock_id.replace("_", " ").capitalize()


func get_visitor_dialogue(visitor_id: String) -> String:
	match visitor_id.strip_edges().to_lower():
		"prof_ginkgo":
			return "Your Outpost is shaping up wonderfully! Those Paleodex entries are rewriting Mesozoic history."
		"warden_taro":
			return "Seeing our Basalt Crest mounted on your cabin wall brings a grin to this old smith's face!"
		"rival_vex":
			return "Not bad for a home base. Don't get too cozy—I'm already scouting the next Trial ahead of you."
		_:
			return "Welcome home to your Basalt Haven Outpost! Rest at the Camp Bed anytime to heal your squad."

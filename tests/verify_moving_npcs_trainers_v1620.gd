extends Node

const OUT_DIR := "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/v163_qc"

var _passed: int = 0
var _failed: int = 0


func _ok(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] ", msg)
	else:
		_failed += 1
		printerr("  [FAIL] ", msg)


func _wait_frames(n: int = 8) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _track_nodes_for_ms(nodes: Array[Node], duration_ms: int) -> Dictionary:
	var stats := {}
	for n in nodes:
		if not is_instance_valid(n):
			continue
		var init_pos: Vector2 = n.position if n is Node2D else Vector2.ZERO
		var init_face: Variant = n.get("current_facing")
		if not (init_face is Vector2):
			init_face = n.get("facing_dir")
		stats[n] = {
			"init_pos": init_pos,
			"max_disp": 0.0,
			"last_face": init_face if init_face is Vector2 else Vector2.DOWN,
			"face_changes": 0,
			"saw_walking": false,
		}
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < duration_ms:
		await get_tree().process_frame
		for n in nodes:
			if not is_instance_valid(n) or not stats.has(n):
				continue
			var st: Dictionary = stats[n]
			if n is Node2D:
				var d := (n as Node2D).position.distance_to(st["init_pos"] as Vector2)
				if d > float(st["max_disp"]):
					st["max_disp"] = d
			var cf: Variant = n.get("current_facing")
			if not (cf is Vector2):
				cf = n.get("facing_dir")
			if cf is Vector2 and (cf as Vector2).distance_to(st["last_face"] as Vector2) > 0.25:
				st["face_changes"] = int(st["face_changes"]) + 1
				st["last_face"] = cf
			var iw: Variant = n.get("is_walking")
			if iw is bool and iw:
				st["saw_walking"] = true
	return stats


func _snap(fname: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(OUT_DIR + "/" + fname)
	_ok(err == OK and img.get_width() == 1152 and img.get_height() == 720, "Saved %s (%dx%d)" % [fname, img.get_width(), img.get_height()])


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	if GameState != null:
		GameState.set_flag("starter_chosen", true, false)
		GameState.trainer_name = "Aurora"
		if GameState.party.is_empty():
			GameState.party.append(GameState.create_creature("pyrodon", 42))
		for tid in ["trial_01_taro", "trial_02_mirei", "trial_03_garrick", "trial_04_soren", "trial_05_yara", "trial_06_cael", "trial_07_orin", "trial_08_draka"]:
			if not GameState.cleared_apex_trials.has(tid):
				GameState.cleared_apex_trials.append(tid)
		GameState.set_flag("epoch_citadel_unlocked", true, false)

	print("=== v1.6.20 LIVE-GPU MOVING TRAINERS & STROLLING NPCS VERIFICATION ===")

	# ------------------------------------------------------------------
	# 1. Route 1 Overworld: Non-Major Trainers + Ambient Trail Botanist
	# ------------------------------------------------------------------
	var r1 := (load("res://scenes/overworld/route_1.tscn") as PackedScene).instantiate()
	add_child(r1)
	await _wait_frames(12)
	var r1_pl := r1.get("player") as Node2D
	if is_instance_valid(r1_pl):
		# Park player safely off to the side so trainers patrol/spin unobstructed
		r1_pl.global_position = Vector2(180.0, 560.0)
	var kian := r1.get_node_or_null("YSortEntities/Route1ScoutKian") as OverworldTrainer
	var mira := r1.get_node_or_null("YSortEntities/Route1RangerMira") as OverworldTrainer
	var rex := r1.get_node_or_null("YSortEntities/Route1FossilHunterRex") as OverworldTrainer
	var clara := r1.get_node_or_null("YSortEntities/Route1TrailBotanist") as DynamicLoreNPC
	_ok(kian != null and not kian.is_major_trainer(), "Route 1 Scout Toby is non-major trainer")
	_ok(mira != null and not mira.is_major_trainer(), "Route 1 Ranger Mira is non-major trainer")
	_ok(rex != null and not rex.is_major_trainer(), "Route 1 Fossil Hunter Rex is non-major trainer")
	_ok(clara != null and clara.has_idle_movement_active(), "Route 1 Trail Botanist Clara has active ambient movement")

	var r1_nodes: Array[Node] = []
	for cand in [kian, mira, rex, clara]:
		if cand != null:
			r1_nodes.append(cand)
	var r1_stats := await _track_nodes_for_ms(r1_nodes, 4800)
	var r1_active_trainers := 0
	var r1_patrol_trainers := 0
	for tr in [kian, mira, rex]:
		if tr == null or not r1_stats.has(tr):
			continue
		var st: Dictionary = r1_stats[tr]
		var moved := float(st["max_disp"]) > 3.0
		var turned := int(st["face_changes"]) >= 1
		print("    Route1 Trainer %s: max_disp=%.1fpx face_changes=%d saw_walk=%s" % [tr.name, float(st["max_disp"]), int(st["face_changes"]), str(st["saw_walking"])])
		if moved or turned:
			r1_active_trainers += 1
		if moved:
			r1_patrol_trainers += 1
		_ok(float(st["max_disp"]) <= tr.patrol_distance_px + 6.0, "%s stays within safe patrol leash (%.1f <= %.1f)" % [tr.name, float(st["max_disp"]), tr.patrol_distance_px + 6.0])
	_ok(r1_active_trainers >= 3, "All 3 Route 1 non-major trainers actively patrol or look around (%d/3)" % r1_active_trainers)
	_ok(r1_patrol_trainers >= 1, "At least 1 Route 1 trainer physically patrols along road (%d)" % r1_patrol_trainers)
	if clara != null and r1_stats.has(clara):
		var cst: Dictionary = r1_stats[clara]
		print("    Route1 NPC Clara: max_disp=%.1fpx face_changes=%d saw_walk=%s" % [float(cst["max_disp"]), int(cst["face_changes"]), str(cst["saw_walking"])])
		_ok(float(cst["max_disp"]) > 2.0 or int(cst["face_changes"]) >= 1, "Route 1 Clara visibly strolls or looks around")

	# Frame a Route 1 patrolling trainer cleanly for visual QC
	var focus_tr: Node2D = kian if (kian != null and float(r1_stats[kian]["max_disp"]) > 3.0) else (mira if (mira != null and float(r1_stats[mira]["max_disp"]) > 3.0) else rex)
	if is_instance_valid(r1_pl) and is_instance_valid(focus_tr):
		r1_pl.global_position = focus_tr.global_position + Vector2(-46.0, 42.0)
	await _wait_frames(14)
	await _snap("v1620_01_route1_trainers_moving.png")
	r1.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 2. Gym #2 (Mirei): Gym Trainers Move/Spin, Lobby Visitor Moves,
	#    while Warden Mirei & Trial Guide Clyde Stay 100% Stationary!
	# ------------------------------------------------------------------
	GameState.active_trial_id = "trial_02_mirei"
	var gym := (load("res://overworld/interiors/trial_arena_interior.tscn") as PackedScene).instantiate()
	add_child(gym)
	await _wait_frames(12)
	var gym_pl := gym.get("player") as Node2D
	if is_instance_valid(gym_pl):
		gym_pl.position = Vector2(0.0, 148.0)

	var gym_trainers: Array[OverworldTrainer] = []
	for ch in gym.find_children("*", "OverworldTrainer", true, false):
		var ot := ch as OverworldTrainer
		if not ot.is_major_trainer():
			gym_trainers.append(ot)
	var warden_nd := gym.find_child("ApexTrialWarden", true, false) as Node2D
	var clyde_nd := gym.get("trial_guide_npc") as Node2D
	if clyde_nd == null:
		clyde_nd = gym.find_child("*Guide*", true, false) as Node2D
	var lobby_vis := gym.find_child("GymLobbyVisitorNPC", true, false) as DynamicLoreNPC
	_ok(warden_nd != null, "Gym #2 Warden Winnie (ApexTrialWarden) present")
	_ok(gym_trainers.size() >= 2, "Gym #2 has %d non-major gym trainers" % gym_trainers.size())
	_ok(clyde_nd != null, "Gym #2 Trial Guide Clyde present")
	_ok(lobby_vis != null and lobby_vis.has_idle_movement_active(), "Gym #2 Lobby Visitor is NOT falsely blocked by Warden name")

	var gym_nodes: Array[Node] = []
	if warden_nd != null:
		gym_nodes.append(warden_nd)
	if clyde_nd != null:
		gym_nodes.append(clyde_nd)
	if lobby_vis != null:
		gym_nodes.append(lobby_vis)
	for gt in gym_trainers:
		gym_nodes.append(gt)

	var gym_stats := await _track_nodes_for_ms(gym_nodes, 4800)
	if warden_nd != null:
		var wst: Dictionary = gym_stats[warden_nd]
		_ok(float(wst["max_disp"]) < 0.1, "Warden Winnie stays 100%% stationary (disp=%.2f)" % float(wst["max_disp"]))
	if clyde_nd != null:
		var clst: Dictionary = gym_stats[clyde_nd]
		_ok(float(clst["max_disp"]) < 0.1, "Trial Guide Clyde stays 100%% stationary (disp=%.2f)" % float(clst["max_disp"]))
	if lobby_vis != null:
		var lvst: Dictionary = gym_stats[lobby_vis]
		print("    Gym #2 Lobby Visitor: max_disp=%.1fpx face_changes=%d saw_walk=%s" % [float(lvst["max_disp"]), int(lvst["face_changes"]), str(lvst["saw_walking"])])
		_ok(float(lvst["max_disp"]) > 2.0 or int(lvst["face_changes"]) >= 1, "Gym #2 Lobby Visitor actively strolls or looks around")

	var gym_patroller := 0
	var gym_spinner := 0
	for gt in gym_trainers:
		var gst: Dictionary = gym_stats[gt]
		print("    Gym #2 Trainer %s: max_disp=%.1fpx face_changes=%d saw_walk=%s" % [gt.name, float(gst["max_disp"]), int(gst["face_changes"]), str(gst["saw_walking"])])
		if float(gst["max_disp"]) > 4.0:
			gym_patroller += 1
		elif int(gst["face_changes"]) >= 1:
			gym_spinner += 1
	_ok(gym_patroller >= 1, "Gym #2 East Trainer patrols safely along aisle (%d)" % gym_patroller)
	_ok(gym_spinner >= 1, "Gym #2 West Trainer rotates classic Pokémon sightline (%d)" % gym_spinner)

	if is_instance_valid(gym_pl):
		gym_pl.position = Vector2(0.0, 26.0)
	await _wait_frames(18)
	await _snap("v1620_02_gym2_trainers_moving.png")
	gym.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 3. Med-Bay & Tech-Mart: Patrons/Shoppers Stroll, Nurse & Clerk Fixed
	# ------------------------------------------------------------------
	GameState.set_last_building_exit("res://scenes/overworld/sparkcrag_city.tscn", Vector2(280, 280), Vector2.DOWN, "sparkcrag_med_bay", false)
	var med := (load("res://overworld/interiors/med_bay_interior.tscn") as PackedScene).instantiate()
	add_child(med)
	await _wait_frames(10)
	var med_patron := med.get_node_or_null("Entities/PresetProps/MedBayPatronNPC")
	var med_wait := med.get_node_or_null("Entities/PresetProps/MedBayWaitingNPC")
	var med_nurse := med.get_node_or_null("Entities/PresetProps/MedBayHealingDesk")
	var med_stats := await _track_nodes_for_ms([med_patron, med_wait, med_nurse], 4600)
	_ok(med_patron != null and float(med_stats[med_patron]["max_disp"]) > 4.0 and bool(med_stats[med_patron]["saw_walking"]), "Med-Bay Patron visibly strolls (disp=%.1fpx)" % float(med_stats[med_patron]["max_disp"]))
	_ok(med_wait != null and int(med_stats[med_wait]["face_changes"]) >= 1 and float(med_stats[med_wait]["max_disp"]) < 0.1, "Med-Bay Waiting Scout looks around cleanly (turns=%d)" % int(med_stats[med_wait]["face_changes"]))
	if med_nurse != null:
		_ok(float(med_stats[med_nurse]["max_disp"]) < 0.1, "Med-Bay Nurse stays stationary")
	med.queue_free()
	await _wait_frames(4)

	GameState.set_last_building_exit("res://scenes/overworld/ochrebasin.tscn", Vector2(280, 280), Vector2.DOWN, "ochrebasin_tech_mart", false)
	var mart := (load("res://overworld/interiors/tech_mart_interior.tscn") as PackedScene).instantiate()
	add_child(mart)
	await _wait_frames(10)
	var m_b1 := mart.get_node_or_null("Entities/PresetProps/MartBrowserNPC")
	var m_b2 := mart.get_node_or_null("Entities/PresetProps/MartSecondShopperNPC")
	var m_clerk := mart.get_node_or_null("Entities/PresetProps/TechMartClerk")
	var mart_stats := await _track_nodes_for_ms([m_b1, m_b2, m_clerk], 4600)
	_ok(m_b1 != null and float(mart_stats[m_b1]["max_disp"]) > 4.0, "Tech-Mart Browser #1 strolls aisle (disp=%.1fpx)" % float(mart_stats[m_b1]["max_disp"]))
	_ok(m_b2 != null and float(mart_stats[m_b2]["max_disp"]) > 4.0, "Tech-Mart Shopper #2 strolls aisle (disp=%.1fpx)" % float(mart_stats[m_b2]["max_disp"]))
	_ok(m_clerk != null and float(mart_stats[m_clerk]["max_disp"]) < 0.1, "Tech-Mart Clerk stays stationary behind counter")
	mart.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 4. Apex Battle Colosseum & Sparkcrag Guildhall
	# ------------------------------------------------------------------
	var col := (load("res://scenes/interiors/ApexBattleColosseum.tscn") as PackedScene).instantiate()
	add_child(col)
	await _wait_frames(10)
	var col_v1 := col.get_node_or_null("YSortEntities/ColosseumAceVesper")
	var col_v2 := col.get_node_or_null("YSortEntities/ColosseumTacticianNia")
	var col_v3 := col.get_node_or_null("YSortEntities/ColosseumRookiePip")
	var col_clerks: Array[Node] = []
	for ch in col.get_node("YSortEntities").get_children():
		if ch.name.to_lower().contains("clerk") or ch.name.to_lower().contains("desk") or ch.name.to_lower().contains("attendant"):
			col_clerks.append(ch)
	var col_track: Array[Node] = [col_v1, col_v2, col_v3]
	col_track.append_array(col_clerks)
	var col_stats := await _track_nodes_for_ms(col_track, 4600)
	_ok(col_v1 != null and float(col_stats[col_v1]["max_disp"]) > 4.0, "Colosseum Ace Vesper strolls (disp=%.1fpx)" % float(col_stats[col_v1]["max_disp"]))
	_ok(col_v2 != null and float(col_stats[col_v2]["max_disp"]) > 4.0, "Colosseum Tactician Nia strolls (disp=%.1fpx)" % float(col_stats[col_v2]["max_disp"]))
	_ok(col_v3 != null and float(col_stats[col_v3]["max_disp"]) > 4.0, "Colosseum Fan Pip strolls (disp=%.1fpx)" % float(col_stats[col_v3]["max_disp"]))
	for ck in col_clerks:
		_ok(float(col_stats[ck]["max_disp"]) < 0.1, "Colosseum Desk Clerk %s stays stationary" % ck.name)
	await _snap("v1620_03_colosseum_strolling.png")
	col.queue_free()
	await _wait_frames(4)

	var guild := (load("res://scenes/interiors/SparkcragGuildhall.tscn") as PackedScene).instantiate()
	add_child(guild)
	await _wait_frames(10)
	var g_v1 := guild.get_node_or_null("YSortEntities/GuildVisitorMilo")
	var g_v2 := guild.get_node_or_null("YSortEntities/GuildScholarNia")
	var guild_stats := await _track_nodes_for_ms([g_v1, g_v2], 4600)
	_ok(g_v1 != null and float(guild_stats[g_v1]["max_disp"]) > 4.0, "Guildhall Apprentice Milo strolls (disp=%.1fpx)" % float(guild_stats[g_v1]["max_disp"]))
	_ok(g_v2 != null and float(guild_stats[g_v2]["max_disp"]) > 4.0, "Guildhall Scholar Nia strolls (disp=%.1fpx)" % float(guild_stats[g_v2]["max_disp"]))
	guild.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 5. The Amber Arcade & Battle Dojo
	# ------------------------------------------------------------------
	var arc := (load("res://overworld/amber_arcade_interior.tscn") as PackedScene).instantiate()
	add_child(arc)
	await _wait_frames(10)
	var a_p1 := arc.get_node_or_null("Entities/ArcadeProps/ArcadePatronRico") as DynamicLoreNPC
	var a_p2 := arc.get_node_or_null("Entities/ArcadeProps/ArcadePatronMina") as DynamicLoreNPC
	var a_p3 := arc.get_node_or_null("Entities/ArcadeProps/ArcadePatronTobi") as DynamicLoreNPC
	var arc_stats := await _track_nodes_for_ms([a_p1, a_p2, a_p3], 4600)
	var arc_moving := 0
	for ap in [a_p1, a_p2, a_p3]:
		if ap != null and arc_stats.has(ap):
			var ast: Dictionary = arc_stats[ap]
			print("    Arcade %s: max_disp=%.1fpx face_changes=%d saw_walk=%s" % [ap.name, float(ast["max_disp"]), int(ast["face_changes"]), str(ast["saw_walking"])])
			if float(ast["max_disp"]) > 2.0 or int(ast["face_changes"]) >= 1:
				arc_moving += 1
	_ok(arc_moving >= 3, "All 3 Amber Arcade patrons actively stroll or look around (%d/3)" % arc_moving)
	await _snap("v1620_04_arcade_strolling.png")
	arc.queue_free()
	await _wait_frames(4)

	var dojo := (load("res://overworld/interiors/battle_dojo_interior.tscn") as PackedScene).instantiate()
	add_child(dojo)
	await _wait_frames(10)
	var d_ren := dojo.find_child("DojoApprenticeRen", true, false)
	var d_kira := dojo.find_child("DojoApprenticeKira", true, false)
	var d_kenji := dojo.find_child("DojoMasterKenji", true, false)
	var dojo_stats := await _track_nodes_for_ms([d_ren, d_kira, d_kenji], 4600)
	_ok(d_ren != null and float(dojo_stats[d_ren]["max_disp"]) > 4.0, "Battle Dojo Apprentice Ren paces tatami (disp=%.1fpx)" % float(dojo_stats[d_ren]["max_disp"]))
	_ok(d_kira != null and float(dojo_stats[d_kira]["max_disp"]) > 4.0, "Battle Dojo Apprentice Kira paces tatami (disp=%.1fpx)" % float(dojo_stats[d_kira]["max_disp"]))
	if d_kenji != null:
		_ok(float(dojo_stats[d_kenji]["max_disp"]) < 0.1, "Dojo Master Kenji stays stationary on Honor Dais")
	dojo.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 6. Epoch Citadel Hub & Geyserwind Hall: Major NPCs Stay Stationary!
	# ------------------------------------------------------------------
	var hub := (load("res://overworld/epoch_citadel_hub.tscn") as PackedScene).instantiate()
	add_child(hub)
	await _wait_frames(10)
	var h_gw := hub.get_node_or_null("Entities/CitadelPlaza/CitadelHonorGuardWest") as DynamicLoreNPC
	var h_ge := hub.get_node_or_null("Entities/CitadelPlaza/CitadelHonorGuardEast") as DynamicLoreNPC
	var h_bram := hub.get_node_or_null("Entities/CitadelPlaza/CitadelChallengerBram") as DynamicLoreNPC
	var h_tessa := hub.get_node_or_null("Entities/CitadelPlaza/CitadelScoutTessa") as DynamicLoreNPC
	_ok(h_gw != null and not h_gw.has_idle_movement_active(), "Citadel Honor Guard West stays stationary")
	_ok(h_ge != null and not h_ge.has_idle_movement_active(), "Citadel Honor Guard East stays stationary")
	_ok(h_bram != null and h_bram.has_idle_movement_active(), "Citadel Challenger Bram has active ambient movement")
	_ok(h_tessa != null and h_tessa.has_idle_movement_active(), "Citadel Scout Tessa has active ambient movement")
	var hub_stats := await _track_nodes_for_ms([h_gw, h_ge, h_bram, h_tessa], 4600)
	_ok(float(hub_stats[h_gw]["max_disp"]) < 0.1 and float(hub_stats[h_ge]["max_disp"]) < 0.1, "Both Citadel Honor Guards move 0.0px")
	_ok((float(hub_stats[h_bram]["max_disp"]) > 2.0 or int(hub_stats[h_bram]["face_changes"]) >= 1) and (float(hub_stats[h_tessa]["max_disp"]) > 2.0 or int(hub_stats[h_tessa]["face_changes"]) >= 1), "Citadel Challengers Bram & Tessa stroll or look around")
	hub.queue_free()
	await _wait_frames(4)

	var gw := (load("res://scenes/overworld/geyserwind_hall.tscn") as PackedScene).instantiate()
	add_child(gw)
	await _wait_frames(10)
	var herald := gw.get_node_or_null("YSortEntities/WorldhearthHerald") as DynamicLoreNPC
	_ok(herald != null and not herald.has_idle_movement_active(), "Grand Herald Aurel stays stationary")
	gw.queue_free()
	await _wait_frames(4)

	print("=== v1.6.20 MOVING NPCS & TRAINERS RESULT: %d PASSED / %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

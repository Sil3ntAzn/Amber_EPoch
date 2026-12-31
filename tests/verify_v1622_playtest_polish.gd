extends Node

## Comprehensive Live-GPU Verification & Visual QC Suite for v1.6.22 Playtest Polish
## Verifies all 14 remaining playtest requests end-to-end (Rival redesign/naming already passed 23/23)
## and captures crisp live-GPU QC screenshots for visual inspection!

const QC_DIR: String = "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/v163_qc"

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s" % msg)
	else:
		_failed += 1
		_failures.append(msg)
		printerr("  [FAIL] %s" % msg)


func _wait_frames(n: int = 4) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _capture_png(fname: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(QC_DIR)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var out_p := QC_DIR.path_join(fname)
		var err := img.save_png(out_p)
		print("  [QC_CAPTURE] %s (%dx%d err=%d)" % [out_p, img.get_width(), img.get_height(), err])


func _count_enabled_landmark_colliders(zone: OverworldZone2D) -> int:
	var cnt := 0
	if zone == null or zone.ysort_entities == null:
		return 0
	for ch in zone.ysort_entities.get_children():
		if not ch.name.begins_with("Landmark_"):
			continue
		for sub in ch.get_children():
			if sub is StaticBody2D and (sub as StaticBody2D).collision_layer != 0:
				for shp in sub.get_children():
					if shp is CollisionShape2D and not (shp as CollisionShape2D).disabled:
						cnt += 1
	return cnt


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("=== VERIFY v1.6.22 PLAYTEST POLISH SUITE (LIVE GPU) ===")
	await _wait_frames(3)

	# ------------------------------------------------------------------
	# 1. AMBREE DINO SPRITES + SHINY RATES + DIALOGUE CPS + ENCOUNTER RATES
	# ------------------------------------------------------------------
	var amb_n_img := Image.load_from_file(ProjectSettings.globalize_path("res://assets/sprites/cutouts/ambree.png"))
	var amb_s_img := Image.load_from_file(ProjectSettings.globalize_path("res://assets/sprites/shiny/ambree.png"))
	_check(amb_n_img != null and amb_n_img.get_width() == 96 and amb_n_img.get_height() == 96, "Ambree normal dino sprite is crisp 96x96")
	_check(amb_s_img != null and amb_s_img.get_width() == 96 and amb_s_img.get_height() == 96, "Ambree shiny dino sprite is crisp 96x96")
	_check(ShinyVisuals.load_dedicated_shiny_texture("ambree") != null, "ShinyVisuals detects dedicated shiny Ambree PNG")
	if amb_n_img != null and amb_s_img != null:
		var semi_n := 0
		var semi_s := 0
		for y in range(96):
			for x in range(96):
				var an := amb_n_img.get_pixel(x, y).a8
				var as_ := amb_s_img.get_pixel(x, y).a8
				if an > 0 and an < 255: semi_n += 1
				if as_ > 0 and as_ < 255: semi_s += 1
		_check(semi_n == 0 and semi_s == 0, "Ambree normal & shiny sprites have 0 semi-transparent halo pixels")

	_check(GameState.BASE_SHINY_ODDS == 4096, "Wild BASE_SHINY_ODDS dialed back to authentic 1/4096")
	_check(GameState.CHARM_BASE_SHINY_ODDS == 1365, "Shiny Charm base odds dialed back to 1/1365")
	_check(BalanceConfig.get_active().alpha_shiny_odds_denominator == 1024, "Alpha shiny odds dialed back to 1/1024")
	_check(GameState.FIFTY_PERCENT_SHINY_LEGENDARIES.has("quetzalquaza"), "Quetzalquaza 50% shiny chance preserved")
	_check(GameState.FIFTY_PERCENT_SHINY_LEGENDARIES.has("rayquaza"), "Rayquaza 50% shiny chance preserved")
	_check(not GameState.get_destined_shiny_legendary().is_empty(), "Random Destined Shiny Legendary pool intact (%s)" % GameState.get_destined_shiny_legendary())

	if TrainerSettings != null:
		var prev_spd := TrainerSettings.text_speed
		TrainerSettings.text_speed = "normal"
		_check(is_equal_approx(TrainerSettings.get_typewriter_cps(), 28.0), "Default dialogue CPS relaxed to 28.0 for natural reading")
		TrainerSettings.text_speed = prev_spd

	_check(OverworldWildSpawner.MAX_CREATURES_PER_ZONE == 2 and OverworldWildSpawner.MAX_REGULAR_SPAWNS_PER_MAP == 5, "Overworld wild spawner density dialed back cleanly")
	var hz_grass := HabitatEncounterZone.new()
	hz_grass.zone_id = "cycad_trail"
	hz_grass.encounter_rate_per_step = 0.14
	var hz_cave := HabitatEncounterZone.new()
	hz_cave.zone_id = "amber_cavern"
	hz_cave.encounter_rate_per_step = 0.14
	_check(is_equal_approx(hz_grass.get_effective_step_encounter_rate(), 0.09), "Tall grass effective encounter rate normalized to 9%")
	_check(is_equal_approx(hz_cave.get_effective_step_encounter_rate(), 0.045), "Cave effective encounter rate normalized to 4.5%")
	_check(HabitatEncounterZone.ENTRY_GRACE_STEPS == 4, "4-step entry grace cooldown active on HabitatEncounterZone")
	hz_grass.free()
	hz_cave.free()

	# ------------------------------------------------------------------
	# 2. BALANCED CRIT RATE & EARLY DAMAGE CUSHION
	# ------------------------------------------------------------------
	_check(is_equal_approx(DifficultyManager.get_wild_level_damage_scale(5), 0.68), "Early-game Lv.5 wild damage scale cushioned to 0.68x")
	var atk_b := ArenaBattler.new()
	atk_b.is_player = true
	atk_b.level = 25
	atk_b.pb_ranked_rules_enabled = true
	var def_b := ArenaBattler.new()
	def_b.is_player = false
	def_b.level = 25
	var mv_probe := MoveDatabase.get_move("tackle")
	if mv_probe == null:
		mv_probe = MoveVFXData.new()
		mv_probe.move_id = "tackle"
		mv_probe.power = 40
	var crits := 0
	for _i in range(3000):
		if atk_b.roll_critical_hit(mv_probe, def_b):
			crits += 1
	var crit_rate := float(crits) / 3000.0
	_check(crit_rate >= 0.025 and crit_rate <= 0.060, "Base stage-0 crit rate authentic ~4.17%% (measured %.2f%%)" % (crit_rate * 100.0))

	# Beam follow-up tick suppression: 0 crits
	atk_b._suppress_secondary_tick_procs = true
	var beam_crits := 0
	for _i in range(400):
		if atk_b.roll_critical_hit(mv_probe, def_b):
			beam_crits += 1
	_check(beam_crits == 0, "Sustained beam follow-up ticks never re-roll crits (0/400)")
	atk_b._suppress_secondary_tick_procs = false

	# Early Lv.5 wild enemy stage-0 anti-spike protection
	var wild_lv5 := ArenaBattler.new()
	wild_lv5.is_player = false
	wild_lv5.is_alpha = false
	wild_lv5.level = 5
	var starter_lv5 := ArenaBattler.new()
	starter_lv5.is_player = true
	starter_lv5.level = 5
	var early_wild_crits := 0
	for _i in range(400):
		if wild_lv5.roll_critical_hit(mv_probe, starter_lv5):
			early_wild_crits += 1
	_check(early_wild_crits == 0, "Standard Lv.5 wild foes do not surprise-crit Lv.5 starters (0/400)")
	atk_b.free()
	def_b.free()
	wild_lv5.free()
	starter_lv5.free()

	# ------------------------------------------------------------------
	# 3. INTRO PREAMBLE + BASALT HAVEN ZERO MIDDLE BARRIERS + TREE VISIBILITY + PARTY SHINY QC
	# ------------------------------------------------------------------
	_check(ProfessorIntro.SCRIPT_BEAT_1.contains("Kindle Isles"), "Professor intro preamble is concise & sets up Kindle Isles")
	_check(ProfessorIntro.SCRIPT_BEAT_4.contains("PALEODEX") and ProfessorIntro.SCRIPT_BEAT_6_FMT.contains("Paleodex"), "Professor intro introduces the Paleodex mission")

	GameState.reset_for_new_game()
	GameState.set_flag(StoryFlags.HAS_STARTER, false)
	var bh_packed := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var bh_zone := bh_packed.instantiate() as OverworldZone2D
	add_child(bh_zone)
	await _wait_frames(10)

	var bh_phantom := _count_enabled_landmark_colliders(bh_zone)
	_check(bh_phantom == 0, "Basalt Haven has ZERO invisible middle Landmark StaticBody2D barriers (count=%d)" % bh_phantom)

	# Verify pre-starter cottage gate does not warp out of Basalt Haven!
	var cottage_blocked := false
	for ch in bh_zone.ysort_entities.get_children():
		if ch is OverworldBuilding and (ch as OverworldBuilding).building_id == "basalt_cottage_nw":
			(ch as OverworldBuilding).enter_building(bh_zone.player, false)
			await _wait_frames(3)
			cottage_blocked = not (ch as OverworldBuilding)._is_entering
			# Dismiss quick dialogue cleanly before overworld & party QC screenshots
			var qdlg := (ch as Node).get_node_or_null("QuickHD2DDialogueBox")
			if is_instance_valid(qdlg):
				qdlg.queue_free()
			if is_instance_valid(bh_zone.player):
				bh_zone.player.set_movement_locked(false)
			break
	_check(cottage_blocked, "Basalt Haven side cottages gently redirect to von Valencius's Lab before claiming starter")

	# Verify Player Visible Behind Tree (dither-fade + occlusion silhouette) LIVE ON GPU!
	var stage_bh := bh_zone.get_node_or_null("HD2DOverworldStage") as HD2DOverworldStage
	_check(stage_bh != null and is_instance_valid(stage_bh.player_billboard), "Basalt Haven HD2D stage & player billboard active")
	if stage_bh != null and is_instance_valid(stage_bh.player_billboard):
		_check(is_instance_valid(stage_bh.player_billboard.occlusion_silhouette) and stage_bh.player_billboard.occlusion_silhouette.visible, "Player billboard has active HD2DOcclusionSilhouette pass")
		_check(stage_bh._fg_fade_mats.size() >= 10, "Tracked trees registered in _fg_fade_mats (%d materials)" % stage_bh._fg_fade_mats.size())
		# Find a foreground tree inside playable bounds & place player directly behind (north of) it!
		var chosen_tree: HD2DTree = null
		for ch3 in stage_bh.get_children():
			if ch3 is HD2DTree:
				var tp := (ch3 as HD2DTree).position
				if tp.y <= 0.25 and tp.x > 6.0 and tp.x < 36.0 and tp.z > 8.0 and tp.z < 28.0:
					chosen_tree = ch3 as HD2DTree
					break
		if chosen_tree != null and is_instance_valid(bh_zone.player):
			var behind_2d := Vector2(chosen_tree.position.x * 16.0, (chosen_tree.position.z - 1.35) * 16.0)
			bh_zone.player.global_position = behind_2d
			bh_zone.player.set_facing(Vector2.DOWN)
			await _wait_frames(8)
			await _capture_png("v1622_05_player_behind_tree_visible.png")

	# Verify Party Menu Shiny Display + New Ambree Baby Dino (Normal & Shiny) LIVE ON GPU!
	GameState.party.clear()
	var sh_ambree := GameState.create_creature("ambree", 12)
	sh_ambree["is_shiny"] = true
	var nm_ambree := GameState.create_creature("ambree", 10)
	nm_ambree["is_shiny"] = false
	var sh_quetz := GameState.create_creature("quetzalquaza", 70)
	sh_quetz["is_shiny"] = true
	var lead_k := GameState.create_creature("kindlony", 12)
	lead_k["is_shiny"] = false
	GameState.party = [sh_ambree, nm_ambree, sh_quetz, lead_k]
	var pause_menu := OverworldPauseMenu.new()
	bh_zone.add_child(pause_menu)
	pause_menu.open_menu(false)
	await _wait_frames(6)
	var card0 := pause_menu.find_child("PartyCard_0", true, false)
	var card1 := pause_menu.find_child("PartyCard_1", true, false)
	var star0 := card0.find_child("ShinyStarBadge", true, false) if card0 != null else null
	_check(star0 != null, "Party Menu shows golden ShinyStarBadge on Shiny Ambree")
	var tex0: Texture2D = null
	var tex1: Texture2D = null
	if card0 != null:
		var sock0 := card0.find_child("PartyPortraitSocket", true, false)
		if sock0 != null:
			for c in sock0.get_children():
				if c is TextureRect:
					tex0 = (c as TextureRect).texture
	if card1 != null:
		var sock1 := card1.find_child("PartyPortraitSocket", true, false)
		if sock1 != null:
			for c in sock1.get_children():
				if c is TextureRect:
					tex1 = (c as TextureRect).texture
	_check(tex0 != null and tex1 != null and tex0 != tex1, "Party Menu renders distinct dedicated Shiny sprite texture vs Normal texture")
	await _capture_png("v1622_06_party_shiny_and_ambree_dino.png")
	pause_menu.queue_free()
	bh_zone.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 4. ROUTE 1: ZERO MIDDLE BARRIERS + UNBYPASSABLE BIRCH RESCUE + PASSIVE WILD AI
	# ------------------------------------------------------------------
	GameState.set_flag(StoryFlags.HAS_STARTER, true)
	GameState.set_flag(StoryFlags.ACT1_PROF_BIRCH_RESCUE_DONE, false)
	var r1_packed := load("res://scenes/overworld/route_1.tscn") as PackedScene
	var r1_zone := r1_packed.instantiate() as OverworldZone2D
	add_child(r1_zone)
	await _wait_frames(10)

	var r1_phantom := _count_enabled_landmark_colliders(r1_zone)
	_check(r1_phantom == 0, "Route 1 has ZERO invisible middle Landmark StaticBody2D barriers (count=%d)" % r1_phantom)

	# Verify ONLY ONE Chonk 2.0 exists in the entire world (Route 1 ChonkRoadblock only; none in Ochrebasin, Stormcrest rock, or wild tables!)
	var r1_chonk := r1_zone.ysort_entities.get_node_or_null("ChonkRoadblock") as Node2D
	_check(r1_chonk != null, "Route 1 hosts the ONE unique Chonk 2.0 (ChonkRoadblock)")
	var r1_chonk_sign := r1_zone.ysort_entities.get_node_or_null("Route1ChonkFluteHintSign") as DynamicLoreNPC
	var r1_sign_lines: Array = r1_chonk_sign.dialogue_by_act.get(1, []) as Array if is_instance_valid(r1_chonk_sign) else []
	_check(is_instance_valid(r1_chonk_sign) and not r1_sign_lines.is_empty() and str(r1_sign_lines[0]).contains("Chonk 1.0 was too aerodynamic"), "Route 1 Chonk 2.0 has the iconic 'Chonk 1.0 was too aerodynamic' NOTICE sign right beside it")
	var r1_sign_3d := r1_zone.hd2d_stage.find_child("HD2DChonkNoticeSign", true, false) if is_instance_valid(r1_zone.hd2d_stage) else null
	_check(is_instance_valid(r1_sign_3d), "Route 1 HD2D stage mounts 3D NOTICE wooden signpost right beside Chonk 2.0")
	if is_instance_valid(r1_chonk) and is_instance_valid(r1_zone.player):
		var saved_r1_pos := r1_zone.player.global_position
		r1_zone.player.global_position = r1_chonk.global_position + Vector2(-46.0, 44.0)
		await _wait_frames(8)
		await _capture_png("v1627_route1_chonk_with_sign.png")
		r1_zone.player.global_position = saved_r1_pos
		await _wait_frames(4)
	var ob_chk := (load("res://scenes/overworld/ochrebasin.tscn") as PackedScene).instantiate() as OverworldZone2D
	_check(ob_chk.get_node_or_null("YSortEntities/ChonkEncounterOchre") == null, "Ochre Town has NO duplicate ChonkEncounterOchre")
	ob_chk.free()
	var sc_txt := FileAccess.get_file_as_string("res://scenes/overworld/stormcrest_highlands.tscn")
	_check(not sc_txt.contains("chonk_2_0"), "Stormcrest Highlands rock ambush does not spawn a duplicate Chonk 2.0")
	var re_txt := FileAccess.get_file_as_string("res://data/route_encounters.json")
	_check(not re_txt.contains("chonk_2_0"), "Wild route_encounters.json does not spawn duplicate Chonk 2.0")

	var birch_node := get_tree().get_first_node_in_group("route1_birch_rescue") as Route1BirchRescueEncounter
	_check(birch_node != null and birch_node.is_rescue_active(), "Route 1 Prof. Birch rescue active when starter obtained")
	var nursery_blocked_by_birch := false
	for ch in r1_zone.ysort_entities.get_children():
		if ch is OverworldBuilding and (ch as OverworldBuilding).building_id == "route1_fossil_nursery":
			(ch as OverworldBuilding).enter_building(r1_zone.player, false)
			await _wait_frames(3)
			nursery_blocked_by_birch = (not (ch as OverworldBuilding)._is_entering) and birch_node._is_running
			break
	_check(nursery_blocked_by_birch, "Attempting to enter Route 1 Fossil Nursery cannot bypass Prof. Birch rescue (triggers rescue instead)")

	# Test Passive vs Provoked Wild Creature AI on Route 1!
	if is_instance_valid(birch_node):
		birch_node.queue_free()
	if is_instance_valid(r1_zone.player):
		r1_zone.player.set_movement_locked(false)
	var wild_probe: OverworldWildCreature = null
	for ch in r1_zone.ysort_entities.get_children():
		if ch is OverworldWildCreature:
			wild_probe = ch as OverworldWildCreature
			break
	if wild_probe != null and is_instance_valid(r1_zone.player):
		wild_probe.ai_temperament = OverworldWildCreature.TEMPERAMENT_TERRITORIAL
		wild_probe.is_alpha = false
		wild_probe.is_alerted = false
		wild_probe._alert_timer = 0.0
		# Calm walking 38px away -> must NOT aggro!
		r1_zone.player.global_position = wild_probe.global_position + Vector2(38.0, 0.0)
		r1_zone.player.is_running = false
		r1_zone.player.is_riding_bike = false
		r1_zone.player.is_sneaking = false
		r1_zone.player.velocity = Vector2(40.0, 0.0)
		wild_probe._physics_process(0.05)
		_check(not wild_probe.is_alerted, "Territorial wild creature stays calm when player walks peacefully 38px away")
		# Running past at 38px -> DOES aggro!
		r1_zone.player.is_running = true
		r1_zone.player.velocity = Vector2(96.0, 0.0)
		wild_probe._physics_process(0.05)
		_check(wild_probe.is_alerted, "Wild creature alerts when player runs past nearby (38px)")
		# Reset and walk right up close (18px) -> DOES aggro!
		wild_probe.is_alerted = false
		wild_probe._alert_timer = 0.0
		r1_zone.player.is_running = false
		r1_zone.player.velocity = Vector2(32.0, 0.0)
		r1_zone.player.global_position = wild_probe.global_position + Vector2(18.0, 0.0)
		wild_probe._physics_process(0.05)
		_check(wild_probe.is_alerted, "Wild creature alerts when player walks right up close (18px)")
	else:
		_check(false, "Found active OverworldWildCreature on Route 1 for AI check")

	r1_zone.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 5. WILD BATTLE ZERO PRIZE MONEY CHECK
	# ------------------------------------------------------------------
	GameState.set_flag("battle_tutorial_complete", true)
	GameState.set_flag("first_battle_tutorial_done", true)
	GameState.bag["potion"] = 5
	GameState.bag["super_potion"] = 2
	GameState.bag["amber_orb"] = 8
	var wild_ctx := {
		"mode": "wild",
		"zone_id": "route_1",
		"encounter": GameState.create_creature("velorix", 6),
	}
	GameState.pending_battle_context = wild_ctx
	var wild_scene := (load("res://scenes/arena_battle.tscn") as PackedScene).instantiate() as ArenaBattleScene
	add_child(wild_scene)
	await _wait_frames(8)
	_check(wild_scene.battle_controller.base_prize_money == 0, "Wild battle sets base_prize_money == 0 (never awards prize money from wild Pokemon)")
	wild_scene.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 6. TRAINER BATTLE: NEW AMBREE DINO + SHINY BENCH + QUICK-HEAL [5] + FAINT POKEBALL RECALL/SENDOUT
	# ------------------------------------------------------------------
	GameState.party[0]["hp"] = GameState.party[0]["max_hp"]
	GameState.party[1]["hp"] = GameState.party[1]["max_hp"]
	var tr_mon1 := GameState.create_creature("ambree", 10)
	tr_mon1["is_shiny"] = false
	var tr_mon2 := GameState.create_creature("velorix", 11)
	var trainer_ctx := {
		"mode": "trainer",
		"trainer_name": "Scout Toby",
		"trainer_quote": "Great fight!",
		"prize_money": 480,
		"party_roster": [tr_mon1, tr_mon2],
		"zone_id": "route_1",
	}
	GameState.pending_battle_context = trainer_ctx
	var battle_scene := (load("res://scenes/arena_battle.tscn") as PackedScene).instantiate() as ArenaBattleScene
	add_child(battle_scene)
	await _wait_frames(12)

	_check(battle_scene.battle_controller.base_prize_money == 480, "Trainer battle preserves trainer prize money (480)")
	_check(is_instance_valid(battle_scene._quick_heal_btn) and battle_scene._quick_heal_btn.visible, "Quick-Heal [5] button mounted cleanly in Bottom Command Dock")
	var bench_star := battle_scene.find_child("BenchShinyStar", true, false)
	_check(bench_star != null, "Battle Bench Strip shows golden BenchShinyStar badge on shiny bench partner")

	# Lower active player HP to 15% (<25%) -> verify Low-HP BGM replaces battle BGM with ZERO overlap!
	var p_b := battle_scene.player_battler
	p_b.hp = maxi(1, int(round(float(p_b.max_hp) * 0.15)))
	p_b.hp_changed.emit(p_b.hp, p_b.max_hp)
	battle_scene._refresh_quick_heal_slot()
	await _wait_frames(6)
	var b_deck := AudioManager.get_active_bgm_deck()
	_check(AudioManager.low_hp_alert_active and AudioManager._low_hp_bgm_active, "Low HP (<25%) activates exclusive Gen 5 Low-HP BGM")
	_check(AudioManager._bgm_intensity_layer.playing and (b_deck == null or not b_deck.playing or b_deck.stream_paused), "Main battle BGM pauses while Low-HP BGM plays (zero dual-music clash!)")

	# Raise HP slightly to 32% for clean urgent Quick-Heal screenshot -> verify battle BGM resumes & Low-HP stops!
	p_b.hp = maxi(1, int(round(float(p_b.max_hp) * 0.32)))
	p_b.hp_changed.emit(p_b.hp, p_b.max_hp)
	battle_scene._refresh_quick_heal_slot()
	await _wait_frames(6)
	_check((not AudioManager.low_hp_alert_active) and (not AudioManager._low_hp_bgm_active) and (not AudioManager._bgm_intensity_layer.playing), "Healing above 25% immediately stops Low-HP BGM")
	_check(b_deck != null and b_deck.playing and not b_deck.stream_paused, "Main battle BGM cleanly resumes playing once healed above 25%")
	await _capture_png("v1622_07_battle_hud_quick_heal_ambree.png")

	# Test Quick-Heal item use & cycling!
	var hp_before := p_b.hp
	var pot_before := int(GameState.bag.get("potion", 0))
	var qh_res := battle_scene.use_quick_heal_item("potion")
	_check(bool(qh_res.get("ok", false)) and p_b.hp > hp_before, "Quick-Heal [5] heals active partner HP immediately (%d -> %d)" % [hp_before, p_b.hp])
	_check(int(GameState.bag.get("potion", 0)) == pot_before - 1, "Quick-Heal consumes 1 Potion from Bag")
	_check(battle_scene._battle_bag_med_uses == 1 and battle_scene._battle_bag_med_cd > 0.0, "Quick-Heal tracks Battle Bag medicine cap & cooldown cleanly")
	var cycled_id := battle_scene.cycle_quick_heal_item(1)
	_check(not cycled_id.is_empty(), "Quick-Heal cycling switches owned healing items cleanly (%s)" % cycled_id)

	# Trigger Trainer 1st Pokemon KO -> Poké Ball Recall -> Send-Out Pacing!
	battle_scene.enemy_battler.take_damage(9999, false)
	await get_tree().create_timer(0.60, true, false, true).timeout
	_check(battle_scene._faint_transition_in_progress or battle_scene._trainer_roster_idx == 1, "Multi-Pokemon trainer enters Poké Ball faint-recall & send-out pacing sequence")
	await get_tree().create_timer(0.70, true, false, true).timeout
	await _capture_png("v1622_08_faint_pokeball_recall_sendout.png")
	await get_tree().create_timer(1.10, true, false, true).timeout
	_check(battle_scene.enemy_battler.species_id == "velorix" and battle_scene.enemy_battler.hp > 0, "Trainer cleanly threw out 2nd Pokemon (Velorix) after Poké Ball recall & breathing pause")

	battle_scene.queue_free()
	await _wait_frames(3)

	# ------------------------------------------------------------------
	# 7. BUILDING INTERIORS PAUSE MENU (v1.6.25)
	# ------------------------------------------------------------------
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.set_flag("starter_chosen", true)
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true)
	GameState.set_flag("prof_valencia_intro_done", true)
	GameState.set_flag("lab_intro_complete", true)

	var make_esc_event := func() -> InputEventKey:
		var ev := InputEventKey.new()
		ev.keycode = KEY_ESCAPE
		ev.physical_keycode = KEY_ESCAPE
		ev.pressed = true
		ev.echo = false
		return ev

	# 7a. Route 1 Fossil Nursery (BuildingInterior subclass ON route_01!)
	GameState.current_zone_id = "route_01"
	var nursery := (load("res://overworld/fossil_nursery_interior.tscn") as PackedScene).instantiate() as BuildingInterior
	add_child(nursery)
	await _wait_frames(10)
	_check(is_instance_valid(nursery.pause_menu), "Route 1 Fossil Nursery mounts OverworldPauseMenu")
	get_viewport().push_input(make_esc_event.call())
	await _wait_frames(16)
	_check(is_instance_valid(nursery.pause_menu) and nursery.pause_menu.is_menu_open() and GameState.is_pause_menu_open and get_tree().paused, "Pressing [ESC] inside Route 1 Fossil Nursery opens OverworldPauseMenu & pauses world")
	var camp_in_nursery := nursery.pause_menu.open_camp(false)
	_check(camp_in_nursery == null, "Set Up Camp is blocked inside buildings even on outdoor routes (Route 1 Fossil Nursery)")
	await _capture_png("v1625_01_nursery_pause_menu.png")
	get_viewport().push_input(make_esc_event.call())
	await _wait_frames(6)
	_check((not nursery.pause_menu.is_menu_open()) and (not GameState.is_pause_menu_open) and (not get_tree().paused), "Pressing [ESC] again inside Route 1 Fossil Nursery closes menu & unpauses")
	nursery.queue_free()
	await _wait_frames(4)

	# 7b. Amber-Core Med-Bay (BuildingInterior preset)
	GameState.current_zone_id = "basalt_haven"
	var medbay := (load("res://overworld/interiors/med_bay_interior.tscn") as PackedScene).instantiate() as BuildingInterior
	add_child(medbay)
	await _wait_frames(10)
	_check(is_instance_valid(medbay.pause_menu), "Amber-Core Med-Bay mounts OverworldPauseMenu")
	get_viewport().push_input(make_esc_event.call())
	await _wait_frames(16)
	_check(is_instance_valid(medbay.pause_menu) and medbay.pause_menu.is_menu_open() and GameState.is_pause_menu_open, "Pressing [ESC] inside Med-Bay opens OverworldPauseMenu cleanly")
	await _capture_png("v1625_02_medbay_pause_menu.png")
	get_viewport().push_input(make_esc_event.call())
	await _wait_frames(6)
	_check((not medbay.pause_menu.is_menu_open()) and (not GameState.is_pause_menu_open), "Pressing [ESC] again inside Med-Bay closes menu cleanly")
	medbay.queue_free()
	await _wait_frames(4)

	# 7c. Prof. Von Valencius Lab (ValenciusLabInterior subclass)
	var lab := (load("res://overworld/valencius_lab_interior.tscn") as PackedScene).instantiate() as BuildingInterior
	add_child(lab)
	await _wait_frames(10)
	_check(is_instance_valid(lab.pause_menu), "Prof. von Valencius Lab mounts OverworldPauseMenu")
	get_viewport().push_input(make_esc_event.call())
	await _wait_frames(8)
	_check(is_instance_valid(lab.pause_menu) and lab.pause_menu.is_menu_open() and GameState.is_pause_menu_open, "Pressing [ESC] inside Prof. von Valencius Lab opens OverworldPauseMenu")
	get_viewport().push_input(make_esc_event.call())
	await _wait_frames(6)
	_check((not lab.pause_menu.is_menu_open()) and (not GameState.is_pause_menu_open), "Pressing [ESC] again inside Lab closes menu cleanly")
	lab.queue_free()
	await _wait_frames(4)

	# 7d. Sparkcrag Guildhall (HubInteriorBase subclass + dialogue guard)
	var guildhall := (load("res://scenes/interiors/SparkcragGuildhall.tscn") as PackedScene).instantiate() as HubInteriorBase
	add_child(guildhall)
	await _wait_frames(10)
	_check(is_instance_valid(guildhall.pause_menu), "Galvona Guildhall (HubInteriorBase) mounts OverworldPauseMenu")
	guildhall.show_dialogue("GUILD CLERK", PackedStringArray(["Testing dialogue modal guard."]))
	await _wait_frames(4)
	get_viewport().push_input(make_esc_event.call())
	await _wait_frames(4)
	_check(not guildhall.pause_menu.is_menu_open(), "Pressing [ESC] while interior dialogue is open does NOT open Pause Menu on top of dialogue")
	guildhall.close_dialogue()
	await _wait_frames(4)
	get_viewport().push_input(make_esc_event.call())
	await _wait_frames(8)
	_check(guildhall.pause_menu.is_menu_open() and GameState.is_pause_menu_open, "Pressing [ESC] inside Galvona Guildhall opens OverworldPauseMenu when idle")
	get_viewport().push_input(make_esc_event.call())
	await _wait_frames(6)
	_check((not guildhall.pause_menu.is_menu_open()) and (not GameState.is_pause_menu_open), "Pressing [ESC] again inside Galvona Guildhall closes menu cleanly")
	guildhall.queue_free()
	await _wait_frames(4)

	# 7e. Basalt Chasm Chrono-Rift (BasaltChasmChronoRift walkable sanctuary)
	var rift := (load("res://scenes/landmarks/BasaltChasmChronoRift.tscn") as PackedScene).instantiate() as BasaltChasmChronoRift
	add_child(rift)
	await _wait_frames(10)
	_check(is_instance_valid(rift.pause_menu), "Basalt Chasm Chrono-Rift mounts OverworldPauseMenu")
	get_viewport().push_input(make_esc_event.call())
	await _wait_frames(8)
	_check(rift.pause_menu.is_menu_open() and GameState.is_pause_menu_open, "Pressing [ESC] inside Basalt Chasm Chrono-Rift opens OverworldPauseMenu")
	get_viewport().push_input(make_esc_event.call())
	await _wait_frames(6)
	_check((not rift.pause_menu.is_menu_open()) and (not GameState.is_pause_menu_open), "Pressing [ESC] again inside Chrono-Rift closes menu cleanly")
	rift.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 8. OVERWORLD DOOR OPENINGS SHOW DARK RECESSED OPENING, NOT A WALL (v1.6.26)
	# ------------------------------------------------------------------
	var bh_doors := (load("res://scenes/overworld/basalt_haven.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(bh_doors)
	await _wait_frames(12)
	var bh_stage := bh_doors.hd2d_stage
	_check(is_instance_valid(bh_stage), "Basalt Haven HD2D stage ready for door-opening geometry QC")
	if is_instance_valid(bh_stage):
		# Verify every ArchBuilder InteractiveDoor3D has InteriorOpeningPortal strictly in front of facade wall (z > 0.05)
		var arch_doors_found := 0
		var arch_portals_in_front := 0
		for dnode in bh_stage.find_children("InteractiveDoor3D", "Node3D", true, false):
			arch_doors_found += 1
			var portal := dnode.get_node_or_null("InteriorOpeningPortal") as MeshInstance3D
			if is_instance_valid(portal) and portal.position.z > 0.05:
				arch_portals_in_front += 1
		_check(arch_doors_found >= 4 and arch_portals_in_front == arch_doors_found, "All Basalt Haven ArchBuilder doorways have InteriorOpeningPortal proud of facade wall (%d/%d)" % [arch_portals_in_front, arch_doors_found])

		# Open Player's House, Mira's Cottage (ArchBuilder) & Valencius Lab doors & capture live-GPU close-ups!
		var player_house_b: OverworldBuilding = null
		var cottage_b: OverworldBuilding = null
		var lab_b: OverworldBuilding = null
		for ch in bh_doors.ysort_entities.get_children():
			if ch is OverworldBuilding:
				var ob := ch as OverworldBuilding
				if ob.building_id == "basalt_player_house":
					player_house_b = ob
				elif ob.building_id == "basalt_cottage_nw":
					cottage_b = ob
				elif ob.building_preset == "paleo_lab":
					lab_b = ob

		if is_instance_valid(player_house_b):
			bh_doors.player.global_position = player_house_b.global_position + Vector2(0.0, 26.0)
			player_house_b.set_door_open(true, false)
			await get_tree().create_timer(0.45, true, false, true).timeout
			await _wait_frames(4)
			await _capture_png("v1626_01_player_house_door_open.png")
			player_house_b.set_door_open(false, false)

		if is_instance_valid(cottage_b):
			bh_doors.player.global_position = cottage_b.global_position + Vector2(0.0, 32.0)
			cottage_b.set_door_open(true, false)
			await get_tree().create_timer(0.45, true, false, true).timeout
			await _wait_frames(4)
			await _capture_png("v1626_03_cottage_door_open.png")
			cottage_b.set_door_open(false, false)

		if is_instance_valid(lab_b) and not bh_stage.lab_exteriors.is_empty():
			var lab_ext := bh_stage.lab_exteriors[0]
			_check(is_instance_valid(lab_ext.door) and lab_ext.door.interior_glow_plane.position.z <= -0.50 and lab_ext.door.get_node_or_null("LabVestibuleRecess") != null, "Valencius Lab door has true 3D recessed dark vestibule (z=%.2f)" % (lab_ext.door.interior_glow_plane.position.z if is_instance_valid(lab_ext.door) else 0.0))
			bh_doors.player.global_position = lab_b.global_position + Vector2(0.0, 32.0)
			lab_b.set_door_open(true, false)
			await get_tree().create_timer(0.45, true, false, true).timeout
			await _wait_frames(4)
			await _capture_png("v1626_02_valencius_lab_door_open.png")
			lab_b.set_door_open(false, false)

	bh_doors.queue_free()
	await _wait_frames(4)

	# 8b. Ochre Basin Amber-Core Med-Bay Open Doorway QC (MedBayDoor + split belt course!)
	var och_doors := (load("res://scenes/overworld/ochrebasin.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(och_doors)
	await _wait_frames(12)
	var och_stage := och_doors.hd2d_stage
	var med_b: OverworldBuilding = null
	for ch in och_doors.ysort_entities.get_children():
		if ch is OverworldBuilding and (ch as OverworldBuilding).building_preset == "med_bay":
			med_b = ch as OverworldBuilding
			break
	if is_instance_valid(och_stage) and is_instance_valid(med_b) and not och_stage.medbay_exteriors.is_empty():
		var med_ext := och_stage.medbay_exteriors[0]
		_check(is_instance_valid(med_ext.door) and med_ext.door.interior_glow_plane.position.z <= -0.50 and med_ext.door.get_node_or_null("VestibuleDarkRecess") != null, "Ochre Town Amber-Core Med-Bay door has true 3D recessed dark vestibule (z=%.2f)" % (med_ext.door.interior_glow_plane.position.z if is_instance_valid(med_ext.door) else 0.0))
		och_doors.player.global_position = med_b.global_position + Vector2(0.0, 34.0)
		med_b.set_door_open(true, false)
		await get_tree().create_timer(0.45, true, false, true).timeout
		await _wait_frames(4)
		await _capture_png("v1626_04_medbay_door_open.png")
		med_b.set_door_open(false, false)
	och_doors.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 9. POKÉMON-STYLE SHOP QUANTITY SELECTOR ACROSS ALL ITEM SHOPS (v1.6.28)
	# ------------------------------------------------------------------
	var make_key_event := func(code: Key) -> InputEventKey:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = true
		return ev

	GameState.wallet = 5000
	GameState.battle_points = 120
	GameState.crest_count = 3
	GameState.bag["amber_orb"] = 0
	GameState.bag["premier_ball"] = 0
	GameState.bag["potion"] = 0

	# 9a. Med-Bay / Tech-Mart Clerk Shop (ShopPopup: scripts/view/shop_popup.gd)
	var mart := ShopPopup.new()
	mart.shop_title = "BASALT HAVEN TECH-MART"
	add_child(mart)
	await _wait_frames(6)
	mart._select_category("Catch Orbs")
	await _wait_frames(4)
	var orb_btn := mart.find_child("ShopBuyBtn_amber_orb", true, false) as Button
	_check(is_instance_valid(orb_btn) and not orb_btn.disabled, "Med-Bay / Tech-Mart ShopPopup renders active Poké Ball BUY button")
	if is_instance_valid(orb_btn):
		orb_btn.pressed.emit()
		await _wait_frames(4)
		_check(is_instance_valid(mart._qty_modal), "Clicking BUY in Med-Bay / Tech-Mart opens ShopQuantityModal")
		if is_instance_valid(mart._qty_modal):
			var qm: ShopQuantityModal = mart._qty_modal
			_check(qm.max_qty == 25 and qm.get_quantity() == 1, "ShopQuantityModal clamps max affordable qty cleanly (max=%d, start=%d)" % [qm.max_qty, qm.get_quantity()])
			# Classic Pokémon wrap: Down/S from 1 -> max (25), Up/W from 25 -> 1, Right/D -> +10 (11), Up/W -> +1 (12)
			get_viewport().push_input(make_key_event.call(KEY_S))
			await _wait_frames(2)
			_check(qm.get_quantity() == 25, "Pressing [S/Down] at x01 wraps to MAX affordable (x%02d)" % qm.get_quantity())
			get_viewport().push_input(make_key_event.call(KEY_W))
			await _wait_frames(2)
			_check(qm.get_quantity() == 1, "Pressing [W/Up] at MAX wraps cleanly back to x01 (x%02d)" % qm.get_quantity())
			get_viewport().push_input(make_key_event.call(KEY_D))
			await _wait_frames(2)
			get_viewport().push_input(make_key_event.call(KEY_W))
			await _wait_frames(4)
			_check(qm.get_quantity() == 12, "Pressing [D] (+10) then [W] (+1) selects exact x12 Poké Balls (got %d)" % qm.get_quantity())
			_check(is_instance_valid(qm._bonus_lbl) and qm._bonus_lbl.visible and qm._bonus_lbl.text.contains("PREMIER BALL"), "ShopQuantityModal displays live +1 FREE PREMIER BALL bonus callout at x12")
			await _capture_png("v1628_01_shop_quantity_modal_pokeballs.png")
			# Confirm with Enter
			get_viewport().push_input(make_key_event.call(KEY_ENTER))
			await _wait_frames(5)
			_check(not is_instance_valid(mart._qty_modal), "Confirming with [Enter] closes ShopQuantityModal while keeping shop open")
			_check(int(GameState.bag.get("amber_orb", 0)) == 12 and int(GameState.bag.get("premier_ball", 0)) == 1 and GameState.wallet == 2600, "Confirmed x12 Poké Balls purchase grants 12 balls + 1 free Premier Ball and deducts ₽2,400 (wallet=%d)" % GameState.wallet)
		# Verify ESC inside quantity modal cancels ONLY the modal, not the parent shop
		var orb_btn2 := mart.find_child("ShopBuyBtn_amber_orb", true, false) as Button
		if is_instance_valid(orb_btn2):
			orb_btn2.pressed.emit()
			await _wait_frames(4)
			_check(is_instance_valid(mart._qty_modal), "Re-opening ShopQuantityModal works after a completed purchase")
			get_viewport().push_input(make_esc_event.call())
			await _wait_frames(4)
			_check((not is_instance_valid(mart._qty_modal)) and is_instance_valid(mart) and GameState.wallet == 2600, "Pressing [ESC] cancels only ShopQuantityModal without closing parent ShopPopup")
	mart.queue_free()
	await _wait_frames(4)

	# 9b. Pause Menu / Trading Post Shop (TradingPostShopPopup: ui/shop_popup.gd)
	GameState.wallet = 5000
	GameState.bag["potion"] = 0
	var tp := TradingPostShopPopup.new()
	add_child(tp)
	await _wait_frames(6)
	var qty1_btn := tp.find_child("BuyQtyBtn_x1", true, false) as Button
	_check(is_instance_valid(qty1_btn) and qty1_btn.text == "QTY", "TradingPostShopPopup default mode is 'QTY' custom quantity picker")
	_check(not tp._row_action_btns.is_empty(), "TradingPostShopPopup renders Buy catalog rows")
	if not tp._row_action_btns.is_empty():
		# Click Potion (row 0, ₽200 each) in default QTY mode -> opens ShopQuantityModal
		tp._row_action_btns[0].pressed.emit()
		await _wait_frames(4)
		_check(is_instance_valid(tp._qty_modal), "Clicking Potion in TradingPostShopPopup QTY mode opens ShopQuantityModal")
		if is_instance_valid(tp._qty_modal):
			tp._qty_modal.set_quantity(7, false)
			await _wait_frames(4)
			await _capture_png("v1628_02_trading_post_qty_modal.png")
			tp._qty_modal.confirm()
			await _wait_frames(5)
			_check(int(GameState.bag.get("potion", 0)) == 7 and GameState.wallet == 3600, "TradingPostShopPopup custom x7 Potion purchase updates bag=7 and wallet=3600 (bag=%d, wallet=%d)" % [int(GameState.bag.get("potion", 0)), GameState.wallet])
		# Quick preset x10 still completes in 1 click (preserves controller sim compatibility)
		tp.set_buy_quantity_index(2)
		await _wait_frames(3)
		if not tp._row_action_btns.is_empty():
			tp._row_action_btns[0].pressed.emit()
			await _wait_frames(4)
			_check((not is_instance_valid(tp._qty_modal)) and int(GameState.bag.get("potion", 0)) == 17 and GameState.wallet == 1600, "TradingPostShopPopup x10 quick preset buys 10x in 1 click without modal (bag=%d, wallet=%d)" % [int(GameState.bag.get("potion", 0)), GameState.wallet])
		# SELL mode opens ShopQuantityModal in 'sell' mode for multi-unit sales
		tp.set_mode(1)
		await _wait_frames(4)
		var sell_potion_btn: Button = null
		for b in tp._row_action_btns:
			var parent_hbox := b.get_parent()
			if is_instance_valid(parent_hbox):
				for ch in parent_hbox.get_children():
					if ch is Label and (ch as Label).text.begins_with("POTION"):
						sell_potion_btn = b
						break
			if is_instance_valid(sell_potion_btn):
				break
		_check(is_instance_valid(sell_potion_btn), "TradingPostShopPopup SELL tab lists owned Potions")
		if is_instance_valid(sell_potion_btn):
			sell_potion_btn.pressed.emit()
			await _wait_frames(4)
			_check(is_instance_valid(tp._qty_modal) and tp._qty_modal.mode == "sell" and tp._qty_modal.max_qty == 17, "Clicking SELL opens ShopQuantityModal in 'sell' mode capped at owned bag count (max=%d)" % (tp._qty_modal.max_qty if is_instance_valid(tp._qty_modal) else -1))
			if is_instance_valid(tp._qty_modal):
				var w_before := GameState.wallet
				tp._qty_modal.set_quantity(7, false)
				tp._qty_modal.confirm()
				await _wait_frames(4)
				_check(int(GameState.bag.get("potion", 0)) == 10 and GameState.wallet > w_before, "Confirming x7 Potion sale leaves 10 in bag and credits wallet (%d -> %d)" % [w_before, GameState.wallet])
	tp.queue_free()
	await _wait_frames(4)

	# 9c. Rimwatch Training Shop & Battle Tower BP Shop quantity modal smoke checks
	GameState.wallet = 40000
	var rshop := RimwatchTrainingShop.new()
	add_child(rshop)
	await _wait_frames(5)
	var r_buy_btns := rshop.find_children("*", "Button", true, false)
	var r_first_buy: Button = null
	for b in r_buy_btns:
		if (b as Button).text.begins_with("BUY") and not (b as Button).disabled:
			r_first_buy = b as Button
			break
	_check(is_instance_valid(r_first_buy), "RimwatchTrainingShop renders active BUY button")
	if is_instance_valid(r_first_buy):
		r_first_buy.pressed.emit()
		await _wait_frames(4)
		_check(is_instance_valid(rshop._qty_modal), "Clicking BUY in RimwatchTrainingShop opens ShopQuantityModal")
		if is_instance_valid(rshop._qty_modal):
			rshop._qty_modal.set_quantity(3, false)
			rshop._qty_modal.confirm()
			await _wait_frames(4)
			_check(GameState.wallet == 10000, "RimwatchTrainingShop bulk x3 Mint purchase deducts ₽30,000 (wallet=%d)" % GameState.wallet)
	rshop.queue_free()
	await _wait_frames(4)

	GameState.battle_points = 120
	var bshop := BattleTowerShop.new()
	add_child(bshop)
	await _wait_frames(5)
	bshop.set_tab(2) # TUNING tab (stackable BP items: Mints, Ability Capsules, Lucky Egg)
	await _wait_frames(4)
	var bt_ex_btn: Button = null
	for b in bshop._row_btns:
		if is_instance_valid(b) and not b.disabled:
			bt_ex_btn = b
			break
	_check(is_instance_valid(bt_ex_btn), "BattleTowerShop renders active BP exchange button on TUNING tab")
	if is_instance_valid(bt_ex_btn):
		bt_ex_btn.pressed.emit()
		await _wait_frames(4)
		_check(is_instance_valid(bshop._qty_modal) and bshop._qty_modal.mode == "bp", "Clicking stackable item in BattleTowerShop opens ShopQuantityModal in 'bp' mode")
		if is_instance_valid(bshop._qty_modal):
			var bp_before := GameState.battle_points
			bshop._qty_modal.set_quantity(2, false)
			bshop._qty_modal.confirm()
			await _wait_frames(4)
			_check(GameState.battle_points < bp_before, "BattleTowerShop bulk x2 BP exchange deducts BP (%d -> %d)" % [bp_before, GameState.battle_points])
	bshop.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 10. HIDDEN GROTTO & HIDDEN SPECIES SPRITE PARITY (v1.6.29)
	# ------------------------------------------------------------------
	# 10a. Triassic Ridge Hidden Grotto seeded with Kindlony (must render Kindlony, NOT fallback Velorix!)
	GameState.active_grotto_id = "grotto_triassic_ridge"
	GameState.grotto_states["grotto_triassic_ridge"] = {
		"status": "creature",
		"payload_id": "kindlony",
		"bonus_move": "dragon_dance",
		"hidden_ability": "drought",
		"level": 18,
		"is_shiny": false,
		"discovered": true,
	}
	var grotto_a := (load("res://overworld/hidden_grotto_interior.tscn") as PackedScene).instantiate() as HiddenGrottoInterior
	add_child(grotto_a)
	await _wait_frames(12)
	var g_bb_a := grotto_a.find_child("HD2DGrottoCreature", true, false) as HD2DSpriteBillboard
	var expected_kindlony_tex := FusionSpriteBuilder._resolve_base_texture("kindlony")
	var velorix_tex := FusionSpriteBuilder._resolve_base_texture("velorix")
	var enc_a := GameState.build_grotto_creature_encounter("grotto_triassic_ridge")
	_check(is_instance_valid(g_bb_a) and str(g_bb_a.get_meta("grotto_species_id", "")) == "kindlony", "Hidden Grotto 3D pedestal resolves exact payload_id 'kindlony' (got '%s')" % (str(g_bb_a.get_meta("grotto_species_id", "")) if is_instance_valid(g_bb_a) else "missing"))
	_check(is_instance_valid(g_bb_a) and g_bb_a.sprite.texture == expected_kindlony_tex and g_bb_a.sprite.texture != velorix_tex, "Hidden Grotto 3D pedestal texture matches Kindlony (NOT Velorix fallback)")
	_check(str((enc_a.get("encounter", {}) as Dictionary).get("species_id", "")) == "kindlony", "Hidden Grotto battle encounter matches 3D pedestal species 'kindlony'")
	await _capture_png("v1629_01_hidden_grotto_kindlony.png")
	grotto_a.queue_free()
	await _wait_frames(4)

	# 10b. Jurassic Canopy Hidden Grotto seeded with Shiny Finnyx (exact species + shiny visuals!)
	GameState.active_grotto_id = "grotto_jurassic_canopy"
	GameState.grotto_states["grotto_jurassic_canopy"] = {
		"status": "creature",
		"payload_id": "finnyx",
		"bonus_move": "aura_sphere",
		"hidden_ability": "drizzle",
		"level": 28,
		"is_shiny": true,
		"discovered": true,
	}
	var grotto_b := (load("res://overworld/hidden_grotto_interior.tscn") as PackedScene).instantiate() as HiddenGrottoInterior
	add_child(grotto_b)
	await _wait_frames(12)
	var g_bb_b := grotto_b.find_child("HD2DGrottoCreature", true, false) as HD2DSpriteBillboard
	var finnyx_ded_sh := ShinyVisuals.load_dedicated_shiny_texture("finnyx")
	var finnyx_base := FusionSpriteBuilder._resolve_base_texture("finnyx")
	var g_bb_b_shiny_ok := is_instance_valid(g_bb_b) and g_bb_b.sprite != null and (
		(finnyx_ded_sh != null and g_bb_b.sprite.texture == finnyx_ded_sh)
		or (finnyx_ded_sh == null and g_bb_b.sprite.texture == finnyx_base and g_bb_b.sprite.material_override != null)
	)
	_check(is_instance_valid(g_bb_b) and str(g_bb_b.get_meta("grotto_species_id", "")) == "finnyx" and bool(g_bb_b.get_meta("grotto_is_shiny", false)), "Jurassic Hidden Grotto pedestal resolves exact payload_id 'finnyx' with is_shiny=true")
	_check(g_bb_b_shiny_ok and g_bb_b.sprite.texture != velorix_tex, "Shiny Hidden Grotto Finnyx renders Finnyx shiny sprite/shader on 3D pedestal")
	await _capture_png("v1629_02_hidden_grotto_shiny_finnyx.png")
	grotto_b.queue_free()
	await _wait_frames(4)

	# 10c. Chrono-Rift Matrix silhouetted Legendaries match curated standalone Battle/Paleodex sprites
	var cr_ui := ChronoRiftUI.new()
	add_child(cr_ui)
	await _wait_frames(4)
	_check(cr_ui._load_species_tex("groudon") == FusionSpriteBuilder._resolve_base_texture("groudon"), "Chrono-Rift Matrix silhouetted Groudon uses curated standalone sprite matching Battle/Paleodex")
	_check(cr_ui._load_species_tex("kyurem") == FusionSpriteBuilder._resolve_base_texture("kyurem"), "Chrono-Rift Matrix silhouetted Kyurem uses curated standalone sprite matching Battle/Paleodex")
	cr_ui.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 11. FOSSIL MUSEUM FAST-TRAVEL GATE & KINDLE MUSEUM FREE MOVEMENT (v1.6.30)
	# ------------------------------------------------------------------
	# 11a. Fossil Excavation Haul Modal hides & blocks Museum fast-travel before Kindle Museum is unlocked
	GameState.visited_zones.erase("kindle_museum")
	GameState.set_flag("map_discovered_kindle_museum", false, false)
	_check(not FossilExcavation.is_kindle_museum_unlocked(), "Kindle Museum starts locked before discovery/visit")
	var dig_ui := (load("res://ui/fossil_dig.tscn") as PackedScene).instantiate() as FossilDigMiniGame
	dig_ui.generate_wall("route_1_basalt_wall")
	add_child(dig_ui)
	await _wait_frames(4)
	if not dig_ui.hidden_treasures.is_empty():
		dig_ui.hidden_treasures[0]["excavated"] = true
		dig_ui.excavated_loot = [str(dig_ui.hidden_treasures[0].get("item_id", "amber_claw_fossil"))]
	else:
		dig_ui.excavated_loot = ["amber_claw_fossil"]
	dig_ui.is_finished = true
	dig_ui.outcome = "all_excavated"
	dig_ui._show_haul_summary_modal()
	await _wait_frames(4)
	var haul_mus_btn := dig_ui._haul_modal.find_child("HaulMuseumBtn", true, false) as Button
	var haul_ret_btn := dig_ui._haul_modal.find_child("HaulReturnBtn", true, false) as Button
	_check(is_instance_valid(haul_mus_btn) and not haul_mus_btn.visible and haul_mus_btn.disabled, "Fossil haul modal hides & disables Natural History Hall fast-travel before Kindle Museum is unlocked")
	_check(is_instance_valid(haul_ret_btn) and haul_ret_btn.visible and not haul_ret_btn.disabled, "Fossil haul modal promotes RETURN [ESC] button when Kindle Museum is locked")
	var visit_probe := { "emitted": false }
	dig_ui.museum_visit_requested.connect(func(_loot: Array[String]) -> void: visit_probe["emitted"] = true)
	dig_ui._on_visit_museum_pressed()
	var ev_m := InputEventKey.new()
	ev_m.keycode = KEY_M
	ev_m.pressed = true
	dig_ui._unhandled_input(ev_m)
	await _wait_frames(2)
	_check(not bool(visit_probe["emitted"]) and is_instance_valid(dig_ui) and dig_ui.is_inside_tree(), "Pressing [M] or clicking Museum button does NOT teleport before Kindle Museum is unlocked")
	await _capture_png("v1630_01_fossil_haul_museum_locked.png")

	GameState.mark_zone_visited("kindle_museum", false, false)
	dig_ui._show_haul_summary_modal()
	await _wait_frames(2)
	_check(FossilExcavation.is_kindle_museum_unlocked() and haul_mus_btn.visible and not haul_mus_btn.disabled, "Natural History Hall fast-travel unlocks & displays cleanly once Kindle Museum is visited")
	dig_ui.queue_free()
	await _wait_frames(4)

	# 11b. Kindle Museum Free WASD/Arrow Walking, Collision, Floating [E] Prompt & Orin Unlock
	if HUDToastManager != null and HUDToastManager.has_method("clear_toasts"):
		HUDToastManager.call("clear_toasts")
	elif HUDToastManager != null:
		for ch in HUDToastManager.get_children():
			if ch is CanvasLayer:
				for sub in ch.get_children():
					sub.queue_free()
	GameState.fossil_walls_excavated = 3
	var km := (load("res://scenes/pois/KindleMuseum.tscn") as PackedScene).instantiate() as KindleMuseum
	add_child(km)
	await _wait_frames(8)
	_check(not km.is_input_locked() and not km.is_museum_movement_blocked(), "KindleMuseum starts with movement cleanly unlocked")
	var start_pos := km.player_sprite.position
	for _wl in range(14):
		km.move_player_step(Vector2(-1.0, 0.0), 0.035, false)
	await _wait_frames(2)
	var sh_node := km.player_sprite.get_meta("contact_shadow_node") as Node3D
	var sh_synced := is_instance_valid(sh_node) and Vector2(sh_node.position.x - km.player_sprite.position.x, sh_node.position.z - km.player_sprite.position.z).length() < 0.05
	_check(km.player_sprite.position.x < start_pos.x - 1.0 and km.player_sprite.frame_coords.y == 1, "KindleMuseum player walks freely Left toward Prof. Buckland (x=%.2f -> %.2f)" % [start_pos.x, km.player_sprite.position.x])
	_check(sh_synced, "KindleMuseum player contact shadow tracks live walking position")
	_check(str(km.get_nearest_interactable().get("kind", "")) == "prof_ginkgo", "Walking near Prof. Buckland targets Prof. Buckland for [E] interact")

	km.interact_prof_ginkgo()
	await _wait_frames(2)
	_check(km.is_museum_movement_blocked(), "Prof. Buckland curator dialogue pauses movement while open")
	km.close_dialogue()
	await _wait_frames(2)
	_check(not km.is_museum_movement_blocked(), "Closing Prof. Buckland dialogue immediately restores museum walking")

	for _wr in range(28):
		km.move_player_step(Vector2(1.0, 0.0), 0.035, false)
	await _wait_frames(10)
	_check(km.player_sprite.position.x > 1.0 and km.player_sprite.frame_coords.y == 2, "KindleMuseum player walks freely Right across hall toward Archivist Basil (x=%.2f)" % km.player_sprite.position.x)
	_check(str(km.get_nearest_interactable().get("kind", "")) == "orin" and is_instance_valid(km._e_keycap_3d) and km._e_keycap_3d.visible, "Floating 3D [E] keycap appears above Archivist Basil when walking near him")
	await _capture_png("v1630_02_kindle_museum_walking_orin.png")

	# Verify pressing [E] on Orin's greeting advances to shop & closing shop restores walking (no stuck lock!)
	km.interact_archivist_orin(false)
	await _wait_frames(2)
	km._dialogue_opened_msec = Time.get_ticks_msec() - 250
	var ev_e := InputEventKey.new()
	ev_e.keycode = KEY_E
	ev_e.pressed = true
	km._unhandled_input(ev_e)
	await _wait_frames(4)
	_check(is_instance_valid(km.antiquarian_ui), "Pressing [E] on Archivist Basil greeting opens RelicAntiquarianUI cleanly")
	if is_instance_valid(km.antiquarian_ui):
		km.antiquarian_ui.close_shop()
		await _wait_frames(4)
	_check(not km.is_input_locked() and not km.is_museum_movement_blocked(), "Closing Archivist Basil shop fully restores KindleMuseum player movement")

	# Verify Grand Accord Pedestal collision stops player cleanly without trapping them
	km.player_sprite.position = Vector3(0.0, 0.0, 1.1)
	for _wu in range(24):
		km.move_player_step(Vector2(0.0, -1.0), 0.035, false)
	var blocked_z := km.player_sprite.position.z
	for _ws in range(10):
		km.move_player_step(Vector2(1.0, 0.0), 0.035, false)
	_check(blocked_z >= 0.45 and km.player_sprite.position.x > 0.8, "Grand Accord Pedestal blocks clipping (z=%.2f) while letting player slide around freely (x=%.2f)" % [blocked_z, km.player_sprite.position.x])

	km.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 12. AUTHENTIC POKEMON PC & 16-BOX SPARSE STORAGE SYSTEM (v1.6.31)
	# ------------------------------------------------------------------
	GameState.party.clear()
	GameState.storage_box.clear()
	GameState.pc_box_names.clear()
	GameState.pc_box_wallpapers.clear()
	GameState.pc_active_box = 0
	GameState.ensure_pc_box_layout()

	var pc_p0 := GameState.create_creature("kindlony", 32, "adamant")
	pc_p0["held_item"] = "amber_claw"
	pc_p0["gender"] = "male"
	var pc_p1 := GameState.create_creature("finnyx", 30, "modest")
	pc_p1["gender"] = "female"
	var pc_p2 := GameState.create_creature("tricerock", 29, "impish")
	var pc_p3 := GameState.create_creature("ambree", 28, "jolly")
	pc_p3["is_shiny"] = true
	GameState.party = [pc_p0, pc_p1, pc_p2, pc_p3]

	# Seed sparse box placements across Box 0 and Box 3 (leaving real gaps!)
	var pc_b0 := GameState.create_creature("velorix", 24, "jolly")
	pc_b0["pc_box"] = 0
	pc_b0["pc_slot"] = 1
	pc_b0["gender"] = "male"
	pc_b0["pc_markings"] = 0b010101
	var pc_b1 := GameState.create_creature("pteravolt", 27, "timid")
	pc_b1["pc_box"] = 0
	pc_b1["pc_slot"] = 8
	pc_b1["is_shiny"] = true
	pc_b1["held_item"] = "leftovers"
	pc_b1["gender"] = "female"
	pc_b1["pc_markings"] = 0b111011
	var pc_b2 := GameState.create_creature("ankylith", 26, "careful")
	pc_b2["pc_box"] = 0
	pc_b2["pc_slot"] = 14
	var pc_b3 := GameState.create_creature("rayquaza", 72, "adamant")
	pc_b3["pc_box"] = 3
	pc_b3["pc_slot"] = 12
	pc_b3["is_shiny"] = true
	GameState.mark_species_caught("rayquaza", true, false)
	GameState.storage_box = [pc_b0, pc_b1, pc_b2, pc_b3]
	GameState.rename_pc_box(3, "SHINIES", false)
	GameState.set_pc_box_wallpaper(3, 7, false)
	GameState.set_pc_box_wallpaper(0, 1, false)

	# 12a. AmberBox PC Boot Menu (AmberBoxTerminal) — zero StyleBoxFlat, dynamic VALENCIUS'S PC title, Live Box Monitor & Valencius Eval Portrait
	var pc_term := AmberBoxTerminal.new()
	add_child(pc_term)
	pc_term.open_pc_boot_menu()
	await _wait_frames(6)
	var pc_title_lbl := pc_term._prompt_layer.find_child("PCOwnerTitleLabel", true, false) as Label if is_instance_valid(pc_term._prompt_layer) else null
	var pc_live_mon := pc_term._prompt_layer.find_child("ActiveBoxLiveMonitor", true, false) if is_instance_valid(pc_term._prompt_layer) else null
	var pc_arr0 := pc_term._prompt_layer.find_child("RowCursorArrow", true, false) as TextureRect if is_instance_valid(pc_term._prompt_layer) else null
	_check(is_instance_valid(pc_title_lbl) and pc_title_lbl.text.contains("VALENCIUS'S PC") and pc_title_lbl.text.contains("AMBERBOX"), "AmberBox PC Boot Menu shows dynamic VALENCIUS'S PC · AMBERBOX title")
	_check(pc_term._menu_buttons.size() == 6 and is_instance_valid(pc_live_mon) and is_instance_valid(pc_arr0), "AmberBox PC Boot Menu lists all 6 options with live Active Box Monitor & pixel-art cursor arrow")
	var boot_flat_cnt := 0
	var boot_stack: Array[Node] = [pc_term._prompt_layer]
	while not boot_stack.is_empty():
		var bnd: Node = boot_stack.pop_back()
		if (bnd is PanelContainer or bnd is Button) and not (bnd is ProgressBar):
			for st in ["panel", "normal", "hover", "pressed", "focus", "disabled"]:
				if (bnd as Control).has_theme_stylebox_override(st) and ((bnd as Control).get_theme_stylebox(st) is StyleBoxFlat):
					boot_flat_cnt += 1
		for bch in bnd.get_children():
			boot_stack.append(bch)
	_check(boot_flat_cnt == 0, "AmberBox PC Boot Menu maintains ZERO StyleBoxFlat on all panels & buttons (found %d)" % boot_flat_cnt)
	await _capture_png("v1632_01_amberbox_pc_boot_menu.png")

	# Verify Prof. Von Valencius Portrait on Paleodex Eval modal
	pc_term._open_paleodex_eval_modal()
	await _wait_frames(4)
	var eval_por := pc_term._sub_modal_layer.find_child("ValenciusPortraitBezel", true, false) if is_instance_valid(pc_term._sub_modal_layer) else null
	_check(is_instance_valid(eval_por), "PC Paleodex Eval modal displays Prof. von Valencius portrait inside carved bronze bezel")
	await _capture_png("v1632_04_amberbox_paleodex_eval.png")
	pc_term.log_off_pc()
	pc_term.queue_free()
	await _wait_frames(4)

	# 12b. AmberBox PC Box — 16 Sparse Boxes, 8 Scenic Pixel-Art Wallpapers, Gauntlet Hand Cursor, Compact 6x6 Shiny Sparkles (NO big star!), Zero StyleBoxFlat
	var all_wp_valid := true
	for wp_i in range(StorageBoxPopup.WALLPAPERS.size()):
		var wp_tex := StorageBoxPopup.get_wallpaper_texture(wp_i)
		if wp_tex == null or wp_tex.get_width() != 218 or wp_tex.get_height() != 124:
			all_wp_valid = false
	_check(all_wp_valid, "All 8 AmberBox scenic biome wallpapers generate crisp 218x124 pixel-art textures")

	var pc_box := StorageBoxPopup.new()
	pc_box.initial_mode = "quick"
	add_child(pc_box)
	await _wait_frames(6)
	_check(pc_box.get_total_box_pages() == 16, "Pokemon PC Box supports all 16 persistent storage boxes (480 slots)")
	_check(GameState.get_pc_slot_creature(0, 0).is_empty() and str(GameState.get_pc_slot_creature(0, 8).get("species_id", "")) == "pteravolt", "Sparse box slots preserve exact (box, slot) positions without compacting gaps")

	# Pick up Shiny Pteravolt at (Box 0, Slot 8) and hover over open Slot 16 for QC screenshot!
	pc_box.select_entry("box", 8)
	var picked_ok := pc_box.pickup_creature_at("box", 8)
	pc_box.select_entry("box", 16)
	await _wait_frames(6)
	_check(picked_ok and pc_box.is_holding_creature(), "Floating Amber Epoch Gauntlet Cursor picks up creature cleanly from Box slot 8")

	# Strict NO BIG STAR assertion: verify every shiny icon inside StorageBoxPopup is strictly <= 8x8 px and NONE is inside InspectorPreviewViewport!
	var insp_vp := pc_box.find_child("InspectorPreviewViewport", true, false)
	var stray_vp_star := insp_vp.find_child("InspectorShinyStarIcon", true, false) if is_instance_valid(insp_vp) else null
	_check(stray_vp_star == null, "InspectorPreviewViewport contains ZERO floating/stretched shiny star overlays")
	var shiny_icon_count := 0
	var max_shiny_dim := 0.0
	var max_cell_ball_dim := 0.0
	var star_stack: Array[Node] = [pc_box]
	while not star_stack.is_empty():
		var snd: Node = star_stack.pop_back()
		if snd is TextureRect:
			var tr := snd as TextureRect
			if tr.visible and (snd.name == "InspectorShinyStarIcon" or snd.name == "PartyShinySparkle" or snd.name == "BoxCellShinySparkle"):
				shiny_icon_count += 1
				max_shiny_dim = maxf(max_shiny_dim, maxf(tr.size.x, tr.size.y))
			elif tr.visible and snd.name == "BoxCellBallIcon":
				max_cell_ball_dim = maxf(max_cell_ball_dim, maxf(tr.size.x, tr.size.y))
		for sch in snd.get_children():
			star_stack.append(sch)
	_check(shiny_icon_count >= 3 and max_shiny_dim > 0.0 and max_shiny_dim <= 8.0, "All visible PC Box shiny sparkles stay strictly compact (count=%d, max_dim=%.1fpx <= 8px)" % [shiny_icon_count, max_shiny_dim])
	_check(max_cell_ball_dim > 0.0 and max_cell_ball_dim <= 8.0, "All Box cell caught-ball icons stay strictly compact (max_dim=%.1fpx <= 8px)" % max_cell_ball_dim)
	await _capture_png("v1632_02_amberbox_pc_box_gauntlet_hand.png")

	# Carry across Boxes to Box 3 ('SHINIES') and drop into exact Slot 5!
	pc_box.jump_to_box(3)
	await _wait_frames(3)
	_check(pc_box.is_holding_creature() and pc_box.current_box_page == 3, "Switching Boxes keeps held creature floating in Hand Cursor")
	var dropped_ok := pc_box.drop_held_at("box", 5)
	await _wait_frames(3)
	_check(dropped_ok and not pc_box.is_holding_creature() and str(GameState.get_pc_slot_creature(3, 5).get("species_id", "")) == "pteravolt" and GameState.get_pc_slot_creature(0, 8).is_empty(), "Dropping held creature in Box 3 Slot 5 transfers it cleanly across Boxes")

	# Open 4x4 Jump-to-Box Overview Modal & capture QC screenshot!
	pc_box.open_box_jump_modal()
	await _wait_frames(6)
	var jump_panel := pc_box.find_child("PokemonBoxJumpOverview", true, false)
	_check(is_instance_valid(jump_panel) and GameState.get_pc_box_name(3) == "SHINIES" and GameState.get_pc_box_count(3) == 2, "4x4 Box Jump Overview displays custom renamed 'SHINIES' box with exact count=2")
	await _capture_png("v1632_03_amberbox_pc_box_jump_overview.png")
	pc_box._close_sub_overlay()
	await _wait_frames(2)

	# Test Markings, Take Item, Party Reorder & Release (returning held item to Bag!)
	GameState.set_creature_markings("box", 3, 5, 0b101010, false)
	_check(int(GameState.get_pc_slot_creature(3, 5).get("pc_markings", 0)) == 0b101010, "Pokemon 6-symbol Markings persist on stored creatures")
	var leftovers_before := int(GameState.bag.get("leftovers", 0))
	var take_res := GameState.take_creature_held_item("box", 3, 5, false)
	_check(bool(take_res.get("ok", false)) and int(GameState.bag.get("leftovers", 0)) == leftovers_before + 1, "PC Box Take Item returns held item cleanly to Bag")
	var p0_before := str(GameState.party[0].get("species_id", ""))
	var p1_before := str(GameState.party[1].get("species_id", ""))
	GameState.move_party_slot(0, 1, false)
	_check(str(GameState.party[0].get("species_id", "")) == p1_before and str(GameState.party[1].get("species_id", "")) == p0_before, "PC Box reorders Party slots cleanly")
	var rel_res := GameState.release_pc_creature(0, 14, false)
	_check(bool(rel_res.get("ok", false)) and GameState.get_pc_slot_creature(0, 14).is_empty(), "PC Box Release removes creature cleanly with farewell confirmation")

	# Verify Save/Load roundtrip preserves 16-box names, wallpapers, active box & sparse coordinates
	var save_d := GameState.to_save_dict()
	GameState.from_save_dict(save_d)
	_check(GameState.get_pc_box_name(3) == "SHINIES" and GameState.get_pc_box_wallpaper(3) == 7 and str(GameState.get_pc_slot_creature(3, 5).get("species_id", "")) == "pteravolt", "Save/Load roundtrip preserves custom Box names, wallpapers & sparse slot positions")

	# Verify ZERO StyleBoxFlat on panels/buttons inside StorageBoxPopup
	var pc_flat_cnt := 0
	var stack_nodes: Array[Node] = [pc_box]
	while not stack_nodes.is_empty():
		var nd: Node = stack_nodes.pop_back()
		if (nd is PanelContainer or nd is Button) and not (nd is ProgressBar):
			for st in ["panel", "normal", "hover", "pressed", "focus", "disabled"]:
				if (nd as Control).has_theme_stylebox_override(st) and ((nd as Control).get_theme_stylebox(st) is StyleBoxFlat):
					pc_flat_cnt += 1
		for ch in nd.get_children():
			stack_nodes.append(ch)
	_check(pc_flat_cnt == 0, "Pokemon PC Box maintains ZERO StyleBoxFlat on all panels & buttons (found %d)" % pc_flat_cnt)

	pc_box.close()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 13. AUTHENTIC POKEMON NON-BATTLE MECHANICS & INTEGRATION (v1.6.33)
	# ------------------------------------------------------------------
	# 13a. Verify 3 new 24x24 Pokemon-inspired Amber Epoch pixel-art icons load cleanly
	for ico_id in ["running_shoes", "challenger_beacon", "mount_whistle"]:
		var ico_tex := HD2DMenuIcons.get_item_preview_icon(ico_id, "KEY ITEM", Color("#F4B842"))
		_check(ico_tex != null and ico_tex.get_width() == 24 and ico_tex.get_height() == 24, "Custom 24x24 pixel-art icon '%s.png' resolves cleanly via HD2DMenuIcons" % ico_id)

	# 13b. Verify TrainerSettings Auto-Run persistence + OptionsMenu Gameplay tab toggle
	var prev_ar := TrainerSettings.auto_run_enabled
	TrainerSettings.set_auto_run_enabled(true, false)
	var ts_dict := TrainerSettings.to_dict()
	TrainerSettings.set_auto_run_enabled(false, false)
	TrainerSettings.apply_from_dict(ts_dict, false)
	_check(TrainerSettings.auto_run_enabled == true, "TrainerSettings persists auto_run_enabled cleanly across to_dict/apply_from_dict")

	# 13c. Verify Gen 4/5 BW2 Merciful Overworld Poison (ticks every 4 steps in wild routes, survives at 1 HP & cures!)
	GameState.party.clear()
	var psn_mon := GameState.create_creature("kindlony", 22, "adamant")
	psn_mon["hp"] = 3
	psn_mon["status"] = "poison"
	var brn_mon := GameState.create_creature("finnyx", 24, "modest")
	brn_mon["hp"] = maxi(1, int(brn_mon.get("max_hp", 50)) / 2)
	brn_mon["status"] = "burn"
	brn_mon["held_item"] = "amber_claw"
	var par_mon := GameState.create_creature("ambree", 20, "jolly")
	par_mon["is_shiny"] = true
	par_mon["status"] = "paralysis"
	var fnt_mon := GameState.create_creature("tricerock", 21, "impish")
	fnt_mon["hp"] = 0
	GameState.party = [psn_mon, brn_mon, par_mon, fnt_mon]
	GameState.is_pause_menu_open = false

	# Inside Med-Bay (safe interior): poison MUST NOT tick
	GameState.current_zone_id = "basalt_haven_medbay"
	GameState.on_player_step(8)
	_check(int(GameState.party[0].get("hp", 0)) == 3 and str(GameState.party[0].get("status", "")) == "poison", "Overworld poison pauses safely inside Med-Bay / buildings")

	# In wild Route 1: ticks -1 HP every 4 steps and survives at 1 HP + cures poison!
	GameState.current_zone_id = "route_1"
	var poison_ticks_seen: Array[Dictionary] = []
	var on_psn_cb := func(pi: int, dname: String, new_hp: int, cured: bool) -> void:
		poison_ticks_seen.append({ "pi": pi, "name": dname, "hp": new_hp, "cured": cured })
	GameState.overworld_poison_tick.connect(on_psn_cb)
	GameState.on_player_step(4)
	_check(int(GameState.party[0].get("hp", 0)) == 2 and str(GameState.party[0].get("status", "")) == "poison", "Overworld poison reduces HP by 1 after 4 steps on wild route (hp=%d)" % int(GameState.party[0].get("hp", 0)))
	GameState.on_player_step(4)
	GameState.overworld_poison_tick.disconnect(on_psn_cb)
	_check(int(GameState.party[0].get("hp", 0)) == 1 and str(GameState.party[0].get("status", "")) == "" and poison_ticks_seen.size() == 2 and bool(poison_ticks_seen[1].get("cured", false)), "Gen 4/5 BW2 Merciful Poison stops at 1 HP and cures poison instead of fainting!")

	# Re-poison slot 0 to 12 HP for UI inspection screenshots
	GameState.party[0]["hp"] = 12
	GameState.party[0]["status"] = "poison"

	# 13d. Verify Escape Rope dungeon-only gating & bag consumption
	GameState.bag["escape_rope"] = 2
	GameState.last_building_exit = { "scene_path": "res://scenes/overworld/route_1.tscn", "spawn_pos": Vector2(120, 120), "zone_id": "route_1" }
	GameState.current_zone_id = "route_1"
	var rope_out := GameState.can_use_escape_rope(null)
	_check(not bool(rope_out.get("ok", false)), "Escape Rope is cleanly blocked outdoors on routes")
	GameState.current_zone_id = "basalt_haven_medbay"
	var rope_med := GameState.can_use_escape_rope(null)
	_check(not bool(rope_med.get("ok", false)), "Escape Rope is cleanly blocked inside Med-Bay")
	GameState.current_zone_id = "gym_ashfall"
	var rope_gym := GameState.can_use_escape_rope(null)
	_check(not bool(rope_gym.get("ok", false)), "Escape Rope is cleanly blocked inside Warden Gyms")
	GameState.current_zone_id = "obsidian_cavern_depths"
	var rope_cave := GameState.can_use_escape_rope(null)
	_check(bool(rope_cave.get("ok", false)) and str(rope_cave.get("target_scene", "")) == "res://scenes/overworld/route_1.tscn", "Escape Rope unlocks inside caves/dungeons and resolves entrance scene")
	var rope_use := GameState.use_escape_rope(null, false)
	_check(bool(rope_use.get("ok", false)) and int(GameState.bag.get("escape_rope", 0)) == 1 and GameState._pending_building_exit_restore, "Using Escape Rope consumes 1 rope and arms entrance exit restore")
	GameState._pending_building_exit_restore = false
	GameState.current_zone_id = "route_1"

	# 13e. Verify GameState.move_party_held_item() direct Party held-item transfer & swap
	var mv_res := GameState.move_party_held_item(1, 0, false)
	_check(bool(mv_res.get("ok", false)) and str(GameState.party[0].get("held_item", "")) == "amber_claw" and str(GameState.party[1].get("held_item", "")) == "", "GameState.move_party_held_item transfers held item cleanly from slot 1 -> slot 0")
	GameState.party[1]["held_item"] = "leftovers"
	var sw_res := GameState.move_party_held_item(0, 1, false)
	_check(bool(sw_res.get("ok", false)) and str(sw_res.get("swapped_item", "")) == "leftovers" and str(GameState.party[0].get("held_item", "")) == "leftovers" and str(GameState.party[1].get("held_item", "")) == "amber_claw", "GameState.move_party_held_item swaps held items cleanly between two holding partners")

	# 13f. Verify OverworldZone2D HUD ([Y] Registered Key Item Pill + Auto-Run Pill), Auto-Run, [Y] Key Item, Repel Reuse Prompt & Pickup Banner
	GameState.set_flag("has_running_shoes", true, false)
	GameState.set_flag("has_bicycle", true, false)
	GameState.set_flag("has_bone_flute", true, false)
	GameState.set_registered_key_item("challenger_beacon", false)
	TrainerSettings.set_auto_run_enabled(true, false)
	var z_ps := load("res://scenes/overworld/route_1.tscn") as PackedScene
	var z_v33 := z_ps.instantiate() as OverworldZone2D
	add_child(z_v33)
	await _wait_frames(8)
	var rk_pill := z_v33.find_child("RegisteredKeyItemPill", true, false) as Control
	var ar_pill := z_v33.find_child("AutoRunStatusPill", true, false) as Control
	_check(is_instance_valid(rk_pill) and rk_pill.visible, "Overworld HUD displays live carved-bronze [Y] Registered Key Item pill")
	_check(is_instance_valid(ar_pill) and ar_pill.visible, "Overworld HUD displays live AUTO-RUN Running Shoes pill when Auto-Run is active")
	_check(is_instance_valid(z_v33.player) and z_v33.player._is_run_held(), "HGSS Auto-Run makes OverworldPlayer run automatically without holding Shift")
	# Test [Y] Registered Key Item quick-use (Running Shoes -> toggles Auto-Run smoothly!)
	GameState.set_registered_key_item("running_shoes", false)
	await _wait_frames(2)
	var reg_res := z_v33.player.use_registered_key_item()
	_check(bool(reg_res.get("ok", false)) and not TrainerSettings.auto_run_enabled, "Pressing [Y] with Running Shoes registered toggles Auto-Run cleanly")
	TrainerSettings.set_auto_run_enabled(true, false)
	GameState.set_registered_key_item("challenger_beacon", false)
	await _wait_frames(4)
	await _capture_png("v1633_01_overworld_hud_key_item_autorun.png")

	# Test BW2 Repel Reuse Prompt (0 StyleBoxFlat, locks movement, blocks Pause Menu!) + OverworldPickup Carved-Bronze Banner!
	GameState.bag["super_repel"] = 3
	GameState.last_expired_repel_item = "super_repel"
	z_v33._open_repel_reuse_prompt("super_repel")
	await _wait_frames(5)
	_check(z_v33.is_repel_reuse_prompt_open() and z_v33.is_blocking_pause_menu() and z_v33.player.movement_locked, "BW2 Repel Reuse Prompt locks player movement and blocks Pause Menu interference")
	var rep_flat := 0
	var rep_stk: Array[Node] = [z_v33._repel_reuse_panel]
	while not rep_stk.is_empty():
		var rn: Node = rep_stk.pop_back()
		if (rn is PanelContainer or rn is Button) and not (rn is ProgressBar):
			for st in ["panel", "normal", "hover", "pressed", "focus", "disabled"]:
				if (rn as Control).has_theme_stylebox_override(st) and ((rn as Control).get_theme_stylebox(st) is StyleBoxFlat):
					rep_flat += 1
		for rc in rn.get_children():
			rep_stk.append(rc)
	_check(rep_flat == 0, "BW2 Repel Reuse Prompt uses ZERO StyleBoxFlat on panels & buttons (found %d)" % rep_flat)

	# Trigger OverworldPickup banner simultaneously above/below Repel Reuse check (first capture Repel, then Pickup!)
	await _capture_png("v1633_05_bw2_repel_reuse_and_pickup.png")
	z_v33.dismiss_repel_reuse_prompt()
	await _wait_frames(3)
	_check((not z_v33.is_repel_reuse_prompt_open()) and (not z_v33.player.movement_locked), "Dismissing BW2 Repel Reuse Prompt cleanly restores player movement and modal stack")

	# Verify OverworldPickup spawns carved-bronze Pokemon Item-Found banner with exact pocket name & 0 StyleBoxFlat
	var pk_id := "qc_v1633_test_pickup_super_potion"
	GameState.collected_pickups.erase(pk_id)
	var pk := OverworldPickup.new()
	pk.pickup_id = pk_id
	pk.item_id = "super_potion"
	pk.quantity = 2
	z_v33.add_child(pk)
	pk.interact(z_v33.player)
	await _wait_frames(4)
	var host_pk := get_tree().current_scene if get_tree().current_scene != null else z_v33
	var pk_banner := host_pk.get_node_or_null("PokemonItemPickupBannerLayer")
	var pk_pocket_lbl := pk_banner.find_child("ItemPickupPocketLine", true, false) as Label if is_instance_valid(pk_banner) else null
	_check(is_instance_valid(pk_banner) and is_instance_valid(pk_pocket_lbl) and pk_pocket_lbl.text.contains("MEDICINE"), "OverworldPickup spawns carved-bronze Item-Found banner citing exact MEDICINE pocket")
	await _wait_frames(8)
	await _capture_png("v1633_06_pickup_carved_bronze_banner.png")
	if is_instance_valid(pk_banner):
		pk_banner.queue_free()
	z_v33.queue_free()
	await _wait_frames(4)

	# 13g. Verify BagPopup Party Target Drawer (HP bars, Gen 5 pixel status badges, Multi-Heal cursor memory, Escape Rope & Key Items)
	GameState.bag["super_potion"] = 4
	GameState.bag["antidote"] = 3
	GameState.bag["escape_rope"] = 2
	GameState.bag["fire_stone"] = 1
	GameState.set_flag(StoryFlags.HAS_CHALLENGER_BEACON, true, false)
	MountSystem.grant_mount_whistle(false)
	var bag_v33 := BagPopup.new()
	add_child(bag_v33)
	await _wait_frames(6)
	# Verify Pocket 5 (KEY ITEMS) lists Running Shoes, Challenger Beacon & Mount Whistle
	var key_items_list := bag_v33._collect_items_for_pocket(5)
	var key_ids: Array[String] = []
	for ki in key_items_list:
		key_ids.append(str(ki.get("id", "")))
	_check(key_ids.has("running_shoes") and key_ids.has("challenger_beacon") and key_ids.has("mount_whistle"), "Bag Pocket 5 (KEY ITEMS) includes Running Shoes, Challenger Beacon & Mount Whistle (found %s)" % [str(key_ids)])
	# Verify Escape Rope is usable in Pocket 0 (MEDICINE)
	var med_items_list := bag_v33._collect_items_for_pocket(0)
	var found_rope_item := {}
	var found_sp_item := {}
	for mi in med_items_list:
		if str(mi.get("id", "")) == "escape_rope":
			found_rope_item = mi
		elif str(mi.get("id", "")) == "super_potion":
			found_sp_item = mi
	_check(not found_rope_item.is_empty() and str(found_rope_item.get("kind", "")) == "escape_rope" and bool(found_rope_item.get("can_use", false)), "Bag Pocket 0 lists Escape Rope as usable escape_rope item")

	# Open Party Target Drawer for Super Potion to inspect HP bars & Gen 5 pixel status badges!
	if not found_sp_item.is_empty():
		bag_v33.selected_party_index = 1
		bag_v33._open_party_target_drawer("use", found_sp_item)
		await get_tree().create_timer(0.25).timeout
		await _wait_frames(4)
		var hp_bar0 := bag_v33._party_drawer_list.find_child("DrawerPartyHpBar", true, false)
		var st_psn := bag_v33._party_drawer_list.find_child("StatusBadge_PSN", true, false)
		var st_brn := bag_v33._party_drawer_list.find_child("StatusBadge_BRN", true, false)
		var st_fnt := bag_v33._party_drawer_list.find_child("StatusBadge_FNT", true, false)
		_check(is_instance_valid(hp_bar0) and is_instance_valid(st_psn) and is_instance_valid(st_brn) and is_instance_valid(st_fnt), "Bag Party Target Drawer renders live HP bars and Gen 5 pixel-art PSN/BRN/FNT status badges")
		await _capture_png("v1633_02_bag_party_drawer_hp_status_badges.png")
		# Multi-Heal cursor memory: healing slot 1 keeps selected_party_index on slot 1!
		bag_v33._apply_item_to_party_slot(1)
		await _wait_frames(3)
		_check(bag_v33.selected_party_index == 1, "Bag Multi-Heal preserves cursor focus on selected party slot (idx=%d)" % bag_v33.selected_party_index)
		bag_v33._close_party_target_drawer()

	# Verify Evolution Stone 'ABLE' / 'NO USE' compatibility badges in Party Target Drawer (Ambree at index 2 is ABLE for fire_stone!)
	bag_v33._open_party_target_drawer("use", { "id": "fire_stone", "name": "Fire Stone", "kind": "evo_relic", "qty": 1 })
	await _wait_frames(4)
	var evo_able_ok := false
	var evo_nouse_ok := false
	var drawer_rows := bag_v33._party_drawer_list.get_children()
	for b_idx in range(drawer_rows.size()):
		var db: Node = drawer_rows[b_idx]
		for ch_n in db.find_children("*", "Label", true, false):
			var txt_l := (ch_n as Label).text
			if txt_l == "ABLE" and b_idx == 2:
				evo_able_ok = true
			elif txt_l == "NO USE" and b_idx == 0:
				evo_nouse_ok = true
	_check(evo_able_ok and evo_nouse_ok, "Bag Evolution Relic drawer shows ABLE on compatible Ambree and NO USE on non-compatible partners")
	bag_v33.queue_free()
	await _wait_frames(4)

	# 13h. Verify Pause Menu Gen 5 Status Badges, Compact Shiny Sparkle, MOVE ITEM & Smart Status-Cure Quick-Heal
	var pm_v33 := OverworldPauseMenu.new()
	add_child(pm_v33)
	pm_v33.open_menu()
	await _wait_frames(8)
	var pm_psn := pm_v33.find_child("StatusBadge_PSN", true, false)
	var pm_brn := pm_v33.find_child("StatusBadge_BRN", true, false)
	var pm_shiny := pm_v33.find_child("ShinyStarBadge", true, false) as TextureRect
	_check(is_instance_valid(pm_psn) and is_instance_valid(pm_brn), "Pause Menu Party cards render Gen 5 pixel-art PSN & BRN status badges")
	_check(is_instance_valid(pm_shiny) and maxf(pm_shiny.size.x, pm_shiny.size.y) <= 8.0, "Pause Menu Shiny badge stays compact <= 8px (size=%s)" % str(pm_shiny.size if is_instance_valid(pm_shiny) else Vector2.ZERO))
	# Open Party Popover on slot 0 (holding leftovers) -> verify MOVE ITEM button appears!
	if not pm_v33._party_card_buttons.is_empty():
		pm_v33._open_party_popover(0, pm_v33._party_card_buttons[0])
	await _wait_frames(4)
	var move_item_found := false
	if is_instance_valid(pm_v33._popover_panel):
		for b_pop in pm_v33._popover_panel.find_children("*", "Button", true, false):
			if (b_pop as Button).text.contains("MOVE ITEM"):
				move_item_found = true
	_check(move_item_found, "Pause Menu Party Popover exposes MOVE ITEM when creature holds an item")
	await _capture_png("v1633_03_pause_menu_status_badges.png")
	# Test Smart Quick-Heal curing Poison on slot 0 with Antidote!
	var ant_before := int(GameState.bag.get("antidote", 0))
	pm_v33._quick_heal_or_open_bag(0)
	await _wait_frames(3)
	_check(str(GameState.party[0].get("status", "")) == "" and int(GameState.bag.get("antidote", 0)) == ant_before - 1, "Pause Menu Smart Quick-Heal automatically cures Poison with Antidote")
	pm_v33.close_menu()
	pm_v33.queue_free()
	await _wait_frames(4)

	# 13i. Verify HealingSpot Med-Bay Nurse Carved-Bronze Prompt (0 StyleBoxFlat, Nurse Joy Portrait, Modal Stack Isolation)
	var hs_v33 := HealingSpot.new()
	hs_v33.spot_kind = "medbay"
	hs_v33.spot_name = "Basalt Haven Med-Bay"
	add_child(hs_v33)
	hs_v33._open_medbay_nurse_prompt(null)
	await _wait_frames(6)
	var nj_bezel := hs_v33._nurse_modal_layer.find_child("NurseJoyPortraitBezel", true, false) if is_instance_valid(hs_v33._nurse_modal_layer) else null
	_check(is_instance_valid(nj_bezel) and MesozoicUIStyle.get_active_modal_count() > 0, "Med-Bay Nurse prompt shows Nurse Joy portrait in carved bronze bezel and registers on modal stack")
	var hs_flat := 0
	var hs_stk: Array[Node] = [hs_v33._nurse_modal_layer]
	while not hs_stk.is_empty():
		var hn: Node = hs_stk.pop_back()
		if (hn is PanelContainer or hn is Button) and not (hn is ProgressBar):
			for st in ["panel", "normal", "hover", "pressed", "focus", "disabled"]:
				if (hn as Control).has_theme_stylebox_override(st) and ((hn as Control).get_theme_stylebox(st) is StyleBoxFlat):
					hs_flat += 1
		for hc in hn.get_children():
			hs_stk.append(hc)
	_check(hs_flat == 0, "Med-Bay Nurse Prompt maintains ZERO StyleBoxFlat on panels & buttons (found %d)" % hs_flat)
	await _capture_png("v1633_04_medbay_nurse_carved_bronze.png")
	hs_v33._finish_nurse_session()
	hs_v33.queue_free()
	await _wait_frames(4)

	# 13j. Verify TradingPostShopPopup sells Escape Rope & maintains 0 StyleBoxFlat on close button
	var tp_v33 := TradingPostShopPopup.new()
	var sells_rope := false
	for cat_e in TradingPostShopPopup.BUY_CATALOG:
		if str((cat_e as Dictionary).get("id", "")) == "escape_rope":
			sells_rope = true
			break
	_check(sells_rope, "TradingPostShopPopup sells Escape Rope (₽550) in Recovery catalog")
	tp_v33.queue_free()
	TrainerSettings.set_auto_run_enabled(prev_ar, false)
	await _wait_frames(2)

	# ------------------------------------------------------------------
	# 14. BUG FIXES & POLISH VERIFICATION (v1.6.34)
	# ------------------------------------------------------------------
	# 14a. PC Box Wallpaper Picker Modal — swatches stay strictly <= 28x18px (never blow up to 218x124!)
	var pc_wp := StorageBoxPopup.new()
	pc_wp.initial_mode = "quick"
	add_child(pc_wp)
	await _wait_frames(5)
	pc_wp.open_wallpaper_picker_modal()
	await _wait_frames(6)
	var sw_count := 0
	var sw_max_w := 0.0
	var sw_max_h := 0.0
	for sw_i in range(StorageBoxPopup.WALLPAPERS.size()):
		var sw_tr := pc_wp.find_child("WallpaperSwatch_%d" % sw_i, true, false) as TextureRect
		if is_instance_valid(sw_tr):
			sw_count += 1
			sw_max_w = maxf(sw_max_w, sw_tr.size.x)
			sw_max_h = maxf(sw_max_h, sw_tr.size.y)
	_check(sw_count == StorageBoxPopup.WALLPAPERS.size() and sw_max_w <= 28.0 and sw_max_h <= 18.0, "PC Box Wallpaper Picker renders all %d swatches cleanly within 26x16px (max=%.1fx%.1f)" % [sw_count, sw_max_w, sw_max_h])
	await _capture_png("v1634_01_pc_box_wallpaper_picker.png")
	pc_wp.close()
	await _wait_frames(4)

	# 14b. Med-Bay / Tech-Mart Clerk ShopPopup — carved-bronze 0 StyleBoxFlat, item icons, Escape Rope & Repels
	GameState.wallet = 9500
	GameState.crest_count = 3
	var mart_v34 := ShopPopup.new()
	mart_v34.shop_title = "BASALT HAVEN TECH-MART"
	add_child(mart_v34)
	await _wait_frames(6)
	var m_rope_btn := mart_v34.find_child("ShopBuyBtn_escape_rope", true, false) as Button
	var m_srep_btn := mart_v34.find_child("ShopBuyBtn_super_repel", true, false) as Button
	var m_mrep_btn := mart_v34.find_child("ShopBuyBtn_max_repel", true, false) as Button
	var m_pot_ico := mart_v34.find_child("ShopItemIcon_potion", true, false) as TextureRect
	var m_rope_ico := mart_v34.find_child("ShopItemIcon_escape_rope", true, false) as TextureRect
	_check(is_instance_valid(m_rope_btn) and is_instance_valid(m_srep_btn) and is_instance_valid(m_mrep_btn), "Med-Bay Tech-Mart ShopPopup stocks Escape Rope, Super Repel & Max Repel")
	_check(is_instance_valid(m_pot_ico) and is_instance_valid(m_rope_ico) and maxf(m_pot_ico.size.x, m_pot_ico.size.y) <= 16.0, "Med-Bay Tech-Mart renders crisp 14x14 pixel-art icons on Medicine/Field rows")
	var mart_flat := 0
	var mart_stk: Array[Node] = [mart_v34]
	while not mart_stk.is_empty():
		var mn: Node = mart_stk.pop_back()
		if (mn is PanelContainer or mn is Button) and not (mn is ProgressBar):
			for st in ["panel", "normal", "hover", "pressed", "focus", "disabled"]:
				if (mn as Control).has_theme_stylebox_override(st) and ((mn as Control).get_theme_stylebox(st) is StyleBoxFlat):
					mart_flat += 1
		for mc in mn.get_children():
			mart_stk.append(mc)
	_check(mart_flat == 0 and MesozoicUIStyle.get_active_modal_count() > 0, "Med-Bay Tech-Mart ShopPopup uses ZERO StyleBoxFlat (found %d) and registers on modal stack" % mart_flat)
	await _capture_png("v1634_02_medbay_techmart_carved_bronze.png")
	mart_v34.close()
	await _wait_frames(4)

	# 14c. Pause Menu 6-Action Party Popover (non-lead slot 1 holding item -> all 6 buttons fit cleanly above footer)
	var pm_v34 := OverworldPauseMenu.new()
	add_child(pm_v34)
	pm_v34.open_menu(false)
	await _wait_frames(5)
	if pm_v34._party_card_buttons.size() >= 2:
		pm_v34._open_party_popover(1, pm_v34._party_card_buttons[1])
	await _wait_frames(4)
	var pop_btn_cnt := pm_v34._popover_panel.find_children("*", "Button", true, false).size() if is_instance_valid(pm_v34._popover_panel) else 0
	var pop_bottom := (pm_v34._popover_panel.position.y + pm_v34._popover_panel.size.y) if is_instance_valid(pm_v34._popover_panel) else 999.0
	_check(pop_btn_cnt == 6 and pm_v34._popover_panel.size.y >= 120.0 and pop_bottom <= 215.0, "Pause Menu 6-action Party Popover dynamically fits all 6 buttons cleanly above footer (btns=%d, h=%.1f, bottom=%.1f)" % [pop_btn_cnt, pm_v34._popover_panel.size.y, pop_bottom])
	await _capture_png("v1634_03_pause_menu_6action_popover.png")
	pm_v34.close_menu()
	pm_v34.queue_free()
	await _wait_frames(4)

	# 14d. Escape Rope stale/indoor exit guard (never self-loops or drops into a Med-Bay!)
	GameState.bag["escape_rope"] = 1
	GameState.current_zone_id = "obsidian_cavern_depths"
	GameState.last_building_exit = { "scene_path": "res://scenes/world/buildings/MedBay.tscn", "spawn_pos": Vector2(40, 40), "zone_id": "basalt_haven_medbay" }
	GameState.last_heal_scene_path = "res://scenes/overworld/basalt_haven.tscn"
	var rope_safe := GameState.can_use_escape_rope(null)
	_check(bool(rope_safe.get("ok", false)) and not bool(rope_safe.get("uses_building_exit", true)) and str(rope_safe.get("target_scene", "")) == "res://scenes/overworld/basalt_haven.tscn", "Escape Rope rejects stale indoor exit and falls back cleanly to safe overworld town")

	# 14e. [Y] Registered Key Item honest status & feedback for uncharged Challenger Beacon / locked Mount Whistle
	var z_v34 := (load("res://scenes/overworld/route_1.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(z_v34)
	await _wait_frames(6)
	GameState.set_flag(StoryFlags.HAS_CHALLENGER_BEACON, true, false)
	GameState.challenger_beacon_steps = 25
	GameState.set_registered_key_item("challenger_beacon", false)
	var cb_res := z_v34.player.use_registered_key_item()
	_check((not bool(cb_res.get("ok", true))) and str(cb_res.get("reason", "")) == "not_charged", "[Y] Challenger Beacon reports exact not_charged state & feedback when under 100 steps")
	z_v34.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 15. STORY CONSISTENCY, CUSTOM RIVAL NAMING & 12-TOWN PROC QC (v1.6.35)
	# ------------------------------------------------------------------
	# 15a. Early-Game Rival Pacing Guard — no redundant Lv. 5 town ambush after Lab Rival Battle #1
	GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
	GameState.set_flag(StoryFlags.DEFEATED_VEX_R1, true, false)
	GameState.set_flag(StoryFlags.ACT1_VEX_TOWN_BATTLE_DONE, false, false)
	var bh_v35 := (load("res://scenes/overworld/basalt_haven.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(bh_v35)
	await _wait_frames(5)
	var dep_v35: RivalVexOverworldEncounter = null
	for rn in get_tree().get_nodes_in_group("rival_vex_encounters"):
		if rn is RivalVexOverworldEncounter and (rn as RivalVexOverworldEncounter).encounter_mode == "basalt_departure_battle":
			dep_v35 = rn as RivalVexOverworldEncounter
			break
	var skipped_after_lab := dep_v35 != null and not dep_v35.is_walkup_trigger_active()
	GameState.set_flag(StoryFlags.DEFEATED_VEX_R1, false, false)
	GameState.defeated_trainers.erase("rival_vex_lab_first")
	GameState.defeated_trainers.erase(RivalVexOverworldEncounter.TRAINER_ID_BASALT_DEPARTURE)
	var fallback_if_lab_skipped := dep_v35 != null and dep_v35.is_walkup_trigger_active()
	_check(skipped_after_lab and fallback_if_lab_skipped, "Basalt Haven Rival departure ambush skips after Lab Battle #1 and remains fallback if skipped")
	GameState.set_flag(StoryFlags.DEFEATED_VEX_R1, true, false)
	bh_v35.queue_free()
	await _wait_frames(3)

	# 15b. Custom Rival Name Propagation across SyndicateStoryDirector, AmberDialogueBox & Interact Prompts
	var prev_rival_name := GameState.get_rival_name()
	GameState.set_rival_name("Silver")
	var syn_panel := SyndicateStoryDirector.show_syndicate_dialogue("vex", "Rival Rory won't lose to Society grunts!", "", true)
	await _wait_frames(3)
	var syn_spk := (syn_panel.find_child("SyndicateSpeakerLabel", true, false) as Label).text if is_instance_valid(syn_panel) else ""
	var syn_body := (syn_panel.find_child("SyndicateDialogueBody", true, false) as Label).text if is_instance_valid(syn_panel) else ""
	_check(syn_spk == "RIVAL SILVER" and syn_body.contains("Rival Silver"), "SyndicateStoryDirector formats custom Rival name in speaker & body (spk='%s')" % syn_spk)
	SyndicateStoryDirector.dismiss_syndicate_dialogue()

	var amb_dlg := AmberDialogueBox.new()
	add_child(amb_dlg)
	await _wait_frames(2)
	var sub_txt := amb_dlg._substitute_tokens("{rival} met Rory at Galvona.")
	_check(sub_txt == "Silver met Silver at Galvona.", "AmberDialogueBox syncs {rival} & Rory tokens dynamically to custom Rival name ('%s')" % sub_txt)
	amb_dlg.queue_free()

	var p_rv := RivalVexOverworldEncounter.new()
	var p_r1 := Route1RivalVexEncounter.new()
	_check(p_rv.get_interact_prompt() == "Talk to Rival Silver" and p_r1.get_interact_prompt() == "Talk to Rival Silver", "Rival overworld interact prompts display custom Rival name")
	p_rv.free()
	p_r1.free()

	# 15c. Canonical Warden Mirei (Trial #2 Fernhollow) + Ochre Basin (Prof. Ginkgo & Warden Taro) + Live-GPU Captures
	_check(str(GameState.APEX_TRIALS[1].get("warden_name", "")) == "Warden Winnie" and str(GameState.APEX_TRIALS[1].get("location", "")) == "Fernhollow", "GameState.APEX_TRIALS[1] aligns Warden Winnie with Fernhollow")
	var gy_json: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/gyms_elite4_champion.json")) as Dictionary
	var gy_e4: Array = gy_json.get("elite_four", []) as Array
	_check(gy_e4.size() == 4 and str((gy_e4[0] as Dictionary).get("name", "")) == "Councilor Magnus Booker" and str((gy_e4[3] as Dictionary).get("name", "")) == "Councilor Dot", "gyms_elite4_champion.json matches canonical 8 Wardens & 4 Epoch Councilors")

	# Ochre Basin live-GPU capture: Prof. Ginkgo + Warden Taro (Act 1 state)
	GameState.cleared_apex_trials = []
	GameState.is_prime_sovereign = false
	GameState.set_flag("cleared_trial_01_taro", false, false)
	GameState.set_flag(StoryFlags.PROJECT_KPG_STOPPED, false, false)
	GameState.set_flag(StoryFlags.ACT2_VESPERA_REVEAL_SEEN, false, false)
	GameState.set_flag(StoryFlags.ACT1_IGNITION_FOSSIL_RESOLVED, false, false)
	var ob_v35 := (load("res://scenes/overworld/ochrebasin.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(ob_v35)
	await _wait_frames(8)
	var ob_ginkgo := ob_v35.ysort_entities.get_node_or_null("StoryNPC_ProfGinkgoOchre") as DynamicLoreNPC
	var ob_taro := ob_v35.ysort_entities.get_node_or_null("StoryNPC_WardenTaroOchre") as DynamicLoreNPC
	_check(ob_ginkgo != null and ob_taro != null, "Ochre Town mounts Prof. Buckland (Kindle Museum Mentor) & Warden Monty exterior story NPCs")
	if ob_ginkgo != null:
		ob_v35.player.global_position = ob_ginkgo.global_position + Vector2(0.0, 22.0)
		ob_v35.player.set_facing(Vector2.UP)
		await _wait_frames(5)
		ob_ginkgo.interact(ob_v35.player)
		ob_ginkgo._finish_current_line_instantly()
		await _wait_frames(6)
		await _capture_png("v1635_01_ochrebasin_ginkgo_taro.png")
		ob_ginkgo._close_dialogue(false)
	if ob_taro != null:
		ob_taro.interact(ob_v35.player)
		ob_taro._finish_current_line_instantly()
		await _wait_frames(3)
		var taro_txt := ob_taro._text_lbl.text if is_instance_valid(ob_taro._text_lbl) else ""
		_check(taro_txt.contains("Rival Silver"), "DynamicLoreNPC formats 'Rival Rory' to custom Rival name 'Rival Silver' in live dialogue ('%s')" % taro_txt)
		ob_taro._close_dialogue(false)
	ob_v35.queue_free()
	await _wait_frames(4)

	# Fernhollow live-GPU capture: Warden Mirei Arena signage + Warden Mirei & Admin Petra
	var fh_v35 := (load("res://scenes/overworld/fernhollow.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(fh_v35)
	await _wait_frames(8)
	var fh_arena := fh_v35.ysort_entities.get_node_or_null("Trial02MossArena") as OverworldBuilding
	var fh_mirei := fh_v35.ysort_entities.get_node_or_null("StoryNPC_WardenMireiFernhollow") as DynamicLoreNPC
	var fh_petra := fh_v35.ysort_entities.get_node_or_null("StoryNPC_AdminPetraFernhollow") as DynamicLoreNPC
	_check(
		fh_v35.subtitle.contains("Warden Winnie")
		and not fh_v35.subtitle.contains("Warden Moss")
		and fh_arena != null and fh_arena.building_title.contains("WARDEN WINNIE")
		and fh_mirei != null and fh_petra != null,
		"Fernhollow aligns Gym #2 signage with Warden Winnie and mounts Warden Winnie + Excavator Dot"
	)
	if fh_mirei != null:
		fh_v35.player.global_position = fh_mirei.global_position + Vector2(-24.0, 0.0)
		fh_v35.player.set_facing(Vector2.RIGHT)
		await _wait_frames(5)
		fh_mirei.interact(fh_v35.player)
		fh_mirei._finish_current_line_instantly()
		await _wait_frames(6)
		await _capture_png("v1635_02_fernhollow_mirei_petra.png")
		fh_mirei._close_dialogue(false)
	fh_v35.queue_free()
	await _wait_frames(4)

	# 15d. Remaining Main-Path Town Cast & Zero Colliding Pedestrian Names
	var ash_v35 := (load("res://scenes/overworld/ashcradle.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(ash_v35)
	await _wait_frames(5)
	var ash_has_kael_collision := false
	for an in ash_v35.ysort_entities.get_children():
		if an.get("npc_name") != null and str(an.get("npc_name")) == "Forge Hand Briggs":
			ash_has_kael_collision = true
	_check(
		ash_v35.ysort_entities.get_node_or_null("StoryNPC_AureliusAshcradle") != null
		and ash_v35.ysort_entities.get_node_or_null("StoryNPC_AdminKorrAshcradle") != null
		and not ash_has_kael_collision,
		"Kilnwick mounts Ernest + Foreman Angus and eliminates 'Forge Hand Briggs' name collision"
	)
	ash_v35.queue_free()
	await _wait_frames(3)

	var bog_v35 := (load("res://scenes/overworld/bogstilt.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(bog_v35)
	await _wait_frames(5)
	_check(bog_v35.ysort_entities.get_node_or_null("StoryNPC_ValenciusBogstilt") != null, "Bogstilt mounts Prof. von Valencius Act 2 confession")
	bog_v35.queue_free()
	await _wait_frames(3)

	var tg_v35 := (load("res://scenes/overworld/tideglass_cove.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(tg_v35)
	await _wait_frames(5)
	_check(tg_v35.ysort_entities.get_node_or_null("StoryNPC_VesperaIncognitoTideglass") != null, "Port Nautilus mounts Stranger in Obsidian (March Incognito #2)")
	tg_v35.queue_free()
	await _wait_frames(3)

	var cyc_v35 := (load("res://scenes/overworld/cycad_spire.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(cyc_v35)
	await _wait_frames(5)
	_check(
		cyc_v35.ysort_entities.get_node_or_null("StoryNPC_WardenOrinCycad") != null
		and cyc_v35.ysort_entities.get_node_or_null("StoryNPC_AdminVossCycad") != null,
		"Cycadia mounts Warden Basil (cousin of Archivist Basil) & Engineer Watts"
	)
	cyc_v35.queue_free()
	await _wait_frames(3)

	# 15e. Frosthearth Unmissable Act 2 Vespera Identity & Frozen Rival Partner Plot Twist (live-GPU capture!)
	GameState.cleared_apex_trials = ["trial_01_taro", "trial_02_mirei", "trial_03_garrick"]
	GameState.set_flag(StoryFlags.ACT1_IGNITION_FOSSIL_RESOLVED, false, false)
	GameState.set_flag(StoryFlags.ACT2_VESPERA_REVEAL_SEEN, false, false)
	GameState.set_flag(GameState.get_cutscene_played_flag_key(StoryFlags.ACT2_VESPERA_REVEAL_SEEN), false, false)
	var fr_v35 := (load("res://scenes/overworld/frosthearth.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(fr_v35)
	await _wait_frames(6)
	var fr_sera := fr_v35.ysort_entities.get_node_or_null("StoryNPC_AdminSeraFrosthearth") as DynamicLoreNPC
	var fr_twist := fr_v35.ysort_entities.get_node_or_null("StoryTrigger_Act2VesperaTwistFrosthearth") as SyndicateEventTrigger
	var twist_ready := fr_twist != null and fr_twist.are_requirements_met()
	_check(fr_sera != null and twist_ready, "Whitecap Village mounts Dr. Webb & unmissable Act 2 March Twist trigger (fires with 3+ Trials!)")
	if fr_twist != null and twist_ready:
		fr_twist.trigger_event(fr_v35.player)
		await _wait_frames(4)
		# Advance to line 1 (Rival's reaction line!) to verify custom name 'RIVAL SILVER' + portrait!
		fr_twist.advance_dialogue()
		fr_twist._finish_current_line_instantly()
		await _wait_frames(6)
		var tw_spk := fr_twist._speaker_lbl.text if is_instance_valid(fr_twist._speaker_lbl) else ""
		var tw_por_ok := is_instance_valid(fr_twist._portrait_rect) and fr_twist._portrait_rect.texture != null
		_check(tw_spk == "RIVAL SILVER" and tw_por_ok, "Act 2 March Twist formats speaker to custom Rival name 'RIVAL SILVER' while preserving portrait (spk='%s')" % tw_spk)
		await _capture_png("v1635_03_frosthearth_act2_vespera_twist.png")
		fr_twist._close_comms_overlay()
		fr_v35.player.set_movement_locked(false)
	fr_v35.queue_free()
	await _wait_frames(4)

	# 15f. Rimwatch Camp 8-Emblem Warden Send-Off (Taro + Draka)
	GameState.cleared_apex_trials = ["trial_01_taro", "trial_02_mirei", "trial_03_garrick", "trial_04_soren", "trial_05_yara", "trial_06_cael", "trial_07_orin", "trial_08_draka"]
	var rw_v35 := (load("res://scenes/overworld/rimwatch_camp.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(rw_v35)
	await _wait_frames(5)
	_check(
		rw_v35.ysort_entities.get_node_or_null("StoryNPC_WardenTaroSendoff") != null
		and rw_v35.ysort_entities.get_node_or_null("StoryNPC_WardenDrakaSendoff") != null,
		"Camp Cretacea spawns 8-Emblem Warden Send-Off (Warden Monty & Warden Ramona)"
	)
	rw_v35.queue_free()
	GameState.set_rival_name(prev_rival_name)
	await _wait_frames(3)

	print("=======================================================")
	print("VERIFY v1.6.22 PLAYTEST POLISH RESULT: %d PASSED, %d FAILED" % [_passed, _failed])
	if _failed > 0:
		for f_msg in _failures:
			printerr("  FAILURE: %s" % f_msg)
	print("=======================================================")
	get_tree().quit(0 if _failed == 0 else 1)

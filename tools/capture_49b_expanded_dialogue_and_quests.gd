extends Node

## End-to-End Verification & Visual Capture for 49b: Expanded NPC Dialogue, Fusion Reactions,
## Town Notice Board Micro-Quests, 3-Stage Trainer & Era/Accord Lore, and Mystery Dungeon Follower Box.

const OUT_MAIN := "res://_visual_check/49b_expanded_dialogue_and_quests.png"
const OUT_BOARD := "res://_visual_check/49b_notice_board_microquest.png"
const OUT_FOLLOWER := "res://_visual_check/49b_follower_bond_box.png"

var _fails: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("[PASS] %s" % msg)
	else:
		_fails.append(msg)
		push_error("[FAIL] %s" % msg)


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

	# 1. BootValidator (0 errors)
	var bv_rep: Dictionary = BootValidator.run_validation(true)
	_check(bool(bv_rep.get("passed", false)) and int(bv_rep.get("error_count", 1)) == 0,
		"BootValidator passed with 0 errors (%d checks)" % int(bv_rep.get("checks_run", 0)))

	# 2. Verify 3-stage trainer dialogue JSON for all 5 archetypes
	for arch in ["ruin_maniac", "storm_chaser", "reef_diver", "veteran_tamer", "team_talon_grunt"]:
		var s3 := DialogueDatabase.get_trainer_3stage_dialogue("", arch, arch)
		var pre: PackedStringArray = s3.get("pre_battle", PackedStringArray()) as PackedStringArray
		var defeat: String = str(s3.get("in_battle_defeat", ""))
		var post: PackedStringArray = s3.get("post_battle", PackedStringArray()) as PackedStringArray
		_check(not pre.is_empty() and not defeat.is_empty() and not post.is_empty() and pre[0] != defeat and defeat != post[0],
			"3-stage trainer dialogue valid & distinct for archetype '%s'" % arch)

	# 3. Verify Splicer/Kid/Elder NPCs in Tideglass Cove & Cycad Spire, and 4 Lore Keepers in Frosthearth/Drakeperch/Rimwatch
	for sp_check in [
		["res://scenes/overworld/tideglass_cove.tscn", ["TideglassSplicerScholar", "TideglassDockKid", "TideglassOldCaptain"]],
		["res://scenes/overworld/cycad_spire.tscn", ["CycadSplicerLead", "CycadCanopyKid", "CycadSkepticalElder"]],
		["res://scenes/overworld/frosthearth.tscn", ["FrosthearthEraChronicler"]],
		["res://scenes/overworld/drakeperch.tscn", ["DrakeperchCretaceousSage"]],
		["res://scenes/overworld/rimwatch_camp.tscn", ["RimwatchWorldhearthOracle", "RimwatchAccordHistorian"]],
	]:
		var ps := ResourceLoader.load(str(sp_check[0])) as PackedScene
		var z := ps.instantiate() as OverworldZone2D
		z.ysort_entities = z.get_node_or_null("YSortEntities") as Node2D
		LivingTownsPopulator.populate_zone(z)
		for nm in (sp_check[1] as Array):
			var nd := z.ysort_entities.get_node_or_null(str(nm)) as TownWalkerNPC
			_check(nd != null, "Spawned %s in %s" % [str(nm), str(sp_check[0]).get_file()])
			if nd != null and nd.reaction_persona == "lore_keeper":
				var lr := nd.resolve_active_dialogue()
				var lns: PackedStringArray = lr.get("lines", PackedStringArray()) as PackedStringArray
				_check(lns.size() >= 3, "Lore keeper %s has %d myth lines" % [nd.npc_name, lns.size()])
		z.free()

	# 4. Prepare a real Fire/Water Fused Partner (Kindlony + Finnyx) in GameState & load Basalt Haven (HD-2D!)
	GameState.trainer_name = "Aurora"
	GameState.gold = 2450
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true, false)
	GameState.party.clear()
	var m_head := GameState.create_creature("kindlony", 14)
	var m_body := GameState.create_creature("finnyx", 14)
	var m_rock := GameState.create_creature("tricerock", 12)
	GameState.party.append(m_head)
	GameState.party.append(m_body)
	GameState.party.append(m_rock)
	var fuse_res := GameState.fuse_party_members(0, 1, FusionSpriteBuilder.VARIANT_BADASS, 0, false)
	_check(bool(fuse_res.get("ok", false)), "Created live Fire/Water fused partner: %s" % str((fuse_res.get("creature", {}) as Dictionary).get("display_name", "?")))
	GameState.current_zone_id = "basalt_haven"
	GameState.current_overworld_weather = GameState.Weather.NONE
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(12.5, true)
	if TrainerSettings != null:
		TrainerSettings.text_speed = "instant"

	var basalt_ps := ResourceLoader.load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var zone := basalt_ps.instantiate() as OverworldZone2D
	add_child(zone)
	for _i in range(8):
		await get_tree().process_frame
	# Ensure crisp sunny midday weather matches the visible Basalt Haven scene after zone _ready()
	GameState.current_overworld_weather = GameState.Weather.NONE

	# Verify Splicer Intern Kiki, Sprout Kid Pip & Elder Marlo react to our Double Fusion AND Triple Fusion!
	var kiki := zone.ysort_entities.get_node_or_null("BasaltSplicerScout") as TownWalkerNPC
	var pip := zone.ysort_entities.get_node_or_null("BasaltCuriousKid") as TownWalkerNPC
	var marlo := zone.ysort_entities.get_node_or_null("BasaltSkepticalElder") as TownWalkerNPC
	_check(kiki != null and pip != null and marlo != null, "Basalt Haven has Splicer Researcher, Curious Kid, and Skeptical Elder")
	if kiki != null:
		var kd := kiki.resolve_active_dialogue()
		var kl: PackedStringArray = kd.get("lines", PackedStringArray()) as PackedStringArray
		_check(str(kd.get("stage", "")) == "double_fusion" and kl.size() >= 2,
			"Splicer Intern Kiki detects double fusion: %s" % (kl[0] if not kl.is_empty() else ""))
	if pip != null:
		var pd := pip.resolve_active_dialogue()
		_check(str(pd.get("stage", "")) == "double_fusion", "Sprout Kid Pip detects double fusion")
	if marlo != null:
		var md := marlo.resolve_active_dialogue()
		_check(str(md.get("stage", "")) == "double_fusion", "Elder Marlo detects double fusion")

	# Verify Triple Fusion reaction path too!
	var fake_triple := {
		"species_id": "trinity_apex",
		"name": "Pyrotyrant",
		"types": ["Fire", "Water", "Grass"],
		"type": "Fire",
		"is_fused": true,
		"is_triple_fused": true,
		"head_name": "Kindlony",
		"body_name": "Finnyx",
		"third_name": "Cycylo",
	}
	var tri_lines := DialogueDatabase.build_fusion_reaction_lines("splicer_researcher", fake_triple, "Cycad Spire")
	_check(tri_lines.size() >= 2 and tri_lines[0].contains("TRI-CORE"), "Triple fusion triggers dedicated Tri-Core researcher reaction")

	# 5. Verify Town Notice Board Micro-Quest lifecycle (accept -> complete -> gold + Heavy Balls granted!)
	var board := zone.ysort_entities.get_node_or_null("TownNoticeBoard") as TownNoticeBoard
	_check(board != null and board.has_micro_quest(), "Basalt Haven TownNoticeBoard has Help-Desk micro-quest")
	if board != null:
		var gold_before := GameState.gold
		var balls_before := int(GameState.bag.get("heavy_ball", 0))
		var acc := board.accept_micro_quest()
		_check(bool(acc.get("ok", false)), "Accepted Basalt Haven Help-Desk micro-quest")
		var comp := board.try_complete_micro_quest()
		_check(bool(comp.get("ok", false)) and GameState.gold == gold_before + 600 and int(GameState.bag.get("heavy_ball", 0)) == balls_before + 3,
			"Completed micro-quest & granted +600G + 3x Heavy Ball")
		# Reset flags so the Notice Board screenshot shows READY TO CLAIM!
		GameState.set_flag("mq_completed_mq_basalt_forge_heat", false, false)
		GameState.set_flag("mq_accepted_mq_basalt_forge_heat", false, false)

	# 6. Verify Mystery Dungeon [E] Follower Interaction across biomes, weather & campfire + live facing detection!
	if is_instance_valid(zone.player) and is_instance_valid(zone.follower):
		var rx_frost := zone.follower.get_mystery_dungeon_reaction("frosthearth", "clear", 0)
		var rx_ash := zone.follower.get_mystery_dungeon_reaction("ashcradle", "clear", 0)
		var rx_rain := zone.follower.get_mystery_dungeon_reaction("basalt_haven", "rain", 0)
		var rx_fire := zone.follower.get_mystery_dungeon_reaction("fernhollow", "clear", 1)
		_check(str(rx_frost.get("text", "")).to_lower().contains("snow") or str(rx_frost.get("text", "")).to_lower().contains("frost"),
			"Follower reacts to Frosthearth snow: %s" % str(rx_frost.get("text", "")))
		_check(str(rx_ash.get("text", "")).to_lower().contains("volcanic") or str(rx_ash.get("text", "")).to_lower().contains("steam"),
			"Follower reacts to Ashcradle volcanic heat: %s" % str(rx_ash.get("text", "")))
		_check(str(rx_rain.get("text", "")).to_lower().contains("rain") or str(rx_rain.get("text", "")).to_lower().contains("puddle"),
			"Follower reacts to rain weather: %s" % str(rx_rain.get("text", "")))
		_check(str(rx_fire.get("text", "")).to_lower().contains("campfire") or str(rx_fire.get("text", "")).to_lower().contains("stew"),
			"Follower reacts to campfire warmth: %s" % str(rx_fire.get("text", "")))

		# Position player cleanly in the open sunlit plaza facing Splicer Intern Kiki with fused follower beside them!
		if kiki != null:
			kiki.patrol_waypoints = PackedVector2Array([Vector2(352.0, 266.0)])
			kiki.position = Vector2(352.0, 266.0)
			kiki.facing_dir = Vector2.DOWN
		zone.player.global_position = Vector2(352.0, 290.0)
		zone.player.set_facing(Vector2.UP)
		zone.follower.global_position = Vector2(328.0, 290.0)
		zone.follower.sync_with_lead_party_member()
		for _j in range(10):
			await get_tree().process_frame

		# Test facing follower detection ([E] facing LEFT toward follower!)
		zone.player.set_facing(Vector2.LEFT)
		await get_tree().physics_frame
		var det := zone.player.get_detected_interactable()
		_check(det == zone.follower, "Facing follower detects OverworldFollowerDinosaur for [E] interaction")

		# Capture C: Mystery Dungeon Follower Bond Box
		zone.follower.interact(zone.player)
		for _k in range(6):
			await get_tree().process_frame
		await _snap(OUT_FOLLOWER)
		zone.follower._close_bond_box()
		await get_tree().process_frame

		# Capture B: Basalt Haven Town Notice Board & Help-Desk Micro-Quest modal
		if board != null:
			zone.player.set_facing(Vector2.UP)
			board.interact(zone.player)
			for _m in range(6):
				await get_tree().process_frame
			await _snap(OUT_BOARD)
			board._close_modal()
			await get_tree().process_frame

		# Capture A (PRIMARY 49b): Splicer Intern Kiki reacting to our live Fire/Water Fused Partner in HD-2D Basalt Haven!
		if kiki != null:
			zone.player.global_position = Vector2(352.0, 290.0)
			zone.player.set_facing(Vector2.UP)
			zone.follower.global_position = Vector2(326.0, 290.0)
			kiki.facing_dir = Vector2.DOWN
			kiki.interact(zone.player)
			for _n in range(8):
				await get_tree().process_frame
			await _snap(OUT_MAIN)
			kiki._close_dialogue(false)

	print("=== 49B SUMMARY: %d FAILS ===" % _fails.size())
	for f in _fails:
		print("  FAIL: %s" % f)
	get_tree().quit(0 if _fails.is_empty() else 1)


func _snap(res_path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var abs_p := ProjectSettings.globalize_path(res_path)
	DirAccess.make_dir_recursive_absolute(abs_p.get_base_dir())
	img.save_png(abs_p)
	print("[CAPTURED] %s (%dx%d)" % [abs_p, img.get_width(), img.get_height()])

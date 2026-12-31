extends Node

## Automated End-to-End Verification Suite for All 8 Classic Overworld Homage Events (A-H)
## (res://tools/verify_classic_homage_events.gd).

const TEST_SAVE_PATH := "user://homage_events_verify_save.json"

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	await get_tree().process_frame
	print("=== AMBER EPOCH: 8 CLASSIC HOMAGE EVENTS VERIFICATION ===")

	await _run("1. All 18 Homage Species + Cries + Sprites Hydrated", _test_species_and_assets)
	await _run("2. Event A: Red Gyarados (Flee Leaves Open -> Catch Grants Red Scale & Despawns)", _test_red_gyarados)
	await _run("3. Event B: Alder Beach Cottage (Decline Safe -> Win Grants 50k + Relic + Rematch)", _test_alder_cottage)
	await _run("4. Event C: Volo Museum Exhibit (Plate/League Gate, Decline Safe, Phase 2 Uncatchable Giratina)", _test_volo_and_phase2)
	await _run("5. Event D: Paleodex Boatman Gate & Amber Preserve Shiny Haxorus", _test_paleodex_haxorus)
	await _run("6. Event E: Ancient Ruin Volcarona (Lv.35 -> Flee/KO -> Lv.65 Post-League Respawn -> Catch)", _test_ruin_volcarona)
	await _run("7. Event F: Sleeping Snorlax & Amber Flute", _test_sleeping_snorlax)
	await _run("8. Event G: Odd Keystone Pickup & Bone Cathedral Hallowed Cairn (Spiritomb)", _test_spiritomb_cairn)
	await _run("9. Event H: AmbushItemBall.tscn (3D) & 3 Overworld Ambush Balls Auto-Hide", _test_ambush_balls)
	await _run("10. Save/Reload Persistence & Clean reset_new_game() Reset", _test_persistence_and_reset)

	print("")
	print("HOMAGE VERIFY SUMMARY: %d passed | %d failed" % [_passed, _failed])
	print("RESULT: %s" % ("PASSED" if _failed == 0 else "FAILED"))
	get_tree().quit(0 if _failed == 0 else 1)


func _run(label: String, fn: Callable) -> void:
	var ok = await fn.call()
	if ok == true:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		push_error("[FAIL] %s" % label)


func _check(cond: bool, msg: String) -> bool:
	if not cond:
		push_error("  ASSERT FAILED: %s" % msg)
		return false
	return true


func _test_species_and_assets() -> bool:
	PortedDexLoader.ensure_loaded()
	var required: Array[String] = [
		"gyarados", "accelgor", "bouffalant", "druddigon", "vanilluxe", "escavalier",
		"volcarona", "spiritomb", "roserade", "arcanine", "togekiss", "lucario",
		"garchomp", "giratina", "haxorus", "snorlax", "foongus", "electrode",
	]
	for sp: String in required:
		if not _check(GameState.has_species(sp), "Missing species in GameState: %s" % sp):
			return false
		var mon := GameState.create_creature(sp, 50)
		if not _check(str(mon.get("species_id", "")) == sp, "create_creature failed for %s" % sp):
			return false
		var cry := OfficialAudioLoader.load_stream("cries", sp)
		if not _check(cry != null, "Missing official cry for %s" % sp):
			return false
		var spr := PortedDexLoader.get_base_sprite(sp)
		if not _check(spr != null, "Missing base sprite for %s" % sp):
			return false
	if not _check(ShinyVisuals.load_dedicated_shiny_texture("gyarados") != null, "Missing dedicated shiny gyarados sprite"):
		return false
	if not _check(ShinyVisuals.load_dedicated_shiny_texture("haxorus") != null, "Missing dedicated shiny haxorus sprite"):
		return false
	return true


func _test_red_gyarados() -> bool:
	GameState.reset_new_game(false)
	var ps := load("res://scenes/overworld/tideglass_cove.tscn") as PackedScene
	var tc := ps.instantiate()
	add_child(tc)
	await get_tree().process_frame

	var gy := tc.get_node_or_null("YSortEntities/RedGyaradosLagoon") as OverworldHomageEvent2D
	if not _check(gy != null, "RedGyaradosLagoon missing in tideglass_cove.tscn"):
		tc.queue_free()
		return false
	gy.perform_scene_change = false
	if not _check(gy.visible, "Red Gyarados should be visible before resolution"):
		tc.queue_free()
		return false

	var res := gy.interact(null)
	var payload: Dictionary = res.get("payload", {}) as Dictionary
	var ok := _check(bool(res.get("started_battle", false)), "Red Gyarados should launch battle") \
		and _check(str(payload.get("species_id", "")) == "gyarados", "Expected gyarados") \
		and _check(int(payload.get("level", 0)) == 40, "Expected level 40") \
		and _check(bool(payload.get("is_shiny", false)) and bool(payload.get("is_static", false)), "Expected static shiny") \
		and _check(str(payload.get("habitat", "")) == "coastal_lagoon", "Expected coastal_lagoon") \
		and _check(str(payload.get("battle_bgm", "")) == "johto_legend_battle", "Expected johto_legend_battle")

	# Fleeing leaves Red Gyarados unresolved
	GameState.resolve_battle_exit("flee", payload, false)
	ok = ok and _check(not GameState.red_gyarados_resolved and not GameState.has_red_scale, "Flee should leave Red Gyarados unresolved")
	ok = ok and _check(gy.visible, "Red Gyarados should remain visible after flee")

	# Capturing resolves it, grants Red Scale, and despawns sprite
	GameState.resolve_battle_exit("catch", payload, false)
	ok = ok and _check(GameState.red_gyarados_resolved and GameState.has_red_scale, "Catch should set red_gyarados_resolved + has_red_scale")
	ok = ok and _check(int(GameState.bag.get("red_scale", 0)) >= 1, "Catch should add red_scale to bag")
	ok = ok and _check(not gy.visible, "Red Gyarados should despawn after resolution")

	tc.queue_free()
	await get_tree().process_frame
	return ok


func _test_alder_cottage() -> bool:
	GameState.reset_new_game(false)
	var ps := load("res://scenes/overworld/tideglass_cove.tscn") as PackedScene
	var tc := ps.instantiate()
	add_child(tc)
	await get_tree().process_frame

	var alder := tc.get_node_or_null("YSortEntities/AlderBeachCottage") as OverworldHomageEvent2D
	if not _check(alder != null, "AlderBeachCottage missing in tideglass_cove.tscn"):
		tc.queue_free()
		return false
	alder.perform_scene_change = false

	# Decline leaves flag untouched
	var dec := alder.interact(null, "decline")
	var ok := _check(not bool(dec.get("started_battle", true)), "Declining Alder must not start battle") \
		and _check(not GameState.alder_cottage_defeated, "Declining Alder must not mark defeated") \
		and _check(str(dec.get("bgm", "")) in ["alder_battle", "rival_battle"], "Alder BGM fallback must resolve cleanly")

	# Accept launches full Lv. 78-82 team
	var acc := alder.interact(null, "accept")
	var payload: Dictionary = acc.get("payload", {}) as Dictionary
	var roster: Array = payload.get("party_roster", []) as Array
	ok = ok and _check(roster.size() == 6, "Alder must have 6 Pokemon")
	if roster.size() == 6:
		ok = ok and _check(str(roster[0]["species_id"]) == "accelgor" and int(roster[0]["level"]) == 78, "Alder lead Accelgor 78")
		ok = ok and _check(str(roster[5]["species_id"]) == "volcarona" and int(roster[5]["level"]) == 82, "Alder ace Volcarona 82")

	var wallet_before := GameState.wallet
	GameState.resolve_battle_exit("victory", payload, false)
	ok = ok and _check(GameState.alder_cottage_defeated, "First victory sets alder_cottage_defeated")
	ok = ok and _check(GameState.wallet == wallet_before + 50000, "First victory awards 50,000 Credits")
	ok = ok and _check(int(GameState.bag.get("sun_forged_relic", 0)) == 1, "First victory awards Sun-Forged Relic")

	# Rematch allowed without duplicating first-clear relic
	var rem := alder.interact(null, "accept")
	ok = ok and _check(bool(rem.get("started_battle", false)), "Alder rematch must be available")
	GameState.resolve_battle_exit("victory", rem.get("payload", {}) as Dictionary, false)
	ok = ok and _check(int(GameState.bag.get("sun_forged_relic", 0)) == 1, "Rematch must not duplicate first-clear relic")

	tc.queue_free()
	await get_tree().process_frame
	return ok


func _test_volo_and_phase2() -> bool:
	GameState.reset_new_game(false)
	var ps := load("res://scenes/pois/KindleMuseum.tscn") as PackedScene
	var km := ps.instantiate() as KindleMuseum
	km.perform_scene_change = false
	add_child(km)
	await get_tree().process_frame

	# Hidden before League clear or Arceus Plate
	var ok := _check(not km.volo_sprite.visible, "Volo should be hidden before League or Arceus Plate")

	# Unsealing 1 Arceus Plate reveals Volo
	GameState.add_item("draco_plate", 1, false)
	ok = ok and _check(km.refresh_volo_exhibit() and km.volo_sprite.visible, "Volo should appear once >=1 Arceus Plate is owned")

	# Decline leaves flag untouched
	var dec := km.interact_volo("decline", false)
	ok = ok and _check(not bool(dec.get("started_battle", true)) and not GameState.volo_sanctum_defeated, "Declining Volo must not start battle or mark defeated")

	# Accept launches Lv. 80-84 team + chained uncatchable Lv. 85 Giratina!
	var acc := km.interact_volo("accept", false)
	var payload: Dictionary = acc.get("payload", {}) as Dictionary
	var roster: Array = payload.get("party_roster", []) as Array
	var chained: Dictionary = payload.get("chained_encounter", {}) as Dictionary
	ok = ok and _check(roster.size() == 6 and str(roster[5]["species_id"]) == "garchomp" and int(roster[5]["level"]) == 84, "Volo 6-mon roster ending in Garchomp Lv.84")
	ok = ok and _check(str(payload.get("habitat", "")) == "obsidian_badlands", "Volo habitat obsidian_badlands")
	ok = ok and _check(str(chained.get("species_id", "")) == "giratina" and int(chained.get("level", 0)) == 85 and bool(chained.get("uncatchable", false)), "Volo Phase 2 uncatchable Lv.85 Giratina chained")

	# Verify live BattleArena Phase 2 chain + uncatchable catch check
	GameState.party = [GameState.create_creature("calderex", 95)]
	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate()
	add_child(arena)
	await get_tree().process_frame
	var mini_volo := payload.duplicate(true)
	mini_volo["party_roster"] = [roster[5]] # Single Garchomp so 1 victory triggers Phase 2 immediately
	arena.start_battle(mini_volo)
	await get_tree().process_frame
	ok = ok and _check(arena.battle_controller.base_prize_money == 0, "No prize before the chained fight")
	arena._on_battle_victory({ "total": 0 }, { "total": 0 })
	ok = ok and _check(str(arena.enemy_battler.species_id) == "giratina" and int(arena.enemy_battler.level) == 85, "Live BattleArena must chain into Lv.85 Giratina!")
	ok = ok and _check(arena.battle_controller.base_prize_money == 60000, "Final phase carries the original prize")
	var catch_chk := GameState.can_use_catch_orb_in_battle(arena._battle_context)
	ok = ok and _check(not bool(catch_chk.get("allowed", true)), "Phase 2 Giratina must be strictly uncatchable!")
	arena.queue_free()

	# Simulate the controller paying the first-clear prize before the exit hook.
	var shards_before := GameState.relic_shards
	var wallet_before := GameState.wallet
	GameState.award_battle_prize(60000, false)
	payload["_prize_paid"] = true
	GameState.resolve_battle_exit("victory", payload, false)
	ok = ok and _check(GameState.volo_sanctum_defeated, "Volo first clear sets volo_sanctum_defeated")
	ok = ok and _check(GameState.relic_shards == shards_before + 20, "Volo first clear awards 20 Relic Shards")
	ok = ok and _check(GameState.wallet == wallet_before + 60000, "Volo first clear awards 60,000 Credits")

	km.queue_free()
	await get_tree().process_frame
	return ok


func _test_paleodex_haxorus() -> bool:
	GameState.reset_new_game(false)
	var tc_ps := load("res://scenes/overworld/tideglass_cove.tscn") as PackedScene
	var tc := tc_ps.instantiate()
	add_child(tc)
	await get_tree().process_frame

	var bm := tc.get_node_or_null("YSortEntities/TideglassPaleodexBoatman") as OverworldHomageEvent2D
	if not _check(bm != null, "TideglassPaleodexBoatman missing in tideglass_cove.tscn"):
		tc.queue_free()
		return false
	bm.perform_scene_change = false

	# Gated while Paleodex incomplete
	var gated := bm.interact(null, "accept")
	var ok := _check(bool(gated.get("gated", false)), "Boatman must gate behind Regional Paleodex completion")

	# Complete Regional Paleodex -> unlocks boatman warp!
	for spec: Dictionary in GameState.PALEODEX_CATALOG:
		GameState.mark_species_caught(str(spec["id"]), false, false)
	ok = ok and _check(GameState.is_regional_paleodex_complete(), "is_regional_paleodex_complete() must return true")
	var unlocked := bm.interact(null, "accept")
	ok = ok and _check(bool(unlocked.get("warped", false)) and str(unlocked.get("target_scene", "")).ends_with("AmberPreserveSanctuary.tscn"), "Boatman must unlock AmberPreserveSanctuary.tscn")
	tc.queue_free()

	# Verify AmberPreserveSanctuary Shiny Haxorus
	var sanct_ps := load("res://scenes/pois/AmberPreserveSanctuary.tscn") as PackedScene
	var sanct := sanct_ps.instantiate() as AmberPreserveSanctuary
	sanct.perform_scene_change = false
	add_child(sanct)
	await get_tree().process_frame
	ok = ok and _check(sanct.haxorus_sprite.visible and sanct.haxorus_sprite.billboard == BaseMaterial3D.BILLBOARD_FIXED_Y, "Shiny Haxorus visible & BILLBOARD_FIXED_Y")
	var hx := sanct.interact_shiny_haxorus(false)
	var hpay: Dictionary = hx.get("payload", {}) as Dictionary
	ok = ok and _check(str(hpay.get("species_id", "")) == "haxorus" and int(hpay.get("level", 0)) == 60 and bool(hpay.get("is_shiny", false)) and str(hpay.get("habitat", "")) == "amber_canopy", "Shiny Haxorus Lv.60 amber_canopy payload")
	GameState.resolve_battle_exit("catch", hpay, false)
	ok = ok and _check(GameState.shiny_haxorus_resolved and not sanct.haxorus_sprite.visible, "Catching Shiny Haxorus sets flag & hides sprite")
	sanct.queue_free()
	await get_tree().process_frame
	return ok


func _test_ruin_volcarona() -> bool:
	GameState.reset_new_game(false)
	var ss_ps := load("res://scenes/landmarks/SparkcragSanctum.tscn") as PackedScene
	var ss := ss_ps.instantiate() as SparkcragSanctum
	ss.auto_trigger_roamer_cutscene = false
	ss.perform_scene_change = false
	add_child(ss)
	await get_tree().process_frame

	# First encounter Lv. 35
	var v1 := ss.interact_ruin_volcarona(false)
	var p1: Dictionary = v1.get("payload", {}) as Dictionary
	var ok := _check(int(p1.get("level", 0)) == 35 and str(p1.get("species_id", "")) == "volcarona" and str(p1.get("habitat", "")) == "volcanic_caldera", "First Volcarona encounter must be Lv.35 volcanic_caldera")

	# KO / Flee sets ruin_volcarona_fled_or_ko -> hidden until League cleared -> respawns at Lv. 65!
	GameState.resolve_battle_exit("flee", p1, false)
	ok = ok and _check(GameState.ruin_volcarona_fled_or_ko and not GameState.ruin_volcarona_caught, "Flee sets ruin_volcarona_fled_or_ko")
	ok = ok and _check(not ss.refresh_ruin_volcarona(), "Volcarona stays gone until League is cleared")

	GameState.is_prime_sovereign = true
	ok = ok and _check(ss.refresh_ruin_volcarona(), "Volcarona respawns post-League!")
	var v2 := ss.interact_ruin_volcarona(false)
	var p2: Dictionary = v2.get("payload", {}) as Dictionary
	ok = ok and _check(int(p2.get("level", 0)) == 65, "Post-League respawn Volcarona must be Lv.65")

	GameState.resolve_battle_exit("catch", p2, false)
	ok = ok and _check(GameState.ruin_volcarona_caught and not ss.refresh_ruin_volcarona(), "Catching Volcarona permanently hides it")

	ss.queue_free()
	await get_tree().process_frame
	return ok


func _test_sleeping_snorlax() -> bool:
	GameState.reset_new_game(false)
	var r1_ps := load("res://scenes/overworld/route_1.tscn") as PackedScene
	var r1 := r1_ps.instantiate()
	add_child(r1)
	await get_tree().process_frame

	var sn := r1.get_node_or_null("YSortEntities/ChonkRoadblock") as ChonkRoadblock
	var fl := r1.get_node_or_null("YSortEntities/AmberFluteShrineRoute1") as OverworldHomageEvent2D
	if not _check(sn != null and fl != null, "ChonkRoadblock and AmberFluteShrineRoute1 missing in route_1.tscn"):
		r1.queue_free()
		return false
	sn.perform_scene_change = false

	# Blocked without Amber Flute
	var blk := sn.interact(null, "accept")
	var ok := _check(bool(blk.get("blocked_by_flute", false)), "Chonk 2.0 roadblock must stay asleep without Amber Flute")

	# Pick up Amber Flute -> wake Chonk 2.0!
	fl.interact(null)
	ok = ok and _check(GameState.has_amber_flute and not fl.visible, "Picking up Amber Flute sets has_amber_flute")
	var wake := sn.interact(null, "accept")
	var spay: Dictionary = wake.get("payload", {}) as Dictionary
	ok = ok and _check(bool(wake.get("woke_snorlax", false)) and bool(wake.get("woke_chonk", false)) and str(spay.get("species_id", "")) == "chonk_2_0" and int(spay.get("level", 0)) == sn.encounter_level and str(spay.get("held_item", "")) == "sweet_strawberry", "Amber Flute wakes Chonk 2.0 Lv.%d holding Sweet Strawberry" % sn.encounter_level)

	GameState.resolve_battle_exit("catch", spay, false)
	ok = ok and _check(GameState.sleeping_snorlax_resolved and not sn.visible, "Resolving Chonk 2.0 roadblock hides it")

	r1.queue_free()
	await get_tree().process_frame
	return ok


func _test_spiritomb_cairn() -> bool:
	GameState.reset_new_game(false)
	var cf_ps := load("res://scenes/overworld/caldera_flats.tscn") as PackedScene
	var cf := cf_ps.instantiate()
	add_child(cf)
	await get_tree().process_frame
	var ks := cf.get_node_or_null("YSortEntities/OddKeystonePickupCaldera") as OverworldHomageEvent2D

	var oo_ps := load("res://scenes/pois/ObsidianOssuary.tscn") as PackedScene
	var oo := oo_ps.instantiate() as ObsidianOssuary
	oo.auto_trigger_roamer_cutscene = false
	oo.perform_scene_change = false
	add_child(oo)
	await get_tree().process_frame

	# Without Odd Keystone
	var need := oo.interact_hallowed_cairn("accept", false)
	var ok := _check(bool(need.get("needs_keystone", false)) and "weathered stone cairn" in str(need.get("message", "")).to_lower(), "Cairn must prompt for Odd Keystone first")

	# Pick up Odd Keystone -> slot into Cairn -> Spiritomb Lv. 50
	ok = ok and _check(ks != null, "OddKeystonePickupCaldera missing")
	if ks != null:
		ks.interact(null)
	ok = ok and _check(GameState.has_odd_keystone, "has_odd_keystone set on pickup")
	var trig := oo.interact_hallowed_cairn("accept", false)
	var spay: Dictionary = trig.get("payload", {}) as Dictionary
	ok = ok and _check(bool(trig.get("started_battle", false)) and str(spay.get("species_id", "")) == "spiritomb" and int(spay.get("level", 0)) == 50 and str(spay.get("habitat", "")) == "obsidian_badlands", "Spiritomb Lv.50 obsidian_badlands payload")
	GameState.resolve_battle_exit("catch", spay, false)
	ok = ok and _check(GameState.spiritomb_cairn_resolved and not oo.refresh_hallowed_cairn(), "Resolving Spiritomb marks spiritomb_cairn_resolved")

	cf.queue_free()
	oo.queue_free()
	await get_tree().process_frame
	return ok


func _test_ambush_balls() -> bool:
	GameState.reset_new_game(false)
	# 1. Standalone 3D AmbushItemBall.tscn verification
	var ball_ps := load("res://scenes/world/mechanics/AmbushItemBall.tscn") as PackedScene
	var b3d := ball_ps.instantiate() as AmbushItemBall
	b3d.ambush_id = "r5_foongus"
	b3d.species_id = "foongus"
	b3d.level = 32
	b3d.perform_scene_change = false
	add_child(b3d)
	await get_tree().process_frame

	var ok := _check(b3d is Area3D and b3d.ball_sprite != null and b3d.ball_sprite.billboard == BaseMaterial3D.BILLBOARD_FIXED_Y, "AmbushItemBall.tscn must be Area3D + BILLBOARD_FIXED_Y Sprite3D")
	var p3d := await b3d.interact(true)
	ok = ok and _check("wild Foongus" in b3d.get_last_toast(), "Ambush toast must match expected text")
	ok = ok and _check(str(p3d.get("ambush_id", "")) == "r5_foongus" and str(p3d.get("species_id", "")) == "foongus", "Ambush payload must match r5_foongus")
	GameState.resolve_battle_exit("victory", p3d, false)
	ok = ok and _check(GameState.ambush_balls_resolved.has("r5_foongus") and not b3d.visible, "Resolving ambush ball appends ambush_id & auto-hides")
	b3d.queue_free()

	# 2. Verify all 3 placed route ambush balls exist in their scenes!
	var placements := [
		["res://scenes/overworld/tideglass_cove.tscn", "YSortEntities/AmbushBall_R5_Foongus", "r5_foongus", "foongus"],
		["res://scenes/overworld/caldera_flats.tscn",  "YSortEntities/AmbushBall_R8_Electrode", "r8_electrode", "electrode"],
		["res://scenes/overworld/rimwatch_camp.tscn",  "YSortEntities/AmbushBall_R10_Electrode", "r10_electrode", "electrode"],
	]
	for spec in placements:
		var s_ps := load(str(spec[0])) as PackedScene
		var s_inst := s_ps.instantiate()
		add_child(s_inst)
		await get_tree().process_frame
		var nd := s_inst.get_node_or_null(str(spec[1])) as AmbushItemBall2D
		ok = ok and _check(nd != null and nd.ambush_id == str(spec[2]) and nd.species_id == str(spec[3]), "Missing placed ambush ball %s" % str(spec[2]))
		if nd != null and str(spec[2]) == "r5_foongus":
			ok = ok and _check(not nd.visible, "r5_foongus must auto-hide on scene load after resolution")
		s_inst.queue_free()
	await get_tree().process_frame
	return ok


func _test_persistence_and_reset() -> bool:
	GameState.reset_new_game(false)
	GameState.red_gyarados_resolved = true
	GameState.has_red_scale = true
	GameState.alder_cottage_defeated = true
	GameState.volo_sanctum_defeated = true
	GameState.shiny_haxorus_resolved = true
	GameState.ruin_volcarona_caught = true
	GameState.ruin_volcarona_fled_or_ko = true
	GameState.sleeping_snorlax_resolved = true
	GameState.has_amber_flute = true
	GameState.has_odd_keystone = true
	GameState.spiritomb_cairn_resolved = true
	GameState.ambush_balls_resolved = ["r5_foongus", "r8_electrode", "r10_electrode"]

	var saved := GameState.save_game(TEST_SAVE_PATH)
	var ok := _check(saved, "save_game must succeed")
	GameState.reset_new_game(false)
	# Verify clean reset_new_game() clears ALL 12 fields!
	ok = ok and _check(
		not GameState.red_gyarados_resolved
		and not GameState.has_red_scale
		and not GameState.alder_cottage_defeated
		and not GameState.volo_sanctum_defeated
		and not GameState.shiny_haxorus_resolved
		and not GameState.ruin_volcarona_caught
		and not GameState.ruin_volcarona_fled_or_ko
		and not GameState.sleeping_snorlax_resolved
		and not GameState.has_amber_flute
		and not GameState.has_odd_keystone
		and not GameState.spiritomb_cairn_resolved
		and GameState.ambush_balls_resolved.is_empty(),
		"reset_new_game() must clear all 12 homage flags"
	)

	# Reload from save and confirm ALL 12 fields persist!
	var loaded := GameState.load_game(TEST_SAVE_PATH)
	ok = ok and _check(loaded, "load_game must succeed")
	ok = ok and _check(
		GameState.red_gyarados_resolved
		and GameState.has_red_scale
		and GameState.alder_cottage_defeated
		and GameState.volo_sanctum_defeated
		and GameState.shiny_haxorus_resolved
		and GameState.ruin_volcarona_caught
		and GameState.ruin_volcarona_fled_or_ko
		and GameState.sleeping_snorlax_resolved
		and GameState.has_amber_flute
		and GameState.has_odd_keystone
		and GameState.spiritomb_cairn_resolved
		and GameState.ambush_balls_resolved.size() == 3,
		"load_game() must restore all 12 homage flags accurately"
	)

	# Final clean reset & remove temp save
	GameState.reset_new_game(true, TEST_SAVE_PATH)
	return ok

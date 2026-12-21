extends Node

## Verification Suite: 100% Ability Mechanics + All-28-Zone HD-2D Overhaul + GPU Visual QA.

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []
var _out_dir: String = ""


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		_failures.append(label)
		printerr("[FAIL] %s" % label)


func _make_battler(sp: String, ab: String, types_arr: Array[String], hp_val: int = 200, lv: int = 50, is_p: bool = true) -> ArenaBattler:
	var b := ArenaBattler.new()
	b.species_id = sp
	b.display_name = sp.capitalize()
	b.ability = ab
	b.types = types_arr.duplicate()
	b.level = lv
	b.max_hp = hp_val
	b.hp = hp_val
	b.atk = 110
	b.def = 100
	b.sp_atk = 115
	b.sp_def = 100
	b.spd = 105
	b.is_player = is_p
	b.add_to_group("player_battlers" if is_p else "enemy_battlers")
	add_child(b)
	return b


func _make_move(id: String, elem: String, cat: int, pwr: int, contact: bool = false, acc: float = 1.0) -> MoveVFXData:
	var mv := MoveVFXData.new()
	mv.move_id = id
	mv.display_name = id.capitalize()
	mv.element_type = elem
	mv.category = cat
	mv.power = pwr
	mv.is_contact = contact
	mv.accuracy = acc
	return mv


func _ready() -> void:
	print("=== VERIFY ABILITIES (100% COVERAGE) & ALL-28-ZONE HD-2D OVERHAUL ===")
	_out_dir = OS.get_environment("QA_OUT_DIR").strip_edges()
	if not _out_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(_out_dir)

	# 1. Registry & BootValidator zero-gap checks
	PortedDexLoader.ensure_loaded()
	var bv_ok: bool = BootValidator.run_all_checks()
	_check(bv_ok, "BootValidator 0 errors")

	var all_ab_ids := AbilityManager.get_all_ability_ids()
	_check(all_ab_ids.size() >= 165, "AbilityManager registers >= 165 abilities (found %d)" % all_ab_ids.size())
	var missing_descs := 0
	for aid in all_ab_ids:
		if not GameState.ABILITY_DESCRIPTIONS.has(aid):
			missing_descs += 1
	_check(missing_descs == 0, "100%% of AbilityManager abilities have Summary UI descriptions (missing=%d)" % missing_descs)

	var empty_ported := 0
	for psp in GameState.ported_species_db.keys():
		if GameState.get_species_standard_abilities(str(psp)).is_empty():
			empty_ported += 1
	_check(empty_ported == 0, "Zero ported species have empty abilities (empty=%d)" % empty_ported)
	_check(GameState.get_species_standard_abilities("arceus").has("multitype"), "Base Arceus uses Multitype")
	_check(GameState.get_species_standard_abilities("silvally").has("rks_system"), "Silvally uses RKS System")
	_check(GameState.get_species_standard_abilities("iron_boulder").has("quark_drive"), "Iron Boulder uses Quark Drive")

	# 2. Live combat checks for fixed stubbed + partial + new abilities
	GameState.clear_weather()
	GameState.set_terrain(GameState.Terrain.NONE, 0.0)

	# 2a. Contrary
	var b_con := _make_battler("malamar", "contrary", ["Dark", "Psychic"], 200, 50, true)
	b_con.modify_stat_stage("atk", -1, false)
	_check(int(b_con.stat_stages["atk"]) == 1, "Contrary inverts Atk -1 into Atk +1")
	b_con.modify_stat_stage("def", 2, false)
	_check(int(b_con.stat_stages["def"]) == -2, "Contrary inverts Def +2 into Def -2")
	b_con.free()

	# 2b. Serene Grace
	var b_sg := _make_battler("jirachi", "serene_grace", ["Steel", "Psychic"], 200, 50, true)
	_check(is_equal_approx(AbilityManager.get_secondary_chance_multiplier(b_sg), 2.0), "Serene Grace doubles secondary chance multiplier to 2.0x")
	b_sg.free()

	# 2c. Pressure
	var b_p1 := _make_battler("kindlony", "blaze", ["Fire"], 200, 50, true)
	var b_pres := _make_battler("mewtwo", "pressure", ["Psychic"], 200, 50, false)
	var mods_p := AbilityManager.get_speed_and_cooldown_modifiers(b_p1, null)
	_check(float(mods_p["cooldown_mult"]) >= 1.14, "Pressure raises opposing move cooldowns by +15%% (got %.2f)" % float(mods_p["cooldown_mult"]))
	b_p1.free()
	b_pres.free()

	# 2d. Pickup (post-battle loot)
	var fake_party := [{ "species_id": "ottebble", "display_name": "Ottebble", "hp": 40, "level": 40, "ability": "pickup" }]
	var pick_res := AbilityManager.roll_post_battle_pickup(fake_party, true)
	_check(bool(pick_res.get("ok", false)) and not str(pick_res.get("item_id", "")).is_empty(), "Pickup scavenges post-battle item (%s)" % str(pick_res.get("item_id", "")))

	# 2e. Delta Stream (Flying weakness neutralized)
	var b_ray := _make_battler("rayquaza", "delta_stream", ["Dragon", "Flying"], 250, 70, false)
	var b_atk := _make_battler("pikachu", "lightning_rod", ["Electric"], 180, 70, true)
	AbilityManager.on_switch_in(b_ray)
	var ice_eff := b_atk.get_type_effectiveness("Ice", b_ray)
	var elec_eff := b_atk.get_type_effectiveness("Electric", b_ray)
	_check(is_equal_approx(ice_eff, 2.0), "Delta Stream clamps Ice vs Dragon/Flying from 4x to 2x (got %.2f)" % ice_eff)
	_check(is_equal_approx(elec_eff, 0.5), "Delta Stream clamps Electric vs Dragon/Flying from 1x to 0.5x (got %.2f)" % elec_eff)
	# Lightning Rod Sp.Atk check
	var elec_mv := _make_move("thunderbolt", "Electric", MoveVFXData.Category.SPECIAL, 90)
	AbilityManager.on_before_hit(b_ray, b_atk, elec_mv, {})
	_check(int(b_atk.stat_stages["sp_atk"]) == 1, "Lightning Rod raises Sp. Atk +1 (got %d)" % int(b_atk.stat_stages["sp_atk"]))
	b_ray.free()
	b_atk.free()

	# 2f. Synapse Link (Bug party aura + flinch immunity) + Swarm Schooling defense
	var prev_party := GameState.party.duplicate(true)
	GameState.party = [{ "species_id": "swarmlord", "hp": 100, "ability": "synapse_link" }]
	var b_bug := _make_battler("hormite", "swarm_schooling", ["Bug"], 200, 50, true)
	var b_foe := _make_battler("pyrodon", "blaze", ["Fire"], 200, 50, false)
	_check(is_equal_approx(AbilityManager.get_accuracy_multiplier(b_bug), 1.20), "Synapse Link party aura grants Bug ally 1.20x accuracy")
	_check(not b_bug.apply_flinch(1.2), "Synapse Link party aura grants Bug ally Flinch immunity")
	var tackle_mv := _make_move("tackle", "Normal", MoveVFXData.Category.PHYSICAL, 40, true)
	var ss_def_ctx := AbilityManager.on_before_hit(b_foe, b_bug, tackle_mv, { "preview_only": true })
	_check(float(ss_def_ctx["damage_mult"]) <= 0.81, "Swarm Schooling reduces incoming damage by 20%% above 25%% HP (got %.2f)" % float(ss_def_ctx["damage_mult"]))
	GameState.party = prev_party
	b_bug.free()
	b_foe.free()

	# 2g. Prankster + Gale Wings priority & Quark Drive
	var b_prk := _make_battler("sableye", "prankster", ["Dark", "Ghost"], 200, 50, true)
	var status_mv := _make_move("will_o_wisp", "Fire", MoveVFXData.Category.STATUS, 0)
	_check(AbilityManager.get_effective_move_priority(b_prk, status_mv) == 1, "Prankster grants +1 effective priority to Status moves")
	var b_gw := _make_battler("aerobreon", "gale_wings", ["Flying"], 200, 50, true)
	var fly_mv := _make_move("aerial_ace", "Flying", MoveVFXData.Category.PHYSICAL, 60, true)
	_check(AbilityManager.get_effective_move_priority(b_gw, fly_mv) == 1, "Gale Wings grants +1 priority to Flying moves at full HP")
	var gw_mods := AbilityManager.get_speed_and_cooldown_modifiers(b_gw, fly_mv)
	_check(float(gw_mods["cooldown_mult"]) <= 0.66, "Gale Wings trims Flying move cooldowns by 35%% at full HP")
	var b_qd := _make_battler("iron_boulder", "quark_drive", ["Rock", "Psychic"], 200, 50, true)
	GameState.set_terrain(GameState.Terrain.ELECTRIC, 16.0)
	var qd_res := AbilityManager.evaluate_quark_drive(b_qd)
	_check(bool(qd_res.get("active", false)) and b_qd.protosynthesis_active, "Quark Drive activates in Electric Terrain")
	GameState.set_terrain(GameState.Terrain.NONE, 0.0)
	b_prk.free()
	b_gw.free()
	b_qd.free()

	# 2h. Scrappy, Corrosion, Merciless, Aerilate, Pixilate, Guts, Unseen Fist, Sticky Hold, Unburden, Berserk, Guard Dog, Magnet Pull, Synchronize
	var b_scr := _make_battler("primebreon", "scrappy", ["Normal"], 200, 50, true)
	var b_gh := _make_battler("spectbreon", "cursed_body", ["Ghost"], 200, 50, false)
	_check(is_equal_approx(b_scr.get_type_effectiveness("Normal", b_gh), 1.0), "Scrappy lets Normal hit Ghost neutrally")
	var b_cor := _make_battler("toxicrene", "corrosion", ["Poison", "Bug"], 200, 50, true)
	var b_stl := _make_battler("ferrobreon", "battle_armor", ["Steel"], 200, 50, false)
	_check(is_equal_approx(b_cor.get_type_effectiveness("Poison", b_stl), 1.0), "Corrosion lets Poison hit Steel neutrally")
	_check(b_stl.try_apply_status(ArenaBattler.StatusCondition.BADLY_POISONED, b_cor), "Corrosion can Badly Poison Steel-types")
	var b_mer := _make_battler("venobreon", "merciless", ["Poison"], 200, 50, true)
	var b_poi := _make_battler("kindlony", "blaze", ["Fire"], 200, 50, false)
	b_poi.try_apply_status(ArenaBattler.StatusCondition.POISON)
	var pjab := _make_move("poison_jab", "Poison", MoveVFXData.Category.PHYSICAL, 80, true)
	_check(b_mer.roll_critical_hit(pjab, b_poi), "Merciless guarantees Critical Hit on Poisoned target")
	var b_pix := _make_battler("sylphbreon", "pixilate", ["Fairy"], 200, 50, true)
	var norm_mv := _make_move("body_slam", "Normal", MoveVFXData.Category.PHYSICAL, 85, true)
	_check(b_pix.get_effective_move_type(norm_mv) == "Fairy", "Pixilate converts Normal move to Fairy")
	var pix_ctx := AbilityManager.on_before_hit(b_pix, b_poi, norm_mv, { "preview_only": true })
	_check(float(pix_ctx["power_mult"]) >= 1.19, "Pixilate grants 1.2x power boost")
	var b_uf := _make_battler("urshifu_single_strike", "unseen_fist", ["Fighting", "Dark"], 200, 50, true)
	b_poi._protect_timer = 2.0
	_check(not b_poi.try_block_with_protect(pjab, b_uf), "Unseen Fist contact move pierces Protect")
	var b_gd := _make_battler("okidogi", "guard_dog", ["Poison", "Fighting"], 200, 50, false)
	var b_int := _make_battler("gyarados", "intimidate", ["Water", "Flying"], 200, 50, true)
	b_int.trigger_switch_in_intimidate()
	_check(int(b_gd.stat_stages["atk"]) == 1, "Guard Dog converts Intimidate into Atk +1")
	var b_mp := _make_battler("meltan", "magnet_pull", ["Steel"], 200, 50, true)
	_check(b_stl.get_trapping_ability_name() == "MAGNET PULL", "Magnet Pull traps opposing Steel-type")
	var b_unb := _make_battler("accelgor", "unburden", ["Bug"], 200, 50, true)
	b_unb.held_item = "sitrus_berry"
	b_unb.consume_held_item()
	_check(b_unb._unburden_active and float(AbilityManager.get_speed_and_cooldown_modifiers(b_unb, null)["move_speed_mult"]) >= 1.34, "Unburden grants +35%% speed after item consumption")
	var b_ber := _make_battler("moltres_galar", "berserk", ["Dark", "Flying"], 200, 50, false)
	b_ber.take_damage(120, MoveVFXData.Category.SPECIAL, 1.0, b_uf, null)
	_check(int(b_ber.stat_stages["sp_atk"]) == 1, "Berserk grants Sp. Atk +1 on dropping below 50%% HP")
	var b_syn := _make_battler("umbrabreon", "synchronize", ["Dark"], 200, 50, false)
	var b_inf := _make_battler("chonk_2_0", "thick_fat", ["Normal", "Fairy"], 200, 50, true)
	b_syn.try_apply_status(ArenaBattler.StatusCondition.BURN, b_inf)
	_check(b_inf.status == ArenaBattler.StatusCondition.BURN, "Synchronize mirrors Burn back onto inflictor")

	for n in [b_scr, b_gh, b_cor, b_stl, b_mer, b_poi, b_pix, b_uf, b_gd, b_int, b_mp, b_unb, b_ber, b_syn, b_inf]:
		n.free()
	await get_tree().process_frame

	# 3. Verify ALL 14 newly promoted overworld zones mount HD2DOverworldStage cleanly + capture GPU screenshots
	var promoted_zones: Array[Dictionary] = [
		{ "path": "res://scenes/overworld/caldera_flats.tscn", "shot": "01_caldera_flats.png" },
		{ "path": "res://scenes/overworld/stormcrest_highlands.tscn", "shot": "02_stormcrest_highlands.png" },
		{ "path": "res://scenes/overworld/epoch_citadel_approach.tscn", "shot": "03_epoch_citadel_approach.png" },
		{ "path": "res://scenes/overworld/fusion_apex_sanctum.tscn", "shot": "04_fusion_apex_sanctum.png" },
		{ "path": "res://scenes/overworld/fusion_splice_port.tscn", "shot": "05_fusion_splice_port.png" },
		{ "path": "res://scenes/overworld/fusion_abyssal_trench.tscn", "shot": "06_fusion_abyssal_trench.png" },
		{ "path": "res://scenes/overworld/canopy_basin.tscn", "shot": "" },
		{ "path": "res://scenes/overworld/drakeperch_summit.tscn", "shot": "" },
		{ "path": "res://scenes/overworld/route_rest_canopy.tscn", "shot": "" },
		{ "path": "res://scenes/overworld/route_rest_mirewatch.tscn", "shot": "" },
		{ "path": "res://scenes/overworld/fusion_basalt_isles.tscn", "shot": "" },
		{ "path": "res://scenes/overworld/fusion_conduit_spire.tscn", "shot": "" },
		{ "path": "res://scenes/overworld/fusion_coral_atoll.tscn", "shot": "" },
		{ "path": "res://scenes/overworld/fusion_verdant_hollow.tscn", "shot": "" },
	]
	GameState.reset_new_game()
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(Vector2i(1152, 720))
	for zspec in promoted_zones:
		var zp := str(zspec["path"])
		if WeatherManager != null and WeatherManager.has_method("set_weather"):
			WeatherManager.call("set_weather", "clear", true)
		var packed := load(zp) as PackedScene
		_check(packed != null, "Loaded %s" % zp.get_file())
		if packed == null:
			continue
		var inst := packed.instantiate()
		add_child(inst)
		for _i in range(4):
			await get_tree().process_frame
		var oz := inst as OverworldZone2D
		_check(oz != null and is_instance_valid(oz.hd2d_stage), "HD2DOverworldStage active on %s" % zp.get_file())
		_check(oz != null and is_instance_valid(oz.hd2d_stage) and is_instance_valid(oz.hd2d_stage.camera) and oz.hd2d_stage.camera.current, "HD2DOverworldCamera active on %s" % zp.get_file())
		var shot_name := str(zspec["shot"])
		if not shot_name.is_empty() and not _out_dir.is_empty() and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			if img != null:
				img.save_png(_out_dir.path_join(shot_name))
				print("[SHOT] Saved %s (%dx%d)" % [shot_name, img.get_width(), img.get_height()])
		inst.free()
		await get_tree().process_frame

	# 4. Also verify BasaltChasmChronoRift + all 7 newly polished internal layouts & capture GPU screenshots
	var polished_interiors: Array[Dictionary] = [
		{ "path": "res://scenes/landmarks/BasaltChasmChronoRift.tscn", "shot": "07_basalt_chasm_chrono_rift.png" },
		{ "path": "res://scenes/pois/ObsidianOssuary.tscn", "shot": "08_obsidian_ossuary_hd2d.png" },
		{ "path": "res://scenes/landmarks/AshcradleFoundry.tscn", "shot": "09_ashcradle_foundry_steam.png" },
		{ "path": "res://scenes/pois/BasaltHavenOutpost.tscn", "shot": "10_basalt_outpost_furnished.png" },
		{ "path": "res://scenes/interiors/SparkcragGuildhall.tscn", "shot": "11_sparkcrag_guildhall_fixed.png" },
		{ "path": "res://overworld/epoch_citadel_hub.tscn", "shot": "12_epoch_citadel_hub_fixed.png" },
		{ "path": "res://scenes/landmarks/RimwatchSummit.tscn", "shot": "13_rimwatch_summit_fixed.png" },
		{ "path": "res://overworld/sanctuaries/sanctuary_caldera_arch.tscn", "shot": "14_sanctuary_caldera_volcanic.png" },
	]
	for pspec in polished_interiors:
		var ppath := str(pspec["path"])
		var pshot := str(pspec["shot"])
		var ppacked := load(ppath) as PackedScene
		_check(ppacked != null, "Loaded %s" % ppath.get_file())
		if ppacked == null:
			continue
		var pinst := ppacked.instantiate()
		if "auto_trigger_roamer_cutscene" in pinst:
			pinst.set("auto_trigger_roamer_cutscene", false)
		add_child(pinst)
		for _j in range(5):
			await get_tree().process_frame
		if not _out_dir.is_empty() and DisplayServer.get_name() != "headless":
			var pimg := get_viewport().get_texture().get_image()
			if pimg != null:
				pimg.save_png(_out_dir.path_join(pshot))
				print("[SHOT] Saved %s (%dx%d)" % [pshot, pimg.get_width(), pimg.get_height()])
		pinst.free()
		await get_tree().process_frame

	print("=== SUMMARY: %d PASSED, %d FAILED ===" % [_passed, _failed])
	if _failed > 0:
		for f in _failures:
			printerr("  FAILED: %s" % f)
	get_tree().quit(0 if _failed == 0 else 1)

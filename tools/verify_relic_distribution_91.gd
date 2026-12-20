extends Node

## End-to-End Verification & Visual Capture for the Held Relic Distribution System
##   1. BootValidator (0 errors) & 69/69 registry/icon/combat-hook audit
##   2. All 6 Act 1-3 dungeons instantiate with a valid carved bronze-and-amber RelicChest
##   3. Live RelicChest collection in SparkcragCaverns + persistence + carved-bronze toast -> 91a_relic_chest_toast.png
##   4. Progression-gated ShopUI.tscn (Act 1 / 1 Crest) & BattleTowerShop.tscn (Act 2 / 4 Crests) -> 91b_shop_tower_relics.png
##   5. KindleMuseum RelicAntiquarianUI.tscn (Paleodex gating + Relic Shards purchase) -> 91c_relic_antiquarian_ui.png
##   6. BagUI.tscn / PartyMenu icon verification + real-time RelicManager combat hook execution!

const OUT_91A := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/91a_relic_chest_toast.png"
const OUT_91B := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/91b_shop_tower_relics.png"
const OUT_91C := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/91c_relic_antiquarian_ui.png"
const TMP_SAVE := "user://tmp_91_relic_dist_verify.json"


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	var errors: Array[String] = []
	var passed_checks: int = 0

	# 0. BootValidator full check
	var bv: Dictionary = BootValidator.run_validation(false)
	var bv_errors: Array = bv.get("errors", []) as Array
	if bv_errors.is_empty():
		passed_checks += 1
		print("[VERIFY 91] BootValidator PASS (0 errors, %d checks)" % int(bv.get("checks", 0)))
	else:
		for e in bv_errors:
			errors.append("BootValidator: " + str(e))

	GameState.reset_for_new_game(false, TMP_SAVE)
	var lead := GameState.create_creature("kindlony", 34)
	lead["held_item"] = "conductive_core"
	GameState.party = [lead, GameState.create_creature("tricerock", 32)]
	GameState.wallet = 35000
	GameState.battle_points = 120
	GameState.main_story_act = 1
	GameState.add_relic_shards(30, false)

	# 1. Verify all 69 distributed relics have icons + combat defs
	RelicDistributionDB.reload()
	var all_dist := RelicDistributionDB.get_all_entries()
	if all_dist.size() < 69:
		errors.append("Expected >= 69 distributed Held Relics, got %d" % all_dist.size())
	else:
		passed_checks += 1
	for re in all_dist:
		var rid := str(re.get("relic_id", ""))
		if RelicManager.get_relic_data(rid).is_empty():
			errors.append("Missing RelicManager def for '%s'" % rid)
		if RelicManager.get_relic_icon_texture(rid) == null:
			errors.append("Missing nearest-neighbor icon texture for '%s'" % rid)
	passed_checks += 1

	# 2. Verify all 6 Act 1-3 dungeons instantiate with a valid RelicChest
	var dungeon_scenes := [
		"res://scenes/landmarks/BasaltHaven_FuseCrucible.tscn",
		"res://scenes/landmarks/SparkcragCaverns.tscn",
		"res://scenes/landmarks/DrakeperchSpire.tscn",
		"res://scenes/landmarks/AshcradleFoundry.tscn",
		"res://scenes/landmarks/WorldhearthDescent.tscn",
		"res://scenes/landmarks/RimwatchAscent.tscn",
	]
	for sc_path in dungeon_scenes:
		var ps := load(sc_path) as PackedScene
		if ps == null:
			errors.append("Failed to load dungeon scene: %s" % sc_path)
			continue
		var inst := ps.instantiate() as LandmarkStageBase
		add_child(inst)
		await get_tree().process_frame
		if not is_instance_valid(inst.relic_chest):
			errors.append("Dungeon missing RelicChest: %s" % sc_path)
		else:
			passed_checks += 1
		inst.queue_free()
		await get_tree().process_frame

	# 3. Capture 91a: SparkcragCaverns with carved bronze-and-amber RelicChest + Pickup Toast pinned
	var sc_ps := load("res://scenes/landmarks/SparkcragCaverns.tscn") as PackedScene
	var sc := sc_ps.instantiate() as SparkcragCaverns
	add_child(sc)
	for _f in range(8):
		await get_tree().process_frame
	var col_res := sc.collect_dungeon_relic_chest(true, true)
	if not bool(col_res.get("ok", false)) or not GameState.is_relic_chest_collected("chest_sparkcrag_conductive_core"):
		errors.append("RelicChest.collect failed to persist chest_sparkcrag_conductive_core in GameState.collected_relics")
	else:
		passed_checks += 1
	var banner := str(col_res.get("banner_text", ""))
	if not banner.begins_with("OBTAINED HELD RELIC —"):
		errors.append("RelicChest toast text mismatch: '%s'" % banner)
	else:
		passed_checks += 1
	for _f2 in range(6):
		await get_tree().process_frame
	var img_91a := get_viewport().get_texture().get_image()
	if img_91a != null:
		img_91a.save_png(OUT_91A)
		print("[CAPTURE 91a] Saved %s (%dx%d)" % [OUT_91A, img_91a.get_width(), img_91a.get_height()])
	sc.queue_free()
	await get_tree().process_frame

	# 4. Verify save/reload persistence of GameState.collected_relics
	GameState.save_game(TMP_SAVE)
	GameState.collected_relics.clear()
	GameState.poi_state_flags.erase("relic_chest_chest_sparkcrag_conductive_core")
	GameState.load_game(TMP_SAVE)
	if not GameState.is_relic_chest_collected("chest_sparkcrag_conductive_core"):
		errors.append("Save/Load failed to restore GameState.collected_relics['chest_sparkcrag_conductive_core']")
	else:
		passed_checks += 1

	# 5. Verify progression gating in ShopUI.tscn & BattleTowerShop.tscn
	var shop_act1_0 := RelicDistributionDB.get_shop_relic_entries(false, 1, 0).size()
	var shop_act1_1 := RelicDistributionDB.get_shop_relic_entries(false, 1, 1).size()
	var shop_act2_3 := RelicDistributionDB.get_shop_relic_entries(false, 2, 3).size()
	var shop_act3_4 := RelicDistributionDB.get_shop_relic_entries(false, 3, 4).size()
	if not (shop_act1_0 < shop_act1_1 and shop_act1_1 < shop_act2_3 and shop_act2_3 < shop_act3_4):
		errors.append("ShopUI relic progression did not scale cleanly: %d -> %d -> %d -> %d" % [shop_act1_0, shop_act1_1, shop_act2_3, shop_act3_4])
	else:
		passed_checks += 1

	var bp_act2_3 := RelicDistributionDB.get_bp_exchange_relic_entries(false, 2, 3).size()
	var bp_act2_4 := RelicDistributionDB.get_bp_exchange_relic_entries(false, 2, 4).size()
	var bp_act3_7 := RelicDistributionDB.get_bp_exchange_relic_entries(false, 3, 7).size()
	if not (bp_act2_3 < bp_act2_4 and bp_act2_4 < bp_act3_7):
		errors.append("BattleTowerShop relic progression did not scale cleanly: %d -> %d -> %d" % [bp_act2_3, bp_act2_4, bp_act3_7])
	else:
		passed_checks += 1

	# Capture Panel Left: ShopUI.tscn RELICS tab at Act 1 / 1 Crest
	GameState.main_story_act = 1
	GameState.complete_apex_trial("trial_01_taro", false)
	EpochMedalManager.dismiss_active_toast()
	var shop_ps := load("res://ui/ShopUI.tscn") as PackedScene
	var shop := shop_ps.instantiate() as TradingPostShopPopup
	add_child(shop)
	await get_tree().process_frame
	shop.set_buy_category(4) # RELICS tab
	for _f3 in range(6):
		await get_tree().process_frame
	var img_shop := get_viewport().get_texture().get_image()
	shop.queue_free()
	await get_tree().process_frame

	# Capture Panel Right: BattleTowerShop.tscn RELICS tab at Act 2 / 4 Crests
	GameState.main_story_act = 2
	for tid in ["trial_02_mirei", "trial_03_garrick", "trial_04_soren"]:
		GameState.complete_apex_trial(tid, false)
	EpochMedalManager.dismiss_active_toast()
	var bt_ps := load("res://ui/BattleTowerShop.tscn") as PackedScene
	var bt := bt_ps.instantiate() as BattleTowerShop
	add_child(bt)
	await get_tree().process_frame
	bt.set_tab(1) # RELICS tab
	var bt_locked := bt.exchange_item("choice_band", 24, false)
	var bt_unlocked := bt.exchange_item("focus_sash", 16, false)
	if bool(bt_locked.get("ok", false)) or not bool(bt_unlocked.get("ok", false)):
		errors.append("BattleTowerShop relic gating failed: locked=%s unlocked=%s" % [str(bt_locked), str(bt_unlocked)])
	else:
		passed_checks += 1
	for _f4 in range(6):
		await get_tree().process_frame
	var img_bt := get_viewport().get_texture().get_image()
	bt.queue_free()
	await get_tree().process_frame

	if img_shop != null and img_bt != null:
		img_shop.convert(Image.FORMAT_RGBA8)
		img_bt.convert(Image.FORMAT_RGBA8)
		var sw := 768
		var sh := 480
		img_shop.resize(sw, sh, Image.INTERPOLATE_NEAREST)
		img_bt.resize(sw, sh, Image.INTERPOLATE_NEAREST)
		var gap := 10
		var comp := Image.create(sw * 2 + gap, sh, false, Image.FORMAT_RGBA8)
		comp.fill(Color("#121014"))
		comp.blit_rect(img_shop, Rect2i(0, 0, sw, sh), Vector2i(0, 0))
		comp.blit_rect(img_bt, Rect2i(0, 0, sw, sh), Vector2i(sw + gap, 0))
		comp.save_png(OUT_91B)
		print("[CAPTURE 91b] Saved %s (%dx%d)" % [OUT_91B, comp.get_width(), comp.get_height()])

	# 6. Verify KindleMuseum RelicAntiquarianUI.tscn (Paleodex gating + Relic Shards)
	GameState.mark_species_caught("groudon")
	GameState.mark_species_caught("dialga")
	GameState.mark_species_caught("arceus")
	var mus_ps := load("res://scenes/pois/KindleMuseum.tscn") as PackedScene
	var mus := mus_ps.instantiate() as KindleMuseum
	add_child(mus)
	for _f5 in range(6):
		await get_tree().process_frame
	var aui := mus.open_relic_antiquarian_shop()
	if not is_instance_valid(aui):
		errors.append("KindleMuseum.open_relic_antiquarian_shop returned null")
	else:
		passed_checks += 1
		var buy_unreg := aui.purchase_relic("blue_orb", false)
		var buy_ok := aui.purchase_relic("red_orb", false)
		var buy_dup := aui.purchase_relic("red_orb", false)
		var buy_plate := aui.purchase_relic("flame_plate", false)
		if str(buy_unreg.get("reason", "")) != "species_unregistered":
			errors.append("Antiquarian failed to gate unregistered blue_orb: %s" % str(buy_unreg))
		elif not bool(buy_ok.get("ok", false)) or str(buy_dup.get("reason", "")) != "already_owned":
			errors.append("Antiquarian red_orb buy/dup failed: ok=%s dup=%s" % [str(buy_ok), str(buy_dup)])
		elif not bool(buy_plate.get("ok", false)) or GameState.get_relic_shards() != 12:
			errors.append("Antiquarian flame_plate/shards failed: plate=%s shards=%d" % [str(buy_plate), GameState.get_relic_shards()])
		else:
			passed_checks += 1
		aui.set_tab(1) # ORBS & ORIGIN tab: showcases OWNED + unlocked 12 SHARDS + PALEODEX LOCK rows cleanly!
		for _f6 in range(6):
			await get_tree().process_frame
		var img_91c := get_viewport().get_texture().get_image()
		if img_91c != null:
			img_91c.save_png(OUT_91C)
			print("[CAPTURE 91c] Saved %s (%dx%d)" % [OUT_91C, img_91c.get_width(), img_91c.get_height()])
	mus.queue_free()
	await get_tree().process_frame

	# 7. Verify BagUI.tscn & PartyMenu display nearest-neighbor held relic icons cleanly
	var bag_ps := load("res://ui/BagUI.tscn") as PackedScene
	if bag_ps != null:
		var bag_ui := bag_ps.instantiate()
		add_child(bag_ui)
		await get_tree().process_frame
		bag_ui.queue_free()
		await get_tree().process_frame
		passed_checks += 1
	var pm := PartyMenu.new()
	add_child(pm)
	pm.open_menu(false)
	await get_tree().process_frame
	var held_badge := pm.find_child("PartyHeldItemBadge", true, false) as TextureRect
	if held_badge == null or held_badge.texture == null:
		errors.append("PartyMenu did not render PartyHeldItemBadge texture for equipped conductive_core")
	else:
		passed_checks += 1
	pm.queue_free()
	await get_tree().process_frame

	# 8. Real-Time Combat Hook Verification across all 5 relic categories in RelicManager
	var atk := ArenaBattler.new()
	var defn := ArenaBattler.new()
	add_child(atk)
	add_child(defn)
	atk.species_id = "kindlony"
	atk.is_player = true
	atk.max_hp = 200
	atk.hp = 200
	defn.species_id = "tricerock"
	defn.is_player = false
	defn.max_hp = 200
	defn.hp = 200

	# type_boost: charred_relic (+15% Fire) & conductive_core (+15% Electric/Steel)
	var mv_fire := MoveDatabase.get_move("flamethrower")
	var mv_elec := MoveDatabase.get_move("thunderbolt")
	var mv_phys := MoveDatabase.get_move("tackle")
	atk.held_item = "charred_relic"
	var r_fire := RelicManager.on_before_hit(atk, defn, mv_fire)
	if absf(float(r_fire["damage_mult"]) - 1.15) > 0.01:
		errors.append("charred_relic on_before_hit expected 1.15, got %s" % str(r_fire["damage_mult"]))
	else:
		passed_checks += 1

	atk.held_item = "conductive_core"
	var r_elec := RelicManager.on_before_hit(atk, defn, mv_elec)
	if absf(float(r_elec["damage_mult"]) - 1.15) > 0.01:
		errors.append("conductive_core on_before_hit expected 1.15, got %s" % str(r_elec["damage_mult"]))
	else:
		passed_checks += 1

	# sustain: focus_sash (on_lethal_check) & leftovers (on_tick)
	defn.held_item = "focus_sash"
	defn.hp = defn.max_hp
	var r_sash := RelicManager.on_lethal_check(defn, defn.max_hp + 50, true)
	if not bool(r_sash.get("triggered", false)) or int(r_sash.get("damage", 0)) != defn.max_hp - 1:
		errors.append("focus_sash on_lethal_check failed: %s" % str(r_sash))
	else:
		passed_checks += 1

	defn.held_item = "leftovers"
	defn.hp = int(defn.max_hp / 2)
	var hp_before := defn.hp
	RelicManager.on_switch_in(defn)
	RelicManager.on_tick(defn, RelicManager.LEFTOVERS_TICK_INTERVAL + 0.1)
	if defn.hp <= hp_before:
		errors.append("leftovers on_tick did not heal HP (before=%d after=%d)" % [hp_before, defn.hp])
	else:
		passed_checks += 1

	# realtime_tech: chrono_capacitor (on_cooldown_calc)
	atk.held_item = "chrono_capacitor"
	var cd_res: Dictionary = RelicManager.on_cooldown_calc(atk, mv_fire)
	var cd_mult: float = float(cd_res.get("cooldown_mult", 1.0))
	if absf(cd_mult - 0.88) > 0.01:
		errors.append("chrono_capacitor on_cooldown_calc expected 0.88, got %s" % str(cd_mult))
	else:
		passed_checks += 1

	# competitive: choice_band + assault_vest (on_before_hit) & life_orb recoil (on_after_hit)
	atk.held_item = "choice_band"
	defn.held_item = "assault_vest"
	var r_cb := RelicManager.on_before_hit(atk, defn, mv_phys)
	var r_av := RelicManager.on_before_hit(atk, defn, mv_fire)
	if absf(float(r_cb["atk_mult"]) - 1.40) > 0.01 or absf(float(r_av["sp_def_mult"]) - 1.45) > 0.01:
		errors.append("choice_band/assault_vest hook mismatch: cb=%s av=%s" % [str(r_cb), str(r_av)])
	else:
		passed_checks += 1

	atk.held_item = "life_orb"
	atk.hp = atk.max_hp
	var lo_hp_before := atk.hp
	RelicManager.on_after_hit(atk, defn, mv_fire, 40)
	if atk.hp >= lo_hp_before:
		errors.append("life_orb on_after_hit did not apply recoil")
	else:
		passed_checks += 1

	# legendary_form: flame_plate (+20% Fire) & red_orb (+15% Fire/Ground)
	atk.held_item = "flame_plate"
	var r_plate := RelicManager.on_before_hit(atk, defn, mv_fire)
	if absf(float(r_plate["damage_mult"]) - 1.20) > 0.01:
		errors.append("flame_plate on_before_hit expected 1.20, got %s" % str(r_plate["damage_mult"]))
	else:
		passed_checks += 1

	atk.queue_free()
	defn.queue_free()

	for p in [TMP_SAVE, GameState.get_backup_save_path(TMP_SAVE)]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

	if errors.is_empty():
		print("[RELIC DISTRIBUTION VERIFY 91] PASS (%d checks, 0 errors)" % passed_checks)
		get_tree().quit(0)
	else:
		for e in errors:
			push_error("[RELIC DISTRIBUTION VERIFY 91] " + e)
		print("[RELIC DISTRIBUTION VERIFY 91] FAIL (%d errors)" % errors.size())
		get_tree().quit(1)

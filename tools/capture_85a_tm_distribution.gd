extends Node

## End-to-End Verification & 3-Panel Visual Capture for TM & Move Manual Distribution System
##   1. SparkcragCaverns.tscn: Glowing TMCapsule.tscn + Carved-Bronze Pickup Toast (OBTAINED TM20 — FLASH CANNON)
##   2. ShopUI.tscn (Act 1 / 1 Crest): Progression-gated TMS tab with OWNED badge + LOCKED Act 2/3 TMs
##   3. BattleTowerShop.tscn (Act 3 / 6 Crests): BP Exchange TMS tab with OWNED + LOCKED Crest 7/8 TMs

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/85a_tm_distribution_system.png"
const TMP_SAVE := "user://tmp_85a_tm_dist_verify.json"


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	var errors: Array[String] = []
	GameState.reset_for_new_game(false, TMP_SAVE)
	GameState.party = [GameState.create_creature("kindlony", 28)]
	GameState.wallet = 25000
	GameState.battle_points = 120
	GameState.main_story_act = 1

	# 1. Verify all 5 Act 1-3 dungeons instantiate with a valid TMCapsule
	for sc_path in [
		"res://scenes/landmarks/SparkcragCaverns.tscn",
		"res://scenes/landmarks/DrakeperchSpire.tscn",
		"res://scenes/landmarks/AshcradleFoundry.tscn",
		"res://scenes/landmarks/WorldhearthDescent.tscn",
		"res://scenes/landmarks/RimwatchAscent.tscn",
	]:
		var ps := load(sc_path) as PackedScene
		if ps == null:
			errors.append("Failed to load dungeon scene: %s" % sc_path)
			continue
		var inst := ps.instantiate() as LandmarkStageBase
		add_child(inst)
		await get_tree().process_frame
		if not is_instance_valid(inst.tm_capsule):
			errors.append("Dungeon missing TMCapsule: %s" % sc_path)
		inst.queue_free()
		await get_tree().process_frame

	# 2. Capture Panel 1: SparkcragCaverns with TMCapsule visible + Pickup Toast pinned
	var sc_ps := load("res://scenes/landmarks/SparkcragCaverns.tscn") as PackedScene
	var sc := sc_ps.instantiate() as SparkcragCaverns
	add_child(sc)
	for _f in range(10):
		await get_tree().process_frame
	# Show toast while keeping capsule visible for 1 frame showcase, then collect cleanly
	var toast_res := sc.tm_capsule.collect(true, true)
	if not bool(toast_res.get("ok", false)) or not GameState.collected_tms.has("tm_flash_cannon"):
		errors.append("TMCapsule.collect failed to persist tm_flash_cannon in GameState.collected_tms")
	# Keep capsule sprite briefly visible beside toast so screenshot showcases BOTH prop and toast!
	var cap_sp := sc.tm_capsule.get_node_or_null("TMCapsulePixelSprite") as Node3D
	var cap_ring := sc.tm_capsule.get_node_or_null("CapsuleGlowRing") as Node3D
	if cap_sp != null:
		cap_sp.visible = true
	if cap_ring != null:
		cap_ring.visible = true
	for _f2 in range(6):
		await get_tree().process_frame
	var img1 := get_viewport().get_texture().get_image()
	sc.queue_free()
	await get_tree().process_frame

	# 3. Verify save/reload persistence of collected_tms
	GameState.save_game(TMP_SAVE)
	GameState.collected_tms.clear()
	GameState.bag.erase("tm_flash_cannon")
	GameState.load_game(TMP_SAVE)
	if not GameState.collected_tms.has("tm_flash_cannon") or not GameState.has_tm("tm_flash_cannon"):
		errors.append("Save/Load failed to restore GameState.collected_tms['tm_flash_cannon']")

	# 4. Verify reusable TM duplicate-purchase prevention + Act/Crest gating in ShopUI.tscn
	GameState.complete_apex_trial("trial_01_taro", false) # 1 Crest, Act 1
	EpochMedalManager.dismiss_active_toast()
	var buy_ok_1 := GameState.buy_item("tm_protect", 1800, 1, false)
	var buy_dup := GameState.buy_item("tm_protect", 1800, 1, false)
	if not buy_ok_1 or buy_dup:
		errors.append("Shop duplicate TM guard failed (buy1=%s, dup=%s)" % [str(buy_ok_1), str(buy_dup)])

	var act1_shop_unlocked := TMDistributionDB.get_shop_tm_entries(false, 1, 1)
	var act3_shop_unlocked := TMDistributionDB.get_shop_tm_entries(false, 3, 6)
	if act1_shop_unlocked.size() >= act3_shop_unlocked.size():
		errors.append("Shop TM progression gating did not expand between Act 1 (%d) and Act 3 (%d)" % [act1_shop_unlocked.size(), act3_shop_unlocked.size()])

	var shop_ps := load("res://ui/ShopUI.tscn") as PackedScene
	var shop := shop_ps.instantiate() as TradingPostShopPopup
	add_child(shop)
	await get_tree().process_frame
	shop.set_buy_category(5) # TMS tab
	for _f3 in range(6):
		await get_tree().process_frame
	var img2 := get_viewport().get_texture().get_image()
	shop.queue_free()
	await get_tree().process_frame

	# 5. Verify Side-POI quest completion awards its poi_reward TM
	if QuestManager != null:
		QuestManager.complete_quest("side_kindle_museum_critters", false)
		if not GameState.has_tm("tm_energy_ball"):
			errors.append("Side-POI completion failed to award TM28 Energy Ball")

	# 6. Verify BattleTowerShop.tscn progression gating (Act 3 / 6 Crests: TM31/32 unlocked, TM33/34 locked!)
	GameState.main_story_act = 3
	for tid in ["trial_02_mirei", "trial_03_garrick", "trial_04_soren", "trial_05_yara", "trial_06_cael"]:
		GameState.complete_apex_trial(tid, false)
	EpochMedalManager.dismiss_active_toast()
	var bt_ps := load("res://ui/BattleTowerShop.tscn") as PackedScene
	var bt := bt_ps.instantiate() as BattleTowerShop
	add_child(bt)
	await get_tree().process_frame
	var ex1 := bt.exchange_item("tm_parting_shot", 20, false)
	var ex_dup := bt.exchange_item("tm_parting_shot", 20, false)
	var ex_locked := bt.exchange_item("tm_draco_meteor", 48, false)
	if not bool(ex1.get("ok", false)) or bool(ex_dup.get("ok", false)) or bool(ex_locked.get("ok", false)):
		errors.append("BattleTowerShop gating/OWNED check failed: ex1=%s dup=%s locked=%s" % [str(ex1), str(ex_dup), str(ex_locked)])
	for _f4 in range(6):
		await get_tree().process_frame
	var img3 := get_viewport().get_texture().get_image()
	bt.queue_free()
	await get_tree().process_frame

	# Composite 3-panel screenshot
	if img1 != null and img2 != null and img3 != null:
		var imgs := [img1, img2, img3]
		for im in imgs:
			im.convert(Image.FORMAT_RGBA8)
			if im.get_width() > 768:
				im.resize(768, 480, Image.INTERPOLATE_NEAREST)
		var gap := 6
		var w := 768 * 3 + gap * 2
		var h := 480
		var comp := Image.create(w, h, false, Image.FORMAT_RGBA8)
		comp.fill(Color("#121014"))
		for i in range(3):
			comp.blit_rect(imgs[i], Rect2i(0, 0, 768, 480), Vector2i(i * (768 + gap), 0))
		comp.save_png(OUT_PATH)
		print("[CAPTURE 85a] Saved %s (%dx%d)" % [OUT_PATH, w, h])

	for p in [TMP_SAVE, GameState.get_backup_save_path(TMP_SAVE)]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

	if errors.is_empty():
		print("[TM DISTRIBUTION VERIFY] PASS (0 errors)")
		get_tree().quit(0)
	else:
		for e in errors:
			push_error("[TM DISTRIBUTION VERIFY] " + e)
		print("[TM DISTRIBUTION VERIFY] FAIL (%d errors)" % errors.size())
		get_tree().quit(1)

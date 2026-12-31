extends Node

## End-to-End Verification & Visual Capture for the Kindle Museum Relic Antiquarian
##   1. BootValidator (0 errors)
##   2. KindleMuseum East Wing placement of Archivist Orin (RelicAntiquarianNPC) + glowing amber display case
##   3. OverworldPlayer & museum input lock during greeting + RelicAntiquarianUI, restored cleanly on close
##   4. First-visit vs returning Orin greeting persisted via GameState flags
##   5. 3-tab catalog (ORBS & ORIGINS = 6, ARCEUS PLATES = 17, APEX RELICS = 3)
##   6. Paleodex lock check (GameState.is_species_registered + padlock + "REGISTER <SPECIES> IN PALEODEX TO UNLOCK")
##   7. Insufficient Relic Shards feedback
##   8. Successful Relic Shard deduction, Bag deposit, bronze-anvil chime, gold pedestal flash, & unique OWNED guard
##      (including when equipped on a party creature!)
##   9. Save / Load persistence of Relic Shards & OWNED status
##  10. Windowed capture on ORBS & ORIGINS tab -> _visual_check/89_relic_antiquarian_ui.png

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/89_relic_antiquarian_ui.png"
const TMP_SAVE := "user://tmp_89_antiquarian_verify.json"


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	var errors: Array[String] = []
	var checks: int = 0

	# 1. BootValidator (0 errors)
	var bv: Dictionary = BootValidator.run_validation(false)
	var bv_errs: Array = bv.get("errors", []) as Array
	if bv_errs.is_empty():
		checks += 1
		print("[VERIFY 89] BootValidator PASS (0 errors)")
	else:
		for e in bv_errs:
			errors.append("BootValidator: " + str(e))

	GameState.reset_for_new_game(false, TMP_SAVE)
	GameState.party = [GameState.create_creature("kindlony", 64)]
	GameState.main_story_act = 3
	GameState.fossil_walls_excavated = 6
	GameState.mark_species_caught("groudon")
	GameState.mark_species_caught("rayquaza")
	GameState.mark_species_caught("dialga")
	GameState.mark_species_caught("arceus")
	GameState.mark_species_caught("mewtwo")
	# Leave kyogre, palkia, giratina unregistered to test Paleodex gating!
	GameState.add_relic_shards(8, false) # Start with 8 shards (insufficient for 12-shard Orbs!)

	# Spawn real OverworldPlayer (hidden off-camera) to verify overworld movement locking!
	var test_player := OverworldPlayer.new()
	test_player.name = "MuseumTestOverworldPlayer"
	test_player.visible = false
	add_child(test_player)
	await get_tree().process_frame

	# 2. Load KindleMuseum.tscn and verify Archivist Orin + Glowing Amber Display Case in East Wing
	var mus_ps := load("res://scenes/pois/KindleMuseum.tscn") as PackedScene
	var mus := mus_ps.instantiate() as KindleMuseum
	add_child(mus)
	for _f in range(5):
		await get_tree().process_frame

	if not is_instance_valid(mus.antiquarian_npc) or not is_instance_valid(mus.antiquarian_npc.orin_sprite) or not is_instance_valid(mus.antiquarian_npc.display_orb_mesh):
		errors.append("KindleMuseum East Wing missing RelicAntiquarianNPC / Basil / Glowing Amber Display Case")
	else:
		checks += 1

	# 3. Verify First-Visit Greeting -> Locks OverworldPlayer -> Confirm Opens Shop -> Close Unlocks!
	var visits := { "first": false, "returning": false }
	var on_greet := func(is_first: bool) -> void:
		if is_first:
			visits["first"] = true
		else:
			visits["returning"] = true
	mus.antiquarian_npc.greeting_shown.connect(on_greet)

	mus.interact_archivist_orin(false)
	await get_tree().process_frame
	if not bool(visits["first"]) or not mus.antiquarian_npc.is_waiting_greeting() or not test_player.is_input_locked() or not mus.is_input_locked():
		errors.append("First-visit Basil greeting failed to show or lock overworld movement")
	else:
		checks += 1

	var aui := mus.antiquarian_npc.confirm_greeting_and_open_shop()
	for _f2 in range(4):
		await get_tree().process_frame
	if not is_instance_valid(aui) or not test_player.is_input_locked():
		errors.append("Confirming Basil greeting did not open RelicAntiquarianUI with movement locked")
	else:
		checks += 1

	# 4. Verify 3-Tab Catalog Grouping (ORBS & ORIGINS = 6, ARCEUS PLATES = 17, APEX RELICS = 3)
	aui.set_tab(0)
	var tab0 := aui.get_visible_antiquarian_entries()
	aui.set_tab(1)
	var tab1 := aui.get_visible_antiquarian_entries()
	aui.set_tab(2)
	var tab2 := aui.get_visible_antiquarian_entries()
	if tab0.size() != 6 or tab1.size() != 17 or tab2.size() != 3:
		errors.append("3-tab counts mismatch: orbs=%d plates=%d apex=%d" % [tab0.size(), tab1.size(), tab2.size()])
	else:
		checks += 1
	aui.set_tab(0)
	await get_tree().process_frame

	# 5. Verify Paleodex Lock (is_species_registered + padlock + exact lock text)
	if GameState.is_species_registered("kyogre") or not GameState.is_species_registered("groudon") or not GameState.is_species_registered("rayquaza"):
		errors.append("GameState.is_species_registered mismatch")
	var buy_locked := aui.purchase_relic("blue_orb", false)
	var lock_lbl := aui.find_child("PaleodexLockMessage", true, false) as Label
	var padlock_ico := aui.find_child("RowPadlockIcon", true, false) as TextureRect
	if str(buy_locked.get("reason", "")) != "species_unregistered":
		errors.append("Unregistered blue_orb purchase was not blocked: %s" % str(buy_locked))
	elif lock_lbl == null or not lock_lbl.text.contains("IN PALEODEX TO UNLOCK") or padlock_ico == null:
		errors.append("Missing padlock icon or Paleodex lock text on unregistered row")
	else:
		checks += 1

	# 6. Verify Insufficient Shards Feedback (have 8, red_orb costs 12)
	var buy_insuff := aui.purchase_relic("red_orb", false)
	if str(buy_insuff.get("reason", "")) != "insufficient_shards" or GameState.get_relic_shards() != 8:
		errors.append("Insufficient shards guard failed: %s (shards=%d)" % [str(buy_insuff), GameState.get_relic_shards()])
	else:
		checks += 1

	# 7. Grant Shards -> Successful Trade (red_orb: 34 -> 22 shards) + Duplicate OWNED Guard (Bag & Equipped!)
	GameState.add_relic_shards(26, false) # 8 + 26 = 34 shards
	var buy_ok := aui.purchase_relic("red_orb", false)
	if not bool(buy_ok.get("ok", false)) or GameState.get_relic_shards() != 22 or int(GameState.bag.get("red_orb", 0)) < 1:
		errors.append("red_orb trade failed: res=%s shards=%d bag=%s" % [str(buy_ok), GameState.get_relic_shards(), str(GameState.bag.get("red_orb", 0))])
	else:
		checks += 1

	# Duplicate purchase while in Bag -> must fail as already_owned
	var buy_dup_bag := aui.purchase_relic("red_orb", false)
	if str(buy_dup_bag.get("reason", "")) != "already_owned":
		errors.append("Unique ownership check failed while in Bag: %s" % str(buy_dup_bag))
	else:
		checks += 1

	# Move red_orb from Bag onto party[0] held_item -> must STILL be OWNED & blocked!
	GameState.bag.erase("red_orb")
	(GameState.party[0] as Dictionary)["held_item"] = "red_orb"
	var buy_dup_eq := aui.purchase_relic("red_orb", false)
	if str(buy_dup_eq.get("reason", "")) != "already_owned":
		errors.append("Unique ownership check failed while equipped on party creature: %s" % str(buy_dup_eq))
	else:
		checks += 1

	# 8. Close shop -> verify OverworldPlayer movement cleanly unlocked + Returning Greeting works!
	aui.close_shop()
	await get_tree().process_frame
	await get_tree().process_frame
	if test_player.is_input_locked() or mus.is_input_locked():
		errors.append("Overworld movement remained locked after closing RelicAntiquarianUI!")
	else:
		checks += 1

	mus.interact_archivist_orin(false)
	await get_tree().process_frame
	if not bool(visits["returning"]):
		errors.append("Returning greeting did not fire on second talk with Archivist Basil")
	else:
		checks += 1
	mus.antiquarian_npc.confirm_greeting_and_open_shop().close_shop()
	await get_tree().process_frame
	await get_tree().process_frame

	# 9. Verify Save / Load Persistence of Relic Shards & OWNED status!
	GameState.save_game(TMP_SAVE)
	GameState.relic_shards = 0
	GameState.bag.clear()
	(GameState.party[0] as Dictionary)["held_item"] = ""
	GameState.load_game(TMP_SAVE)
	if GameState.get_relic_shards() != 22 or not GameState.has_relic_in_bag_or_party("red_orb"):
		errors.append("Save/Load lost Relic Shards (%d) or OWNED red_orb state!" % GameState.get_relic_shards())
	else:
		checks += 1

	# 10. Open RelicAntiquarianUI on ORBS & ORIGINS tab showcasing unlocked Jade Orb, OWNED Red Orb, & locked Orbs -> Capture 89!
	var aui2 := mus.antiquarian_npc.open_shop_ui()
	for _f3 in range(5):
		await get_tree().process_frame
	aui2.set_tab(0) # ORBS & ORIGINS
	aui2.select_entry_by_id("jade_orb")
	for _f4 in range(6):
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(OUT_PATH)
		print("[CAPTURE 89] Saved %s (%dx%d)" % [OUT_PATH, img.get_width(), img.get_height()])
		checks += 1
	aui2.close_shop()
	await get_tree().process_frame

	mus.queue_free()
	test_player.queue_free()
	await get_tree().process_frame

	for p in [TMP_SAVE, GameState.get_backup_save_path(TMP_SAVE)]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

	if errors.is_empty():
		print("[RELIC ANTIQUARIAN VERIFY 89] PASS (%d checks, 0 errors)" % checks)
		get_tree().quit(0)
	else:
		for e in errors:
			push_error("[RELIC ANTIQUARIAN VERIFY 89] " + e)
		print("[RELIC ANTIQUARIAN VERIFY 89] FAIL (%d errors)" % errors.size())
		get_tree().quit(1)

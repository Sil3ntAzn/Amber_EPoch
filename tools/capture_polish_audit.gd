extends Node

## Post-Polish Verification Visual Capturer (res://tools/capture_polish_audit.gd)
## Captures all 11 visually polished UI screens after our whole-game polish pass.

const OUT_DIR: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check"


func _ready() -> void:
	call_deferred("_run")


func _tick(n: int = 4) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(OUT_DIR + "/" + filename)
		print("[POLISH_SNAP] Saved " + filename)


func _run() -> void:
	GameState.reset_for_new_game(false)
	GameState.trainer_name = "AURORA"
	GameState.pok_dollars = 12450
	GameState.battle_points = 85
	GameState.select_starter("kindlony", false)
	GameState.party[0]["level"] = 18
	GameState.party.append(GameState.create_starter_instance("finnyx", 17))
	GameState.party.append(GameState.create_starter_instance("cycylo", 17))
	GameState.amber_box.clear()
	GameState.amber_box.append(GameState.create_starter_instance("trilobug", 11))
	GameState.amber_box.append(GameState.create_starter_instance("velorix", 14))
	GameState.complete_apex_trial("trial_01_taro", false)
	GameState.complete_apex_trial("trial_02_mirei", false)
	GameState.complete_apex_trial("trial_03_garrick", false)
	GameState.bag["poke_ball"] = 12
	GameState.bag["dna_splicer"] = 3
	GameState.set_flag(StoryFlags.TRICORE_SPLICER_UNLOCKED, true, false)

	var bh_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var bh := bh_ps.instantiate() as OverworldZone2D
	add_child(bh)
	await _tick(8)

	# 1. OverworldPauseMenu (fixed type pills + campfire icon + ₽)
	var pm := bh.find_child("OverworldPauseMenu", true, false) as OverworldPauseMenu
	if is_instance_valid(pm):
		pm.open_menu()
		await get_tree().create_timer(0.35, true).timeout
		await _tick(4)
		await _snap("polished_01_pause_menu.png")
		pm.close_menu()
		await _tick(4)

	# 2. TradingPostShopPopup (bronze scrollbar + ₽)
	var mart := TradingPostShopPopup.new()
	add_child(mart)
	await _tick(6)
	await _snap("polished_02_mart_shop.png")
	mart.queue_free()
	await _tick(3)

	# 3. StorageBoxPopup (fixed FIRE type pill)
	var box := StorageBoxPopup.new()
	add_child(box)
	await _tick(6)
	await _snap("polished_03_amberbox.png")
	box.queue_free()
	await _tick(3)

	# 4. EggHatchPopup (carved-basalt + pixel fossil egg + HUD hidden)
	var egg_scr := load("res://ui/egg_hatch_popup.gd") as GDScript
	var egg_pop: Node = egg_scr.new()
	add_child(egg_pop)
	await _tick(6)
	await _snap("polished_04_egg_hatch.png")
	egg_pop.queue_free()
	await _tick(3)

	# 5. FossilNurseryPopup (carved-basalt + clean WATER 1 + HUD hidden)
	var nur_scr := load("res://ui/fossil_nursery_popup.gd") as GDScript
	var nur: Node = nur_scr.new()
	add_child(nur)
	await _tick(6)
	await _snap("polished_05_fossil_nursery.png")
	nur.queue_free()
	await _tick(3)

	# 6. FossilRevivalPopup (carved-basalt + Prof. Ginkgo + amber helix + HUD hidden)
	var rev := FossilRevivalPopup.new()
	add_child(rev)
	await _tick(6)
	await _snap("polished_06_fossil_revival.png")
	rev.queue_free()
	await _tick(3)

	# 7. FuseCruciblePopup (carved-basalt + bronze cards + HUD hidden)
	var fc := FuseCruciblePopup.new()
	add_child(fc)
	await _tick(6)
	await _snap("polished_07_fuse_crucible.png")
	fc.queue_free()
	await _tick(3)

	# 8. MoveLearnPopup (carved-basalt + HUD hidden)
	var ml := MoveLearnPopup.new(GameState.party[0], "flamethrower")
	add_child(ml)
	await _tick(6)
	await _snap("polished_08_move_learn.png")
	ml.queue_free()
	await _tick(3)

	# 9. EmblemRewardPopup (TrophyCrestArt pixel crest + carved-basalt + ₽ + HUD hidden)
	var emb_scr := load("res://ui/emblem_reward_popup.gd") as GDScript
	var emb: Node = emb_scr.new()
	emb.call("configure", {
		"trial_id": "trial_01_taro",
		"trial_number": 1,
		"emblem_name": "BASALT EMBLEM",
		"accent_color": Color("#F4A236"),
		"prev_level_cap": 15,
		"new_level_cap": 24,
		"reward_currency": 2400,
		"reward_item_id": "tm_rock_slide",
	})
	add_child(emb)
	await _tick(8)
	await _snap("polished_09_emblem_reward.png")
	emb.queue_free()
	await _tick(3)

	# 10. WardrobeUI (active bronze tab + ₽ + HUD hidden)
	var w_scr := load("res://ui/wardrobe_ui.gd") as GDScript
	var wui: Node = w_scr.new()
	add_child(wui)
	await _tick(6)
	await _snap("polished_10_wardrobe.png")
	wui.queue_free()
	await _tick(3)

	# 11. ArcadeTokenDeskPopup (carved-basalt + amber focus + ₽ + HUD hidden)
	var atk := ArcadeTokenDeskPopup.new()
	add_child(atk)
	await get_tree().create_timer(0.22, true).timeout
	await _tick(4)
	await _snap("polished_11_arcade_tokens.png")
	atk.queue_free()
	await _tick(3)

	bh.queue_free()
	await _tick(2)
	print("[POLISH_SNAP] ALL_11_COMPLETE")
	get_tree().quit(0)

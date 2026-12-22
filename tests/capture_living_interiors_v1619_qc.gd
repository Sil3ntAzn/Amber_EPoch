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


func _wait(n: int = 12) -> void:
	for _i in range(n):
		await get_tree().process_frame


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

	# 1. Med-Bay (Sparkcrag) — 2 Visitors + Resting Lounge Creature + Nurse + Mart Clerk
	GameState.set_last_building_exit("res://scenes/overworld/sparkcrag_city.tscn", Vector2(280, 280), Vector2.DOWN, "sparkcrag_med_bay", false)
	var med := (load("res://overworld/interiors/med_bay_interior.tscn") as PackedScene).instantiate()
	add_child(med)
	await _wait(14)
	_ok(med.get_node_or_null("Entities/PresetProps/MedBayPatronNPC") != null, "Med-Bay spawns 2nd visiting trainer MedBayPatronNPC")
	_ok(med.get_node_or_null("Entities/PresetProps/MedBayLoungeCreature") != null, "Med-Bay spawns resting lounge companion creature")
	await _snap("v1619_01_medbay_lively.png")
	med.queue_free()
	await _wait(4)

	# 2. Tech-Mart — 2 Shoppers + Shop Trilobug + Pennants & Supply Crates
	GameState.set_last_building_exit("res://scenes/overworld/ochrebasin.tscn", Vector2(280, 280), Vector2.DOWN, "ochrebasin_tech_mart", false)
	var mart := (load("res://overworld/interiors/tech_mart_interior.tscn") as PackedScene).instantiate()
	add_child(mart)
	await _wait(14)
	_ok(mart.get_node_or_null("Entities/PresetProps/MartSecondShopperNPC") != null, "Tech-Mart spawns 2nd shopper MartSecondShopperNPC")
	_ok(mart.get_node_or_null("Entities/PresetProps/MartMascotCreature") != null, "Tech-Mart spawns Shop Trilobug mascot")
	await _snap("v1619_02_techmart_lively.png")
	mart.queue_free()
	await _wait(4)

	# 3. Route 1 Fossil Nursery — Caretaker Vera + Breeder Aide Nori + 2 Hatchlings + Egg Nest Basket
	var nurs := (load("res://overworld/fossil_nursery_interior.tscn") as PackedScene).instantiate()
	add_child(nurs)
	await _wait(14)
	_ok(nurs.get_node_or_null("Entities/NurseryProps/NurseryAssistantNori") != null, "Fossil Nursery spawns Breeder Aide Nori")
	_ok(nurs.get_node_or_null("Entities/NurseryProps/NurseryHatchlingKindlony") != null, "Fossil Nursery spawns Nursery Kindlony")
	_ok(nurs.get_node_or_null("Entities/NurseryProps/NurseryHatchlingFinnyx") != null, "Fossil Nursery spawns Nursery Finnyx")
	await _snap("v1619_03_fossil_nursery_lively.png")
	nurs.queue_free()
	await _wait(4)

	# 4. The Amber Arcade — 2 Desk Clerks + 3 Game Corner Patrons + Lucky Pteravolt
	var arc := (load("res://overworld/amber_arcade_interior.tscn") as PackedScene).instantiate()
	add_child(arc)
	await _wait(14)
	_ok(arc.get_node_or_null("Entities/ArcadeProps/ArcadePatronRico") != null, "Amber Arcade spawns High-Roller Rico")
	_ok(arc.get_node_or_null("Entities/ArcadeProps/ArcadePatronMina") != null, "Amber Arcade spawns Card-Shark Mina")
	_ok(arc.get_node_or_null("Entities/ArcadeProps/ArcadePatronTobi") != null, "Amber Arcade spawns Arcade Kid Tobi")
	_ok(arc.get_node_or_null("Entities/ArcadeProps/ArcadeLuckyPteravolt") != null, "Amber Arcade spawns Lucky Pteravolt")
	await _snap("v1619_04_amber_arcade_lively.png")
	arc.queue_free()
	await _wait(4)

	# 5. Epoch Citadel Hall — Nurse + Mart + Clyde + 2 Honor Guards + 2 Challengers + Golden Gildodon
	var hub := (load("res://overworld/epoch_citadel_hub.tscn") as PackedScene).instantiate()
	add_child(hub)
	await _wait(14)
	_ok(hub.get_node_or_null("Entities/CitadelPlaza/CitadelHonorGuardWest") != null, "Epoch Citadel spawns Honor Guard West")
	_ok(hub.get_node_or_null("Entities/CitadelPlaza/CitadelHonorGuardEast") != null, "Epoch Citadel spawns Honor Guard East")
	_ok(hub.get_node_or_null("Entities/CitadelPlaza/CitadelChallengerBram") != null, "Epoch Citadel spawns Veteran Bram")
	_ok(hub.get_node_or_null("Entities/CitadelPlaza/CitadelScoutTessa") != null, "Epoch Citadel spawns Challenger Tessa")
	_ok(hub.get_node_or_null("Entities/CitadelPlaza/CitadelGoldenGildodon") != null, "Epoch Citadel spawns Citadel Golden Gildodon")
	await _snap("v1619_05_citadel_hub_lively.png")
	hub.queue_free()
	await _wait(4)

	# 6 & 7. Spacious 3-Zone Gym Lobbies (#2 Mirei & #8 Draka) — Clyde + Visitor + Mascot + Sconces + Benches
	for gspec in [["trial_02_mirei", "v1619_06_gym2_lobby_lively.png"], ["trial_08_draka", "v1619_07_gym8_lobby_lively.png"]]:
		GameState.active_trial_id = str(gspec[0])
		var gym := (load("res://overworld/interiors/trial_arena_interior.tscn") as PackedScene).instantiate()
		add_child(gym)
		await _wait(14)
		_ok(gym.find_child("GymLobbyVisitorNPC", true, false) != null, "%s spawns lobby visitor NPC" % gspec[0])
		_ok(gym.find_child("GymLobbyMascot", true, false) != null, "%s spawns elemental Gym mascot" % gspec[0])
		await _snap(str(gspec[1]))
		gym.queue_free()
		await _wait(4)

	# 8. Apex Battle Colosseum — 3 Desk Clerks + 3 Challengers + Colosseum Spinosurge
	var col := (load("res://scenes/interiors/ApexBattleColosseum.tscn") as PackedScene).instantiate()
	add_child(col)
	await _wait(14)
	_ok(col.get_node_or_null("YSortEntities/ColosseumAceVesper") != null, "Apex Colosseum spawns Tower Ace Vesper")
	_ok(col.get_node_or_null("YSortEntities/ColosseumTacticianNia") != null, "Apex Colosseum spawns Tactician Nia")
	_ok(col.get_node_or_null("YSortEntities/ColosseumRookiePip") != null, "Apex Colosseum spawns Colosseum Fan Pip")
	_ok(col.get_node_or_null("YSortEntities/ColosseumMascotSpinosurge") != null, "Apex Colosseum spawns Colosseum Spinosurge")
	await _snap("v1619_08_colosseum_lively.png")
	col.queue_free()
	await _wait(4)

	# 9. Sparkcrag Guildhall — 3 Specialists + 2 Guild Visitors + Forge Ankylith
	var guild := (load("res://scenes/interiors/SparkcragGuildhall.tscn") as PackedScene).instantiate()
	add_child(guild)
	await _wait(14)
	_ok(guild.get_node_or_null("YSortEntities/GuildVisitorMilo") != null, "Sparkcrag Guildhall spawns Guild Apprentice Milo")
	_ok(guild.get_node_or_null("YSortEntities/GuildScholarNia") != null, "Sparkcrag Guildhall spawns Guild Scholar Nia")
	_ok(guild.get_node_or_null("YSortEntities/GuildMascotAnkylith") != null, "Sparkcrag Guildhall spawns Forge Ankylith")
	await _snap("v1619_09_guildhall_lively.png")
	guild.queue_free()
	await _wait(4)

	# 10. Route 1 Overworld — Friendly Trail Walkers + Sunny Sapshell & Microrapt + Fireflies
	var r1 := (load("res://scenes/overworld/route_1.tscn") as PackedScene).instantiate()
	add_child(r1)
	await _wait(14)
	_ok(r1.get_node_or_null("YSortEntities/Route1TrailBotanist") != null, "Route 1 spawns Berry Guide Clara")
	_ok(r1.get_node_or_null("YSortEntities/Route1SunnySapshell") != null, "Route 1 spawns Trail Sapshell")
	var r1_pl := r1.get("player") as Node2D
	if is_instance_valid(r1_pl):
		r1_pl.global_position = Vector2(468.0, 444.0)
	await _wait(8)
	await _snap("v1619_10_route1_lively.png")
	r1.queue_free()
	await _wait(4)

	# 11. Fusion Coral Atoll (Post-Game Fusion Archipelago Living Population!)
	var fc := (load("res://scenes/overworld/fusion_coral_atoll.tscn") as PackedScene).instantiate()
	add_child(fc)
	await _wait(14)
	_ok(fc.get_node_or_null("YSortEntities/FusionExplorerA_prism_shoreline") != null, "Fusion Coral Atoll spawns Coral Splicer Kai")
	_ok(fc.get_node_or_null("YSortEntities/FusionDinoA_prism_shoreline") != null, "Fusion Coral Atoll spawns Nautilore")
	await _snap("v1619_11_fusion_coral_lively.png")
	fc.queue_free()
	await _wait(4)

	print("=== v1.6.19 LIVING INTERIORS & WORLD QC RESULT: %d PASSED / %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

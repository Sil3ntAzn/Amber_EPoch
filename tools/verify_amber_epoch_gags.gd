extends Node

## Automated Verification Suite for All 7 AmberEpochGagInteractable Gags
## (res://tools/verify_amber_epoch_gags.gd / .tscn)

var _passed: int = 0
var _failed: int = 0
var _captured_battle_payload: Dictionary = {}


func start_battle(payload: Dictionary) -> void:
	_captured_battle_payload = payload.duplicate(true)


func _assert_ok(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		push_error("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	await get_tree().process_frame
	print("=== AMBER EPOCH: 7 GAG INTERACTABLES VERIFICATION ===")

	var gag_ps := load("res://scenes/world/mechanics/AmberEpochGagInteractable.tscn") as PackedScene
	_assert_ok(gag_ps != null, "AmberEpochGagInteractable.tscn loads cleanly")
	if gag_ps == null:
		get_tree().quit(1)
		return

	# 1. Four dialogue-only gags (Lava Fisherman, Chrono Commuter, F11 Sign, Mess Hall Yelp)
	var simple_cases: Array[Dictionary] = [
		{ "type": AmberEpochGagInteractable.GagType.LAVA_FISHERMAN, "needle": "heavier sinker", "label": "LAVA_FISHERMAN" },
		{ "type": AmberEpochGagInteractable.GagType.CHRONO_COMMUTER, "needle": "is that a raptor?", "label": "CHRONO_COMMUTER" },
		{ "type": AmberEpochGagInteractable.GagType.F11_SIGN, "needle": "Press F11", "label": "F11_SIGN" },
		{ "type": AmberEpochGagInteractable.GagType.MESS_HALL_YELP, "needle": "1-STAR REVIEW", "label": "MESS_HALL_YELP" },
	]
	for sc in simple_cases:
		var g := gag_ps.instantiate() as AmberEpochGagInteractable
		g.gag_type = int(sc["type"]) as AmberEpochGagInteractable.GagType
		add_child(g)
		await get_tree().process_frame
		await g.interact(null)
		var msg := g.get_last_toast()
		_assert_ok(msg.contains(str(sc["needle"])), "%s emits expected gag toast" % str(sc["label"]), msg)
		g.queue_free()
		await get_tree().process_frame

	# 2. Shady Fossil Salesman (insufficient gold -> 500G purchase -> Slightly Warm Rock -> no refunds)
	GameState.reset_for_new_game(false)
	GameState.gold = 250
	var salesman := gag_ps.instantiate() as AmberEpochGagInteractable
	salesman.gag_type = AmberEpochGagInteractable.GagType.SHADY_FOSSIL_SALESMAN
	add_child(salesman)
	await get_tree().process_frame

	await salesman.interact(null)
	_assert_ok(
		salesman.get_last_toast().contains("500G") and not GameState.has_flag("bought_scam_rock") and GameState.gold == 250,
		"SHADY_FOSSIL_SALESMAN rejects broke player (< 500G) without taking gold"
	)

	GameState.gold = 800
	await salesman.interact(null)
	_assert_ok(
		GameState.gold == 300
		and int(GameState.bag.get("slightly_warm_rock", 0)) == 1
		and GameState.has_flag("bought_scam_rock")
		and salesman.get_last_toast().contains("Slightly Warm Rock"),
		"SHADY_FOSSIL_SALESMAN deducts 500G, adds slightly_warm_rock, sets bought_scam_rock",
		"gold=%d bag=%d" % [GameState.gold, int(GameState.bag.get("slightly_warm_rock", 0))]
	)

	await salesman.interact(null)
	_assert_ok(
		salesman.get_last_toast().contains("No refunds") and GameState.gold == 300,
		"SHADY_FOSSIL_SALESMAN shows 'No refunds' line on repeat talk"
	)
	salesman.queue_free()
	await get_tree().process_frame

	# 2b. Fossil Revival Lab Tech refunds 500G and removes slightly_warm_rock (both Popup UI & GameState.revive_fossil!)
	var revival_ps := load("res://ui/fossil_revival_popup.tscn") as PackedScene
	var rev_ui := revival_ps.instantiate() as FossilRevivalPopup
	add_child(rev_ui)
	await get_tree().process_frame
	var sel_before := rev_ui.get_selected_fossil_id()
	rev_ui.initiate_revival()
	await get_tree().process_frame
	_assert_ok(
		sel_before == "slightly_warm_rock"
		and GameState.gold == 800
		and not GameState.bag.has("slightly_warm_rock"),
		"FossilRevivalPopup Lab Tech sighs, removes slightly_warm_rock, and refunds 500G",
		"sel=%s gold=%d bag=%d" % [sel_before, GameState.gold, int(GameState.bag.get("slightly_warm_rock", 0))]
	)
	rev_ui.queue_free()
	await get_tree().process_frame

	GameState.add_item("slightly_warm_rock", 1)
	var direct_res := GameState.revive_fossil("slightly_warm_rock", "", false, false)
	_assert_ok(
		str(direct_res.get("reason", "")) == "scam_rock_refunded"
		and GameState.gold == 1300
		and not GameState.bag.has("slightly_warm_rock"),
		"GameState.revive_fossil('slightly_warm_rock') also refunds 500G cleanly"
	)

	# 3. Prehistoric Joey -> Lv. 6 "TOP PERCENT" Kindlony trainer battle + ArenaBattleScene boot + repeat dialogue
	GameState.reset_for_new_game(false)
	var joey := gag_ps.instantiate() as AmberEpochGagInteractable
	joey.gag_type = AmberEpochGagInteractable.GagType.PREHISTORIC_JOEY
	add_child(joey)
	await get_tree().process_frame
	_captured_battle_payload.clear()
	await joey.interact(null)
	_assert_ok(
		str(_captured_battle_payload.get("species_id", "")) == "kindlony"
		and str(_captured_battle_payload.get("nickname", "")) == "TOP PERCENT"
		and int(_captured_battle_payload.get("level", 0)) == 6
		and bool(_captured_battle_payload.get("is_trainer_battle", false))
		and str(_captured_battle_payload.get("trainer_name", "")) == "Prehistoric Joey"
		and str(_captured_battle_payload.get("flag_on_victory", "")) == "defeated_prehistoric_joey",
		"PREHISTORIC_JOEY launches exact Lv. 6 'TOP PERCENT' Kindlony trainer payload"
	)

	# Boot ArenaBattleScene with Joey's flat trainer payload to verify nickname & trainer mode!
	GameState.party.clear()
	GameState.party.append(GameState.create_creature("kindlony", 15))
	GameState.pending_battle_context = _captured_battle_payload.duplicate(true)
	var battle_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := battle_ps.instantiate()
	add_child(arena)
	await get_tree().process_frame
	await get_tree().process_frame
	var eb: ArenaBattler = arena.get("enemy_battler") as ArenaBattler
	var ctx_loaded: Dictionary = arena.get("_battle_context") as Dictionary
	_assert_ok(
		eb != null and eb.species_id == "kindlony" and eb.display_name == "TOP PERCENT" and eb.level == 6 and str(ctx_loaded.get("mode", "")) == "trainer",
		"ArenaBattleScene boots Prehistoric Joey as trainer battle with nicknamed 'TOP PERCENT'",
		"sp=%s name=%s lv=%d mode=%s" % [eb.species_id if eb != null else "null", eb.display_name if eb != null else "null", eb.level if eb != null else -1, str(ctx_loaded.get("mode", ""))]
	)
	arena.queue_free()
	await get_tree().process_frame

	GameState.set_flag("defeated_prehistoric_joey", true)
	await joey.interact(null)
	_assert_ok(
		joey.get_last_toast().contains("STILL comfy"),
		"PREHISTORIC_JOEY plays post-victory pelt line once defeated_prehistoric_joey is set"
	)
	joey.queue_free()
	await get_tree().process_frame

	# 4. Definitely Just A Rock -> 5-poke escalation -> Lv. 38 Chonk 2.0 ambush -> post-defeat rock line
	GameState.reset_for_new_game(false)
	var rock := gag_ps.instantiate() as AmberEpochGagInteractable
	rock.gag_type = AmberEpochGagInteractable.GagType.DEFINITELY_JUST_A_ROCK
	add_child(rock)
	await get_tree().process_frame

	var expected_pokes: Array[String] = [
		"It's a rock.",
		"Still a rock.",
		"Seriously, it's just basalt.",
		"Stop poking it.",
	]
	var pokes_ok := true
	for i in range(4):
		_captured_battle_payload.clear()
		await rock.interact(null)
		if rock.get_last_toast() != expected_pokes[i] or not _captured_battle_payload.is_empty():
			pokes_ok = false
			push_error("Rock poke %d mismatch: got '%s'" % [i + 1, rock.get_last_toast()])
	_assert_ok(pokes_ok, "DEFINITELY_JUST_A_ROCK escalates through all 4 warning pokes cleanly")

	_captured_battle_payload.clear()
	await rock.interact(null)
	_assert_ok(
		rock.get_last_toast().contains("lunged at you")
		and str(_captured_battle_payload.get("species_id", "")) == "chonk_2_0"
		and int(_captured_battle_payload.get("level", 0)) == 38
		and str(_captured_battle_payload.get("flag_on_capture", "")) == "defeated_suspicious_rock"
		and str(_captured_battle_payload.get("flag_on_victory", "")) == "defeated_suspicious_rock",
		"5th rock poke ambushes with Lv. 38 Chonk 2.0 & sets defeated_suspicious_rock on catch/win"
	)

	GameState.set_flag("defeated_suspicious_rock", true)
	await rock.interact(null)
	_assert_ok(
		rock.get_last_toast() == "Now it's actually just a rock.",
		"DEFINITELY_JUST_A_ROCK becomes a normal rock after defeated_suspicious_rock"
	)
	rock.queue_free()
	await get_tree().process_frame

	# 5. Verify all 7 Quick Placement Map locations (6 overworld zones + Noticeboard inside Hearthstone Mess Hall)
	var scene_checks: Array[Dictionary] = [
		{ "path": "res://scenes/overworld/caldera_flats.tscn", "node": "GagLavaFisherman", "type": AmberEpochGagInteractable.GagType.LAVA_FISHERMAN },
		{ "path": "res://scenes/overworld/sparkcrag_city.tscn", "node": "GagChronoCommuter", "type": AmberEpochGagInteractable.GagType.CHRONO_COMMUTER },
		{ "path": "res://scenes/overworld/ochrebasin.tscn", "node": "GagShadyFossilSalesman", "type": AmberEpochGagInteractable.GagType.SHADY_FOSSIL_SALESMAN },
		{ "path": "res://scenes/overworld/route_1.tscn", "node": "GagPrehistoricJoey", "type": AmberEpochGagInteractable.GagType.PREHISTORIC_JOEY },
		{ "path": "res://scenes/overworld/stormcrest_highlands.tscn", "node": "GagDefinitelyJustARock", "type": AmberEpochGagInteractable.GagType.DEFINITELY_JUST_A_ROCK },
		{ "path": "res://scenes/overworld/sparkcrag_city.tscn", "node": "GagF11Sign", "type": AmberEpochGagInteractable.GagType.F11_SIGN },
	]
	var all_placed_ok := true
	for sc_d in scene_checks:
		var ps := load(str(sc_d["path"])) as PackedScene
		if ps == null:
			all_placed_ok = false
			push_error("Failed to load scene %s" % str(sc_d["path"]))
			continue
		var inst := ps.instantiate()
		add_child(inst)
		await get_tree().process_frame
		var nd := inst.find_child(str(sc_d["node"]), true, false) as AmberEpochGagInteractable
		if nd == null or int(nd.gag_type) != int(sc_d["type"]):
			all_placed_ok = false
			push_error("Missing or mismatched %s in %s" % [str(sc_d["node"]), str(sc_d["path"])])
		inst.queue_free()
		await get_tree().process_frame
	_assert_ok(all_placed_ok, "All 6 overworld gags match the exact Quick Placement Map locations")

	var mess_ps := load("res://scenes/pois/HearthstoneMessHall.tscn") as PackedScene
	var mess_ok := false
	if mess_ps != null:
		var mh := mess_ps.instantiate() as HearthstoneMessHall
		add_child(mh)
		await get_tree().process_frame
		var nb_msg := mh.inspect_noticeboard()
		var menu_l := mh.open_daily_mess_hall_menu()
		var nb_btn := menu_l.find_child("MessHallNoticeboardButton", true, false) as Button
		mess_ok = (
			mh.noticeboard_gag != null
			and mh.noticeboard_gag.gag_type == AmberEpochGagInteractable.GagType.MESS_HALL_YELP
			and nb_msg.contains("1-STAR REVIEW")
			and nb_btn != null
		)
		mh.queue_free()
		await get_tree().process_frame
	_assert_ok(mess_ok, "MESS_HALL_YELP mounts Noticeboard + 1-STAR REVIEW button inside The Hearthstone Mess Hall")

	print("----------------------------------------------------------------------")
	print("7 GAGS VERIFICATION SUMMARY: %d passed | %d failed" % [_passed, _failed])
	print("RESULT: %s" % ("PASSED" if _failed == 0 else "FAILED"))
	get_tree().quit(0 if _failed == 0 else 1)

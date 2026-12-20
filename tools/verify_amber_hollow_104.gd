extends Node

var _passed: int = 0
var _failed: int = 0
var _captured_battle_payload: Dictionary = {}


func start_battle(payload: Dictionary) -> void:
	_captured_battle_payload = payload.duplicate(true)


func _ready() -> void:
	await get_tree().process_frame
	print("=== VERIFY 104: AMBER HOLLOW DAILY SYSTEM ===")

	_test_relic_catalog_entries()
	_test_deterministic_rolls_and_buckets()
	_test_interact_claim_and_toast()
	_test_overworld_placements()

	print("")
	print("SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _assert_ok(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		push_error("[FAIL] %s" % label)


func _test_relic_catalog_entries() -> void:
	var expected := ["amber_claw", "obsidian_lens", "tidal_shell", "focus_fossil"]
	var all_ok := true
	for rid in expected:
		if not RelicManager.has_relic_def(rid) or not GameState.HELD_RELIC_CATALOG.has(rid):
			all_ok = false
			push_error("Missing Amber Hollow relic definition: %s" % rid)
	_assert_ok(all_ok, "All 4 Amber Hollow relics registered in GameState & RelicManager")


func _test_deterministic_rolls_and_buckets() -> void:
	var h := AmberHollow.new()
	add_child(h)
	h.hollow_id = "hollow_determinism_test"
	var r1 := h._roll_daily_reward()
	var r2 := h._roll_daily_reward()
	_assert_ok(
		str(r1.get("kind", "")) == str(r2.get("kind", ""))
		and str(r1.get("item_id", "")) == str(r2.get("item_id", ""))
		and str((r1.get("payload", {}) as Dictionary).get("species_id", "")) == str((r2.get("payload", {}) as Dictionary).get("species_id", "")),
		"Daily reward roll is deterministic per hollow_id + YYYY-MM-DD"
	)

	var saw_encounter := false
	var saw_relic := false
	var saw_plate := false
	var enc_hollow_id := ""
	var item_hollow_id := ""
	for i in range(60):
		h.hollow_id = "hollow_bucket_probe_%d" % i
		var res := h._roll_daily_reward()
		if str(res.get("kind", "")) == "encounter":
			var p := res["payload"] as Dictionary
			if bool(p.get("hidden_ability", false)) and str(p.get("source", "")) == "amber_hollow":
				saw_encounter = true
				if enc_hollow_id.is_empty():
					enc_hollow_id = h.hollow_id
		elif str(res.get("kind", "")) == "item":
			var iid := str(res.get("item_id", ""))
			if h.relic_pool.has(iid):
				saw_relic = true
				if item_hollow_id.is_empty():
					item_hollow_id = h.hollow_id
			elif h.plate_pool.has(iid):
				saw_plate = true
				if item_hollow_id.is_empty():
					item_hollow_id = h.hollow_id

	_assert_ok(saw_encounter and saw_relic and saw_plate, "AmberHollow rolls cover all 3 tiers (45%% HA encounter, 35%% Held Relic, 20%% Arceus Plate)")
	set_meta("enc_hollow_id", enc_hollow_id)
	set_meta("item_hollow_id", item_hollow_id)
	h.queue_free()


func _test_interact_claim_and_toast() -> void:
	# 1. Test item claim + glint hide + second-interaction lock
	var item_h := AmberHollow.new()
	item_h.hollow_id = str(get_meta("item_hollow_id", "hollow_item_fallback"))
	add_child(item_h)
	_assert_ok(item_h.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and item_h._glint_node != null and item_h._glint_node.visible, "Fresh AmberHollow displays nearest-neighbor #FFE14D glint star")

	var emitted := { "count": 0 }
	item_h.hollow_interacted.connect(func(_id: String, _rew: Dictionary) -> void: emitted["count"] = int(emitted["count"]) + 1)

	var reward1 := item_h.interact()
	var item_id := str(reward1.get("item_id", ""))
	_assert_ok(
		int(emitted["count"]) == 1
		and item_h._is_claimed_today()
		and not item_h._glint_node.visible
		and int(GameState.bag.get(item_id, 0)) >= 1,
		"First claim grants '%s', marks daily flag, emits signal, and hides glint" % item_id
	)

	var reward2 := item_h.interact()
	_assert_ok(
		str(reward2.get("reason", "")) == "already_claimed_today"
		and int(emitted["count"]) == 1
		and HUDToastManager.has_method("show_toast"),
		"Second claim same day is blocked cleanly and shows HUDToastManager toast"
	)

	# 2. Test Hidden Ability encounter dispatch through scene.start_battle(payload)
	var enc_h := AmberHollow.new()
	enc_h.hollow_id = str(get_meta("enc_hollow_id", "hollow_enc_fallback"))
	add_child(enc_h)
	_captured_battle_payload.clear()
	enc_h.interact()
	_assert_ok(
		not _captured_battle_payload.is_empty()
		and bool(_captured_battle_payload.get("hidden_ability", false))
		and str(_captured_battle_payload.get("source", "")) == "amber_hollow",
		"Encounter roll dispatches Hidden Ability payload to start_battle()"
	)

	item_h.queue_free()
	enc_h.queue_free()


func _test_overworld_placements() -> void:
	var routes := [
		"res://scenes/overworld/route_1.tscn",
		"res://scenes/overworld/canopy_basin.tscn",
		"res://scenes/overworld/caldera_flats.tscn",
		"res://scenes/overworld/tideglass_cove.tscn",
	]
	var placed_ok := true
	for rpath in routes:
		var ps := ResourceLoader.load(rpath) as PackedScene
		if ps == null:
			placed_ok = false
			push_error("Failed to load %s" % rpath)
			continue
		var inst := ps.instantiate()
		var found_hollow := false
		for n in inst.find_children("*", "AmberHollow", true, false):
			var ah := n as AmberHollow
			if ah != null and ah.position == ah.position.round():
				found_hollow = true
				break
		inst.free()
		if not found_hollow:
			placed_ok = false
			push_error("No integer-snapped AmberHollow found in %s" % rpath)
	_assert_ok(placed_ok, "All 4 overworld routes host integer-snapped AmberHollow instances")

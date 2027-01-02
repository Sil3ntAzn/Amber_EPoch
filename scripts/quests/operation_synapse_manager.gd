class_name OperationSynapseManager
extends RefCounted

## Master Controller for the 4-Act Post-Story Expansion: Operation Synapse ("The Shadow in the Amber").
## Loads res://data/quests/operation_synapse.json and manages:
##   - Post-Champion unlock (`champion_defeated == true`) & Basalt Haven comms summons
##   - Act I (The Basalt Tremor): von Valencius & Rival Rory lab briefing via HD2DDialogueBox -> unlocks Synapse Anomaly Zones
##   - Act II (Containing the Vanguard): Register >= 10 distinct Swarm bio-forms -> synthesizes Synapse Dampener
##   - Act III (The Crusher Gauntlet): Basalt Chasm Chrono-Rift 3-chamber dungeon -> sever 3 Synapse Spires
##   - Act IV (Severing the Hive Mind): #093 Swarmlord (Lv. 85) climax, wrap-up epilogue, Synapse Medal,
##     and 5 optional Mythic Rift Echo apex hunts (Lv. 88–95) on WorldMapUI
##   - Rift Biomass drops & Prof. von Valencius Evolution Item Exchange

const QUEST_JSON_PATH: String = "res://data/quests/operation_synapse.json"
const QUEST_ID: String = "operation_synapse"
const REQUIRED_SWARM_REGISTRATIONS: int = 10
const TOTAL_SPIRES: int = 3

static var _loaded: bool = false
static var _data: Dictionary = {}


static func reload() -> void:
	_loaded = false
	_ensure_loaded()


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_data.clear()
	if not FileAccess.file_exists(QUEST_JSON_PATH):
		return
	var raw := FileAccess.get_file_as_string(QUEST_JSON_PATH)
	if raw.strip_edges().is_empty():
		return
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		_data = (parsed as Dictionary).duplicate(true)


static func get_quest_data() -> Dictionary:
	_ensure_loaded()
	return _data.duplicate(true)


static func is_unlocked() -> bool:
	if GameState == null:
		return false
	return (
		bool(GameState.get_flag("champion_defeated", false))
		or bool(GameState.get_flag("epoch_council_cleared", false))
		or bool(GameState.is_prime_sovereign)
	)


static func get_current_act() -> int:
	if GameState == null:
		return 0
	var act := clampi(int(GameState.get_flag("quest_synapse_act", 0)), 0, 4)
	# Existing saves only recorded the briefing and the synthesis.
	return 2 if act == 1 and get_registered_swarm_count() > 0 else act


static func _bag_qty(item_id: String) -> int:
	if GameState == null:
		return 0
	return int(GameState.bag.get(item_id.strip_edges().to_lower(), 0))


static func has_synapse_dampener() -> bool:
	if GameState == null:
		return false
	return bool(GameState.get_flag("synapse_dampener_obtained", false)) or _bag_qty("synapse_dampener") > 0


static func has_hive_mind_master_emblem() -> bool:
	if GameState == null:
		return false
	return bool(GameState.get_flag("hive_mind_master_emblem_obtained", false)) or _bag_qty("hive_mind_master_emblem") > 0


static func is_swarmlord_resolved() -> bool:
	if GameState == null:
		return false
	return bool(GameState.get_flag("synapse_swarmlord_resolved", false))


static func get_severed_spires() -> Array[String]:
	var out: Array[String] = []
	if GameState == null:
		return out
	var raw: Variant = GameState.get_flag("synapse_spires_severed", [])
	if raw is Array:
		for s in (raw as Array):
			var sid := str(s).strip_edges().to_lower()
			if not sid.is_empty() and not out.has(sid):
				out.append(sid)
	return out


static func get_resolved_rift_echoes() -> Array[String]:
	var out: Array[String] = []
	if GameState == null:
		return out
	var raw: Variant = GameState.get_flag("synapse_rift_echoes_resolved", [])
	if raw is Array:
		for s in (raw as Array):
			var eid := str(s).strip_edges().to_lower()
			if not eid.is_empty() and not out.has(eid):
				out.append(eid)
	return out


static func get_registered_swarm_count() -> int:
	if GameState == null:
		return 0
	return TyranidSpeciesDB.get_registered_swarm_count(GameState.paleodex)


static func register_wild_contact(context: Dictionary) -> void:
	# Tall grass nests the expansion tag inside encounter. Visible spawns
	# may rebuild that dictionary from a lightweight species/level record.
	if context.get("mode", "") != "wild" or context.has("expansion") or get_current_act() < 1:
		return
	if GameState.is_simulated_battle(context) or context.get("no_story_side_effects", false):
		return
	var encounter: Dictionary = context.get("encounter", {})
	var sid := str(encounter.get("species_id", ""))
	if not TyranidSpeciesDB.is_tyranid(sid):
		return
	if not encounter.get("is_synapse_anomaly", false) and not context.get("from_overworld_spawn", false):
		return
	context["expansion"] = "operation_synapse"
	GameState.mark_species_seen(sid, bool(encounter.get("is_shiny", false)), false)


static func can_synthesize_dampener() -> bool:
	return get_current_act() >= 1 and not has_synapse_dampener() and get_registered_swarm_count() >= REQUIRED_SWARM_REGISTRATIONS


static func can_enter_chrono_rift() -> bool:
	return is_unlocked() and has_synapse_dampener()


static func check_unlock_and_sync(show_alert: bool = true) -> bool:
	## Called automatically on post-Champion save load or Hall of Fame exit.
	## Does NOT auto-start Operation Synapse until the player talks to Prof. von Valencius in his Lab.
	if not is_unlocked():
		return false
	_ensure_loaded()
	if show_alert and get_current_act() == 0:
		var acts: Array = _data.get("acts", []) as Array
		var alert_txt := "INCOMING LAB COMMS — PROF. VON VALENCIUS: Return to Basalt Haven Lab immediately!"
		if not acts.is_empty() and acts[0] is Dictionary:
			alert_txt = str((acts[0] as Dictionary).get("comms_alert", alert_txt))
		if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
			HUDToastManager.show_toast(alert_txt)
	return true


static func complete_act1_briefing() -> Dictionary:
	## Advances Operation Synapse to Act I (activating Synapse Anomaly Zones on WorldMapUI).
	if not is_unlocked():
		return { "ok": false, "reason": "champion_not_defeated" }
	if get_current_act() > 0:
		return { "ok": true, "act": get_current_act() }
	if GameState != null:
		GameState.set_flag("synapse_act1_briefed", true, false)
		if get_current_act() < 1:
			GameState.set_flag("quest_synapse_act", 1, false)
	if QuestManager != null:
		if not QuestManager.is_quest_active(QUEST_ID):
			QuestManager.start_quest(QUEST_ID, false)
		QuestManager.advance_quest_objective(QUEST_ID, 1, false, false)
	return { "ok": true, "act": get_current_act() }


static func try_synthesize_synapse_dampener() -> Dictionary:
	## Completes Act II once >= 10 distinct Swarm bio-forms are registered, awarding Synapse Dampener & unlocking Act III.
	if not is_unlocked() or get_current_act() == 0 or has_synapse_dampener():
		return { "ok": false, "reason": "synthesis_unavailable" }
	var reg := get_registered_swarm_count()
	if reg < REQUIRED_SWARM_REGISTRATIONS:
		return { "ok": false, "reason": "insufficient_registrations", "registered": reg, "required": REQUIRED_SWARM_REGISTRATIONS }
	if GameState != null:
		if not has_synapse_dampener():
			GameState.add_item("synapse_dampener", 1)
		GameState.set_flag("synapse_dampener_obtained", true, false)
		if get_current_act() < 3:
			GameState.set_flag("quest_synapse_act", 3, false)
	if QuestManager != null:
		QuestManager.advance_quest_objective(QUEST_ID, 1, false, false)
	return { "ok": true, "act": get_current_act(), "item": "synapse_dampener" }


static func chamber_for(spire_id: String) -> Dictionary:
	_ensure_loaded()
	for act in _data.get("acts", []):
		for chamber in act.get("chambers", []):
			if chamber.get("spire_id", "") == spire_id:
				return chamber
	return {}


static func next_guardian(spire_id: String) -> Dictionary:
	if get_severed_spires().has(spire_id):
		return {}
	var pair: Array = chamber_for(spire_id).get("fixed_guardians", [])
	var cleared: Array = GameState.get_flag("synapse_first_guardians", [])
	var slot := 1 if cleared.has(spire_id) else 0
	return pair[slot] if pair.size() > slot else {}


# Called only after a wild victory or a successful capture. A stale battle
# callback cannot advance the second slot, even after saving and reloading.
static func resolve_guardian(spire_id: String, species_id: String) -> bool:
	var expected := next_guardian(spire_id)
	if not can_enter_chrono_rift() or expected.is_empty() or expected.species_id != species_id:
		return false
	var cleared: Array = GameState.get_flag("synapse_first_guardians", []).duplicate()
	var report: String
	if not cleared.has(spire_id):
		cleared.append(spire_id)
		GameState.set_flag("synapse_first_guardians", cleared, false)
		var next := next_guardian(spire_id)
		report = "One guardian left at %s. %s, Lv. %d." % [spire_id.get_slice("_", 2).capitalize(), str(next.species_id).capitalize(), int(next.level)]
	else:
		var result := sever_synapse_spire(spire_id)
		if not result.get("ok", false):
			return false
		grant_rift_encounter_drops("heavy_crusher")
		var count := get_severed_spires().size()
		var reports: Array = _data.get("spire_reports", [])
		var update := str(reports[count - 1]) if count <= reports.size() else ""
		report = "%d/3 spires silent. %s" % [count, update]
		if count == TOTAL_SPIRES:
			report += " The Rift Heart is open!"
	GameState.set_flag("synapse_field_report", report, false)
	return true


static func sever_synapse_spire(spire_id: String) -> Dictionary:
	var clean := spire_id.strip_edges().to_lower()
	if not can_enter_chrono_rift() or chamber_for(clean).is_empty() or get_severed_spires().has(clean):
		return { "ok": false, "reason": "invalid_spire" }
	var severed := get_severed_spires()
	if not severed.has(clean):
		severed.append(clean)
		GameState.set_flag("synapse_spires_severed", severed, false)
	var all_done := severed.size() >= TOTAL_SPIRES
	if all_done and QuestManager != null:
		QuestManager.advance_quest_objective(QUEST_ID, 1, false, false)
	return { "ok": true, "spire_id": clean, "severed_count": severed.size(), "rift_heart_unlocked": all_done }


static func is_rift_heart_unlocked() -> bool:
	return can_enter_chrono_rift() and get_severed_spires().size() >= TOTAL_SPIRES


static func resolve_swarmlord_encounter(captured: bool = false) -> Dictionary:
	## Marks #093 Swarmlord resolved, stabilizes the Rift, advances to Act IV & unlocks the 5 Mythic Rift Echoes!
	if not is_rift_heart_unlocked() or is_swarmlord_resolved():
		return { "ok": false }
	GameState.set_flag("synapse_field_report", "The eggs are safe. Come back to Basalt Haven Lab. There's someone I want you to meet.", false)
	GameState.set_flag("synapse_swarmlord_resolved", true, false)
	GameState.set_flag("quest_synapse_act", 4, false)
	if captured:
		GameState.mark_species_caught("swarmlord", false, false)
	else:
		GameState.mark_species_seen("swarmlord", false)
	grant_rift_encounter_drops("mythic_boss")
	return { "ok": true, "act": 4, "captured": captured, "mythic_echoes_unlocked": true }


static func complete_act4_epilogue() -> Dictionary:
	## Wrap-up celebration with Prof. von Valencius & Rival Rory in Basalt Haven -> awards Synapse Medal.
	if not is_swarmlord_resolved() or GameState == null:
		return { "ok": false, "reason": "swarmlord_not_resolved" }
	# QuestManager pays both the emblem and the credits.
	if QuestManager != null and not QuestManager.is_quest_completed(QUEST_ID):
		QuestManager.complete_quest(QUEST_ID, false)
	if _bag_qty("hive_mind_master_emblem") == 0:
		GameState.add_item("hive_mind_master_emblem", 1)
	GameState.set_flag("hive_mind_master_emblem_obtained", true, false)
	GameState.set_flag("synapse_act4_epilogue_seen", true, false)
	GameState.set_flag("synapse_field_report", "", false)
	return { "ok": true, "emblem": "hive_mind_master_emblem" }


static func finish_hive_battle(context: Dictionary) -> void:
	var guard := str(context.get("hive_guard_for", ""))
	if not guard.is_empty() and int(GameState.get_flag("hive_deck_" + guard, 0)) == 1:
		GameState.set_flag("hive_deck_" + guard,2,false)
	var nest := str(context.get("hive_nest", ""))
	if nest.is_empty() or GameState.has_flag("hive_rescued_" + nest): return
	GameState.set_flag("hive_rescued_" + nest,true,false)
	for hunt in get_mythic_rift_echoes():
		if not GameState.has_flag("hive_rescued_" + str(hunt.species_id)): return
	GameState.set_flag("hive_nursery_safe", true, false)
	GameState.add_item("rift_biomass",10,false,false)
	context["hive_rescue_bonus"] = 10


static func mark_rift_echo_resolved(echo_id: String, species_id: String = "", captured: bool = false) -> Dictionary:
	if GameState == null:
		return { "ok": false }
	var clean := echo_id.strip_edges().to_lower()
	var resolved := get_resolved_rift_echoes()
	if not clean.is_empty() and not resolved.has(clean):
		resolved.append(clean)
		GameState.set_flag("synapse_rift_echoes_resolved", resolved, false)
	if not species_id.is_empty():
		if captured:
			GameState.mark_species_caught(species_id, false, false)
		else:
			GameState.mark_species_seen(species_id, false)
	var drops := grant_rift_encounter_drops("mythic_boss",not captured)
	return { "ok": true, "resolved_count": resolved.size(), "drops":drops }


static func get_anomaly_zones() -> Array[Dictionary]:
	_ensure_loaded()
	var out: Array[Dictionary] = []
	var raw: Variant = _data.get("synapse_anomaly_zones", [])
	if not (raw is Array):
		return out
	for item in (raw as Array):
		if not (item is Dictionary):
			continue
		var z := (item as Dictionary).duplicate(true)
		var pool: Array = z.get("species_pool", []) as Array
		var uncaught: Array[String] = []
		for sid_v in pool:
			var sid := str(sid_v).strip_edges().to_lower()
			var caught := false
			if GameState != null and GameState.paleodex.has(sid):
				caught = bool((GameState.paleodex[sid] as Dictionary).get("caught", false))
			if not caught:
				uncaught.append(sid)
		z["total_species"] = pool.size()
		z["uncaught_species"] = uncaught
		z["remaining_uncaught"] = uncaught.size()
		var coords: Array = z.get("map_coords", [198, 212]) as Array
		z["map_pos"] = Vector2(float(coords[0]), float(coords[1])).round() if coords.size() >= 2 else Vector2(198, 212)
		out.append(z)
	return out


static func get_mythic_rift_echoes(include_resolved: bool = true) -> Array[Dictionary]:
	_ensure_loaded()
	var out: Array[Dictionary] = []
	var raw: Variant = _data.get("mythic_rift_echoes", [])
	if not (raw is Array):
		return out
	var resolved_ids := get_resolved_rift_echoes()
	for item in (raw as Array):
		if not (item is Dictionary):
			continue
		var e := (item as Dictionary).duplicate(true)
		var eid := str(e.get("echo_id", "")).strip_edges().to_lower()
		var sid := str(e.get("species_id", "")).strip_edges().to_lower()
		var is_caught := GameState != null and GameState.paleodex.has(sid) and bool((GameState.paleodex[sid] as Dictionary).get("caught", false))
		var is_done := resolved_ids.has(eid) or is_caught
		e["is_resolved"] = is_done
		e["is_caught"] = is_caught
		if not include_resolved and is_done:
			continue
		var coords: Array = e.get("map_coords", [140, 184]) as Array
		e["map_pos"] = Vector2(float(coords[0]), float(coords[1])).round() if coords.size() >= 2 else Vector2(140, 184)
		out.append(e)
	return out


static func get_biomass_exchange_catalog() -> Array[Dictionary]:
	_ensure_loaded()
	var out: Array[Dictionary] = []
	var raw: Variant = _data.get("biomass_exchange", [])
	if raw is Array:
		for item in (raw as Array):
			if item is Dictionary:
				out.append((item as Dictionary).duplicate(true))
	return out


static func grant_rift_encounter_drops(tier: String = "vanguard", banners := true) -> Dictionary:
	## Awards Rift Biomass + bonus evolution item drops from Operation Synapse encounters.
	if GameState == null:
		return { "biomass": 0, "bonus_item": "" }
	var biomass_qty := 1
	var drop_chance := 0.20
	match tier.strip_edges().to_lower():
		"specialist":
			biomass_qty = 2
			drop_chance = 0.30
		"heavy_crusher":
			biomass_qty = 3
			drop_chance = 0.45
		"apex_boss", "mythic_boss", "bio_titan":
			biomass_qty = 5
			drop_chance = 0.85
	GameState.add_item("rift_biomass", biomass_qty, false, banners)
	var bonus_item := ""
	if randf() <= drop_chance:
		bonus_item = TyranidSpeciesDB.EVOLUTION_ITEM_IDS[randi() % TyranidSpeciesDB.EVOLUTION_ITEM_IDS.size()]
		GameState.add_item(bonus_item, 1, false, banners)
	return { "biomass": biomass_qty, "bonus_item": bonus_item }


static func exchange_rift_biomass(item_id: String) -> Dictionary:
	## Trades Rift Biomass at Prof. von Valencius's Lab for Tyranid evolution items.
	if GameState == null:
		return { "ok": false, "reason": "no_game_state" }
	var clean := item_id.strip_edges().to_lower()
	for entry in get_biomass_exchange_catalog():
		if str(entry.get("item_id", "")).strip_edges().to_lower() == clean:
			var cost: int = int(entry.get("cost", 4))
			var have: int = _bag_qty("rift_biomass")
			if have < cost:
				return { "ok": false, "reason": "insufficient_biomass", "have": have, "cost": cost }
			GameState.remove_item("rift_biomass", cost)
			GameState.add_item(clean, 1)
			return { "ok": true, "item_id": clean, "cost": cost, "remaining_biomass": _bag_qty("rift_biomass") }
	return { "ok": false, "reason": "unknown_item" }


static func build_boss_encounter_payload(species_id: String, level: int, bonus_shiny_rolls: int = 2, echo_id: String = "", return_scene_path: String = "") -> Dictionary:
	var sid := species_id.strip_edges().to_lower()
	var sp := TyranidSpeciesDB.build_species_base_entry(sid)
	var sig := TyranidSpeciesDB.get_signature_move(sid)
	var enc: Dictionary = {}
	if GameState != null:
		enc = GameState.prepare_wild_encounter(sid, level, GameState.BASE_SHINY_ODDS, false, bonus_shiny_rolls > 0)
		enc["species_id"] = sid
		enc["display_name"] = str(sp.get("display_name", sid.capitalize()))
		enc["level"] = level
		enc["is_legendary"] = bool(sp.get("is_legendary", true))
		enc["is_mythical"] = bool(sp.get("is_mythical", false))
		enc["bonus_shiny_rolls"] = bonus_shiny_rolls
		enc["expansion"] = "operation_synapse"
		if not sig.is_empty():
			var mvs: Array = (enc.get("moves", []) as Array).duplicate()
			if not mvs.has(sig):
				mvs.insert(0, sig)
				if mvs.size() > 4:
					mvs.resize(4)
				enc["moves"] = mvs
	var payload := {
		"mode": "wild",
		"species_id": sid,
		"enemy_species_id": sid,
		"display_name": str(sp.get("display_name", sid.capitalize())),
		"level": level,
		"enemy_level": level,
		"is_legendary": bool(sp.get("is_legendary", true)),
		"is_legendary_encounter": true,
		"is_mythical": bool(sp.get("is_mythical", false)),
		"is_boss": true,
		"is_static": true,
		"can_catch": true,
		"bonus_shiny_rolls": bonus_shiny_rolls,
		"signature_move": sig,
		"habitat": "obsidian_badlands",
		"habitat_id": "obsidian_peak",
		"battle_habitat": "obsidian_badlands",
		"battle_bgm": "legendary_battle_default",
		"expansion": "operation_synapse",
		"echo_id": echo_id,
		"encounter": enc,
		"return_scene_path": return_scene_path,
		"no_intro": true,
	}
	# Remote hunts inherit the encounter site rather than the departure town.
	if echo_id.begins_with("echo_"):
		for hunt in get_mythic_rift_echoes():
			if hunt.echo_id != echo_id: continue
			var site := str(hunt.zone_id)
			if echo_id == "echo_old_one_eye":
				payload.field_effect_id = FieldEffectManager.FIELD_BASALT_STADIUM
			payload.merge({"zone_id": site, "habitat": site, "habitat_id": site, "battle_habitat": site}, true)
			break
	return payload


static func run_valencius_lab_briefing(host: Node, player: OverworldPlayer = null, on_done: Callable = Callable()) -> HD2DDialogueBox:
	## Runs the contextual Operation Synapse lab briefing (Act I, Act II Dampener synthesis,
	## Act IV Swarmlord epilogue, or progress reminder) using the upgraded HD2DDialogueBox (res://ui/dialogue_box.tscn).
	_ensure_loaded()
	if host == null:
		return null
	var dlg := HD2DDialogueBox.instantiate_in(host)
	var act := get_current_act()
	var beats: Array[Dictionary] = []
	var final_action := Callable()

	if act == 0:
		var acts: Array = _data.get("acts", []) as Array
		if not acts.is_empty() and acts[0] is Dictionary:
			for b in ((acts[0] as Dictionary).get("briefing_dialogue", []) as Array):
				if b is Dictionary:
					beats.append(b as Dictionary)
		final_action = func() -> void:
			complete_act1_briefing()
			if on_done.is_valid():
				on_done.call()
	elif act < 3 and can_synthesize_dampener():
		var acts2: Array = _data.get("acts", []) as Array
		if acts2.size() > 1 and acts2[1] is Dictionary:
			for b in ((acts2[1] as Dictionary).get("synthesis_dialogue", []) as Array):
				if b is Dictionary:
					beats.append(b as Dictionary)
		final_action = func() -> void:
			try_synthesize_synapse_dampener()
			if AudioManager != null:
				AudioManager.play_jingle("item_get")
			if on_done.is_valid():
				on_done.call()
	elif is_swarmlord_resolved() and not bool(GameState.get_flag("synapse_act4_epilogue_seen", false)):
		var acts4: Array = _data.get("acts", []) as Array
		if acts4.size() > 3 and acts4[3] is Dictionary:
			for b in ((acts4[3] as Dictionary).get("epilogue_dialogue", []) as Array):
				if b is Dictionary:
					beats.append(b as Dictionary)
		final_action = func() -> void:
			complete_act4_epilogue()
			if AudioManager != null:
				AudioManager.play_jingle("badge_get")
			if on_done.is_valid():
				on_done.call()
	else:
		var reg := get_registered_swarm_count()
		var msg := ""
		if not has_synapse_dampener():
			msg = "You've registered %d/%d distinct Swarm bio-forms in the Paleodex. Check the pulsing violet Synapse Anomalies on your World Map, then bring me 10 entries for the Synapse Dampener!" % [reg, REQUIRED_SWARM_REGISTRATIONS]
		elif not is_swarmlord_resolved():
			msg = "Your Synapse Dampener is online! Enter the Basalt Chasm Chrono-Rift, sever all 3 Synapse Spires (%d/3 severed), and confront the Swarmlord in the Rift Heart!" % get_severed_spires().size()
		else:
			var bm: int = _bag_qty("rift_biomass")
			msg = "The rift is quiet. Check Legendary habitats in your Field Kit for echoes. You've got %d Rift Biomass to trade for evolution stones." % bm
		beats.append({
			"speaker": "PROF. VON VALENCIUS",
			"portrait_id": "valencius",
			"lines": [msg],
		})
		var bm_qty: int = _bag_qty("rift_biomass")
		if (has_synapse_dampener() or is_swarmlord_resolved()) and bm_qty >= 4:
			final_action = func() -> void:
				open_biomass_exchange_modal(host, player, on_done)
		else:
			final_action = on_done

	_play_dialogue_beat(dlg, beats, 0, player, final_action)
	return dlg


static func _play_dialogue_beat(
	dlg: HD2DDialogueBox,
	beats: Array[Dictionary],
	idx: int,
	player: OverworldPlayer,
	final_action: Callable
) -> void:
	if not is_instance_valid(dlg):
		return
	if idx >= beats.size():
		dlg.queue_free()
		if final_action.is_valid():
			final_action.call()
		return
	var beat: Dictionary = beats[idx]
	var spk := str(beat.get("speaker", "PROF. VON VALENCIUS"))
	var pid := str(beat.get("portrait_id", "valencius"))
	var raw_lines: Array = beat.get("lines", []) as Array
	var packed := PackedStringArray()
	for ln in raw_lines:
		packed.append(str(ln))
	dlg.open_dialogue(spk, packed, func() -> void:
		_play_dialogue_beat(dlg, beats, idx + 1, player, final_action)
	, null, pid, player, null)


static func open_biomass_exchange_modal(host: Node, player: OverworldPlayer = null, on_closed: Callable = Callable()) -> CanvasLayer:
	## Interactive Carved-Bronze Rift Biomass Evolution Stone Exchange (ZERO StyleBoxFlat!).
	if host == null:
		return null
	var existing := host.get_node_or_null("RiftBiomassExchangeModal") as CanvasLayer
	if is_instance_valid(existing):
		return existing
	if is_instance_valid(player):
		player.set_movement_locked(true)

	var modal := _RiftBiomassExchangeModal.new()
	modal.name = "RiftBiomassExchangeModal"
	modal.locked_player = player
	modal.closed_cb = on_closed
	host.add_child(modal)
	return modal


class _RiftBiomassExchangeModal extends CanvasLayer:
	var locked_player: OverworldPlayer = null
	var closed_cb: Callable = Callable()
	var _status_lbl: Label = null
	var _bm_lbl: Label = null
	var _row_btns: Array[Button] = []

	func _ready() -> void:
		layer = 88
		process_mode = Node.PROCESS_MODE_ALWAYS
		if MesozoicUIStyle != null:
			MesozoicUIStyle.register_active_dialogue(self)
		_build_ui()

	func _exit_tree() -> void:
		if MesozoicUIStyle != null:
			MesozoicUIStyle.unregister_active_dialogue(self)
		if is_instance_valid(locked_player):
			locked_player.set_movement_locked(false)
			locked_player = null

	func close_modal() -> void:
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.0, -4.0, "SFX_UI")
		var cb := closed_cb
		closed_cb = Callable()
		queue_free()
		if cb.is_valid():
			cb.call()

	func _build_ui() -> void:
		var fnt := MesozoicUIStyle.get_pixel_font()
		var tfnt := MesozoicUIStyle.get_title_font()

		var dim := ColorRect.new()
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.color = Color(0.03, 0.02, 0.05, 0.62)
		add_child(dim)

		var panel := PanelContainer.new()
		panel.name = "BiomassExchangePanel"
		panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		panel.position = Vector2(56.0, 26.0)
		panel.size = Vector2(272.0, 188.0)
		panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 12.0, 10.0, 12.0, 10.0))
		add_child(panel)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		panel.add_child(vb)

		var hdr := HBoxContainer.new()
		vb.add_child(hdr)
		var title := Label.new()
		title.text = "RIFT BIOMASS EXCHANGE"
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.add_theme_font_override("font", tfnt)
		title.add_theme_font_size_override("font_size", 8)
		title.add_theme_color_override("font_color", Color("#E6B8FF"))
		hdr.add_child(title)

		_bm_lbl = Label.new()
		_bm_lbl.add_theme_font_override("font", fnt)
		_bm_lbl.add_theme_font_size_override("font_size", 7)
		_bm_lbl.add_theme_color_override("font_color", Color("#FFD868"))
		hdr.add_child(_bm_lbl)

		var catalog := OperationSynapseManager.get_biomass_exchange_catalog()
		for entry in catalog:
			var iid := str(entry.get("item_id", ""))
			var iname := str(entry.get("name", iid.capitalize()))
			var cost := int(entry.get("cost", 4))
			var btn := Button.new()
			btn.name = "BiomassBtn_" + iid
			btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.custom_minimum_size = Vector2(0.0, 17.0)
			btn.add_theme_font_override("font", fnt)
			btn.add_theme_font_size_override("font_size", 7)
			btn.add_theme_color_override("font_color", Color("#FFF4DC"))
			btn.add_theme_color_override("font_hover_color", Color("#FFE082"))
			btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 12.0, 2.0, 12.0, 2.0))
			btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 12.0, 2.0, 12.0, 2.0))
			btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 12.0, 2.0, 12.0, 2.0))
			btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_hover", 12.0, 2.0, 12.0, 2.0))
			btn.pressed.connect(_on_buy_item.bind(iid, iname))
			btn.set_meta("item_id", iid)
			btn.set_meta("item_name", iname)
			btn.set_meta("cost", cost)
			vb.add_child(btn)
			_row_btns.append(btn)

		_status_lbl = Label.new()
		_status_lbl.text = "Select an evolution stone to synthesize, or press [ESC] to exit."
		_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_status_lbl.add_theme_font_override("font", fnt)
		_status_lbl.add_theme_font_size_override("font_size", 6)
		_status_lbl.add_theme_color_override("font_color", Color("#CBE8F6"))
		vb.add_child(_status_lbl)

		var close_btn := Button.new()
		close_btn.name = "BiomassCloseBtn"
		close_btn.text = "CLOSE [ESC]"
		close_btn.custom_minimum_size = Vector2(0.0, 16.0)
		close_btn.add_theme_font_override("font", fnt)
		close_btn.add_theme_font_size_override("font_size", 7)
		close_btn.add_theme_color_override("font_color", Color("#FFE4B8"))
		close_btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 6.0, 2.0, 6.0, 2.0))
		close_btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 6.0, 2.0, 6.0, 2.0))
		close_btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 6.0, 2.0, 6.0, 2.0))
		close_btn.pressed.connect(close_modal)
		vb.add_child(close_btn)

		_refresh_rows()
		if not _row_btns.is_empty():
			_row_btns[0].grab_focus()

	func _refresh_rows() -> void:
		var have: int = OperationSynapseManager._bag_qty("rift_biomass")
		if is_instance_valid(_bm_lbl):
			_bm_lbl.text = "BIOMASS: %d" % have
		for btn in _row_btns:
			var iid := str(btn.get_meta("item_id", ""))
			var iname := str(btn.get_meta("item_name", iid))
			var cost := int(btn.get_meta("cost", 4))
			var owned: int = OperationSynapseManager._bag_qty(iid)
			btn.text = "%-16s  [%d BIOMASS]  (Bag: %d)" % [iname, cost, owned]

	func _on_buy_item(item_id: String, item_name: String) -> void:
		var res := OperationSynapseManager.exchange_rift_biomass(item_id)
		if bool(res.get("ok", false)):
			if AudioManager != null:
				AudioManager.play_sfx("ui_confirm", 0.02, -3.0, "SFX_UI")
			if is_instance_valid(_status_lbl):
				_status_lbl.text = "Synthesized 1x %s! Use it from Bag -> Relics on an eligible Swarm bio-form." % item_name
		else:
			if AudioManager != null:
				AudioManager.play_sfx("ui_cancel", 0.0, -4.0, "SFX_UI")
			if is_instance_valid(_status_lbl):
				_status_lbl.text = "Need %d Rift Biomass (have %d). Battle Synapse Anomalies or Rift Crushers!" % [int(res.get("cost", 4)), int(res.get("have", 0))]
		_refresh_rows()

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE):
			get_viewport().set_input_as_handled()
			close_modal()

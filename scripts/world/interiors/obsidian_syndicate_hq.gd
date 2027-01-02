class_name ObsidianSyndicateHQ
extends HubInteriorBase

## Preservation Society Headquarters — Galvona City Mega-Tower Interior
## (res://scenes/interiors/ObsidianSyndicateHQ.tscn).
## Full HD-2D corporate villain headquarters inspired by Silph Co. / Veilstone Galactic HQ:
##  - Grand Reception Lobby (Corporate Receptionist + Security PC Terminal)
##  - West Tactical War Room (Kindle Isles Holo-Map Table + Intel Console + Battleable Security Grunt)
##  - East Paleo-Tech R&D Wing (Amber Containment Tubes + Society Med-Pod + Vault Chest + Battleable Lab Grunt)
##  - North Executive Command Dais (Dynamic Excavator Dot / Engineer Watts / Chief Engineer Briggs Boss Challenge)

signal hq_battle_started(trainer_id: String, battle_context: Dictionary)
signal hq_vault_claimed(reward_summary: String)

var receptionist_npc: StaticBody2D = null
var west_grunt_npc: StaticBody2D = null
var east_grunt_npc: StaticBody2D = null
var executive_npc: StaticBody2D = null
var holo_map_prop: StaticBody2D = null
var med_pod_prop: StaticBody2D = null
var vault_chest_prop: StaticBody2D = null


func _ready() -> void:
	interior_id = "obsidian_syndicate_hq"
	zone_id = "obsidian_syndicate_hq"
	display_name = "PRESERVATION SOCIETY HQ"
	habitat_subtitle = "GALVONA TOWER • EXECUTIVE COMMAND LOBBY"
	habitat_id = "obsidian_badlands"
	room_size = Vector2(448, 288)
	wall_thickness = 42.0
	floor_primary = Color("#24242D")
	floor_secondary = Color("#2D2E3A")
	wall_color = Color("#1B1C24")
	trim_bronze = Color("#C49042")
	accent_gold = Color("#FFBE3B")
	allow_follower = true
	super._ready()
	_sync_hq_quest_progress()


func _sync_hq_quest_progress() -> void:
	if QuestManager == null:
		return
	var exec_done := GameState != null and bool(GameState.get_flag("syndicate_hq_exec_cleared", false))
	if exec_done:
		if not QuestManager.is_quest_completed("msq_syndicate_hq_tower"):
			if not QuestManager.is_quest_active("msq_syndicate_hq_tower"):
				QuestManager.start_quest("msq_syndicate_hq_tower", false)
			QuestManager.complete_quest("msq_syndicate_hq_tower", DisplayServer.get_name() != "headless")
	elif not QuestManager.is_quest_completed("msq_syndicate_hq_tower") and not QuestManager.is_quest_active("msq_syndicate_hq_tower"):
		QuestManager.start_quest("msq_syndicate_hq_tower", false)


func _get_active_act() -> int:
	if GameState == null:
		return 1
	var step := SyndicateStoryDirector.get_step() if SyndicateStoryDirector != null else 0
	if step >= 4 or GameState.cleared_apex_trials.size() >= 5:
		return 3
	if step >= 2 or GameState.cleared_apex_trials.size() >= 2:
		return 2
	return 1


func _resolve_executive_spec() -> Dictionary:
	var act := _get_active_act()
	if GameState != null and (GameState.is_prime_sovereign or GameState.get_flag("act3_caldera_cleared", false)):
		return {
			"role": "director_kael",
			"name": "CHIEF ENGINEER BRIGGS",
			"trainer_id": "director_kael_climax",
			"defeat": "There. You looked back for your partner. That's what I missed on the monitor.",
			"intro": "I signed the order to keep the pumps running. You know what stopped me? A footprint on the monitor. A hatchling, walking back for its brother. I want to see what made you turn back.",
			"post": "I sent the pump logs to the families in Kilnwick. All of them. Tomorrow I have to walk into that room and tell them what my signature meant.",
		}
	if act == 3:
		return {
			"role": "director_kael",
			"name": "CHIEF ENGINEER BRIGGS",
			"trainer_id": "director_kael_climax",
			"defeat": "My instruments picked up your partner turning before you called. How did it know?",
			"intro": "You walked straight into Preservation Society Headquarters, challenger? Bold—as Regional Director of Galvona Spire under Dr. Florence March, I'll test your bond against my full Executive Command squad!",
			"post": "The tower still hums with amber resonance... whether through March's Project K-Pg or your path, the Kindle Isles will endure.",
		}
	if act == 2:
		return {
			"role": "admin_voss",
			"name": "ENGINEER WATTS",
			"defeat": "The grid's still live. I owe the maintenance crew an apology.",
			"trainer_id": "admin_voss_act2",
			"intro": "Hmph. A trainer wandering onto our Executive Command Dais? Let my high-voltage Storm-Grid squad escort you back to the street!",
			"post": "Tch... don't get cocky. Chief Engineer Briggs's operations across the caldera are already underway.",
		}
	return {
		"role": "admin_petra",
		"name": "EXCAVATOR DOT",
		"defeat": "You got past both guards and me. Hang on. I want to see the look on Watts's face.",
		"trainer_id": "admin_petra_act1",
		"intro": "Well, well—look who marched right through the front doors of Preservation Society HQ! Think you can take down my Excavation Division right here in Galvona Tower?",
		"post": "Not bad for a rookie... remember this skyline. The Preservation Society isn't backing down.",
	}


func _populate_interior() -> void:
	# 1. North Executive Command Dais — Dynamic Excavator Dot / Engineer Watts / Chief Engineer Briggs!
	var exec_spec := _resolve_executive_spec()
	add_hub_prop("ExecutiveCommandDesk", Vector2(0, -58), Vector2(88, 20), "desk_tournament", "EXECUTIVE DESK", _on_interact_executive)
	executive_npc = add_hub_npc("SyndicateExecutiveNPC", Vector2(0, -82), str(exec_spec["role"]), Vector2.DOWN, str(exec_spec["name"]), _on_interact_executive)
	executive_npc.set_meta("hd2d_y_offset", 0.34)

	# 2. West Tactical War Room — Kindle Isles Holo-Map Table, Intel Terminal & Battleable Security Grunt
	holo_map_prop = add_hub_prop("SyndicateHoloMapTable", Vector2(-132, 6), Vector2(66, 36), "grand_pedestal", "TACTICAL HOLO-MAP", _on_interact_holo_map)
	add_hub_prop("SyndicateIntelTerminal", Vector2(-188, -62), Vector2(28, 18), "pc_terminal", "INTEL LOG", _on_interact_intel_terminal)
	west_grunt_npc = add_hub_npc("SyndicateHQGuardWest", Vector2(-132, 54), "syndicate_grunt", Vector2.RIGHT, "SECURITY GRUNT", _on_interact_west_grunt)

	# 3. East Paleo-Tech R&D Wing — Containment Tubes, Med-Pod Healer, Vault Chest & Battleable Lab Grunt
	add_hub_prop("SyndicateContainmentBank", Vector2(138, -64), Vector2(68, 20), "amber_basin", "AMBER CONTAINMENT", _on_interact_containment)
	med_pod_prop = add_hub_prop("SyndicateMedPod", Vector2(174, 10), Vector2(36, 24), "amber_basin", "MED-POD", _on_interact_med_pod)
	vault_chest_prop = add_hub_prop("SyndicateVaultChest", Vector2(188, -62), Vector2(24, 18), "plaque_lit", "VAULT CACHE", _on_interact_vault_chest)
	east_grunt_npc = add_hub_npc("SyndicateHQLabGruntEast", Vector2(126, 54), "syndicate_grunt", Vector2.LEFT, "LAB GRUNT", _on_interact_east_grunt)

	# 4. South Corporate Reception Lobby — Receptionist Desk & East-Wall Security PC Terminal
	add_hub_prop("SyndicateReceptionDesk", Vector2(-68, 86), Vector2(54, 16), "desk", "RECEPTION", _on_interact_receptionist)
	receptionist_npc = add_hub_npc("SyndicateReceptionist", Vector2(-68, 66), "guild_clerk", Vector2.DOWN, "RECEPTION", _on_interact_receptionist)
	receptionist_npc.set_meta("hd2d_y_offset", 0.30)
	add_hub_prop("SyndicateLobbyPC", Vector2(196, 72), Vector2(24, 28), "pc_terminal", "AMBERBOX PC", _on_interact_lobby_pc)

	# 5. Ceremonial Bronze Braziers framing the Executive Command Dais
	add_hub_prop("SyndicateBrazierNW", Vector2(-84, -64), Vector2(16, 14), "brazier", "")
	add_hub_prop("SyndicateBrazierNE", Vector2(84, -64), Vector2(16, 14), "brazier", "")


func _on_interact_receptionist(_actor: OverworldPlayer = null) -> void:
	show_dialogue("SOCIETY RECEPTIONIST", PackedStringArray([
		"Welcome to Preservation Society Corporate Headquarters — tallest skyscraper in Galvona City!",
		"West Wing houses our Kindle Isles Tactical Holo-Map. East Wing holds our Paleo-Tech R&D Containment Bay and Recovery Med-Pod.",
		"Fair warning: our Security Grunts and Executive Officers on the north dais do NOT appreciate unscheduled visitors!",
	]))


func _on_interact_holo_map(_actor: OverworldPlayer = null) -> void:
	var step := SyndicateStoryDirector.get_step() if SyndicateStoryDirector != null else 0
	var status_line := "ACTIVE DIRECTIVE: Siphon Triassic Resonance beneath Galvona Sanctum and route conduits to Kilnwick Foundry."
	if step >= 5 or GameState.is_prime_sovereign or GameState.get_flag("act3_caldera_cleared", false):
		status_line = "ARCHIVE ALERT: Caldera Grand Synchronizer shattered! Residual sky-breach anomalies detected across Kindle Isles."
	elif step >= 2:
		status_line = "ACTIVE DIRECTIVE: Synchronize Kilnwick Geothermal Tap & Geyserwind Turbines to power Project K-Pg at Great Caldera."
	if QuestManager != null and not QuestManager.is_quest_completed("msq_syndicate_hq_tower"):
		if not QuestManager.is_quest_active("msq_syndicate_hq_tower"):
			QuestManager.start_quest("msq_syndicate_hq_tower", false)
		QuestManager.set_quest_progress("msq_syndicate_hq_tower", 1, 1, DisplayServer.get_name() != "headless")
	show_dialogue("KINDLE ISLES TACTICAL HOLO-MAP", PackedStringArray([
		"A rotating amber-and-crimson hologram projects the entire Kindle Isles Volcanic Ring with pulsing fault-line markers.",
		status_line,
	]))


func _on_interact_intel_terminal(_actor: OverworldPlayer = null) -> void:
	show_dialogue("ENCRYPTED SOCIETY TERMINAL", PackedStringArray([
		"[PROJECT K-PG DOSSIER // PRESERVATION SOCIETY R&D]",
		"Regional Chief Engineer Briggs's Grand Synchronizer routes Galvona storm-glass current straight to Dr. Florence March's Spire—while Preservation Society field units handle street-level requisitions.",
		"Note from Excavator Dot: 'Keep the East Wing Med-Pod online so field squads can recover between caldera raids.'",
	]))


func _on_interact_containment(_actor: OverworldPlayer = null) -> void:
	show_dialogue("AMBER CONTAINMENT BANK", PackedStringArray([
		"Three heavy brass-and-glass cylinders hum softly with suspended prehistoric resin samples and storm-glass crystals.",
		"Brass gauge readings confirm safe containment—no live creatures are trapped inside.",
	]))


func _on_interact_med_pod(_actor: OverworldPlayer = null) -> void:
	if GameState != null:
		GameState.heal_full_party(false)
	if AudioManager != null:
		AudioManager.play_jingle("heal_party")
	show_dialogue("SOCIETY RECOVERY MED-POD", PackedStringArray([
		"Warm emerald-amber energy sweeps across your Pokeballs—your entire party has been fully restored to peak condition!",
	]))


func _on_interact_lobby_pc(_actor: OverworldPlayer = null) -> void:
	show_dialogue("PRESERVATION SOCIETY DIRECTORY", PackedStringArray([
		"GALVONA TOWER FLOOR DIRECTORY:",
		"1F — Grand Reception Lobby, Tactical War Room, Paleo-Tech R&D Wing & Executive Command Dais.",
		"2F–8F — Restricted Society Logistics, Storm-Grid Relays & Rooftop Rift-Beacon Spire.",
	]))


func _on_interact_vault_chest(_actor: OverworldPlayer = null) -> void:
	if GameState != null and bool(GameState.get_flag("syndicate_hq_vault_claimed", false)):
		show_dialogue("SOCIETY VAULT CACHE", PackedStringArray([
			"The reinforced obsidian supply locker is empty—you already claimed its rare reserves!",
		]))
		return
	if GameState != null:
		GameState.add_item("amber_bottle_cap", 1)
		GameState.add_item("ultra_ball", 3)
		GameState.set_flag("syndicate_hq_vault_claimed", true, false)
	if AudioManager != null:
		AudioManager.play_sfx("item_pickup", 0.0, -2.0)
	hq_vault_claimed.emit("1x Amber Bottle Cap + 3x Ultra Balls")
	show_dialogue("SOCIETY VAULT CACHE", PackedStringArray([
		"You cracked open the Society R&D supply locker!",
		"Obtained 1x AMBER BOTTLE CAP and 3x ULTRA BALLS!",
	]))


func _launch_hq_battle(bctx: Dictionary, do_scene_change: bool = true) -> Dictionary:
	if bctx.is_empty():
		return { "ok": false, "reason": "empty_battle_context" }
	# This sealed executive floor sits above the outdoor storm grid.
	bctx.weather = GameState.Weather.NONE
	bctx.overworld_weather = "clear"
	bctx.field_effect_id = FieldEffectManager.FIELD_GLITCH_LAB
	var tid := str(bctx.get("trainer_id", "syndicate_hq_trainer"))
	hq_battle_started.emit(tid, bctx.duplicate(true))
	if GameState != null:
		GameState.set_meta("pending_syndicate_battle", bctx.duplicate(true))
		if do_scene_change and is_inside_tree():
			GameState.launch_battle(bctx, player, "res://scenes/arena_battle.tscn")
	return { "ok": true, "battle_context": bctx }


func build_hq_grunt_battle_context(wing: String) -> Dictionary:
	var is_west := wing.strip_edges().to_lower() == "west"
	var act := _get_active_act()
	var base_lv := 18 if act == 1 else (36 if act == 2 else 56)
	if not is_west:
		base_lv += 2
	var tid := "syndicate_hq_grunt_west" if is_west else "syndicate_hq_grunt_east"
	var roster: Array[Dictionary] = SyndicateStoryDirector.build_grunt_party(act, base_lv, 3, tid) if SyndicateStoryDirector != null else []
	var cast_info: Dictionary = SyndicateStoryDirector.get_cast_asset_info("syndicate_grunt") if SyndicateStoryDirector != null else {}
	var bctx := {
		"ok": true,
		"mode": "trainer",
		"is_trainer_battle": true,
		"is_syndicate_encounter": true,
		"is_syndicate_grunt": true,
		"faction": "Preservation Society",
		"trainer_id": tid,
		"boss_id": "syndicate_grunt",
		"trainer_character_id": "syndicate_grunt",
		"trainer_name": "Society Security Grunt" if is_west else "Society R&D Grunt",
		"trainer_rank_title": "GALVONA HQ SECURITY" if is_west else "GALVONA HQ R&D UNIT",
		"trainer_portrait_path": str(cast_info.get("portrait", "")),
		"trainer_sprite_path": str(cast_info.get("trainer_sprite", "")),
		"arena_theme": "storm_glass_deck",
		"arena_hazard_preset": "storm_conduits",
		"battle_bgm": "battle_syndicate_grunt",
		"prize_currency": base_lv * 65,
		"prize_money": base_lv * 65,
		"party_roster": roster,
		"return_scene_path": "res://scenes/interiors/ObsidianSyndicateHQ.tscn",
		"return_spawn_id": "entry_door",
		"act": act,
	}
	if is_west:
		bctx["flag_on_victory"] = "syndicate_hq_grunt_west_defeated"
	else:
		bctx["flag_on_victory"] = "syndicate_hq_grunt_east_defeated"
	return bctx


func build_hq_executive_battle_context() -> Dictionary:
	var spec := _resolve_executive_spec()
	var tid := str(spec["trainer_id"])
	var bctx: Dictionary = SyndicateStoryDirector.build_syndicate_battle_context(tid) if SyndicateStoryDirector != null else {}
	if bctx.is_empty():
		var act := _get_active_act()
		var roster: Array[Dictionary] = SyndicateStoryDirector.build_grunt_party(act, 24 + act * 14, 4, "hq_exec") if SyndicateStoryDirector != null else []
		bctx = {
			"ok": true,
			"mode": "trainer",
			"is_trainer_battle": true,
			"is_syndicate_encounter": true,
			"faction": "Preservation Society",
			"trainer_id": "syndicate_hq_executive",
			"trainer_name": str(spec["name"]),
			"party_roster": roster,
			"battle_bgm": "battle_syndicate",
			"arena_theme": "storm_glass_deck",
		}
	# Share the officer's real team, but this is a separate visit. The story
	# director keys events and unlocks off the trainer ID of each landmark.
	bctx["trainer_id"] = "syndicate_hq_executive"
	bctx["trainer_name"] = spec.name
	bctx["trainer_intro_shown"] = true
	bctx["in_battle_defeat_line"] = spec.defeat
	bctx["post_battle_lines"] = [spec.post]
	bctx["post_battle_awakening"] = []
	bctx.erase("syndicate_step_from")
	bctx.erase("syndicate_step_to")
	bctx["flag_on_victory"] = "syndicate_hq_exec_cleared"
	bctx["return_scene_path"] = "res://scenes/interiors/ObsidianSyndicateHQ.tscn"
	bctx["return_spawn_id"] = "entry_door"
	return bctx


func _on_interact_west_grunt(_actor: OverworldPlayer = null) -> void:
	if GameState != null and bool(GameState.get_flag("syndicate_hq_grunt_west_defeated", false)):
		show_dialogue("SOCIETY SECURITY GRUNT", PackedStringArray([
			"Ugh... my War Room security squad is still recovering! Go look at the Holo-Map if you want—I'm not fighting you again!",
		]))
		return
	show_dialogue("SOCIETY SECURITY GRUNT", PackedStringArray([
		"Hey! The Tactical War Room is off-limits to street trainers! My Society security squad will show you the door!",
	]), func() -> void:
		_launch_hq_battle(build_hq_grunt_battle_context("west"), true)
	)


func _on_interact_east_grunt(_actor: OverworldPlayer = null) -> void:
	if GameState != null and bool(GameState.get_flag("syndicate_hq_grunt_east_defeated", false)):
		show_dialogue("SOCIETY R&D GRUNT", PackedStringArray([
			"Fine, fine—use the Med-Pod all you want! Just don't unplug our amber containment cylinders!",
		]))
		return
	show_dialogue("SOCIETY R&D GRUNT", PackedStringArray([
		"Intruder in the Paleo-Tech R&D Wing! Let's test our Society containment squad against your team!",
	]), func() -> void:
		_launch_hq_battle(build_hq_grunt_battle_context("east"), true)
	)


func _on_interact_executive(_actor: OverworldPlayer = null) -> void:
	var spec := _resolve_executive_spec()
	var ename := str(spec["name"])
	if GameState != null and bool(GameState.get_flag("syndicate_hq_exec_cleared", false)):
		_sync_hq_quest_progress()
		show_dialogue(ename, PackedStringArray([str(spec["post"])]))
		return
	# The two wings can be cleared in either order. Point out only what is missing.
	var quest := QuestManager.get_quest_state("msq_syndicate_hq_tower")
	var lock := ""
	if not GameState.get_flag("syndicate_hq_grunt_west_defeated", false):
		lock = "The west guard has the first key. He’s beside the glowing map."
	elif int(quest.get("progress", 0)) < 1:
		lock = "Check the holo-map on the west side. The red line on it runs right under your feet."
	elif not GameState.get_flag("syndicate_hq_grunt_east_defeated", false):
		lock = "The second key is with the lab guard by the east containment tanks."
	if not lock.is_empty():
		show_dialogue("COMMAND DESK", PackedStringArray([lock]))
		return
	show_dialogue(ename, PackedStringArray([str(spec["intro"])]), func() -> void:
		_launch_hq_battle(build_hq_executive_battle_context(), true)
	)

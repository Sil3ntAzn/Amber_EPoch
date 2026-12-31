class_name StoryNPC
extends StaticBody2D

## Story-driven interactable NPC wiring Core Cast sequences:
##  - prof_valencia: Lab intro + starter choice (kindlony / finnyx / cycylo)
##  - rival_vex: Recurring scaled rival battles driven by story_act & starter counter
##  - warden_taro: First Warden Trial & Eight Warden Trials emblem briefing

signal dialogue_emitted(speaker_name: String, lines: Array[String])
signal starter_selection_requested(npc: StoryNPC)
signal story_battle_triggered(battle_context: Dictionary)

@export_enum("prof_valencia", "rival_vex", "warden_taro", "npc") var cast_role: String = "npc"
@export var display_name: String = "Professor von Valencius"
@export var rival_encounter_stage: int = 1
@export var trial_id: String = "trial_01_taro"
@export var battle_scene_path: String = "res://scenes/arena_battle.tscn"
@export var auto_launch_battle: bool = true
@export var default_lines: Array[String] = ["Welcome to the Amber Epoch!"]


func _ready() -> void:
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("story_npcs"):
		add_to_group("story_npcs")


func interact(player: OverworldPlayer = null) -> void:
	match cast_role:
		"prof_valencia":
			_handle_prof_valencia(player)
		"rival_vex":
			_handle_rival_vex(player)
		"warden_taro":
			_handle_warden_taro(player)
		_:
			dialogue_emitted.emit(display_name, default_lines)


func _handle_prof_valencia(_player: OverworldPlayer) -> void:
	if not bool(GameState.get_flag("prof_valencia_intro_done", false)):
		dialogue_emitted.emit(display_name, [
			"Welcome to my Paleo Lab, Scout! Choose your partner dinosaur: Kindlony, Finnyx, or Cycylo.",
		])
		starter_selection_requested.emit(self)
	else:
		var dex := GameState.get_paleodex_counts()
		dialogue_emitted.emit(display_name, [
			"Your Paleodex shows %d caught and %d seen! Current Apex Level Cap: Lv.%d." % [
				int(dex["caught"]), int(dex["seen"]), GameState.get_current_level_cap()
			],
		])


func confirm_starter_choice(species_id: String) -> Dictionary:
	var mon := GameState.select_starter(species_id, true)
	dialogue_emitted.emit(display_name, [
		"Splendid! %s is ready to explore Fernhollow Camp with you!" % str(mon.get("display_name", species_id.capitalize())),
	])
	return mon


func _handle_rival_vex(player: OverworldPlayer) -> void:
	var trainer_key := "rival_vex_stage_%d" % clampi(rival_encounter_stage, 1, 3)
	var rival_lbl := "Rival %s" % (GameState.get_rival_name() if GameState != null else "Rory")
	if GameState.is_trainer_defeated(trainer_key):
		dialogue_emitted.emit(rival_lbl, [
			"Don't get comfortable—I'm already prepping for the next Warden Trial while you're still catching your breath!",
		])
		return

	dialogue_emitted.emit(rival_lbl, [
		"Took you long enough! Let's see if your partner evolved past museum-tier since von Valencius's lab!",
	])
	var context: Dictionary = {
		"mode": "trainer",
		"trainer_id": trainer_key,
		"trainer_name": rival_lbl,
		"party_roster": GameState.get_rival_vex_roster(rival_encounter_stage),
		"prize_money": 350 * clampi(rival_encounter_stage, 1, 3),
		"is_apex_trial": false,
		"trial_id": "",
		"habitat_id": GameState.current_habitat_id,
		"weather": GameState.current_overworld_weather,
	}
	story_battle_triggered.emit(context)
	if auto_launch_battle and not battle_scene_path.is_empty():
		GameState.launch_battle(context, player, battle_scene_path)


func _handle_warden_taro(player: OverworldPlayer) -> void:
	var clean_trial := GameState._resolve_canonical_trial_id(trial_id)
	if GameState.is_apex_trial_cleared(clean_trial):
		dialogue_emitted.emit("Warden Monty", [
			"You've conquered the Ochre Town Trial! %d/8 Apex Emblems earned (Level Cap: Lv.%d)." % [
				GameState.get_cleared_trials_count(), GameState.get_current_level_cap()
			],
		])
		return

	dialogue_emitted.emit("Warden Monty", [
		"I am Warden Monty of Ochre Town! Defeat my quarry guardians to claim the Basalt Emblem and raise your Level Cap!",
	])
	var diff_off: int = DifficultyManager.get_warden_level_offset()
	var lv_sup := clampi(12 + diff_off, 5, GameState.MAX_LEVEL)
	var lv_mid := clampi(13 + diff_off, 5, GameState.MAX_LEVEL)
	var lv_ace := clampi(14 + diff_off, 5, GameState.MAX_LEVEL)
	var support := GameState.create_creature("sapshell", lv_sup, "impish")
	support["moves"] = GameState.get_default_moves_for_level("sapshell", lv_sup)
	var middle := GameState.create_creature("trilobug", lv_mid, "adamant")
	middle["moves"] = GameState.get_default_moves_for_level("trilobug", lv_mid)
	var ace := GameState.create_creature("tricerock", lv_ace, "adamant")
	ace["moves"] = GameState.get_default_moves_for_level("tricerock", lv_ace)
	ace["held_item"] = "sitrus_berry"

	var context: Dictionary = {
		"mode": "trainer",
		"trainer_id": "warden_taro_" + clean_trial,
		"trainer_name": "Warden Monty",
		"party_roster": [support, middle, ace],
		"prize_money": 1200,
		"is_apex_trial": true,
		"trial_id": clean_trial,
		"habitat_id": GameState.current_habitat_id,
		"weather": GameState.current_overworld_weather,
	}
	story_battle_triggered.emit(context)
	if auto_launch_battle and not battle_scene_path.is_empty():
		GameState.launch_battle(context, player, battle_scene_path)

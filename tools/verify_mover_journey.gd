extends Node

const Kit := preload("res://ui/field_kit.gd")
var errors := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")


func check(ok: bool, label: String) -> bool:
	print("[PASS] " if ok else "[FAIL] ", label)
	if not ok: errors += 1
	return ok


func _run() -> void:
	var tree := get_tree()
	# Keep this harness outside the scene that changes under the party.
	tree.current_scene = null
	GameState.reset_for_new_game(false)
	GameState.select_starter("finnyx",false)
	ZoneManager.auto_launch_roamer_battles = false
	for i in 4:
		GameState.complete_apex_trial(GameState.APEX_TRIALS[i].trial_id,false)
	GameState.party = [GameState.create_creature("pteravolt",28),GameState.create_creature("finnyx",23)]
	GameState.party[0].moves = ["fly","tackle"]
	for town in ["tideglass_cove","bogstilt","ochrebasin"]:
		OverworldManager.discover_node(town,false)
	OverworldManager.fast_travel_to_node("tideglass_cove", self)
	await GameState.warp_transition_finished
	for pair in [["coach","bogstilt"],["fly","ochrebasin"],["cup",""]]:
		await tree.create_timer(0.5).timeout
		var zone := tree.current_scene as OverworldZone2D
		if not check(is_instance_valid(zone), "On the map"): break
		var key := InputEventKey.new()
		key.keycode = KEY_H
		key.pressed = true
		tree.root.push_input(key,true)
		key = key.duplicate()
		key.pressed = false
		tree.root.push_input(key,true)
		await tree.process_frame
		var kit_layer := zone.get_node_or_null("FieldKit")
		if not check(kit_layer != null, "H opens Kit in " + zone.zone_id):
			print("Blocked ",zone.is_blocking_pause_menu()," dialogue ",MesozoicUIStyle.is_any_dialogue_open()," modal ",MesozoicUIStyle.get_active_modal_count())
			break
		var kit := kit_layer.get_child(0) as Kit
		kit.show_page(pair[0])
		if pair[0] == "cup":
			if not check(not kit.rows.is_empty(),"Miller Bea challenge offered"): break
			kit.choose()
			for frame in 400:
				await tree.process_frame
				if tree.current_scene != null and tree.current_scene.scene_file_path.ends_with("arena_battle.tscn"): break
			check(tree.current_scene != null and tree.current_scene.scene_file_path.ends_with("arena_battle.tscn"), "Cup arena loaded")
			await tree.create_timer(1.0).timeout
			break
		kit.index = kit.rows.find_custom(func(row): return row[0] == pair[1])
		if not check(kit.index >= 0, "Select " + str(pair[1])): break
		await kit.choose()
		await GameState.warp_transition_finished
		check(tree.current_scene.zone_id == pair[1] and GameState.party.size() == 2 and GameState.party[1].species_id == "finnyx", "Arrive with party in " + str(pair[1]))
	print("RIDES SUMMARY ", errors, " failures")
	tree.quit(1 if errors else 0)

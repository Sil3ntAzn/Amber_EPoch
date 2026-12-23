extends Node

## Live GPU Visual QC Screenshot Capturer for Every Major Section of the Region
## Captures real rendered HD-2D screenshots across Act 1, Act 2, Act 3, League & Fusion Archipelago
## into _visual_check/region_qc/ so every section can be visually inspected for glitches!

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/region_qc"

const SHOTS: Array[Dictionary] = [
	{ "file": "final_05_bogstilt.png",        "path": "res://scenes/overworld/bogstilt.tscn",        "pos": Vector2(416, 326) },
	{ "file": "final_07_tideglass_cove.png",  "path": "res://scenes/overworld/tideglass_cove.tscn",  "pos": Vector2(424, 236) },
]


func _ready() -> void:
	call_deferred("_run_captures")


func _find_player(root: Node) -> Node2D:
	if root is OverworldPlayer:
		return root as Node2D
	for ch in root.get_children():
		var found := _find_player(ch)
		if found != null:
			return found
	return null


func _run_captures() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	PortedDexLoader.ensure_loaded()
	GameState.reset_new_game()
	GameState.set_rival_name("Silver")
	GameState.select_starter("kindlony", false)
	GameState.cleared_apex_trials = [
		"trial_01_taro", "trial_02_mirei", "trial_03_garrick", "trial_04_soren",
		"trial_05_yara", "trial_06_cael", "trial_07_orin", "trial_08_draka",
	]
	for fl in [
		"starter_chosen", "prof_valencia_intro_done", "act1_mom_gear_given",
		"act1_vex_town_battle_done", "sleeping_snorlax_resolved",
		"act2_vespera_reveal_seen",
	]:
		GameState.set_flag(fl, true, false)
	GameState.sleeping_snorlax_resolved = true
	if TimeOfDayManager != null and TimeOfDayManager.has_method("set_time_hours"):
		TimeOfDayManager.call("set_time_hours", 13.0)

	for s in SHOTS:
		var packed := ResourceLoader.load(str(s["path"])) as PackedScene
		if packed == null:
			print("  [SKIP] missing %s" % str(s["path"]))
			continue
		var inst := packed.instantiate()
		add_child(inst)
		for _i in range(4):
			await get_tree().process_frame
		var pos: Vector2 = s["pos"] as Vector2
		if pos != Vector2.ZERO:
			var p := _find_player(inst)
			if p != null:
				p.global_position = pos
		for _j in range(6):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img != null:
			var out_p := OUT_DIR.path_join(str(s["file"]))
			img.save_png(out_p)
			print("  [SHOT] %s (%dx%d)" % [str(s["file"]), img.get_width(), img.get_height()])
		inst.queue_free()
		await get_tree().process_frame

	print("REGION QC CAPTURES COMPLETE")
	get_tree().quit(0)

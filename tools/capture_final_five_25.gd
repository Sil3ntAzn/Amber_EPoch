extends Node

## Visual Verification Capture Tool for the Final Five High-Impact Features:
##  - 25a_fusion_preview_and_reverser.png (Side-by-Side A/B vs B/A Fusion Preview UI)
##  - 25b_field_effect_burning_arena.png  (Live BattleArena with active Burning Field badge, rules & flame shift)

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check"


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute(OUT_DIR)

	# ------------------------------------------------------------------
	# 1. Capture 25a_fusion_preview_and_reverser.png
	# ------------------------------------------------------------------
	var mon_a := GameState.create_creature("pyrodon", 42)
	mon_a["ability"] = "blaze"
	mon_a["anomaly_variant"] = "eclipse"
	var mon_b := GameState.create_creature("tidalyx", 42)
	mon_b["ability"] = "torrent"
	GameState.party = [mon_a, mon_b]
	GameState.bag[FusionSystem.ITEM_RESONANCE_SPLICER] = 3
	GameState.bag[FusionSystem.ITEM_DNA_REVERSER] = 2

	var prev_ui := (load("res://ui/fusion_preview_ui.tscn") as PackedScene).instantiate() as FusionPreviewUI
	add_child(prev_ui)
	prev_ui.setup_pair(0, 1)
	await get_tree().process_frame
	await get_tree().process_frame
	var img_a := get_viewport().get_texture().get_image()
	img_a.save_png("%s/25a_fusion_preview_and_reverser.png" % OUT_DIR)
	print("[CAPTURE] Saved 25a_fusion_preview_and_reverser.png (%dx%d)" % [img_a.get_width(), img_a.get_height()])
	prev_ui.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# ------------------------------------------------------------------
	# 2. Capture 25b_field_effect_burning_arena.png
	# ------------------------------------------------------------------
	GameState.clear_weather()
	GameState.active_battle_overworld_weather = "clear"
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)
	var p1 := GameState.create_creature("pyrodon", 32)
	var e1 := GameState.create_creature("verdalo", 31)
	GameState.party = [p1]
	GameState.pending_battle_context = {
		"mode": "wild",
		"habitat_id": "cycad_trail",
		"zone_id": "route_1",
		"field_effect_id": FieldEffectManager.FIELD_GRASSY,
		"encounter": e1,
		"enemy_species_id": "verdalo",
		"enemy_level": 31,
	}

	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	add_child(arena)
	for _i in range(6):
		await get_tree().process_frame
	# Clear transient encounter toast so the Burning Field transformation banner reads cleanly
	if is_instance_valid(arena._toast_panel):
		arena._toast_panel.visible = false

	# Ignite Cycad Forest -> Burning Field via Flamethrower + open Active Field Rules Card!
	arena.apply_field_move_interaction("flamethrower", "fire")
	arena.sync_interactive_field_visuals(
		FieldEffectManager.FIELD_BURNING,
		"🔥 FIELD IGNITED! CYCAD FOREST → BURNING FIELD!",
		true
	)
	for _j in range(18):
		await get_tree().process_frame

	var img_b := get_viewport().get_texture().get_image()
	img_b.save_png("%s/25b_field_effect_burning_arena.png" % OUT_DIR)
	print("[CAPTURE] Saved 25b_field_effect_burning_arena.png (%dx%d)" % [img_b.get_width(), img_b.get_height()])
	arena.queue_free()
	await get_tree().process_frame
	get_tree().quit(0)

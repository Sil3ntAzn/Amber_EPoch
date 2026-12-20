extends Node

## Verification & Peak-of-Roar Capture Harness for Groudon Ancient Awakening Shrine Overhaul
## Saves visual proof to:
##   D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/72a_groudon_shrine_polish.png

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/72a_groudon_shrine_polish.png"

var _passes: int = 0
var _fails: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if cond:
		_passes += 1
		print("  [PASS] ", msg)
	else:
		_fails.append(msg)
		push_error("  [FAIL] " + msg)


func _wait_frames(n: int = 3) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	print("=== GROUDON SHRINE OVERHAUL VERIFICATION ===")

	# 1. BootValidator (0 errors)
	var rep := BootValidator.run_validation(true)
	var errs: Array = rep.get("errors", []) as Array
	_check(errs.is_empty(), "BootValidator passed (0 errors, %d checks)" % int(rep.get("checks_run", 0)))

	# 2. Load Worldhearth Magma Vault (Groudon)
	GameState.trainer_name = "Aurora"
	if GameState.party.is_empty():
		GameState.party.append(GameState.create_creature("kindlony", 62))
	GameState.set_legendary_state("shrine_worldhearth_groudon", "unencountered", false)
	GameState.bag["molten_core"] = 1

	var ps := ResourceLoader.load("res://overworld/sanctuaries/shrine_worldhearth_groudon.tscn") as PackedScene
	_check(ps != null, "Loaded shrine_worldhearth_groudon.tscn")
	var shrine := ps.instantiate() as LegendarySanctuaryChamber
	shrine.perform_scene_change = false
	add_child(shrine)
	await _wait_frames(6)

	var st := shrine.hd2d_shrine_stage
	_check(is_instance_valid(st), "HD2DLegendaryShrineStage mounted")
	_check(st.find_child("CircularAltarMagmaSpiralDisc", true, false) != null, "Smooth circular magma-spiral altar mounted")
	_check(st.find_child("VolcanicAltarPillarVFX", true, false) != null, "Modular AltarPillarVFX mounted")
	_check(st.find_child("OrnateFlutedBrazier_5", true, false) != null, "All 6 ornate fluted brazier columns spawned")
	_check(st.find_child("LavaCascade_5", true, false) != null, "All 6 curved volumetric lava cascades spawned")
	_check(st.find_child("BossAuraEmbersGPU", true, false) != null, "Groudon rising ember particles active")
	_check(st.find_child("HeatShimmerOverlay", true, false) != null, "Volcanic screen-space heat shimmer overlay mounted")

	# 3. Verify live Groudon cutscene trigger & battle context launch
	var trig := await shrine.trigger_sanctuary_encounter(shrine.player)
	var bctx: Dictionary = trig.get("battle_context", {}) as Dictionary
	_check(bool(trig.get("ok", false)), "Groudon cutscene triggered cleanly")
	_check(str(bctx.get("legendary_species_id", "")) == "groudon", "Battle context species == groudon")
	_check(int(bctx.get("boss_level", 0)) == 78, "Battle context level == 78")
	_check(str(bctx.get("battle_bgm", "")) == "bgm_battle_legendary_primal", "Battle BGM == bgm_battle_legendary_primal")

	# 4. Dismiss VS flash, pose Groudon at Peak of the Roar & capture 72a_groudon_shrine_polish.png!
	if is_instance_valid(shrine._vs_flash_layer):
		shrine._vs_flash_layer.queue_free()
		shrine._vs_flash_layer = null
	GameState.set_legendary_state("shrine_worldhearth_groudon", "unencountered", false)
	shrine.refresh_sanctuary_state()
	shrine.show_awakened_cry_showcase()

	# Let volumetric 3D flames, lava cascades, steam plumes, and rising embers settle & bloom!
	for _f in range(36):
		await get_tree().process_frame

	_check(not st.player_sprite_3d.visible, "Player sprite hidden cleanly below cutscene framing")
	_check(shrine._cry_dialogue_layer != null and shrine._cry_dialogue_layer.find_child("BossDialogChevron", true, false) != null, "Boss Dialogue Box & animated amber ▼ chevron mounted")

	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(OUT_PATH.get_base_dir())
	var err := img.save_png(OUT_PATH)
	_check(err == OK, "Saved peak-of-roar capture: %s (%dx%d)" % [OUT_PATH, img.get_width(), img.get_height()])

	shrine.queue_free()
	await _wait_frames(2)

	print("=== GROUDON SHRINE VERIFICATION COMPLETE: %d PASSED, %d FAILED ===" % [_passes, _fails.size()])
	get_tree().quit(0 if _fails.is_empty() else 1)

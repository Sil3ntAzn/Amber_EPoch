extends Node

## Visual Verification Capture for Section 1B: Anti-Abuse Parry (GRD) & Dodge (DDG) Balance
## Saves crisp 2310x720 side-by-side capture to:
##   D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/83f_parry_dodge_guardrails.png
##   Left:  Fatigued 2nd Dodge (muted-slate afterimages, 0/2 DDG charge pips, radial 4.1s fill) + live GRD strain bar (74/100) + 1.5s Parry CD fill
##   Right: Guard-Break & Whiff Counter-Hit (1.15x) live frame with amber/red flash on [G] GRD HUD button + 3.5s radial cooldown

const OUT_PATH: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/83f_parry_dodge_guardrails.png"


func _ready() -> void:
	call_deferred("_run")


func _wait_frames(n: int = 4) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _grab() -> Image:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	if img.get_width() != 1152 or img.get_height() != 720:
		img.resize(1152, 720, Image.INTERPOLATE_NEAREST)
	return img


func _stitch(a: Image, b: Image) -> Image:
	var dw := 6
	var out := Image.create(a.get_width() + dw + b.get_width(), maxi(a.get_height(), b.get_height()), false, Image.FORMAT_RGBA8)
	out.fill(Color("#111216"))
	out.blit_rect(a, Rect2i(0, 0, a.get_width(), a.get_height()), Vector2i(0, 0))
	for y in range(out.get_height()):
		out.set_pixel(a.get_width() + 0, y, Color("#1A120A"))
		out.set_pixel(a.get_width() + 1, y, Color("#8C6239"))
		out.set_pixel(a.get_width() + 2, y, Color("#F4A236"))
		out.set_pixel(a.get_width() + 3, y, Color("#F4A236"))
		out.set_pixel(a.get_width() + 4, y, Color("#8C6239"))
		out.set_pixel(a.get_width() + 5, y, Color("#1A120A"))
	out.blit_rect(b, Rect2i(0, 0, b.get_width(), b.get_height()), Vector2i(a.get_width() + dw, 0))
	return out


func _run() -> void:
	var p1: Dictionary = GameState.create_creature("pyrodon", 48)
	p1["display_name"] = "Pyrodon"
	var p2: Dictionary = GameState.create_creature("spinosurge", 46)
	GameState.party = [p1, p2]
	GameState.set_flag("battle_tutorial_complete", true)
	GameState.set_flag("battle_tutorial_completed", true)
	GameState.pending_battle_context = {
		"battle_type": "trial",
		"is_trial_boss": true,
		"trial_id": "trial_01_taro",
		"trainer_name": "Warden Taro",
		"enemy_species_id": "tricerock",
		"enemy_level": 46,
		"arena_theme": "ochre_basin",
		"skip_warden_intro": true,
	}

	var ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := ps.instantiate()
	add_child(arena)
	await _wait_frames(12)

	var pb: PBRankedArenaEngine = arena.get("pb_engine") as PBRankedArenaEngine
	var pf: BattleFighterNode = pb.player_fighters[0]
	var ef: BattleFighterNode = pb.enemy_fighters[0]
	pf.arena_pos_xz = Vector2(-2.2, 0.2)
	ef.arena_pos_xz = Vector2(2.2, -0.1)
	var toast_p := arena.get("_toast_panel") as Control
	if toast_p != null:
		toast_p.visible = false

	# --- LEFT PANEL: Fatigued Dodge (muted-slate afterimages, 0/2 charges, 4.1s radial) + Guard Strain (76/100) + 1.5s Parry CD ---
	pf.dodge_charges = 0
	pf.dodge_charge_timer = 4.1
	pf.dodge_cd = 4.1
	pf.dodge_fatigue_timer = 2.6
	pf.last_dodge_was_fatigued = true
	pf.guard_strain = 76.0
	pf.guard_strain_decay_delay = 3.0
	pf.guard_cd = 1.5
	arena.call("_on_pb_dodge_triggered_ex", true, Vector2(1.0, 0.2), true)
	arena.call("_spawn_floating_popup", pf.arena_pos_xz + Vector2(0.0, 0.3), "PARRY CD 1.5s · STRAIN 76%", Color("#FFE28A"), 7, 1.55, "damage")
	arena.call("_refresh_pb_control_buttons")
	var hud_cv := arena.get("_hud_plates_canvas") as Control
	if hud_cv != null:
		hud_cv.queue_redraw()
	await _wait_frames(3)
	var img_left := await _grab()

	# --- RIGHT PANEL: Guard-Break + Whiff Counter-Hit (1.15x) + Crimson-Amber [G] GRD HUD Button Flash + 3.5s CD ---
	pf.guard_cd = 3.5
	pf.guard_strain = 0.0
	pf.dodge_charges = 1
	pf.dodge_charge_timer = 2.4
	pf.dodge_fatigue_timer = 0.0
	arena.call("_on_pb_guard_break", true, pf.arena_pos_xz)
	arena.call("_on_pb_whiff_counter_hit", false, ef.arena_pos_xz, 184)
	arena.call("_refresh_pb_control_buttons")
	if hud_cv != null:
		hud_cv.queue_redraw()
	await _wait_frames(2)
	var img_right := await _grab()

	var stitched := _stitch(img_left, img_right)
	stitched.save_png(OUT_PATH)
	print("[CAPTURE 83F] Saved %s (%dx%d)" % [OUT_PATH, stitched.get_width(), stitched.get_height()])
	arena.queue_free()
	get_tree().quit(0)

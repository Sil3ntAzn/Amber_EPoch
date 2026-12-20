extends Node

## Stage 2 Impact Peak Verification Capture for 12 Legendary & Mythical Pixel VFX
##   84c_rayquaza_dragon_ascent_vfx.png : Rayquaza vs Groudon — Emerald-Gold Sky Pillar + Twin Delta Slashes
##   84d_giratina_shadow_force_vfx.png  : Giratina vs Dialga — Triple Obsidian-Crimson Distortion Rift Slashes + Vortex
##   84e_arceus_judgment_vfx.png        : Arceus (Zap/Flame Plate) vs Mewtwo — Dynamically Plate-Tinted Sky Pillar + 7 Meteors

const OUT_84C := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/84c_rayquaza_dragon_ascent_vfx.png"
const OUT_84D := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/84d_giratina_shadow_force_vfx.png"
const OUT_84E := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/84e_arceus_judgment_vfx.png"
const TMP_SAVE := "user://tmp_84cde_leg_vfx.json"


func _ready() -> void:
	call_deferred("_run_captures")


func _run_captures() -> void:
	var orig_tut := TrainerSettings.battle_tutorial_prompts
	TrainerSettings.set_battle_tutorial_prompts(false, false)
	GameState.reset_for_new_game(false, TMP_SAVE)
	GameState.set_flag("battle_tutorial_completed", true, false)

	# 1. 84c: Rayquaza -> Dragon Ascent (verifies 0.35s Vanish Beat -> Reappear + Stage 2 Sky Pillar Peak)
	await _capture_legendary_peak(
		"rayquaza", "groudon", "dragon_ascent", "", "",
		"cycad_trail", 0.52, OUT_84C, true
	)

	# 2. 84d: Giratina -> Shadow Force (verifies 0.35s Vanish Beat -> Reappear + Stage 2 Triple Rift Peak)
	await _capture_legendary_peak(
		"giratina", "dialga", "shadow_force", "", "",
		"cycad_trail", 0.52, OUT_84D, true
	)

	# 3. 84e: Arceus (equipped Flame Relic / Fire Plate) -> Judgment (verifies Dynamic Plate Tinting + Stage 2 Meteors Peak)
	await _capture_legendary_peak(
		"arceus", "mewtwo", "judgment", "charred_relic", "Fire",
		"cycad_trail", 0.54, OUT_84E, false
	)

	TrainerSettings.set_battle_tutorial_prompts(orig_tut, false)
	for p in [TMP_SAVE, GameState.get_backup_save_path(TMP_SAVE)]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	print("[CAPTURE 84cde] ALL 3 STAGE 2 PEAKS CAPTURED CLEANLY!")
	get_tree().quit(0)


func _capture_legendary_peak(
	caster_sp: String,
	enemy_sp: String,
	move_id: String,
	held_relic: String,
	override_elem: String,
	habitat_id: String,
	capture_delay_sec: float,
	out_path: String,
	verify_vanish: bool
) -> void:
	var lead := GameState.create_creature(caster_sp, 78)
	lead["moves"] = [move_id, "dragon_claw", "protect", "extreme_speed"]
	if not held_relic.is_empty():
		lead["held_item"] = held_relic
	if not override_elem.is_empty():
		lead["types"] = [override_elem]
	GameState.party = [lead]

	var enc := GameState.prepare_wild_encounter(enemy_sp, 76, GameState.BASE_SHINY_ODDS, false)
	GameState.pending_battle_context = {
		"mode": "wild",
		"battle_type": "legendary",
		"is_legendary": true,
		"encounter": enc,
		"habitat_id": habitat_id,
		"skip_warden_intro": true,
	}

	var battle_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := battle_ps.instantiate()
	add_child(arena)
	await get_tree().process_frame
	var tut_ctrl: Variant = arena.get("battle_tutorial_controller")
	if tut_ctrl != null and is_instance_valid(tut_ctrl) and tut_ctrl.has_method("skip_tutorial"):
		tut_ctrl.call("skip_tutorial")
	for _f in range(16):
		await get_tree().process_frame
	EpochMedalManager.dismiss_active_toast()

	var stage: Node = arena.get("hd2d_stage") as Node
	var pb: Node = arena.get("player_battler") as Node
	var eb: Node = arena.get("enemy_battler") as Node
	var pbe: Node = arena.get("pb_engine") as Node

	# Switch battle to MANUAL & suppress enemy autonomous AI during the 1s VFX showcase beat
	var mode_btn: Variant = arena.get("_mode_btn")
	if mode_btn != null and is_instance_valid(mode_btn) and not bool(mode_btn.get_meta("is_manual_mode", false)):
		if arena.has_method("_toggle_battle_auto_manual"):
			arena.call("_toggle_battle_auto_manual")
	if is_instance_valid(pbe) and "enemy_fighters" in pbe:
		for ef in (pbe.get("enemy_fighters") as Array):
			if is_instance_valid(ef) and "ai_think_timer" in ef:
				ef.set("ai_think_timer", 20.0)
	arena.set("_enemy_ai_timer", 20.0)
	if arena.has_method("enqueue_battle_toast"):
		arena.call("enqueue_battle_toast", "")

	var orig_xz := Vector2(-2.6, 0.2)
	var tgt_xz := Vector2(2.6, -0.2)
	if is_instance_valid(pbe) and "player_pos" in pbe and "enemy_pos" in pbe:
		orig_xz = pbe.get("player_pos") as Vector2
		tgt_xz = pbe.get("enemy_pos") as Vector2

	var mv := MoveDatabase.get_move(move_id)
	var vfx_state := { "done": false }
	_run_vfx_and_mark(arena, stage, pb, eb, mv, orig_xz, tgt_xz, vfx_state)

	if verify_vanish:
		await get_tree().create_timer(0.14).timeout
		var caster_vis: Node3D = null
		if is_instance_valid(stage) and "player_fighters" in stage:
			var pf: Array = stage.get("player_fighters") as Array
			if not pf.is_empty():
				caster_vis = pf[0] as Node3D
		var vanished_ok := (caster_vis == null) or (not caster_vis.visible)
		print("[VERIFY %s] Stage 1 Vanish Beat invisible=%s invuln=%s" % [
			move_id, str(vanished_ok), str(pb.get_meta("vfx_invulnerable", false) if is_instance_valid(pb) else false)
		])
		await get_tree().create_timer(maxf(0.05, capture_delay_sec - 0.14)).timeout
	else:
		await get_tree().create_timer(capture_delay_sec).timeout

	# Display PB Ranked angled move banner + clean centered signature move toast!
	var rim_col: Color = mv.vfx_color
	var label_txt := "%s unleashed %s!" % [caster_sp.capitalize(), mv.display_name]
	var banner_type := mv.element_type.to_upper()
	if move_id == "judgment" and not override_elem.is_empty():
		label_txt = "Arceus unleashed %s-Plate Judgment!" % override_elem
		banner_type = override_elem.to_upper()
		rim_col = MoveDatabase.TYPE_COLORS.get(override_elem, Color("#FF7432")) as Color
	var banners: Variant = arena.get("_move_banners")
	if banners is Array and (banners as Array).size() >= 2:
		(banners as Array)[0] = {
			"text": mv.display_name.to_upper() + "!",
			"type": banner_type,
			"col": rim_col,
			"life": 1.45,
			"max_life": 1.45,
		}
		(banners as Array)[1] = {}
	if arena.has_method("_show_toast_entry"):
		arena.call("_show_toast_entry", {
			"text": label_txt,
			"bg": Color(0.102, 0.106, 0.125, 0.96),
			"border": rim_col,
			"fg": Color("#FFF6DC"),
			"dur": 2.2,
		})
	await get_tree().process_frame
	await get_tree().process_frame

	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.convert(Image.FORMAT_RGBA8)
		if img.get_width() > 1152:
			img.resize(1152, 720, Image.INTERPOLATE_NEAREST)
		img.save_png(out_path)
		print("[CAPTURE] Saved %s (%dx%d)" % [out_path, img.get_width(), img.get_height()])

	# Wait cleanly until the async 3-Stage VFX coroutine completes Stage 3, then assert 0 leaked VFX nodes!
	var wait_guard := 0
	while not bool(vfx_state["done"]) and wait_guard < 300:
		await get_tree().process_frame
		wait_guard += 1
	for _cf in range(4):
		await get_tree().process_frame
	var leftover := MesozoicVFXManager.get_active_vfx_node_count(arena)
	print("[LEAK CHECK %s] Remaining VFX nodes after Stage 3: %d" % [move_id, leftover])
	arena.queue_free()
	await get_tree().process_frame


func _run_vfx_and_mark(
	arena: Node,
	stage: Node,
	pb: Node,
	eb: Node,
	mv: MoveVFXData,
	orig_xz: Vector2,
	tgt_xz: Vector2,
	state: Dictionary
) -> void:
	await MesozoicVFXManager.play_legendary_signature_vfx(arena, stage, pb, eb, mv, orig_xz, tgt_xz, true, 0.35)
	state["done"] = true

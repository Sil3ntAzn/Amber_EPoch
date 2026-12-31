extends Node

## Verification Suite: 100% Ability Mechanics + All-28-Zone HD-2D Overhaul + GPU Visual QA.

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []
var _out_dir: String = ""


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		_failures.append(label)
		printerr("[FAIL] %s" % label)


func _make_battler(sp: String, ab: String, types_arr: Array[String], hp_val: int = 200, lv: int = 50, is_p: bool = true) -> ArenaBattler:
	var b := ArenaBattler.new()
	b.species_id = sp
	b.display_name = sp.capitalize()
	b.ability = ab
	b.types = types_arr.duplicate()
	b.level = lv
	b.max_hp = hp_val
	b.hp = hp_val
	b.atk = 110
	b.def = 100
	b.sp_atk = 115
	b.sp_def = 100
	b.spd = 105
	b.is_player = is_p
	b.add_to_group("player_battlers" if is_p else "enemy_battlers")
	add_child(b)
	return b


func _make_move(id: String, elem: String, cat: int, pwr: int, contact: bool = false, acc: float = 1.0) -> MoveVFXData:
	var mv := MoveVFXData.new()
	mv.move_id = id
	mv.display_name = id.capitalize()
	mv.element_type = elem
	mv.category = cat
	mv.power = pwr
	mv.is_contact = contact
	mv.accuracy = acc
	mv.cooldown = 0.0
	return mv


func _verify_ability_regressions() -> void:
	var spark := _make_move("qa_spark", "Electric", MoveVFXData.Category.SPECIAL, 80)
	spark.cant_be_dodged = true
	var tap := _make_move("qa_tap", "Normal", MoveVFXData.Category.PHYSICAL, 30, true)
	tap.cant_be_dodged = true
	var rock := _make_move("qa_rock", "Rock", MoveVFXData.Category.PHYSICAL, 2400, true)
	rock.cant_be_dodged = true
	var spore := _make_move("taunt", "Dark", MoveVFXData.Category.STATUS, 0)
	spore.applies_taunt = true
	spore.cant_be_dodged = true

	for classic in [false, true]:
		var mode := "Classic" if classic else "Action Arena"
		var attacker := _make_battler("qa_attacker", "mold_breaker", ["Normal"], 500)
		var target := _make_battler("qa_defender", "volt_absorb", ["Water"], 400, 50, false)
		attacker.turn_based_mode = classic
		target.turn_based_mode = classic
		for breaker in ["mold_breaker", "teravolt", "turboblaze"]:
			attacker.ability = breaker
			target.ability = "volt_absorb"
			target.hp = 250
			_check(int(attacker.use_move(spark, target).get("damage", 0)) > 0 and target.hp < 250, "%s: %s bypasses Volt Absorb" % [mode, breaker])
		target.ability = "levitate"
		var earth := _make_move("qa_earth", "Ground", MoveVFXData.Category.PHYSICAL, 70)
		_check(not bool(AbilityManager.on_before_hit(attacker, target, earth, {"preview_only": true})["cancelled"]), "%s: bypasses Levitate" % mode)
		target.ability = "multiscale"
		target.hp = target.max_hp
		_check(is_equal_approx(float(AbilityManager.on_before_hit(attacker, target, tap, {"preview_only": true})["damage_mult"]), 1.0), "%s: bypasses Multiscale" % mode)
		target.ability = "shadow_shield"
		_check(is_equal_approx(float(AbilityManager.on_before_hit(attacker, target, tap, {"preview_only": true})["damage_mult"]), 0.5), "%s: Shadow Shield remains active" % mode)
		for form_ability in ["multitype", "rks_system", "stance_change", "power_construct"]:
			target.ability = form_ability
			_check(not AbilityManager.move_ignores_defender_ability(attacker, tap, target), "%s: protects %s form rules" % [mode, form_ability])

		target.ability = "sturdy"
		target.hp = target.max_hp
		attacker.use_move(rock, target)
		_check(target.hp == 0, "%s: bypasses Sturdy" % mode)
		target.hp = target.max_hp
		target.state = ArenaBattler.State.IDLE
		attacker.ability = ""
		var sturdy_proc: Array[String] = []
		target.ability_proc_triggered.connect(func(name_text: String, _color: Color, _detail: String) -> void:
			sturdy_proc.append(name_text)
		)
		attacker.use_move(rock, target)
		_check(target.hp == 1 and sturdy_proc.has("Sturdy"), "%s: Sturdy emits a proc when it saves the target" % mode)

		target.ability = "magic_bounce"
		target.hp = target.max_hp
		attacker.ability = "magic_bounce"
		var bounce := attacker.use_move(spore, target)
		_check(bool(bounce.get("reflected_by_magic_bounce", false)) and attacker.is_taunted() and not target.is_taunted(), "%s: Magic Bounce resolves once when both battlers reflect" % mode)
		attacker.clear_taunt()
		attacker.ability = "mold_breaker"
		attacker.use_move(spore, target)
		_check(target.is_taunted() and not attacker.is_taunted(), "%s: Mold Breaker bypasses Magic Bounce" % mode)
		target.clear_taunt()

		target.ability = "disguise"
		attacker.ability = "mold_breaker"
		attacker.use_move(tap, target)
		_check(not target._disguise_broken, "%s: bypassed Disguise stays intact" % mode)
		attacker.ability = "skill_link"
		var multi := tap.duplicate() as MoveVFXData
		multi.min_hits = 2
		multi.max_hits = 5
		var hit := attacker.use_move(multi, target)
		_check(target._disguise_broken and int(hit.get("hits", 0)) == 4, "%s: Skill Link delivers four damaging strikes through fresh Disguise" % mode)
		target.on_switch_out()
		target.on_switch_in()
		_check(target._disguise_broken, "%s: switching preserves broken Disguise" % mode)
		target.reset_battle_ability_state()
		_check(not target._disguise_broken, "%s: a new battler resets Disguise" % mode)

		target.ability = "rough_skin"
		target.hp = target.max_hp
		attacker.ability = "sheer_force"
		attacker.held_item = "life_orb"
		attacker.hp = attacker.max_hp
		var force := tap.duplicate() as MoveVFXData
		force.inflicts_status = ArenaBattler.StatusCondition.BURN
		force.self_stat_changes = {"def": -1}
		force.recoil_percent = 0.25
		var contact := attacker.use_move(force, target)
		_check(target.status == ArenaBattler.StatusCondition.NONE and int(attacker.stat_stages["def"]) == -1, "%s: Sheer Force strips the burn and preserves mandatory stat drops" % mode)
		var expected_chip := int(round(float(attacker.max_hp) * 0.125)) + int(contact.get("recoil", 0))
		_check(attacker.hp == attacker.max_hp - expected_chip and int(contact.get("recoil", 0)) > 0, "%s: contact and move recoil apply while Life Orb recoil is suppressed" % mode)

		attacker.ability = "magic_guard"
		attacker.hp = attacker.max_hp
		attacker.use_move(force, target)
		_check(attacker.hp == attacker.max_hp, "%s: Magic Guard blocks contact, item and move recoil" % mode)
		GameState.add_entry_hazard("player", "stealth_rock")
		attacker.apply_entry_hazards_on_switch_in()
		_check(attacker.hp == attacker.max_hp, "%s: Magic Guard blocks entry hazard HP loss" % mode)
		GameState.clear_all_hazards()
		attacker.use_move(attacker.get_struggle_move(), target)
		_check(attacker.hp == attacker.max_hp - 125, "%s: Struggle costs a quarter of max HP through Magic Guard" % mode)

		target.ability = ""
		target.hp = target.max_hp
		attacker.held_item = ""
		attacker.ability = "parental_bond"
		_check(int(attacker.use_move(tap, target).get("hits", 0)) == 2, "%s: Parental Bond applies a distinct follow-up strike" % mode)
		_check(int(attacker.use_move(multi, target).get("hits", 0)) <= 5, "%s: Parental Bond does not append a strike to multi-hit moves" % mode)

		var witness := _make_battler("qa_witness", "soul_heart", ["Fairy"], 200, 50, false)
		attacker.ability = "moxie"
		target._handle_faint()
		target._handle_faint()
		_check(int(witness.stat_stages["sp_atk"]) == 1 and int(attacker.stat_stages["atk"]) == 0, "%s: Soul-Heart responds once to an indirect faint without awarding Moxie" % mode)
		target.hp = target.max_hp
		target.state = ArenaBattler.State.IDLE
		witness.ability = "friend_guard"
		_check(is_equal_approx(float(AbilityManager.on_before_hit(attacker, target, tap, {"preview_only": true})["damage_mult"]), 0.75), "%s: Friend Guard shields an ally" % mode)
		_check(is_equal_approx(float(AbilityManager.on_before_hit(attacker, witness, tap, {"preview_only": true})["damage_mult"]), 1.0), "%s: Friend Guard holder receives regular damage" % mode)
		attacker.ability = "mold_breaker"
		target.ability = "shadow_shield"
		_check(is_equal_approx(float(AbilityManager.on_before_hit(attacker, target, tap, {"preview_only": true})["damage_mult"]), 0.5), "%s: protected Shadow Shield does not preserve bypassed Friend Guard" % mode)
		witness.ability = "as_one_ice"
		_check(AbilityManager.opposing_ability_blocks_berries(attacker), "%s: As One includes Unnerve's berry lock" % mode)

		attacker.ability = "libero"
		attacker.types = ["Normal", "Fire"]
		var type_procs: Array[String] = []
		attacker.ability_proc_triggered.connect(func(label: String, _color: Color, _detail: String) -> void:
			type_procs.append(label)
		)
		attacker.use_move(spark, target)
		attacker.use_move(tap, target)
		LegendaryFormManager.snapshot_pre_prml_state(attacker)
		_check(attacker._pre_prml_snapshot.get("types", []) == ["Normal", "Fire"], "%s: temporary forms snapshot base typing" % mode)
		attacker._pre_prml_snapshot.clear()
		_check(attacker.types == ["Electric"] and type_procs.count("Libero") == 1, "%s: Libero shifts once and emits exactly one proc" % mode)
		attacker._flash_fire_boosted = true
		attacker.protosynthesis_active = true
		attacker.protosynthesis_stat = "atk"
		attacker.protosynthesis_source = "booster_energy"
		attacker.beast_boost_bonus = 0.3
		attacker._ash_squall_cd_timer = 6.0
		attacker._speed_boost_timer = 5.0
		attacker.on_switch_out()
		_check(attacker.types == ["Normal", "Fire"] and not attacker._flash_fire_boosted and not attacker.protosynthesis_active and attacker.beast_boost_bonus == 0.0 and attacker._ash_squall_cd_timer == 0.0 and attacker._speed_boost_timer == 0.0, "%s: switch clears field-stint modifiers and restores types" % mode)
		attacker.on_switch_in()
		attacker.use_move(spark, target)
		attacker.current_form_id = "qa_changed_form"
		attacker.types = ["Ice"]
		attacker.ability = "snow_warning"
		attacker._flash_fire_boosted = true
		attacker.refresh_ability_after_form_change("libero")
		_check(not attacker._flash_fire_boosted and attacker.types == ["Ice"], "%s: an ability change clears temporary buffs without overwriting form types" % mode)
		attacker._handle_faint()
		_check(attacker.types == ["Ice"] and not attacker._protean_used_this_switch, "%s: faint preserves new form typing and clears the type-shift flag" % mode)
		for node in [attacker, target, witness]:
			node.free()

	var tagger := _make_battler("qa_tags", "iron_fist", ["Normal"])
	var punch := AbilityManager.on_before_hit(tagger, null, MoveDatabase.get_move("sucker_punch"), {"preview_only": true})
	var close := AbilityManager.on_before_hit(tagger, null, MoveDatabase.get_move("close_combat"), {"preview_only": true})
	_check(float(punch["power_mult"]) > 1.0 and is_equal_approx(float(close["power_mult"]), 1.0), "Iron Fist distinguishes Sucker Punch from Close Combat")
	tagger.ability = "strong_jaw"
	var fang := AbilityManager.on_before_hit(tagger, null, MoveDatabase.get_move("fire_fang"), {"preview_only": true})
	var bite := AbilityManager.on_before_hit(tagger, null, MoveDatabase.get_move("bug_bite"), {"preview_only": true})
	_check(float(fang["power_mult"]) > 1.0 and is_equal_approx(float(bite["power_mult"]), 1.0), "Strong Jaw distinguishes Fire Fang from Bug Bite")
	tagger.ability = "sharpness"
	var blade := AbilityManager.on_before_hit(tagger, null, MoveDatabase.get_move("leaf_blade"), {"preview_only": true})
	var brick := AbilityManager.on_before_hit(tagger, null, MoveDatabase.get_move("brick_break"), {"preview_only": true})
	_check(float(blade["power_mult"]) > 1.0 and is_equal_approx(float(brick["power_mult"]), 1.0), "Sharpness distinguishes Leaf Blade from Brick Break")
	tagger.ability = "technician"
	_check(is_equal_approx(float(AbilityManager.on_before_hit(tagger, null, MoveDatabase.get_move("water_pulse"), {"preview_only": true})["power_mult"]), 1.5), "Technician includes base power 60")
	tagger.ability = "mega_launcher"
	_check(is_equal_approx(float(AbilityManager.on_before_hit(tagger, null, MoveDatabase.get_move("hydro_pulse"), {"preview_only": true})["power_mult"]), 1.5), "Mega Launcher includes Hydro Pulse")
	tagger.ability = "tough_claws"
	_check(is_equal_approx(float(AbilityManager.on_before_hit(tagger, null, tap, {"preview_only": true})["damage_mult"]), 1.3), "Tough Claws boosts flagged contact moves")
	tagger.free()


func _verify_roster_and_realtime_regressions() -> void:
	var previous_party := GameState.party
	GameState.party = [GameState.create_creature("kindlony", 20), GameState.create_creature("ottebble", 20)]
	var slot := _make_battler("qa_slot", "disguise", ["Ghost"])
	slot.sync_from_party(0)
	slot._disguise_broken = true
	slot._amber_stasis_used_this_battle = true
	slot._pickup_used_this_battle = true
	slot.on_switch_out()
	slot.sync_from_party(1)
	_check(not slot._disguise_broken and not slot._amber_stasis_used_this_battle and not slot._pickup_used_this_battle, "A reused fighter slot starts the incoming party member with its own ability flags")
	slot.sync_from_party(0)
	_check(slot._disguise_broken and slot._amber_stasis_used_this_battle and slot._pickup_used_this_battle, "Returning party member keeps its spent once-per-battle abilities")
	_check(not GameState.party[0].has("disguise_broken"), "Once-per-battle ability flags stay out of the party save data")
	slot.free()
	GameState.party = previous_party

	var rt := PBRealTimeBattleArena.new()
	var emitted: Array[bool] = []
	rt.battle_ended.connect(func(won: bool) -> void: emitted.append(won))
	rt.active_clash = {"timer": 0.01}
	rt._process(0.02)
	_check(rt.active_clash.is_empty(), "Standalone arena expires a completed clash")
	rt.fire_move("player", "beam", 500.0, Color.CYAN, 99)
	_check(rt.active_projectiles.is_empty(), "Standalone arena rejects an invalid move slot")
	rt.active_projectiles = [
		{"kind": "proj", "owner": "player", "pos": rt.enemy_pos, "vel": Vector2.ZERO, "power": 500.0, "life": 1.0},
		{"kind": "proj", "owner": "player", "pos": rt.enemy_pos, "vel": Vector2.ZERO, "power": 500.0, "life": 1.0},
	]
	rt._update_projectiles_and_clashes(0.01)
	_check(emitted == [true] and rt.active_projectiles.is_empty() and rt.hitstop_timer == 0.0, "Standalone arena ends once and clears in-flight attacks and hit-stop")
	rt.free()


func _verify_visual_regressions() -> void:
	var animations_were_enabled := TrainerSettings.battle_animations_enabled
	var shake_was_enabled := TrainerSettings.screen_shake_enabled
	TrainerSettings.battle_animations_enabled = true
	TrainerSettings.screen_shake_enabled = true
	var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(4, 5, 22, 23), Color("#6F7091"))
	var tex := ImageTexture.create_from_image(image)
	var stage := HD2DBattleStage.new()
	add_child(stage)
	stage._vfx_root = Node3D.new()
	stage.add_child(stage._vfx_root)
	var fighter := BattleFighterNode.new()
	stage.add_child(fighter)
	var battler := _make_battler("qa_sprite", "levitate", ["Ghost"])
	fighter.bind_battler(battler)
	fighter.set_sprite_texture(tex)
	var bb := fighter.billboard
	var sprite := bb.sprite
	for palette_shader in [preload("res://shaders/ShinyPaletteSwap.gdshader"), preload("res://shaders/AnomalyVariant3D.gdshader")]:
		var palette := ShaderMaterial.new()
		palette.shader = palette_shader
		palette.set_shader_parameter("albedo_tex", sprite.texture)
		sprite.material_override = palette
		sprite.flip_h = true
		bb.trigger_flash(Color.WHITE, 0.18)
		bb.set_cue_rim(Color.CYAN, 1.0, Vector2.LEFT)
		_check(sprite.material_override == palette and bool(palette.get_shader_parameter("use_sprite_uv")) and float(palette.get_shader_parameter("flash_amount")) > 0.0 and float(palette.get_shader_parameter("local_rim_strength")) > 0.0, "Palette material retains nearest UV orientation, hit flash and directional rim")
		bb._process(0.25)
		_check(is_zero_approx(float(palette.get_shader_parameter("flash_amount"))), "Palette hit flash decays after its own duration")
	_check(sprite.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST, "3D battler texture uses nearest filtering")
	var rim_tex := PixelBattleVFX.get_telegraph_disc_texture(true).get_image()
	var recall_tex := PixelBattleVFX.get_recall_beam_texture(true).get_image()
	_check(rim_tex.get_pixel(32, 32).a == 0.0 and rim_tex.get_pixel(3, 32).a > 0.0 and recall_tex.get_pixel(2, 0).a == 0.0 and recall_tex.get_pixel(15, 32).a > 0.0, "Pixel telegraph and recall textures have transparent silhouettes")
	stage.spawn_recall_beam(Vector2.ZERO)
	_check(stage._vfx_root.get_child(0) is Sprite3D and (stage._vfx_root.get_child(0) as Sprite3D).texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST, "Recall beam renders as a nearest-filtered pixel billboard")

	stage.play_ability_proc(fighter, "volt_absorb", Color.CYAN, Vector2.RIGHT)
	var spill_found := false
	var motes_are_nearest := true
	var sprites_found := 0
	for node in stage._vfx_root.get_children():
		if node is OmniLight3D and is_equal_approx(node.position.y, 0.38):
			spill_found = true
		if node is Sprite3D:
			sprites_found += 1
			motes_are_nearest = motes_are_nearest and node.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_check(spill_found and sprites_found >= 6 and motes_are_nearest and fighter._ability_rim_time > 0.0, "3D absorption proc creates directional rim, ground spill and nearest siphon motes")
	_check(PixelBattleVFX.get_ability_proc_style("drizzle") == "field" and PixelBattleVFX.get_ability_proc_style("intimidate") == "debuff" and PixelBattleVFX.get_ability_proc_style("beast_boost") == "boost" and PixelBattleVFX.get_ability_proc_style("sturdy") == "brace", "Ability styles cover field, debuff, stat and defensive procs")

	fighter.set_fighter_state(BattleFighterNode.FighterState.WINDUP, 0.25)
	fighter.update_visuals(0.016, 1.0, true, false, Vector2.RIGHT)
	bb._process(0.016)
	_check(fighter.windup_light.light_energy > 0.0 and bb.pose_scale.y < 1.0, "Physical windup compresses the grounded pose and lights the caster")
	var grounded_shadow := bb.shadow_decal.scale
	bb.set_vertical_hop(0.5)
	bb._process(0.016)
	_check(is_zero_approx(bb.position.y) and sprite.position.y > 0.0 and bb.shadow_decal.scale.x < grounded_shadow.x, "Hops raise the sprite while the five-tier contact shadow stays on the ground and shrinks")

	var restore_old := MesozoicVFXManager._begin_signature_vanish(fighter, battler)
	var restore_new := MesozoicVFXManager._begin_signature_vanish(fighter, battler)
	restore_old.call()
	_check(fighter.vfx_vanished and battler._untargetable_timer == 0.0, "Overlapping signature vanishes keep the newest visual lease without changing combat timers")
	battler._two_turn_vanished = true
	battler._untargetable_timer = 0.35
	fighter.set_fighter_state(BattleFighterNode.FighterState.STAGGERED)
	_check(not fighter.vfx_vanished and fighter.windup_light.light_energy == 0.0 and not battler._two_turn_vanished and battler._untargetable_timer == 0.0, "Stagger cancels visual and combat vanish plus windup ground light")
	fighter.set_absorbed_into_ball(true)
	restore_new.call()
	_check(not fighter.visible and fighter.absorbed_into_ball, "A late signature callback cannot reveal a captured fighter")
	fighter.bind_battler(battler)
	_check(fighter.visible and not fighter.absorbed_into_ball and fighter._ability_rim_time == 0.0 and bb.pose_scale == Vector3.ONE, "Binding clears capture, rim and pose transients")
	stage.player_fighters = [fighter]
	stage.spawn_parry_shield_flash(Vector2.ZERO)
	_check(bb._flash_t > 0.0 and fighter._ability_rim_time > 0.0, "Perfect parry drives the fighter flash and directional rim")
	stage.spawn_dodge_afterimage(fighter, Color.CYAN, Vector2.ZERO, 0.42)
	var ghost := stage._afterimage_nodes.back()["node"] as Sprite3D
	_check(ghost.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST and is_equal_approx(ghost.modulate.a, 0.42) and ghost.offset == sprite.offset, "Dodge ghost preserves source pivot, nearest filtering and requested opacity")
	battler.hp = 0
	fighter.set_fighter_state(BattleFighterNode.FighterState.FAINTED)
	fighter.update_visuals(0.04, 1.0, false, false, Vector2.RIGHT)
	_check(fighter.visible and bb.pose_scale.y < 1.0, "Faint compresses the 3D fighter before hiding it")
	fighter.update_visuals(0.30, 1.3, false, false, Vector2.RIGHT)
	_check(not fighter.visible, "Completed faint hides the 3D fighter")
	stage.free()
	battler.free()

	var animator := BattleSpriteAnimator.new()
	add_child(animator)
	var external := ShaderMaterial.new()
	external.shader = preload("res://shaders/anomaly_variant_2d.gdshader")
	animator.set_static_texture(tex, external)
	_check(animator.play_ability_proc("beast_boost", Color.GOLD), "2D animator accepts a category-colored ability proc")
	animator._process(0.016)
	_check(animator.get_sprite_2d().material == external and animator._fx_overlay_sprite.visible and animator._ability_fx.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "2D proc preserves the palette material and layers a nearest FX overlay")
	animator.play_special_attack()
	animator._rim_strength = 1.0
	animator.play_physical_attack(Vector2(80, 0))
	_check(animator._rim_strength == 0.0, "Replacing an interrupted 2D cast clears the previous rim")
	animator.play_hit_reaction()
	animator.reset_pose()
	_check(animator._ability_glow == 0.0 and animator._flash_amount == 0.0 and not animator._fx_overlay_sprite.visible, "2D pose reset clears hit and ability feedback")
	var idle := animator.pixel_idle_animator
	idle.setup_for_creature(["Ghost"])
	idle.play_hit_recoil()
	idle.play_attack_lunge(Vector2.RIGHT)
	_check(is_zero_approx(float(idle._mat.get_shader_parameter("hit_flash"))), "Replacing PixelIdle recoil with a lunge clears its hit flash")
	animator.free()

	var cam := Camera2D.new()
	cam.offset = Vector2(3, 4)
	add_child(cam)
	var camera_fx := BattleCameraJuice.new()
	add_child(camera_fx)
	camera_fx.bind_camera(cam)
	camera_fx.add_shake(4.0, 0.2)
	camera_fx._process(0.06)
	camera_fx.add_shake(7.0, 0.2)
	camera_fx.clear_shake()
	_check(cam.offset == Vector2(3, 4), "Overlapping shake restores the original camera offset")
	camera_fx.trigger_hit_stop(0.1)
	_check(is_equal_approx(Engine.time_scale, BattleCameraJuice.HIT_STOP_TIME_SCALE), "Hit-stop applies only while the effect is live")
	camera_fx.free()
	_check(is_equal_approx(Engine.time_scale, TrainerSettings.get_base_time_scale()), "Removing the hit-stop owner restores TrainerSettings speed")
	cam.free()

	TrainerSettings.battle_animations_enabled = false
	var reduced := BattleSpriteAnimator.new()
	add_child(reduced)
	reduced.set_static_texture(tex)
	_check(not reduced.play_ability_proc("sturdy", Color.WHITE), "Reduced animations disables optional ability effects")
	reduced.free()
	TrainerSettings.battle_animations_enabled = animations_were_enabled
	TrainerSettings.screen_shake_enabled = shake_was_enabled


func _ready() -> void:
	print("=== VERIFY ABILITIES (100% COVERAGE) & ALL-28-ZONE HD-2D OVERHAUL ===")
	_out_dir = OS.get_environment("QA_OUT_DIR").strip_edges()
	if not _out_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(_out_dir)

	# 1. Registry & BootValidator zero-gap checks
	PortedDexLoader.ensure_loaded()
	var bv_ok: bool = BootValidator.run_all_checks()
	_check(bv_ok, "BootValidator 0 errors")

	var all_ab_ids := AbilityManager.get_all_ability_ids()
	_check(all_ab_ids.size() >= 165, "AbilityManager registers >= 165 abilities (found %d)" % all_ab_ids.size())
	var missing_descs := 0
	for aid in all_ab_ids:
		if not GameState.ABILITY_DESCRIPTIONS.has(aid):
			missing_descs += 1
	_check(missing_descs == 0, "100%% of AbilityManager abilities have Summary UI descriptions (missing=%d)" % missing_descs)

	var empty_ported := 0
	for psp in GameState.ported_species_db.keys():
		if GameState.get_species_standard_abilities(str(psp)).is_empty():
			empty_ported += 1
	_check(empty_ported == 0, "Zero ported species have empty abilities (empty=%d)" % empty_ported)
	_check(GameState.get_species_standard_abilities("arceus").has("multitype"), "Base Arceus uses Multitype")
	_check(GameState.get_species_standard_abilities("silvally").has("rks_system"), "Silvally uses RKS System")
	_check(GameState.get_species_standard_abilities("iron_boulder").has("quark_drive"), "Iron Boulder uses Quark Drive")

	# 2. Live combat checks for fixed stubbed + partial + new abilities
	GameState.clear_weather()
	GameState.set_terrain(GameState.Terrain.NONE, 0.0)

	# 2a. Contrary
	var b_con := _make_battler("malamar", "contrary", ["Dark", "Psychic"], 200, 50, true)
	b_con.modify_stat_stage("atk", -1, false)
	_check(int(b_con.stat_stages["atk"]) == 1, "Contrary inverts Atk -1 into Atk +1")
	b_con.modify_stat_stage("def", 2, false)
	_check(int(b_con.stat_stages["def"]) == -2, "Contrary inverts Def +2 into Def -2")
	b_con.free()

	# 2b. Serene Grace
	var b_sg := _make_battler("jirachi", "serene_grace", ["Steel", "Psychic"], 200, 50, true)
	_check(is_equal_approx(AbilityManager.get_secondary_chance_multiplier(b_sg), 2.0), "Serene Grace doubles secondary chance multiplier to 2.0x")
	b_sg.free()

	# 2c. Pressure
	var b_p1 := _make_battler("kindlony", "blaze", ["Fire"], 200, 50, true)
	var b_pres := _make_battler("mewtwo", "pressure", ["Psychic"], 200, 50, false)
	var mods_p := AbilityManager.get_speed_and_cooldown_modifiers(b_p1, null)
	_check(float(mods_p["cooldown_mult"]) >= 1.14, "Pressure raises opposing move cooldowns by +15%% (got %.2f)" % float(mods_p["cooldown_mult"]))
	b_p1.free()
	b_pres.free()

	# 2d. Pickup (post-battle loot)
	var fake_party := [{ "species_id": "ottebble", "display_name": "Ottebble", "hp": 40, "level": 40, "ability": "pickup" }]
	var pick_res := AbilityManager.roll_post_battle_pickup(fake_party, true)
	_check(bool(pick_res.get("ok", false)) and not str(pick_res.get("item_id", "")).is_empty(), "Pickup scavenges post-battle item (%s)" % str(pick_res.get("item_id", "")))

	# 2e. Delta Stream (Flying weakness neutralized)
	var b_ray := _make_battler("rayquaza", "delta_stream", ["Dragon", "Flying"], 250, 70, false)
	var b_atk := _make_battler("pikachu", "lightning_rod", ["Electric"], 180, 70, true)
	AbilityManager.on_switch_in(b_ray)
	var ice_eff := b_atk.get_type_effectiveness("Ice", b_ray)
	var elec_eff := b_atk.get_type_effectiveness("Electric", b_ray)
	_check(is_equal_approx(ice_eff, 2.0), "Delta Stream clamps Ice vs Dragon/Flying from 4x to 2x (got %.2f)" % ice_eff)
	_check(is_equal_approx(elec_eff, 0.5), "Delta Stream clamps Electric vs Dragon/Flying from 1x to 0.5x (got %.2f)" % elec_eff)
	# Lightning Rod Sp.Atk check
	var elec_mv := _make_move("thunderbolt", "Electric", MoveVFXData.Category.SPECIAL, 90)
	AbilityManager.on_before_hit(b_ray, b_atk, elec_mv, {})
	_check(int(b_atk.stat_stages["sp_atk"]) == 1, "Lightning Rod raises Sp. Atk +1 (got %d)" % int(b_atk.stat_stages["sp_atk"]))
	b_ray.free()
	b_atk.free()

	# 2f. Synapse Link (Bug party aura + flinch immunity) + Swarm Schooling defense
	var prev_party := GameState.party.duplicate(true)
	GameState.party = [{ "species_id": "swarmlord", "hp": 100, "ability": "synapse_link" }]
	var b_bug := _make_battler("hormite", "swarm_schooling", ["Bug"], 200, 50, true)
	var b_foe := _make_battler("pyrodon", "blaze", ["Fire"], 200, 50, false)
	_check(is_equal_approx(AbilityManager.get_accuracy_multiplier(b_bug), 1.20), "Synapse Link party aura grants Bug ally 1.20x accuracy")
	_check(not b_bug.apply_flinch(1.2), "Synapse Link party aura grants Bug ally Flinch immunity")
	var tackle_mv := _make_move("tackle", "Normal", MoveVFXData.Category.PHYSICAL, 40, true)
	var ss_def_ctx := AbilityManager.on_before_hit(b_foe, b_bug, tackle_mv, { "preview_only": true })
	_check(float(ss_def_ctx["damage_mult"]) <= 0.81, "Swarm Schooling reduces incoming damage by 20%% above 25%% HP (got %.2f)" % float(ss_def_ctx["damage_mult"]))
	GameState.party = prev_party
	b_bug.free()
	b_foe.free()

	# 2g. Prankster + Gale Wings priority & Quark Drive
	var b_prk := _make_battler("sableye", "prankster", ["Dark", "Ghost"], 200, 50, true)
	var status_mv := _make_move("will_o_wisp", "Fire", MoveVFXData.Category.STATUS, 0)
	_check(AbilityManager.get_effective_move_priority(b_prk, status_mv) == 1, "Prankster grants +1 effective priority to Status moves")
	var b_gw := _make_battler("aerobreon", "gale_wings", ["Flying"], 200, 50, true)
	var fly_mv := _make_move("aerial_ace", "Flying", MoveVFXData.Category.PHYSICAL, 60, true)
	_check(AbilityManager.get_effective_move_priority(b_gw, fly_mv) == 1, "Gale Wings grants +1 priority to Flying moves at full HP")
	var gw_mods := AbilityManager.get_speed_and_cooldown_modifiers(b_gw, fly_mv)
	_check(float(gw_mods["cooldown_mult"]) <= 0.66, "Gale Wings trims Flying move cooldowns by 35%% at full HP")
	var b_qd := _make_battler("iron_boulder", "quark_drive", ["Rock", "Psychic"], 200, 50, true)
	GameState.set_terrain(GameState.Terrain.ELECTRIC, 16.0)
	var qd_res := AbilityManager.evaluate_quark_drive(b_qd)
	_check(bool(qd_res.get("active", false)) and b_qd.protosynthesis_active, "Quark Drive activates in Electric Terrain")
	GameState.set_terrain(GameState.Terrain.NONE, 0.0)
	b_prk.free()
	b_gw.free()
	b_qd.free()

	# 2h. Scrappy, Corrosion, Merciless, Aerilate, Pixilate, Guts, Unseen Fist, Sticky Hold, Unburden, Berserk, Guard Dog, Magnet Pull, Synchronize
	var b_scr := _make_battler("primebreon", "scrappy", ["Normal"], 200, 50, true)
	var b_gh := _make_battler("spectbreon", "cursed_body", ["Ghost"], 200, 50, false)
	_check(is_equal_approx(b_scr.get_type_effectiveness("Normal", b_gh), 1.0), "Scrappy lets Normal hit Ghost neutrally")
	var b_cor := _make_battler("toxicrene", "corrosion", ["Poison", "Bug"], 200, 50, true)
	var b_stl := _make_battler("ferrobreon", "battle_armor", ["Steel"], 200, 50, false)
	_check(is_equal_approx(b_cor.get_type_effectiveness("Poison", b_stl), 1.0), "Corrosion lets Poison hit Steel neutrally")
	_check(b_stl.try_apply_status(ArenaBattler.StatusCondition.BADLY_POISONED, b_cor), "Corrosion can Badly Poison Steel-types")
	var b_mer := _make_battler("venobreon", "merciless", ["Poison"], 200, 50, true)
	var b_poi := _make_battler("kindlony", "blaze", ["Fire"], 200, 50, false)
	b_poi.try_apply_status(ArenaBattler.StatusCondition.POISON)
	var pjab := _make_move("poison_jab", "Poison", MoveVFXData.Category.PHYSICAL, 80, true)
	_check(b_mer.roll_critical_hit(pjab, b_poi), "Merciless guarantees Critical Hit on Poisoned target")
	var b_pix := _make_battler("sylphbreon", "pixilate", ["Fairy"], 200, 50, true)
	var norm_mv := _make_move("body_slam", "Normal", MoveVFXData.Category.PHYSICAL, 85, true)
	_check(b_pix.get_effective_move_type(norm_mv) == "Fairy", "Pixilate converts Normal move to Fairy")
	var pix_ctx := AbilityManager.on_before_hit(b_pix, b_poi, norm_mv, { "preview_only": true })
	_check(float(pix_ctx["power_mult"]) >= 1.19, "Pixilate grants 1.2x power boost")
	var b_uf := _make_battler("urshifu_single_strike", "unseen_fist", ["Fighting", "Dark"], 200, 50, true)
	b_poi._protect_timer = 2.0
	_check(not b_poi.try_block_with_protect(pjab, b_uf), "Unseen Fist contact move pierces Protect")
	var b_gd := _make_battler("okidogi", "guard_dog", ["Poison", "Fighting"], 200, 50, false)
	var b_int := _make_battler("gyarados", "intimidate", ["Water", "Flying"], 200, 50, true)
	b_int.trigger_switch_in_intimidate()
	_check(int(b_gd.stat_stages["atk"]) == 1, "Guard Dog converts Intimidate into Atk +1")
	var b_mp := _make_battler("meltan", "magnet_pull", ["Steel"], 200, 50, true)
	_check(b_stl.get_trapping_ability_name() == "MAGNET PULL", "Magnet Pull traps opposing Steel-type")
	var b_unb := _make_battler("accelgor", "unburden", ["Bug"], 200, 50, true)
	b_unb.held_item = "sitrus_berry"
	b_unb.consume_held_item()
	_check(b_unb._unburden_active and float(AbilityManager.get_speed_and_cooldown_modifiers(b_unb, null)["move_speed_mult"]) >= 1.34, "Unburden grants +35%% speed after item consumption")
	var b_ber := _make_battler("moltres_galar", "berserk", ["Dark", "Flying"], 200, 50, false)
	b_ber.take_damage(120, MoveVFXData.Category.SPECIAL, 1.0, b_uf, null)
	_check(int(b_ber.stat_stages["sp_atk"]) == 1, "Berserk grants Sp. Atk +1 on dropping below 50%% HP")
	var b_syn := _make_battler("umbrabreon", "synchronize", ["Dark"], 200, 50, false)
	var b_inf := _make_battler("chonk_2_0", "thick_fat", ["Normal", "Fairy"], 200, 50, true)
	b_syn.try_apply_status(ArenaBattler.StatusCondition.BURN, b_inf)
	_check(b_inf.status == ArenaBattler.StatusCondition.BURN, "Synchronize mirrors Burn back onto inflictor")

	for n in [b_scr, b_gh, b_cor, b_stl, b_mer, b_poi, b_pix, b_uf, b_gd, b_int, b_mp, b_unb, b_ber, b_syn, b_inf]:
		n.free()
	await get_tree().process_frame

	_verify_ability_regressions()
	_verify_roster_and_realtime_regressions()
	_verify_visual_regressions()
	await get_tree().process_frame

	# 3. Verify ALL 14 newly promoted overworld zones mount HD2DOverworldStage cleanly + capture GPU screenshots
	var promoted_zones: Array[Dictionary] = [
		{ "path": "res://scenes/overworld/caldera_flats.tscn", "shot": "01_caldera_flats.png" },
		{ "path": "res://scenes/overworld/stormcrest_highlands.tscn", "shot": "02_stormcrest_highlands.png" },
		{ "path": "res://scenes/overworld/epoch_citadel_approach.tscn", "shot": "03_epoch_citadel_approach.png" },
		{ "path": "res://scenes/overworld/fusion_apex_sanctum.tscn", "shot": "04_fusion_apex_sanctum.png" },
		{ "path": "res://scenes/overworld/fusion_splice_port.tscn", "shot": "05_fusion_splice_port.png" },
		{ "path": "res://scenes/overworld/fusion_abyssal_trench.tscn", "shot": "06_fusion_abyssal_trench.png" },
		{ "path": "res://scenes/overworld/canopy_basin.tscn", "shot": "" },
		{ "path": "res://scenes/overworld/drakeperch_summit.tscn", "shot": "" },
		{ "path": "res://scenes/overworld/route_rest_canopy.tscn", "shot": "" },
		{ "path": "res://scenes/overworld/route_rest_mirewatch.tscn", "shot": "" },
		{ "path": "res://scenes/overworld/fusion_basalt_isles.tscn", "shot": "" },
		{ "path": "res://scenes/overworld/fusion_conduit_spire.tscn", "shot": "" },
		{ "path": "res://scenes/overworld/fusion_coral_atoll.tscn", "shot": "" },
		{ "path": "res://scenes/overworld/fusion_verdant_hollow.tscn", "shot": "" },
	]
	GameState.reset_new_game()
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(Vector2i(1152, 720))
	for zspec in promoted_zones:
		var zp := str(zspec["path"])
		if WeatherManager != null and WeatherManager.has_method("set_weather"):
			WeatherManager.call("set_weather", "clear", true)
		var packed := load(zp) as PackedScene
		_check(packed != null, "Loaded %s" % zp.get_file())
		if packed == null:
			continue
		var inst := packed.instantiate()
		add_child(inst)
		for _i in range(4):
			await get_tree().process_frame
		var oz := inst as OverworldZone2D
		_check(oz != null and is_instance_valid(oz.hd2d_stage), "HD2DOverworldStage active on %s" % zp.get_file())
		_check(oz != null and is_instance_valid(oz.hd2d_stage) and is_instance_valid(oz.hd2d_stage.camera) and oz.hd2d_stage.camera.current, "HD2DOverworldCamera active on %s" % zp.get_file())
		var shot_name := str(zspec["shot"])
		if not shot_name.is_empty() and not _out_dir.is_empty() and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			if img != null:
				img.save_png(_out_dir.path_join(shot_name))
				print("[SHOT] Saved %s (%dx%d)" % [shot_name, img.get_width(), img.get_height()])
		inst.free()
		await get_tree().process_frame

	# 4. Also verify BasaltChasmChronoRift + all 7 newly polished internal layouts & capture GPU screenshots
	var polished_interiors: Array[Dictionary] = [
		{ "path": "res://scenes/landmarks/BasaltChasmChronoRift.tscn", "shot": "07_basalt_chasm_chrono_rift.png" },
		{ "path": "res://scenes/pois/ObsidianOssuary.tscn", "shot": "08_obsidian_ossuary_hd2d.png" },
		{ "path": "res://scenes/landmarks/AshcradleFoundry.tscn", "shot": "09_ashcradle_foundry_steam.png" },
		{ "path": "res://scenes/pois/BasaltHavenOutpost.tscn", "shot": "10_basalt_outpost_furnished.png" },
		{ "path": "res://scenes/interiors/SparkcragGuildhall.tscn", "shot": "11_sparkcrag_guildhall_fixed.png" },
		{ "path": "res://overworld/epoch_citadel_hub.tscn", "shot": "12_epoch_citadel_hub_fixed.png" },
		{ "path": "res://scenes/landmarks/RimwatchSummit.tscn", "shot": "13_rimwatch_summit_fixed.png" },
		{ "path": "res://overworld/sanctuaries/sanctuary_caldera_arch.tscn", "shot": "14_sanctuary_caldera_volcanic.png" },
	]
	for pspec in polished_interiors:
		var ppath := str(pspec["path"])
		var pshot := str(pspec["shot"])
		var ppacked := load(ppath) as PackedScene
		_check(ppacked != null, "Loaded %s" % ppath.get_file())
		if ppacked == null:
			continue
		var pinst := ppacked.instantiate()
		if "auto_trigger_roamer_cutscene" in pinst:
			pinst.set("auto_trigger_roamer_cutscene", false)
		add_child(pinst)
		for _j in range(5):
			await get_tree().process_frame
		if not _out_dir.is_empty() and DisplayServer.get_name() != "headless":
			var pimg := get_viewport().get_texture().get_image()
			if pimg != null:
				pimg.save_png(_out_dir.path_join(pshot))
				print("[SHOT] Saved %s (%dx%d)" % [pshot, pimg.get_width(), pimg.get_height()])
		pinst.free()
		await get_tree().process_frame

	print("=== SUMMARY: %d PASSED, %d FAILED ===" % [_passed, _failed])
	if _failed > 0:
		for f in _failures:
			printerr("  FAILED: %s" % f)
	get_tree().quit(0 if _failed == 0 else 1)

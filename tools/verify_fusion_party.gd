extends Node

# Use an isolated user directory when running this integration scene.
var failures := 0
var selected_pixels := 0
var selected_key := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("run")

func check(ok: bool, label: String) -> bool:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1
	return ok

func tick(frames := 3) -> void:
	for i in frames:
		await get_tree().process_frame

func tap(key: Key) -> void:
	for press in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = press
		Input.parse_input_event(event)
		await tick(2)

func click(control: Control) -> void:
	if not check(is_instance_valid(control) and control.is_visible_in_tree(), "clickable control"):
		return
	var pos := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	get_viewport().push_input(motion, true)
	await tick()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = pos
		event.global_position = pos
		event.pressed = pressed
		get_viewport().push_input(event, true)
		await tick()

func pixels(tex: Texture2D) -> int:
	return hash(tex.get_image().get_data()) if tex else 0

func snap(file: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://.godot/" + file + ".png")

func picker(box: bool) -> void:
	var popup := CreatureSummaryPopup.new()
	var slot := 1 if box else 0
	popup.setup(slot, null, box)
	add_child(popup)
	await tick(6)
	var pool: Array = GameState.storage_box if box else GameState.party
	var original: String = pool[slot].get("selected_sprite_key", "")
	if box:
		await click(popup.find_child("ChangeSpriteButton", true, false))
	else:
		await tap(KEY_S)
	var strip := popup._active_gallery
	if not check(is_instance_valid(strip), "open gallery, box=%s" % box):
		await snap("gallery_error")
		popup.queue_free()
		await tick()
		return
	await tap(KEY_RIGHT)
	check(strip.get_selected_index() == 1, "keyboard next")
	await tap(KEY_ESCAPE)
	check(not is_instance_valid(popup._active_gallery) and pool[slot].get("selected_sprite_key", "") == original, "cancel leaves creature unchanged")
	await tap(KEY_S)
	strip = popup._active_gallery
	if not check(is_instance_valid(strip), "reopen"):
		popup.queue_free()
		await tick()
		return
	if box:
		for button in strip.find_children("*", "Button", true, false):
			if button.text == ">":
				await click(button)
	else:
		await tap(KEY_LEFT)
	check(strip.get_selected_index() == strip.get_options().size() - 1, "wrap or click")
	var key: String = strip.get_selected_option().key
	var art := pixels(strip._curr_sprite.texture)
	await snap("picker_box" if box else "picker_party")
	if box:
		await click(strip._default_btn)
		check(GameState.get_preferred_species_sprite(pool[slot].species_id) == key, "set species default")
	else:
		selected_pixels = art
		selected_key = key
		await tap(KEY_ENTER)
	check(pool[slot].get("selected_sprite_key", "") == key, "choice applied to correct slot " + key)
	check(pixels(popup._active_sprite_rect.texture) == art and art != 0, "summary uses selected texture")
	await tap(KEY_S)
	if check(is_instance_valid(popup._active_gallery), "reopen selected option"):
		check(popup._active_gallery.get_selected_option().key == key, "cursor pinned")
		await tap(KEY_ESCAPE)
	popup.queue_free()
	await tick()

func battle(style: String, expect_triple: bool = true) -> void:
	TrainerSettings.set_battle_style(style, false)
	TrainerSettings.set_difficulty_mode("STANDARD", false)
	TrainerSettings.set_auto_attacks_enabled(false, false)
	TrainerSettings.set_auto_guard_enabled(false, false)
	GameState.set_flag("battle_tutorial_complete", true, false)
	GameState.set_flag("battle_tutorial_completed", true, false)
	GameState.defer_post_battle_popups = true
	GameState.pending_battle_context = {"mode":"wild", "encounter":GameState.create_creature("cycylo", 44)}
	var a := load("res://scenes/arena_battle.tscn").instantiate() as ArenaBattleScene
	a.show_level_up_ui = false
	a.perform_exit_scene_change = false
	a.blackout_perform_scene_change = false
	a.enable_stun_to_catch = false
	add_child(a)
	await tick(8)
	if is_instance_valid(a.classic_turn_controller):
		a.classic_turn_controller.instant_turn_pacing = true
	await tick(145)
	var b := a.player_battler
	check(b.is_triple_fused == expect_triple and b.is_player and b.party_index == 0, style + " deployed lead")
	b.boss_hp_segments = 3
	check(b.boss_hp_segments == 1, style + " single HP bar even after boss metadata")
	var fighter := a.pb_engine.get_focused_player_fighter()
	if check(is_instance_valid(fighter) and is_instance_valid(fighter.billboard), style + " field fighter"):
		check(pixels(fighter.billboard.sprite.texture) == selected_pixels, style + " 3D artwork")
		check(fighter.billboard.sprite.flip_h == (b.species_id != "kindlony"), style + " faces opponent")
	var old_hp := b.hp
	b.apply_residual_damage(9)
	check(b.hp == old_hp - 9, style + " single damage pool")
	check(pixels(a._resolve_battler_texture(b)) == selected_pixels, style + " battle resolver")
	check(pixels(a.player_animator._static_sprite.texture) == selected_pixels, style + " on-screen texture")
	if style == "realtime":
		check(not a.pb_engine.auto_attacks_enabled and not a.pb_engine.auto_guard_enabled, "manual controls")
	await tick(24)
	await snap(("triple_" if expect_triple else "lead_" + b.species_id + "_") + style)
	var before := a.enemy_battler.hp
	var move_index := 0
	var power := -1
	for i in b.moves.size():
		if b.moves[i].power > power:
			power = b.moves[i].power
			move_index = i
	for attempt in 15:
		if a._battle_over or a.enemy_battler.hp < before:
			break
		if style == "turn_based" and a.classic_turn_controller.menu_state == ClassicTurnBattleController.MenuState.MAIN:
			await tap(KEY_1)
		await tap((KEY_1 + move_index) as Key)
		await tick(35)
	check(a.enemy_battler.hp < before, style + " player attack %s -> %s" % [before, a.enemy_battler.hp])
	a.queue_free()
	get_tree().paused = false
	await tick(5)

func crucible(reverse: bool, species: Array) -> void:
	GameState.party.clear()
	for id in species:
		GameState.party.append(GameState.create_creature(id, 55))
	var head: Dictionary = GameState.party[int(reverse)]
	var body: Dictionary = GameState.party[int(not reverse)]
	var pref := "%s.%s" % [head.species_id, body.species_id]
	GameState.set_preferred_species_sprite(pref, "procedural_badass")
	var cruc := FuseCruciblePopup.new()
	add_child(cruc)
	cruc.set_pair_indices(0,1)
	await tick(8)
	if reverse:
		await click(cruc._rev_sprite)
	else:
		await tap(KEY_S)
	var strip := cruc._active_gallery
	if not check(is_instance_valid(strip), "dual picker " + pref):
		await snap("crucible_error")
		cruc.queue_free()
		await tick()
		return
	await tap(KEY_RIGHT)
	var key: String = strip.get_selected_option().key
	var expected := pixels(strip._curr_sprite.texture)
	await tap(KEY_ENTER)
	if reverse:
		await click(cruc._rev_art_badge_lbl)
	else:
		await tap(KEY_B)
	check(cruc._inherit_body[int(reverse)], "selected second ability " + pref)
	await snap("crucible_" + str(reverse))
	var frame: Control = cruc.find_child("FuseCrucibleOuterFrame", true, false)
	check(frame.get_global_rect().end.y <= get_viewport().get_visible_rect().size.y, "Crucible fits viewport")
	check(pixels(cruc._rev_sprite.texture if reverse else cruc._fwd_sprite.texture) == expected, "correct preview " + pref)
	var result := cruc.confirm_fusion(reverse)
	if check(result.ok, "confirm " + pref):
		var member: Dictionary = GameState.party[0]
		check(member.ability == body.ability, "inherit " + str(body.ability))
		check(member.selected_sprite_key == key, "explicit selection overrides favorite " + key)
		var rect := TextureRect.new()
		FusionSpriteBuilder.apply_creature_visual(rect, member)
		check(pixels(rect.texture) == expected, "fusion matches picker " + pref)
		rect.free()
	cruc.queue_free()
	await tick()

func dex_picker() -> void:
	GameState.mark_species_caught("pyrodon")
	var dex := PaleodexPopup.new()
	add_child(dex)
	await tick()
	dex._select_species("pyrodon", false)
	await tick()
	await tap(KEY_S)
	if check(is_instance_valid(dex._active_gallery), "Paleodex sprite picker"):
		await click(dex._active_gallery._next_sprite)
		var art := pixels(dex._active_gallery._curr_sprite.texture)
		await tap(KEY_ENTER)
		check(GameState.get_preferred_species_sprite("pyrodon") == "base:myth", "thumbnail selects tribute")
		check(pixels(dex._detail_sprite.texture) == art, "Paleodex preview")
		check(GameState.create_creature("pyrodon", 55).selected_sprite_key == "base:myth", "new member inherits Dex choice")
	dex.queue_free()
	await tick()

func shiny_leads() -> void:
	GameState.reset_for_new_game(false)
	for which in ["single","dual","import"]:
		GameState.party.clear()
		for id in (["kindlony"] if which=="single" else (["finnyx","pyrodon"] if which=="dual" else ["eevee","pikachu"])):
			GameState.party.append(GameState.create_creature(id, 65))
		if which != "single":
			GameState.fuse_party_members(0,1,"badass",0,false)
		var mon: Dictionary = GameState.party[0]
		mon.is_shiny = true
		mon.moves = ["tackle"]
		var options := FusionSpriteBuilder.get_available_sprites(mon)
		var opt := options[1] if which == "import" else options.back() as Dictionary
		var r := TextureRect.new()
		FusionSpriteBuilder.apply_sprite_option(r, mon, opt)
		selected_pixels = pixels(r.texture)
		var ic := pixels(FusionSpriteBuilder.normalize_full_body_icon_texture(r.texture))
		GameState.set_party_member_sprite(0,opt.key)
		FusionSpriteBuilder.apply_creature_icon(r,mon)
		check(ic == pixels(r.texture), which + " icon " + str(opt.key))
		r.free()
		var path := "user://test_lead.json"
		GameState.save_game(path)
		for style in ["turn_based","realtime"]:
			GameState.load_game(path)
			await battle(style, false)

func run() -> void:
	GameState.reset_for_new_game(false)
	await dex_picker()
	await crucible(false, ["kindlony","finnyx"])
	await crucible(true, ["kindlony","finnyx"])
	await crucible(true, ["eevee","pikachu"])
	GameState.party.clear()
	GameState.storage_box.clear()
	var trio := TriCoreRegistry.get_trio_by_id("mesozoic_starters_apex")
	var fid := TriCoreRegistry.resolve_triple_fusion_id(trio.species)
	GameState.defeated_triple_bosses[fid] = true
	GameState.completed_quests.append("guardian_" + fid)
	for id in trio.species:
		GameState.party.append(GameState.create_creature(id, 65))
	GameState.set_flag(StoryFlags.TRICORE_SPLICER_UNLOCKED, true, false)
	var cruc := FuseCruciblePopup.new()
	add_child(cruc)
	cruc.set_mode("tricore")
	cruc.set_tricore_indices(0,1,2)
	await tick(6)
	await snap("crucible_triple")
	await tap(KEY_S)
	if check(is_instance_valid(cruc._active_gallery), "triple picker"):
		await tap(KEY_RIGHT)
		var art := pixels(cruc._active_gallery._curr_sprite.texture)
		await tap(KEY_ENTER)
		check(pixels(cruc._tri_sprite.texture) == art, "triple preview matches picker")
		await tap(KEY_S)
		await tap(KEY_LEFT)
		await tap(KEY_ENTER)
	var res := cruc.confirm_triple_fusion(false)
	cruc.queue_free()
	await tick()
	if not check(res.ok and GameState.party.size() == 1, "three parents fused into one party slot"):
		get_tree().quit(1)
		return
	GameState.storage_box.append(GameState.create_creature("tidalyx", 65))
	GameState.storage_box.append(GameState.create_creature("kindlony", 26))
	await picker(true)
	check(str(GameState.party[0].get("selected_sprite_key","")) == "triple:0", "box choice kept party intact")
	await picker(false)
	var save := "user://test_fusion_picker.json"
	check(GameState.save_game(save), "save")
	GameState.party.clear()
	GameState.storage_box.clear()
	check(GameState.load_game(save), "reload")
	check(GameState.party.size() == 1 and GameState.party[0].selected_sprite_key == selected_key, "party choice persisted")
	check(GameState.storage_box.size() == 2 and GameState.storage_box[1].selected_sprite_key == "base:myth", "storage choice persisted")
	for style in ["realtime", "turn_based"]:
		GameState.load_game(save)
		await battle(style)
	await shiny_leads()
	print("PICKER COMPLETE failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)

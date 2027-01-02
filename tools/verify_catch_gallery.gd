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

func snap(file: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://.godot/" + file + ".png")

func catch_one(box: bool, cancel: bool) -> void:
	var meta := GameState.add_caught_creature(GameState.create_creature("pikachu",12),false)
	var mon: Dictionary = meta.member
	check(meta.destination == ("storage_box" if box else "party"),"catch destination")
	var original := str(mon.get("selected_sprite_key",""))
	var ui := PaleodexNewEntryUI.new()
	ui.configure(mon,meta.destination,meta.was_new_species)
	ui.offer_sprite = true
	add_child(ui)
	await tick()
	if ui.get_stage() == "entry":
		ui.advance_from_entry()
	if not cancel:
		ui.open_nickname_editor()
		ui.commit_nickname("Copper")
	else:
		ui.decline_nickname()
	await tick()
	if not check(is_instance_valid(ui.gallery),"sprite prompt"):
		return
	var gal := ui.gallery
	for i in gal.get_options().size():
		await tap(KEY_RIGHT)
		if gal.get_selected_option().key.begins_with("pack:"):
			break
	var choice: String = gal.get_selected_option().key
	check(choice.begins_with("pack:"),"new pack choice " + choice)
	await snap("catch106")
	await tap(KEY_ESCAPE if cancel else KEY_ENTER)
	await tick()
	check(not is_instance_valid(ui),"returned to capture flow")
	check(mon.selected_sprite_key == (original if cancel else choice),"individual " + choice)
	if not cancel:
		check(mon.nickname == "Copper","nickname preserved")
	check(GameState.get_preferred_species_sprite("pikachu").is_empty(),"left other Pikachu alone")

func run() -> void:
	GameState.reset_for_new_game(false)
	GameState.party.clear()
	GameState.storage_box.clear()
	await catch_one(false,false)
	while GameState.party.size() < 6:
		GameState.add_caught_creature(GameState.create_creature("kindlony",5),false)
	await catch_one(true,false)
	await catch_one(true,true)
	var dex := PaleodexPopup.new()
	add_child(dex)
	await tick()
	dex._select_species("pikachu",false)
	await tick()
	var strip := dex.open_sprite_gallery()
	await tick()
	await tap(KEY_TAB)
	await tap(KEY_TAB)
	check(strip._target_index == 1,"Dex targets first boxed Pikachu")
	await tap(KEY_RIGHT)
	await snap("owned106")
	var desired: String = strip.get_selected_option().key
	await tap(KEY_ENTER)
	await tick()
	check(GameState.storage_box[0].selected_sprite_key == desired and GameState.party[0].selected_sprite_key != desired,"Dex edit applies to box only")
	dex.queue_free()
	await tick()
	GameState.save_game()
	GameState.load_game()
	check(GameState.storage_box[0].selected_sprite_key == desired and GameState.party[0].selected_sprite_key.begins_with("pack:"),"save round trip")
	print("CATCH ",failures," failures")
	get_tree().quit(1 if failures else 0)

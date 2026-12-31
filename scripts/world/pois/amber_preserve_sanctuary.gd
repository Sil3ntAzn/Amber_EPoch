class_name AmberPreserveSanctuary
extends LandmarkStageBase

## Amber Preserve Sanctuary — Regional Paleodex Completion Clearing
## (res://scenes/pois/AmberPreserveSanctuary.tscn).
## Unlocked via the Basalt Haven Harbor Boatman once `GameState.is_regional_paleodex_complete()`.
## Houses the static black-scaled Shiny Haxorus (`BILLBOARD_FIXED_Y`, `TEXTURE_FILTER_NEAREST`),
## visible while `not GameState.shiny_haxorus_resolved`.

signal shiny_haxorus_triggered(payload: Dictionary)

var haxorus_sprite: Sprite3D = null
var haxorus_area: Area3D = null
var haxorus_light: OmniLight3D = null
var boatman_sprite: Sprite3D = null
var _busy: bool = false
var _last_toast: String = ""


func _ready() -> void:
	landmark_id = "amber_preserve_sanctuary"
	landmark_title = "AMBER PRESERVE SANCTUARY"
	landmark_subtitle = "SECLUDED PALEODEX CLEARING"
	super._ready()
	if GameState != null and not GameState.homage_event_resolved.is_connected(_on_homage_resolved):
		GameState.homage_event_resolved.connect(_on_homage_resolved)
	refresh_haxorus_state()
	var resolved_now := GameState != null and GameState.shiny_haxorus_resolved
	add_action_hint_bar("[E] SPEAK WITH BOATMAN  ·  [ESC] RETURN TO SHORE" if resolved_now else "[E] APPROACH GUARDIAN  ·  [ESC] RETURN TO SHORE")


func _exit_tree() -> void:
	if GameState != null and GameState.homage_event_resolved.is_connected(_on_homage_resolved):
		GameState.homage_event_resolved.disconnect(_on_homage_resolved)
	super._exit_tree()


func _on_homage_resolved(event_id: String, _outcome: String, _summary: Dictionary) -> void:
	if event_id == "shiny_haxorus":
		refresh_haxorus_state()
	var resolved_now := GameState != null and GameState.shiny_haxorus_resolved
	add_action_hint_bar("[E] SPEAK WITH BOATMAN  ·  [ESC] RETURN TO SHORE" if resolved_now else "[E] APPROACH GUARDIAN  ·  [ESC] RETURN TO SHORE")


func _get_default_camera_pose() -> Dictionary:
	return { "pos": Vector3(0.0, 5.4, 9.2), "rot": Vector3(-24.0, 0.0, 0.0), "fov": 38.0 }


func _get_default_env_colors() -> Dictionary:
	return {
		"bg": Color("#13261E"),
		"ambient": Color("#547858"),
		"ambient_energy": 0.96,
		"sun_color": Color("#FFE6A4"),
		"sun_energy": 1.44,
		"sun_rot": Vector3(-36.0, -28.0, 0.0),
		"fog_enabled": true,
		"fog_color": Color("#1C3828"),
		"fog_density": 0.011,
		"glow_intensity": 0.62,
	}


func _build_landmark_geometry() -> void:
	## Lush Overworld-grade HD-2D Prehistoric Clearing (zero cone/cylinder placeholder trees!).
	var grass_mat := make_px_mat("res://assets/tiles/bw2/lush_grass_hd2d.png", Color("#6C9458"), Vector3(11.0, 9.5, 1.0), 0.90)
	var stone_mat := make_px_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#948E7E"), Vector3(3.0, 3.0, 1.0), 0.84)
	var path_mat := make_px_mat("res://assets/tiles/bw2/mossy_cobble_hd2d.png", Color("#A4947A"), Vector3(3.0, 5.0, 1.0), 0.90)

	# 1. Lush Ancient Forest Clearing, Stone Path & Contoured Amber Spring (with Lily Pads & Reeds!)
	add_plane(stage_root, Vector2(26.0, 22.0), Vector3(0.0, 0.0, -1.5), grass_mat)
	add_box(stage_root, Vector3(2.8, 0.04, 6.2), Vector3(0.0, 0.02, 1.6), path_mat, Vector3.ZERO, false)
	HD2DEnvironment.build_water_plane(stage_root, Vector2(6.6, 4.2), Vector3(4.9, 0.024, 2.7), Vector2(3.5, 2.5))
	stage_root.add_child(HD2DEnvironment.build_sloped_pebble_bank(Vector3(1.85, 0.0, 2.7), 3.6, 90.0, 0))
	stage_root.add_child(HD2DEnvironment.build_lily_pad_sprite(Vector3(3.8, 0.04, 2.3), true, 1.1))
	stage_root.add_child(HD2DEnvironment.build_lily_pad_sprite(Vector3(5.6, 0.04, 3.1), false, 0.95))
	stage_root.add_child(HD2DEnvironment.build_shore_reeds(Vector3(2.15, 0.0, 1.25), 1.05, 0))
	stage_root.add_child(HD2DEnvironment.build_shore_reeds(Vector3(2.25, 0.0, 3.85), 0.95, 1))
	# Central mossy stone shrine dais for Shiny Haxorus
	add_cyl(stage_root, 2.35, 2.65, 0.28, 24, Vector3(0.0, 0.14, -2.2), stone_mat)
	add_cyl(stage_root, 1.85, 1.95, 0.16, 24, Vector3(0.0, 0.34, -2.2), stone_mat)

	# 2. Handcrafted HD2D Prehistoric Pines, Cycad Palms, Mossy Boulders, Amber Crystals & Ferns!
	var fern_tex := HD2DEnvironment.load_pixel_tex("res://assets/props/mesozoic_fern.png")
	for side: float in [-1.0, 1.0]:
		for i in range(4):
			var tx := side * (4.6 + float(i % 2) * 1.4)
			var tz := 2.4 - float(i) * 2.4
			var style := "cycad" if i % 2 == 0 else "pine"
			stage_root.add_child(HD2DEnvironment.build_hd2d_tree(style, Vector3(tx, 0.0, tz), 1.05 + float(i % 2) * 0.18, i))
			if fern_tex != null:
				add_pixel_prop_sprite(stage_root, fern_tex, Vector3(tx - side * 1.15, 0.0, tz + 0.55), 0.92)
		stage_root.add_child(HD2DEnvironment.build_mossy_basalt_boulder(Vector3(side * 3.55, 0.0, -3.6), 1.15, 0 if side < 0.0 else 1))
		stage_root.add_child(HD2DEnvironment.build_amber_crystal_cluster(Vector3(side * 2.55, 0.0, -2.1), 0.88, true))
		stage_root.add_child(HD2DEnvironment.build_flower_bed(Vector3(side * 2.4, 0.02, 0.6), Vector2(1.8, 0.9)))
	# Lush background forest treeline behind the Haxorus dais so horizon stays enclosed woodland
	for bx: float in [-3.4, -1.1, 1.1, 3.4]:
		stage_root.add_child(HD2DEnvironment.build_hd2d_tree("pine", Vector3(bx, 0.0, -5.6), 1.18, int(absf(bx * 2.0))))

	# 3. Sunbeam shaft onto the sanctuary clearing
	stage_root.add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(0.0, 3.6, -2.2), 2.4, 6.2, Vector3(14.0, 0.0, -6.0), Color("#FFE28A"), 0.14))

	# 4. Player, Return Boatman (on dry cobblestone bank beside the spring!), and Static Black-Scaled Shiny Haxorus!
	spawn_player_at(Vector3(0.0, 0.0, 2.8), 3)
	boatman_sprite = spawn_character_3d("angler", Vector3(1.25, 0.0, 3.15), 0, 1.48)
	boatman_sprite.name = "SanctuaryBoatmanReturn"

	haxorus_sprite = spawn_creature_3d("haxorus", Vector3(0.0, 0.42, -2.2), 2.35, true, false, 0.05)
	haxorus_sprite.name = "StaticShinyHaxorus"
	haxorus_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	haxorus_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var black_hax := ShinyVisuals.load_dedicated_shiny_texture("haxorus")
	if black_hax != null:
		haxorus_sprite.texture = black_hax
	haxorus_light = add_omni(stage_root, Vector3(0.0, 1.75, -1.8), Color("#FF5252"), 1.9, 6.5)

	haxorus_area = Area3D.new()
	haxorus_area.name = "ShinyHaxorusTriggerArea"
	haxorus_area.position = Vector3(0.0, 0.85, -2.2)
	var hcol := CollisionShape3D.new()
	var hshp := SphereShape3D.new()
	hshp.radius = 1.65
	hcol.shape = hshp
	haxorus_area.add_child(hcol)
	stage_root.add_child(haxorus_area)


func refresh_haxorus_state() -> void:
	var active := GameState == null or not GameState.shiny_haxorus_resolved
	if is_instance_valid(haxorus_sprite):
		haxorus_sprite.visible = active
	if is_instance_valid(haxorus_light):
		haxorus_light.visible = active
	if is_instance_valid(haxorus_area):
		haxorus_area.set_deferred("monitoring", active)
		haxorus_area.set_deferred("monitorable", active)


func interact_shiny_haxorus(do_scene_change: bool = false) -> Dictionary:
	if _busy or (GameState != null and GameState.shiny_haxorus_resolved):
		return { "ok": false, "reason": "already_resolved" }
	_busy = true
	ClassicHomagePayloads.play_official_cry("haxorus")
	spawn_shiny_starburst_at(Vector3(0.0, 1.45, -2.1), 1.15, true)
	_last_toast = "✦ A fierce obsidian-scaled Shiny Haxorus flares its crimson tusks!"
	if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
		HUDToastManager.show_toast(_last_toast)
	show_bronze_dialogue(
		"SHINY HAXORUS",
		"[AMBER PRESERVE SANCTUARY]",
		"GYAAARGH!! The obsidian-scaled guardian of the Preserve steps forward to test the scholar who completed the Paleodex!",
		haxorus_sprite.texture if is_instance_valid(haxorus_sprite) else null,
		true
	)
	var payload := ClassicHomagePayloads.build_shiny_haxorus_payload()
	shiny_haxorus_triggered.emit(payload)
	launch_landmark_battle(payload, do_scene_change)
	_busy = false
	return { "ok": true, "payload": payload }


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_dialogue_layer):
		super._unhandled_input(event)
		return
	if input_locked or _busy:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return_to_overworld_zone("res://scenes/overworld/tideglass_cove.tscn")
		return
	var pressed := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
	if not pressed and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_E:
			pressed = true
	if pressed:
		get_viewport().set_input_as_handled()
		if not GameState.is_regional_paleodex_complete():
			show_bronze_dialogue("HARBOR BOATMAN", "[PRESERVE]", "Come back with a complete regional Paleodex. We only let experienced trackers near those tusks.")
		elif not GameState.shiny_haxorus_resolved:
			interact_shiny_haxorus(perform_scene_change or DisplayServer.get_name() != "headless")
		else:
			show_bronze_dialogue("HARBOR BOATMAN", "[RETURN SKIFF]", "The obsidian Shiny Haxorus is already yours! Press [ESC] anytime to return to shore.")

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
	landmark_subtitle = "PALEODEX COMPLETION CLEARING · SHINY HAXORUS"
	super._ready()
	if GameState != null and not GameState.homage_event_resolved.is_connected(_on_homage_resolved):
		GameState.homage_event_resolved.connect(_on_homage_resolved)
	refresh_haxorus_state()


func _exit_tree() -> void:
	if GameState != null and GameState.homage_event_resolved.is_connected(_on_homage_resolved):
		GameState.homage_event_resolved.disconnect(_on_homage_resolved)
	super._exit_tree()


func _on_homage_resolved(event_id: String, _outcome: String, _summary: Dictionary) -> void:
	if event_id == "shiny_haxorus":
		refresh_haxorus_state()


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
	var grass_mat := make_px_mat("res://assets/tiles/grass_bw2.png", Color("#3C7242"), Vector3(9.0, 9.0, 1.0), 0.90)
	var stone_mat := make_px_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#8A8476"), Vector3(3.0, 3.0, 1.0), 0.84)
	var bark_mat := make_px_mat("", Color("#4A3424"), Vector3.ONE, 0.92)
	var leaf_mat := make_px_mat("", Color("#2E6436"), Vector3.ONE, 0.86)
	var amber_mat := make_px_mat("", Color("#FFB830"), Vector3.ONE, 0.25, Color("#F4A236"), 1.65)
	var water_mat := make_px_mat("res://assets/tiles/water_bw2.png", Color("#2A7EA0"), Vector3(5.0, 5.0, 1.0), 0.22)

	# 1. Lush Ancient Forest Clearing & Tranquil Amber Spring
	add_plane(stage_root, Vector2(26.0, 22.0), Vector3(0.0, 0.0, -1.5), grass_mat)
	add_plane(stage_root, Vector2(7.0, 4.5), Vector3(4.8, 0.02, 2.8), water_mat)
	# Central mossy stone shrine dais for Shiny Haxorus
	add_cyl(stage_root, 2.35, 2.65, 0.28, 24, Vector3(0.0, 0.14, -2.2), stone_mat)
	add_cyl(stage_root, 1.85, 1.95, 0.16, 24, Vector3(0.0, 0.34, -2.2), stone_mat)

	# 2. Towering Ancient Amber-Resin Cycad Pines framing the clearing
	for side: float in [-1.0, 1.0]:
		for i in range(4):
			var tx := side * (4.6 + float(i % 2) * 1.4)
			var tz := 2.4 - float(i) * 2.4
			add_cyl(stage_root, 0.36, 0.50, 4.2, 8, Vector3(tx, 2.1, tz), bark_mat)
			add_cyl(stage_root, 0.25, 1.85, 2.2, 8, Vector3(tx, 4.3, tz), leaf_mat)
			add_cyl(stage_root, 0.15, 1.35, 1.7, 8, Vector3(tx, 5.6, tz), leaf_mat)
		# Golden amber crystals flanking the shrine
		add_box(stage_root, Vector3(0.38, 1.05, 0.38), Vector3(side * 2.55, 0.52, -2.1), amber_mat, Vector3(8.0, side * 24.0, side * -12.0))
		add_omni(stage_root, Vector3(side * 2.6, 1.35, -1.9), Color("#FFCE54"), 1.65, 6.8)

	# 3. Sunbeam shaft onto the sanctuary clearing
	var ray_mat := StandardMaterial3D.new()
	ray_mat.albedo_color = Color(1.0, 0.90, 0.56, 0.11)
	ray_mat.emission_enabled = true
	ray_mat.emission = Color("#FFE082")
	ray_mat.emission_energy_multiplier = 0.75
	ray_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ray_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	add_cyl(stage_root, 1.45, 2.55, 8.8, 16, Vector3(0.0, 4.2, -2.2), ray_mat, Vector3(0.0, 0.0, -5.0), false)

	# 4. Player, Return Boatman, and Static Black-Scaled Shiny Haxorus!
	spawn_player_at(Vector3(0.0, 0.0, 2.8), 3)
	boatman_sprite = spawn_character_3d("angler", Vector3(2.8, 0.0, 3.2), 0, 1.48)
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
		haxorus_area.monitoring = active
		haxorus_area.monitorable = active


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
	if input_locked or _busy:
		return
	var pressed := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
	if not pressed and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_E:
			pressed = true
	if pressed and (GameState == null or not GameState.shiny_haxorus_resolved):
		get_viewport().set_input_as_handled()
		interact_shiny_haxorus(perform_scene_change)

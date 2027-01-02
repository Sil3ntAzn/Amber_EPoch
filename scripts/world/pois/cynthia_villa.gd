class_name CynthiaVilla
extends LandmarkStageBase

## Nautilus Seaside Villa — Champion Cynthia Ambush Diorama (Undella-Inspired)
## (res://scripts/world/pois/cynthia_villa.gd)
##
## Stepping through the sunlit villa doors immediately triggers Champion Cynthia's
## piano encounter theme (is_ambush_on_enter = true) and presents her carved
## aged-bronze first-visit choice box ("Accept Challenge" / "Back away slowly...").
## Strictly enforces TEXTURE_FILTER_NEAREST and ZERO DOF blur.

var cynthia_npc: SuperbossNPC = null
var piano_root: Node3D = null
var _sunbeam_nodes: Array[MeshInstance3D] = []


func _init() -> void:
	landmark_id = "cynthia_villa"
	landmark_title = "NAUTILUS SEASIDE VILLA"
	landmark_subtitle = "PARLOR · CHAMPION CYNTHIA"


func _get_default_camera_pose() -> Dictionary:
	return {
		"pos": Vector3(0.0, 5.0, 8.6),
		"rot": Vector3(-24.0, 0.0, 0.0),
		"fov": 35.0,
	}


func _get_default_env_colors() -> Dictionary:
	return {
		"bg": Color("#261E18"),
		"ambient": Color("#75634D"),
		"ambient_energy": 0.78,
		"sun_color": Color("#FFE0AE"),
		"sun_energy": 1.15,
		"sun_rot": Vector3(-34.0, -24.0, 0.0),
		"fog_enabled": false,
		"fog_color": Color("#2B231C"),
		"fog_density": 0.0,
		"glow_intensity": 0.25,
	}


func _build_landmark_geometry() -> void:
	var floor_tex := _make_parquet_floor_texture()
	var rug_tex := _make_villa_rug_texture()
	var wall_tex := _make_plaster_wall_texture()
	var ocean_tex := _make_coastal_window_texture()

	var floor_mat := _mat_from_tex(floor_tex, Color.WHITE, Vector3(4.0, 3.0, 1.0), 0.72)
	var wall_mat := _mat_from_tex(wall_tex, Color.WHITE, Vector3(3.0, 1.4, 1.0), 0.88)
	var wood_dark := make_pixel_preset_mat("wood_plank_grain", Color("#5A3B28"), Vector3(1.6, 1.2, 1.0), false, Color(0, 0, 0, 0), 0.0, true)
	var wood_trim := make_pixel_preset_mat("wood_plank_grain", Color("#8C5D3B"), Vector3(1.8, 1.2, 1.0), false, Color(0, 0, 0, 0), 0.0, true)
	var brass_mat := make_pixel_preset_mat("bronze_riveted_band", Color("#D8AE68"), Vector3(1.4, 1.0, 1.0), true)
	var ebony_mat := make_px_mat("", Color("#1B191E"), Vector3.ONE, 0.28, Color(0, 0, 0, 0), 0.0, 0.25)
	var ivory_mat := make_px_mat("", Color("#F6EFE0"), Vector3.ONE, 0.45)

	# 1. Sunlit parquet parlor floor + warm Persian carpet
	add_plane(stage_root, Vector2(13.0, 10.0), Vector3(0.0, 0.0, 0.0), floor_mat)
	var rug_mat := _mat_from_tex(rug_tex, Color.WHITE, Vector3.ONE, 0.92)
	add_plane(stage_root, Vector2(5.6, 3.8), Vector3(0.0, 0.015, 0.4), rug_mat)

	# 2. Back wall & side walls with dark cedar wainscoting and pilasters
	add_box(stage_root, Vector3(13.0, 4.6, 0.4), Vector3(0.0, 2.3, -3.4), wall_mat)
	add_box(stage_root, Vector3(13.0, 1.15, 0.46), Vector3(0.0, 0.58, -3.36), wood_dark)
	add_box(stage_root, Vector3(13.0, 0.14, 0.52), Vector3(0.0, 1.18, -3.34), wood_trim)
	add_box(stage_root, Vector3(0.4, 4.6, 10.0), Vector3(-6.3, 2.3, 1.4), wall_mat)
	add_box(stage_root, Vector3(0.4, 4.6, 10.0), Vector3(6.3, 2.3, 1.4), wall_mat)
	add_box(stage_root, Vector3(0.46, 1.15, 10.0), Vector3(-6.26, 0.58, 1.4), wood_dark)
	add_box(stage_root, Vector3(0.46, 1.15, 10.0), Vector3(6.26, 0.58, 1.4), wood_dark)
	# Timber structural columns along back wall
	for px in [-5.4, -1.6, 1.6, 5.4]:
		add_box(stage_root, Vector3(0.32, 4.5, 0.34), Vector3(px, 2.25, -3.12), wood_dark)

	# 3. Twin coastal arched windows overlooking sparkling turquoise Nautilus sea
	var win_mat := _mat_from_tex(ocean_tex, Color.WHITE, Vector3.ONE, 0.2, Color("#9CE4FF"), 0.25)
	win_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for wx in [-3.4, 3.4]:
		# Outer wooden frame recessed against back wall
		add_box(stage_root, Vector3(2.26, 2.06, 0.16), Vector3(wx, 2.22, -3.14), wood_trim)
		# Crisp UV-mapped QuadMesh glass pane sitting IN FRONT of the frame backing
		var win_mi := MeshInstance3D.new()
		var win_qm := QuadMesh.new()
		win_qm.size = Vector2(1.90, 1.72)
		win_mi.mesh = win_qm
		win_mi.position = Vector3(wx, 2.23, -3.03)
		win_mi.material_override = win_mat
		win_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage_root.add_child(win_mi)
		# Mullion crossbars cleanly in front of glass
		add_box(stage_root, Vector3(0.10, 1.78, 0.08), Vector3(wx, 2.23, -2.98), wood_dark, Vector3.ZERO, false)
		add_box(stage_root, Vector3(1.94, 0.10, 0.08), Vector3(wx, 2.23, -2.98), wood_dark, Vector3.ZERO, false)
		add_box(stage_root, Vector3(2.42, 0.16, 0.34), Vector3(wx, 1.18, -3.02), wood_trim)
		# Soft warm sunbeam puddle on the floor beneath each coastal window
		var beam_mat := StandardMaterial3D.new()
		beam_mat.albedo_color = Color(1.0, 0.90, 0.62, 0.14)
		beam_mat.emission_enabled = true
		beam_mat.emission = Color("#FFE39A")
		beam_mat.emission_energy_multiplier = 0.35
		beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var beam := add_plane(stage_root, Vector2(1.85, 2.4), Vector3(wx * 0.92, 0.024, -1.2), beam_mat)
		_sunbeam_nodes.append(beam)

	# 4. Framed Sinnoh/Worldhearth archaeological tapestry centered on back wall (true QuadMesh UVs)
	add_box(stage_root, Vector3(2.14, 1.54, 0.14), Vector3(0.0, 2.28, -3.14), brass_mat)
	var tap_mat := _mat_from_tex(_make_myth_tapestry_texture(), Color.WHITE, Vector3.ONE, 0.85)
	tap_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var tap_mi := MeshInstance3D.new()
	var tap_qm := QuadMesh.new()
	tap_qm.size = Vector2(1.88, 1.28)
	tap_mi.mesh = tap_qm
	tap_mi.position = Vector3(0.0, 2.28, -3.04)
	tap_mi.material_override = tap_mat
	tap_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage_root.add_child(tap_mi)

	# 5. Iconic Grand Ebony Concert Piano (left-center — source of Cynthia's encounter theme!)
	piano_root = Node3D.new()
	piano_root.name = "GrandConcertPiano"
	piano_root.position = Vector3(-2.45, 0.0, -0.65)
	piano_root.rotation_degrees = Vector3(0.0, 18.0, 0.0)
	stage_root.add_child(piano_root)
	# Piano body & curved wing
	add_box(piano_root, Vector3(2.05, 0.42, 1.65), Vector3(0.0, 0.94, 0.0), ebony_mat)
	add_box(piano_root, Vector3(1.42, 0.36, 0.72), Vector3(-0.28, 0.94, -1.02), ebony_mat)
	# Propped grand lid + brass prop rod
	add_box(piano_root, Vector3(1.96, 0.07, 1.56), Vector3(-0.08, 1.48, -0.05), ebony_mat, Vector3(0.0, 0.0, 22.0))
	add_cyl(piano_root, 0.025, 0.025, 0.62, 6, Vector3(0.76, 1.38, 0.0), brass_mat, Vector3(0.0, 0.0, -14.0))
	# Ivory keyboard bed + black sharps + sheet music stand
	add_box(piano_root, Vector3(1.76, 0.10, 0.34), Vector3(0.0, 0.86, 0.88), ivory_mat)
	for ki in range(-6, 7):
		if ki % 3 != 0:
			add_box(piano_root, Vector3(0.06, 0.05, 0.18), Vector3(float(ki) * 0.12, 0.92, 0.82), ebony_mat, Vector3.ZERO, false)
	add_box(piano_root, Vector3(0.68, 0.44, 0.06), Vector3(0.0, 1.30, 0.60), ivory_mat, Vector3(-16.0, 0.0, 0.0))
	# Three turned legs & brass pedal lyre
	for lp in [Vector3(-0.82, 0.38, 0.66), Vector3(0.82, 0.38, 0.66), Vector3(-0.28, 0.38, -1.16)]:
		add_cyl(piano_root, 0.08, 0.055, 0.76, 8, lp, ebony_mat)
	add_box(piano_root, Vector3(0.28, 0.52, 0.10), Vector3(0.0, 0.32, 0.45), ebony_mat)
	add_box(piano_root, Vector3(0.32, 0.06, 0.16), Vector3(0.0, 0.08, 0.50), brass_mat)
	# Velvet-cushioned piano bench
	add_box(piano_root, Vector3(0.95, 0.14, 0.44), Vector3(0.0, 0.56, 1.48), make_px_mat("", Color("#6A1D24"), Vector3.ONE, 0.9))
	add_box(piano_root, Vector3(0.90, 0.44, 0.38), Vector3(0.0, 0.26, 1.48), ebony_mat)

	# 6. Right-side Archaeology Bookshelf (true recessed shelves so books pop cleanly!), Amber Relic & Potted Palms
	# Back panel, top crown, and left/right bookcase sidewalls
	add_box(stage_root, Vector3(1.92, 2.65, 0.12), Vector3(3.15, 1.32, -2.02), wood_dark)
	add_box(stage_root, Vector3(2.04, 0.14, 0.56), Vector3(3.15, 2.68, -1.80), wood_trim)
	add_box(stage_root, Vector3(0.14, 2.65, 0.52), Vector3(2.24, 1.32, -1.80), wood_dark)
	add_box(stage_root, Vector3(0.14, 2.65, 0.52), Vector3(4.06, 1.32, -1.80), wood_dark)
	var book_cols := [Color("#8F2E28"), Color("#2E5C7E"), Color("#B88934"), Color("#3C6D47"), Color("#6C3F6D")]
	for shelf_y in [0.75, 1.42, 2.08]:
		add_box(stage_root, Vector3(1.74, 0.09, 0.48), Vector3(3.15, shelf_y - 0.18, -1.78), wood_trim)
		for bi in range(6):
			var bcol: Color = book_cols[(bi + int(shelf_y * 3.0)) % book_cols.size()]
			add_box(stage_root, Vector3(0.21, 0.44, 0.34), Vector3(2.44 + float(bi) * 0.28, shelf_y + 0.08, -1.76), make_px_mat("", bcol, Vector3.ONE, 0.85))
	# Glowing amber fossil display plinth
	add_cyl(stage_root, 0.32, 0.38, 0.92, 10, Vector3(4.15, 0.46, 0.35), wood_dark)
	add_cyl(stage_root, 0.36, 0.34, 0.10, 10, Vector3(4.15, 0.96, 0.35), brass_mat)
	var amber_relic := add_cyl(stage_root, 0.18, 0.18, 0.34, 8, Vector3(4.15, 1.24, 0.35), make_px_mat("", Color("#FFBE44"), Vector3.ONE, 0.25, Color("#F4A236"), 1.6))
	_floating_nodes.append({ "node": amber_relic, "base_y": 1.24, "amp": 0.05, "speed": 2.1, "phase": 0.0 })

	# Cozy handcrafted pixel-art potted Triassic ferns flanking the room (zero boxy leaf strips!)
	var fern_tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/house_plant_triassic_fern.png")
	for fp in [Vector3(-4.55, 0.0, -2.0), Vector3(4.55, 0.0, -2.0)]:
		if fern_tex != null:
			add_pixel_prop_sprite(stage_root, fern_tex, fp, 1.48)
		else:
			stage_root.add_child(HD2DEnvironment.build_3d_potted_fern(fp, 0.95))

	# 7. Warm sunlit parlor lighting (balanced window fills + cozy overhead chandelier glow)
	add_omni(stage_root, Vector3(-3.2, 2.5, -1.2), Color("#FFECC0"), 1.05, 8.5)
	add_omni(stage_root, Vector3(3.2, 2.5, -1.2), Color("#FFECC0"), 1.05, 8.5)
	add_omni(stage_root, Vector3(0.0, 3.6, 0.8), Color("#FFCF86"), 1.55, 11.0)
	add_omni(stage_root, Vector3(4.15, 1.6, 0.35), Color("#F4A236"), 1.0, 4.5)

	# 8. Champion Cynthia SuperbossNPC + Player Trainer & Partner Follower
	var live_scene := is_live_standalone_scene()
	cynthia_npc = SuperbossNPC.new()
	cynthia_npc.name = "ChampionCynthiaNPC"
	cynthia_npc.trainer_key = "cynthia"
	cynthia_npc.perform_scene_change = perform_scene_change or live_scene
	cynthia_npc.return_scene_path = "res://scenes/pois/CynthiaVilla.tscn"
	cynthia_npc.position = Vector3(0.25, 0.0, -0.95)
	cynthia_npc.sprite_pixel_size = 0.028
	cynthia_npc.challenge_accepted.connect(func(ctx: Dictionary) -> void:
		_last_battle_context = ctx.duplicate(true)
		# SuperbossNPC performs the deferred scene change itself. As with
		# launch_landmark_battle, save the room before the arena takes over.
		if cynthia_npc.perform_scene_change:
			GameState.snapshot_overworld_return_state(cynthia_npc.return_scene_path, Vector2.ZERO, Vector2.DOWN)
		landmark_battle_requested.emit(ctx)
	)
	stage_root.add_child(cynthia_npc)

	spawn_player_at(Vector3(0.25, 0.0, 1.05), 3)
	follower_sprite = spawn_creature_3d("kindlony", Vector3(-0.85, 0.0, 1.35), 1.08, false, false, 0.03)
	var pending_cyn := GameState.consume_pending_superboss_victory("cynthia") if GameState != null else {}
	if not pending_cyn.is_empty():
		call_deferred("_play_cynthia_victory_return", pending_cyn.get("payout", {}) as Dictionary)
	elif live_scene:
		call_deferred("trigger_villa_entry_ambush", false)


func _play_cynthia_victory_return(payout: Dictionary) -> void:
	if is_instance_valid(cynthia_npc):
		cynthia_npc.play_defeat_dialogue(false, payout)


func get_exit_destination() -> Dictionary:
	return {
		"scene_path": "res://scenes/overworld/tideglass_cove.tscn",
		"spawn_id": "TideglassCoveSpawn",
		"label": "Port Nautilus",
	}


# The diorama is displayed in a TextureRect. Its SubViewport receives no
# window input, but the full-resolution dialogue and choice buttons do.
func _input(event: InputEvent) -> void:
	if is_instance_valid(cynthia_npc) and cynthia_npc.get_viewport() != get_viewport():
		cynthia_npc.handle_dialogue_input(event, get_viewport())


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(cynthia_npc) and cynthia_npc.is_dialogue_open():
		return
	var pressed := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
	if not pressed and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_E:
			pressed = true
	if pressed and is_instance_valid(cynthia_npc):
		get_viewport().set_input_as_handled()
		cynthia_npc.perform_scene_change = perform_scene_change or is_live_standalone_scene()
		cynthia_npc.interact(false)
		return
	super._unhandled_input(event)


func trigger_villa_entry_ambush(instant_showcase: bool = false) -> bool:
	## Called immediately when the player enters Nautilus Villa.
	if is_instance_valid(cynthia_npc):
		return cynthia_npc.on_villa_entered(instant_showcase)
	return false


func _mat_from_tex(tex: Texture2D, tint: Color, uv_scale: Vector3, rough: float, emissive: Color = Color(0, 0, 0, 0), emissive_e: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_color = tint
	mat.uv1_scale = uv_scale
	mat.roughness = rough
	if emissive_e > 0.001:
		mat.emission_enabled = true
		mat.emission = emissive
		mat.emission_energy_multiplier = emissive_e
	return mat


func _make_parquet_floor_texture() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var base := Color("#6E462A")
	var alt := Color("#7B5030")
	var dark := Color("#4B2E1A")
	var hi := Color("#8B5D3A")
	for y in range(32):
		for x in range(32):
			var row := y / 8
			var offset := (row % 2) * 8
			var bx := (x + offset) % 16
			var by := y % 8
			var col := base if ((row + (x + offset) / 16) % 2 == 0) else alt
			if by == 0 or bx == 0:
				col = dark
			elif by == 1:
				col = hi
			elif (x + y * 3) % 11 == 0:
				col = col.darkened(0.08)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _make_villa_rug_texture() -> ImageTexture:
	var img := Image.create(64, 48, false, Image.FORMAT_RGBA8)
	var crimson := Color("#78252B")
	var crimson_dk := Color("#5A1A20")
	var gold := Color("#D8A64E")
	var cream := Color("#E8D6B2")
	var navy := Color("#233246")
	for y in range(48):
		for x in range(64):
			var col := crimson
			var dx := mini(x, 63 - x)
			var dy := mini(y, 47 - y)
			var edge := mini(dx, dy)
			if edge <= 1:
				col = gold
			elif edge <= 4:
				col = navy if ((x + y) % 2 == 0) else gold
			elif edge == 5:
				col = cream
			elif edge <= 7:
				col = crimson_dk
			else:
				var cx := absf(float(x) - 31.5)
				var cy := absf(float(y) - 23.5)
				var diamond := cx / 14.0 + cy / 9.0
				if absf(diamond - 1.0) < 0.14:
					col = gold
				elif diamond < 0.65:
					col = navy if ((x + y) % 4 == 0) else crimson_dk
				elif (x + y) % 6 == 0:
					col = crimson_dk
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _make_plaster_wall_texture() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var cream := Color("#D8C196")
	var warm := Color("#CEB485")
	for y in range(32):
		for x in range(32):
			var col := cream if ((x / 4 + y / 4) % 2 == 0) else warm
			if (x * 7 + y * 13) % 19 == 0:
				col = col.darkened(0.06)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _make_coastal_window_texture() -> ImageTexture:
	var img := Image.create(32, 36, false, Image.FORMAT_RGBA8)
	for y in range(36):
		for x in range(32):
			if y < 20:
				var t := float(y) / 20.0
				var sky := Color("#6EC6F2").lerp(Color("#BCE8FF"), t)
				if (y == 7 or y == 8) and x >= 6 and x <= 14:
					sky = Color("#FFF9EA")
				if (y == 12 or y == 13) and x >= 19 and x <= 27:
					sky = Color("#FFF9EA")
				img.set_pixel(x, y, sky)
			else:
				var sea := Color("#2578B5") if (y % 3 != 0) else Color("#3E9CD1")
				if (x + y * 5) % 9 == 0 and y < 29:
					sea = Color("#DFF8FF")
				img.set_pixel(x, y, sea)
	return ImageTexture.create_from_image(img)


func _make_myth_tapestry_texture() -> ImageTexture:
	var img := Image.create(32, 24, false, Image.FORMAT_RGBA8)
	for y in range(24):
		for x in range(32):
			var col := Color("#1E2434")
			if x <= 1 or x >= 30 or y <= 1 or y >= 22:
				col = Color("#C89844")
			else:
				var dx := float(x) - 15.5
				var dy := float(y) - 11.5
				var r := sqrt(dx * dx + dy * dy)
				if absf(r - 7.0) < 1.0:
					col = Color("#E6B44C")
				elif absf(r - 3.5) < 0.9:
					col = Color("#6AD8F0")
				elif r < 2.2:
					col = Color("#FFF2B8")
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)

class_name WorldhearthCaldera
extends LandmarkStageBase

## Act 3 Climax — Great Caldera (res://scenes/landmarks/WorldhearthCaldera.tscn).
## Volcanic basalt amphitheater surrounding the towering Preservation Society Grand Synchronizer!
## Houses the 3-Phase Act 3 Climax orchestrated by SyndicateStoryDirector:
##   - Phase 1 (Step 4 -> 5): Confront & battle Chief Engineer Briggs (director_kael_climax)
##   - Phase 2: Destabilized Grand Synchronizer unleashes the Act 3 Fossil Legendary (extinction_fossil)
##   - Phase 3 (Step 5 -> 6): 2.5s jagged violet-gold Sky-Breach cutscene -> rift_capacitor_shattered = true -> fractured_sky!

signal kael_confrontation_started(battle_context: Dictionary)
signal fossil_climax_started(battle_context: Dictionary)
signal sky_breach_completed

const RIFT_CAPACITOR_SCENE := preload("res://scenes/world/props/RiftCapacitorProp.tscn")

var rift_capacitor: RiftCapacitorProp = null
var kael_sprite: Sprite3D = null
var vex_sprite: Sprite3D = null
var grunt_sprites: Array[Sprite3D] = []
var fossil_legendary_sprite: Sprite3D = null

var _dais_glow_rings: Array[MeshInstance3D] = []
var _ember_particles: GPUParticles3D = null
var _sky_fracture_sprite: Sprite3D = null
var _sky_fracture_light: OmniLight3D = null
var _breach_shake_amp: float = 0.0
var _base_cam_pos: Vector3 = Vector3(0.0, 4.6, 9.6)


func _ready() -> void:
	landmark_id = "worldhearth_caldera"
	landmark_title = "GREAT CALDERA"
	landmark_subtitle = "GRAND SYNCHRONIZER CORE"
	super._ready()
	_sync_persistent_caldera_state()
	_refresh_caldera_hint_bar()
	call_deferred("_try_resume_caldera_climax_phase")


func _refresh_caldera_hint_bar() -> void:
	if GameState != null and GameState.rift_capacitor_shattered:
		add_action_hint_bar("[E] INSPECT SHATTERED CAPACITOR  ·  [ESC] EXIT TO GEYSERWIND")
		return
	var step := SyndicateStoryDirector.get_step() if SyndicateStoryDirector != null else 0
	var fossil_done := GameState != null and bool(GameState.get_flag("act3_extinction_fossil_resolved", false))
	if not get_undefeated_raid_grunt_ids().is_empty() and step < 5:
		add_action_hint_bar("[E] BATTLE CALDERA ELITE GRUNTS  ·  [ESC] EXIT")
	elif step < 5:
		add_action_hint_bar("[E] CONFRONT CHIEF ENGINEER BRIGGS  ·  [ESC] EXIT")
	elif not fossil_done:
		add_action_hint_bar("[E] CONFRONT K-PG APEX  ·  [ESC] EXIT")
	else:
		add_action_hint_bar("[E] SHATTER GRAND SYNCHRONIZER  ·  [ESC] EXIT")


func _try_resume_caldera_climax_phase() -> void:
	if GameState == null or GameState.rift_capacitor_shattered:
		return
	var step := SyndicateStoryDirector.get_step() if SyndicateStoryDirector != null else 0
	var fossil_done := bool(GameState.get_flag("act3_extinction_fossil_resolved", false))
	if step >= 5 and fossil_done and not GameState.rift_capacitor_shattered and is_live_standalone_scene():
		await on_act3_fossil_climax_resolved({ "fast_mode": false })
		_sync_persistent_caldera_state()
		_refresh_caldera_hint_bar()
	elif step == 5 and not fossil_done:
		set_climax_visual_phase("destabilize")
		_refresh_caldera_hint_bar()


func _get_default_camera_pose() -> Dictionary:
	return { "pos": Vector3(0.0, 5.2, 12.4), "rot": Vector3(-17.5, 0.0, 0.0), "fov": 46.0 }


func _get_default_env_colors() -> Dictionary:
	return {
		"bg": Color("#1A0B14"),
		"ambient": Color("#5C2D24"),
		"ambient_energy": 0.96,
		"sun_color": Color("#FFB86A"),
		"sun_energy": 1.42,
		"sun_rot": Vector3(-40.0, -24.0, 0.0),
		"fog_enabled": true,
		"fog_color": Color("#281016"),
		"fog_density": 0.010,
		"glow_intensity": 0.72,
	}


func _build_landmark_geometry() -> void:
	var floor_mat := make_px_mat("res://assets/tiles/bw2/ancient_basalt_arena.png", Color("#443C44"), Vector3(6.0, 6.0, 1.0), 0.82)
	var dais_mat := make_px_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#322B36"), Vector3(4.0, 4.0, 1.0), 0.80)
	var pillar_mat := make_px_mat("res://assets/tiles/legendary_shrines/pillar_carved_basalt.png", Color("#2A222B"), Vector3(1.5, 3.0, 1.0), 0.88)
	var bronze_mat := make_px_mat("", Color("#A47440"), Vector3.ONE, 0.36, Color(0, 0, 0, 0), 0.0, 0.60)
	var magma_mat := make_px_mat("res://assets/tiles/legendary_shrines/magma_lake_seamless.png", Color("#FF6A20"), Vector3(7.0, 7.0, 1.0), 0.26, Color("#FF4412"), 1.60)
	var amber_glow := make_px_mat("", Color("#FFD868"), Vector3.ONE, 0.20, Color("#F4A236"), 2.2)
	amber_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# 1. Molten Volcanic Caldera Abyss + Outer Basalt Crater Rim Columns
	add_plane(stage_root, Vector2(48.0, 42.0), Vector3(0.0, -1.65, -4.0), magma_mat)
	# South Approach Bridge & Stepped Multi-Tier Circular Amphitheater Dais (32 segments — smooth!)
	add_box(stage_root, Vector3(4.8, 1.4, 7.5), Vector3(0.0, -0.7, 4.2), floor_mat)
	add_cyl(stage_root, 6.2, 6.8, 1.65, 32, Vector3(0.0, -0.82, -2.0), floor_mat)
	add_cyl(stage_root, 5.1, 5.4, 0.24, 32, Vector3(0.0, 0.12, -2.0), dais_mat)
	add_cyl(stage_root, 3.85, 4.05, 0.18, 32, Vector3(0.0, 0.31, -2.0), floor_mat)

	# Stepped Stone Approach Stairs
	add_box(stage_root, Vector3(3.2, 0.14, 0.72), Vector3(0.0, 0.07, 3.20), dais_mat)
	add_box(stage_root, Vector3(2.8, 0.24, 0.64), Vector3(0.0, 0.12, 2.55), dais_mat)

	# Concentric Glowing Amber Accord Rings inlaid around the Grand Synchronizer
	for rad: float in [4.75, 3.45]:
		var tr := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = rad - 0.06
		tm.outer_radius = rad + 0.06
		tm.rings = 40
		tr.mesh = tm
		tr.position = Vector3(0.0, 0.42, -2.0)
		tr.material_override = amber_glow
		stage_root.add_child(tr)
		_dais_glow_rings.append(tr)

	# Ring of Jagged Volcanic Caldera Spire Columns & Bronze Braziers framing the Open Sky Oculus
	for i in range(8):
		var ang := deg_to_rad(-155.0 + float(i) * (130.0 / 7.0))
		var rx := cos(ang) * 9.6
		var rz := -2.2 + sin(ang) * 8.4
		var h := 7.2 + float(i % 3) * 1.45
		add_cyl(stage_root, 0.65, 1.35, h, 8, Vector3(rx, h * 0.5 - 1.2, rz), pillar_mat)
		if i == 1 or i == 6:
			add_brazier(stage_root, Vector3(rx * 0.56, 0.12, rz * 0.56 - 0.4), Color("#FF7C26"), 1.55)
	for sx: float in [-4.3, 4.3]:
		add_brazier(stage_root, Vector3(sx, 0.0, 2.2), Color("#FF882A"), 1.45)
		add_box(stage_root, Vector3(0.9, 0.22, 0.9), Vector3(sx, 0.11, 2.2), bronze_mat)

	# 2. Centerpiece: Towering Obsidian & Amber Grand Synchronizer Prop
	rift_capacitor = RIFT_CAPACITOR_SCENE.instantiate() as RiftCapacitorProp
	rift_capacitor.name = "RiftCapacitorProp"
	rift_capacitor.position = Vector3(0.0, 0.40, -2.65)
	stage_root.add_child(rift_capacitor)

	# 3. Upper-Sky Violet-Gold Rift Fracture Sprite (visible during Phase 3 Sky-Breach!)
	_sky_fracture_sprite = Sprite3D.new()
	_sky_fracture_sprite.name = "CalderaSkyFracture"
	_sky_fracture_sprite.texture = _build_sky_breach_tear_texture()
	_sky_fracture_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sky_fracture_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sky_fracture_sprite.shaded = false
	_sky_fracture_sprite.pixel_size = 0.112
	_sky_fracture_sprite.position = Vector3(0.0, 8.2, -2.8)
	_sky_fracture_sprite.render_priority = 9
	_sky_fracture_sprite.visible = false
	stage_root.add_child(_sky_fracture_sprite)
	_sky_fracture_light = add_omni(stage_root, Vector3(0.0, 8.2, -2.6), Color("#D84EFF"), 4.2, 16.0)
	_sky_fracture_light.visible = false

	# 4. Volcanic Ember & Ash Motes
	_ember_particles = GPUParticles3D.new()
	_ember_particles.position = Vector3(0.0, 1.4, -2.0)
	_ember_particles.amount = 44
	_ember_particles.lifetime = 3.0
	_ember_particles.preprocess = 1.5
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(7.4, 2.6, 5.8)
	pm.gravity = Vector3(0.0, 0.72, 0.0)
	pm.initial_velocity_min = 0.25
	pm.initial_velocity_max = 0.75
	_ember_particles.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.11, 0.11)
	var emat := StandardMaterial3D.new()
	emat.albedo_color = Color("#FFBE4E")
	emat.emission_enabled = true
	emat.emission = Color("#FF7424")
	emat.emission_energy_multiplier = 2.4
	emat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	emat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = emat
	_ember_particles.draw_pass_1 = qm
	stage_root.add_child(_ember_particles)

	# 5. Actors: Chief Engineer Briggs + 2 Society Grunts confronting Player, Kindlony & Rival Rory on the caldera dais!
	spawn_player_at(Vector3(0.0, 0.16, 2.25), 3)
	follower_sprite = spawn_creature_3d("kindlony", Vector3(-1.35, 0.12, 2.45), 1.28, false, false, 0.04)
	vex_sprite = spawn_character_3d("vex", Vector3(1.50, 0.12, 2.40), 3, 1.48)

	kael_sprite = spawn_character_3d("director_kael", Vector3(0.0, 0.40, 0.05), 0, 1.64)
	var g_left := spawn_character_3d("syndicate_grunt", Vector3(-2.65, 0.24, -0.55), 0, 1.48)
	var g_right := spawn_character_3d("syndicate_grunt", Vector3(2.65, 0.24, -0.55), 0, 1.48)
	grunt_sprites = [g_left, g_right]
	register_battleable_raid_grunt("grunt_caldera_elite_a", g_left)
	register_battleable_raid_grunt("grunt_caldera_elite_b", g_right)

	# Pre-spawn Act 3 Fossil Legendary sprite (hidden until Phase 2 destabilization!)
	fossil_legendary_sprite = spawn_creature_3d("extinction_fossil", Vector3(0.0, 0.44, -0.55), 2.45, false, false, 0.07)
	fossil_legendary_sprite.visible = false
	_base_cam_pos = camera.position if is_instance_valid(camera) else Vector3(0.0, 4.6, 9.6)


func _sync_persistent_caldera_state() -> void:
	if GameState == null:
		return
	if GameState.rift_capacitor_shattered:
		if is_instance_valid(rift_capacitor):
			rift_capacitor.set_shattered_state(true)
		if is_instance_valid(kael_sprite):
			kael_sprite.visible = false
		for gs in grunt_sprites:
			if is_instance_valid(gs):
				gs.visible = false
		refresh_raid_grunt_states()
		if is_instance_valid(fossil_legendary_sprite):
			fossil_legendary_sprite.visible = false
		# Keep the jagged violet-gold sky tear lingering in the sky until fractured_sky >= 4!
		var fs_step: int = SideStoryManager.get_step("fractured_sky") if SideStoryManager != null else 0
		if fs_step >= 4:
			MesozoicVFXManager.clear_persistent_sky_tear(self)
		else:
			_ensure_persistent_sky_tear(Vector2(192.0, 22.0))
	else:
		if is_instance_valid(rift_capacitor):
			rift_capacitor.set_shattered_state(false)
		MesozoicVFXManager.clear_persistent_sky_tear(self)


func _ensure_persistent_sky_tear(sky_anchor_pos: Vector2) -> Node2D:
	var p_layer := get_node_or_null(MesozoicVFXManager.PERSISTENT_SKY_TEAR_LAYER_NAME) as CanvasLayer
	if not is_instance_valid(p_layer):
		p_layer = CanvasLayer.new()
		p_layer.name = MesozoicVFXManager.PERSISTENT_SKY_TEAR_LAYER_NAME
		p_layer.layer = 44
		add_child(p_layer)
	var existing := p_layer.get_node_or_null(MesozoicVFXManager.PERSISTENT_SKY_TEAR_NODE_NAME) as Node2D
	if is_instance_valid(existing):
		return existing
	var tear := MesozoicVFXManager._create_jagged_sky_tear(sky_anchor_pos)
	p_layer.add_child(tear)
	return tear


func _on_landmark_process(delta: float) -> void:
	for i in range(_dais_glow_rings.size()):
		var r := _dais_glow_rings[i]
		if is_instance_valid(r):
			r.rotation.y += delta * (0.26 if i == 0 else -0.34)
	if is_instance_valid(_sky_fracture_sprite) and _sky_fracture_sprite.visible:
		var pulse := 1.0 + 0.08 * sin(_anim_t * 14.0)
		_sky_fracture_sprite.scale = Vector3(pulse, pulse, 1.0)
	if _breach_shake_amp > 0.001 and is_instance_valid(camera):
		camera.h_offset = sin(_anim_t * 58.0) * _breach_shake_amp
		camera.v_offset = cos(_anim_t * 49.0) * _breach_shake_amp * 0.7
	elif is_instance_valid(camera):
		camera.h_offset = 0.0
		camera.v_offset = 0.0


func set_climax_visual_phase(phase_name: String) -> void:
	## Cleanly configures the 3D Caldera stage visuals for Phase 1 (confrontation),
	## Phase 2 (destabilize / Fossil Sovereign), Phase 3 (sky_breach), or post (shattered).
	match phase_name.strip_edges().to_lower():
		"confrontation":
			_breach_shake_amp = 0.0
			if is_instance_valid(rift_capacitor):
				rift_capacitor.set_capacitor_state(RiftCapacitorProp.CapacitorState.ACTIVE)
			if is_instance_valid(kael_sprite):
				kael_sprite.visible = true
			for gs in grunt_sprites:
				if is_instance_valid(gs):
					gs.visible = true
			if is_instance_valid(fossil_legendary_sprite):
				fossil_legendary_sprite.visible = false
			if is_instance_valid(_sky_fracture_sprite):
				_sky_fracture_sprite.visible = false
			if is_instance_valid(_sky_fracture_light):
				_sky_fracture_light.visible = false
			if is_instance_valid(camera):
				camera.position = Vector3(0.0, 5.2, 12.4)
				camera.rotation_degrees = Vector3(-17.5, 0.0, 0.0)
				camera.fov = 46.0
		"destabilize":
			_breach_shake_amp = 0.08
			if is_instance_valid(rift_capacitor):
				rift_capacitor.set_capacitor_state(RiftCapacitorProp.CapacitorState.OVERLOADING)
			if is_instance_valid(kael_sprite):
				kael_sprite.position = Vector3(-2.1, 0.40, 0.55)
			if is_instance_valid(fossil_legendary_sprite):
				fossil_legendary_sprite.visible = true
		"sky_breach":
			_breach_shake_amp = 0.14
			if is_instance_valid(rift_capacitor):
				rift_capacitor.set_capacitor_state(RiftCapacitorProp.CapacitorState.SKY_BREACH)
			if is_instance_valid(fossil_legendary_sprite):
				fossil_legendary_sprite.visible = false
			if is_instance_valid(_sky_fracture_sprite):
				_sky_fracture_sprite.visible = true
			if is_instance_valid(_sky_fracture_light):
				_sky_fracture_light.visible = true
			if is_instance_valid(world_env) and world_env.environment != null:
				world_env.environment.background_color = Color("#1F0D32")
				world_env.environment.ambient_light_color = Color("#7A3CA8")
				world_env.environment.fog_light_color = Color("#34144E")
			if is_instance_valid(camera):
				camera.position = Vector3(0.0, 4.9, 14.6)
				camera.rotation_degrees = Vector3(-11.5, 0.0, 0.0)
				camera.fov = 50.0
		"shattered":
			_breach_shake_amp = 0.0
			if is_instance_valid(rift_capacitor):
				rift_capacitor.set_capacitor_state(RiftCapacitorProp.CapacitorState.SHATTERED)
			if is_instance_valid(_sky_fracture_sprite):
				_sky_fracture_sprite.visible = false
			if is_instance_valid(_sky_fracture_light):
				_sky_fracture_light.visible = false
			if is_instance_valid(world_env) and world_env.environment != null:
				world_env.environment.background_color = Color("#1A0B14")
				world_env.environment.ambient_light_color = Color("#5C2D24")
				world_env.environment.fog_light_color = Color("#281016")
			if is_instance_valid(camera):
				camera.position = Vector3(0.0, 5.2, 12.4)
				camera.rotation_degrees = Vector3(-17.5, 0.0, 0.0)
				camera.fov = 46.0


func play_sky_breach_sequence(duration_sec: float = 2.5, keep_beam_visible_at_end: bool = false, hold_stage2_sec: float = 0.0) -> Node2D:
	## Runs the full 3-stage MesozoicVFXManager.play_rift_capacitor_sky_breach() choreography
	## synchronized with WorldhearthCaldera's tilted HD-2D camera sweep and 3D RiftCapacitorProp!
	set_climax_visual_phase("destabilize")
	if is_instance_valid(camera) and is_inside_tree():
		var cam_tw := create_tween()
		cam_tw.set_parallel(true)
		cam_tw.tween_property(camera, "position", Vector3(0.0, 4.9, 14.6), maxf(0.45, duration_sec * 0.44)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		cam_tw.tween_property(camera, "rotation_degrees", Vector3(-11.5, 0.0, 0.0), maxf(0.45, duration_sec * 0.44)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		cam_tw.tween_property(camera, "fov", 50.0, maxf(0.45, duration_sec * 0.44)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if is_instance_valid(world_env) and world_env.environment != null:
		world_env.environment.background_color = Color("#1F0D32")
		world_env.environment.ambient_light_color = Color("#7A3CA8")
		world_env.environment.fog_light_color = Color("#34144E")

	var sky_tear: Node2D = null
	if is_instance_valid(rift_capacitor):
		sky_tear = await MesozoicVFXManager.play_rift_capacitor_sky_breach(
			rift_capacitor,
			Vector2(192.0, 22.0),
			camera,
			self,
			hold_stage2_sec
		)

	if keep_beam_visible_at_end:
		set_climax_visual_phase("sky_breach")
		_breach_shake_amp = 0.0
	else:
		_breach_shake_amp = 0.0
		if is_instance_valid(rift_capacitor):
			rift_capacitor.set_shattered_state(true)
	sky_breach_completed.emit()
	return sky_tear


func on_act3_fossil_climax_resolved(options: Dictionary = {}) -> Dictionary:
	## Called immediately after the Act 3 Fossil Legendary climax resolves in WorldhearthCaldera.tscn:
	## runs the 3-stage Grand Synchronizer Sky-Breach VFX and sets rift_capacitor_shattered = true & step = 6!
	if SyndicateStoryDirector != null:
		return await SyndicateStoryDirector.play_act3_caldera_phase3_sky_breach(self, options)
	await play_sky_breach_sequence(float(options.get("breach_duration_sec", 2.5)), bool(options.get("keep_beam_visible", false)))
	if GameState != null:
		GameState.rift_capacitor_shattered = true
		GameState.syndicate_story_step = 6
		GameState.set_flag("act3_caldera_cleared", true)
	return { "ok": true, "step": 6, "rift_capacitor_shattered": true }


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_dialogue_layer):
		super._unhandled_input(event)
		return
	if input_locked or is_instance_valid(_modal_layer):
		return
	if SyndicateStoryDirector != null and SyndicateStoryDirector.is_playing():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return_to_overworld_zone("res://scenes/overworld/geyserwind_hall.tscn")
		return
	var is_interact := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact")) or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_E)
	if not is_interact:
		return
	get_viewport().set_input_as_handled()
	var live_sc := perform_scene_change or is_live_standalone_scene()
	if GameState != null and GameState.rift_capacitor_shattered:
		show_bronze_dialogue("GREAT CALDERA", "[GRAND SYNCHRONIZER SHATTERED]", "The broken obsidian core rests cold. Report to Prof. von Valencius at Caldera Observatory to seal the violet-gold sky breach!")
		return
	var step := SyndicateStoryDirector.get_step() if SyndicateStoryDirector != null else 0
	var fossil_done := GameState != null and bool(GameState.get_flag("act3_extinction_fossil_resolved", false))
	if not get_undefeated_raid_grunt_ids().is_empty() and step < 5:
		challenge_raid_grunt("", live_sc)
		_refresh_caldera_hint_bar()
		return
	if step < 5 and SyndicateStoryDirector != null:
		var p1 := await SyndicateStoryDirector.play_act3_caldera_phase1_kael(self, { "fast_mode": DisplayServer.get_name() == "headless" })
		if bool(p1.get("ok", false)) and p1.get("battle_context") is Dictionary:
			kael_confrontation_started.emit(p1["battle_context"] as Dictionary)
			launch_landmark_battle(p1["battle_context"] as Dictionary, live_sc)
		_refresh_caldera_hint_bar()
		return
	if not fossil_done and SyndicateStoryDirector != null:
		var p2 := await SyndicateStoryDirector.play_act3_caldera_phase2_fossil(self, { "fast_mode": DisplayServer.get_name() == "headless" })
		if bool(p2.get("ok", false)) and p2.get("battle_context") is Dictionary:
			fossil_climax_started.emit(p2["battle_context"] as Dictionary)
			launch_landmark_battle(p2["battle_context"] as Dictionary, live_sc)
		_refresh_caldera_hint_bar()
		return
	await on_act3_fossil_climax_resolved({ "fast_mode": DisplayServer.get_name() == "headless" })
	_sync_persistent_caldera_state()
	_refresh_caldera_hint_bar()


static func _build_sky_breach_tear_texture() -> ImageTexture:
	var img := Image.create(48, 28, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outer := Color("#9E22FF")
	var mid := Color("#E86BFF")
	var gold := Color("#FFE268")
	var core := Color("#FFFCE8")
	for x in range(48):
		for y in range(28):
			var dx := absf(float(x) - 23.5) / 22.0
			var dy := absf(float(y) - 13.5) / 11.0
			var jag := sin(float(x) * 0.85) * 0.14 + cos(float(y) * 1.1) * 0.10
			var dist := dx * 0.72 + dy * 1.15 + jag
			if dist < 0.34:
				img.set_pixel(x, y, core)
			elif dist < 0.56:
				img.set_pixel(x, y, gold)
			elif dist < 0.78:
				img.set_pixel(x, y, mid)
			elif dist < 0.96:
				img.set_pixel(x, y, outer)
	return ImageTexture.create_from_image(img)

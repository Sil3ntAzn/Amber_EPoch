class_name DrakeperchSpire
extends LandmarkStageBase

## Act 2 — Pteros Peak Spire (res://scenes/landmarks/DrakeperchSpire.tscn).
## Multi-floor bronze-and-basalt ancient ruin featuring:
##  - Crumbling floor tiles (`step_on_crumble_tile`) & carved First Accord murals
##  - Culminating rooftop sky-altar cutscene routed through LegendaryEncounterDirector
##    (low-angle hero camera swoop, shiny roll support, emerald-gold storm aura, and
##    box legendary Rayquaza awakening and streaking across the dusk skybox!)
## Target Capture: _visual_check/80b_drakeperch_spire_rooftop.png

signal mural_deciphered(mural_index: int)
signal crumble_tile_collapsed(tile_index: int)
signal rooftop_legendary_fled_skybox(species_id: String, is_shiny: bool)

var director: LegendaryEncounterDirector = null
var spire_legendary_data: Resource = null
var crumbling_tiles: Array[Dictionary] = []
var murals_examined: int = 0
var rooftop_awakened: bool = false
@export var auto_trigger_roamer_cutscene: bool = true

var _legendary_sprite: Sprite3D = null
var _sky_pillar_rings: Array[MeshInstance3D] = []
var _cloud_layers: Array[MeshInstance3D] = []
var _lightning_arcs: Array[MeshInstance3D] = []
var _mural_light_mats: Array[StandardMaterial3D] = []


func _ready() -> void:
	landmark_id = "drakeperch_spire"
	landmark_title = "PTEROS PEAK SPIRE · SKY ALTAR"
	landmark_subtitle = "FIRST ACCORD RUIN ROOFTOP"
	super._ready()
	_build_spire_encounter_data()
	if QuestManager != null and not QuestManager.is_quest_completed("msq_act2_drakeperch_spire"):
		if not QuestManager.is_quest_active("msq_act2_drakeperch_spire"):
			QuestManager.start_quest("msq_act2_drakeperch_spire", false)
	_refresh_spire_hint_bar()
	if auto_trigger_roamer_cutscene:
		call_deferred("_try_auto_roamer_cutscene")


func _refresh_spire_hint_bar() -> void:
	if murals_examined < 1:
		add_action_hint_bar("[E] EXAMINE FIRST ACCORD MURAL  ·  [T] LOOT  ·  [ESC] EXIT")
	elif not rooftop_awakened:
		add_action_hint_bar("[E] AWAKEN SKY APEX RAYQUAZA  ·  [T] LOOT  ·  [ESC] EXIT")
	else:
		add_action_hint_bar("[E] INSPECT SKY ALTAR  ·  [T] LOOT  ·  [ESC] EXIT TO PTEROS PEAK")


func _try_auto_roamer_cutscene() -> void:
	if RoamingCutsceneDirector != null and bool(RoamingCutsceneDirector.can_trigger_cutscene("event_eon_duo").get("ok", false)):
		await trigger_roamer_cutscene()


func trigger_roamer_cutscene(options: Dictionary = {}) -> Dictionary:
	if RoamingCutsceneDirector == null:
		return { "ok": false, "reason": "no_director" }
	return await RoamingCutsceneDirector.play_cutscene("event_eon_duo", self, options)


func _get_default_camera_pose() -> Dictionary:
	# Low-angle hero camera swoop looking UP past the player's shoulder at the towering Sky Apex!
	return { "pos": Vector3(-0.75, 2.05, 6.85), "rot": Vector3(6.5, -3.5, 0.0), "fov": 47.0 }


func _get_default_env_colors() -> Dictionary:
	return {
		"bg": Color("#1C2540"),
		"ambient": Color("#566E8E"),
		"ambient_energy": 0.96,
		"sun_color": Color("#FFD694"),
		"sun_energy": 1.48,
		"sun_rot": Vector3(-24.0, -34.0, 0.0),
		"fog_enabled": true,
		"fog_color": Color("#2E3A5E"),
		"fog_density": 0.008,
		"glow_intensity": 0.65,
	}


func _build_spire_encounter_data() -> void:
	var d: Resource = EncounterDataScript.new()
	d.set("species_id", "rayquaza")
	d.set("display_name", "Rayquaza")
	d.set("level", 72)
	d.set("title_tag", "SKY APEX AWAKENING")
	d.set("roar_dialogue_line", "SKREEEE-AAAHH!! Emerald storm-winds tear across Pteros Peak Spire as Rayquaza ascends into the clouds!")
	d.set("cry_sfx", "rayquaza")
	d.set("encounter_bgm", "bgm_battle_legendary_sky")
	d.set("arena_environment_id", "storm_glass_deck")
	d.set("cinematic_style", 0) # APEX_DESCENT
	d.set("element_color", Color("#46F29C"))
	d.set("secondary_color", Color("#FFE26A"))
	d.set("lighting_mood", "sky_tempest")
	d.set("encounter_flag", "drakeperch_spire_rooftop_awakening")
	spire_legendary_data = d

	director = DirectorScript.new()
	director.name = "DrakeperchEncounterDirector"
	add_child(director)


func _build_landmark_geometry() -> void:
	var floor_mat := make_pixel_preset_mat("limestone_floor_tiles", Color("#C2CACF"), Vector3(5.0, 5.0, 1.0))
	var pillar_mat := make_pixel_preset_mat("limestone_mossy_pillar", Color("#D8DCD4"), Vector3(2.0, 2.0, 1.0))
	var bronze_mat := make_pixel_preset_mat("bronze_riveted_band", Color("#E2BA82"), Vector3(1.5, 1.0, 1.0), true, Color(0, 0, 0, 0), 0.0, true)
	var altar_rim_mat := make_pixel_preset_mat("astrolabe_bronze_engraved", Color("#FFE088"), Vector3(10.0, 1.0, 1.0), true, Color("#F4A236"), 0.55)
	var emerald_glow := make_pixel_preset_mat("crystal_faceted_cyan", Color("#5EFFAE"), Vector3(4.0, 1.0, 1.0), false, Color("#2EE88A"), 1.35)
	emerald_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var gold_glow := make_pixel_preset_mat("crystal_faceted_amber", Color("#FFE074"), Vector3(4.0, 1.0, 1.0), false, Color("#F4A236"), 1.25)
	gold_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# 1. Dusk Golden-Indigo Panoramic Sky Backdrop Cylinder (crisp pixel sunset clouds, zero blur!)
	var sky_path := "res://assets/tiles/legendary_shrines/skybox_polar_aurora_chasm.png"
	var sky_cyl := MeshInstance3D.new()
	var scm := CylinderMesh.new()
	scm.top_radius = 28.0
	scm.bottom_radius = 28.0
	scm.height = 38.0
	scm.radial_segments = 24
	scm.cap_top = false
	scm.cap_bottom = false
	sky_cyl.mesh = scm
	sky_cyl.position = Vector3(0.0, 12.0, -4.0)
	var smat := StandardMaterial3D.new()
	if ResourceLoader.exists(sky_path):
		smat.albedo_texture = ResourceLoader.load(sky_path) as Texture2D
		smat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	smat.albedo_color = Color("#88A896")
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	smat.disable_fog = true
	sky_cyl.material_override = smat
	sky_cyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage_root.add_child(sky_cyl)

	# 2. Stepped Circular Bronze-and-Basalt Rooftop Altar Platform
	add_cyl(stage_root, 5.8, 6.2, 0.55, 32, Vector3(0.0, -0.28, -2.0), floor_mat)
	add_cyl(stage_root, 4.2, 4.5, 0.36, 32, Vector3(0.0, 0.18, -2.4), pillar_mat)
	add_cyl(stage_root, 3.2, 3.35, 0.22, 32, Vector3(0.0, 0.46, -2.4), floor_mat)
	# Bronze Accord Compass Rim on Altar
	var altar_rim := MeshInstance3D.new()
	var atm := TorusMesh.new()
	atm.inner_radius = 3.05
	atm.outer_radius = 3.22
	atm.rings = 40
	altar_rim.mesh = atm
	altar_rim.position = Vector3(0.0, 0.58, -2.4)
	altar_rim.material_override = altar_rim_mat
	stage_root.add_child(altar_rim)

	# 3. Crumbling Floor Tiles Approach Causeway (4 interactive stepping tiles!)
	var crumble_mat := make_pixel_preset_mat("limestone_floor_tiles", Color("#A4AAB0"), Vector3(1.0, 1.0, 1.0), false, Color(0, 0, 0, 0), 0.0, true)
	for ci in range(4):
		var tx := -1.8 + float(ci) * 1.2
		var tz := 3.4 - float(ci % 2) * 0.9
		var tile := add_box(stage_root, Vector3(1.05, 0.24, 1.05), Vector3(tx, -0.06, tz), crumble_mat)
		tile.name = "CrumbleFloorTile_%d" % ci
		crumbling_tiles.append({ "index": ci, "node": tile, "collapsed": false, "base_y": -0.06 })

	# 4. Six Broken Colonnade Pillars + Glowing Carved First Accord Mural Steles!
	for side: float in [-1.0, 1.0]:
		for pi in range(3):
			var px := side * (4.3 + float(pi) * 0.45)
			var pz := 0.8 - float(pi) * 2.5
			var ph := 3.6 + float(pi) * 1.15
			add_box(stage_root, Vector3(1.18, 0.28, 1.18), Vector3(px, 0.14, pz), bronze_mat)
			add_cyl(stage_root, 0.42, 0.48, ph, 10, Vector3(px, ph * 0.5, pz), pillar_mat)
			# Carved First Accord glowing rune tablet embedded in front face of pillar!
			var mmat := make_px_mat("res://assets/tiles/legendary_shrines/altar_rune_medallion.png", Color("#FFD872"), Vector3.ONE, 0.4, Color("#46F29C"), 1.35)
			mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			_mural_light_mats.append(mmat)
			add_box(stage_root, Vector3(0.68, 0.92, 0.12), Vector3(px - side * 0.46, 1.55, pz + 0.12), mmat, Vector3(0.0, side * 38.0, 0.0), false)
		add_brazier(stage_root, Vector3(side * 3.85, 0.0, 1.85), Color("#46F29C"), 1.5)
		add_omni(stage_root, Vector3(side * 4.0, 3.2, -2.2), Color("#6ED8A4"), 1.15, 9.5)

	# 5. Concentric Emerald-Gold Sky-Tempest Vortex Rings framed BELOW & BEHIND Rayquaza (zero face obstruction!)
	var ring_specs: Array[Dictionary] = [
		{ "rad": 2.45, "pos": Vector3(0.0, 0.78, -2.4), "rot": Vector3(0.0, 0.0, 0.0), "mat": gold_glow },
		{ "rad": 3.35, "pos": Vector3(0.0, 3.05, -4.4), "rot": Vector3(62.0, 0.0, 10.0), "mat": emerald_glow },
		{ "rad": 4.25, "pos": Vector3(0.0, 3.35, -5.2), "rot": Vector3(72.0, 0.0, -12.0), "mat": gold_glow },
	]
	for rspec in ring_specs:
		var ring := MeshInstance3D.new()
		var rtm := TorusMesh.new()
		var rad := float(rspec["rad"])
		rtm.inner_radius = rad - 0.05
		rtm.outer_radius = rad + 0.05
		rtm.rings = 48
		ring.mesh = rtm
		ring.position = rspec["pos"] as Vector3
		ring.rotation_degrees = rspec["rot"] as Vector3
		ring.material_override = rspec["mat"] as Material
		stage_root.add_child(ring)
		_sky_pillar_rings.append(ring)

	# 6. Drifting Pixel-Art Cloud Shelf Banks floating below the Spire edge
	var cloud_mat := make_pixel_preset_mat("pixel_clouds_band", Color(0.92, 0.95, 1.0, 0.68), Vector3(2.0, 1.0, 1.0))
	cloud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for cl_i in range(4):
		var cl := add_box(stage_root, Vector3(8.5, 0.25, 3.4), Vector3(-6.0 + float(cl_i) * 4.2, -1.6 - float(cl_i % 2) * 0.5, -9.5 - float(cl_i) * 1.4), cloud_mat, Vector3.ZERO, false)
		_cloud_layers.append(cl)

	# Overworld TM Capsule: TM21 Air Slash perched on the east sky-pillar wing!
	spawn_tm_capsule("tm_air_slash", "drakeperch_spire_tm21", Vector3(2.8, 0.12, 2.2))

	# Overworld Relic Chest: Leftovers (Amber Siphon) resting on the west sky-pillar wing!
	spawn_relic_chest("leftovers", "chest_drakeperch_leftovers", Vector3(-2.9, 0.12, 2.15))

	# 7. Over-the-shoulder Player + Towering Box Legendary Rayquaza hovering over the Sky Altar!
	spawn_player_at(Vector3(-1.35, 0.22, 3.10), 3)
	_legendary_sprite = spawn_creature_3d("rayquaza", Vector3(0.0, 1.65, -2.4), 3.95, false, false, 0.14)
	add_omni(stage_root, Vector3(0.0, 3.4, -1.8), Color("#62FFAE"), 2.4, 11.5)


func _on_landmark_process(delta: float) -> void:
	for i in range(_sky_pillar_rings.size()):
		if is_instance_valid(_sky_pillar_rings[i]):
			_sky_pillar_rings[i].rotation.y += delta * (1.2 if i % 2 == 0 else -0.95)


func step_on_crumble_tile(tile_idx: int) -> bool:
	if tile_idx < 0 or tile_idx >= crumbling_tiles.size():
		return false
	var entry := crumbling_tiles[tile_idx]
	if bool(entry.get("collapsed", false)):
		return false
	entry["collapsed"] = true
	var nd := entry["node"] as Node3D
	if is_instance_valid(nd):
		nd.position.y = float(entry["base_y"]) - 0.55
		nd.rotation_degrees = Vector3(16.0, 8.0, -12.0)
	if AudioManager != null:
		AudioManager.play_sfx("sfx_wall_crack_warn", 0.04, -2.5)
	crumble_tile_collapsed.emit(tile_idx)
	return true


func examine_accord_mural(mural_idx: int) -> Dictionary:
	murals_examined = maxi(murals_examined + 1, mural_idx + 1)
	if QuestManager != null:
		QuestManager.set_poi_flag("drakeperch_murals_examined", murals_examined)
		QuestManager.set_quest_progress("msq_act2_drakeperch_spire", 1, 0, true)
	mural_deciphered.emit(mural_idx)
	show_bronze_dialogue(
		"FIRST ACCORD MURAL",
		"[CARVED BRONZE RELIEF]",
		"'When magma and storm fracture the Kindle Ring, the Sky Apex shall awaken atop Pteros Peak and part the caldera heavens.'"
	)
	return { "ok": true, "murals_examined": murals_examined }


func trigger_rooftop_legendary_awakening(force_shiny: bool = false, instant_showcase: bool = false) -> Dictionary:
	## Routes rooftop Sky Apex reveal through LegendaryEncounterDirector's shiny roll + low-angle framing,
	## then animates the legendary ascending and streaking across the skybox!
	var roll: Dictionary = spire_legendary_data.call("roll_encounter_shiny", null, force_shiny) as Dictionary
	var is_sh: bool = bool(roll.get("is_shiny", false))
	rooftop_awakened = true
	if is_instance_valid(_legendary_sprite) and is_sh:
		ShinyVisuals.apply_to_sprite_3d(_legendary_sprite, "rayquaza", true, false)
		spawn_shiny_starburst_at(Vector3(0.0, 3.1, -2.0), 1.25, instant_showcase)
	if AudioManager != null:
		AudioManager.play_cry("rayquaza", 0.94)
		AudioManager.play_sfx("sfx_shrine_awaken", 0.0, -1.5)

	# Show Carved Aged-Bronze Dialogue Beat through LegendaryEncounterDirector!
	if is_instance_valid(director):
		director._show_carved_bronze_dialogue(
			"Rayquaza",
			"rayquaza",
			72,
			"[SKY APEX AWAKENING]",
			"SKREEEE-AAAHH!! Emerald storm-winds erupt across Pteros Peak Spire as Rayquaza tears open the firmament and streaks toward Caldera!",
			is_sh,
			spire_legendary_data
		)

	if not instant_showcase and is_instance_valid(_legendary_sprite) and is_inside_tree():
		var tw := create_tween()
		tw.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		tw.tween_property(_legendary_sprite, "position", Vector3(8.5, 11.5, -18.0), 1.15)

	if QuestManager != null:
		QuestManager.set_poi_flag("drakeperch_rooftop_awakened", true)
		QuestManager.complete_quest("msq_act2_drakeperch_spire", not instant_showcase)
	rooftop_legendary_fled_skybox.emit("rayquaza", is_sh)
	landmark_legendary_triggered.emit("rayquaza", is_sh)
	_refresh_spire_hint_bar()
	return { "ok": true, "species_id": "rayquaza", "is_shiny": is_sh, "roll": roll }


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_dialogue_layer):
		super._unhandled_input(event)
		return
	if input_locked or is_instance_valid(_modal_layer):
		return
	if SyndicateStoryDirector != null and (SyndicateStoryDirector.is_playing() or SyndicateStoryDirector.is_dialogue_open()):
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return_to_overworld_zone("res://scenes/overworld/drakeperch.tscn")
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_T:
		get_viewport().set_input_as_handled()
		if is_instance_valid(tm_capsule) and not tm_capsule.is_collected:
			tm_capsule.collect(true)
		elif is_instance_valid(relic_chest) and not relic_chest.is_collected:
			relic_chest.collect(true)
		else:
			show_bronze_dialogue("PTEROS PEAK SPIRE", "[TREASURE CLEARED]", "Both TM21 Air Slash and the Leftovers Relic Chest have been collected.")
		return
	var is_interact := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact")) or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_E)
	if is_interact:
		get_viewport().set_input_as_handled()
		if murals_examined < 1:
			examine_accord_mural(0)
			_refresh_spire_hint_bar()
		elif not rooftop_awakened:
			trigger_rooftop_legendary_awakening(false, DisplayServer.get_name() == "headless")
		else:
			show_bronze_dialogue("SKY ALTAR", "[FIRST ACCORD]", "Rayquaza roosts at Sky-Spine Pillar. Once you're Champion, scan for the Storm-Glass Prism at the gate west of this spire. The prism opens the way up.")


func stage_rooftop_showcase() -> void:
	## Deterministic framing for 80b_drakeperch_spire_rooftop.png!
	step_on_crumble_tile(0)
	trigger_rooftop_legendary_awakening(false, true)
	if QuestManager != null:
		QuestManager.show_quest_toast_pinned(
			"PTEROS PEAK SPIRE",
			"Sky Apex awakened! Track Rayquaza across the skies.",
			"SKY ALTAR",
			false
		)

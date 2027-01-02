class_name ObsidianOssuary
extends LandmarkStageBase

## Side-Mission POI #3 & Extinction Memorial Sanctuary — Bone Cathedral
## (res://scenes/pois/ObsidianOssuary.tscn).
##
## Features:
##  - Side Quest (`side_obsidian_ossuary`): recover stolen Bronze Heirloom -> clear fog -> static Phantom encounter.
##  - Extinction Mode Stone Monument: automatically inscribes every fallen Extinction partner onto
##    a carved-bronze memorial plaque displaying species sprite, nickname, level, and location/opponent of defeat.
##  - Subtle crimson-bronze HUD badge (`btn_crimson_bronze.png`) when Extinction Mode is active.

signal heirloom_recovered
signal ossuary_fog_cleared
signal phantom_encounter_started(battle_context: Dictionary)
signal memorial_plaque_opened(record_count: int)
signal chrono_rift_portal_opened(ui: ChronoRiftUI)
signal chrono_rift_portal_closed
signal echoes_accord_climax_completed(result: Dictionary)
signal spiritomb_cairn_triggered(payload: Dictionary)

const CHRONO_RIFT_UI_SCENE := "res://ui/ChronoRiftUI.tscn"

var heirloom_found: bool = false
var fog_cleared: bool = false
@export var auto_trigger_roamer_cutscene: bool = true
var _phantom_sprite: Sprite3D = null
var _thief_sprite: Sprite3D = null
var _memorial_modal_layer: CanvasLayer = null
var _extinction_hud_badge: PanelContainer = null
var chrono_rift_archway: Node3D = null
var _chrono_vortex_ring: MeshInstance3D = null
var _chrono_vortex_inner: MeshInstance3D = null
var _chrono_veil_mesh: MeshInstance3D = null
var _chrono_corrupted_spark: MeshInstance3D = null
var _chrono_vortex_light: OmniLight3D = null
var _chrono_archway_stabilized: bool = false
var _chrono_rift_ui: ChronoRiftUI = null
var _chrono_anim_time: float = 0.0
var _orin_ossuary_sprite: Sprite3D = null
var _accord_tablet_prop: Node3D = null
var hallowed_cairn_node: Node3D = null
var hallowed_cairn_area: Area3D = null
var _cairn_mist_particles: GPUParticles3D = null
var _cairn_violet_light: OmniLight3D = null
var _cairn_choice_modal: CanvasLayer = null
var _cairn_last_toast: String = ""


func _ready() -> void:
	landmark_id = "obsidian_ossuary"
	landmark_title = "BONE CATHEDRAL"
	landmark_subtitle = "EXTINCTION MEMORIAL · TAR-PIT SANCTUARY" if ExtinctionManager.is_active() else "TAR-PIT GRAVEYARD"
	super._ready()
	if QuestManager != null:
		heirloom_found = bool(QuestManager.get_poi_flag("ossuary_heirloom_found", false))
		fog_cleared = bool(QuestManager.get_poi_flag("ossuary_fog_cleared", false))
		if not fog_cleared and not QuestManager.is_quest_completed("side_obsidian_ossuary"):
			if not QuestManager.is_quest_active("side_obsidian_ossuary"):
				QuestManager.start_quest("side_obsidian_ossuary", false)
	_apply_fog_state()
	_sync_extinction_hud_badge()
	if GameState != null and not GameState.homage_event_resolved.is_connected(_on_homage_resolved):
		GameState.homage_event_resolved.connect(_on_homage_resolved)
	refresh_hallowed_cairn()
	var rift_ready := is_instance_valid(chrono_rift_archway) and chrono_rift_archway.visible
	var hint_str := "[E] CAIRN  ·  [R] CHRONO-RIFT  ·  [O] BASIL CALIBRATE  ·  [H] HEIRLOOM  ·  [M] MEMORIAL  ·  [ESC] EXIT" if rift_ready else "[E] CAIRN  ·  [O] BASIL  ·  [H] HEIRLOOM/PHANTOM  ·  [M] MEMORIAL  ·  [ESC] EXIT"
	add_action_hint_bar(hint_str)
	if auto_trigger_roamer_cutscene:
		call_deferred("_try_auto_roamer_cutscene")
	call_deferred("_try_auto_echoes_accord_climax")


func _try_auto_echoes_accord_climax() -> void:
	if SideStoryManager != null and SideStoryManager.has_pending_echoes_accord_climax():
		await play_echoes_of_the_accord_climax_cutscene({ "fast_mode": DisplayServer.get_name() == "headless", "auto_save": true })


func _exit_tree() -> void:
	if is_instance_valid(_cairn_choice_modal):
		_cairn_choice_modal.queue_free()
		_cairn_choice_modal = null
	if GameState != null and GameState.homage_event_resolved.is_connected(_on_homage_resolved):
		GameState.homage_event_resolved.disconnect(_on_homage_resolved)
	super._exit_tree()


func _on_homage_resolved(event_id: String, _outcome: String, _summary: Dictionary) -> void:
	if event_id == "spiritomb_cairn":
		refresh_hallowed_cairn()


func _try_auto_roamer_cutscene() -> void:
	if RoamingCutsceneDirector != null and bool(RoamingCutsceneDirector.can_trigger_cutscene("event_sinnoh_roamers", "mesprit").get("ok", false)):
		await trigger_roamer_cutscene()


func trigger_roamer_cutscene(options: Dictionary = {}) -> Dictionary:
	if RoamingCutsceneDirector == null:
		return { "ok": false, "reason": "no_director" }
	var opts := options.duplicate(true)
	opts["sub_key"] = "mesprit"
	return await RoamingCutsceneDirector.play_cutscene("event_sinnoh_roamers", self, opts)


func _get_default_env_colors() -> Dictionary:
	return {
		"bg": Color("#0D0918"),
		"ambient": Color("#5A4B7C"),
		"ambient_energy": 0.88,
		"sun_color": Color("#C6B4F0"),
		"sun_energy": 1.05,
		"sun_rot": Vector3(-40.0, -24.0, 0.0),
		"fog_enabled": true,
		"fog_color": Color("#1A122C"),
		"fog_density": 0.018,
		"glow_intensity": 0.54,
	}


func _build_landmark_geometry() -> void:
	## Handcrafted 16-bit HD-2D Tar-Pit Memorial Sanctuary matching Caldera Observatory &
	## Basalt Chasm Chrono-Rift (curved circular obsidian dais, fluted memorial columns,
	## eternal pixel-flame spirit braziers, weathered monolith cairns, and astral sky backdrop).
	var dais_mat := make_px_mat("res://assets/tiles/legendary_shrines/floor_ancient_ruin.png", Color("#4C4462"), Vector3(4.5, 4.5, 1.0), 0.86)
	var riser_mat := make_px_mat("res://assets/tiles/legendary_shrines/altar_step_riser.png", Color("#3C354D"), Vector3(10.0, 1.0, 1.0), 0.88)
	var tar_mat := make_px_mat("res://assets/tiles/legendary_shrines/floor_abyssal_cave.png", Color("#1C1530"), Vector3(7.0, 7.0, 1.0), 0.24, Color("#4E268A"), 0.42)
	var tomb_mat := make_px_mat("res://assets/tiles/legendary_shrines/pillar_carved_basalt.png", Color("#48425E"), Vector3(1.5, 2.0, 1.0), 0.82)
	var mon_mat := make_px_mat("res://assets/tiles/legendary_shrines/pillar_carved_basalt.png", Color("#38324A"), Vector3(1.8, 2.2, 1.0), 0.78)
	var bronze_mat := make_pixel_preset_mat("bronze_riveted_band", Color("#D0A25C"), Vector3(1.6, 1.0, 1.0), true)

	# 1. Atmospheric Panoramic Twilight-Chasm Backdrop (zero flat solid purple void!)
	var bg_p := "res://assets/tiles/legendary_domains/bg_basalt_chasm_rift.png"
	if ResourceLoader.exists(bg_p):
		var bg_q := MeshInstance3D.new()
		bg_q.name = "OssuaryTwilightBackdrop"
		var bqm := QuadMesh.new()
		bqm.size = Vector2(36.0, 20.25)
		bg_q.mesh = bqm
		bg_q.position = Vector3(0.0, 3.2, -13.8)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_texture = ResourceLoader.load(bg_p) as Texture2D
		bmat.albedo_color = Color("#7A6CA0")
		bmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.disable_fog = true
		bg_q.material_override = bmat
		bg_q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage_root.add_child(bg_q)

	# 2. Deep Shimmering Tar-Pit Perimeter + Sculpted 64-Segment Circular Sanctuary Dais & Approach Causeway
	add_plane(stage_root, Vector2(34.0, 28.0), Vector3(0.0, -0.35, -2.0), tar_mat)
	add_cyl(stage_root, 5.45, 5.85, 0.46, 48, Vector3(0.0, -0.10, -0.85), riser_mat, Vector3.ZERO, false)
	add_cyl(stage_root, 5.20, 5.24, 0.08, 48, Vector3(0.0, 0.14, -0.85), dais_mat, Vector3.ZERO, false)

	var rim_torus := MeshInstance3D.new()
	rim_torus.name = "OssuaryDaisBronzeRim"
	var rtm := TorusMesh.new()
	rtm.inner_radius = 5.12
	rtm.outer_radius = 5.30
	rtm.rings = 48
	rtm.ring_segments = 10
	rim_torus.mesh = rtm
	rim_torus.position = Vector3(0.0, 0.17, -0.85)
	rim_torus.material_override = bronze_mat
	stage_root.add_child(rim_torus)

	# Carved Circular Altar Disc Inlay at Center Sanctuary
	var altar_p := "res://assets/tiles/legendary_domains/altar_basalt_chasm_rift.png"
	if ResourceLoader.exists(altar_p):
		var ad := MeshInstance3D.new()
		ad.name = "OssuaryCarvedRuneDisc"
		var apm := PlaneMesh.new()
		apm.size = Vector2(7.6, 7.6)
		ad.mesh = apm
		ad.position = Vector3(0.0, 0.186, -0.85)
		var amat := StandardMaterial3D.new()
		amat.albedo_texture = ResourceLoader.load(altar_p) as Texture2D
		amat.albedo_color = Color("#B8A4DA")
		amat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		amat.roughness = 0.88
		ad.material_override = amat
		ad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage_root.add_child(ad)

	# South Approach Stone Causeway bridging cleanly onto the Circular Dais
	add_box(stage_root, Vector3(3.8, 0.36, 3.6), Vector3(0.0, -0.02, 4.1), dais_mat)
	for sx: float in [-1.92, 1.92]:
		add_box(stage_root, Vector3(0.18, 0.44, 3.5), Vector3(sx, 0.04, 4.1), bronze_mat)

	# 3. Grand Extinction Memorial Stele (Fluted Columns, Carved Bronze Cornice & Engraved Crest Plaque!)
	var mon_root := Node3D.new()
	mon_root.name = "ExtinctionMemorialMonument"
	mon_root.position = Vector3(0.0, 0.18, -4.55)
	stage_root.add_child(mon_root)
	add_cyl(mon_root, 1.95, 2.15, 0.24, 16, Vector3(0.0, 0.12, 0.0), tomb_mat)
	add_box(mon_root, Vector3(2.25, 2.72, 0.56), Vector3(0.0, 1.56, -0.35), mon_mat)
	for fx: float in [-1.18, 1.18]:
		add_cyl(mon_root, 0.22, 0.28, 2.84, 10, Vector3(fx, 1.62, -0.25), tomb_mat)
		add_cyl(mon_root, 0.30, 0.24, 0.18, 10, Vector3(fx, 3.06, -0.25), bronze_mat)
	add_box(mon_root, Vector3(2.82, 0.26, 0.74), Vector3(0.0, 3.16, -0.32), bronze_mat)
	add_box(mon_root, Vector3(1.86, 1.92, 0.10), Vector3(0.0, 1.66, -0.04), bronze_mat)
	var crest_p := "res://assets/interiors/guild_crest_plaque.png"
	if ResourceLoader.exists(crest_p):
		HD2DEnvironment.add_quad_screen(mon_root, Vector2(1.56, 1.18), Vector3(0.0, 1.72, 0.03), HD2DEnvironment.make_framed_poster_mat(crest_p))
	# Twin Eternal Memorial Braziers with real Pixel-Art Flames flanking the Stele!
	for b_side: float in [-1.85, 1.85]:
		add_brazier(stage_root, Vector3(b_side, 0.18, -4.15), Color("#FF883C"), 1.25)

	# 4. Sculpted Ancient Obsidian Memorial Pillars & Spectral Violet Spirit Braziers (zero flat blocks/cylinders!)
	for side: float in [-1.0, 1.0]:
		for i in range(3):
			var pz := 2.35 - float(i) * 2.35
			var px := side * (4.15 - (0.30 if i == 2 else 0.0))
			# Stepped weathered headstone monolith with bronze cap
			add_cyl(stage_root, 0.48, 0.58, 0.22, 8, Vector3(px, 0.28, pz), tomb_mat)
			add_cyl(stage_root, 0.28, 0.36, 1.55, 8, Vector3(px, 1.12, pz), mon_mat)
			add_cyl(stage_root, 0.34, 0.28, 0.14, 8, Vector3(px, 1.94, pz), bronze_mat)
			# Real Pixel-Flame Spectral Violet Spirit Brazier beside each memorial stone!
			add_brazier(stage_root, Vector3(side * (3.15 - (0.25 if i == 2 else 0.0)), 0.18, pz + 0.30), Color("#B468FF"), 0.82)

	# 5. Drifting Spectral Violet & Antique-Gold Pixel Sparkle Motes
	var mote_img := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	mote_img.fill(Color(0, 0, 0, 0))
	for mp: Vector2i in [Vector2i(2, 0), Vector2i(2, 4), Vector2i(0, 2), Vector2i(4, 2), Vector2i(2, 1), Vector2i(2, 3), Vector2i(1, 2), Vector2i(3, 2), Vector2i(2, 2)]:
		var ma := 1.0 if mp == Vector2i(2, 2) else (0.78 if (absi(mp.x - 2) + absi(mp.y - 2) == 1) else 0.42)
		mote_img.set_pixelv(mp, Color(1.0, 1.0, 1.0, ma))
	var mote_tex := ImageTexture.create_from_image(mote_img)
	var gp := GPUParticles3D.new()
	gp.name = "OssuarySpiritMotes"
	gp.amount = 34
	gp.lifetime = 3.6
	gp.preprocess = 1.8
	gp.position = Vector3(0.0, 1.6, -0.8)
	var gpm := ParticleProcessMaterial.new()
	gpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	gpm.emission_box_extents = Vector3(5.2, 1.6, 4.6)
	gpm.direction = Vector3(0.0, 1.0, 0.0)
	gpm.spread = 24.0
	gpm.initial_velocity_min = 0.22
	gpm.initial_velocity_max = 0.55
	gpm.gravity = Vector3(0.0, 0.05, 0.0)
	gp.process_material = gpm
	var gqm := QuadMesh.new()
	gqm.size = Vector2(0.12, 0.12)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_texture = mote_tex
	gmat.albedo_color = Color("#C48AFF", 0.85)
	gmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	gmat.disable_fog = true
	gqm.material = gmat
	gp.draw_pass_1 = gqm
	stage_root.add_child(gp)

	add_omni(stage_root, Vector3(0.0, 2.8, -0.8), Color("#B896FF"), 1.35, 11.5)

	# Overworld TM Capsule: TM25 Shadow Ball resting beside the east spirit lantern!
	spawn_tm_capsule("tm_shadow_ball", "obsidian_ossuary_tm25", Vector3(2.35, 0.18, 2.75))

	# Post-Game Chrono-Rift Archway (East Sanctuary Alcove — houses all 40 mainline Rift Legendaries!)
	_build_chrono_rift_archway(tomb_mat, bronze_mat)

	# Event G: Weathered Hallowed Cairn (West Ossuary Alcove — Odd Keystone -> Spiritomb Lv. 50)
	_build_hallowed_cairn(tomb_mat, bronze_mat)

	spawn_player_at(Vector3(0.0, 0.18, 3.25), 3)
	_thief_sprite = spawn_creature_3d("velorix", Vector3(-1.85, 0.18, 0.65), 1.55, false, false, 0.07)
	_phantom_sprite = spawn_creature_3d("giratina", Vector3(0.0, 0.58, -2.55), 2.85, false, false, 0.10)
	_phantom_sprite.visible = false


func _build_chrono_rift_archway(tomb_mat: Material, bronze_mat: Material) -> void:
	chrono_rift_archway = Node3D.new()
	chrono_rift_archway.name = "ChronoRiftArchway"
	chrono_rift_archway.position = Vector3(3.05, 0.12, -2.05)
	chrono_rift_archway.rotation_degrees = Vector3(0.0, -24.0, 0.0)
	stage_root.add_child(chrono_rift_archway)

	var vortex_purple := make_px_mat("", Color("#C068FF"), Vector3.ONE, 0.20, Color("#9638FF"), 2.35)
	vortex_purple.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var vortex_gold := make_px_mat("", Color("#FFE278"), Vector3.ONE, 0.20, Color("#F4A236"), 2.15)
	vortex_gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var veil_mat := make_px_mat("", Color("#1C0E34"), Vector3.ONE, 0.15, Color("#5E26B8"), 1.35)
	veil_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# Stepped carved-obsidian pedestal + twin pillars + bronze lintel arch
	add_box(chrono_rift_archway, Vector3(2.55, 0.22, 1.15), Vector3(0.0, 0.11, 0.0), tomb_mat)
	for side: float in [-0.95, 0.95]:
		add_box(chrono_rift_archway, Vector3(0.36, 2.55, 0.42), Vector3(side, 1.48, 0.0), tomb_mat)
		add_box(chrono_rift_archway, Vector3(0.42, 0.16, 0.48), Vector3(side, 2.78, 0.0), bronze_mat)
	add_box(chrono_rift_archway, Vector3(2.42, 0.28, 0.50), Vector3(0.0, 2.94, 0.0), bronze_mat)
	# Glowing amber keystone diamond at arch crown
	add_box(chrono_rift_archway, Vector3(0.28, 0.28, 0.28), Vector3(0.0, 3.12, 0.12), vortex_gold, Vector3(0.0, 0.0, 45.0), false)

	var v_center := Vector3(0.0, 1.54, 0.0)
	# Temporal vortex disc & counter-rotating rings inside the archway
	_chrono_veil_mesh = add_cyl(chrono_rift_archway, 0.72, 0.72, 0.06, 20, v_center, veil_mat, Vector3(90.0, 0.0, 0.0), false)

	_chrono_vortex_ring = MeshInstance3D.new()
	var tm1 := TorusMesh.new()
	tm1.inner_radius = 0.68
	tm1.outer_radius = 0.78
	tm1.rings = 32
	_chrono_vortex_ring.mesh = tm1
	_chrono_vortex_ring.position = v_center + Vector3(0.0, 0.0, 0.05)
	_chrono_vortex_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_chrono_vortex_ring.material_override = vortex_purple
	chrono_rift_archway.add_child(_chrono_vortex_ring)

	_chrono_vortex_inner = MeshInstance3D.new()
	var tm2 := TorusMesh.new()
	tm2.inner_radius = 0.40
	tm2.outer_radius = 0.48
	tm2.rings = 24
	_chrono_vortex_inner.mesh = tm2
	_chrono_vortex_inner.position = v_center + Vector3(0.0, 0.0, 0.09)
	_chrono_vortex_inner.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_chrono_vortex_inner.material_override = vortex_gold
	chrono_rift_archway.add_child(_chrono_vortex_inner)

	# Deeper Corrupted Rift harmonic core diamond (revealed when archway stabilizes at Step 4!)
	var corrupt_mat := make_px_mat("", Color("#E040FB"), Vector3.ONE, 0.14, Color("#C724FF"), 2.8)
	corrupt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_chrono_corrupted_spark = add_box(chrono_rift_archway, Vector3(0.24, 0.24, 0.24), v_center + Vector3(0.0, 0.0, 0.14), corrupt_mat, Vector3(45.0, 45.0, 0.0), false)
	_chrono_corrupted_spark.name = "CorruptedRiftTeaseSpark"
	_chrono_corrupted_spark.visible = false

	_chrono_vortex_light = add_omni(chrono_rift_archway, v_center + Vector3(0.0, 0.0, 0.45), Color("#BA6AFF"), 2.3, 7.6)

	# Archivist Basil beside the Chrono-Rift Archway (arrives once Echoes of the Accord Step >= 1)
	_orin_ossuary_sprite = spawn_character_3d("lorekeeper", Vector3(1.65, 0.12, -1.55), 0, 1.50)
	_orin_ossuary_sprite.name = "ArchivistOrinOssuarySprite"
	_orin_ossuary_sprite.visible = false

	# Final Accord Lore Tablet monolith (unlocked at Step 4 after Eternatus!)
	_accord_tablet_prop = Node3D.new()
	_accord_tablet_prop.name = "FinalAccordLoreTablet"
	_accord_tablet_prop.position = Vector3(1.65, 0.12, -3.15)
	_accord_tablet_prop.visible = false
	stage_root.add_child(_accord_tablet_prop)
	add_box(_accord_tablet_prop, Vector3(0.86, 1.25, 0.22), Vector3(0.0, 0.62, 0.0), tomb_mat)
	add_box(_accord_tablet_prop, Vector3(0.70, 0.92, 0.06), Vector3(0.0, 0.64, 0.11), bronze_mat)
	add_omni(_accord_tablet_prop, Vector3(0.0, 0.95, 0.35), Color("#FFE278"), 1.6, 4.8)

	refresh_chrono_rift_archway()


func is_chrono_archway_stabilized() -> bool:
	return _chrono_archway_stabilized


func set_stabilized_visual(stabilized: bool) -> void:
	## Shifts the Chrono-Rift Archway from volatile purple distortion into serene cyan-gold
	## Chrono-Loom harmony and exposes the deeper Corrupted Rift diamond core!
	_chrono_archway_stabilized = stabilized
	var ring_mat := make_px_mat(
		"",
		Color("#63E2FF") if stabilized else Color("#C068FF"),
		Vector3.ONE,
		0.18,
		Color("#34C8FF") if stabilized else Color("#9638FF"),
		2.55 if stabilized else 2.35
	)
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var inner_mat := make_px_mat(
		"",
		Color("#FFF4B2") if stabilized else Color("#FFE278"),
		Vector3.ONE,
		0.18,
		Color("#FFBE3B") if stabilized else Color("#F4A236"),
		2.45 if stabilized else 2.15
	)
	inner_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var veil_mat := make_px_mat(
		"",
		Color("#0E2842") if stabilized else Color("#1C0E34"),
		Vector3.ONE,
		0.15,
		Color("#2CB8E8") if stabilized else Color("#5E26B8"),
		1.55 if stabilized else 1.35
	)
	veil_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	if is_instance_valid(_chrono_vortex_ring):
		_chrono_vortex_ring.material_override = ring_mat
	if is_instance_valid(_chrono_vortex_inner):
		_chrono_vortex_inner.material_override = inner_mat
	if is_instance_valid(_chrono_veil_mesh):
		_chrono_veil_mesh.material_override = veil_mat
	if is_instance_valid(_chrono_vortex_light):
		_chrono_vortex_light.light_color = Color("#72EEFF") if stabilized else Color("#BA6AFF")
		_chrono_vortex_light.light_energy = 2.65 if stabilized else 2.30
	if is_instance_valid(_chrono_corrupted_spark):
		_chrono_corrupted_spark.visible = stabilized


func refresh_chrono_rift_archway() -> bool:
	var archway_active: bool = (SideStoryManager != null and SideStoryManager.is_chrono_rift_archway_active()) \
		or (ChronoRiftManager != null and ChronoRiftManager.is_postgame_unlocked())
	if is_instance_valid(chrono_rift_archway):
		chrono_rift_archway.visible = archway_active
	if is_instance_valid(_orin_ossuary_sprite):
		_orin_ossuary_sprite.visible = (SideStoryManager != null and SideStoryManager.is_orin_at_ossuary())
	if is_instance_valid(_accord_tablet_prop):
		_accord_tablet_prop.visible = (SideStoryManager != null and SideStoryManager.is_accord_lore_tablet_unlocked())
	var is_stab: bool = (SideStoryManager != null and SideStoryManager.get_step(SideStoryManager.STORY_ECHOES_ACCORD) >= 4) \
		or (GameState != null and bool(GameState.side_story_meta.get("chrono_archway_stabilized", false)))
	set_stabilized_visual(is_stab)
	return archway_active


func play_echoes_of_the_accord_climax_cutscene(options: Dictionary = {}) -> Dictionary:
	## Runs the post-Eternatus Bone Cathedral Climax cutscene via SideStoryManager:
	## pans to the Chrono-Rift Archway, fires the cyan-white-gold aura_pillar stabilization pulse,
	## switches the archway into serene stabilized harmony + Corrupted Rift spark, unlocks the
	## Final Accord Lore Tablet, records the West Alcove Museum Plaque, and awards +15 Relic Shards!
	if SideStoryManager == null:
		return { "ok": false, "reason": "no_side_story_manager" }
	if is_instance_valid(_orin_ossuary_sprite):
		_orin_ossuary_sprite.visible = true
	if is_instance_valid(chrono_rift_archway):
		chrono_rift_archway.visible = true

	var opts := options.duplicate(true)
	opts["scene_node"] = self
	opts["on_stabilize_archway"] = func() -> void:
		set_stabilized_visual(true)

	var res: Dictionary = await SideStoryManager.play_echoes_of_the_accord_climax(
		self,
		_orin_ossuary_sprite,
		chrono_rift_archway,
		camera,
		opts
	)
	refresh_chrono_rift_archway()
	if bool(res.get("ok", false)):
		echoes_accord_climax_completed.emit(res.duplicate(true))
	return res


func run_orin_tier_calibration(tier_id: String = "", pin_banner: bool = false) -> Dictionary:
	## Runs Archivist Basil's short shrine calibration event for a Chrono-Rift tier (2-3 lines of Basil lore)
	## and unlocks the next sequential tier in ChronoRiftUI.tscn!
	if SideStoryManager == null:
		return { "ok": false, "reason": "no_side_story_manager" }
	var tid := tier_id.strip_edges().to_lower()
	if tid.is_empty():
		tid = SideStoryManager.get_next_calibratable_tier()
	var res := SideStoryManager.complete_tier_calibration(tid, false, pin_banner)
	refresh_chrono_rift_archway()
	if bool(res.get("ok", false)):
		var orin_p := SideStoryManager.get_portrait_texture(SideStoryManager.STORY_ECHOES_ACCORD, "orin")
		var dlgs: Array = res.get("dialogue", []) as Array
		if not dlgs.is_empty() and dlgs[0] is Dictionary:
			var first_d: Dictionary = dlgs[0] as Dictionary
			show_bronze_dialogue(
				str(first_d.get("speaker", "ARCHIVIST BASIL")),
				str(first_d.get("title_tag", "CHRONO-RIFT CALIBRATED")),
				str(first_d.get("text", "The archway's harmonic resonance has locked in!")),
				orin_p
			)
	return res


func inspect_accord_lore_tablet() -> Dictionary:
	if SideStoryManager == null:
		return { "unlocked": false }
	var tab := SideStoryManager.get_accord_lore_tablet_data()
	if bool(tab.get("unlocked", false)):
		var orin_p := SideStoryManager.get_portrait_texture(SideStoryManager.STORY_ECHOES_ACCORD, "orin")
		show_bronze_dialogue("FINAL ACCORD LORE TABLET", str(tab.get("title", "")), str(tab.get("text", "")), orin_p)
	return tab


func _on_landmark_process(delta: float) -> void:
	if is_instance_valid(chrono_rift_archway) and chrono_rift_archway.visible:
		_chrono_anim_time += delta
		if is_instance_valid(_chrono_vortex_ring):
			_chrono_vortex_ring.rotation.z += delta * 1.25
		if is_instance_valid(_chrono_vortex_inner):
			_chrono_vortex_inner.rotation.z -= delta * 1.95
		if is_instance_valid(_chrono_corrupted_spark) and _chrono_corrupted_spark.visible:
			_chrono_corrupted_spark.rotation.y += delta * 2.1
			_chrono_corrupted_spark.rotation.x += delta * 1.1
		if is_instance_valid(_chrono_vortex_light):
			_chrono_vortex_light.light_energy = (2.65 if _chrono_archway_stabilized else 2.1) + sin(_chrono_anim_time * 3.4) * 0.45


func _set_player_input_locked(locked: bool) -> void:
	set_input_locked(locked)
	if is_inside_tree():
		for grp in ["player", "overworld_player"]:
			for p in get_tree().get_nodes_in_group(grp):
				if is_instance_valid(p):
					if p.has_method("set_input_locked"):
						p.call("set_input_locked", locked)
					elif p.has_method("set_movement_locked"):
						p.call("set_movement_locked", locked)


func open_chrono_rift_portal() -> ChronoRiftUI:
	## Interacts with the Post-Game Chrono-Rift Archway to open ChronoRiftUI.tscn.
	if is_instance_valid(_chrono_rift_ui):
		return _chrono_rift_ui
	refresh_chrono_rift_archway()
	_set_player_input_locked(true)
	var ps := load(CHRONO_RIFT_UI_SCENE) as PackedScene
	var ui: ChronoRiftUI = (ps.instantiate() as ChronoRiftUI) if ps != null else ChronoRiftUI.new()
	ui.name = "ChronoRiftUI"
	ui.perform_scene_change = perform_scene_change or is_live_standalone_scene()
	add_child(ui)
	_chrono_rift_ui = ui
	ui.closed.connect(_on_chrono_rift_ui_closed)
	ui.rift_battle_requested.connect(func(ctx: Dictionary) -> void:
		launch_landmark_battle(ctx, false)
	)
	chrono_rift_portal_opened.emit(ui)
	return ui


func close_chrono_rift_portal() -> void:
	if is_instance_valid(_chrono_rift_ui):
		_chrono_rift_ui.close_portal()
	else:
		_set_player_input_locked(false)


func _on_chrono_rift_ui_closed() -> void:
	_chrono_rift_ui = null
	_set_player_input_locked(false)
	chrono_rift_portal_closed.emit()


func _sync_extinction_hud_badge() -> void:
	if is_instance_valid(_extinction_hud_badge):
		_extinction_hud_badge.queue_free()
		_extinction_hud_badge = null
	if not ExtinctionManager.is_active() or _hud_layer == null:
		return
	_extinction_hud_badge = ExtinctionManager.build_crimson_hud_badge(false)
	_extinction_hud_badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_extinction_hud_badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_extinction_hud_badge.offset_left = -126.0
	_extinction_hud_badge.offset_right = -6.0
	_extinction_hud_badge.offset_top = 6.0
	_extinction_hud_badge.offset_bottom = 22.0
	_hud_layer.add_child(_extinction_hud_badge)


func open_memorial_plaque_modal() -> CanvasLayer:
	## Opens the Carved-Bronze Bone Cathedral Memorial Stone Plaque listing every fallen
	## Extinction Mode partner with sprite, nickname, level, location, and opponent of defeat.
	close_memorial_plaque_modal()
	var records := ExtinctionManager.get_memorial_records()
	var fnt := MesozoicUIStyle.get_pixel_font()
	var title_fnt := MesozoicUIStyle.get_title_font()

	_memorial_modal_layer = CanvasLayer.new()
	_memorial_modal_layer.name = "ObsidianOssuaryMemorialModal"
	_memorial_modal_layer.layer = 92
	_memorial_modal_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_memorial_modal_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_memorial_modal_layer.add_child(root)

	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.03, 0.02, 0.05, 0.62)
	root.add_child(scrim)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)

	var card := PanelContainer.new()
	card.name = "MemorialMonumentCard"
	card.custom_minimum_size = Vector2(340.0, 198.0)
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0))
	cc.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	card.add_child(vb)

	# Crimson-Bronze Memorial Header Bar
	var hdr_bar := PanelContainer.new()
	hdr_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr_bar.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", 7.0, 3.0, 7.0, 3.0))
	vb.add_child(hdr_bar)

	var hdr_hb := HBoxContainer.new()
	hdr_hb.add_theme_constant_override("separation", 6)
	hdr_bar.add_child(hdr_hb)

	var hdr_title := Label.new()
	hdr_title.text = "☠ BONE CATHEDRAL — FALLEN PARTNERS MEMORIAL"
	hdr_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_title.add_theme_font_override("font", title_fnt)
	hdr_title.add_theme_font_size_override("font_size", 7)
	hdr_title.add_theme_color_override("font_color", Color("#FFE4C8"))
	hdr_hb.add_child(hdr_title)

	var cnt_pill := PanelContainer.new()
	cnt_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cnt_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 1.0, 5.0, 1.0))
	var cnt_l := Label.new()
	cnt_l.text = "%d INSCRIBED" % records.size()
	cnt_l.add_theme_font_override("font", title_fnt)
	cnt_l.add_theme_font_size_override("font_size", 5)
	cnt_l.add_theme_color_override("font_color", Color("#FF9E8A"))
	cnt_pill.add_child(cnt_l)
	hdr_hb.add_child(cnt_pill)

	# Inscribed Stone Entries Scroll List
	var tray := PanelContainer.new()
	tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tray.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tray.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 4.0, 5.0, 4.0))
	vb.add_child(tray)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(scroll)
	tray.add_child(scroll)

	var list_vb := VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 3)
	scroll.add_child(list_vb)

	if records.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "The Obsidian Stone stands silent. No fallen partners have been inscribed yet."
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_font_override("font", fnt)
		empty_lbl.add_theme_font_size_override("font_size", 6)
		empty_lbl.add_theme_color_override("font_color", Color("#B8AE9A"))
		list_vb.add_child(empty_lbl)
	else:
		for rec in records:
			var sp_id := str(rec.get("species_id", "kindlony")).to_lower()
			var nick := str(rec.get("display_name", sp_id.capitalize())).to_upper()
			var lv := int(rec.get("level", 1))
			var z_lbl := str(rec.get("fallen_zone", "Kindle Isles")).replace("_", " ").capitalize()
			var opp_lbl := str(rec.get("defeated_by", "Wild Mesozoic Encounter"))
			var is_sh := bool(rec.get("is_shiny", false))

			var row := PanelContainer.new()
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			row.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 6.0, 3.0, 6.0, 3.0))
			list_vb.add_child(row)

			var rhb := HBoxContainer.new()
			rhb.add_theme_constant_override("separation", 6)
			row.add_child(rhb)

			var bezel := PanelContainer.new()
			bezel.custom_minimum_size = Vector2(30.0, 30.0)
			bezel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			bezel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			bezel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_bronze", 2.0, 2.0, 2.0, 2.0))
			rhb.add_child(bezel)

			var spr := TextureRect.new()
			var tex := BW2SpriteAtlas.get_species_texture(sp_id)
			if tex == null:
				tex = FusionSpriteBuilder._resolve_base_texture(sp_id)
			spr.texture = tex
			spr.custom_minimum_size = Vector2(26.0, 26.0)
			spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spr.modulate = Color(0.86, 0.84, 0.94, 0.94)
			bezel.add_child(spr)

			var info_vb := VBoxContainer.new()
			info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			info_vb.add_theme_constant_override("separation", 2)
			rhb.add_child(info_vb)

			var top_line := Label.new()
			top_line.text = "%s%s  (%s)  ·  LV.%d" % ["★ " if is_sh else "", nick, sp_id.capitalize(), lv]
			top_line.add_theme_font_override("font", title_fnt)
			top_line.add_theme_font_size_override("font_size", 7)
			top_line.add_theme_color_override("font_color", Color("#FFE49C"))
			info_vb.add_child(top_line)

			var sub_line := Label.new()
			sub_line.text = "Fell at %s  —  Defeated by %s" % [z_lbl, opp_lbl]
			sub_line.add_theme_font_override("font", fnt)
			sub_line.add_theme_font_size_override("font_size", 6)
			sub_line.add_theme_color_override("font_color", Color("#D8C8B4"))
			info_vb.add_child(sub_line)

			var epitaph := Label.new()
			epitaph.text = "R.I.P."
			epitaph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			epitaph.add_theme_font_override("font", title_fnt)
			epitaph.add_theme_font_size_override("font_size", 6)
			epitaph.add_theme_color_override("font_color", Color("#E87664"))
			rhb.add_child(epitaph)

	# Bottom Footer & Close Button
	var foot_hb := HBoxContainer.new()
	foot_hb.add_theme_constant_override("separation", 6)
	vb.add_child(foot_hb)

	var epitaph_note := Label.new()
	epitaph_note.text = "\"Carved in volcanic basalt — their flame endures across every epoch.\""
	epitaph_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	epitaph_note.add_theme_font_override("font", fnt)
	epitaph_note.add_theme_font_size_override("font_size", 5)
	epitaph_note.add_theme_color_override("font_color", Color("#A89E8E"))
	foot_hb.add_child(epitaph_note)

	var close_btn := Button.new()
	close_btn.name = "CloseMemorialBtn"
	close_btn.text = "PAY RESPECTS [ESC]"
	close_btn.custom_minimum_size = Vector2(96.0, 17.0)
	close_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(close_btn, fnt, 5, false, true)
	close_btn.pressed.connect(close_memorial_plaque_modal)
	foot_hb.add_child(close_btn)

	memorial_plaque_opened.emit(records.size())
	return _memorial_modal_layer


func close_memorial_plaque_modal() -> void:
	if is_instance_valid(_memorial_modal_layer):
		_memorial_modal_layer.queue_free()
	_memorial_modal_layer = null


func _apply_fog_state() -> void:
	if is_instance_valid(world_env) and world_env.environment != null:
		world_env.environment.fog_density = 0.008 if fog_cleared else 0.036
		world_env.environment.ambient_light_energy = 0.96 if fog_cleared else 0.72
	if is_instance_valid(_phantom_sprite):
		_phantom_sprite.visible = fog_cleared and not GameState.is_species_caught("giratina")
	if is_instance_valid(_thief_sprite):
		_thief_sprite.visible = not heirloom_found


func recover_stolen_heirloom() -> Dictionary:
	heirloom_found = true
	if QuestManager != null:
		QuestManager.set_poi_flag("ossuary_heirloom_found", true)
		QuestManager.set_quest_progress("side_obsidian_ossuary", 1, 1, true)
	_apply_fog_state()
	heirloom_recovered.emit()
	show_bronze_dialogue(
		"OSSUARY CARETAKER",
		"[BRONZE HEIRLOOM RECOVERED]",
		"You pried our family's amber locket back from that mischievous shadow-thief! Return it to the censer to clear the tar-pit fog!"
	)
	return { "ok": true, "heirloom_found": true }


func clear_ossuary_fog_and_unlock_phantom() -> Dictionary:
	heirloom_found = true
	fog_cleared = true
	if QuestManager != null:
		QuestManager.set_poi_flag("ossuary_heirloom_found", true)
		QuestManager.set_poi_flag("ossuary_fog_cleared", true)
		QuestManager.complete_quest("side_obsidian_ossuary", true)
	_apply_fog_state()
	ossuary_fog_cleared.emit()
	return { "ok": true, "fog_cleared": true, "phantom_unlocked": true }


func trigger_static_phantom_encounter(force_shiny: bool = false, do_scene_change: bool = false) -> Dictionary:
	if GameState.is_species_caught("giratina"):
		show_bronze_dialogue("OSSUARY CENSER", "[STILL WATER]", "The censer is cold. For the first time in years, the water reflects the right number of people.")
		return { "ok": false, "reason": "already_caught" }
	if not fog_cleared:
		clear_ossuary_fog_and_unlock_phantom()
	var mon := GameState.create_creature("giratina", 68)
	mon["is_shiny"] = force_shiny
	var bctx := {
		"mode": "wild",
		"is_legendary": true,
		"can_catch": true,
		"is_shiny": force_shiny,
		"arena_theme": "epoch_observatory",
		"battle_bgm": "bgm_battle_legendary_temporal",
		"enemy_creature": mon,
		"landmark_id": landmark_id,
	}
	phantom_encounter_started.emit(bctx.duplicate(true))
	return launch_landmark_battle(bctx, do_scene_change)


func _build_hallowed_cairn(tomb_mat: Material, bronze_mat: Material) -> void:
	hallowed_cairn_node = Node3D.new()
	hallowed_cairn_node.name = "HallowedCairn"
	hallowed_cairn_node.position = Vector3(-2.85, 0.12, -2.55)
	stage_root.add_child(hallowed_cairn_node)

	# Weathered stacked stone cairn with hollow keystone niche
	add_cyl(hallowed_cairn_node, 0.92, 1.08, 0.28, 8, Vector3(0.0, 0.14, 0.0), tomb_mat)
	add_box(hallowed_cairn_node, Vector3(1.12, 0.95, 0.78), Vector3(0.0, 0.74, 0.0), tomb_mat)
	add_box(hallowed_cairn_node, Vector3(0.76, 0.42, 0.56), Vector3(0.0, 1.42, 0.0), tomb_mat)
	add_box(hallowed_cairn_node, Vector3(0.32, 0.34, 0.10), Vector3(0.0, 0.82, 0.38), bronze_mat)
	_cairn_violet_light = add_omni(hallowed_cairn_node, Vector3(0.0, 1.05, 0.55), Color("#B44CFF"), 1.35, 5.2)

	_cairn_mist_particles = GPUParticles3D.new()
	_cairn_mist_particles.name = "CairnPurpleMist"
	_cairn_mist_particles.position = Vector3(0.0, 0.95, 0.15)
	_cairn_mist_particles.amount = 32
	_cairn_mist_particles.lifetime = 1.6
	_cairn_mist_particles.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.65
	pm.gravity = Vector3(0.0, 0.85, 0.0)
	pm.initial_velocity_min = 0.45
	pm.initial_velocity_max = 1.25
	_cairn_mist_particles.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.24, 0.24)
	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color("#B852FF", 0.85)
	mmat.emission_enabled = true
	mmat.emission = Color("#9832FF")
	mmat.emission_energy_multiplier = 2.4
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = mmat
	_cairn_mist_particles.draw_pass_1 = qm
	hallowed_cairn_node.add_child(_cairn_mist_particles)

	hallowed_cairn_area = Area3D.new()
	hallowed_cairn_area.name = "HallowedCairnArea"
	hallowed_cairn_area.position = Vector3(0.0, 0.85, 0.0)
	var ccol := CollisionShape3D.new()
	var cshp := SphereShape3D.new()
	cshp.radius = 1.45
	ccol.shape = cshp
	hallowed_cairn_area.add_child(ccol)
	hallowed_cairn_node.add_child(hallowed_cairn_area)


func refresh_hallowed_cairn() -> bool:
	var active := GameState == null or not GameState.spiritomb_cairn_resolved
	if is_instance_valid(_cairn_violet_light):
		_cairn_violet_light.visible = active
	if is_instance_valid(hallowed_cairn_area):
		hallowed_cairn_area.set_deferred("monitoring", active)
		hallowed_cairn_area.set_deferred("monitorable", active)
	return active


func get_cairn_last_toast() -> String:
	return _cairn_last_toast


func interact_hallowed_cairn(auto_choice: String = "", do_scene_change: bool = false) -> Dictionary:
	if GameState != null and GameState.spiritomb_cairn_resolved:
		_cairn_last_toast = "The Hallowed Cairn stands silent. Its restless spirits have dispersed."
		show_bronze_dialogue("HALLOWED CAIRN", "[QUIET STONE]", _cairn_last_toast)
		return { "ok": false, "reason": "already_resolved", "message": _cairn_last_toast }

	if GameState == null or not GameState.has_odd_keystone:
		_cairn_last_toast = "A weathered stone cairn. Something feels like it fits inside the hollow... (Hint: Search the volcanic basalt rocks of Caldera Flats to find the ODD KEYSTONE!)"
		if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
			HUDToastManager.show_toast(_cairn_last_toast)
		if MissionManager != null and MissionManager.has_method("discover_spiritomb_hint_mission"):
			MissionManager.discover_spiritomb_hint_mission(false)
		show_bronze_dialogue("HALLOWED CAIRN", "[MISSING KEYSTONE]", _cairn_last_toast)
		return { "ok": false, "needs_keystone": true, "message": _cairn_last_toast }

	var dlg := "The ODD KEYSTONE trembles in your hand. Slot the Odd Keystone into the Hallowed Cairn?"
	var accept_fn := func() -> Dictionary:
		# Screen dims, purple mist erupts, Spiritomb's cry plays!
		if is_instance_valid(world_env) and world_env.environment != null:
			world_env.environment.ambient_light_energy = 0.28
		if is_instance_valid(_cairn_mist_particles):
			_cairn_mist_particles.emitting = true
		if is_instance_valid(_cairn_violet_light):
			_cairn_violet_light.light_energy = 3.6
		ClassicHomagePayloads.play_official_cry("spiritomb")
		_cairn_last_toast = "Purple mist erupts from the Hallowed Cairn! A furious Spiritomb materializes!"
		if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
			HUDToastManager.show_toast(_cairn_last_toast)
		var payload := ClassicHomagePayloads.build_spiritomb_cairn_payload()
		spiritomb_cairn_triggered.emit(payload)
		launch_landmark_battle(payload, do_scene_change)
		return { "ok": true, "choice": "slot", "started_battle": true, "payload": payload }

	var decline_fn := func() -> Dictionary:
		_cairn_last_toast = "You pull your hand back from the cold stone hollow."
		return { "ok": true, "choice": "leave", "started_battle": false }

	if auto_choice == "accept":
		return accept_fn.call()
	if auto_choice == "decline":
		return decline_fn.call()

	if is_instance_valid(_cairn_choice_modal):
		_cairn_choice_modal.queue_free()
	_cairn_choice_modal = ClassicHomagePayloads.show_choice_modal(
		self,
		"HALLOWED CAIRN",
		"ODD KEYSTONE READY",
		dlg,
		"SLOT KEYSTONE",
		"LEAVE",
		func() -> void: accept_fn.call(),
		func() -> void: decline_fn.call()
	)
	return { "ok": true, "choice": "prompted" }


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_memorial_modal_layer):
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			close_memorial_plaque_modal()
		return
	if is_instance_valid(_cairn_choice_modal) or is_instance_valid(_chrono_rift_ui):
		return
	if is_instance_valid(_dialogue_layer):
		super._unhandled_input(event)
		return
	if input_locked or (SyndicateStoryDirector != null and (SyndicateStoryDirector.is_playing() or SyndicateStoryDirector.is_dialogue_open())):
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return_to_overworld_zone("res://scenes/overworld/caldera_flats.tscn")
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_R and is_instance_valid(chrono_rift_archway) and chrono_rift_archway.visible:
			get_viewport().set_input_as_handled()
			open_chrono_rift_portal()
			return
		elif kc == KEY_M:
			get_viewport().set_input_as_handled()
			open_memorial_plaque_modal()
			return
		elif kc == KEY_O:
			get_viewport().set_input_as_handled()
			if SideStoryManager != null and SideStoryManager.is_accord_lore_tablet_unlocked():
				inspect_accord_lore_tablet()
			elif SideStoryManager != null and not SideStoryManager.get_next_calibratable_tier().is_empty():
				run_orin_tier_calibration("", false)
			elif SideStoryManager != null and SideStoryManager.get_step(SideStoryManager.STORY_ECHOES_ACCORD) == 0:
				show_bronze_dialogue("ARCHIVIST BASIL", "[ECHOES OF THE ACCORD]", "Earn at least 1 Accord Fusion Seal and speak with Archivist Basil at Kindle Museum to awaken the Chrono-Rift Archway!")
			else:
				show_bronze_dialogue("ARCHIVIST BASIL", "[COSMIC & CROWN READY]", "All three harmonics are calibrated! Step through the Chrono-Rift Archway ([R]) and quell Eternatus in the Cosmic & Crown tier!")
			return
		elif kc == KEY_H:
			get_viewport().set_input_as_handled()
			if not heirloom_found:
				recover_stolen_heirloom()
			elif not fog_cleared:
				clear_ossuary_fog_and_unlock_phantom()
				show_bronze_dialogue("OSSUARY CENSER", "[FOG CLEARED]", "The amber heirloom ignites the censer—the tar-pit mist parts to reveal a towering spectral silhouette!")
			else:
				trigger_static_phantom_encounter(false, perform_scene_change or is_live_standalone_scene())
			return
	var pressed := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
	if not pressed and event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_E:
		pressed = true
	if pressed:
		get_viewport().set_input_as_handled()
		# E stays bound to the cairn after resolution. R opens the archway.
		interact_hallowed_cairn("", perform_scene_change or DisplayServer.get_name() != "headless")

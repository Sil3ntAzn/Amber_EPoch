class_name KindleMuseum
extends LandmarkStageBase

## Side-Mission POI #4 — Kindle Natural History Hall & Trophy Wing (res://scenes/pois/KindleMuseum.tscn).
##
## Features:
##  - Dynamic Excavated Fossil Skeleton Displays synced to GameState.fossil_walls_excavated.
##  - Side Quest (`side_kindle_museum_critters`): 12 camouflaged creatures hidden among exhibits.
##  - East Wing: Archivist Basil (RelicAntiquarianNPC) & Glowing Amber Display Case.
##  - North & West Trophy Wing: 10 interactive carved-bronze wall plaques (TrophyPlaqueProp.tscn)
##    in progression order (fossil_triple_apex -> zekyushiram) + Centerpiece Grand Accord Pedestal
##    displaying `ACCORD SEALS: X / 10`, igniting the Eternal Amber Flame at 10/10, awarding the
##    Grand Accord Crown Key Item + 50 Relic Shards, and unlocking Archivist Basil's congratulatory beat!

signal hidden_critter_found(critter_index: int, total_found: int)
signal all_museum_critters_found(reward_res: Dictionary)
signal antiquarian_relics_claimed(result: Dictionary)
signal trophy_plaque_opened(boss_id: String, modal: TrophyPlaqueModal)
signal trophy_plaque_locked_hint_shown(boss_id: String, hint_text: String)
signal grand_accord_pedestal_activated(reward_res: Dictionary)
signal side_story_plaque_inspected(story_id: String, cleared: bool, record: Dictionary)
signal hall_of_epochs_entered
signal volo_encounter_started(payload: Dictionary)

const HALL_OF_EPOCHS_SCENE_PATH: String = "res://scenes/interiors/HallOfEpochs.tscn"

const TOTAL_HIDDEN_CRITTERS: int = 12
const ANTIQUARIAN_UI_SCENE_PATH: String = "res://ui/RelicAntiquarianUI.tscn"
const TROPHY_PLAQUE_PROP_PATH: String = "res://scenes/pois/TrophyPlaqueProp.tscn"
const TROPHY_PLAQUE_MODAL_PATH: String = "res://ui/TrophyPlaqueModal.tscn"

const PLAYER_WALK_SPEED: float = 3.85
const PLAYER_RUN_SPEED: float = 5.45
const PLAYER_COLLIDER_RADIUS: float = 0.26
const ROOM_MIN_X: float = -5.75
const ROOM_MAX_X: float = 5.75
const ROOM_MIN_Z: float = -4.25
const ROOM_MAX_Z: float = 4.62

const FOSSIL_DISPLAY_SPECS: Array[Dictionary] = [
	{ "id": "exhibit_tyrantrum", "title": "Tyrantrum Apex Skull", "min_excavations": 0, "species": "tyrantrum", "pos": Vector3(-4.7, 0.0, 0.9) },
	{ "id": "exhibit_ankylith", "title": "Ankylith Armored Carapace", "min_excavations": 1, "species": "ankylith", "pos": Vector3(4.9, 0.0, -2.5) },
	{ "id": "exhibit_aerodactyl", "title": "Sky-Winged Aerodactyl Mount", "min_excavations": 2, "species": "aerodactyl", "pos": Vector3(4.9, 0.0, 0.5) },
	{ "id": "exhibit_tricerock", "title": "Basaltrike Shield Skeleton", "min_excavations": 3, "species": "tricerock", "pos": Vector3(-4.5, 0.0, 3.1) },
	{ "id": "exhibit_nautilore", "title": "Giant Ammonite Spiral Slab", "min_excavations": 4, "species": "nautilore", "pos": Vector3(5.2, 0.0, 2.8) },
]

var found_critter_indices: Array[int] = []
var mounted_skeleton_count: int = 0
var antiquarian_npc: RelicAntiquarianNPC = null
var relic_antiquarian_sprite: Sprite3D = null
var antiquarian_ui: RelicAntiquarianUI = null

# Trophy Wing Gallery State
var trophy_plaques: Array[TrophyPlaqueProp] = []
var plaque_by_boss_id: Dictionary = {}
var active_plaque_modal: TrophyPlaqueModal = null
var selected_plaque_index: int = -1

# Side-Story Commemorative Plaque Stands (East: The Fractured Sky | West: Echoes of the Accord)
var fractured_sky_plaque_stand: Node3D = null
var _fs_plaque_emblem: Sprite3D = null
var _fs_plaque_light: OmniLight3D = null
var _fs_plaque_frame: MeshInstance3D = null
var echoes_accord_plaque_stand: Node3D = null
var _ea_plaque_emblem: Sprite3D = null
var _ea_plaque_light: OmniLight3D = null
var _ea_plaque_frame: MeshInstance3D = null
var _side_story_plaque_layer: CanvasLayer = null
static var _fs_seal_unlocked_tex: ImageTexture = null
static var _ea_seal_unlocked_tex: ImageTexture = null

# Centerpiece Grand Accord Pedestal State
var grand_accord_pedestal: Node3D = null
var grand_accord_flame_lit: bool = false
var _pedestal_flame_outer: Sprite3D = null
var _pedestal_flame_inner: Sprite3D = null
var _pedestal_flame_light: OmniLight3D = null
var _pedestal_embers: Array[Sprite3D] = []
var _pedestal_seal_pips: Array[MeshInstance3D] = []
var _pedestal_plate_sprite: Sprite3D = null
var _gallery_hud_panel: PanelContainer = null
var _gallery_hud_count_label: Label = null
var _gallery_hud_status_label: Label = null
var _gallery_hud_pips: Array[TextureRect] = []
var _flame_t: float = 0.0

var _exhibit_mounts: Array[Node3D] = []
var _mount_fades: Dictionary = {}
var _critter_nodes: Array[Sprite3D] = []
var prof_ginkgo_sprite: Sprite3D = null

# Free-Roam Museum Movement, Proximity Prompt & Exit State
var _walk_anim_t: float = 0.0
var _player_facing_row: int = 3
var _entry_exit_grace_t: float = 0.55
var _is_exiting_museum: bool = false
var _e_keycap_3d: Sprite3D = null
var _nearest_interactable: Dictionary = {}
var _camera_base_pos: Vector3 = Vector3(0.0, 6.2, 10.2)
var _suppress_orin_dialogue_advance: bool = false

# East Wing Arceus Plates Exhibit & Ancient Lore Superboss Volo
var arceus_plates_exhibit: Node3D = null
var volo_sprite: Sprite3D = null
var volo_trigger_area: Area3D = null
var _volo_choice_modal: CanvasLayer = null
var _volo_last_bgm: String = ""

static var _amber_flame_outer_tex: ImageTexture = null
static var _amber_flame_inner_tex: ImageTexture = null
static var _ember_dot_tex: ImageTexture = null
static var _pip_lit_tex: ImageTexture = null
static var _pip_dim_tex: ImageTexture = null


func _ready() -> void:
	landmark_id = "kindle_museum"
	landmark_title = "KINDLE MUSEUM · TROPHY WING"
	landmark_subtitle = "ACCORD PLAQUE GALLERY & FOSSIL HALL"
	_load_found_critters()
	super._ready()
	if is_live_standalone_scene():
		GameState.mark_zone_visited("kindle_museum", false)
		GameState.set_flag("map_discovered_kindle_museum", true)
	_camera_base_pos = (_get_default_camera_pose()["pos"] as Vector3)
	if not landmark_dialogue_closed.is_connected(_on_museum_dialogue_closed):
		landmark_dialogue_closed.connect(_on_museum_dialogue_closed)
	_build_trophy_wing_counter_hud()
	refresh_trophy_gallery()
	if QuestManager != null and not QuestManager.is_quest_completed("side_kindle_museum_critters"):
		if not QuestManager.is_quest_active("side_kindle_museum_critters"):
			QuestManager.start_quest("side_kindle_museum_critters", false)
	add_action_hint_bar("[WASD] MOVE · [E] INTERACT · [Q/R] PLAQUES · [F] SEARCH · [V] VOLO · [ESC] EXIT")


func _get_default_camera_pose() -> Dictionary:
	return {
		"pos": Vector3(0.0, 6.2, 10.2),
		"rot": Vector3(-24.5, 0.0, 0.0),
		"fov": 38.0,
	}


func _get_default_env_colors() -> Dictionary:
	return {
		"bg": Color("#131118"),
		"ambient": Color("#5D5060"),
		"ambient_energy": 0.92,
		"sun_color": Color("#FFE4B8"),
		"sun_energy": 1.28,
		"sun_rot": Vector3(-40.0, -24.0, 0.0),
		"fog_enabled": true,
		"fog_color": Color("#191620"),
		"fog_density": 0.010,
		"glow_intensity": 0.58,
	}


func _load_found_critters() -> void:
	found_critter_indices.clear()
	if QuestManager == null:
		return
	var saved: Variant = QuestManager.get_poi_flag("museum_found_critters", [])
	if saved is Array:
		for v in (saved as Array):
			var idx := int(v)
			if idx >= 0 and idx < TOTAL_HIDDEN_CRITTERS and not found_critter_indices.has(idx):
				found_critter_indices.append(idx)


func _build_landmark_geometry() -> void:
	var marble_mat := make_px_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#8E8579"), Vector3(8.0, 8.0, 1.0), 0.72)
	var wall_mat := make_px_mat("res://assets/tiles/bw2/temple_wall_bw2.png", Color("#47403D"), Vector3(6.0, 2.0, 1.0), 0.84)
	var dark_basalt := make_px_mat("res://assets/tiles/legendary_shrines/pillar_carved_basalt.png", Color("#2B2D38"), Vector3(2.0, 2.0, 1.0), 0.86)
	var bronze_mat := make_px_mat("", Color("#B28246"), Vector3.ONE, 0.36, Color(0, 0, 0, 0), 0.0, 0.62)
	var carpet_mat := make_px_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#5C2026"), Vector3(2.0, 4.0, 1.0), 0.88)
	var bone_mat := make_px_mat("res://assets/tiles/fossil_bone_bw2.png", Color("#E8DCC2"), Vector3(2.0, 2.0, 1.0), 0.78)

	# 1. Marble Floor, Royal Trophy Runner Carpet & South Walk-Out Exit Mat
	add_plane(stage_root, Vector2(22.0, 18.0), Vector3(0.0, 0.0, -1.2), marble_mat)
	add_box(stage_root, Vector3(2.4, 0.03, 8.2), Vector3(0.0, 0.02, 0.90), carpet_mat, Vector3.ZERO, false)
	add_box(stage_root, Vector3(2.58, 0.025, 8.32), Vector3(0.0, 0.012, 0.90), bronze_mat, Vector3.ZERO, false)
	var exit_glow_mat := make_px_mat("", Color("#FFE278"), Vector3.ONE, 0.35, Color("#FFBE3B"), 0.85)
	exit_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	add_box(stage_root, Vector3(2.26, 0.036, 0.56), Vector3(0.0, 0.024, 4.52), bronze_mat, Vector3.ZERO, false)
	add_box(stage_root, Vector3(1.94, 0.040, 0.34), Vector3(0.0, 0.026, 4.52), carpet_mat, Vector3.ZERO, false)
	add_box(stage_root, Vector3(0.72, 0.044, 0.08), Vector3(0.0, 0.028, 4.58), exit_glow_mat, Vector3.ZERO, false)

	# 2. North Trophy Wing Gallery Wall (z = -5.65) with Bronze Dado & Crown Molding
	add_box(stage_root, Vector3(17.4, 5.2, 0.6), Vector3(0.8, 2.6, -5.65), wall_mat)
	add_box(stage_root, Vector3(17.4, 0.14, 0.72), Vector3(0.8, 1.15, -5.58), bronze_mat)
	add_box(stage_root, Vector3(17.4, 0.18, 0.78), Vector3(0.8, 4.15, -5.56), bronze_mat)
	for px_p: float in [-3.4, 6.65]:
		add_box(stage_root, Vector3(0.55, 5.1, 0.75), Vector3(px_p, 2.55, -5.45), dark_basalt)
		add_box(stage_root, Vector3(0.65, 0.18, 0.84), Vector3(px_p, 4.25, -5.44), bronze_mat)

	# 3. Angled West Trophy Wing Wall (seamlessly framing Plaques #1-#3 toward the center!)
	var west_wall := Node3D.new()
	west_wall.name = "WestTrophyWingWall"
	west_wall.position = Vector3(-5.15, 0.0, -3.75)
	west_wall.rotation_degrees = Vector3(0.0, 36.0, 0.0)
	stage_root.add_child(west_wall)
	add_box(west_wall, Vector3(4.9, 5.2, 0.56), Vector3(0.0, 2.6, 0.0), wall_mat)
	add_box(west_wall, Vector3(4.9, 0.14, 0.68), Vector3(0.0, 1.15, 0.04), bronze_mat)
	add_box(west_wall, Vector3(4.9, 0.18, 0.72), Vector3(0.0, 4.15, 0.06), bronze_mat)
	add_box(west_wall, Vector3(0.52, 5.1, 0.72), Vector3(-2.35, 2.55, 0.10), dark_basalt)

	# Warm Overhead Gallery Track Wash Lights along the Trophy Wing
	add_omni(stage_root, Vector3(-4.2, 4.2, -2.5), Color("#FFE2B2"), 1.35, 8.5)
	add_omni(stage_root, Vector3(1.5, 4.3, -3.6), Color("#FFE2B2"), 1.45, 9.5)
	add_omni(stage_root, Vector3(5.2, 4.2, -3.2), Color("#FFE2B2"), 1.25, 8.0)

	# 4. Mount All 10 Interactive Carved-Bronze Triple Fusion Boss Wall Plaques
	_build_ten_trophy_plaques(west_wall)

	# 5. Centerpiece Grand Accord Pedestal (ACCORD SEALS: X / 10 + Eternal Amber Flame)
	_build_grand_accord_pedestal(dark_basalt, bronze_mat)

	# 5b. East & West Alcove Side-Story Commemorative Plaque Stands ("THE FRACTURED SKY" & "ECHOES OF THE ACCORD")
	_build_fractured_sky_plaque_stand(dark_basalt, bronze_mat)
	_build_echoes_accord_plaque_stand(dark_basalt, bronze_mat)

	# 6. Dynamic Excavated Fossil Skeleton Displays (synced live to GameState!)
	var exc_cnt := (GameState.fossil_walls_excavated + GameState.fossils_revived_count) if GameState != null else 0
	mounted_skeleton_count = 0
	for spec in FOSSIL_DISPLAY_SPECS:
		var pos: Vector3 = spec["pos"] as Vector3
		var unlocked: bool = exc_cnt >= int(spec["min_excavations"])
		var plinth := Node3D.new()
		plinth.name = str(spec["id"])
		plinth.position = pos
		stage_root.add_child(plinth)
		add_box(plinth, Vector3(1.9, 0.42, 1.45), Vector3(0.0, 0.21, 0.0), wall_mat)
		add_box(plinth, Vector3(2.0, 0.09, 1.54), Vector3(0.0, 0.45, 0.0), bronze_mat)
		if unlocked:
			mounted_skeleton_count += 1
			add_cyl(plinth, 0.30, 0.36, 1.12, 8, Vector3(0.0, 1.02, 0.0), bone_mat, Vector3(0.0, 0.0, 90.0))
			add_box(plinth, Vector3(0.46, 0.42, 0.36), Vector3(0.56, 1.26, 0.0), bone_mat)
			add_omni(plinth, Vector3(0.0, 2.2, 0.3), Color("#FFE2A4"), 1.15, 5.2)
		_exhibit_mounts.append(plinth)

	# 7. 12 Tiny Camouflaged Creatures subtly tucked around the outer fossil plinth wings
	var critter_spots: Array[Vector3] = [
		Vector3(-5.7, 0.50, 0.6), Vector3(-4.1, 0.50, 1.4), Vector3(-5.4, 0.50, 2.7), Vector3(-3.8, 0.50, 3.6),
		Vector3(-6.2, 0.50, -0.8), Vector3(-5.8, 0.50, -2.0),
		Vector3(4.3, 0.50, -2.9), Vector3(5.6, 0.50, -2.1), Vector3(4.0, 0.50, 1.1), Vector3(4.38, 0.50, 0.12),
		Vector3(4.6, 0.50, 3.3), Vector3(5.75, 0.50, 3.06),
	]
	for ci in range(TOTAL_HIDDEN_CRITTERS):
		var cpos: Vector3 = critter_spots[ci]
		var csp := spawn_creature_3d("microrapt" if ci % 2 == 0 else "trilobug", cpos, 0.42, false, ci % 2 == 1, 0.02)
		csp.name = "CamoCritter_%02d" % ci
		csp.visible = not found_critter_indices.has(ci)
		_critter_nodes.append(csp)

	# 8. Player, Prof. Buckland, and East Wing Archivist Basil
	spawn_player_at(Vector3(0.0, 0.0, 2.45), 3)
	_player_facing_row = 3
	prof_ginkgo_sprite = spawn_character_3d("prof_ginkgo", Vector3(-2.15, 0.0, 2.15), 0, 1.48)
	if is_instance_valid(prof_ginkgo_sprite):
		prof_ginkgo_sprite.name = "ProfGinkgoSprite"

	antiquarian_npc = RelicAntiquarianNPC.new()
	stage_root.add_child(antiquarian_npc)
	antiquarian_npc.setup_in_east_wing(self, Vector3(3.35, 0.0, 1.95))
	relic_antiquarian_sprite = antiquarian_npc.orin_sprite
	antiquarian_npc.shop_opened.connect(func(ui: RelicAntiquarianUI) -> void: antiquarian_ui = ui)
	antiquarian_npc.shop_closed.connect(func() -> void: antiquarian_ui = null)

	# 9. East Wing Arceus Plates Exhibit & Ancient Lore Superboss Volo
	_build_arceus_plates_exhibit_and_volo(dark_basalt, bronze_mat)
	_exhibit_mounts.append(antiquarian_npc)
	_exhibit_mounts.append(arceus_plates_exhibit)
	# Each display keeps its own finish. Never mutate the opaque originals,
	# which are also used by the room and the other exhibits.
	for mount in _exhibit_mounts:
		for part in mount.get_children():
			if part is MeshInstance3D and part.material_override is StandardMaterial3D:
				var mat: StandardMaterial3D = part.material_override
				if not _mount_fades.has(mat):
					var ghost := mat.duplicate() as StandardMaterial3D
					ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					ghost.albedo_color.a *= 0.16
					_mount_fades[mat] = ghost

	# 10. Crisp Floating 3D [E] Proximity Interact Indicator
	_e_keycap_3d = HD2DEnvironment.make_floating_e_keycap_indicator()
	if is_instance_valid(_e_keycap_3d):
		_e_keycap_3d.pixel_size = 0.024
		_e_keycap_3d.render_priority = 22
		_e_keycap_3d.visible = false
		stage_root.add_child(_e_keycap_3d)


func _build_arceus_plates_exhibit_and_volo(dark_basalt: Material, bronze_mat: Material) -> void:
	arceus_plates_exhibit = Node3D.new()
	arceus_plates_exhibit.name = "ArceusPlatesExhibit"
	arceus_plates_exhibit.position = Vector3(4.35, 0.0, -0.75)
	stage_root.add_child(arceus_plates_exhibit)

	add_box(arceus_plates_exhibit, Vector3(1.85, 0.85, 0.95), Vector3(0.0, 0.42, 0.0), dark_basalt)
	add_box(arceus_plates_exhibit, Vector3(1.94, 0.08, 1.04), Vector3(0.0, 0.88, 0.0), bronze_mat)
	# 5 Hand-Crafted 32x32 HD-2D Arceus Plate Relics displayed on miniature bronze stands (ZERO flat neon BoxMesh cubes!)
	var plate_specs: Array[Dictionary] = [
		{ "id": "flame_plate",  "col": Color("#FF7B00") },
		{ "id": "splash_plate", "col": Color("#48CAE4") },
		{ "id": "zap_plate",    "col": Color("#FFD166") },
		{ "id": "draco_plate",  "col": Color("#B565FF") },
		{ "id": "meadow_plate", "col": Color("#70E000") },
	]
	for pi in range(plate_specs.size()):
		var p_id := str(plate_specs[pi]["id"])
		var p_x := -0.68 + float(pi) * 0.34
		add_box(arceus_plates_exhibit, Vector3(0.16, 0.05, 0.14), Vector3(p_x, 0.94, 0.0), bronze_mat, Vector3.ZERO, false)
		var p_sp := Sprite3D.new()
		p_sp.name = "ArceusPlateSprite_%s" % p_id
		p_sp.set_meta("no_contact_shadow", true)
		var p_tex := HD2DEnvironment.load_pixel_tex("res://assets/ui/icons/%s.png" % p_id)
		if p_tex != null:
			p_sp.texture = p_tex
		p_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		p_sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		p_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		p_sp.shaded = false
		p_sp.pixel_size = 0.0135
		p_sp.position = Vector3(p_x, 1.15, 0.02)
		arceus_plates_exhibit.add_child(p_sp)
	add_omni(arceus_plates_exhibit, Vector3(0.0, 1.55, 0.45), Color("#FFE278"), 1.35, 5.0)

	volo_sprite = spawn_character_3d("volo", Vector3(2.85, 0.0, -0.35), 0, 1.54)
	volo_sprite.name = "SuperbossVoloSprite"
	volo_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	volo_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	volo_sprite.modulate = Color.WHITE

	volo_trigger_area = Area3D.new()
	volo_trigger_area.name = "VoloExhibitTriggerArea"
	volo_trigger_area.position = Vector3(2.85, 0.8, -0.35)
	var vcol := CollisionShape3D.new()
	var vshp := SphereShape3D.new()
	vshp.radius = 1.45
	vcol.shape = vshp
	volo_trigger_area.add_child(vcol)
	stage_root.add_child(volo_trigger_area)

	refresh_volo_exhibit()


func refresh_volo_exhibit() -> bool:
	var vis := GameState != null and GameState.is_volo_visible_in_museum()
	if is_instance_valid(volo_sprite):
		volo_sprite.visible = vis
	if is_instance_valid(volo_trigger_area):
		volo_trigger_area.set_deferred("monitoring", vis)
		volo_trigger_area.set_deferred("monitorable", vis)
	return vis


func interact_volo(auto_choice: String = "", do_scene_change: bool = false) -> Dictionary:
	if not refresh_volo_exhibit():
		return { "ok": false, "reason": "volo_not_visible" }
	if GameState != null:
		GameState.set_flag("volo_met", true, false)
	if AudioManager != null and AudioManager.has_method("stop_ambient_loop"):
		AudioManager.stop_ambient_loop(0.25)
	_volo_last_bgm = ClassicHomagePayloads.play_official_bgm_with_fallback("volo_battle", "legendary_battle_default")
	var dlg := "All these Plates, all these echoes of the Creator... yet they chose you. Let's see if you can withstand my full resolve."

	var accept_fn := func() -> Dictionary:
		var payload := ClassicHomagePayloads.build_volo_sanctum_payload()
		volo_encounter_started.emit(payload)
		launch_landmark_battle(payload, do_scene_change)
		return { "ok": true, "choice": "battle", "started_battle": true, "bgm": _volo_last_bgm, "payload": payload }

	var decline_fn := func() -> Dictionary:
		if AudioManager != null and AudioManager.has_method("resume_overworld_bgm"):
			AudioManager.resume_overworld_bgm()
		var volo_port := BW2CharacterSprite.load_portrait("volo")
		show_bronze_dialogue("WIELDER VOLO", "[ARCEUS PLATES EXHIBIT]", "Hesitating before history? Very well. I shall keep studying the Plates until you find your nerve.", volo_port)
		return { "ok": true, "choice": "step_back", "started_battle": false, "bgm": _volo_last_bgm }

	if auto_choice == "accept":
		return accept_fn.call()
	if auto_choice == "decline":
		return decline_fn.call()

	if is_instance_valid(_volo_choice_modal):
		_volo_choice_modal.queue_free()
	set_input_locked(true)
	var on_volo_accept := func() -> void:
		_volo_choice_modal = null
		set_input_locked(false)
		accept_fn.call()
	var on_volo_decline := func() -> void:
		_volo_choice_modal = null
		set_input_locked(false)
		decline_fn.call()
	var volo_max_p_lv := 1
	if GameState != null:
		for pm in GameState.party:
			if pm is Dictionary and not bool((pm as Dictionary).get("is_egg", false)):
				volo_max_p_lv = maxi(volo_max_p_lv, int((pm as Dictionary).get("level", 1)))
	var volo_warn_line := "\n\n! HIGH LEVEL WARNING: Lv. 80–84 + Phase 2 Lv. 85 Giratina (Your Highest: Lv. %d%s)" % [
		volo_max_p_lv,
		" — STRONGER THAN YOUR PARTY!" if volo_max_p_lv + 5 < 80 else "",
	]
	_volo_choice_modal = ClassicHomagePayloads.show_choice_modal(
		self,
		"WIELDER VOLO",
		"LV. 80–85 SUPERBOSS · ARCEUS PLATES EXHIBIT" if not (GameState != null and GameState.volo_sanctum_defeated) else "LV. 80–85 SUPERBOSS · REMATCH READY",
		dlg + volo_warn_line,
		"BATTLE",
		"STEP BACK",
		on_volo_accept,
		on_volo_decline
	)
	if is_instance_valid(_volo_choice_modal):
		var modal_ref := _volo_choice_modal
		modal_ref.tree_exited.connect(func() -> void:
			if _volo_choice_modal == modal_ref:
				_volo_choice_modal = null
			set_input_locked(false)
		, CONNECT_ONE_SHOT)
	return { "ok": true, "choice": "prompted", "bgm": _volo_last_bgm }


func _build_ten_trophy_plaques(west_wall: Node3D) -> void:
	trophy_plaques.clear()
	plaque_by_boss_id.clear()
	var prop_ps := load(TROPHY_PLAQUE_PROP_PATH) as PackedScene if ResourceLoader.exists(TROPHY_PLAQUE_PROP_PATH) else null
	var ordered: Array[String] = GameState.TRIPLE_BOSS_RECORD_ORDER if GameState != null else [
		"fossil_triple_apex", "kindle_tri_starter", "zapmolcuno", "enraicune", "regiregi",
		"mewlebichi", "mewdeosect", "paldiatina", "kyodonquaza", "zekyushiram",
	]

	# West Trophy Wing (Indices 0..2: fossil_triple_apex, kindle_tri_starter, zapmolcuno)
	var west_local_xs: Array[float] = [-1.42, 0.0, 1.42]
	# North Trophy Wing (Indices 3..9: enraicune -> zekyushiram)
	var north_xs: Array[float] = [-2.45, -1.05, 0.35, 1.75, 3.15, 4.55, 5.95]

	for i in range(ordered.size()):
		var bid: String = ordered[i]
		var prop: TrophyPlaqueProp = (prop_ps.instantiate() as TrophyPlaqueProp) if prop_ps != null else TrophyPlaqueProp.new()
		if i < 3:
			west_wall.add_child(prop)
			prop.position = Vector3(west_local_xs[i], 2.62, 0.30)
		else:
			stage_root.add_child(prop)
			prop.position = Vector3(north_xs[i - 3], 2.66, -5.33)
		prop.setup_plaque(bid, i)
		trophy_plaques.append(prop)
		plaque_by_boss_id[bid] = prop


func _build_grand_accord_pedestal(basalt_mat: Material, bronze_mat: Material) -> void:
	grand_accord_pedestal = Node3D.new()
	grand_accord_pedestal.name = "GrandAccordPedestal"
	grand_accord_pedestal.position = Vector3(0.0, 0.0, -1.25)
	stage_root.add_child(grand_accord_pedestal)

	# Multi-tiered octagonal basalt & aged-bronze dais
	add_cyl(grand_accord_pedestal, 1.62, 1.74, 0.22, 8, Vector3(0.0, 0.11, 0.0), basalt_mat)
	add_cyl(grand_accord_pedestal, 1.24, 1.36, 0.24, 8, Vector3(0.0, 0.34, 0.0), basalt_mat)
	add_cyl(grand_accord_pedestal, 1.28, 1.28, 0.06, 8, Vector3(0.0, 0.48, 0.0), bronze_mat)
	# Central altar pillar + hammered bronze brazier bowl
	add_cyl(grand_accord_pedestal, 0.56, 0.68, 0.72, 8, Vector3(0.0, 0.84, 0.0), basalt_mat)
	add_cyl(grand_accord_pedestal, 0.74, 0.54, 0.22, 8, Vector3(0.0, 1.28, 0.0), bronze_mat)
	var basin_mat := make_px_mat("", Color("#15141B"), Vector3.ONE, 0.90)
	add_cyl(grand_accord_pedestal, 0.58, 0.48, 0.06, 8, Vector3(0.0, 1.38, 0.0), basin_mat)

	# 10 Ring Seal Pips inlaid around the pedestal collar (light up amber 1-by-1 as bosses fall!)
	_pedestal_seal_pips.clear()
	for pi in range(10):
		var ang := (float(pi) / 10.0) * TAU - PI * 0.5
		var pip_pos := Vector3(cos(ang) * 0.96, 0.53, sin(ang) * 0.96)
		var pip := add_box(grand_accord_pedestal, Vector3(0.14, 0.07, 0.14), pip_pos, basalt_mat, Vector3(0.0, -rad_to_deg(ang), 0.0), false)
		pip.name = "AccordPedestalPip_%02d" % pi
		_pedestal_seal_pips.append(pip)

	# Front Engraved Pedestal Crest Plaque (3D pixel-art seal emblem)
	_pedestal_plate_sprite = Sprite3D.new()
	_pedestal_plate_sprite.name = "GrandAccordPedestalCrest"
	_pedestal_plate_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_pedestal_plate_sprite.shaded = false
	_pedestal_plate_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_pedestal_plate_sprite.pixel_size = 0.018
	_pedestal_plate_sprite.position = Vector3(0.0, 0.86, 0.66)
	if ResourceLoader.exists("res://assets/ui/icons/grand_accord_crown.png"):
		_pedestal_plate_sprite.texture = ResourceLoader.load("res://assets/ui/icons/grand_accord_crown.png") as Texture2D
	else:
		_pedestal_plate_sprite.texture = TrophyPlaqueProp.build_accord_seal_texture("zekyushiram", true)
	grand_accord_pedestal.add_child(_pedestal_plate_sprite)

	# Layered Nearest-Neighbor Eternal Amber Flame (ignited at 10 / 10 Accord Seals!)
	_pedestal_flame_outer = Sprite3D.new()
	_pedestal_flame_outer.name = "EternalAmberFlameOuter"
	_pedestal_flame_outer.texture = _get_amber_flame_texture(false)
	_pedestal_flame_outer.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_pedestal_flame_outer.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_pedestal_flame_outer.shaded = false
	_pedestal_flame_outer.transparent = true
	_pedestal_flame_outer.pixel_size = 0.044
	_pedestal_flame_outer.position = Vector3(0.0, 1.98, 0.0)
	_pedestal_flame_outer.visible = false
	grand_accord_pedestal.add_child(_pedestal_flame_outer)

	_pedestal_flame_inner = Sprite3D.new()
	_pedestal_flame_inner.name = "EternalAmberFlameInner"
	_pedestal_flame_inner.texture = _get_amber_flame_texture(true)
	_pedestal_flame_inner.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_pedestal_flame_inner.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_pedestal_flame_inner.shaded = false
	_pedestal_flame_inner.transparent = true
	_pedestal_flame_inner.pixel_size = 0.036
	_pedestal_flame_inner.position = Vector3(0.0, 1.88, 0.05)
	_pedestal_flame_inner.visible = false
	grand_accord_pedestal.add_child(_pedestal_flame_inner)

	_pedestal_embers.clear()
	var ember_t := _get_ember_dot_texture()
	for ei in range(8):
		var em := Sprite3D.new()
		em.name = "PedestalAmberEmber_%d" % ei
		em.texture = ember_t
		em.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		em.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		em.shaded = false
		em.transparent = true
		em.pixel_size = 0.024
		em.visible = false
		grand_accord_pedestal.add_child(em)
		_pedestal_embers.append(em)

	_pedestal_flame_light = add_omni(grand_accord_pedestal, Vector3(0.0, 2.25, 0.25), Color("#FFAE34"), 0.0, 10.5)
	_pedestal_flame_light.name = "EternalAmberFlameLight"
	_pedestal_flame_light.visible = false


func _build_fractured_sky_plaque_stand(basalt_mat: Material, bronze_mat: Material) -> void:
	## Dedicated East-Wing Trophy Plaque carved by Archivist Basil for Side Story: THE FRACTURED SKY!
	fractured_sky_plaque_stand = Node3D.new()
	fractured_sky_plaque_stand.name = "FracturedSkyTrophyPlaqueStand"
	fractured_sky_plaque_stand.position = Vector3(2.95, 0.0, -1.65)
	fractured_sky_plaque_stand.rotation_degrees = Vector3(0.0, -18.0, 0.0)
	stage_root.add_child(fractured_sky_plaque_stand)

	add_box(fractured_sky_plaque_stand, Vector3(1.16, 0.24, 0.68), Vector3(0.0, 0.12, 0.0), basalt_mat)
	add_box(fractured_sky_plaque_stand, Vector3(0.92, 0.96, 0.36), Vector3(0.0, 0.72, 0.0), basalt_mat)
	_fs_plaque_frame = add_box(fractured_sky_plaque_stand, Vector3(1.06, 1.06, 0.14), Vector3(0.0, 1.66, 0.0), bronze_mat)
	var slab_mat := make_px_mat("", Color("#191A24"), Vector3.ONE, 0.88)
	add_box(fractured_sky_plaque_stand, Vector3(0.88, 0.88, 0.16), Vector3(0.0, 1.66, 0.02), slab_mat)

	_fs_plaque_emblem = Sprite3D.new()
	_fs_plaque_emblem.name = "FracturedSkyPlaqueEmblem"
	_fs_plaque_emblem.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_fs_plaque_emblem.shaded = false
	_fs_plaque_emblem.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_fs_plaque_emblem.pixel_size = 0.024
	_fs_plaque_emblem.position = Vector3(0.0, 1.66, 0.12)
	_fs_plaque_emblem.texture = TrophyPlaqueProp.build_accord_seal_texture("zekyushiram", false)
	fractured_sky_plaque_stand.add_child(_fs_plaque_emblem)

	_fs_plaque_light = add_omni(fractured_sky_plaque_stand, Vector3(0.0, 1.80, 0.55), Color("#E040FB"), 1.6, 5.2)
	_fs_plaque_light.visible = false


func _build_echoes_accord_plaque_stand(basalt_mat: Material, bronze_mat: Material) -> void:
	## Dedicated West-Alcove Trophy Plaque unveiled by Archivist Basil for Side Story: ECHOES OF THE ACCORD!
	echoes_accord_plaque_stand = Node3D.new()
	echoes_accord_plaque_stand.name = "EchoesAccordTrophyPlaqueStand"
	echoes_accord_plaque_stand.position = Vector3(-2.95, 0.0, -1.65)
	echoes_accord_plaque_stand.rotation_degrees = Vector3(0.0, 18.0, 0.0)
	stage_root.add_child(echoes_accord_plaque_stand)

	add_box(echoes_accord_plaque_stand, Vector3(1.16, 0.24, 0.68), Vector3(0.0, 0.12, 0.0), basalt_mat)
	add_box(echoes_accord_plaque_stand, Vector3(0.92, 0.96, 0.36), Vector3(0.0, 0.72, 0.0), basalt_mat)
	_ea_plaque_frame = add_box(echoes_accord_plaque_stand, Vector3(1.06, 1.06, 0.14), Vector3(0.0, 1.66, 0.0), bronze_mat)
	var slab_mat := make_px_mat("", Color("#151C28"), Vector3.ONE, 0.88)
	add_box(echoes_accord_plaque_stand, Vector3(0.88, 0.88, 0.16), Vector3(0.0, 1.66, 0.02), slab_mat)

	_ea_plaque_emblem = Sprite3D.new()
	_ea_plaque_emblem.name = "EchoesAccordPlaqueEmblem"
	_ea_plaque_emblem.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_ea_plaque_emblem.shaded = false
	_ea_plaque_emblem.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_ea_plaque_emblem.pixel_size = 0.024
	_ea_plaque_emblem.position = Vector3(0.0, 1.66, 0.12)
	_ea_plaque_emblem.texture = TrophyPlaqueProp.build_accord_seal_texture("paldiatina", false)
	echoes_accord_plaque_stand.add_child(_ea_plaque_emblem)

	_ea_plaque_light = add_omni(echoes_accord_plaque_stand, Vector3(0.0, 1.80, 0.55), Color("#63E2FF"), 1.7, 5.4)
	_ea_plaque_light.visible = false


func _build_trophy_wing_counter_hud() -> void:
	## Top-Right Carved-Bronze Accord Seals HUD Plaque (`ACCORD SEALS: X / 10` + 10 pixel pips)
	if not is_instance_valid(_hud_layer):
		return
	var fnt := MesozoicUIStyle.get_pixel_font()
	_gallery_hud_panel = PanelContainer.new()
	_gallery_hud_panel.name = "GrandAccordCounterBanner"
	_gallery_hud_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_gallery_hud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gallery_hud_panel.anchor_left = 1.0
	_gallery_hud_panel.anchor_right = 1.0
	_gallery_hud_panel.anchor_top = 0.0
	_gallery_hud_panel.anchor_bottom = 0.0
	_gallery_hud_panel.offset_left = -148.0
	_gallery_hud_panel.offset_right = -6.0
	_gallery_hud_panel.offset_top = 6.0
	_gallery_hud_panel.offset_bottom = 44.0
	_gallery_hud_panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 9.0, 6.0, 9.0, 6.0)
	)
	_hud_layer.add_child(_gallery_hud_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	_gallery_hud_panel.add_child(vb)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 4)
	vb.add_child(top_hb)

	var spk := TextureRect.new()
	spk.texture = MesozoicUIStyle.make_amber_spark4_icon(7)
	spk.custom_minimum_size = Vector2(7.0, 7.0)
	spk.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spk.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spk.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top_hb.add_child(spk)

	_gallery_hud_count_label = Label.new()
	_gallery_hud_count_label.name = "AccordSealsCountLabel"
	_gallery_hud_count_label.text = "ACCORD SEALS: 0 / 10"
	_gallery_hud_count_label.add_theme_font_override("font", fnt)
	_gallery_hud_count_label.add_theme_font_size_override("font_size", 6)
	_gallery_hud_count_label.add_theme_color_override("font_color", Color("#FFD872"))
	_gallery_hud_count_label.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	_gallery_hud_count_label.add_theme_constant_override("shadow_offset_x", 1)
	_gallery_hud_count_label.add_theme_constant_override("shadow_offset_y", 1)
	top_hb.add_child(_gallery_hud_count_label)

	var pips_hb := HBoxContainer.new()
	pips_hb.name = "AccordSealsPipRow"
	pips_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	pips_hb.add_theme_constant_override("separation", 3)
	vb.add_child(pips_hb)

	_gallery_hud_pips.clear()
	for i in range(10):
		var pr := TextureRect.new()
		pr.texture = _get_hud_pip_texture(false)
		pr.custom_minimum_size = Vector2(7.0, 7.0)
		pr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pips_hb.add_child(pr)
		_gallery_hud_pips.append(pr)

	_gallery_hud_status_label = Label.new()
	_gallery_hud_status_label.name = "AccordPedestalStatusLabel"
	_gallery_hud_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gallery_hud_status_label.text = "[WASD] WALK · [E] INTERACT · [Q/R] PLAQUE · [ESC] EXIT"
	_gallery_hud_status_label.add_theme_font_override("font", fnt)
	_gallery_hud_status_label.add_theme_font_size_override("font_size", 4)
	_gallery_hud_status_label.add_theme_color_override("font_color", Color("#D8C9AA"))
	vb.add_child(_gallery_hud_status_label)


func refresh_trophy_gallery() -> void:
	## Synchronizes all 10 TrophyPlaqueProps, the Grand Accord Pedestal flame/pips,
	## and the HUD `ACCORD SEALS: X / 10` counter from GameState.triple_boss_records!
	var cleared_cnt := 0
	for i in range(trophy_plaques.size()):
		var p := trophy_plaques[i]
		if not is_instance_valid(p):
			continue
		p.refresh_state()
		p.set_selected(i == selected_plaque_index)
		if p.is_unlocked:
			cleared_cnt += 1
		if i < _gallery_hud_pips.size() and is_instance_valid(_gallery_hud_pips[i]):
			_gallery_hud_pips[i].texture = _get_hud_pip_texture(p.is_unlocked)
		if i < _pedestal_seal_pips.size() and is_instance_valid(_pedestal_seal_pips[i]):
			var pmat := StandardMaterial3D.new()
			if p.is_unlocked:
				var pal := TrophyPlaqueProp.get_boss_palette(p.boss_id)
				var pc := (pal[1] as Color).lerp(Color("#FFE066"), 0.45)
				pmat.albedo_color = pc
				pmat.emission_enabled = true
				pmat.emission = pc
				pmat.emission_energy_multiplier = 2.0
				pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			else:
				pmat.albedo_color = Color("#1F202A")
				pmat.roughness = 0.92
			_pedestal_seal_pips[i].material_override = pmat

	grand_accord_flame_lit = cleared_cnt >= 10
	if is_instance_valid(_pedestal_flame_outer):
		_pedestal_flame_outer.visible = grand_accord_flame_lit
	if is_instance_valid(_pedestal_flame_inner):
		_pedestal_flame_inner.visible = grand_accord_flame_lit
	if is_instance_valid(_pedestal_flame_light):
		_pedestal_flame_light.visible = grand_accord_flame_lit
		_pedestal_flame_light.light_energy = 2.85 if grand_accord_flame_lit else 0.0
	for em in _pedestal_embers:
		if is_instance_valid(em):
			em.visible = grand_accord_flame_lit

	if is_instance_valid(_gallery_hud_count_label):
		_gallery_hud_count_label.text = "ACCORD SEALS: %d / 10" % cleared_cnt
		_gallery_hud_count_label.add_theme_color_override("font_color", Color("#FFF4A8") if grand_accord_flame_lit else Color("#FFD872"))
	if is_instance_valid(_gallery_hud_status_label):
		if grand_accord_flame_lit:
			_gallery_hud_status_label.text = "✦ ETERNAL AMBER FLAME LIT! ✦"
			_gallery_hud_status_label.add_theme_color_override("font_color", Color("#FFE876"))
		else:
			_gallery_hud_status_label.text = "[WASD] WALK · [E] INTERACT · [Q/R] PLAQUE · [ESC] EXIT"
			_gallery_hud_status_label.add_theme_color_override("font_color", Color("#D8C9AA"))

	_refresh_fractured_sky_plaque_stand()


func _is_side_story_plaque_unlocked(story_id: String) -> bool:
	if GameState == null:
		return false
	var sk := story_id.strip_edges().to_lower()
	var rec := GameState.get_side_story_plaque_record(sk)
	if bool(rec.get("cleared", false)):
		return true
	return GameState.is_side_story_plaque_mounted("plaque_side_%s" % sk)


func _is_fractured_sky_plaque_unlocked() -> bool:
	return _is_side_story_plaque_unlocked("fractured_sky")


func _is_echoes_accord_plaque_unlocked() -> bool:
	return _is_side_story_plaque_unlocked("echoes_of_the_accord")


func _refresh_fractured_sky_plaque_stand() -> void:
	var fs_unlocked := _is_fractured_sky_plaque_unlocked()
	if is_instance_valid(_fs_plaque_emblem):
		_fs_plaque_emblem.texture = _get_fractured_sky_seal_texture() if fs_unlocked else TrophyPlaqueProp.build_accord_seal_texture("zekyushiram", false)
	if is_instance_valid(_fs_plaque_light):
		_fs_plaque_light.visible = fs_unlocked
	var ea_unlocked := _is_echoes_accord_plaque_unlocked()
	if is_instance_valid(_ea_plaque_emblem):
		_ea_plaque_emblem.texture = _get_echoes_accord_seal_texture() if ea_unlocked else TrophyPlaqueProp.build_accord_seal_texture("paldiatina", false)
	if is_instance_valid(_ea_plaque_light):
		_ea_plaque_light.visible = ea_unlocked


func close_side_story_plaque_modal() -> void:
	if is_instance_valid(_side_story_plaque_layer):
		_side_story_plaque_layer.queue_free()
		_side_story_plaque_layer = null
	set_input_locked(false)


func inspect_side_story_plaque(story_id: String = "fractured_sky") -> Dictionary:
	## Inspects Archivist Basil's carved-bronze Side-Story Trophy Wing plaques:
	##  - East Alcove: "fractured_sky" ("THE FRACTURED SKY — ULTRA RIFT SEALER")
	##  - West Alcove: "echoes_of_the_accord" ("ECHOES OF THE ACCORD — CHRONO-LOOM KEEPER")
	## Displays completion playtime and finishing party species icons from GameState.side_story_plaque_records!
	var sk := story_id.strip_edges().to_lower()
	var is_echoes := (sk == "echoes_of_the_accord")
	var is_sun_plume := (sk == "sun_plume_covenant")
	var rec := GameState.get_side_story_plaque_record(sk) if GameState != null else {}
	var cleared := bool(rec.get("cleared", false)) or _is_side_story_plaque_unlocked(sk)
	if not cleared:
		var hint := "UNCLAIMED SOLAR ALCOVE PLAQUE — COMPLETE THE SUN-PLUME COVENANT AT CYCADIA'S SOLAR-AMBER ZIGGURAT TO CLAIM THIS HONOR." if is_sun_plume else ("UNCLAIMED WEST ALCOVE PLAQUE — STABILIZE THE CHRONO-LOOM IN BONE CATHEDRAL TO CLAIM THIS HONOR." if is_echoes else "UNCLAIMED TROPHY WING PLAQUE — SEAL THE SKY RIFT ABOVE CALDERA OBSERVATORY TO CLAIM THIS HONOR.")
		var dlg_title := "SOLAR ALCOVE · CHRONICLE PLAQUE" if is_sun_plume else ("WEST ALCOVE · CHRONICLE PLAQUE" if is_echoes else "TROPHY WING · CHRONICLE PLAQUE")
		show_bronze_dialogue(
			dlg_title,
			"UNCLAIMED HONOR",
			hint,
			TrophyPlaqueProp.build_accord_seal_texture("paldiatina" if is_echoes else "zekyushiram", false),
			false
		)
		side_story_plaque_inspected.emit(sk, false, rec)
		return { "ok": true, "cleared": false, "story_id": sk, "hint": hint }

	close_dialogue()
	close_side_story_plaque_modal()
	set_input_locked(true)

	var layer := CanvasLayer.new()
	layer.name = "SideStoryPlaqueModalLayer"
	layer.layer = 92
	add_child(layer)
	_side_story_plaque_layer = layer

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.03, 0.06, 0.68)
	layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)

	var fnt := MesozoicUIStyle.get_pixel_font()
	var panel := PanelContainer.new()
	panel.name = "SunPlumeCovenantPlaqueModal" if is_sun_plume else ("EchoesAccordPlaqueModal" if is_echoes else "FracturedSkyPlaqueModal")
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.custom_minimum_size = Vector2(284.0, 152.0)
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 12.0, 10.0, 12.0, 10.0))
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	vb.add_child(hdr)

	var bezel := PanelContainer.new()
	bezel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bezel.custom_minimum_size = Vector2(38.0, 38.0)
	bezel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_bronze", 4.0, 4.0, 4.0, 4.0))
	hdr.add_child(bezel)

	var emb := TextureRect.new()
	if is_sun_plume and ResourceLoader.exists("res://assets/ui/icons/sun_plume_crest.png"):
		emb.texture = ResourceLoader.load("res://assets/ui/icons/sun_plume_crest.png") as Texture2D
	else:
		emb.texture = _get_echoes_accord_seal_texture() if is_echoes else _get_fractured_sky_seal_texture()
	emb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	emb.custom_minimum_size = Vector2(30.0, 30.0)
	emb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bezel.add_child(emb)

	var tcol := VBoxContainer.new()
	tcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tcol.add_theme_constant_override("separation", 2)
	hdr.add_child(tcol)

	var t_lbl := Label.new()
	t_lbl.text = "THE SUN-PLUME COVENANT — SOLAR ZIGGURAT KEEPER" if is_sun_plume else ("ECHOES OF THE ACCORD — CHRONO-LOOM KEEPER" if is_echoes else "THE FRACTURED SKY — ULTRA RIFT SEALER")
	t_lbl.add_theme_font_override("font", fnt)
	t_lbl.add_theme_font_size_override("font_size", 6)
	t_lbl.add_theme_color_override("font_color", Color("#FFE87A"))
	tcol.add_child(t_lbl)

	var pt_sec: float = float(rec.get("completion_timestamp_playtime_sec", 0.0))
	var pt_str := GameState.format_playtime(pt_sec) if GameState != null else "00:00:00"
	var sub_lbl := Label.new()
	sub_lbl.text = ("COVENANT FULFILLED AT PLAYTIME: %s" % pt_str) if is_sun_plume else (("CHRONO-LOOM STABILIZED AT PLAYTIME: %s" % pt_str) if is_echoes else ("SKY RIFT SEALED AT PLAYTIME: %s" % pt_str))
	sub_lbl.add_theme_font_override("font", fnt)
	sub_lbl.add_theme_font_size_override("font_size", 5)
	sub_lbl.add_theme_color_override("font_color", Color("#58F6D8") if is_sun_plume else Color("#63E2FF"))
	tcol.add_child(sub_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = "Inscribed by Sun-Chronicler Itzel & Archivist Basil in honor of attuning the Ancient Sun-Dial Obelisk and answering Quetzalquaza atop Cycadia's Solar-Amber Ziggurat." if is_sun_plume else ("Unveiled by Archivist Basil in the West Alcove to honor stabilizing all four Chrono-Rift tiers and exposing the deeper Corrupted Rift." if is_echoes else "Carved by Archivist Basil in honor of containing the Caldera Observatory Ultra Beast breach and sealing Briggs's sky tear.")
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_override("font", fnt)
	desc_lbl.add_theme_font_size_override("font_size", 4)
	desc_lbl.add_theme_color_override("font_color", Color("#EFE7D6"))
	vb.add_child(desc_lbl)

	var squad_hdr := Label.new()
	squad_hdr.text = "FINISHING SQUAD SNAPSHOT:"
	squad_hdr.add_theme_font_override("font", fnt)
	squad_hdr.add_theme_font_size_override("font_size", 5)
	squad_hdr.add_theme_color_override("font_color", Color("#FFBE3B"))
	vb.add_child(squad_hdr)

	var squad_row := HBoxContainer.new()
	squad_row.alignment = BoxContainer.ALIGNMENT_CENTER
	squad_row.add_theme_constant_override("separation", 6)
	vb.add_child(squad_row)

	var party_sp: Array = rec.get("finishing_party_species", []) as Array
	for slot_i in range(6):
		var slot_box := PanelContainer.new()
		slot_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		slot_box.custom_minimum_size = Vector2(36.0, 32.0)
		slot_box.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 3.0, 2.0, 3.0, 2.0))
		squad_row.add_child(slot_box)
		if slot_i < party_sp.size() and not str(party_sp[slot_i]).is_empty():
			var sid := str(party_sp[slot_i]).strip_edges().to_lower()
			var sp_tex := SpriteRegistry.get_menu_icon(sid)
			if sp_tex == null:
				sp_tex = SpriteRegistry.get_battle_sprite(sid)
			if sp_tex != null:
				var ic := TextureRect.new()
				ic.texture = sp_tex
				ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				ic.custom_minimum_size = Vector2(28.0, 26.0)
				ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				slot_box.add_child(ic)

	var ftr := Label.new()
	ftr.text = "[E / ESC] CLOSE PLAQUE"
	ftr.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ftr.add_theme_font_override("font", fnt)
	ftr.add_theme_font_size_override("font_size", 4)
	ftr.add_theme_color_override("font_color", Color("#C9BA98"))
	vb.add_child(ftr)

	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.04, -3.0)
	side_story_plaque_inspected.emit(sk, true, rec)
	return { "ok": true, "cleared": true, "story_id": sk, "record": rec, "modal": panel }


func is_museum_movement_blocked() -> bool:
	if _is_exiting_museum or input_locked:
		return true
	if is_instance_valid(_dialogue_layer) or is_instance_valid(_side_story_plaque_layer):
		return true
	if is_instance_valid(antiquarian_ui) or is_instance_valid(active_plaque_modal):
		return true
	if is_instance_valid(_volo_choice_modal) or is_instance_valid(_modal_layer):
		return true
	if SyndicateStoryDirector != null and (SyndicateStoryDirector.is_playing() or SyndicateStoryDirector.is_dialogue_open()):
		return true
	if MesozoicUIStyle != null and (MesozoicUIStyle.is_any_dialogue_open() or MesozoicUIStyle.get_active_modal_count() > 0):
		return true
	return false


func _read_movement_vector() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) or (InputMap.has_action("move_left") and Input.is_action_pressed("move_left")):
		v.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT) or (InputMap.has_action("move_right") and Input.is_action_pressed("move_right")):
		v.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or (InputMap.has_action("move_up") and Input.is_action_pressed("move_up")):
		v.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or (InputMap.has_action("move_down") and Input.is_action_pressed("move_down")):
		v.y += 1.0
	if v.length_squared() <= 0.001:
		var jx := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
		var jy := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
		if absf(jx) > 0.24:
			v.x = jx
		if absf(jy) > 0.24:
			v.y = jy
	return v


func _is_player_pos_blocked(pos: Vector3) -> bool:
	if pos.x < ROOM_MIN_X or pos.x > ROOM_MAX_X or pos.z < ROOM_MIN_Z or pos.z > ROOM_MAX_Z:
		return true
	# Angled West Trophy Wing Wall at (-5.15, -3.75), Y-rot 36 deg
	var rel_w := Vector2(pos.x - (-5.15), pos.z - (-3.75))
	var wall_n := Vector2(0.587785, 0.809017)
	var wall_t := Vector2(0.809017, -0.587785)
	if absf(rel_w.dot(wall_t)) < 2.65 and rel_w.dot(wall_n) < (0.34 + PLAYER_COLLIDER_RADIUS):
		return true

	# Circular obstacles: Grand Accord Pedestal + NPCs
	var r := PLAYER_COLLIDER_RADIUS
	var ped_dx := pos.x - 0.0
	var ped_dz := pos.z - (-1.25)
	if ped_dx * ped_dx + ped_dz * ped_dz < (1.50 + r) * (1.50 + r):
		return true
	if is_instance_valid(prof_ginkgo_sprite) and prof_ginkgo_sprite.visible:
		var gx := pos.x - prof_ginkgo_sprite.position.x
		var gz := pos.z - prof_ginkgo_sprite.position.z
		if gx * gx + gz * gz < (0.48 + r) * (0.48 + r):
			return true
	if is_instance_valid(relic_antiquarian_sprite) and relic_antiquarian_sprite.visible:
		var ox := pos.x - relic_antiquarian_sprite.position.x
		var oz := pos.z - relic_antiquarian_sprite.position.z
		if ox * ox + oz * oz < (0.48 + r) * (0.48 + r):
			return true
	if is_instance_valid(volo_sprite) and volo_sprite.visible:
		var vx := pos.x - volo_sprite.position.x
		var vz := pos.z - volo_sprite.position.z
		if vx * vx + vz * vz < (0.48 + r) * (0.48 + r):
			return true

	# Rectangular exhibit stands, display cases & fossil plinths (cx, cz, hx, hz)
	var boxes: Array[Array] = [
		[2.95, -1.65, 0.56, 0.36],
		[-2.95, -1.65, 0.56, 0.36],
		[4.35, -0.75, 0.94, 0.50],
		[3.35, 1.95, 0.64, 0.50],
	]
	for spec in FOSSIL_DISPLAY_SPECS:
		var fp: Vector3 = spec["pos"] as Vector3
		boxes.append([fp.x, fp.z, 0.96, 0.74])
	for b in boxes:
		if absf(pos.x - float(b[0])) < (float(b[2]) + r) and absf(pos.z - float(b[1])) < (float(b[3]) + r):
			return true
	return false


func move_player_step(dir_xz: Vector2, delta: float, sprinting: bool = false) -> Vector3:
	if not is_instance_valid(player_sprite):
		return Vector3.ZERO
	if dir_xz.length_squared() <= 0.0001 or delta <= 0.0:
		_walk_anim_t = 0.0
		player_sprite.frame_coords = Vector2i(0, _player_facing_row)
		return player_sprite.position

	var norm := dir_xz.normalized()
	if absf(norm.x) > absf(norm.y):
		_player_facing_row = 2 if norm.x > 0.0 else 1
	else:
		_player_facing_row = 0 if norm.y > 0.0 else 3

	var spd := PLAYER_RUN_SPEED if sprinting else PLAYER_WALK_SPEED
	var step := norm * spd * delta
	var cur := player_sprite.position
	var try_x := Vector3(cur.x + step.x, cur.y, cur.z)
	if not _is_player_pos_blocked(try_x):
		cur = try_x
	var try_z := Vector3(cur.x, cur.y, cur.z + step.y)
	if not _is_player_pos_blocked(try_z):
		cur = try_z
	player_sprite.position = cur

	if player_sprite.has_meta("contact_shadow_node"):
		var sh := player_sprite.get_meta("contact_shadow_node") as Node3D
		if is_instance_valid(sh):
			sh.position = Vector3(cur.x, cur.y + 0.02, cur.z)

	_walk_anim_t += delta * (10.5 if sprinting else 7.8)
	var col_idx := int(floorf(_walk_anim_t)) % 4
	player_sprite.frame_coords = Vector2i(col_idx, _player_facing_row)
	return cur


func get_nearest_interactable() -> Dictionary:
	return _nearest_interactable.duplicate(true)


func _update_proximity_interactable() -> void:
	_nearest_interactable.clear()
	if not is_instance_valid(player_sprite):
		if is_instance_valid(_e_keycap_3d):
			_e_keycap_3d.visible = false
		return

	var ppos := player_sprite.position
	var state := { "best_d": 9999.0, "best": {} }

	var consider := func(kind: String, id_val: Variant, target_pos: Vector3, max_dist: float, keycap_pos: Vector3) -> void:
		var d := Vector2(ppos.x - target_pos.x, ppos.z - target_pos.z).length()
		if d <= max_dist and d < float(state["best_d"]):
			state["best_d"] = d
			state["best"] = {
				"kind": kind,
				"id": id_val,
				"pos": target_pos,
				"keycap_pos": keycap_pos,
				"dist": d,
			}

	if is_instance_valid(prof_ginkgo_sprite) and prof_ginkgo_sprite.visible:
		var gp := prof_ginkgo_sprite.position
		consider.call("prof_ginkgo", "prof_ginkgo", gp, 1.85, gp + Vector3(0.0, 1.86, 0.06))
	if is_instance_valid(relic_antiquarian_sprite) and relic_antiquarian_sprite.visible:
		var op := relic_antiquarian_sprite.position
		consider.call("orin", "orin", op, 2.00, op + Vector3(0.0, 1.90, 0.06))
	if is_instance_valid(volo_sprite) and volo_sprite.visible:
		var vp := volo_sprite.position
		consider.call("volo", "volo", vp, 1.95, vp + Vector3(0.0, 1.94, 0.06))
	if is_instance_valid(grand_accord_pedestal):
		var pp := grand_accord_pedestal.position
		consider.call("pedestal", "grand_accord", pp, 2.35, pp + Vector3(0.0, 2.35, 0.55))
	if is_instance_valid(fractured_sky_plaque_stand):
		var fsp := fractured_sky_plaque_stand.position
		consider.call("side_story", "fractured_sky", fsp, 1.85, fsp + Vector3(0.0, 2.55, 0.15))
	if is_instance_valid(echoes_accord_plaque_stand):
		var eap := echoes_accord_plaque_stand.position
		consider.call("side_story", "echoes_of_the_accord", eap, 1.85, eap + Vector3(0.0, 2.55, 0.15))

	for i in range(trophy_plaques.size()):
		var pl := trophy_plaques[i]
		if is_instance_valid(pl):
			var wp := pl.global_position
			consider.call("plaque", i, Vector3(wp.x, 0.0, wp.z), 2.15, Vector3(wp.x, 3.65, wp.z + 0.20))

	for ci in range(_critter_nodes.size()):
		var cn := _critter_nodes[ci]
		if is_instance_valid(cn) and cn.visible:
			var cp := cn.position
			consider.call("critter", ci, cp, 1.65, cp + Vector3(0.0, 0.82, 0.06))

	for fi in range(FOSSIL_DISPLAY_SPECS.size()):
		var fpos: Vector3 = FOSSIL_DISPLAY_SPECS[fi]["pos"] as Vector3
		consider.call("fossil_exhibit", fi, fpos, 1.95, fpos + Vector3(0.0, 1.85, 0.0))

	var best: Dictionary = state["best"] as Dictionary
	_nearest_interactable = best
	if is_instance_valid(_e_keycap_3d):
		var show_kc := (not best.is_empty()) and (not is_museum_movement_blocked())
		_e_keycap_3d.visible = show_kc
		if show_kc:
			var kpos: Vector3 = best["keycap_pos"] as Vector3
			_e_keycap_3d.position = Vector3(kpos.x, kpos.y + sin(_anim_t * 4.6) * 0.06, kpos.z)


func interact_prof_ginkgo() -> Dictionary:
	var exc_cnt := (GameState.fossil_walls_excavated + GameState.fossils_revived_count) if GameState != null else 0
	var crit_cnt := found_critter_indices.size()
	var msg := "Welcome to the Kindle Natural History Hall! We have %d of %d prehistoric fossil mounts unveiled (%d excavations logged), and %d/%d shy museum critters catalogued. Stroll freely around the Trophy Wing, or step onto the south carpet anytime to exit!" % [
		mounted_skeleton_count, FOSSIL_DISPLAY_SPECS.size(), exc_cnt, crit_cnt, TOTAL_HIDDEN_CRITTERS
	]
	if GameState.get_flag("kindle_museum_pending_donation", false):
		msg = "I’ve copied your excavation notes into our register. You keep the finds. Even a scrap of shell tells me where to look for the next mount."
		GameState.set_flag("kindle_museum_pending_donation", false, true)
	var port := BW2CharacterSprite.load_portrait("prof_ginkgo")
	show_bronze_dialogue("PROF. BUCKLAND", "MUSEUM CURATOR", msg, port, false)
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
	return { "ok": true, "speaker": "prof_ginkgo", "dialogue": msg }


func interact_fossil_exhibit(spec_index: int) -> Dictionary:
	var idx := clampi(spec_index, 0, FOSSIL_DISPLAY_SPECS.size() - 1)
	var spec: Dictionary = FOSSIL_DISPLAY_SPECS[idx]
	var exc_cnt := (GameState.fossil_walls_excavated + GameState.fossils_revived_count) if GameState != null else 0
	var req := int(spec.get("min_excavations", 0))
	var title := str(spec.get("title", "Fossil Exhibit"))
	var unlocked := exc_cnt >= req
	var msg := "MOUNTED SPECIMEN: %s — Excavated from the Kindle Isles volcanic strata and preserved in our Natural History Hall!" % title if unlocked else "RESERVED PLINTH: %s — Excavate or revive %d fossil(s) across the Kindle Isles (%d/%d logged) to unveil this mount!" % [title, req, exc_cnt, req]
	show_bronze_dialogue(title.to_upper(), "FOSSIL HALL EXHIBIT" if unlocked else "RESERVED PLINTH", msg, null, false)
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm" if unlocked else "ui_cancel", 0.0, -3.5)
	return { "ok": true, "unlocked": unlocked, "exhibit_id": str(spec.get("id", "")) }


func _interact_with_target(target: Dictionary) -> void:
	var kind := str(target.get("kind", ""))
	match kind:
		"prof_ginkgo":
			interact_prof_ginkgo()
		"orin":
			if SideStoryManager != null and SideStoryManager.can_trigger_orin_museum_dispatch():
				var dres := SideStoryManager.trigger_orin_museum_dispatch(true, false)
				var orin_p := SideStoryManager.get_portrait_texture(SideStoryManager.STORY_ECHOES_ACCORD, "orin")
				var dlgs: Array = dres.get("dialogue", []) as Array
				if not dlgs.is_empty() and dlgs[0] is Dictionary:
					var first_d: Dictionary = dlgs[0] as Dictionary
					show_bronze_dialogue(str(first_d.get("speaker", "ARCHIVIST BASIL")), str(first_d.get("title_tag", "ECHOES OF THE ACCORD")), str(first_d.get("text", "Meet me at the Bone Cathedral—the Chrono-Rift Archway is open!")), orin_p)
					return
			if is_instance_valid(antiquarian_npc):
				antiquarian_npc.interact(self, false)
			else:
				open_relic_antiquarian_shop()
		"volo":
			interact_volo("", perform_scene_change or is_live_standalone_scene())
		"pedestal":
			interact_grand_accord_pedestal(true)
		"side_story":
			inspect_side_story_plaque(str(target.get("id", "fractured_sky")))
		"plaque":
			inspect_plaque(int(target.get("id", 0)))
		"critter":
			_spot_critter(int(target["id"]))
		"fossil_exhibit":
			interact_fossil_exhibit(int(target.get("id", 0)))


func _on_museum_dialogue_closed() -> void:
	if _suppress_orin_dialogue_advance:
		return
	if is_instance_valid(antiquarian_npc) and antiquarian_npc.is_updating_dialogue():
		return
	if is_instance_valid(antiquarian_npc) and antiquarian_npc.is_waiting_greeting():
		call_deferred("_advance_orin_after_dialogue")


func _advance_orin_after_dialogue() -> void:
	if is_instance_valid(antiquarian_npc) and antiquarian_npc.is_waiting_greeting():
		_suppress_orin_dialogue_advance = true
		antiquarian_npc.confirm_greeting_and_open_shop()
		_suppress_orin_dialogue_advance = false


func _exit_museum_to_overworld() -> void:
	if _is_exiting_museum:
		return
	if not is_inside_tree() or get_tree() == null:
		return
	if not perform_scene_change and not is_live_standalone_scene():
		return
	_is_exiting_museum = true
	if GameState != null and GameState.has_last_building_exit():
		var exit_sc := str(GameState.last_building_exit.get("scene_path", "")).strip_edges()
		if not exit_sc.is_empty() and exit_sc != "res://scenes/pois/KindleMuseum.tscn" and ResourceLoader.exists(exit_sc):
			if AudioManager != null:
				AudioManager.play_sfx("door_slide", 0.02, -1.0)
			GameState.exit_current_building("res://scenes/overworld/amberlink_hub.tscn", 0.22)
			return
	return_to_overworld_zone("res://scenes/overworld/amberlink_hub.tscn")


func _update_exhibit_visibility() -> void:
	# Even an empty plinth can hide the player in the narrow side aisles.
	for mount in _exhibit_mounts:
		var offset := mount.position - player_sprite.position
		var behind := offset.z > 0.0 and offset.z < 2.45 and absf(offset.x) < 1.12
		if behind == bool(mount.get_meta("faded", false)):
			continue
		mount.set_meta("faded", behind)
		for part in mount.get_children():
			if part is Sprite3D:
				part.visible = not behind
			elif part is MeshInstance3D:
				var mat: Material = part.material_override
				var replacement: Material = _mount_fades.get(mat) if behind else _mount_fades.find_key(mat)
				if replacement:
					part.material_override = replacement


func _on_landmark_process(delta: float) -> void:
	if _entry_exit_grace_t > 0.0:
		_entry_exit_grace_t = maxf(0.0, _entry_exit_grace_t - delta)

	if not is_museum_movement_blocked():
		var dir_xz := _read_movement_vector()
		var sprinting := Input.is_key_pressed(KEY_SHIFT) or (InputMap.has_action("sprint") and Input.is_action_pressed("sprint"))
		move_player_step(dir_xz, delta, sprinting)
		if _entry_exit_grace_t <= 0.0 and dir_xz.y > 0.35 and is_instance_valid(player_sprite):
			if player_sprite.position.z >= 4.44 and absf(player_sprite.position.x) <= 1.45:
				_exit_museum_to_overworld()
	elif is_instance_valid(player_sprite):
		_walk_anim_t = 0.0
		player_sprite.frame_coords = Vector2i(0, _player_facing_row)

	if is_instance_valid(camera) and is_instance_valid(player_sprite):
		_update_exhibit_visibility()
		var target_cam := Vector3(
			clampf(player_sprite.position.x * 0.42, -2.4, 2.4),
			_camera_base_pos.y,
			clampf(_camera_base_pos.z + (player_sprite.position.z - 2.45) * 0.40, 7.6, 11.2)
		)
		camera.position = camera.position.lerp(target_cam, minf(1.0, delta * 6.5))

	_update_proximity_interactable()

	if not grand_accord_flame_lit:
		return
	_flame_t += delta
	# Crisp 10 FPS stepped pixel-flame flicker (strict nearest-neighbor aesthetic)
	var st := floorf(_flame_t * 10.0) / 10.0
	if is_instance_valid(_pedestal_flame_outer):
		var sx := 1.0 + sin(st * 11.0) * 0.06
		var sy := 1.0 + cos(st * 13.0) * 0.08
		_pedestal_flame_outer.scale = Vector3(sx, sy, 1.0)
	if is_instance_valid(_pedestal_flame_inner):
		var sy2 := 1.0 + sin(st * 15.0 + 1.1) * 0.10
		_pedestal_flame_inner.scale = Vector3(1.0, sy2, 1.0)
	if is_instance_valid(_pedestal_flame_light):
		_pedestal_flame_light.light_energy = 2.65 + sin(st * 9.0) * 0.45
	for i in range(_pedestal_embers.size()):
		var em := _pedestal_embers[i]
		if not is_instance_valid(em):
			continue
		var ph := fmod(st * 0.85 + float(i) * 0.13, 1.0)
		var ang := float(i) * 0.85 + st * 1.4
		var rad := 0.24 + (1.0 - ph) * 0.20
		em.position = Vector3(cos(ang) * rad, 1.55 + ph * 1.25, sin(ang) * rad)
		em.modulate.a = clampf((1.0 - ph) * 1.35, 0.0, 1.0)


func select_plaque(index: int) -> TrophyPlaqueProp:
	if trophy_plaques.is_empty():
		return null
	selected_plaque_index = posmod(index, trophy_plaques.size())
	for i in range(trophy_plaques.size()):
		if is_instance_valid(trophy_plaques[i]):
			trophy_plaques[i].set_selected(i == selected_plaque_index)
	return trophy_plaques[selected_plaque_index]


func inspect_plaque(boss_or_index: Variant) -> Dictionary:
	## Interacts with a specific TrophyPlaqueProp (by boss_id String or 0..9 int):
	##  - Locked: displays carved-bronze shrine hint ("UNCLAIMED PLAQUE — DEFEAT <BOSS> AT <SHRINE>").
	##  - Unlocked: opens carved-bronze TrophyPlaqueModal.tscn!
	var prop: TrophyPlaqueProp = null
	if boss_or_index is int:
		var idx := clampi(int(boss_or_index), 0, trophy_plaques.size() - 1)
		if idx >= 0 and idx < trophy_plaques.size():
			prop = trophy_plaques[idx]
			select_plaque(idx)
	else:
		var rk := GameState.resolve_triple_boss_record_key(boss_or_index) if GameState != null else str(boss_or_index).strip_edges().to_lower()
		prop = plaque_by_boss_id.get(rk, null) as TrophyPlaqueProp
		if is_instance_valid(prop):
			select_plaque(prop.progression_index)
	if not is_instance_valid(prop):
		return { "ok": false, "reason": "plaque_not_found" }

	var res := prop.interact()
	if not bool(res.get("unlocked", false)):
		var hint := str(res.get("hint_text", prop.get_locked_hint_text()))
		show_bronze_dialogue(
			"TROPHY WING PLAQUE #%02d" % (prop.progression_index + 1),
			"UNCLAIMED ACCORD SEAL",
			hint,
			TrophyPlaqueProp.build_accord_seal_texture(prop.boss_id, false),
			false
		)
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", -0.06, -4.0)
		trophy_plaque_locked_hint_shown.emit(prop.boss_id, hint)
		return { "ok": true, "unlocked": false, "boss_id": prop.boss_id, "hint_text": hint }

	var modal := open_trophy_plaque_modal(prop.boss_id)
	return { "ok": true, "unlocked": true, "boss_id": prop.boss_id, "modal": modal }


func open_trophy_plaque_modal(p_boss_id: String) -> TrophyPlaqueModal:
	close_dialogue()
	if is_instance_valid(active_plaque_modal):
		active_plaque_modal.close_modal()
		active_plaque_modal = null
	set_input_locked(true)
	var ps := load(TROPHY_PLAQUE_MODAL_PATH) as PackedScene if ResourceLoader.exists(TROPHY_PLAQUE_MODAL_PATH) else null
	var modal: TrophyPlaqueModal = (ps.instantiate() as TrophyPlaqueModal) if ps != null else TrophyPlaqueModal.new()
	modal.name = "ActiveTrophyPlaqueModal"
	active_plaque_modal = modal
	modal.closed.connect(func() -> void:
		if active_plaque_modal == modal:
			active_plaque_modal = null
		set_input_locked(false)
	)
	modal.rematch_requested.connect(func(_bid: String, ctx: Dictionary) -> void:
		if active_plaque_modal == modal:
			active_plaque_modal = null
		set_input_locked(false)
		_last_battle_context = ctx.duplicate(true)
		landmark_battle_requested.emit(ctx.duplicate(true))
	)
	add_child(modal)
	modal.open_for_boss(p_boss_id)
	trophy_plaque_opened.emit(modal.boss_id, modal)
	return modal


func interact_grand_accord_pedestal(show_dialogue: bool = true) -> Dictionary:
	## Interacts with the centerpiece Grand Accord Pedestal:
	##  - Below 10/10: reports progress (`ACCORD SEALS: X / 10`).
	##  - At 10/10: ignites Eternal Amber Flame, grants Grand Accord Crown Key Item + 50 Relic Shards,
	##    and triggers Archivist Basil's congratulatory dialogue beat!
	refresh_trophy_gallery()
	var cleared := GameState.get_cleared_triple_boss_count() if GameState != null else 0
	if cleared < 10:
		var msg := "ACCORD SEALS: %d / 10. Vanquish all 10 Triple Fusion 3-Head Bosses across the Kindle Isles shrines to ignite the Eternal Amber Flame." % cleared
		if show_dialogue:
			var seal_tex := TrophyPlaqueProp.build_accord_seal_texture("zekyushiram", false)
			show_bronze_dialogue("GRAND ACCORD PEDESTAL", "ACCORD SEALS: %d / 10" % cleared, msg, seal_tex, false)
		return { "ok": false, "cleared": cleared, "flame_lit": false, "dialogue": msg }

	var reward_res := GameState.claim_grand_accord_pedestal_reward(true) if GameState != null else { "ok": true, "already_claimed": false, "key_item": "grand_accord_crown", "relic_shards": 50 }
	refresh_trophy_gallery()
	var orin_msg := ""
	if show_dialogue:
		if is_instance_valid(antiquarian_npc):
			orin_msg = antiquarian_npc.show_grand_accord_congratulations(self)
		else:
			var crown_tex := ResourceLoader.load("res://assets/ui/icons/grand_accord_crown.png") as Texture2D if ResourceLoader.exists("res://assets/ui/icons/grand_accord_crown.png") else null
			orin_msg = "All 10 Accord Seals blaze as one! Obtained the GRAND ACCORD CROWN & +50 Relic Shards!"
			show_bronze_dialogue("GRAND ACCORD PEDESTAL", "ACCORD SEALS: 10 / 10", orin_msg, crown_tex, true)
	reward_res["flame_lit"] = grand_accord_flame_lit
	reward_res["orin_dialogue"] = orin_msg
	grand_accord_pedestal_activated.emit(reward_res)
	return reward_res


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_dialogue_layer):
		if is_instance_valid(antiquarian_npc) and antiquarian_npc.is_waiting_greeting():
			var cancel_orin := event.is_action_pressed("ui_cancel")
			if not cancel_orin and event is InputEventKey:
				var ck := event as InputEventKey
				if ck.pressed and not ck.echo and ck.keycode == KEY_ESCAPE:
					cancel_orin = true
			if cancel_orin:
				get_viewport().set_input_as_handled()
				_suppress_orin_dialogue_advance = true
				close_dialogue()
				_suppress_orin_dialogue_advance = false
				antiquarian_npc._on_shop_closed()
				return
			var ack_orin := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
			if not ack_orin and event is InputEventKey:
				var ok := event as InputEventKey
				if ok.pressed and not ok.echo and ok.keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_Z]:
					ack_orin = true
			if ack_orin:
				get_viewport().set_input_as_handled()
				if Time.get_ticks_msec() - _dialogue_opened_msec >= 140:
					_suppress_orin_dialogue_advance = true
					antiquarian_npc.confirm_greeting_and_open_shop()
					_suppress_orin_dialogue_advance = false
				return
		super._unhandled_input(event)
		return
	if SyndicateStoryDirector != null and (SyndicateStoryDirector.is_playing() or SyndicateStoryDirector.is_dialogue_open()):
		return
	if is_instance_valid(_side_story_plaque_layer):
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			var mkc: int = (event as InputEventKey).keycode
			if mkc == KEY_E or mkc == KEY_ESCAPE or mkc == KEY_ENTER or mkc == KEY_SPACE:
				close_side_story_plaque_modal()
				get_viewport().set_input_as_handled()
		return
	if is_instance_valid(antiquarian_ui) or is_instance_valid(active_plaque_modal) or is_instance_valid(_volo_choice_modal):
		return
	var is_accept := event.is_action_pressed("ui_accept")
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc: int = (event as InputEventKey).keycode
		if kc == KEY_Q:
			select_plaque((selected_plaque_index - 1) if selected_plaque_index >= 0 else 0)
			if AudioManager != null:
				AudioManager.play_sfx("ui_cursor", 0.0, -4.0)
			get_viewport().set_input_as_handled()
			return
		elif kc == KEY_R:
			select_plaque(selected_plaque_index + 1)
			if AudioManager != null:
				AudioManager.play_sfx("ui_cursor", 0.0, -4.0)
			get_viewport().set_input_as_handled()
			return
		elif kc == KEY_P:
			interact_grand_accord_pedestal(true)
			get_viewport().set_input_as_handled()
			return
		elif kc == KEY_T:
			inspect_side_story_plaque("fractured_sky")
			get_viewport().set_input_as_handled()
			return
		elif kc == KEY_Y:
			inspect_side_story_plaque("echoes_of_the_accord")
			get_viewport().set_input_as_handled()
			return
		elif kc == KEY_U:
			inspect_side_story_plaque("sun_plume_covenant")
			get_viewport().set_input_as_handled()
			return
		elif kc == KEY_F:
			get_viewport().set_input_as_handled()
			_search_exhibits()
			return
		elif kc == KEY_V:
			if is_instance_valid(volo_sprite) and volo_sprite.visible:
				interact_volo("", perform_scene_change or DisplayServer.get_name() != "headless")
			else:
				show_bronze_dialogue(
					"ANCIENT RELIC EXHIBIT",
					"[CURATOR'S NOTE]",
					"A mysterious traveler from Sinnoh named Volo visits this exhibit once you unseal an Arceus Plate or become the Kindle Isles Champion!"
				)
			get_viewport().set_input_as_handled()
			return
		elif kc == KEY_E or kc == KEY_ENTER or kc == KEY_KP_ENTER:
			is_accept = true
		elif kc == KEY_ESCAPE:
			if is_instance_valid(_dialogue_layer):
				close_dialogue()
				if is_instance_valid(antiquarian_npc) and antiquarian_npc.is_waiting_greeting():
					antiquarian_npc._on_shop_closed()
			else:
				_exit_museum_to_overworld()
			get_viewport().set_input_as_handled()
			return
	if is_accept:
		if is_instance_valid(antiquarian_npc) and antiquarian_npc.is_waiting_greeting():
			_suppress_orin_dialogue_advance = true
			antiquarian_npc.confirm_greeting_and_open_shop()
			_suppress_orin_dialogue_advance = false
		elif is_instance_valid(_dialogue_layer):
			close_dialogue()
		elif not _nearest_interactable.is_empty():
			_interact_with_target(_nearest_interactable)
		elif selected_plaque_index >= 0 and selected_plaque_index < trophy_plaques.size():
			inspect_plaque(selected_plaque_index)
		elif is_instance_valid(antiquarian_npc):
			if SideStoryManager != null and SideStoryManager.can_trigger_orin_museum_dispatch():
				var dres := SideStoryManager.trigger_orin_museum_dispatch(true, false)
				var orin_p := SideStoryManager.get_portrait_texture(SideStoryManager.STORY_ECHOES_ACCORD, "orin")
				var dlgs: Array = dres.get("dialogue", []) as Array
				if not dlgs.is_empty() and dlgs[0] is Dictionary:
					var first_d: Dictionary = dlgs[0] as Dictionary
					show_bronze_dialogue(str(first_d.get("speaker", "ARCHIVIST BASIL")), str(first_d.get("title_tag", "ECHOES OF THE ACCORD")), str(first_d.get("text", "Meet me at the Bone Cathedral—the Chrono-Rift Archway is open!")), orin_p)
			else:
				antiquarian_npc.interact(self, false)
		else:
			open_relic_antiquarian_shop()
		get_viewport().set_input_as_handled()


func interact_archivist_orin(skip_greeting_wait: bool = false) -> RelicAntiquarianUI:
	if is_instance_valid(antiquarian_npc):
		return antiquarian_npc.interact(self, skip_greeting_wait)
	return open_relic_antiquarian_shop()


func try_award_orin_shiny_charm(line_hold_sec: float = 0.08, pin_banner: bool = false) -> Dictionary:
	if is_instance_valid(antiquarian_npc):
		return await antiquarian_npc.try_award_shiny_charm(self, line_hold_sec, pin_banner)
	return { "ok": false, "awarded": false }


func open_relic_antiquarian_shop() -> RelicAntiquarianUI:
	if is_instance_valid(antiquarian_npc):
		antiquarian_ui = antiquarian_npc.open_shop_ui()
		return antiquarian_ui
	if is_instance_valid(antiquarian_ui):
		return antiquarian_ui
	set_input_locked(true)
	var ps := load(ANTIQUARIAN_UI_SCENE_PATH) as PackedScene
	antiquarian_ui = (ps.instantiate() as RelicAntiquarianUI) if ps != null else RelicAntiquarianUI.new()
	antiquarian_ui.closed.connect(func() -> void:
		antiquarian_ui = null
		set_input_locked(false)
	)
	add_child(antiquarian_ui)
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
	return antiquarian_ui


func interact_relic_antiquarian(show_dialogue: bool = true) -> Dictionary:
	var res := LegendaryFormManager.claim_all_antiquarian_relics(GameState)
	var granted: Array = res.get("granted", []) as Array
	var portrait_tex: Texture2D = null
	if ResourceLoader.exists("res://assets/ui/icons/dna_splicers.png"):
		portrait_tex = ResourceLoader.load("res://assets/ui/icons/dna_splicers.png") as Texture2D

	var msg := ""
	if not granted.is_empty():
		var pretty: Array[String] = []
		for iid in granted:
			var k := str(iid)
			if GameState != null and GameState.KEY_ITEMS_CATALOG.has(k):
				pretty.append(str((GameState.KEY_ITEMS_CATALOG[k] as Dictionary).get("display_name", k.capitalize())))
			elif GameState != null and GameState.HELD_RELIC_CATALOG.has(k):
				pretty.append(str((GameState.HELD_RELIC_CATALOG[k] as Dictionary).get("display_name", k.capitalize())))
			else:
				pretty.append(k.replace("_", " ").capitalize())
		var preview_str := ", ".join(pretty.slice(0, 5))
		if pretty.size() > 5:
			preview_str += " (+%d more)" % (pretty.size() - 5)
		msg = "Ah! Your Paleodex holds registered Legendaries! Take these ancient relics from our vault: %s." % preview_str
		if AudioManager != null:
			AudioManager.play_sfx("shiny_twinkle", 0.0, -2.0)
	else:
		msg = "Register Legendary or Mythical anomalies in your Paleodex, and I will entrust their sacred Orbs, Plates, Splicers, and Resonators to your satchel!"
		if AudioManager != null:
			AudioManager.play_ui_sfx("confirm")

	if show_dialogue:
		show_bronze_dialogue(
			"RELIC ANTIQUARIAN",
			"LEGENDARY VAULT [E]",
			msg,
			portrait_tex,
			not granted.is_empty()
		)
	res["dialogue"] = msg
	antiquarian_relics_claimed.emit(res)
	return res


const EXHIBIT_NOTES := [
	"The little footprints inside that jaw are fresh. One toe still has chalk on it.",
	"That loose tooth has legs. It folds them in whenever the guard turns around.",
	"Two bright eyes peer through the shield. The rest of the skeleton is still asleep.",
	"The shell fits the missing scale exactly. No wonder it fooled the restoration crew.",
	"A feather sticks out beyond the edge of the west case. It sneezes in the dust.",
	"The wall casts two shadows. The smaller one has just crawled onto your shoe.",
	"The carapace rattles every time the guide says the word extinct.",
	"That little bump on the armor is polishing its own shell against the glass.",
	"The wings went still a million years ago. Something beneath them is still preening.",
	"Antennae poke out of the wing joint. They turn to follow the squeak of your shoes.",
	"A tiny nest of ticket stubs sits inside the spiral. One is dated this morning.",
	"Something has been walking the spiral in reverse. A trail of wet sand gives it away."
]


func nearest_hidden_critter(origin: Vector3) -> int:
	var nearest := -1
	var best := INF
	for ci in range(_critter_nodes.size()):
		var node := _critter_nodes[ci]
		if not is_instance_valid(node) or not node.visible or found_critter_indices.has(ci):
			continue
		var offset := node.position - origin
		var distance := Vector2(offset.x, offset.z).length_squared()
		if distance < best:
			best = distance
			nearest = ci
	return nearest


func _search_exhibits() -> void:
	var ci := nearest_hidden_critter(player_sprite.position)
	if ci < 0:
		show_bronze_dialogue("KINDLE MUSEUM", "[12 / 12 FOUND]", "Every critter is accounted for. Buckland has added your name to the field notes.")
		return
	var offset := _critter_nodes[ci].position - player_sprite.position
	if Vector2(offset.x, offset.z).length() <= 1.85:
		_spot_critter(ci)
		return
	var wing := "west" if ci < 6 else "east"
	var row := "back wall" if ci in [4, 5, 6, 7] else ("front display" if ci in [2, 3, 10, 11] else "middle display")
	show_bronze_dialogue("RUSTLING IN THE GALLERY", "[%d / 12 FOUND]" % found_critter_indices.size(), "Something moved by the %s in the %s wing. Walk over and press [F] to look closer." % [row, wing])


func _spot_critter(ci: int) -> void:
	var result := find_hidden_critter(ci)
	if bool(result.get("ok", false)):
		show_bronze_dialogue("CAMOUFLAGED CRITTER", "[%d / 12 FOUND]" % found_critter_indices.size(), EXHIBIT_NOTES[ci])


func find_hidden_critter(critter_idx: int) -> Dictionary:
	var idx := critter_idx
	if idx < 0 or idx >= TOTAL_HIDDEN_CRITTERS or found_critter_indices.has(idx):
		return { "ok": false, "found": found_critter_indices.size() }
	found_critter_indices.append(idx)
	if idx < _critter_nodes.size() and is_instance_valid(_critter_nodes[idx]):
		_critter_nodes[idx].visible = false
	var total := found_critter_indices.size()
	if QuestManager != null:
		QuestManager.set_poi_flag("museum_found_critters", found_critter_indices.duplicate())
		QuestManager.set_quest_progress("side_kindle_museum_critters", total, 0, total < TOTAL_HIDDEN_CRITTERS)
	hidden_critter_found.emit(idx, total)
	if total >= TOTAL_HIDDEN_CRITTERS:
		var res := QuestManager.complete_quest("side_kindle_museum_critters", true) if QuestManager != null else { "ok": true }
		all_museum_critters_found.emit(res)
		return { "ok": true, "found": total, "completed": true, "reward": res }
	return { "ok": true, "found": total, "completed": false }


# ==============================================================================
# PROCEDURAL NEAREST-NEIGHBOR PIXEL FLAME & PIP TEXTURES
# ==============================================================================

static func _get_amber_flame_texture(is_inner: bool) -> ImageTexture:
	if is_inner and _amber_flame_inner_tex != null:
		return _amber_flame_inner_tex
	if not is_inner and _amber_flame_outer_tex != null:
		return _amber_flame_outer_tex
	var w := 24
	var h := 32
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := 11.5
	var col_rim := Color("#E85D1A") if not is_inner else Color("#FFBE3B")
	var col_mid := Color("#FF9E22") if not is_inner else Color("#FFE87A")
	var col_core := Color("#FFE26A") if not is_inner else Color("#FFFCE6")
	for y in range(2, h - 1):
		var t := float(y - 2) / float(h - 4) # 0 at tip -> 1 at base
		var sway := sin(t * 5.2) * (1.8 if not is_inner else 1.0) * (1.0 - t)
		var max_r := (9.5 if not is_inner else 6.0) * sin(pow(t, 0.72) * PI * 0.92)
		for x in range(w):
			var d := absf(float(x) - (cx + sway))
			if d <= max_r:
				var ratio := d / maxf(0.1, max_r)
				if ratio < 0.35 and t > 0.30:
					img.set_pixel(x, y, col_core)
				elif ratio < 0.72:
					img.set_pixel(x, y, col_mid)
				else:
					img.set_pixel(x, y, col_rim)
	var tex := ImageTexture.create_from_image(img)
	if is_inner:
		_amber_flame_inner_tex = tex
	else:
		_amber_flame_outer_tex = tex
	return tex


static func _get_ember_dot_texture() -> ImageTexture:
	if _ember_dot_tex != null:
		return _ember_dot_tex
	var img := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	img.set_pixel(2, 1, Color("#FF9E22"))
	img.set_pixel(2, 3, Color("#FF9E22"))
	img.set_pixel(1, 2, Color("#FF9E22"))
	img.set_pixel(3, 2, Color("#FF9E22"))
	img.set_pixel(2, 2, Color("#FFFCE0"))
	_ember_dot_tex = ImageTexture.create_from_image(img)
	return _ember_dot_tex


static func _get_hud_pip_texture(lit: bool) -> ImageTexture:
	if lit and _pip_lit_tex != null:
		return _pip_lit_tex
	if not lit and _pip_dim_tex != null:
		return _pip_dim_tex
	var img := Image.create(7, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color("#0D0B0A")
	var fill := Color("#FFD866") if lit else Color("#282A36")
	var core := Color("#FFFCE0") if lit else Color("#3A3D4D")
	for y in range(7):
		for x in range(7):
			var d := absi(x - 3) + absi(y - 3)
			if d == 3:
				img.set_pixel(x, y, outline)
			elif d == 2:
				img.set_pixel(x, y, fill)
			elif d <= 1:
				img.set_pixel(x, y, core)
	var tex := ImageTexture.create_from_image(img)
	if lit:
		_pip_lit_tex = tex
	else:
		_pip_dim_tex = tex
	return tex


static func _get_fractured_sky_seal_texture() -> ImageTexture:
	if _fs_seal_unlocked_tex != null:
		return _fs_seal_unlocked_tex
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color("#120C08")
	var bronze := Color("#A8783E")
	var gold := Color("#FFBE3B")
	var violet := Color("#E040FB")
	var cyan := Color("#63E2FF")
	var void_c := Color("#1B0B2E")
	for y in range(32):
		for x in range(32):
			var dx := absf(float(x) - 15.5)
			var dy := absf(float(y) - 15.5)
			var oct_d := maxf(maxf(dx, dy), (dx + dy) * 0.72)
			if oct_d <= 14.5:
				if oct_d >= 13.3:
					img.set_pixel(x, y, outline)
				elif oct_d >= 11.4:
					img.set_pixel(x, y, gold if (x + y < 31) else bronze)
				else:
					# Jagged violet-cyan-gold diamond Rift emblem inside carved bronze octagon
					var d_dia := (dx / 10.5) + (dy / 9.5)
					if d_dia <= 0.42:
						img.set_pixel(x, y, void_c)
					elif d_dia <= 0.68:
						img.set_pixel(x, y, cyan if ((x + y) % 2 == 0) else violet)
					elif d_dia <= 0.94:
						img.set_pixel(x, y, gold if (dy < 3.0 or dx < 3.0) else violet)
					else:
						img.set_pixel(x, y, Color("#171422"))
	_fs_seal_unlocked_tex = ImageTexture.create_from_image(img)
	return _fs_seal_unlocked_tex


static func _get_echoes_accord_seal_texture() -> ImageTexture:
	## Procedural 32x32 TEXTURE_FILTER_NEAREST Chrono-Loom Accord Seal (Cyan-Gold Hourglass Ring)
	if _ea_seal_unlocked_tex != null:
		return _ea_seal_unlocked_tex
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color("#120C08")
	var bronze := Color("#A8783E")
	var gold := Color("#FFBE3B")
	var cream := Color("#FFF6C4")
	var cyan := Color("#63E2FF")
	var deep := Color("#102238")
	for y in range(32):
		for x in range(32):
			var dx := absf(float(x) - 15.5)
			var dy := absf(float(y) - 15.5)
			var oct_d := maxf(maxf(dx, dy), (dx + dy) * 0.72)
			var r := sqrt(dx * dx + dy * dy)
			if oct_d <= 14.5:
				if oct_d >= 13.3:
					img.set_pixel(x, y, outline)
				elif oct_d >= 11.4:
					img.set_pixel(x, y, gold if (x + y < 31) else bronze)
				else:
					# Concentric cyan chrono-loom ring + central hourglass bridge + star core
					var in_ring := (r >= 7.6 and r <= 9.6)
					var in_hourglass := (dy <= 7.0 and dx <= (dy * 0.75 + 1.2))
					if dx <= 1.6 and dy <= 1.6:
						img.set_pixel(x, y, cream)
					elif in_hourglass:
						img.set_pixel(x, y, gold if (dy > 3.0) else cyan)
					elif in_ring:
						img.set_pixel(x, y, cyan if ((x + y) % 2 == 0) else cream)
					else:
						img.set_pixel(x, y, deep)
	_ea_seal_unlocked_tex = ImageTexture.create_from_image(img)
	return _ea_seal_unlocked_tex


func enter_hall_of_epochs_wing() -> void:
	## Connects Archivist Basil's Kindle Museum hall to the Hall of Epochs side wing
	## via ZoneManager pixel-stepped fade (spawning cleanly at entry_door).
	hall_of_epochs_entered.emit()
	var doorway := get_node_or_null("Warps/HallOfEpochsDoorwayPortal") as ZoneTransitionPortal
	if is_instance_valid(doorway):
		await doorway.trigger_transition(null)
		return
	if ZoneManager != null:
		await ZoneManager.transition_to_zone({
			"scene_path": HALL_OF_EPOCHS_SCENE_PATH,
			"zone_id": "hall_of_epochs",
			"spawn_id": "entry_door",
			"display_name": "HALL OF EPOCHS",
			"habitat_subtitle": "KINDLE MUSEUM • TROPHY WING & ACCORD PEDESTAL",
			"facing": Vector2.UP,
			"habitat_id": "chrono_ossuary",
		})

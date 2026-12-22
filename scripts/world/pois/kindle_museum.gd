class_name KindleMuseum
extends LandmarkStageBase

## Side-Mission POI #4 — Kindle Natural History Hall & Trophy Wing (res://scenes/pois/KindleMuseum.tscn).
##
## Features:
##  - Dynamic Excavated Fossil Skeleton Displays synced to GameState.fossil_walls_excavated.
##  - Side Quest (`side_kindle_museum_critters`): 12 camouflaged creatures hidden among exhibits.
##  - East Wing: Archivist Orin (RelicAntiquarianNPC) & Glowing Amber Display Case.
##  - North & West Trophy Wing: 10 interactive carved-bronze wall plaques (TrophyPlaqueProp.tscn)
##    in progression order (fossil_triple_apex -> zekyushiram) + Centerpiece Grand Accord Pedestal
##    displaying `ACCORD SEALS: X / 10`, igniting the Eternal Amber Flame at 10/10, awarding the
##    Grand Accord Crown Key Item + 50 Relic Shards, and unlocking Archivist Orin's congratulatory beat!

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

const FOSSIL_DISPLAY_SPECS: Array[Dictionary] = [
	{ "id": "exhibit_tyrantrum", "title": "Tyrantrum Apex Skull", "min_excavations": 0, "species": "tyrantrum", "pos": Vector3(-4.7, 0.0, 0.9) },
	{ "id": "exhibit_ankylith", "title": "Ankylith Armored Carapace", "min_excavations": 1, "species": "ankylith", "pos": Vector3(4.9, 0.0, -2.5) },
	{ "id": "exhibit_aerodactyl", "title": "Sky-Winged Aerodactyl Mount", "min_excavations": 2, "species": "aerodactyl", "pos": Vector3(4.9, 0.0, 0.5) },
	{ "id": "exhibit_tricerock", "title": "Tricerock Shield Skeleton", "min_excavations": 3, "species": "tricerock", "pos": Vector3(-4.5, 0.0, 3.1) },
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
var _critter_nodes: Array[Sprite3D] = []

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
	_build_trophy_wing_counter_hud()
	refresh_trophy_gallery()
	if QuestManager != null and not QuestManager.is_quest_completed("side_kindle_museum_critters"):
		if not QuestManager.is_quest_active("side_kindle_museum_critters"):
			QuestManager.start_quest("side_kindle_museum_critters", false)
	add_action_hint_bar("[E] ORIN · [Q/R] PLAQUES · [T/Y/U] CHRONICLES · [F] CRITTERS · [V] VOLO · [ESC] EXIT")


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

	# 1. Marble Floor & Royal Trophy Runner Carpet leading to the Grand Accord Pedestal
	add_plane(stage_root, Vector2(22.0, 18.0), Vector3(0.0, 0.0, -1.2), marble_mat)
	add_box(stage_root, Vector3(2.4, 0.03, 7.6), Vector3(0.0, 0.02, 0.6), carpet_mat, Vector3.ZERO, false)
	add_box(stage_root, Vector3(2.58, 0.025, 7.72), Vector3(0.0, 0.012, 0.6), bronze_mat, Vector3.ZERO, false)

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
		Vector3(4.3, 0.50, -2.9), Vector3(5.6, 0.50, -2.1), Vector3(4.2, 0.50, 0.9), Vector3(5.8, 0.50, 0.2),
		Vector3(4.6, 0.50, 3.3), Vector3(6.1, 0.50, 2.4),
	]
	for ci in range(TOTAL_HIDDEN_CRITTERS):
		var cpos: Vector3 = critter_spots[ci]
		var csp := spawn_creature_3d("microrapt" if ci % 2 == 0 else "trilobug", cpos, 0.42, false, ci % 2 == 1, 0.02)
		csp.name = "CamoCritter_%02d" % ci
		csp.visible = not found_critter_indices.has(ci)
		_critter_nodes.append(csp)

	# 8. Player, Prof. Ginkgo, and East Wing Archivist Orin
	spawn_player_at(Vector3(0.0, 0.0, 2.45), 3)
	spawn_character_3d("prof_ginkgo", Vector3(-2.15, 0.0, 2.15), 0, 1.48)

	antiquarian_npc = RelicAntiquarianNPC.new()
	stage_root.add_child(antiquarian_npc)
	antiquarian_npc.setup_in_east_wing(self, Vector3(3.35, 0.0, 1.95))
	relic_antiquarian_sprite = antiquarian_npc.orin_sprite
	antiquarian_npc.shop_opened.connect(func(ui: RelicAntiquarianUI) -> void: antiquarian_ui = ui)
	antiquarian_npc.shop_closed.connect(func() -> void: antiquarian_ui = null)

	# 9. East Wing Arceus Plates Exhibit & Ancient Lore Superboss Volo
	_build_arceus_plates_exhibit_and_volo(dark_basalt, bronze_mat)


func _build_arceus_plates_exhibit_and_volo(dark_basalt: Material, bronze_mat: Material) -> void:
	arceus_plates_exhibit = Node3D.new()
	arceus_plates_exhibit.name = "ArceusPlatesExhibit"
	arceus_plates_exhibit.position = Vector3(4.35, 0.0, -0.75)
	stage_root.add_child(arceus_plates_exhibit)

	add_box(arceus_plates_exhibit, Vector3(1.85, 0.85, 0.95), Vector3(0.0, 0.42, 0.0), dark_basalt)
	add_box(arceus_plates_exhibit, Vector3(1.94, 0.08, 1.04), Vector3(0.0, 0.88, 0.0), bronze_mat)
	var plate_cols := [Color("#FF7B00"), Color("#48CAE4"), Color("#FFD166"), Color("#B565FF"), Color("#70E000")]
	for pi in range(plate_cols.size()):
		var pmat := make_px_mat("", plate_cols[pi], Vector3.ONE, 0.25, plate_cols[pi], 1.15)
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		add_box(arceus_plates_exhibit, Vector3(0.24, 0.34, 0.06), Vector3(-0.64 + float(pi) * 0.32, 1.14, 0.0), pmat, Vector3(-16.0, 0.0, 0.0), false)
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
	_volo_choice_modal = ClassicHomagePayloads.show_choice_modal(
		self,
		"WIELDER VOLO",
		"ARCEUS PLATES EXHIBIT" if not (GameState != null and GameState.volo_sanctum_defeated) else "REMATCH READY",
		dlg,
		"BATTLE",
		"STEP BACK",
		func() -> void: accept_fn.call(),
		func() -> void: decline_fn.call()
	)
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
	## Dedicated East-Wing Trophy Plaque carved by Archivist Orin for Side Story: THE FRACTURED SKY!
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
	## Dedicated West-Alcove Trophy Plaque unveiled by Archivist Orin for Side Story: ECHOES OF THE ACCORD!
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
	_gallery_hud_status_label.text = "[Q/R] PLAQUE · [E] INSPECT · [V] VOLO · [ESC] EXIT"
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
			_gallery_hud_status_label.text = "[Q/R] PLAQUE · [E] INSPECT · [V] VOLO · [ESC] EXIT"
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
	## Inspects Archivist Orin's carved-bronze Side-Story Trophy Wing plaques:
	##  - East Alcove: "fractured_sky" ("THE FRACTURED SKY — ULTRA RIFT SEALER")
	##  - West Alcove: "echoes_of_the_accord" ("ECHOES OF THE ACCORD — CHRONO-LOOM KEEPER")
	## Displays completion playtime and finishing party species icons from GameState.side_story_plaque_records!
	var sk := story_id.strip_edges().to_lower()
	var is_echoes := (sk == "echoes_of_the_accord")
	var is_sun_plume := (sk == "sun_plume_covenant")
	var rec := GameState.get_side_story_plaque_record(sk) if GameState != null else {}
	var cleared := bool(rec.get("cleared", false)) or _is_side_story_plaque_unlocked(sk)
	if not cleared:
		var hint := "UNCLAIMED SOLAR ALCOVE PLAQUE — COMPLETE THE SUN-PLUME COVENANT AT CYCAD SPIRE'S SOLAR-AMBER ZIGGURAT TO CLAIM THIS HONOR." if is_sun_plume else ("UNCLAIMED WEST ALCOVE PLAQUE — STABILIZE THE CHRONO-LOOM IN OBSIDIAN OSSUARY TO CLAIM THIS HONOR." if is_echoes else "UNCLAIMED TROPHY WING PLAQUE — SEAL THE SKY RIFT ABOVE WORLDHEARTH OBSERVATORY TO CLAIM THIS HONOR.")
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
	desc_lbl.text = "Inscribed by Sun-Chronicler Itzel & Archivist Orin in honor of attuning the Ancient Sun-Dial Obelisk and answering Quetzalquaza atop Cycad Spire's Solar-Amber Ziggurat." if is_sun_plume else ("Unveiled by Archivist Orin in the West Alcove to honor stabilizing all four Chrono-Rift tiers and exposing the deeper Corrupted Rift." if is_echoes else "Carved by Archivist Orin in honor of containing the Worldhearth Observatory Ultra Beast breach and sealing Kael's sky tear.")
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


func _on_landmark_process(delta: float) -> void:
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
	##    and triggers Archivist Orin's congratulatory dialogue beat!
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
	if is_instance_valid(antiquarian_ui) or is_instance_valid(active_plaque_modal):
		return
	var is_accept := event.is_action_pressed("ui_accept")
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc: int = (event as InputEventKey).keycode
		if kc == KEY_Q or kc == KEY_LEFT:
			select_plaque((selected_plaque_index - 1) if selected_plaque_index >= 0 else 0)
			if AudioManager != null:
				AudioManager.play_sfx("ui_cursor", 0.0, -4.0)
			get_viewport().set_input_as_handled()
			return
		elif kc == KEY_R or kc == KEY_RIGHT:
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
			var next_idx := -1
			for ci in range(TOTAL_HIDDEN_CRITTERS):
				if not found_critter_indices.has(ci):
					next_idx = ci
					break
			if next_idx >= 0:
				find_hidden_critter(next_idx)
				show_bronze_dialogue("CAMOUFLAGED CRITTER", "[%d / %d FOUND]" % [found_critter_indices.size(), TOTAL_HIDDEN_CRITTERS], "Spotted a shy prehistoric critter hiding beside the fossil exhibit! (%d/%d found)" % [found_critter_indices.size(), TOTAL_HIDDEN_CRITTERS])
			else:
				show_bronze_dialogue("KINDLE MUSEUM EXHIBITS", "[ALL 12 CRITTERS FOUND]", "Every camouflaged prehistoric critter in the museum has been catalogued!")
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
				return_to_overworld_zone("res://scenes/overworld/sparkcrag_city.tscn")
			get_viewport().set_input_as_handled()
			return
	if is_accept:
		if is_instance_valid(antiquarian_npc) and antiquarian_npc.is_waiting_greeting():
			antiquarian_npc.confirm_greeting_and_open_shop()
		elif is_instance_valid(_dialogue_layer):
			close_dialogue()
		elif selected_plaque_index >= 0 and selected_plaque_index < trophy_plaques.size():
			inspect_plaque(selected_plaque_index)
		elif is_instance_valid(antiquarian_npc):
			if SideStoryManager != null and SideStoryManager.can_trigger_orin_museum_dispatch():
				var dres := SideStoryManager.trigger_orin_museum_dispatch(true, false)
				var orin_p := SideStoryManager.get_portrait_texture(SideStoryManager.STORY_ECHOES_ACCORD, "orin")
				var dlgs: Array = dres.get("dialogue", []) as Array
				if not dlgs.is_empty() and dlgs[0] is Dictionary:
					var first_d: Dictionary = dlgs[0] as Dictionary
					show_bronze_dialogue(str(first_d.get("speaker", "ARCHIVIST ORIN")), str(first_d.get("title_tag", "ECHOES OF THE ACCORD")), str(first_d.get("text", "Meet me at Obsidian Ossuary—the Chrono-Rift Archway is open!")), orin_p)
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


func find_hidden_critter(critter_idx: int) -> Dictionary:
	var idx := clampi(critter_idx, 0, TOTAL_HIDDEN_CRITTERS - 1)
	if not found_critter_indices.has(idx):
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
	## Connects Archivist Orin's Kindle Museum hall to the Hall of Epochs side wing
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

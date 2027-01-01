class_name ValenciusLabInterior
extends BuildingInterior

## Professor von Valencius's Paleo-Research Lab (Gen 5 Paleo-Tech Starter Selection).
## Extends BuildingInterior with:
##  - Central research console with Professor von Valencius & Rival Rory
##  - Three glowing basalt-and-titanium Bio-Containment Pedestals (Kindlony, Finnyx, Cycylo)
##  - StarterSelectionPopup inspection & cycling UI
##  - Full starter claim choreography, instant OverworldFollowerDinosaur spawn,
##    Rival Rory type-advantaged counter-pick, exit gating, and optional Lv.5 first battle hook

signal starter_popup_opened(species_id: String)
signal starter_claim_sequence_completed(player_starter: String, rival_starter: String)
signal exit_blocked_no_starter(reminder_text: String)
signal rival_first_battle_triggered(battle_context: Dictionary)
signal sera_remote_siphon_triggered
signal ignisaur_roar_triggered

const RIVAL_LAB_TRAINER_ID: String = "rival_vex_lab_first"
const DIALOGUE_INPUT_LOCKOUT_SEC: float = 0.25

const PEDESTAL_SPECS: Array[Dictionary] = [
	{
		"species_id": "kindlony",
		"label": "KINDLONY",
		"pos": Vector2(-32.0, 4.0),
		"accent": Color("#E85D2A"),
		"secondary": Color(1.0, 0.82, 0.28),
	},
	{
		"species_id": "cycylo",
		"label": "CYCYLO",
		"pos": Vector2(0.0, 4.0),
		"accent": Color("#4CAF50"),
		"secondary": Color(0.88, 0.84, 0.34),
	},
	{
		"species_id": "finnyx",
		"label": "FINNYX",
		"pos": Vector2(32.0, 4.0),
		"accent": Color("#4FC3F7"),
		"secondary": Color(0.68, 0.94, 1.0),
	},
]

@export_group("Starter Selection & Rival Hook")
@export var trigger_immediate_rival_battle: bool = true
@export_file("*.tscn") var battle_scene_path: String = "res://scenes/arena_battle.tscn"
@export var auto_launch_battle: bool = true
@export var auto_save_on_choice: bool = true
@export var auto_advance_for_qa: bool = false

@export_group("Custom Pixel-Art Texture Overrides")
@export var valencius_texture: Texture2D
@export var vex_texture: Texture2D
@export var pedestal_texture: Texture2D
@export var orb_texture: Texture2D
@export var starter_textures: Dictionary = {}

var valencius_npc: StoryNPC = null
var rival_vex_actor: _LabRivalActor = null
var lab_partner: AmbientTownCreature = null
var lab_assistants: Array[_LabAssistantActor] = []
var pedestals: Dictionary = {} # species_id -> _BioContainmentPedestal
var active_starter_popup: StarterSelectionPopup = null
var hd2d_stage: HD2DInteriorStage = null

var _lab_hud_layer: CanvasLayer = null
var _banner_panel: PanelContainer = null
var _banner_portrait_frame: PanelContainer = null
var _banner_portrait_rect: TextureRect = null
var _banner_speaker: Label = null
var _banner_text: Label = null
var _banner_advance_hint: Control = null
var _banner_tween: Tween = null
var _alarm_flash_rect: ColorRect = null
var _is_choreography_running: bool = false
var _rival_guarding_exit: bool = false
var _waiting_for_dialogue_ack: bool = false
var _banner_dismissible: bool = false
var _dialogue_typing_active: bool = false
var _dialogue_ack_lock_timer: float = 0.0
var _banner_hint_pulse_t: float = 0.0
var _hovered_starter_id: String = ""


const BRANCH_EXITS := {
	"basalt_valencius_lab":"res://scenes/overworld/basalt_haven.tscn",
	"fernhollow_ginkgo_lab":"res://scenes/overworld/fernhollow.tscn",
	"cycad_fuse_crucible_lab":"res://scenes/overworld/cycad_spire.tscn",
}


func _ready() -> void:
	interior_preset = "custom"
	if room_size.x <= 16.0 or room_size.y <= 16.0:
		room_size = Vector2(528.0, 368.0)
	if exit_pad_width < 64.0:
		exit_pad_width = 64.0
	if accent_color.a <= 0.01:
		accent_color = Color(0.86, 0.64, 0.28)
	if secondary_accent.a <= 0.01:
		secondary_accent = Color(0.20, 0.72, 0.82)
	override_follower_policy = true
	allow_follower = true

	var escorted_to_table: bool = (GameState != null and GameState.pending_warp_spawn_id == "StarterTableFront")
	var post_rescue_return: bool = (GameState != null and GameState.pending_warp_spawn_id == "PostRescueLabReturn")
	if escorted_to_table or post_rescue_return:
		GameState.pending_warp_spawn_id = ""

	# Validate both halves of the bookmark before choosing exhibits or saving.
	# A blackout in an unrelated interior still recovers at the original lab.
	var origin := _resolve_active_building_id()
	if not BRANCH_EXITS.has(origin) or GameState.last_building_exit.get("scene_path", "") != BRANCH_EXITS[origin]:
		GameState.set_last_building_exit(
			"res://scenes/overworld/basalt_haven.tscn",
			Vector2(352.0, 240.0),
			Vector2.DOWN,
			"basalt_valencius_lab"
		)
	super._ready()
	_build_lab_dialogue_banner()
	_sync_pedestal_and_rival_states()
	var needs_post_rescue_ceremony: bool = (
		GameState != null
		and bool(GameState.get_flag("starter_chosen", false))
		and bool(GameState.get_flag(StoryFlags.ACT1_PROF_BIRCH_RESCUE_DONE, false))
		and not bool(GameState.get_flag(StoryFlags.ACT1_LAB_POST_RESCUE_DONE, false))
		and not GameState.is_trainer_defeated(RIVAL_LAB_TRAINER_ID)
	)
	if escorted_to_table or post_rescue_return or needs_post_rescue_ceremony:
		if is_instance_valid(player):
			player.global_position = Vector2(0.0, 28.0)
			player.set_facing(Vector2.UP)
			player.set_movement_locked(false)
			if is_instance_valid(follower) and not GameState.party.is_empty():
				follower.sync_with_lead_party_member()
				follower.teleport_to_player()
	_setup_hd2d_lab_diorama()
	if post_rescue_return or needs_post_rescue_ceremony:
		call_deferred("_run_post_rescue_lab_ceremony")
	elif escorted_to_table or (
		GameState != null
		and bool(GameState.get_flag(StoryFlags.ACT1_PROF_ROUTE1_HELP_REQUESTED, false))
		and not bool(GameState.get_flag("starter_chosen", false))
	):
		show_lab_banner(
			"RIVAL RORY",
			"Prof. von Valencius is cornered on Route 1! Step up to the table (or click any Pokeball) to choose your partner and hurry back to help him!",
			Color(1.0, 0.62, 0.28),
			5.0,
			"vex"
		)
	else:
		call_deferred("_consume_pending_post_battle_dialogue")


func get_inspected_starter_id() -> String:
	if _is_choreography_running or (GameState != null and bool(GameState.get_flag("starter_chosen", false))):
		return ""
	if is_instance_valid(active_starter_popup):
		var cur_id: String = active_starter_popup.get_selected_species_id()
		if not cur_id.is_empty():
			return cur_id.to_lower()
	if not _hovered_starter_id.is_empty():
		var hped := pedestals.get(_hovered_starter_id) as _BioContainmentPedestal
		if is_instance_valid(hped) and not hped.is_orb_claimed():
			return _hovered_starter_id
	if not is_instance_valid(player):
		return ""
	# Show starter holographic preview & name label ONLY when player walks right up to inspect an unclaimed orb!
	if player.position.y < -92.0 or absf(player.position.x) > 160.0:
		return ""
	var best_id := ""
	var best_d := 42.0
	for raw_k in pedestals.keys():
		var sp_id: String = str(raw_k)
		var ped: _BioContainmentPedestal = pedestals[sp_id] as _BioContainmentPedestal
		if not is_instance_valid(ped) or ped.is_orb_claimed():
			continue
		var d: float = player.position.distance_to(ped.position)
		if d < best_d:
			best_d = d
			best_id = sp_id
	return best_id


func _setup_hd2d_lab_diorama() -> void:
	if is_instance_valid(_void_backdrop):
		_void_backdrop.visible = false
	if is_instance_valid(_room_visual):
		_room_visual.visible = false
	if is_instance_valid(_exit_pad_visual):
		_exit_pad_visual.visible = false
	if is_instance_valid(entities_layer):
		entities_layer.modulate.a = 0.0
	if is_instance_valid(active_camera):
		active_camera.enabled = false
	hd2d_stage = HD2DInteriorStage.new()
	hd2d_stage.name = "HD2DValenciusLabStage"
	add_child(hd2d_stage)
	hd2d_stage.setup_room("valencius_lab", player, null, {
		"follower": follower,
		"prof": valencius_npc,
		"rival": rival_vex_actor,
		"house_partner": lab_partner,
		"pedestals": pedestals,
		"assistants": lab_assistants,
		"lab_ref": self,
		"residence_id": _resolve_active_building_id(),
	})


func _populate_preset_contents() -> void:
	var props_root := entities_layer.get_node_or_null("LabProps") as Node2D
	if props_root != null:
		return
	props_root = Node2D.new()
	props_root.name = "LabProps"
	props_root.y_sort_enabled = true
	props_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	entities_layer.add_child(props_root)

	# 0. Solid 2-Story Split-Level Architecture Colliders (Balcony Railings, Stair Walls, Aquarium Glass & 2F Shelves)
	_build_split_level_colliders(props_root)
	preload("res://scripts/hd2d/branch_exhibits.gd").place(props_root, _resolve_active_building_id(), pixel_font)

	# 1. Center-Wall Panoramic Prehistoric Marine Bio-Tank Interactive Glass Panels (1F north wall below 2F gallery!)
	for aq_x in [-56.0, 0.0, 56.0]:
		var aq_zone := _PrehistoricAquariumInteractable.new()
		aq_zone.name = "AquariumGlass_%d" % int(aq_x)
		aq_zone.position = Vector2(aq_x, -88.0)
		aq_zone.owner_lab = self
		props_root.add_child(aq_zone)

	# 1b. Framed Fossil Anatomy Schematic (Right 1F Pier) & Evolutionary Paleodex Wall Chart (Left 1F Pier!)
	var fossil_poster := _LabWallPosterInteractable.new()
	fossil_poster.name = "LabFossilSchematicPoster"
	fossil_poster.position = Vector2(142.0, -88.0)
	fossil_poster.owner_lab = self
	props_root.add_child(fossil_poster)

	var evo_chart := FlavorPropInteractable.new()
	evo_chart.name = "LabEvolutionaryChart"
	evo_chart.prop_kind = "poster"
	evo_chart.speaker_title = "TRI-ERA PALEODEX CHART"
	evo_chart.custom_lines = PackedStringArray([
		"An illustrated Paleodex chart linking Triassic fire-dinos, Jurassic forest gliders, and Cretaceous titans along the Amber Grid!",
	])
	evo_chart.position = Vector2(-142.0, -88.0)
	evo_chart.collider_size = Vector2(28.0, 14.0)
	evo_chart.pixel_font = pixel_font
	props_root.add_child(evo_chart)

	# 1e. Illuminated Glass Amber-Fossil Vitrine (SW Atrium — spacious, clear of wide central concourse!)
	var amber_case := FlavorPropInteractable.new()
	amber_case.name = "LabAmberFossilShowcase"
	amber_case.prop_kind = "amber_showcase"
	amber_case.position = Vector2(-106.0, 118.0)
	amber_case.collider_size = Vector2(28.0, 22.0)
	amber_case.pixel_font = pixel_font
	props_root.add_child(amber_case)

	# 1f. West Genetics Wing: Twin Glowing Amber-DNA Extraction Vats & X-Ray Fossil Prep Workbench!
	var scope_bench := FlavorPropInteractable.new()
	scope_bench.name = "LabMicroscopeBench"
	scope_bench.prop_kind = "microscope"
	scope_bench.position = Vector2(-134.0, -68.0)
	scope_bench.collider_size = Vector2(34.0, 20.0)
	scope_bench.pixel_font = pixel_font
	props_root.add_child(scope_bench)

	var clean_table := FlavorPropInteractable.new()
	clean_table.name = "LabFossilCleaningTable"
	clean_table.prop_kind = "fossil_table"
	clean_table.position = Vector2(-172.0, 110.0)
	clean_table.collider_size = Vector2(42.0, 22.0)
	clean_table.pixel_font = pixel_font
	props_root.add_child(clean_table)

	# 1f-b. Post-Champion Operation Synapse Rift Biomass Synthesizer Terminal (East Wing North Bay)
	var bm_term := _BiomassExchangeTerminal.new()
	bm_term.name = "LabBiomassExchangeTerminal"
	bm_term.owner_lab = self
	bm_term.position = Vector2(134.0, -68.0)
	props_root.add_child(bm_term)

	# 1g. Professor's Chief Research Workstation & Lab Trilobug (SE Research Wing — wide open atrium!)
	var study_desk := FlavorPropInteractable.new()
	study_desk.name = "LabProfStudyDesk"
	study_desk.prop_kind = "study_desk"
	study_desk.position = Vector2(168.0, 110.0)
	study_desk.collider_size = Vector2(42.0, 22.0)
	study_desk.pixel_font = pixel_font
	props_root.add_child(study_desk)

	lab_partner = AmbientTownCreature.new()
	lab_partner.name = "LabPartnerCreature"
	lab_partner.species_id = "trilobug"
	lab_partner.display_name = "Lab Trilobug"
	lab_partner.behavior = "nap"
	lab_partner.sprite_height_m = 0.74
	lab_partner.position = Vector2(106.0, 118.0)
	lab_partner.flavor_lines = PackedStringArray([
		"Prof. von Valencius's trusty Lab Trilobug is snoozing on a velvet cushion beside the chief research workstation, humming softly like warm amber!",
		"Trilobug curls tighter into its cushion beneath the lab lamp glow — clearly the true supervisor of the Paleo-Research Institute.",
	])
	props_root.add_child(lab_partner)

	# 1c. Modern Steel & Slate Bio-Tank Observation Bench (1F facing the panoramic Prehistoric Bio-Tank!)
	var aq_bench := BenchInteractable.new()
	aq_bench.name = "LabAquariumBench"
	aq_bench.bench_id = "lab_aquarium_bench"
	aq_bench.position = Vector2(74.0, -62.0)
	aq_bench.bench_size = Vector2(26.0, 10.0)
	aq_bench.seat_facing = Vector2.UP
	aq_bench.stand_up_offset = Vector2(0.0, 16.0)
	aq_bench.follower_seat_offset = Vector2(22.0, 4.0)
	aq_bench.draw_2d_bench = false
	props_root.add_child(aq_bench)

	# 1d. 2F Observation Mezzanine Archive Shelves & Data Cabinets (Mesozoic lore & PB Ranked hints!)
	var shelf_positions: Array[Vector2] = [Vector2(-148.0, -162.0), Vector2(0.0, -164.0), Vector2(148.0, -162.0)]
	for s_idx in range(shelf_positions.size()):
		var b_shelf := FlavorPropInteractable.new()
		b_shelf.name = "Lab2FBookshelf_%d" % s_idx
		b_shelf.prop_kind = "bookshelf"
		b_shelf.speaker_title = "2F ARCHIVE BOOKSHELF"
		b_shelf.position = shelf_positions[s_idx]
		b_shelf.collider_size = Vector2(48.0, 14.0)
		b_shelf.pixel_font = pixel_font
		props_root.add_child(b_shelf)

	# 2. Central Paleo-Tech Starter Containment Console (forwards [E] directly to nearest unclaimed starter capsule!)
	var starter_table := _StarterTableProxy.new()
	starter_table.name = "CentralStarterTable"
	starter_table.owner_lab = self
	starter_table.position = Vector2(0.0, 4.0)
	_attach_box_collider(starter_table, Vector2(100.0, 24.0))
	props_root.add_child(starter_table)

	# Professor von Valencius standing clearly visible behind the Starter Console (talking to him before picking opens Starter Choice!)
	valencius_npc = _ProfValenciusLabNPC.new()
	valencius_npc.name = "ProfVonValencius"
	valencius_npc.cast_role = "prof_valencia"
	valencius_npc.display_name = "Prof. von Valencius"
	(valencius_npc as _ProfValenciusLabNPC).owner_lab = self
	valencius_npc.position = Vector2(0.0, -44.0)
	_attach_box_collider(valencius_npc, Vector2(18.0, 14.0))
	var prof_tex := valencius_texture if valencius_texture != null else BW2SpriteAtlas.load_tex("res://assets/characters/main_characters/trainers/professor_von_valencius.png")
	var prof_vis := _LabCharacterVisual.new()
	prof_vis.set_visual(prof_tex, Color(0.92, 0.94, 0.98), accent_color)
	valencius_npc.add_child(prof_vis)
	props_root.add_child(valencius_npc)

	# Three Starter Capsules resting cleanly on the front edge of the Starter Console
	pedestals.clear()
	for spec in PEDESTAL_SPECS:
		var sp_id: String = str(spec["species_id"])
		var ped := _BioContainmentPedestal.new()
		ped.name = "Pedestal_%s" % sp_id.capitalize()
		ped.species_id = sp_id
		ped.accent = spec["accent"] as Color
		ped.secondary = spec["secondary"] as Color
		ped.position = (spec["pos"] as Vector2) + Vector2(0.0, 4.0)
		ped.pedestal_tex = pedestal_texture
		ped.orb_tex = orb_texture
		ped.owner_lab = self
		props_root.add_child(ped)
		pedestals[sp_id] = ped

	# 3. Rival Rory waiting nearby to the right of the Starter Console with generous breathing room
	rival_vex_actor = _LabRivalActor.new()
	rival_vex_actor.name = "RivalVexActor"
	rival_vex_actor.position = Vector2(76.0, 8.0)
	rival_vex_actor.owner_lab = self
	var v_tex := vex_texture if vex_texture != null else BW2SpriteAtlas.load_tex("res://assets/characters/bw2/vex_trainer.png")
	rival_vex_actor.set_visual_texture(v_tex)
	props_root.add_child(rival_vex_actor)

	# 4. Interactive Research Consoles & Mainframes (Spacious West Genetics Wing & East Mainframe Wing!)
	var revival_matrix := RevivalMatrixTerminal.new()
	revival_matrix.name = "RevivalMatrixTerminal"
	revival_matrix.position = Vector2(-176.0, -14.0)
	props_root.add_child(revival_matrix)

	var dex_console := _PaleodexConsole.new()
	dex_console.name = "PaleodexConsole"
	dex_console.console_title = "PALEODEX & AMBERBOX"
	dex_console.accent = accent_color
	dex_console.pixel_font = pixel_font
	dex_console.position = Vector2(176.0, -14.0)
	props_root.add_child(dex_console)

	var guide_console := _BattleManualTerminal.new()
	guide_console.name = "BattleManualTerminal"
	guide_console.accent = secondary_accent
	guide_console.pixel_font = pixel_font
	guide_console.position = Vector2(-176.0, 48.0)
	props_root.add_child(guide_console)

	var research_board := _ResearchBoardTerminal.new()
	research_board.name = "ResearchBoardTerminal"
	research_board.accent = accent_color
	research_board.pixel_font = pixel_font
	research_board.position = Vector2(176.0, 48.0)
	props_root.add_child(research_board)

	# 5. Four Lively Scientific Assistants (West Genetics Bay, East Mainframe Bay, Bio-Tank & 2F Observation Gallery)
	lab_assistants.clear()
	var assistant_specs: Array[Dictionary] = [
		{
			"name": "AssistantRevival",
			"speaker": "AIDE REN (FOSSIL LAB)",
			"role": "lab_assistant_m",
			"pos": Vector2(-146.0, 14.0),
			"facing": Vector2.LEFT,
			"is_2f": false,
			"patrol_half_x": 0.0,
			"gift_potion": false,
			"lines": [
				"The Revival Matrix in this west genetics wing reconstructs ancient DNA straight from unearthed Amber Fossils.",
				"Don't forget to equip Held Relics in your Bag too—they trigger real-time perks like Focus Sash & Leftovers in battle!",
			],
		},
		{
			"name": "AssistantPaleodex",
			"speaker": "AIDE LIN (DATA DESK)",
			"role": "lab_assistant_f",
			"pos": Vector2(146.0, 14.0),
			"facing": Vector2.RIGHT,
			"is_2f": false,
			"patrol_half_x": 0.0,
			"gift_potion": true,
			"lines": [
				"I'm logging regional sightings on the Paleodex & AmberBox mainframe! Every species you catch unlocks habitat stats.",
				"Take this spare Potion for Route 1—healing between real-time bouts keeps your squad sharp!",
			],
		},
		{
			"name": "AssistantBalcony",
			"speaker": "AIDE TOBIAS (2F ARCHIVES)",
			"role": "paleo_tech_guy",
			"pos": Vector2(-24.0, -132.0),
			"facing": Vector2.DOWN,
			"is_2f": true,
			"patrol_half_x": 84.0,
			"gift_potion": false,
			"lines": [
				"Welcome up to the Observation Gallery! Our mainframes track the Amber Grid—an ancient geothermal network tying all three eras together.",
				"Legends say three Apex Fossils—Ignition, Conduit, and Extinction—anchor the Grid's deepest vaults.",
			],
		},
		{
			"name": "AssistantAquarium",
			"speaker": "AIDE MIKA (MARINE BIO)",
			"role": "aurora",
			"pos": Vector2(-74.0, -64.0),
			"facing": Vector2.UP,
			"is_2f": false,
			"patrol_half_x": 0.0,
			"gift_potion": false,
			"lines": [
				"Watch how our Finnyx and ammonite specimens dart in figure-eights whenever a Triassic tremor rolls through.",
				"They sense shifts in the Kindle Isles' deep thermal vents hours before our seismographs do!",
			],
		},
	]
	for spec in assistant_specs:
		var aide := _LabAssistantActor.new()
		aide.name = str(spec["name"])
		aide.speaker_name = str(spec["speaker"])
		aide.character_role = str(spec["role"])
		aide.position = spec["pos"] as Vector2
		aide.base_pos = aide.position
		aide.base_facing = spec["facing"] as Vector2
		aide.is_on_2f = bool(spec["is_2f"])
		aide.patrol_half_x = float(spec["patrol_half_x"])
		aide.gives_starter_potion = bool(spec["gift_potion"])
		var lines_arr: Array[String] = []
		for ln in (spec["lines"] as Array):
			lines_arr.append(str(ln))
		aide.dialogue_lines = lines_arr
		aide.owner_lab = self
		props_root.add_child(aide)
		lab_assistants.append(aide)


func _build_split_level_colliders(parent: Node2D) -> void:
	## Solid tight collision barriers separating 1F, Twin Side Staircases, and 2F Mezzanine Balcony
	## so the player walks smoothly upstairs without ever clipping railings, furniture, or aquarium glass!
	var struct_body := StaticBody2D.new()
	struct_body.name = "SplitLevelLabColliders"
	parent.add_child(struct_body)

	var boxes: Array[Array] = [
		# Back 2F Observation Balcony Railing + 1F Bio-Tank Wall Divider (x: -206..+206, y: -108..-92)
		[Vector2(0.0, -100.0), Vector2(412.0, 16.0)],
		# Left Recessed Corner Steel Staircase Inner Railing (open south of y > +16!)
		[Vector2(-211.0, -45.0), Vector2(10.0, 118.0)],
		# Right Recessed Corner Steel Staircase Inner Railing
		[Vector2(211.0, -45.0), Vector2(10.0, 118.0)],
		# 2F North Mainframe Archives & Central Skull Pedestal (leaves generous wide 2F walkway y: -152..-112!)
		[Vector2(-148.0, -169.0), Vector2(88.0, 20.0)],
		[Vector2(148.0, -169.0), Vector2(88.0, 20.0)],
		[Vector2(0.0, -170.0), Vector2(72.0, 18.0)],
		# Twin Tall Glowing Amber-DNA Cryo-Containment Cylinders flanking the North Bio-Tank
		[Vector2(-104.0, -84.0), Vector2(22.0, 20.0)],
		[Vector2(104.0, -84.0), Vector2(22.0, 20.0)],
		# Lab Party Recovery Pod Console (NE Atrium edge beside Professor's zone)
		[Vector2(112.0, -38.0), Vector2(22.0, 20.0)],
		# South Foyer Potted Prehistoric Ferns flanking the wide entrance concourse (clear of Fossil Case & Trilobug!)
		[Vector2(-66.0, 158.0), Vector2(20.0, 18.0)],
		[Vector2(66.0, 158.0), Vector2(20.0, 18.0)],
	]
	for entry in boxes:
		var cs := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = entry[1] as Vector2
		cs.shape = rs
		cs.position = entry[0] as Vector2
		struct_body.add_child(cs)


func _build_lab_dialogue_banner() -> void:
	_lab_hud_layer = CanvasLayer.new()
	_lab_hud_layer.name = "LabHUDLayer"
	_lab_hud_layer.layer = 60
	add_child(_lab_hud_layer)

	_alarm_flash_rect = ColorRect.new()
	_alarm_flash_rect.name = "LabAlarmFlashRect"
	_alarm_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_alarm_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alarm_flash_rect.color = Color(0.95, 0.14, 0.14, 0.0)
	_lab_hud_layer.add_child(_alarm_flash_rect)

	_banner_panel = PanelContainer.new()
	_banner_panel.name = "LabDialogueBanner"
	_banner_panel.visible = false
	_banner_panel.position = Vector2(10.0, 164.0)
	_banner_panel.size = Vector2(364.0, 66.0)
	_banner_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_banner_panel.add_theme_stylebox_override(
		"panel",
		HD2DDialogueBox._make_9patch(HD2DDialogueBox.MAIN_FRAME_TEX_PATH, 10, 10, 7, 10, 7, Color("#101828"), Color("#C8944A"))
	)
	MesozoicUIStyle.register_active_dialogue(_banner_panel)
	_lab_hud_layer.add_child(_banner_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	_banner_panel.add_child(hbox)

	_banner_portrait_frame = PanelContainer.new()
	_banner_portrait_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_banner_portrait_frame.custom_minimum_size = Vector2(46.0, 46.0)
	_banner_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_banner_portrait_frame.add_theme_stylebox_override(
		"panel",
		HD2DDialogueBox._make_9patch(HD2DDialogueBox.PORTRAIT_FRAME_TEX_PATH, 5, 3, 3, 3, 2, Color("#0C1322"), Color("#D8A44A"))
	)
	hbox.add_child(_banner_portrait_frame)

	_banner_portrait_rect = TextureRect.new()
	_banner_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_banner_portrait_rect.custom_minimum_size = Vector2(40.0, 40.0)
	_banner_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_banner_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_banner_portrait_frame.add_child(_banner_portrait_rect)
	_banner_portrait_frame.visible = false

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 2)
	hbox.add_child(vbox)

	_banner_speaker = Label.new()
	_banner_speaker.add_theme_font_size_override("font_size", 8)
	_banner_speaker.add_theme_color_override("font_color", Color("#FFE28A"))
	if pixel_font != null:
		_banner_speaker.add_theme_font_override("font", pixel_font)
	vbox.add_child(_banner_speaker)

	_banner_text = Label.new()
	_banner_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_banner_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_banner_text.add_theme_font_size_override("font_size", 7)
	_banner_text.add_theme_color_override("font_color", Color("#F2EAD3"))
	if pixel_font != null:
		_banner_text.add_theme_font_override("font", pixel_font)
	vbox.add_child(_banner_text)

	_banner_advance_hint = MesozoicUIStyle.attach_pulsing_continue_caret(_banner_panel, pixel_font, "[E]", 7, 11.0, 6.0)
	_banner_advance_hint.visible = false


func _sync_pedestal_and_rival_states() -> void:
	var chosen := bool(GameState.get_flag("starter_chosen", false))
	var rescue_done := bool(GameState.get_flag(StoryFlags.ACT1_PROF_BIRCH_RESCUE_DONE, false))
	var post_rescue_done := bool(GameState.get_flag(StoryFlags.ACT1_LAB_POST_RESCUE_DONE, false))
	var rival_defeated := GameState.is_trainer_defeated(RIVAL_LAB_TRAINER_ID)
	var p_starter := GameState.player_starter_id
	var r_starter := GameState.rival_starter_id
	if chosen and p_starter.is_empty() and not GameState.party.is_empty():
		p_starter = str(GameState.party[0].get("species_id", "kindlony")).to_lower()
	if chosen and r_starter.is_empty():
		r_starter = str(GameState.get_flag("rival_vex_starter", GameState.get_rival_counter_starter(p_starter))).to_lower()

	var rival_orb_claimed := chosen and (post_rescue_done or rival_defeated)
	for raw_key in pedestals.keys():
		var sp_id: String = str(raw_key)
		var ped: _BioContainmentPedestal = pedestals[sp_id] as _BioContainmentPedestal
		var claimed: bool = (chosen and sp_id == p_starter) or (rival_orb_claimed and sp_id == r_starter)
		ped.set_orb_claimed(claimed, false)

	# Prof. von Valencius is out on Route 1 until rescued — never appears in two places at once!
	var prof_in_lab := rescue_done or post_rescue_done or rival_defeated
	if is_instance_valid(valencius_npc):
		valencius_npc.visible = prof_in_lab
		valencius_npc.collision_layer = 2 if prof_in_lab else 0

	_rival_guarding_exit = chosen and rescue_done and (not trigger_immediate_rival_battle) and (not rival_defeated) and not bool(GameState.get_flag(StoryFlags.ACT1_VEX_TOWN_BATTLE_DONE, false))
	var rival_still_in_lab := (not rival_defeated) and (
		not bool(GameState.get_flag(StoryFlags.ACT1_VEX_TOWN_BATTLE_DONE, false))
		and not bool(GameState.get_flag(StoryFlags.ACT1_VEX_ROUTE1_EXIT, false))
	)
	if is_instance_valid(rival_vex_actor):
		rival_vex_actor.visible = rival_still_in_lab
		rival_vex_actor.collision_layer = 4 if rival_still_in_lab else 0
		if _rival_guarding_exit:
			rival_vex_actor.position = Vector2(28.0, get_room_rect().end.y - 30.0)
		elif chosen and rival_defeated:
			rival_vex_actor.position = Vector2(102.0, -34.0)
		if rival_still_in_lab and is_instance_valid(player) and rival_vex_actor.position.distance_to(player.position) < 28.0:
			var fallback_spot := Vector2(72.0, 6.0) if rival_vex_actor.position.distance_to(Vector2(72.0, 6.0)) > 16.0 else Vector2(102.0, -34.0)
			if fallback_spot.distance_to(player.position) >= 28.0:
				rival_vex_actor.position = fallback_spot


func is_exit_unlocked() -> bool:
	if bool(GameState.get_flag("starter_chosen", false)):
		return true
	# Before finding the Professor on Route 1, you can freely leave the Lab to go look for him!
	return not bool(GameState.get_flag(StoryFlags.ACT1_PROF_ROUTE1_HELP_REQUESTED, false))


func _process(delta: float) -> void:
	super._process(delta)
	if _dialogue_ack_lock_timer > 0.0:
		_dialogue_ack_lock_timer = maxf(0.0, _dialogue_ack_lock_timer - delta)
	if is_instance_valid(_banner_advance_hint) and _banner_advance_hint.visible:
		_banner_hint_pulse_t += delta
		_banner_advance_hint.modulate.a = 0.65 + 0.35 * (0.5 + 0.5 * sin(_banner_hint_pulse_t * 6.5))


func _input(event: InputEvent) -> void:
	var can_dismiss_banner := _banner_dismissible and is_instance_valid(_banner_panel) and _banner_panel.visible
	if not _waiting_for_dialogue_ack and not can_dismiss_banner:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return
	var is_ack := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
	if not is_ack and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_Z]:
			is_ack = true
	if not is_ack and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			is_ack = true
	if not is_ack:
		return
	get_viewport().set_input_as_handled()
	if _dialogue_ack_lock_timer > 0.0:
		return
	if _waiting_for_dialogue_ack:
		if _dialogue_typing_active:
			# First press finishes revealing the entire sentence immediately, with 0.25s lockout before advance
			_dialogue_typing_active = false
			if is_instance_valid(_banner_text):
				_banner_text.visible_characters = -1
			_dialogue_ack_lock_timer = DIALOGUE_INPUT_LOCKOUT_SEC
			if is_instance_valid(_banner_advance_hint):
				_banner_advance_hint.visible = true
			return
		_waiting_for_dialogue_ack = false
		if AudioManager != null:
			AudioManager.play_ui_sfx("confirm")
		return
	# Interactive single-line lab dialogue banner: dismiss immediately on [E / Space / Enter / Z / Click]!
	dismiss_lab_banner(true)


func dismiss_lab_banner(play_sfx: bool = false) -> void:
	if is_instance_valid(_banner_tween):
		_banner_tween.kill()
		_banner_tween = null
	_banner_dismissible = false
	if is_instance_valid(_banner_advance_hint):
		_banner_advance_hint.visible = false
	if is_instance_valid(_banner_panel):
		_banner_panel.visible = false
	if MesozoicUIStyle != null:
		MesozoicUIStyle.mark_dialogue_just_closed()
	if play_sfx and AudioManager != null:
		AudioManager.play_ui_sfx("confirm")


func show_lab_banner(speaker: String, message: String, _border_col: Color = Color(0.18, 0.92, 0.98), auto_hide_sec: float = 4.6, portrait_hint: String = "") -> void:
	if not is_instance_valid(_banner_panel):
		return
	if is_instance_valid(_banner_tween):
		_banner_tween.kill()
		_banner_tween = null
	var vp := get_viewport()
	if vp != null:
		vp.gui_release_focus()
	if is_instance_valid(_banner_portrait_frame) and is_instance_valid(_banner_portrait_rect):
		var p_tex := BW2CharacterSprite.load_portrait(portrait_hint if not portrait_hint.is_empty() else speaker)
		_banner_portrait_rect.texture = p_tex
		_banner_portrait_frame.visible = p_tex != null
	var disp_spk := GameState.format_story_text(speaker) if GameState != null else speaker
	var disp_msg := GameState.format_story_text(message) if GameState != null else message
	_banner_speaker.text = disp_spk.to_upper()
	_banner_text.text = disp_msg
	_banner_text.visible_characters = -1
	_banner_panel.visible = true
	_banner_panel.modulate.a = 1.0
	if auto_hide_sec > 0.0:
		_banner_dismissible = true
		_dialogue_ack_lock_timer = 0.0 if (auto_advance_for_qa or DisplayServer.get_name() == "headless") else 0.14
		if is_instance_valid(_banner_advance_hint):
			_banner_advance_hint.visible = true
		if auto_advance_for_qa or DisplayServer.get_name() == "headless":
			_banner_tween = create_tween()
			_banner_tween.tween_interval(auto_hide_sec)
			_banner_tween.tween_property(_banner_panel, "modulate:a", 0.0, 0.25)
			_banner_tween.tween_callback(func() -> void:
				_banner_dismissible = false
				if is_instance_valid(_banner_advance_hint):
					_banner_advance_hint.visible = false
				if is_instance_valid(_banner_panel):
					_banner_panel.visible = false
			)
	else:
		_banner_dismissible = false
		if is_instance_valid(_banner_advance_hint):
			_banner_advance_hint.visible = false


func show_lab_dialogue_and_wait(speaker: String, message: String, border_col: Color = Color(0.18, 0.92, 0.98), portrait_hint: String = "", hide_after: bool = false) -> void:
	## Classic Pokémon press-to-advance dialogue line (typewriter reveal + wait for [E]/[Enter]/[Space]/Click).
	## Automatically fast-advances in headless QA runs so automated suites never stall.
	show_lab_banner(speaker, message, border_col, 0.0, portrait_hint)
	if not is_inside_tree() or get_tree() == null:
		return
	if auto_advance_for_qa or DisplayServer.get_name() == "headless":
		await get_tree().create_timer(0.05).timeout
		if hide_after and is_instance_valid(_banner_panel):
			_banner_panel.visible = false
		return

	if AudioManager != null:
		AudioManager.play_ui_sfx("dialogue")
	_waiting_for_dialogue_ack = true
	_dialogue_ack_lock_timer = DIALOGUE_INPUT_LOCKOUT_SEC
	if is_instance_valid(_banner_advance_hint):
		_banner_advance_hint.visible = false

	var instant_text: bool = TrainerSettings != null and TrainerSettings.is_instant_text_active()
	var total_chars: int = message.length()
	if not instant_text and total_chars > 0 and is_instance_valid(_banner_text):
		_dialogue_typing_active = true
		var cps: float = TrainerSettings.get_typewriter_cps() if TrainerSettings != null else 38.0
		var shown: float = 0.0
		_banner_text.visible_characters = 0
		while _dialogue_typing_active and _waiting_for_dialogue_ack and is_inside_tree():
			await get_tree().process_frame
			shown += maxf(0.001, get_process_delta_time()) * cps
			var c_idx := mini(total_chars, int(shown))
			_banner_text.visible_characters = c_idx
			if c_idx >= total_chars:
				_dialogue_typing_active = false
				_dialogue_ack_lock_timer = maxf(_dialogue_ack_lock_timer, DIALOGUE_INPUT_LOCKOUT_SEC)
				break
	if is_instance_valid(_banner_text):
		_banner_text.visible_characters = -1
	_dialogue_typing_active = false

	if is_instance_valid(_banner_advance_hint):
		_banner_advance_hint.visible = true
	while _waiting_for_dialogue_ack and is_inside_tree():
		await get_tree().process_frame
	if is_instance_valid(_banner_advance_hint):
		_banner_advance_hint.visible = false
	if hide_after and is_instance_valid(_banner_panel):
		_banner_panel.visible = false
		if MesozoicUIStyle != null:
			MesozoicUIStyle.mark_dialogue_just_closed()


func _consume_pending_post_battle_dialogue() -> void:
	if GameState == null or _is_choreography_running:
		return
	var pending: Dictionary = GameState.consume_pending_post_battle_dialogue()
	if pending.is_empty():
		return
	var cid: String = str(pending.get("cutscene_id", "")).strip_edges().to_lower()
	if not cid.is_empty() and GameState.has_cutscene_played(cid):
		return
	if not cid.is_empty():
		GameState.mark_cutscene_played(cid, false)
	var lines_raw: Variant = pending.get("lines", PackedStringArray())
	var lines: PackedStringArray = PackedStringArray()
	if lines_raw is PackedStringArray:
		lines = lines_raw as PackedStringArray
	elif lines_raw is Array:
		for item in (lines_raw as Array):
			lines.append(str(item))
	if lines.is_empty():
		return
	if is_instance_valid(player):
		player.set_movement_locked(true)
	var speaker: String = str(pending.get("speaker", "Rival Rory"))
	var portrait_id: String = str(pending.get("portrait_id", "vex"))
	var border_col: Color = pending.get("accent_color", Color(1.0, 0.56, 0.24)) as Color
	for idx in range(lines.size()):
		await show_lab_dialogue_and_wait(speaker, lines[idx], border_col, portrait_id, idx == lines.size() - 1)
	if is_instance_valid(player):
		player.set_movement_locked(false)


func run_sera_remote_siphon_tremor(fast_mode: bool = false) -> void:
	if not fast_mode and GameState.has_cutscene_played("act1_lab_sera_tremor"):
		return
	GameState.set_flag(GameState.StoryFlags.ACT1_LAB_SERA_TREMOR_SEEN, true, false)
	if not fast_mode:
		GameState.mark_cutscene_played("act1_lab_sera_tremor", false)
	else:
		GameState.record_story_event("act1_lab_sera_tremor")
	BattleSFX.play_cue("glitch", self)
	if AudioManager != null:
		AudioManager.play_sfx("exclamation_alert", -0.10, -1.0)
	if is_instance_valid(_alarm_flash_rect):
		var fl := create_tween()
		fl.tween_property(_alarm_flash_rect, "color", Color(0.95, 0.14, 0.16, 0.28), 0.12)
		fl.tween_property(_alarm_flash_rect, "color", Color(0.10, 0.86, 1.0, 0.18), 0.14)
		fl.tween_property(_alarm_flash_rect, "color", Color(0.95, 0.14, 0.16, 0.24), 0.12)
		fl.tween_property(_alarm_flash_rect, "color", Color(0.0, 0.0, 0.0, 0.0), 0.22)
	var beats := StoryDirector.get_lab_sera_tremor_lines()
	for beat in beats:
		if fast_mode or auto_advance_for_qa or DisplayServer.get_name() == "headless":
			show_lab_banner(
				str(beat.get("speaker", "DR. WEBB")),
				str(beat.get("text", "")),
				beat.get("accent_color", Color(0.20, 0.92, 1.0)) as Color,
				1.8 if fast_mode else 0.0,
				str(beat.get("portrait_id", "sera"))
			)
			if not fast_mode and is_inside_tree() and get_tree() != null:
				await get_tree().create_timer(0.05).timeout
		else:
			await show_lab_dialogue_and_wait(
				str(beat.get("speaker", "DR. WEBB")),
				str(beat.get("text", "")),
				beat.get("accent_color", Color(0.20, 0.92, 1.0)) as Color,
				str(beat.get("portrait_id", "sera")),
				false
			)
	sera_remote_siphon_triggered.emit()


func trigger_ignisaur_prime_distant_roar(wait_for_ack: bool = false) -> void:
	GameState.set_flag(GameState.StoryFlags.ACT1_IGNISAUR_ROAR_SEEN, true, false)
	if AudioManager != null:
		AudioManager.play_cry("ignition_fossil", 0.72)
	if is_instance_valid(_alarm_flash_rect):
		var fl := create_tween()
		fl.tween_property(_alarm_flash_rect, "color", Color(0.12, 0.04, 0.04, 0.34), 0.18)
		fl.tween_property(_alarm_flash_rect, "color", Color(1.0, 0.36, 0.10, 0.18), 0.16)
		fl.tween_property(_alarm_flash_rect, "color", Color(0.0, 0.0, 0.0, 0.0), 0.32)
	if wait_for_ack:
		await show_lab_dialogue_and_wait(
			"DISTANT VOLCANIC ROAR",
			"A massive obsidian shadow sweeps across the skylight as a primordial roar shakes the Basin—IGNISAUR PRIME is stirring.",
			Color(1.0, 0.38, 0.14),
			"valencius",
			true
		)
	else:
		show_lab_banner(
			"DISTANT VOLCANIC ROAR",
			"A massive obsidian shadow sweeps across the skylight as a primordial roar shakes the Basin—IGNISAUR PRIME is stirring.",
			Color(1.0, 0.38, 0.14),
			5.0,
			"valencius"
		)
	ignisaur_roar_triggered.emit()


func trigger_exit(triggering_player: Node2D = null, perform_scene_change: bool = true) -> void:
	if _is_choreography_running:
		return

	# Gate exit once Prof. von Valencius asked you to grab a starter for Route 1!
	if not is_exit_unlocked():
		var reminder := "Prof. von Valencius needs your help on Route 1! Pick a partner off the table before leaving!"
		BattleSFX.play_cue("cancel", self)
		show_lab_banner("RIVAL RORY", reminder, Color(1.0, 0.72, 0.22), 2.8, "vex")
		var actor := triggering_player if is_instance_valid(triggering_player) else player
		if is_instance_valid(actor):
			actor.global_position.y -= 16.0
			if actor.has_method("set_facing"):
				actor.call("set_facing", Vector2.UP)
		exit_blocked_no_starter.emit(reminder)
		return

	# Optional departure rival challenge when trigger_immediate_rival_battle == false
	if _rival_guarding_exit and not GameState.is_trainer_defeated(RIVAL_LAB_TRAINER_ID):
		_rival_guarding_exit = false
		await _launch_rival_first_battle(triggering_player as OverworldPlayer)
		return

	await super.trigger_exit(triggering_player, perform_scene_change)


func open_starter_popup(species_id: String, interacting_player: OverworldPlayer = null) -> void:
	if _is_choreography_running or is_instance_valid(active_starter_popup):
		return

	if bool(GameState.get_flag("starter_chosen", false)):
		# The starter display sits between the visitor and the professor.
		if OperationSynapseManager.is_unlocked():
			OperationSynapseManager.run_valencius_lab_briefing(self, interacting_player if is_instance_valid(interacting_player) else player)
			return
		if bool(GameState.get_flag(StoryFlags.ACT1_PROF_BIRCH_RESCUE_DONE, false)):
			show_lab_banner(
				"PROF. VON VALENCIUS",
				"You've already bonded with %s! Take good care of your partner." % GameState.player_starter_id.capitalize(),
				accent_color,
				2.2,
				"valencius"
			)
		else:
			show_lab_banner(
				"RIVAL RORY",
				"You already grabbed %s—hurry back north to Route 1 and help Prof. von Valencius!" % GameState.player_starter_id.capitalize(),
				Color(1.0, 0.62, 0.28),
				2.6,
				"vex"
			)
		return

	if not auto_advance_for_qa and DisplayServer.get_name() != "headless" and not bool(GameState.get_flag(StoryFlags.ACT1_PROF_ROUTE1_HELP_REQUESTED, false)):
		BattleSFX.play_cue("cancel", self)
		show_lab_banner(
			"STARTER TABLE",
			"Three starter Pokeballs rest on Prof. von Valencius's table, but he isn't here! Head north onto ROUTE 1 to find the Professor first!",
			accent_color,
			3.8,
			""
		)
		return

	var actor := interacting_player if is_instance_valid(interacting_player) else player
	if is_instance_valid(actor):
		actor.set_movement_locked(true)

	BattleSFX.play_cue("confirm", self)
	active_starter_popup = StarterShowcaseUI.new(species_id, pixel_font)
	active_starter_popup.name = "StarterSelectionPopup"
	active_starter_popup.starter_textures = starter_textures
	active_starter_popup.starter_cycled.connect(_on_starter_showcase_cycled)
	active_starter_popup.starter_confirmed.connect(_on_starter_confirmed)
	active_starter_popup.cancelled.connect(_on_starter_popup_cancelled)
	add_child(active_starter_popup)
	_on_starter_showcase_cycled(species_id)
	starter_popup_opened.emit(species_id)


func _on_starter_showcase_cycled(species_id: String) -> void:
	for k in pedestals.keys():
		var p_node := pedestals[k] as CanvasItem
		if is_instance_valid(p_node):
			p_node.modulate = Color(1.18, 1.14, 1.02, 1.0) if str(k) == species_id else Color(0.86, 0.86, 0.90, 1.0)


func _on_starter_popup_cancelled() -> void:
	active_starter_popup = null
	for k in pedestals.keys():
		var p_node := pedestals[k] as CanvasItem
		if is_instance_valid(p_node):
			p_node.modulate = Color.WHITE
	if is_instance_valid(player):
		player.set_movement_locked(false)


func _on_starter_confirmed(species_id: String) -> void:
	active_starter_popup = null
	await _run_starter_claim_choreography(species_id)


func _run_starter_claim_choreography(species_id: String) -> void:
	if _is_choreography_running:
		return
	_is_choreography_running = true

	if is_instance_valid(player):
		player.set_movement_locked(true)

	# 0. Align player cleanly in front of their chosen Poké Ball if standing at the front of the table
	#    (prevents Rival Rory's counter-pick pedestal from ever colliding with the player's spot!)
	var chosen_ped: _BioContainmentPedestal = pedestals.get(species_id, null) as _BioContainmentPedestal
	if is_instance_valid(player) and is_instance_valid(chosen_ped):
		var at_table_front: bool = (
			absf(player.position.x) <= 58.0
			and player.position.y >= 16.0
			and player.position.y <= 46.0
		)
		if at_table_front:
			var aligned_pos := Vector2(chosen_ped.position.x, clampf(player.position.y, 28.0, 32.0))
			await _step_player_to_pos(aligned_pos, Vector2.UP)
		else:
			player.set_facing(Vector2.UP)

	# 1. Play orb-release flash ring + species cry SFX at player's chosen pedestal & hide orb
	if is_instance_valid(chosen_ped):
		chosen_ped.set_orb_claimed(true, true)
	BattleSFX.play_cue("orb_pop", self)
	if AudioManager != null:
		AudioManager.play_cry(species_id)
	else:
		BattleSFX.play_cue("creature_cry", self)

	# 2. Initialize Lv.5 starter in GameState, catch in Paleodex, emit party_changed -> spawns Follower!
	var starter: Dictionary = GameState.select_starter(species_id, false)
	GameState.set_flag("intro_complete", true, false)
	var rival_sp: String = GameState.rival_starter_id
	var p_name := str(starter.get("display_name", species_id.capitalize()))

	if is_instance_valid(follower):
		follower.sync_with_lead_party_member()
		follower.teleport_to_player()
		var follow_on := TrainerSettings.follow_partner_enabled if TrainerSettings != null else true
		follower.visible = follow_on

	await show_lab_dialogue_and_wait(
		"PALEO-LINK REGISTRY",
		"%s joined your party at Lv.5 and is now walking right beside you!" % p_name,
		chosen_ped.accent if is_instance_valid(chosen_ped) else accent_color,
		"",
		false
	)

	# Persist starter choice immediately so the player can rush straight back to Route 1 to rescue the Professor!
	GameState.set_flag("starter_chosen", true, false)
	if auto_save_on_choice:
		GameState.save_game()
	_sync_pedestal_and_rival_states()

	var rescue_already_done := bool(GameState.get_flag(StoryFlags.ACT1_PROF_BIRCH_RESCUE_DONE, false))
	if not rescue_already_done:
		await show_lab_dialogue_and_wait(
			"RIVAL RORY",
			"The Professor's still cornered by that wild Velorix on ROUTE 1! Hurry back north with %s and rescue him—I'll wait right here until you get back." % p_name,
			Color(1.0, 0.56, 0.24),
			"vex",
			true
		)
		starter_claim_sequence_completed.emit(species_id, rival_sp)
		if is_instance_valid(player):
			player.set_movement_locked(false)
		_is_choreography_running = false
		return

	# If Route 1 rescue is already cleared, run the full post-rescue Paleodex + Heal + Rival Battle ceremony!
	starter_claim_sequence_completed.emit(species_id, rival_sp)
	_is_choreography_running = false
	await _run_post_rescue_lab_ceremony()


func _give_scout_supplies() -> bool:
	# Prevent repeat handouts if the ceremony resumes after saving or a lost duel.
	if GameState.get_flag("field_scout_supplies_given", false) or GameState.get_flag(StoryFlags.ACT1_LAB_POST_RESCUE_DONE, false):
		return false
	GameState.set_flag("field_scout_supplies_given", true, false)
	GameState.bag["amber_orb"] = int(GameState.bag.get("amber_orb", 0)) + 5
	GameState.bag["potion"] = int(GameState.bag.get("potion", 0)) + 3
	return true


func _run_post_rescue_lab_ceremony() -> void:
	## Classic Post-Rescue Lab Ceremony:
	##   1. Prof. von Valencius thanks you for rescuing him on Route 1 & officially entrusts your starter
	##   2. Hands you the Paleodex + 5 Poké Balls + 3 Potions
	##   3. Rival Rory (waiting in the Lab) claims the counter-starter Poké Ball & challenges you
	##   4. Prof. von Valencius steps in and HEALS your Pokémon to 100% HP FIRST before the battle!
	##   5. Launches Rival Rory's Lv. 5 Lab Battle cleanly.
	if _is_choreography_running or GameState == null:
		return
	_is_choreography_running = true
	_sync_pedestal_and_rival_states()
	if is_instance_valid(player):
		player.set_movement_locked(true)
		player.set_facing(Vector2.UP)

	var p_disp := GameState.get_player_display_name()
	var r_disp := GameState.get_rival_name()
	var species_id := GameState.player_starter_id.strip_edges().to_lower()
	if species_id.is_empty() and not GameState.party.is_empty():
		species_id = str(GameState.party[0].get("species_id", "kindlony")).to_lower()
	var p_starter_name := species_id.capitalize()
	if not GameState.party.is_empty():
		p_starter_name = str(GameState.party[0].get("display_name", p_starter_name))
	var rival_sp := GameState.resolve_rival_counter_starter()
	GameState.rival_starter_id = rival_sp
	GameState.set_flag("rival_vex_starter", rival_sp, false)
	var r_starter_name := rival_sp.capitalize()

	# 1. Prof. von Valencius thanks you & officially entrusts your starter!
	await show_lab_dialogue_and_wait(
		"PROF. VON VALENCIUS",
		"Thanks again for rescuing me out on Route 1, %s! %s already trusts you completely—please keep it as your official partner!" % [p_disp, p_starter_name],
		accent_color,
		"valencius",
		false
	)

	# 2. Paleodex & Field Scout Welcome Kit Ceremony
	GameState.set_flag("pokedex_obtained", true, false)
	GameState.set_flag("has_paleodex", true, false)
	GameState.set_flag("prof_valencia_intro_done", true, false)
	var gave_supplies := _give_scout_supplies()
	if AudioManager != null:
		AudioManager.play_jingle("item_get")
	await show_lab_dialogue_and_wait(
		"PROF. VON VALENCIUS",
		"Here's your Paleodex, five Pokeballs and three Potions. See that first entry? You and Velorix wrote it together." if gave_supplies else "Keep that Paleodex close. Our first clue was a sound the Grid couldn't hear.",
		accent_color,
		"valencius",
		false
	)

	# 3. Rival Rory walks over, claims his counter-pick Poké Ball & challenges you!
	var rival_ped: _BioContainmentPedestal = pedestals.get(rival_sp, null) as _BioContainmentPedestal
	if is_instance_valid(rival_vex_actor) and is_instance_valid(rival_ped):
		var claim_plan := _resolve_rival_claim_target(rival_ped)
		var target_pos: Vector2 = claim_plan["pos"] as Vector2
		var claim_facing: Vector2 = claim_plan["facing"] as Vector2
		var waypoints := _build_rival_walk_waypoints(rival_vex_actor.position, target_pos)
		await _walk_rival_along_waypoints(waypoints, claim_facing)

		rival_ped.set_orb_claimed(true, true)
		BattleSFX.play_cue("orb_pop", self)
		if not auto_advance_for_qa and DisplayServer.get_name() != "headless" and is_inside_tree() and get_tree() != null:
			await get_tree().create_timer(0.18).timeout

		rival_vex_actor.use_custom_facing = false
		if is_instance_valid(player):
			var to_vex := rival_vex_actor.position - player.position
			if to_vex.length_squared() > 1.0:
				player.set_facing(to_vex.normalized())

	await show_lab_dialogue_and_wait(
		"RIVAL RORY",
		"You picked %s. Knew you would. That's why I saved this Pokeball for %s." % [p_starter_name, r_starter_name],
		Color(1.0, 0.52, 0.24),
		"vex",
		false
	)
	await show_lab_dialogue_and_wait(
		"RIVAL RORY",
		"You ran toward that cry without a partner, %s. Reckless. Let's see what you can do with one." % p_disp,
		Color(1.0, 0.52, 0.24),
		"vex",
		false
	)

	# 4. Prof. von Valencius steps in and HEALS your Pokémon FIRST before the Rival Battle!
	await show_lab_dialogue_and_wait(
		"PROF. VON VALENCIUS",
		"Easy, %s. Give me a moment to heal %s's team after that Velorix. I want a fair match." % [r_disp, p_disp],
		accent_color,
		"valencius",
		false
	)
	GameState.heal_full_party(false)
	if AudioManager != null:
		AudioManager.play_jingle("heal_jingle")
	if is_instance_valid(_alarm_flash_rect):
		var hfl := create_tween()
		hfl.tween_property(_alarm_flash_rect, "color", Color(0.45, 0.96, 0.62, 0.24), 0.16)
		hfl.tween_property(_alarm_flash_rect, "color", Color(1.0, 0.92, 0.56, 0.18), 0.16)
		hfl.tween_property(_alarm_flash_rect, "color", Color(0.0, 0.0, 0.0, 0.0), 0.26)
	await show_lab_dialogue_and_wait(
		"PROF. VON VALENCIUS",
		"There—your Pokémon are restored to 100% HP! Alright you two, show me what you've got!",
		Color(0.36, 0.94, 0.62),
		"valencius",
		true
	)

	GameState.set_flag(StoryFlags.ACT1_LAB_POST_RESCUE_DONE, true, false)
	if auto_save_on_choice:
		GameState.save_game()

	# 5. Launch Rival Rory's Lv.5 Battle!
	if trigger_immediate_rival_battle:
		await _launch_rival_first_battle(player)
	else:
		_rival_guarding_exit = true
		if is_instance_valid(rival_vex_actor):
			var exit_pos := Vector2(28.0, get_room_rect().end.y - 30.0)
			var exit_wps := _build_rival_exit_waypoints(rival_vex_actor.position, exit_pos)
			await _walk_rival_along_waypoints(exit_wps, Vector2.UP)
			rival_vex_actor.use_custom_facing = false

	if is_instance_valid(player):
		player.set_movement_locked(false)
	_is_choreography_running = false


func _step_player_to_pos(target_pos: Vector2, final_facing: Vector2) -> void:
	if not is_instance_valid(player):
		return
	var dist := player.position.distance_to(target_pos)
	if dist <= 2.0:
		player.position = target_pos
		player.set_facing(final_facing)
		return
	var move_dir := (target_pos - player.position).normalized()
	player.set_facing(move_dir)
	var fast_mode := auto_advance_for_qa or DisplayServer.get_name() == "headless"
	if fast_mode or not is_inside_tree():
		player.position = target_pos
		player.set_facing(final_facing)
		return
	player.set_meta("cutscene_walking", true)
	var dur := clampf(dist / 128.0, 0.14, 0.36)
	var tw := create_tween()
	tw.tween_property(player, "position", target_pos, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	player.set_meta("cutscene_walking", false)
	player.set_facing(final_facing)


func _is_point_clear_of_player_and_follower(pt: Vector2, min_player_dist: float = 30.0, min_follower_dist: float = 22.0) -> bool:
	if is_instance_valid(player) and pt.distance_to(player.position) < min_player_dist:
		return false
	if is_instance_valid(follower) and follower.visible and pt.distance_to(follower.position) < min_follower_dist:
		return false
	return true


static func _point_to_segment_distance(pt: Vector2, seg_a: Vector2, seg_b: Vector2) -> float:
	var ab := seg_b - seg_a
	var len_sq := ab.length_squared()
	if len_sq <= 0.0001:
		return pt.distance_to(seg_a)
	var t := clampf((pt - seg_a).dot(ab) / len_sq, 0.0, 1.0)
	return pt.distance_to(seg_a + ab * t)


func _is_polyline_clear(points: Array[Vector2], player_radius: float = 24.0, follower_radius: float = 18.0) -> bool:
	var has_p := is_instance_valid(player)
	var has_f := is_instance_valid(follower) and follower.visible
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		if has_p and _point_to_segment_distance(player.position, a, b) < player_radius:
			return false
		if has_f and _point_to_segment_distance(follower.position, a, b) < follower_radius:
			return false
	return true


func _resolve_rival_claim_target(rival_ped: Node2D) -> Dictionary:
	var rx := rival_ped.position.x
	var candidates: Array[Dictionary] = [
		{ "pos": Vector2(rx, 30.0), "facing": Vector2.UP },
		{ "pos": Vector2(rx, -20.0), "facing": Vector2.DOWN },
		{ "pos": Vector2(clampf(rx + 32.0, -44.0, 44.0), 30.0), "facing": Vector2.UP },
		{ "pos": Vector2(clampf(rx - 32.0, -44.0, 44.0), 30.0), "facing": Vector2.UP },
		{ "pos": Vector2(rx, 44.0), "facing": Vector2.UP },
		{ "pos": Vector2(62.0, 22.0), "facing": Vector2.LEFT },
	]
	for cand in candidates:
		var pt := cand["pos"] as Vector2
		if _is_point_clear_of_player_and_follower(pt, 30.0, 22.0):
			return cand
	# Last-resort guarantee: pick whichever candidate maximizes distance from player
	var best: Dictionary = candidates[0]
	var best_d := -1.0
	for cand in candidates:
		var pt := cand["pos"] as Vector2
		var d := pt.distance_to(player.position) if is_instance_valid(player) else 999.0
		if d > best_d:
			best_d = d
			best = cand
	return best


func _build_rival_walk_waypoints(start_pos: Vector2, target_pos: Vector2) -> Array[Vector2]:
	var right_x := 62.0
	if is_instance_valid(player) and absf(player.position.x - right_x) < 22.0 and player.position.y >= -20.0 and player.position.y <= 46.0:
		right_x = 74.0

	# Target is behind the starter table -> route cleanly along the right edge and behind the table
	if target_pos.y < -8.0:
		return [Vector2(right_x, -20.0), target_pos]

	# Try direct front-of-table L-turn first (clean & short whenever player/follower aren't in between!)
	var direct_front: Array[Vector2] = [Vector2(right_x, target_pos.y), target_pos]
	var direct_full: Array[Vector2] = [start_pos, direct_front[0], direct_front[1]]
	if _is_polyline_clear(direct_full, 25.0, 18.0):
		return direct_front

	# Otherwise route cleanly around the open stone dais south of the player & follower
	var blocker_max_y := 40.0
	if is_instance_valid(player) and player.position.y >= 14.0 and player.position.y <= 60.0:
		blocker_max_y = maxf(blocker_max_y, player.position.y)
	if is_instance_valid(follower) and follower.visible and follower.position.y >= 14.0 and follower.position.y <= 62.0:
		blocker_max_y = maxf(blocker_max_y, follower.position.y)
	var bypass_y := clampf(blocker_max_y + 22.0, 62.0, 74.0)
	var south_lane_x := 60.0 if absf(right_x - 62.0) < 1.0 else right_x
	var south_route: Array[Vector2] = [
		Vector2(south_lane_x, bypass_y),
		Vector2(target_pos.x, bypass_y),
		target_pos,
	]
	var south_full: Array[Vector2] = [start_pos, south_route[0], south_route[1], south_route[2]]
	if _is_polyline_clear(south_full, 22.0, 16.0):
		return south_route

	# Fallback: route behind the table (y = -20) around the west edge (-62) to front
	return [
		Vector2(right_x, -20.0),
		Vector2(-62.0, -20.0),
		Vector2(-62.0, target_pos.y),
		target_pos,
	]


func _build_rival_exit_waypoints(start_pos: Vector2, exit_pos: Vector2) -> Array[Vector2]:
	var direct_full: Array[Vector2] = [start_pos, exit_pos]
	if _is_polyline_clear(direct_full, 24.0, 18.0):
		return [exit_pos]
	return [
		Vector2(start_pos.x, 72.0),
		Vector2(exit_pos.x, 72.0),
		exit_pos,
	]


func _walk_rival_along_waypoints(waypoints: Array[Vector2], final_facing: Vector2) -> void:
	if not is_instance_valid(rival_vex_actor):
		return
	var fast_mode := auto_advance_for_qa or DisplayServer.get_name() == "headless"
	rival_vex_actor.use_custom_facing = true
	for wp in waypoints:
		var delta_v := wp - rival_vex_actor.position
		var seg_dist := delta_v.length()
		if seg_dist <= 1.5:
			rival_vex_actor.position = wp
			continue
		rival_vex_actor.current_facing = delta_v.normalized()
		rival_vex_actor.is_walking = true
		if fast_mode or not is_inside_tree():
			rival_vex_actor.position = wp
		else:
			var dur := clampf(seg_dist / 138.0, 0.12, 0.58)
			var walk_t := create_tween()
			walk_t.tween_property(rival_vex_actor, "position", wp, dur).set_trans(Tween.TRANS_LINEAR)
			await walk_t.finished
	rival_vex_actor.is_walking = false
	rival_vex_actor.current_facing = final_facing


func build_rival_first_battle_context() -> Dictionary:
	var rival_sp := GameState.resolve_rival_counter_starter()
	GameState.rival_starter_id = rival_sp
	GameState.set_flag("rival_vex_starter", rival_sp, false)
	var rival_mon := GameState.get_rival_vex_roster(1)[0]
	return {
		"mode": "trainer",
		"trainer_id": RIVAL_LAB_TRAINER_ID,
		"trainer_name": "Rival Rory",
		"is_first_rival_battle": true,
		"event_flag_to_set": GameState.StoryFlags.DEFEATED_VEX_R1,
		"party_roster": [rival_mon],
		"prize_money": 350,
		"is_apex_trial": false,
		"trial_id": "",
		"habitat_id": GameState.current_habitat_id,
		"weather": GameState.current_overworld_weather,
	}


func _launch_rival_first_battle(actor: OverworldPlayer = null) -> void:
	var ctx := build_rival_first_battle_context()
	rival_first_battle_triggered.emit(ctx)
	if auto_launch_battle and not battle_scene_path.is_empty():
		await GameState.launch_battle(ctx, actor if is_instance_valid(actor) else player, battle_scene_path)


# ==============================================================================
# Procedural Lab Props: Bio-Containment Pedestals & Rival Rory Actor
# ==============================================================================

class _BioContainmentPedestal extends StaticBody2D:
	var species_id: String = "kindlony"
	var accent: Color = Color(1.0, 0.44, 0.16)
	var secondary: Color = Color(1.0, 0.82, 0.28)
	var pedestal_tex: Texture2D = null
	var orb_tex: Texture2D = null
	var owner_lab: ValenciusLabInterior = null

	var _orb_claimed: bool = false
	var _flash_t: float = 0.0
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		collision_layer = 2
		collision_mask = 0
		if not is_in_group("interactables"):
			add_to_group("interactables")
		if not is_in_group("starter_pedestals"):
			add_to_group("starter_pedestals")
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(26.0, 22.0)
		col.shape = shape
		add_child(col)

	func is_orb_claimed() -> bool:
		return _orb_claimed

	func set_orb_claimed(claimed: bool, play_flash: bool = false) -> void:
		_orb_claimed = claimed
		if play_flash:
			_flash_t = 1.0
		queue_redraw()

	func interact(player_node: OverworldPlayer = null) -> void:
		if is_instance_valid(owner_lab):
			owner_lab.open_starter_popup(species_id, player_node)

	func _process(delta: float) -> void:
		_t += delta
		if _flash_t > 0.0:
			_flash_t = maxf(0.0, _flash_t - delta * 2.4)
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.65 + 0.35 * sin(_t * 3.8)
		# Ground shadow
		draw_circle(Vector2(0.0, 6.0), 13.0, Color(0.02, 0.03, 0.06, 0.38))

		# Carved volcanic basalt + titanium pedestal base
		if pedestal_tex != null:
			draw_texture_rect(pedestal_tex, Rect2(-14.0, -18.0, 28.0, 28.0), false)
		else:
			draw_rect(Rect2(-12.0, -6.0, 24.0, 14.0), Color(0.22, 0.26, 0.34))
			draw_rect(Rect2(-10.0, -8.0, 20.0, 4.0), Color(0.52, 0.58, 0.68))
			draw_rect(Rect2(-9.0, -2.0, 18.0, 2.5), Color(accent.r, accent.g, accent.b, 0.85 * pulse if not _orb_claimed else 0.25))

		# Classic Poké Ball resting cleanly on a subtle wood-and-brass coaster
		if not _orb_claimed:
			var bob := sin(_t * 2.6) * 0.8
			var orb_center := Vector2(0.0, -14.0 + bob)
			if orb_tex != null:
				draw_texture_rect(orb_tex, Rect2(orb_center - Vector2(6.0, 6.0), Vector2(12.0, 12.0)), false)
			else:
				# Crisp outer dark ink outline
				draw_circle(orb_center, 6.0, Color(0.08, 0.09, 0.12))
				# White bottom hemisphere
				draw_circle(orb_center, 5.0, Color(0.95, 0.95, 0.94))
				# Classic red top hemisphere
				var top_pts := PackedVector2Array()
				top_pts.append(orb_center + Vector2(-5.0, 0.0))
				for si in range(9):
					var ang := PI + (float(si) / 8.0) * PI
					top_pts.append(orb_center + Vector2(cos(ang) * 5.0, sin(ang) * 5.0))
				top_pts.append(orb_center + Vector2(5.0, 0.0))
				draw_colored_polygon(top_pts, Color(0.86, 0.14, 0.16))
				# Dark black center band + white release button
				draw_rect(Rect2(orb_center.x - 5.2, orb_center.y - 0.9, 10.4, 1.8), Color(0.08, 0.09, 0.12))
				draw_circle(orb_center, 2.2, Color(0.08, 0.09, 0.12))
				draw_circle(orb_center, 1.3, Color(0.98, 0.98, 0.98))

		# Orb-release expanding holographic flash ring
		if _flash_t > 0.0:
			var inv := 1.0 - _flash_t
			var r := lerpf(6.0, 38.0, inv)
			draw_circle(Vector2(0.0, -16.0), r * 0.5, Color(1.0, 0.96, 0.82, _flash_t * 0.45))
			draw_arc(Vector2(0.0, -16.0), r, 0.0, TAU, 28, Color(accent.r, accent.g, accent.b, _flash_t), 2.5)
			draw_arc(Vector2(0.0, -16.0), r * 0.72, 0.0, TAU, 24, Color(secondary.r, secondary.g, secondary.b, _flash_t), 1.5)


func open_starter_selection(species_id: String = "kindlony", player_node: OverworldPlayer = null) -> void:
	open_starter_popup(species_id, player_node)


func get_nearest_unclaimed_starter_id(from_pos: Vector2) -> String:
	var best_id := "kindlony"
	var best_d := 99999.0
	for sp_raw in pedestals.keys():
		var sp_id := str(sp_raw)
		var ped := pedestals[sp_id] as _BioContainmentPedestal
		if not is_instance_valid(ped) or ped.is_orb_claimed():
			continue
		var d := from_pos.distance_to(ped.global_position)
		if d < best_d:
			best_d = d
			best_id = sp_id
	return best_id


func _pick_starter_orb_at_screen_pos(screen_pos: Vector2) -> String:
	if not is_instance_valid(hd2d_stage) or not is_instance_valid(hd2d_stage.camera):
		return ""
	var cam := hd2d_stage.camera
	var best_sp := ""
	var best_px := 54.0
	for sp_id in ["kindlony", "finnyx", "cycylo"]:
		var ped := pedestals.get(sp_id) as _BioContainmentPedestal
		if not is_instance_valid(ped) or ped.is_orb_claimed():
			continue
		var w3 := Vector3(ped.position.x / 32.0, 1.05, ped.position.y / 32.0)
		if not cam.is_position_behind(w3):
			var screen_p := cam.unproject_position(w3)
			var d_px := screen_p.distance_to(screen_pos)
			if d_px < best_px:
				best_px = d_px
				best_sp = sp_id
	return best_sp


func is_blocking_pause_menu() -> bool:
	if _is_choreography_running or _waiting_for_dialogue_ack or is_instance_valid(active_starter_popup):
		return true
	if _banner_dismissible and is_instance_valid(_banner_panel) and _banner_panel.visible:
		return true
	return super.is_blocking_pause_menu()


func _unhandled_input(event: InputEvent) -> void:
	# Allow hovering & clicking directly on any of the 3 Starter Poké Balls on the Lab Table with the mouse!
	if _is_choreography_running or is_instance_valid(active_starter_popup):
		_hovered_starter_id = ""
		return
	if bool(GameState.get_flag("starter_chosen", false)):
		_hovered_starter_id = ""
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_hovered_starter_id = _pick_starter_orb_at_screen_pos(mm.position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var best_sp := _pick_starter_orb_at_screen_pos(mb.position)
			if not best_sp.is_empty():
				get_viewport().set_input_as_handled()
				open_starter_popup(best_sp, player)


class _StarterTableProxy extends StaticBody2D:
	var owner_lab: ValenciusLabInterior = null

	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		if not is_in_group("interactables"):
			add_to_group("interactables")

	func interact(player_node: OverworldPlayer = null) -> void:
		if not is_instance_valid(owner_lab):
			return
		var ref_pos := player_node.global_position if is_instance_valid(player_node) else global_position
		var sp_id := owner_lab.get_nearest_unclaimed_starter_id(ref_pos)
		owner_lab.open_starter_popup(sp_id, player_node)


class _ProfValenciusLabNPC extends StoryNPC:
	var owner_lab: ValenciusLabInterior = null

	func interact(player_node: OverworldPlayer = null) -> void:
		if is_instance_valid(owner_lab) and GameState != null and not bool(GameState.get_flag(GameState.StoryFlags.HAS_STARTER, false)):
			owner_lab.open_starter_popup("kindlony", player_node)
			return
		if is_instance_valid(owner_lab) and OperationSynapseManager.is_unlocked():
			OperationSynapseManager.run_valencius_lab_briefing(owner_lab, player_node)
			return
		super.interact(player_node)


class _BiomassExchangeTerminal extends StaticBody2D:
	var owner_lab: ValenciusLabInterior = null

	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(22.0, 16.0)
		col.shape = sh
		add_child(col)

	func get_interact_prompt() -> String:
		return "Rift Biomass Stone Exchange" if OperationSynapseManager.is_unlocked() else "Inspect Bio-Synthesizer"

	func interact(player_node: OverworldPlayer = null) -> void:
		if not is_instance_valid(owner_lab):
			return
		if OperationSynapseManager.is_unlocked() and OperationSynapseManager.get_current_act() >= 1:
			OperationSynapseManager.open_biomass_exchange_modal(owner_lab, player_node)
		else:
			HD2DDialogueBox.show_quick_dialogue(owner_lab, "BIO-SYNTHESIZER TERMINAL",
				"Prof. von Valencius's amber harmonic bio-synthesizer. Once Operation Synapse begins post-Champion, you can synthesize Swarm evolution stones from Rift Biomass right here!", "", player_node)


class _LabCharacterVisual extends Node2D:
	var _sprite: Sprite2D = null
	var _coat: Color = Color(0.9, 0.92, 0.96)
	var _trim: Color = Color(0.20, 0.92, 0.98)

	func set_visual(tex: Texture2D, coat_col: Color, trim_col: Color) -> void:
		_coat = coat_col
		_trim = trim_col
		if tex != null:
			if not is_instance_valid(_sprite):
				_sprite = Sprite2D.new()
				_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				add_child(_sprite)
			_sprite.texture = tex
			var sc := clampf(26.0 / maxf(1.0, tex.get_size().y), 0.18, 1.0)
			_sprite.scale = Vector2(sc, sc)
			_sprite.position = Vector2(0.0, -6.0)
			_sprite.visible = true
		elif is_instance_valid(_sprite):
			_sprite.visible = false
		queue_redraw()

	func _draw() -> void:
		draw_circle(Vector2(0.0, 5.0), 6.5, Color(0.0, 0.0, 0.0, 0.34))
		if is_instance_valid(_sprite) and _sprite.visible:
			return
		draw_rect(Rect2(-6.0, -9.0, 12.0, 13.0), _coat)
		draw_rect(Rect2(-5.0, -3.0, 10.0, 2.0), _trim)
		draw_rect(Rect2(-4.5, -16.0, 9.0, 7.5), Color(0.94, 0.78, 0.64))
		draw_rect(Rect2(-5.0, -18.0, 10.0, 3.0), _coat.darkened(0.35))


class _LabRivalActor extends StaticBody2D:
	var owner_lab: ValenciusLabInterior = null
	var current_facing: Vector2 = Vector2.LEFT
	var is_walking: bool = false
	var use_custom_facing: bool = false
	var _vis: _LabCharacterVisual = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(18.0, 14.0)
		col.shape = shape
		add_child(col)
		_ensure_vis()

	func _ensure_vis() -> void:
		if not is_instance_valid(_vis):
			_vis = _LabCharacterVisual.new()
			add_child(_vis)

	func set_visual_texture(tex: Texture2D) -> void:
		_ensure_vis()
		_vis.set_visual(tex, Color(0.18, 0.22, 0.32), Color(1.0, 0.44, 0.22))

	func interact(player_node: OverworldPlayer = null) -> void:
		if not is_instance_valid(owner_lab):
			return
		if not visible:
			return
		if not bool(GameState.get_flag("starter_chosen", false)):
			if bool(GameState.get_flag(StoryFlags.ACT1_PROF_ROUTE1_HELP_REQUESTED, false)):
				owner_lab.show_lab_banner("RIVAL RORY", "The Professor's cornered on Route 1?! Grab a Pokeball off the table and hurry north to help him—I'll wait right here!", Color(1.0, 0.56, 0.24), 4.2, "vex")
			else:
				owner_lab.show_lab_banner("RIVAL RORY", "Still no sign of Prof. von Valencius in here! His aides say he bolted north onto ROUTE 1—go track him down already!", Color(1.0, 0.56, 0.24), 4.2, "vex")
		elif not bool(GameState.get_flag(StoryFlags.ACT1_PROF_BIRCH_RESCUE_DONE, false)):
			owner_lab.show_lab_banner("RIVAL RORY", "Don't stand around chatting—go rescue Prof. von Valencius on ROUTE 1! Once you're back, we're settling who's stronger!", Color(1.0, 0.56, 0.24), 4.2, "vex")
		elif not GameState.is_trainer_defeated(RIVAL_LAB_TRAINER_ID):
			owner_lab._run_post_rescue_lab_ceremony()
		else:
			owner_lab.show_lab_banner("RIVAL RORY", "Tch—a fluke tremor. I'm heading for Route 1 and Ochre Town; try not to go extinct trying to catch up!", Color(0.24, 0.90, 1.0), 4.2, "vex")


class _BattleManualTerminal extends StaticBody2D:
	signal manual_opened

	var accent: Color = Color(0.98, 0.72, 0.24)
	var pixel_font: Font = null
	var _popup: BattleManualPopup = null
	var _player: OverworldPlayer = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(36.0, 22.0)
		col.shape = shape
		add_child(col)

	func _draw() -> void:
		draw_rect(Rect2(-13.0, -14.0, 26.0, 20.0), Color(0.26, 0.30, 0.38))
		draw_rect(Rect2(-10.0, -11.0, 20.0, 10.0), Color(0.08, 0.16, 0.22).lerp(accent, 0.42))
		draw_line(Vector2(-7.0, -8.0), Vector2(7.0, -8.0), Color.WHITE, 1.0)
		draw_line(Vector2(-7.0, -5.0), Vector2(4.0, -5.0), Color(0.24, 0.94, 1.0), 1.0)
		draw_rect(Rect2(-10.0, 1.0, 20.0, 2.5), accent)

	func interact(player_node: OverworldPlayer = null) -> void:
		if is_instance_valid(_popup):
			return
		_player = player_node
		if is_instance_valid(_player):
			_player.set_movement_locked(true)
		BattleSFX.play_cue("confirm", self)
		_popup = BattleManualPopup.new(0, pixel_font)
		_popup.closed.connect(_on_closed)
		add_child(_popup)
		manual_opened.emit()

	func _on_closed() -> void:
		_popup = null
		if is_instance_valid(_player):
			_player.set_movement_locked(false)
			_player = null


class _ResearchBoardTerminal extends StaticBody2D:
	signal research_board_opened

	var accent: Color = Color(0.20, 0.94, 0.90)
	var pixel_font: Font = null
	var _popup: ResearchBoardPopup = null
	var _player: OverworldPlayer = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(36.0, 22.0)
		col.shape = shape
		add_child(col)

	func _draw() -> void:
		draw_rect(Rect2(-14.0, -15.0, 28.0, 21.0), Color(0.22, 0.27, 0.36))
		draw_rect(Rect2(-11.0, -12.0, 22.0, 11.0), Color(0.06, 0.16, 0.20).lerp(accent, 0.38))
		draw_rect(Rect2(-9.0, -9.0, 6.0, 5.0), Color(1.0, 0.84, 0.26))
		draw_line(Vector2(-1.0, -8.0), Vector2(8.0, -8.0), Color.WHITE, 1.0)
		draw_line(Vector2(-1.0, -5.0), Vector2(6.0, -5.0), Color(0.32, 0.96, 1.0), 1.0)
		draw_rect(Rect2(-11.0, 1.0, 22.0, 2.5), accent)

	func interact(player_node: OverworldPlayer = null) -> void:
		if is_instance_valid(_popup):
			return
		_player = player_node
		if is_instance_valid(_player):
			_player.set_movement_locked(true)
		if AudioManager != null:
			AudioManager.play_sfx("pc_boot", 0.02, -3.0)
		_popup = ResearchBoardPopup.new()
		_popup.pixel_font = pixel_font
		_popup.closed.connect(_on_closed)
		add_child(_popup)
		research_board_opened.emit()

	func _on_closed() -> void:
		_popup = null
		if is_instance_valid(_player):
			_player.set_movement_locked(false)
			_player = null


class _PrehistoricAquariumInteractable extends Area2D:
	var owner_lab: ValenciusLabInterior = null
	var _blurbs: Array[String] = [
		"A lively Finnyx glides in smooth figure-eights beside an armored Devonian coelacanth and glowing sea-ferns.",
		"SPECIMEN LOG: Spiral-shelled ammonites tap gently against the glass—reacting to seismic shifts hours before surface tremors hit!",
		"PALEODEX NOTE: Finnyx's bioluminescent fins regulate body heat in both boiling caldera tidepools and deep coastal trenches.",
	]
	var _idx: int = 0

	func _ready() -> void:
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(40.0, 18.0)
		col.shape = shape
		add_child(col)

	func interact(_player_node: OverworldPlayer = null) -> void:
		if not is_instance_valid(owner_lab):
			return
		BattleSFX.play_cue("confirm", self)
		var msg := _blurbs[_idx % _blurbs.size()]
		_idx += 1
		owner_lab.show_lab_banner("PREHISTORIC AQUARIUM", msg, Color(0.18, 0.72, 0.80), 3.4)


class _LabWallPosterInteractable extends Area2D:
	var owner_lab: ValenciusLabInterior = null

	func _ready() -> void:
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(34.0, 18.0)
		col.shape = shape
		add_child(col)

	func interact(_player_node: OverworldPlayer = null) -> void:
		if not is_instance_valid(owner_lab):
			return
		BattleSFX.play_cue("confirm", self)
		owner_lab.show_lab_banner(
			"FOSSIL ANATOMY SCHEMATIC",
			"A vintage parchment print charting spiral ammonite chambers, apex skull structure, and pure Amber Grid nodes.",
			Color(0.88, 0.68, 0.28),
			3.2
		)


class _LabAssistantActor extends StaticBody2D:
	var owner_lab: ValenciusLabInterior = null
	var speaker_name: String = "LAB ASSISTANT"
	var character_role: String = "lab_assistant_m"
	var base_pos: Vector2 = Vector2.ZERO
	var base_facing: Vector2 = Vector2.DOWN
	var current_facing: Vector2 = Vector2.DOWN
	var is_on_2f: bool = false
	var patrol_half_x: float = 0.0
	var is_walking: bool = false
	var gives_starter_potion: bool = false
	var dialogue_lines: Array[String] = []

	var _line_idx: int = 0
	var _patrol_t: float = 0.0
	var _pause_t: float = 0.0
	var _patrol_dir: float = 1.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		current_facing = base_facing
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(18.0, 14.0)
		col.shape = shape
		add_child(col)

	func _process(delta: float) -> void:
		if patrol_half_x > 2.0:
			if _pause_t > 0.0:
				_pause_t -= delta
				is_walking = false
				current_facing = Vector2.DOWN if int(_patrol_t) % 2 == 0 else Vector2.UP
				return
			is_walking = true
			var spd := 22.0
			position.x += _patrol_dir * spd * delta
			current_facing = Vector2.RIGHT if _patrol_dir > 0.0 else Vector2.LEFT
			if position.x >= base_pos.x + patrol_half_x:
				position.x = base_pos.x + patrol_half_x
				_patrol_dir = -1.0
				_pause_t = 1.6
				_patrol_t += 1.0
			elif position.x <= base_pos.x - patrol_half_x:
				position.x = base_pos.x - patrol_half_x
				_patrol_dir = 1.0
				_pause_t = 1.6
				_patrol_t += 1.0
		else:
			is_walking = false
			_patrol_t += delta
			# Subtle lively head-glance while working at desk/aquarium
			if int(floor(_patrol_t / 3.8)) % 4 == 3:
				current_facing = Vector2.LEFT if base_pos.x > 0.0 else Vector2.RIGHT
			else:
				current_facing = base_facing

	func interact(player_node: OverworldPlayer = null) -> void:
		if not is_instance_valid(owner_lab):
			return
		if is_instance_valid(player_node):
			var d := (player_node.position - position)
			if d.length_squared() > 1.0:
				current_facing = d.normalized()
		if gives_starter_potion and GameState != null and not bool(GameState.get_flag("lab_assistant_potion_given", false)):
			GameState.set_flag("lab_assistant_potion_given", true, false)
			GameState.bag["potion"] = int(GameState.bag.get("potion", 0)) + 1
			BattleSFX.play_cue("confirm", self)
			owner_lab.show_lab_banner(
				speaker_name,
				"Here—take a complimentary Potion for Route 1! Check this terminal anytime to browse your Paleodex & AmberBox.",
				Color(0.24, 0.78, 0.56),
				3.2
			)
			return
		BattleSFX.play_cue("confirm", self)
		var msg := dialogue_lines[_line_idx % dialogue_lines.size()] if not dialogue_lines.is_empty() else "Welcome to Professor von Valencius's Lab!"
		_line_idx += 1
		owner_lab.show_lab_banner(speaker_name, msg, Color(0.88, 0.68, 0.28), 3.2)

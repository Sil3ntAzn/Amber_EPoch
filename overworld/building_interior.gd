class_name BuildingInterior
extends Node2D

## Standardized Gen 5 (Black 2 & White 2) Paleo-Tech interior base scene script.
## Handles obsidian void framing, automatic Camera2D room clamping, illuminated
## ExitPad restoration of GameState.last_building_exit, follower spawn/hide policy,
## and 5 complete procedural Paleo-Tech interior presets wired to live RPG systems.

signal interior_ready(preset_name: String)
signal exit_triggered(target_exit_data: Dictionary)
signal starter_pedestal_chosen(species_id: String)

const PRESET_DEFAULTS: Dictionary = {
	"paleo_lab": {
		"room_size": Vector2(304.0, 208.0),
		"accent_color": Color(0.16, 0.92, 0.98),
		"secondary_accent": Color(0.98, 0.72, 0.24),
		"allow_follower": true,
		"floor_base": Color(0.14, 0.17, 0.22),
		"floor_alt": Color(0.17, 0.21, 0.27),
		"wall_base": Color(0.20, 0.24, 0.31),
		"title": "PROF. VON VALENCIA'S PALEO-LAB",
	},
	"med_bay": {
		"room_size": Vector2(272.0, 192.0),
		"accent_color": Color(0.98, 0.64, 0.20),
		"secondary_accent": Color(0.24, 0.94, 0.88),
		"allow_follower": true,
		"floor_base": Color(0.16, 0.17, 0.21),
		"floor_alt": Color(0.20, 0.21, 0.26),
		"wall_base": Color(0.24, 0.24, 0.29),
		"title": "AMBER-CORE MED-BAY",
	},
	"med_bay_2f": {
		"room_size": Vector2(336.0, 216.0),
		"accent_color": Color(0.98, 0.68, 0.22),
		"secondary_accent": Color(0.28, 0.84, 0.94),
		"allow_follower": true,
		"floor_base": Color(0.20, 0.17, 0.15),
		"floor_alt": Color(0.24, 0.20, 0.17),
		"wall_base": Color(0.28, 0.24, 0.20),
		"title": "AMBER-CORE MED-BAY • 2F",
	},
	"tech_mart": {
		"room_size": Vector2(256.0, 184.0),
		"accent_color": Color(0.22, 0.72, 1.0),
		"secondary_accent": Color(1.0, 0.82, 0.26),
		"allow_follower": true,
		"floor_base": Color(0.13, 0.16, 0.23),
		"floor_alt": Color(0.16, 0.20, 0.28),
		"wall_base": Color(0.18, 0.22, 0.31),
		"title": "OCHREBASIN TECH-MART",
	},
	"trial_arena": {
		"room_size": Vector2(352.0, 256.0),
		"accent_color": Color(1.0, 0.36, 0.28),
		"secondary_accent": Color(1.0, 0.78, 0.22),
		"allow_follower": true,
		"floor_base": Color(0.14, 0.13, 0.17),
		"floor_alt": Color(0.18, 0.16, 0.21),
		"wall_base": Color(0.22, 0.18, 0.22),
		"title": "APEX TRIAL ARENA",
	},
	"battle_dojo": {
		"room_size": Vector2(336.0, 216.0),
		"accent_color": Color(0.96, 0.56, 0.24),
		"secondary_accent": Color(0.96, 0.80, 0.32),
		"allow_follower": true,
		"floor_base": Color(0.20, 0.16, 0.12),
		"floor_alt": Color(0.24, 0.19, 0.14),
		"wall_base": Color(0.28, 0.22, 0.18),
		"title": "PALEO BATTLE DOJO",
	},
	"residence_workshop": {
		"room_size": Vector2(224.0, 168.0),
		"accent_color": Color(0.42, 0.94, 0.64),
		"secondary_accent": Color(0.95, 0.74, 0.32),
		"allow_follower": false,
		"floor_base": Color(0.16, 0.18, 0.18),
		"floor_alt": Color(0.19, 0.22, 0.21),
		"wall_base": Color(0.23, 0.24, 0.24),
		"title": "PALEO SPECIALIST WORKSHOP",
	},
	"custom": {
		"room_size": Vector2(288.0, 192.0),
		"accent_color": Color(0.18, 0.90, 0.96),
		"secondary_accent": Color(0.98, 0.68, 0.22),
		"allow_follower": true,
		"floor_base": Color(0.14, 0.16, 0.21),
		"floor_alt": Color(0.17, 0.20, 0.26),
		"wall_base": Color(0.20, 0.23, 0.30),
		"title": "PALEO-TECH INTERIOR",
	},
}

@export_group("Interior Layout & Preset")
@export_enum("paleo_lab", "med_bay", "med_bay_2f", "tech_mart", "trial_arena", "battle_dojo", "residence_workshop", "custom") var interior_preset: String = "paleo_lab"
@export_enum("auto", "trainer_home", "fossil_researcher", "fisherman_cottage") var residence_theme: String = "auto"
@export var room_size: Vector2 = Vector2.ZERO # Zero uses preset default
@export var wall_thickness: float = 36.0
@export var exit_pad_width: float = 36.0
@export var allow_follower: bool = true
@export var override_follower_policy: bool = false
@export var camera_padding_px: float = 24.0

@export_group("Visual Theme")
@export var void_color: Color = Color(0.03, 0.04, 0.07, 1.0)
@export var accent_color: Color = Color(0.0, 0.0, 0.0, 0.0) # Alpha 0 uses preset default
@export var secondary_accent: Color = Color(0.0, 0.0, 0.0, 0.0)
@export var room_floor_texture: Texture2D
@export var room_wall_texture: Texture2D
@export var pixel_font: Font

@export_group("Transitions & Preset Hooks")
@export_file("*.tscn") var fallback_exit_scene: String = "res://scenes/overworld/basalt_haven.tscn"
@export var fade_duration: float = 0.22
@export var trial_gate_required_flag: String = "prof_valencia_intro_done"
@export var trial_gate_required_trials: int = 0
@export var trial_id: String = "fernhollow_trial"
@export var workshop_pickup_id: String = "workshop_supply_pod_01"
@export var workshop_pickup_item_id: String = "hp_up"
@export var workshop_pickup_quantity: int = 1

var player: OverworldPlayer = null
var follower: OverworldFollowerDinosaur = null
var active_camera: Camera2D = null
var entities_layer: Node2D = null
var exit_pad: Area2D = null
var entry_spawn: Marker2D = null

var _void_backdrop: ColorRect = null
var _room_visual: _InteriorRoomVisual = null
var _exit_pad_visual: _ExitPadVisual = null
var _boundary_walls: StaticBody2D = null
var _floor_base: Color = Color(0.14, 0.17, 0.22)
var _floor_alt: Color = Color(0.17, 0.21, 0.27)
var _wall_base: Color = Color(0.20, 0.24, 0.31)
var _title_text: String = "PALEO-TECH INTERIOR"

var _is_exiting: bool = false
var _exit_grace_timer: float = 0.35
var _anim_time: float = 0.0
var _trial_hd2d_stage: HD2DInteriorStage = null
var hd2d_room_kind_override: String = ""


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("building_interiors"):
		add_to_group("building_interiors")
	if GameState != null and GameState.is_riding_bicycle:
		GameState.set_riding_bicycle(false)

	_resolve_preset_defaults()
	_build_base_layers()
	_build_perimeter_walls()
	_build_exit_pad_and_spawn()
	_populate_preset_contents()
	if GagEncounterManager != null:
		GagEncounterManager.spawn_interior_gags(self)
	_setup_player_and_follower()
	_setup_clamped_camera()
	var hd2d_kind := hd2d_room_kind_override.strip_edges().to_lower()
	if hd2d_kind.is_empty() and interior_preset in ["paleo_lab", "trial_arena", "med_bay", "med_bay_2f", "tech_mart", "battle_dojo", "residence_workshop"]:
		hd2d_kind = interior_preset
	if not hd2d_kind.is_empty():
		_setup_hd2d_interior_diorama(hd2d_kind)
	_mount_interior_zone_ribbon()
	if AudioManager != null:
		AudioManager.enter_scene_audio(self, "", interior_preset)
	if WeatherManager != null:
		WeatherManager.on_interior_entered()

	interior_ready.emit(interior_preset)


var _active_story_dlg: HD2DDialogueBox = null
var _residence_partner: AmbientTownCreature = null


func _connect_story_npc_dialogues(root_node: Node) -> void:
	if root_node == null:
		return
	for ch in root_node.get_children():
		if ch is StoryNPC:
			var sn := ch as StoryNPC
			if not sn.dialogue_emitted.is_connected(_on_interior_story_npc_dialogue):
				sn.dialogue_emitted.connect(_on_interior_story_npc_dialogue)
		_connect_story_npc_dialogues(ch)


func _on_interior_story_npc_dialogue(speaker_name: String, lines: Array[String]) -> void:
	if lines.is_empty() or DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	var packed := PackedStringArray()
	for ln in lines:
		packed.append(str(ln))
	if not is_instance_valid(_active_story_dlg):
		_active_story_dlg = HD2DDialogueBox.new()
		_active_story_dlg.name = "InteriorStoryNPCDialogue"
		_active_story_dlg.pixel_font = pixel_font
		add_child(_active_story_dlg)
	_active_story_dlg.open_dialogue(speaker_name, packed, Callable(), null, speaker_name.to_lower(), player)


func _mount_interior_zone_ribbon() -> void:
	if get_node_or_null("InteriorRibbonHUD") != null:
		return
	var hud := CanvasLayer.new()
	hud.name = "InteriorRibbonHUD"
	hud.layer = 36
	add_child(hud)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hud.add_child(root)

	var sub_txt := "INTERIOR"
	var ribbon_key := hd2d_room_kind_override.strip_edges().to_lower()
	if ribbon_key.is_empty():
		ribbon_key = interior_preset.strip_edges().to_lower()
	match ribbon_key:
		"paleo_lab": sub_txt = "PALEO-RESEARCH LAB"
		"med_bay": sub_txt = "RECOVERY & TECH-MART"
		"med_bay_2f": sub_txt = "2F GUILD & SPARRING LOUNGE"
		"tech_mart": sub_txt = "TRADING POST & SUPPLIES"
		"trial_arena": sub_txt = "WARDEN TARO - ROCK / GROUND"
		"battle_dojo": sub_txt = "MARTIAL TRAINING HALL"
		"residence_workshop": sub_txt = "RESIDENCE"
		"fossil_nursery": sub_txt = "DAY-CARE & BIO-INCUBATOR"
		"amber_arcade": sub_txt = "PALEO-TECH GAME LOUNGE"
		"amber_preserve_lobby": sub_txt = "SAFARI EXPEDITION GATEHOUSE"
		"epoch_citadel_hub": sub_txt = "CIRCUIT COUNCIL SANCTUM"
		"epoch_council_chamber": sub_txt = "EPOCH COUNCIL CHAMBER"
		"apex_observatory": sub_txt = "CHAMPION SUMMIT OVERLOOK"
		"hidden_grotto": sub_txt = "AMBER HOLLOW SANCTUARY"
		_: sub_txt = "PALEO-TECH SANCTUARY"
	var title_txt := _title_text
	if title_txt.contains("VON VALENCIUS") or get_script() != null and str(get_script().resource_path).contains("valencius_lab"):
		title_txt = "VON VALENCIUS LAB"
		sub_txt = "PALEO-RESEARCH LAB"

	if ribbon_key == "residence_workshop":
		var rprof := _resolve_residence_profile()
		if not str(rprof.get("title", "")).is_empty():
			title_txt = str(rprof["title"])
		if not str(rprof.get("subtitle", "")).is_empty():
			sub_txt = str(rprof["subtitle"])

	var ribbon := ZoneBannerRibbon.new()
	ribbon.name = "ZoneLocationRibbon"
	root.add_child(ribbon)
	var gym_el := "rock" if interior_preset.strip_edges().to_lower() == "trial_arena" else ""
	ribbon.setup_banner(title_txt, sub_txt, ZoneBannerRibbon.DEFAULT_ACCENT, true, gym_el)

	var hint_bar := ZoneBannerRibbon.create_control_hint_bar(
		"[WASD] Move  •  [E] Interact  •  [ESC] Menu",
		player,
		ZoneBannerRibbon.DEFAULT_ACCENT
	)
	root.add_child(hint_bar)


func _setup_hd2d_interior_diorama(room_kind_arg: String = "") -> void:
	var target_kind := room_kind_arg.strip_edges().to_lower()
	if target_kind.is_empty():
		target_kind = interior_preset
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
	var prof_node: Node2D = entities_layer.get_node_or_null("PresetProps/ProfVonValencia") as Node2D if is_instance_valid(entities_layer) else null
	var warden_node: Node2D = entities_layer.get_node_or_null("PresetProps/ApexTrialWarden") as Node2D if is_instance_valid(entities_layer) else null
	if warden_node == null and is_instance_valid(entities_layer):
		warden_node = entities_layer.get_node_or_null("ApexTrial1Props/WardenTaroBoss") as Node2D
	var clerk_node: Node2D = entities_layer.get_node_or_null("PresetProps/MedBayTechMartClerk") as Node2D if is_instance_valid(entities_layer) else null
	if clerk_node == null and is_instance_valid(entities_layer):
		clerk_node = entities_layer.get_node_or_null("PresetProps/TechMartClerk") as Node2D
	var spec_node: Node2D = entities_layer.get_node_or_null("PresetProps/WorkshopSpecialist") as Node2D if is_instance_valid(entities_layer) else null
	var extra_npcs: Array[Node] = []
	for cand_name in ["PresetProps/MedBayWaitingNPC", "PresetProps/MartBrowserNPC"]:
		var npc_c := entities_layer.get_node_or_null(cand_name) if is_instance_valid(entities_layer) else null
		if is_instance_valid(npc_c):
			extra_npcs.append(npc_c)
	var trial1_props := entities_layer.get_node_or_null("ApexTrial1Props") if is_instance_valid(entities_layer) else null
	if is_instance_valid(trial1_props):
		var role_cycle: PackedStringArray = PackedStringArray(["ranger", "ace_trainer", "lab_assistant_m"])
		var t_idx := 0
		for tch in trial1_props.get_children():
			if tch is OverworldTrainer:
				if not tch.has_meta("character_role"):
					tch.set_meta("character_role", role_cycle[t_idx % role_cycle.size()])
				if not tch.has_meta("base_facing"):
					tch.set_meta("base_facing", (tch as OverworldTrainer).facing_dir)
				extra_npcs.append(tch)
				t_idx += 1
			elif tch.name == "GymTrialGuideNPC":
				if not tch.has_meta("character_role"):
					tch.set_meta("character_role", "trial_guide")
				if not tch.has_meta("base_facing"):
					tch.set_meta("base_facing", Vector2.RIGHT)
				extra_npcs.append(tch)
	var poster_info := get_active_wall_poster_info()
	_trial_hd2d_stage = HD2DInteriorStage.new()
	_trial_hd2d_stage.name = "HD2DInteriorStage_" + target_kind
	add_child(_trial_hd2d_stage)
	var resolved_theme := _resolve_residence_theme()
	var gym_setup := {
		"follower": follower,
		"prof": prof_node,
		"warden": warden_node,
		"clerk": clerk_node,
		"specialist": spec_node,
		"house_partner": _residence_partner,
		"assistants": extra_npcs,
		"poster_path": str(poster_info.get("path", "")),
		"residence_theme": resolved_theme,
	}
	var extra_sub := _get_extra_diorama_refs()
	for ek in extra_sub.keys():
		if ek == "assistants" and extra_sub[ek] is Array:
			var merged: Array[Node] = extra_npcs.duplicate()
			for a in (extra_sub[ek] as Array):
				if a is Node and is_instance_valid(a):
					merged.append(a as Node)
			gym_setup["assistants"] = merged
		else:
			gym_setup[ek] = extra_sub[ek]
	_trial_hd2d_stage.setup_room(target_kind, player, null, gym_setup)
	if interior_preset == "med_bay" and is_instance_valid(entities_layer):
		var healer := entities_layer.get_node_or_null("PresetProps/MedBayHealer") as HealingSpot
		if is_instance_valid(healer) and not healer.party_healed_at_spot.is_connected(_on_medbay_party_healed):
			healer.party_healed_at_spot.connect(_on_medbay_party_healed)


func _get_extra_diorama_refs() -> Dictionary:
	return {}


func _on_medbay_party_healed(_spot_name: String) -> void:
	if is_instance_valid(_trial_hd2d_stage):
		var tray := _trial_hd2d_stage.medbay_healing_tray
		if not is_instance_valid(tray) or not tray.is_healing_active():
			_trial_hd2d_stage.play_medbay_heal_lights()


const RESIDENCE_PROFILES: Dictionary = {
	"basalt_cottage_nw": {
		"theme": "botanist_cottage",
		"title": "MIRA'S BOTANICAL COTTAGE",
		"subtitle": "HERBALIST GREENHOUSE",
		"resident_id": "basalt_mira",
		"resident_name": "Botanist Mira",
		"character_role": "villager_botanist",
		"resident_pos": Vector2(-8.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Welcome in! Mind the ferns—I dry Triassic cycad leaves and Oran-Sap berries right above the hearth.",
				"If a wild partner wears your squad down on Route 1, tucked-away Berries trigger automatically mid-fight!",
			],
			2: [
				"My cuttings from Fernwood Canopy are finally sprouting! Jurassic amber pollen makes every berry twice as vibrant.",
				"Feel free to rest on the cot or check the Move Reminder console whenever your squad needs a tune-up.",
			],
			3: [
				"Even with storm clouds over the caldera, these little sprouts refuse to wilt—just like your team, Scout!",
			],
		},
		"pet_species": "cycylo",
		"pet_name": "Mira's Cycylo",
		"pet_pos": Vector2(28.0, -18.0),
		"pet_lines": [
			"Mira's Cycylo sniffs a sprig of dried amber-mint and chirps happily!",
			"Tiny sun-warmed leaves rustle on Cycylo's crest as it basks near the sunlit window.",
		],
		"pickup_id": "basalt_mira_berries",
		"pickup_item": "oran_sap_berry",
		"pickup_qty": 3,
		"bookshelf_title": "MIRA'S HERBAL JOURNAL",
		"bookshelf_lines": [
			"Botany Entry #14: Rich Amber Mulch accelerates Berry Tree regrowth and attracts rare canopy creatures!",
			"Field Tip: Holding an Oran-Sap or Amber-Sitrus Berry restores HP automatically in real-time combat.",
		],
		"hearth_title": "HERB-DRYING HEARTH",
		"hearth_lines": [
			"Sweet bundles of Triassic mint and simmered berry-tea fill Mira's cottage with a fresh pine aroma.",
		],
	},
	"basalt_cottage_ne": {
		"theme": "fossil_researcher",
		"title": "ELDER MARLO'S RELIC STUDY",
		"subtitle": "VILLAGE ARCHIVE & FOSSILS",
		"resident_id": "basalt_elder_marlo",
		"resident_name": "Elder Marlo",
		"character_role": "campfire_lorekeeper",
		"resident_pos": Vector2(12.0, -30.0),
		"resident_facing": Vector2.LEFT,
		"dialogue_by_act": {
			1: [
				"Ah, young Scout! Back when Basalt Haven was only three timber huts, we dug our very first amber nodules out of that eastern ridge.",
				"Professor Von Valencius is brilliant, mind you—and my Move Reminder terminal here can always jog a partner's memory!",
			],
			2: [
				"Three ancient fossils anchor these isles—Ignition, Conduit, and Extinction. Treat them with respect, not greed.",
				"Stop by my shelves anytime if you want to read the old Kindle Isles chronicles.",
			],
			3: [
				"You've grown from a rookie on the village square into the finest Scout these isles have seen in fifty years!",
			],
		},
		"pet_species": "trilobug",
		"pet_name": "Marlo's Trilobug",
		"pet_pos": Vector2(-24.0, -10.0),
		"pet_lines": [
			"Elder Marlo's ancient Trilobug clicks its polished amber shell contentedly.",
			"Trilobug curls beside a stack of fossil sketches—it's lived in this study for twenty summers!",
		],
		"pickup_id": "basalt_marlo_fossil_care",
		"pickup_item": "super_potion",
		"pickup_qty": 2,
		"bookshelf_title": "BASALT HAVEN CHRONICLES",
		"bookshelf_lines": [
			"Archive Volume I: 'Before modern Poké Balls, island scouts bonded with dinosaurs through resonant amber chimes.'",
			"Archive Volume III: 'Unearthed Fossils can be revived at Von Valencius's Lab using the Revival Matrix.'",
		],
		"hearth_title": "WARM AMBER BRAZIER",
		"hearth_lines": [
			"Polished volcanic river-stones radiate steady, dry warmth to keep Elder Marlo's parchment scrolls crisp.",
		],
	},
	"basalt_cottage_cove": {
		"theme": "fisherman_cottage",
		"title": "COVE-VIEW ANGLER'S COTTAGE",
		"subtitle": "COASTAL TIDE HOUSE",
		"resident_id": "basalt_captain_corvus",
		"resident_name": "Captain Corvus",
		"character_role": "reef_diver",
		"resident_pos": Vector2(18.0, -24.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Ha! Smell that sea salt? I pulled that Devonian coelacanth plaque right off Basalt Cove's outer reef!",
				"Water- and Bug-types hate Net Balls—grab the spare pair from my gear pod over there before you head down to the water.",
			],
			2: [
				"Ever seen an Ottebble raft drifting down Lilypools? Gentle little fellows—they'll trade shiny pebbles if they trust you!",
				"Check the cove shoreline when Tropical Rain rolls in; rare deep-water species surface during storms.",
			],
			3: [
				"Once the sky-rifts calm down, I'm sailing my skiff straight out to the Fusion Archipelago. Save me a story!",
			],
		},
		"pet_species": "ottebble",
		"pet_name": "Corvus's Ottebble",
		"pet_pos": Vector2(-18.0, -14.0),
		"pet_lines": [
			"Corvus's Ottebble hugs a warm amber pebble tight and rolls playfully onto its back!",
			"Ottebble squeaks happily and offers to show you its favorite smooth cove stone.",
		],
		"pickup_id": "basalt_cove_dive_pack",
		"pickup_item": "net_ball",
		"pickup_qty": 2,
		"bookshelf_title": "TIDE & CURRENT ALMANAC",
		"bookshelf_lines": [
			"Harbor Chart: 'Dive Balls & Net Balls jump to 3.5x catch rate on coastal Water-types and during Tropical Rain!'",
			"Angler's Secret: 'Surfing and fishing along Basalt Cove yields rare aquatic species missed on dry land.'",
		],
		"hearth_title": "FISHERMAN'S CHOWDER POT",
		"hearth_lines": [
			"A hearty kelp-and-clam sea chowder bubbles over driftwood embers—rich with coastal spices!",
		],
	},
	"basalt_cottage_east": {
		"theme": "cartographer_studio",
		"title": "LYRA'S CHARTROOM",
		"subtitle": "EXPEDITION CARTOGRAPHY",
		"resident_id": "basalt_cartographer_lyra",
		"resident_name": "Cartographer Lyra",
		"character_role": "aurora",
		"resident_pos": Vector2(-4.0, -32.0),
		"resident_facing": Vector2.RIGHT,
		"dialogue_by_act": {
			1: [
				"Every trail, hidden grotto, and volcanic ridge on the Kindle Isles is pinned right on that chart board!",
				"Press [M] outside to pull up your World Map anytime—it even highlights roaming anomalies once you spot them.",
			],
			2: [
				"I've mapped five whole island sectors now, and the Amber Conduit signals keep pulsing near ancient shrines.",
				"Quick Balls are a scout's best friend for fast encounters—take the extras from my supply pod!",
			],
			3: [
				"My astrolabe is picking up high-altitude rifts above the Epoch Citadel. Your map will guide you to every last one!",
			],
		},
		"pet_species": "archaoplume",
		"pet_name": "Lyra's Archaoplume",
		"pet_pos": Vector2(30.0, -12.0),
		"pet_lines": [
			"Lyra's Archaoplume ruffles its emerald gliding feathers and peers closely at the wall map!",
			"Archaoplume gives a crisp scout trill—it surveys Route 1's treetops every morning for Lyra.",
		],
		"pickup_id": "basalt_lyra_scout_kit",
		"pickup_item": "quick_ball",
		"pickup_qty": 2,
		"bookshelf_title": "KINDLE ISLES ATLAS",
		"bookshelf_lines": [
			"Surveyor's Note: 'Press [M] in the overworld to inspect all 5 island sectors, Roaming Trackers, and Legendary shrines.'",
			"Route Memo: 'Quick Balls grant a massive 5x catch rate in the opening seconds of a wild encounter!'",
		],
		"hearth_title": "SPICED MAPMAKER'S KETTLE",
		"hearth_lines": [
			"Strong roasted-root tea steeps beside Lyra's inkwells to fuel late-night star-charting.",
		],
	},
	"basalt_cottage_green": {
		"theme": "hearth_bakery",
		"title": "BRAMBLE'S HEARTH BAKERY",
		"subtitle": "VILLAGE GREEN OVEN",
		"resident_id": "basalt_baker_bramble",
		"resident_name": "Baker Bramble",
		"character_role": "apricorn_artisan",
		"resident_pos": Vector2(6.0, -26.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Aha! Follow your nose, did you? Fresh amber-berry loaves just came out of the basalt brick oven!",
				"Word to the wise: if that giant fluffy Chonk 2.0 is snoozing across the northern bridge, only the Amber Flute melody will rouse it!",
			],
			2: [
				"Nothing lifts a tired team's spirits like warm bread and a campfire stew out on the trail.",
				"Help yourself to the travel rations in my supply crate—you've got a big journey ahead!",
			],
			3: [
				"When you take the Champion crown, I'm baking a three-tier amber cake for the whole village green!",
			],
		},
		"pet_species": "sapshell",
		"pet_name": "Bramble's Sapshell",
		"pet_pos": Vector2(-26.0, -18.0),
		"pet_lines": [
			"Bramble's Sapshell naps happily near the warm brick oven, smelling faintly of cinnamon honey!",
			"Sapshell blinks sleepily and nudges a crumb of sweet-berry crust toward your boots.",
		],
		"pickup_id": "basalt_bramble_lunch",
		"pickup_item": "potion",
		"pickup_qty": 3,
		"bookshelf_title": "BRAMBLE'S RECIPE LEDGER",
		"bookshelf_lines": [
			"Recipe #7: 'Sweet Amber-Berry Buns — Chonk 2.0's absolute favorite treat after a Sweet Strawberry!'",
			"Baker's Hint: 'Cooking hearty stews at Kindle Campfire boosts party Friendship and heals everyone up!'",
		],
		"hearth_title": "BRAMBLE'S BRICK OVEN",
		"hearth_lines": [
			"Golden loaves of amber-honey bread crackle inside the stone oven—the whole cottage smells heavenly!",
		],
	},
	"basalt_rival_house": {
		"theme": "trainer_home",
		"title": "VEX'S HOUSE",
		"subtitle": "RIVAL RESIDENCE",
		"resident_id": "basalt_vex_sister_kaia",
		"resident_name": "Kaia (Vex's Sister)",
		"character_role": "villager_lass",
		"resident_pos": Vector2(10.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Oh, hey! Looking for my brother Vex? He bolted straight for Professor Von Valencius's Lab bragging he'd claim the strongest partner first.",
				"Don't let his smug attitude fool you—he stayed up all night polishing those trophy cups. Go humble him for me, okay?",
			],
			2: [
				"Vex actually wrote home from Route 1! Half the letter was excuses about why your battle was 'just a warm-up.' Classic Vex!",
				"If he left spare Poké Balls in his supply pod over there, go right ahead and take them!",
			],
			3: [
				"He won't admit it out loud, but Vex trains twice as hard because of you. Give him a match to remember at the Citadel!",
			],
		},
		"pet_species": "microrapt",
		"pet_name": "Kaia's Microrapt",
		"pet_pos": Vector2(-20.0, -16.0),
		"pet_lines": [
			"Kaia's little Microrapt puffs its crest proudly—imitating Vex's dramatic battle pose!",
			"Microrapt hops excitedly on the crimson rug, eager to spar someday.",
		],
		"pickup_id": "basalt_vex_house_stash",
		"pickup_item": "poke_ball",
		"pickup_qty": 2,
		"bookshelf_title": "VEX'S PB RANKED NOTEBOOK",
		"bookshelf_lines": [
			"Vex's Scrawl: 'Rule #1: Time Guard [G] on impact for a 0s-cooldown Perfect Parry. Rule #2: Never lose to the neighbor!'",
			"Highlighted Margin: 'Use [SPACE] Dodge i-frames to slip right through slow heavy beams, then counter!'",
		],
		"hearth_title": "FAMILY HEARTH",
		"hearth_lines": [
			"A cozy pot of spicy pepper-berry soup simmers neatly—Vex's favorite post-sparring meal.",
		],
	},
}


func _resolve_active_building_id() -> String:
	if GameState != null:
		var bid := str(GameState.last_building_exit.get("building_id", "")).strip_edges().to_lower()
		if not bid.is_empty():
			return bid
	return ""


func _resolve_residence_profile() -> Dictionary:
	var bid := _resolve_active_building_id()
	if RESIDENCE_PROFILES.has(bid):
		return (RESIDENCE_PROFILES[bid] as Dictionary).duplicate(true)
	return {}


func _resolve_residence_theme() -> String:
	var explicit := residence_theme.strip_edges().to_lower()
	if explicit in ["trainer_home", "fossil_researcher", "fisherman_cottage", "botanist_cottage", "cartographer_studio", "hearth_bakery"]:
		return explicit
	var prof := _resolve_residence_profile()
	if not prof.is_empty():
		return str(prof.get("theme", "trainer_home"))
	var ctx := (str(scene_file_path) + " " + str(name) + " " + _resolve_active_building_id()).to_lower()
	if ctx.contains("fish") or ctx.contains("angler") or ctx.contains("pier") or ctx.contains("harbor") or ctx.contains("cove"):
		return "fisherman_cottage"
	if ctx.contains("fossil") or ctx.contains("research") or ctx.contains("nursery") or ctx.contains("paleo"):
		return "fossil_researcher"
	if ctx.contains("botan") or ctx.contains("mira") or ctx.contains("herb"):
		return "botanist_cottage"
	if ctx.contains("chart") or ctx.contains("cartograph") or ctx.contains("lyra"):
		return "cartographer_studio"
	if ctx.contains("bak") or ctx.contains("bramble") or ctx.contains("hearth"):
		return "hearth_bakery"
	return "trainer_home"


func _resolve_preset_defaults() -> void:
	var key := interior_preset.strip_edges().to_lower()
	var cfg: Dictionary = PRESET_DEFAULTS.get(key, PRESET_DEFAULTS["custom"]) as Dictionary
	if room_size.x <= 16.0 or room_size.y <= 16.0:
		room_size = cfg["room_size"] as Vector2
	if accent_color.a <= 0.01:
		accent_color = cfg["accent_color"] as Color
	if secondary_accent.a <= 0.01:
		secondary_accent = cfg["secondary_accent"] as Color
	if not override_follower_policy:
		allow_follower = bool(cfg["allow_follower"])
	_floor_base = cfg["floor_base"] as Color
	_floor_alt = cfg["floor_alt"] as Color
	_wall_base = cfg["wall_base"] as Color
	if _title_text.strip_edges().is_empty() or _title_text == "PALEO-TECH INTERIOR":
		_title_text = str(cfg["title"])


func get_room_rect() -> Rect2:
	return Rect2(-room_size * 0.5, room_size)


func _build_base_layers() -> void:
	# 1. Dark slate/obsidian Gen 5 indoor void border
	_void_backdrop = get_node_or_null("VoidBackdrop") as ColorRect
	if _void_backdrop == null:
		_void_backdrop = ColorRect.new()
		_void_backdrop.name = "VoidBackdrop"
		add_child(_void_backdrop)
	_void_backdrop.color = void_color
	_void_backdrop.z_index = -20
	_void_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_void_backdrop.position = Vector2(-1200.0, -900.0)
	_void_backdrop.size = Vector2(2400.0, 1800.0)

	# 2. Procedural paleo-tech room floor & wall architecture
	var existing_vis := get_node_or_null("RoomArchitecture")
	if existing_vis is _InteriorRoomVisual:
		_room_visual = existing_vis as _InteriorRoomVisual
	else:
		if existing_vis != null:
			existing_vis.queue_free()
		_room_visual = _InteriorRoomVisual.new()
		_room_visual.name = "RoomArchitecture"
		add_child(_room_visual)
	_room_visual.owner_interior = self
	_room_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_room_visual.z_index = -5
	_room_visual.sync_optional_textures()

	# 3. Y-Sorted entity layer for player, follower, NPCs, props, and interactables
	entities_layer = get_node_or_null("Entities") as Node2D
	if entities_layer == null:
		entities_layer = Node2D.new()
		entities_layer.name = "Entities"
		add_child(entities_layer)
	entities_layer.y_sort_enabled = true
	entities_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _build_perimeter_walls() -> void:
	_boundary_walls = get_node_or_null("RoomBounds") as StaticBody2D
	if _boundary_walls == null:
		_boundary_walls = StaticBody2D.new()
		_boundary_walls.name = "RoomBounds"
		add_child(_boundary_walls)

	for child in _boundary_walls.get_children():
		child.queue_free()

	var rect := get_room_rect()
	var t := 16.0
	var pad_half := exit_pad_width * 0.5

	# North wall (solid across back wall fascia)
	_add_wall_segment(_boundary_walls, Rect2(rect.position.x - t, rect.position.y - t, rect.size.x + t * 2.0, wall_thickness + t))
	# West & East walls
	_add_wall_segment(_boundary_walls, Rect2(rect.position.x - t, rect.position.y, t, rect.size.y + t))
	_add_wall_segment(_boundary_walls, Rect2(rect.end.x, rect.position.y, t, rect.size.y + t))
	# South wall flanking illuminated exit alcove
	var side_w := maxf(8.0, (rect.size.x - exit_pad_width) * 0.5)
	_add_wall_segment(_boundary_walls, Rect2(rect.position.x, rect.end.y, side_w, t))
	_add_wall_segment(_boundary_walls, Rect2(pad_half, rect.end.y, side_w, t))
	# Bottom stopper behind exit pad
	_add_wall_segment(_boundary_walls, Rect2(-pad_half - 4.0, rect.end.y + 14.0, exit_pad_width + 8.0, t))


func _add_wall_segment(parent_body: StaticBody2D, bounds: Rect2) -> void:
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = bounds.size
	col.shape = shape
	col.position = bounds.position + bounds.size * 0.5
	parent_body.add_child(col)


func _build_exit_pad_and_spawn() -> void:
	var rect := get_room_rect()

	exit_pad = get_node_or_null("ExitPad") as Area2D
	if exit_pad == null:
		exit_pad = Area2D.new()
		exit_pad.name = "ExitPad"
		add_child(exit_pad)
	exit_pad.monitoring = true
	exit_pad.monitorable = true
	exit_pad.position = Vector2(0.0, rect.end.y + 1.0)

	var col := exit_pad.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col == null:
		col = CollisionShape2D.new()
		col.name = "CollisionShape2D"
		exit_pad.add_child(col)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(exit_pad_width, 28.0)
	col.shape = shape

	if not exit_pad.body_entered.is_connected(_on_exit_pad_body_entered):
		exit_pad.body_entered.connect(_on_exit_pad_body_entered)

	_exit_pad_visual = exit_pad.get_node_or_null("ExitPadVisual") as _ExitPadVisual
	if _exit_pad_visual == null:
		_exit_pad_visual = _ExitPadVisual.new()
		_exit_pad_visual.name = "ExitPadVisual"
		exit_pad.add_child(_exit_pad_visual)
	_exit_pad_visual.owner_interior = self
	_exit_pad_visual.z_index = -3

	entry_spawn = get_node_or_null("EntrySpawn") as Marker2D
	if entry_spawn == null:
		entry_spawn = Marker2D.new()
		entry_spawn.name = "EntrySpawn"
		add_child(entry_spawn)
	entry_spawn.position = Vector2(0.0, rect.end.y - 24.0)


func _setup_player_and_follower() -> void:
	# Find existing player in scene tree or spawn a fresh OverworldPlayer inside Entities
	if is_inside_tree() and get_tree() != null:
		var existing := get_tree().get_first_node_in_group("player")
		if existing is OverworldPlayer:
			player = existing as OverworldPlayer

	if player == null:
		player = entities_layer.get_node_or_null("OverworldPlayer") as OverworldPlayer
	if player == null:
		player = OverworldPlayer.new()
		player.name = "OverworldPlayer"
		var p_col := CollisionShape2D.new()
		var p_shape := RectangleShape2D.new()
		p_shape.size = Vector2(12.0, 10.0)
		p_col.shape = p_shape
		player.add_child(p_col)
		var p_vis := _SimpleRangerSprite.new()
		p_vis.name = "RangerVisual"
		player.add_child(p_vis)
		entities_layer.add_child(player)

	# Only snap to EntrySpawn if not returning from an in-room battle (e.g. Trial Arena)
	if interior_preset == "med_bay" and GameState != null and GameState.pending_warp_spawn_id == "MedBay1FLiftReturn":
		player.global_position = Vector2(-108.0, -40.0)
		player.set_facing(Vector2.DOWN)
		GameState.pending_warp_spawn_id = ""
	elif player.global_position.is_zero_approx() or not get_room_rect().grow(8.0).has_point(player.global_position):
		player.global_position = entry_spawn.global_position
		player.set_facing(Vector2.UP)
	player.set_movement_locked(false)

	# Follower policy: spawn one tile behind player in large facilities, hide in cramped interiors
	if is_inside_tree() and get_tree() != null:
		var existing_f := get_tree().get_first_node_in_group("overworld_followers")
		if existing_f is OverworldFollowerDinosaur:
			follower = existing_f as OverworldFollowerDinosaur

	if allow_follower:
		if follower == null:
			follower = OverworldFollowerDinosaur.new()
			follower.name = "OverworldFollowerDinosaur"
			entities_layer.add_child(follower)
		follower.player_path = follower.get_path_to(player)
		follower.sync_with_lead_party_member()
		follower.global_position = player.global_position + Vector2(0.0, 14.0)
	else:
		if is_instance_valid(follower):
			follower.visible = false
			follower.set_physics_process(false)


func _setup_clamped_camera() -> void:
	if is_instance_valid(player):
		active_camera = player.get_node_or_null("InteriorCamera") as Camera2D
	if active_camera == null:
		active_camera = get_node_or_null("InteriorCamera") as Camera2D
	if active_camera == null:
		active_camera = Camera2D.new()
		active_camera.name = "InteriorCamera"
		if is_instance_valid(player):
			player.add_child(active_camera)
		else:
			add_child(active_camera)

	active_camera.enabled = true
	active_camera.make_current()
	active_camera.position_smoothing_enabled = true
	active_camera.position_smoothing_speed = 9.0

	var bounds := get_room_rect().grow(camera_padding_px)
	active_camera.limit_left = int(floor(bounds.position.x))
	active_camera.limit_top = int(floor(bounds.position.y))
	active_camera.limit_right = int(ceil(bounds.end.x))
	active_camera.limit_bottom = int(ceil(bounds.end.y))


func _process(delta: float) -> void:
	_anim_time += delta
	if _exit_grace_timer > 0.0:
		_exit_grace_timer = maxf(0.0, _exit_grace_timer - delta)
	elif not _is_exiting and is_instance_valid(exit_pad) and is_instance_valid(player):
		if (not player.movement_locked) and (not player.is_sitting) and (not player.is_sleeping):
			if exit_pad.overlaps_body(player) and (player.velocity.y > 4.0 or player.facing_dir.y > 0.5):
				trigger_exit(player, true)
	if is_instance_valid(_room_visual):
		_room_visual.queue_redraw()
	if is_instance_valid(_exit_pad_visual):
		_exit_pad_visual.queue_redraw()


func _on_exit_pad_body_entered(body: Node) -> void:
	if _is_exiting or _exit_grace_timer > 0.0:
		return
	if body is Node2D and body.is_in_group("player"):
		trigger_exit(body as Node2D, true)


func trigger_exit(triggering_player: Node2D = null, perform_scene_change: bool = true) -> void:
	if _is_exiting:
		return
	_is_exiting = true

	var actor := triggering_player if is_instance_valid(triggering_player) else player
	if is_instance_valid(actor) and actor.has_method("set_movement_locked"):
		actor.call("set_movement_locked", true)

	BattleSFX.play_cue("door_exit", self)
	var exit_snapshot: Dictionary = GameState.last_building_exit.duplicate(true)
	exit_triggered.emit(exit_snapshot)

	if perform_scene_change:
		await GameState.exit_current_building(fallback_exit_scene, fade_duration)
	else:
		GameState.queue_building_exit_restore()

	_is_exiting = false


# ==============================================================================
# Five Core Paleo-Tech Interior Presets (All Props & Interactables Live-Wired)
# ==============================================================================

const CONTEXTUAL_POSTERS: Dictionary = {
	"bedroom": {
		"path": "res://assets/interiors/posters/poster_bedroom_league.png",
		"title": "EPOCH CITADEL SKYLINE",
		"flavor": "A PB Ranked League skyline poster of the golden Epoch Citadel towering above the volcanic peaks.",
	},
	"lab": {
		"path": "res://assets/interiors/posters/poster_lab_fossils.png",
		"title": "MESOZOIC FOSSIL SCHEMATIC",
		"flavor": "A museum parchment diagram comparing ammonite spirals, apex skulls, and resonant Amber Grid crystals.",
	},
	"med_bay": {
		"path": "res://assets/interiors/posters/poster_medbay_care.png",
		"title": "AMBER-CORE RECOVERY CHART",
		"flavor": "A crisp Med-Bay recovery infographic showing elemental affinities and Poké Ball care tips.",
	},
	"triassic": {
		"path": "res://assets/interiors/posters/poster_triassic_volcano.png",
		"title": "CALDERA FLATS RELIEF PRINT",
		"flavor": "A framed Triassic geological print of Caldera Flats' magma canyons and the silhouette of Ignisaur Prime.",
	},
	"jurassic": {
		"path": "res://assets/interiors/posters/poster_jurassic_canopy.png",
		"title": "FERNWOOD CANOPY PRINT",
		"flavor": "A sunlit Jurassic botanical print depicting towering cycad palms and a sandstone-and-glass skybridge.",
	},
	"cretaceous": {
		"path": "res://assets/interiors/posters/poster_cretaceous_citadel.png",
		"title": "TRI-ERA CREST TAPESTRY",
		"flavor": "An embroidered historical tapestry of the Three Legendary Fossils crowning the ancient K-Pg Crater.",
	},
}


static func resolve_contextual_wall_poster(preset: String, zone_id: String = "", era_theme: String = "") -> Dictionary:
	## Automatically chooses unique framed wall artwork based on interior_preset and current Zone / Era!
	var p := preset.strip_edges().to_lower()
	var z := zone_id.strip_edges().to_lower()
	if z.is_empty() and GameState != null:
		z = str(GameState.current_zone_id).strip_edges().to_lower()
	var era := era_theme.strip_edges().to_lower()
	if era.is_empty() and GameState != null:
		for wm in GameState.WORLD_MAP_NODES:
			if str(wm.get("zone_id", "")).to_lower() == z:
				era = str(wm.get("era", "")).strip_edges().to_lower()
				break

	if p == "med_bay":
		return (CONTEXTUAL_POSTERS["med_bay"] as Dictionary).duplicate()
	if p == "paleo_lab":
		return (CONTEXTUAL_POSTERS["lab"] as Dictionary).duplicate()
	if z.contains("citadel") or z.contains("stormcrest") or z.contains("kpg") or z.contains("observatory") or era == "cretaceous" or era == "endgame":
		return (CONTEXTUAL_POSTERS["cretaceous"] as Dictionary).duplicate()
	if z.contains("canopy") or z.contains("amberlink") or z.contains("fernwood") or z.contains("storm_glass") or era == "jurassic":
		return (CONTEXTUAL_POSTERS["jurassic"] as Dictionary).duplicate()
	return (CONTEXTUAL_POSTERS["triassic"] as Dictionary).duplicate()


func get_active_wall_poster_info() -> Dictionary:
	return resolve_contextual_wall_poster(interior_preset)


func _populate_preset_contents() -> void:
	if entities_layer.get_node_or_null("PresetProps") != null:
		return
	var props_root := Node2D.new()
	props_root.name = "PresetProps"
	props_root.y_sort_enabled = true
	entities_layer.add_child(props_root)

	match interior_preset.strip_edges().to_lower():
		"paleo_lab":
			_build_paleo_lab_preset(props_root)
		"med_bay":
			_build_med_bay_preset(props_root)
		"tech_mart":
			_build_tech_mart_preset(props_root)
		"trial_arena":
			_build_trial_arena_preset(props_root)
		"residence_workshop":
			_build_residence_workshop_preset(props_root)

	# Mount unique scene-specific framed wall artwork (inspectable with [E]!) on the north wall
	_mount_contextual_wall_poster(props_root)
	_connect_story_npc_dialogues(props_root)


func _mount_contextual_wall_poster(parent: Node2D) -> void:
	if interior_preset == "trial_arena":
		return
	var info := get_active_wall_poster_info()
	var rect := get_room_rect()
	var frame := _WallPosterFrame.new()
	frame.name = "ContextualWallPoster"
	frame.poster_path = str(info.get("path", ""))
	frame.poster_title = str(info.get("title", "FRAMED ARTWORK"))
	frame.poster_flavor = str(info.get("flavor", "A finely framed Mesozoic artwork."))
	frame.pixel_font = pixel_font
	# Place cleanly on the upper-left north wall panel clear of central counters & terminals
	var px: float = -rect.size.x * 0.28 if interior_preset != "tech_mart" else rect.size.x * 0.26
	frame.position = Vector2(px, rect.position.y + wall_thickness * 0.56)
	parent.add_child(frame)


func _build_paleo_lab_preset(parent: Node2D) -> void:
	# 1. Three Glass Bio-Containment Starter Pedestals (kindlony, finnyx, cycylo)
	var starters: Array[Dictionary] = [
		{ "id": "kindlony", "pos": Vector2(-56.0, -22.0), "color": Color(1.0, 0.45, 0.22) },
		{ "id": "finnyx",   "pos": Vector2(0.0,   -28.0), "color": Color(0.24, 0.78, 1.0) },
		{ "id": "cycylo",   "pos": Vector2(56.0,  -22.0), "color": Color(0.36, 0.92, 0.48) },
	]
	for entry in starters:
		var pod := _StarterContainmentPod.new()
		pod.name = "StarterPod_%s" % str(entry["id"]).capitalize()
		pod.species_id = str(entry["id"])
		pod.pod_accent = entry["color"] as Color
		pod.position = entry["pos"] as Vector2
		pod.starter_selected.connect(func(sp_id: String) -> void: starter_pedestal_chosen.emit(sp_id))
		parent.add_child(pod)

	# 2. Professor Von Valencia (Core Cast StoryNPC)
	var prof := StoryNPC.new()
	prof.name = "ProfVonValencia"
	prof.cast_role = "prof_valencia"
	prof.display_name = "Professor Von Valencia"
	prof.position = Vector2(0.0, -54.0)
	_attach_box_collider(prof, Vector2(18.0, 14.0))
	_attach_npc_visual(prof, Color(0.92, 0.94, 0.98), accent_color, "PROF")
	parent.add_child(prof)

	# 3. Holographic Paleodex & Fossil-Scanner Consoles
	var left_console := _PaleodexConsole.new()
	left_console.name = "PaleodexConsole"
	left_console.console_title = "PALEODEX HOLO-ARCHIVE"
	left_console.accent = accent_color
	left_console.pixel_font = pixel_font
	left_console.position = Vector2(-110.0, -44.0)
	parent.add_child(left_console)

	var right_console := _PaleodexConsole.new()
	right_console.name = "FossilScannerConsole"
	right_console.console_title = "FOSSIL SCANNER TERMINAL"
	right_console.accent = secondary_accent
	right_console.pixel_font = pixel_font
	right_console.position = Vector2(110.0, -44.0)
	parent.add_child(right_console)


func _build_med_bay_preset(parent: Node2D) -> void:
	# 1. North-Center Curved Healing Counter, 6-Slot Healing Tray & Med-Bay Nurse (HealingSpot)
	var machine_vis := _CryoHealingMachineVisual.new()
	machine_vis.name = "CryoHealingMachine"
	machine_vis.accent = accent_color
	machine_vis.secondary = secondary_accent
	machine_vis.position = Vector2(-42.0, -56.0)
	parent.add_child(machine_vis)

	var healer := HealingSpot.new()
	healer.name = "MedBayHealer"
	healer.spot_name = "Basalt Haven Med-Bay"
	healer.spot_kind = "spring"
	healer.use_medbay_nurse_dialogue = true
	healer.respawn_offset = Vector2(0.0, 26.0)
	healer.callout_font = pixel_font
	healer.position = Vector2(0.0, -32.0)
	_attach_box_collider(healer, Vector2(74.0, 22.0))
	_attach_counter_visual(healer, 62.0, 18.0, accent_color, secondary_accent, "MED-BAY HEAL")
	parent.add_child(healer)

	# 1b. Solid 1:1 Colliders for Curved Horseshoe Counter Wings, HealingTray, Tech-Mart Shelves, Coffee Table & Potted Ferns!
	var med_props := StaticBody2D.new()
	med_props.name = "MedBayFurnitureColliders"
	med_props.collision_layer = 2
	med_props.collision_mask = 0
	parent.add_child(med_props)
	for mbox in [
		Rect2(-52.0, -64.0, 18.0, 38.0),  # Curved counter left wing
		Rect2(34.0, -64.0, 18.0, 38.0),   # Curved counter right wing
		Rect2(-46.0, -86.0, 92.0, 26.0),  # Back nurse enclosure behind counter
		Rect2(-70.0, -82.0, 40.0, 26.0),  # HealingTray 6-slot machine console
		Rect2(-148.0, -18.0, 50.0, 62.0), # West Tech-Mart stocked shelves & clerk booth behind counter
		Rect2(60.0, 39.0, 32.0, 17.0),    # Waiting Nook wooden coffee table & teapot
		Rect2(-86.0, -89.0, 16.0, 16.0),  # NW potted fern
		Rect2(121.0, -90.0, 16.0, 16.0),  # NE potted fern
		Rect2(-137.0, 66.0, 16.0, 16.0),  # SW potted fern
		Rect2(121.0, 66.0, 16.0, 16.0),   # SE potted fern
	]:
		_add_wall_segment(med_props, mbox)

	# 2. Left Wing — Classic Gen 5 BW2 Integrated Tech-Mart Counter (Orbs, Medicine, Relics)
	var mart_clerk := _TechMartClerk.new()
	mart_clerk.name = "MedBayTechMartClerk"
	mart_clerk.shop_title = "MED-BAY TECH-MART"
	mart_clerk.use_warm_greeting = true
	mart_clerk.accent = Color(0.22, 0.72, 1.0)
	mart_clerk.secondary = Color(1.0, 0.82, 0.26)
	mart_clerk.pixel_font = pixel_font
	mart_clerk.position = Vector2(-88.0, 12.0)
	parent.add_child(mart_clerk)

	# 3. Right Wing — Glowing AmberBox PC Terminal + Cozy Waiting Nook (Cushioned Bench, Coffee Table & Friendly NPC)
	var terminal := AmberBoxTerminal.new()
	terminal.name = "AmberBoxTerminal"
	terminal.terminal_name = "AMBERBOX STORAGE TERMINAL"
	terminal.pixel_font = pixel_font
	terminal.position = Vector2(88.0, -42.0)
	_attach_box_collider(terminal, Vector2(30.0, 22.0))
	_attach_terminal_visual(terminal, secondary_accent, accent_color, "BOX")
	parent.add_child(terminal)

	var lounge_bench := BenchInteractable.new()
	lounge_bench.name = "MedBayLoungeBench"
	lounge_bench.bench_id = "med_bay_lounge_bench"
	lounge_bench.position = Vector2(76.0, 22.0)
	lounge_bench.bench_size = Vector2(38.0, 16.0)
	lounge_bench.seat_facing = Vector2.DOWN
	lounge_bench.stand_up_offset = Vector2(-28.0, 4.0)
	lounge_bench.follower_seat_offset = Vector2(-28.0, 12.0)
	lounge_bench.draw_2d_bench = true
	parent.add_child(lounge_bench)

	var waiting_npc := _MedBayWaitingNPC.new()
	waiting_npc.name = "MedBayWaitingNPC"
	waiting_npc.pixel_font = pixel_font
	waiting_npc.position = Vector2(114.0, 38.0)
	waiting_npc.set_meta("character_role", "villager_lass")
	waiting_npc.set_meta("base_facing", Vector2.LEFT)
	parent.add_child(waiting_npc)

	var care_shelf := FlavorPropInteractable.new()
	care_shelf.name = "MedBayCareBookshelf"
	care_shelf.prop_kind = "bookshelf"
	care_shelf.speaker_title = "MED-BAY FIELD MANUALS"
	care_shelf.position = Vector2(134.0, -8.0)
	care_shelf.collider_size = Vector2(18.0, 26.0)
	care_shelf.pixel_font = pixel_font
	care_shelf.draw_2d_prop = true
	parent.add_child(care_shelf)

	# 3b. Infinite Fusion-Style Med-Bay Town Quest Board (East wall beside AmberBox PC!)
	var quest_board := _MedBayTownQuestBoard.new()
	quest_board.name = "MedBayTownQuestBoard"
	quest_board.position = Vector2(130.0, -44.0)
	parent.add_child(quest_board)

	# 4. Back-Left Corner — Warm-Lit 2F Lounge Staircase / Lift
	var lift_2f := _MedBay2FLiftWarp.new()
	lift_2f.name = "MedBay2FStairWarp"
	lift_2f.position = Vector2(-114.0, -68.0)
	parent.add_child(lift_2f)


func _build_tech_mart_preset(parent: Node2D) -> void:
	# 1. Tech-Mart / Trading Post Clerk Counter wired directly to ShopPopup
	var clerk := _TechMartClerk.new()
	clerk.name = "TechMartClerk"
	clerk.shop_title = "OCHREBASIN TRADING POST"
	clerk.use_warm_greeting = true
	clerk.accent = accent_color
	clerk.secondary = secondary_accent
	clerk.pixel_font = pixel_font
	clerk.position = Vector2(-56.0, -30.0)
	parent.add_child(clerk)

	# 2. Three Distinct Interactive Stocked Sections:
	#    (a) Capture Orb Display (color-coded orb tiers behind glass)
	#    (b) Medicine & Berry Counter (potions, revives, fresh fruit crates)
	#    (c) Field Gear Corner (Amber Lures, Repels, camping packs)
	var orb_shelf := FlavorPropInteractable.new()
	orb_shelf.name = "MartOrbDisplayShelf"
	orb_shelf.prop_kind = "mart_orbs"
	orb_shelf.position = Vector2(56.0, -40.0)
	orb_shelf.collider_size = Vector2(64.0, 18.0)
	orb_shelf.pixel_font = pixel_font
	parent.add_child(orb_shelf)

	var med_shelf := FlavorPropInteractable.new()
	med_shelf.name = "MartMedicineBerryShelf"
	med_shelf.prop_kind = "mart_medicine"
	med_shelf.position = Vector2(56.0, 12.0)
	med_shelf.collider_size = Vector2(64.0, 18.0)
	med_shelf.pixel_font = pixel_font
	parent.add_child(med_shelf)

	var gear_shelf := FlavorPropInteractable.new()
	gear_shelf.name = "MartFieldGearCorner"
	gear_shelf.prop_kind = "mart_gear"
	gear_shelf.position = Vector2(-84.0, 26.0)
	gear_shelf.collider_size = Vector2(44.0, 20.0)
	gear_shelf.pixel_font = pixel_font
	parent.add_child(gear_shelf)

	# 3. Traveling Shopper NPC browsing the aisles
	var browser := _MedBayWaitingNPC.new()
	browser.name = "MartBrowserNPC"
	browser.pixel_font = pixel_font
	browser.position = Vector2(6.0, 14.0)
	browser.set_meta("character_role", "ruin_maniac")
	browser.set_meta("base_facing", Vector2.RIGHT)
	parent.add_child(browser)


func _build_trial_arena_preset(parent: Node2D) -> void:
	# 1. ProgressionGate Energy Barrier gating access to the Warden pedestal
	var barrier := ProgressionGate.new()
	barrier.name = "TrialEnergyBarrier"
	var active_tid: String = GameState.active_trial_id.strip_edges().to_lower()
	var effective_tid: String = active_tid if not active_tid.is_empty() else trial_id
	var trial_meta: Dictionary = GameState.get_trial_data(effective_tid)
	var trial_idx: int = 0
	for i in range(GameState.APEX_TRIALS.size()):
		if str(GameState.APEX_TRIALS[i].get("trial_id", "")) == str(trial_meta.get("trial_id", effective_tid)):
			trial_idx = i
			break

	barrier.gate_id = "%s_barrier" % effective_tid
	barrier.required_flag = trial_gate_required_flag
	barrier.required_trials_count = maxi(trial_gate_required_trials, trial_idx)
	barrier.blocked_message = "Complete Professor Von Valencius's briefing or earn %d Apex Emblem(s) to challenge this Trial!" % barrier.required_trials_count
	barrier.callout_font = pixel_font
	barrier.position = Vector2(0.0, 34.0)
	_attach_box_collider(barrier, Vector2(room_size.x - 40.0, 12.0))
	var barrier_vis := _EnergyBarrierVisual.new()
	barrier_vis.width = room_size.x - 40.0
	barrier_vis.accent = trial_meta.get("emblem_color", accent_color) as Color
	barrier.add_child(barrier_vis)
	parent.add_child(barrier)

	# 2. Warden / Boss Trigger at the northern Apex Arena Pedestal
	var warden := ApexWardenNPC.new()
	warden.name = "ApexTrialWarden"
	warden.trial_id = str(trial_meta.get("trial_id", effective_tid))
	if trial_idx > 0:
		warden.required_previous_trial_id = str(GameState.APEX_TRIALS[trial_idx - 1].get("trial_id", ""))
	warden.pixel_font = pixel_font
	warden.position = Vector2(0.0, -68.0)
	parent.add_child(warden)


func _build_residence_workshop_preset(parent: Node2D) -> void:
	var prof := _resolve_residence_profile()
	_residence_partner = null

	# 1. Move Reminder Specialist Terminal (opens MoveReminderPopup)
	var reminder := _MoveReminderStation.new()
	reminder.name = "MoveReminderStation"
	reminder.accent = accent_color
	reminder.secondary = secondary_accent
	reminder.pixel_font = pixel_font
	reminder.position = Vector2(-56.0, -34.0)
	parent.add_child(reminder)

	# 2. Unique Resident NPC (DynamicLoreNPC with unique sprite, portrait, and Act-reactive personality!)
	var resident := DynamicLoreNPC.new()
	resident.name = "WorkshopSpecialist"
	resident.npc_id = str(prof.get("resident_id", "workshop_archivist"))
	resident.dialogue_id = resident.npc_id
	resident.npc_name = str(prof.get("resident_name", "Paleo-Tech Archivist"))
	var res_role := str(prof.get("character_role", "relic_appraiser"))
	resident.character_role_hint = res_role
	resident.prop_style = "npc"
	resident.enable_ambient_bark = false
	resident.pixel_font = pixel_font
	var res_pos: Vector2 = prof.get("resident_pos", Vector2(8.0, -32.0)) as Vector2
	var res_face: Vector2 = prof.get("resident_facing", Vector2.DOWN) as Vector2
	resident.position = res_pos
	resident.set_meta("character_role", res_role)
	resident.set_meta("base_facing", res_face)
	var dlg_map: Dictionary = prof.get("dialogue_by_act", {
		1: [
			"Every Amber-Core building fuses Mesozoic basalt foundations with titanium solar conduits.",
			"Use the Move Reminder console on the left to restore forgotten techniques anytime!",
		],
		2: [
			"How are the trails treating your squad? The Move Reminder terminal on the left is always powered up for you.",
		],
		3: [
			"Your squad looks battle-hardened! Restore any forgotten signature moves on the console before challenging the Citadel.",
		],
	}) as Dictionary
	resident.dialogue_by_act = dlg_map.duplicate(true)
	parent.add_child(resident)

	# 2b. Optional Unique Indoor Companion / House Pet (rendered in 3D HD-2D!)
	var pet_sp := str(prof.get("pet_species", "")).strip_edges().to_lower()
	if not pet_sp.is_empty():
		var pet := AmbientTownCreature.new()
		pet.name = "ResidenceHousePartner"
		pet.species_id = pet_sp
		pet.display_name = str(prof.get("pet_name", pet_sp.capitalize()))
		pet.behavior = "nap"
		pet.sprite_height_m = 0.78
		pet.position = prof.get("pet_pos", Vector2(26.0, -16.0)) as Vector2
		var plines := PackedStringArray()
		for pl in (prof.get("pet_lines", []) as Array):
			plines.append(str(pl))
		if not plines.is_empty():
			pet.flavor_lines = plines
		parent.add_child(pet)
		_residence_partner = pet

	# 3. Unique One-Time OverworldPickup Supply Pod per House (auto-frees in _ready if already collected)
	var pod := OverworldPickup.new()
	pod.name = "WorkshopSupplyPod"
	pod.pickup_id = str(prof.get("pickup_id", workshop_pickup_id))
	pod.item_id = str(prof.get("pickup_item", workshop_pickup_item_id))
	pod.quantity = maxi(1, int(prof.get("pickup_qty", workshop_pickup_quantity)))
	pod.callout_font = pixel_font
	pod.position = Vector2(68.0, -24.0)
	_attach_box_collider(pod, Vector2(16.0, 14.0))
	_attach_supply_pod_visual(pod, secondary_accent, accent_color)
	parent.add_child(pod)

	# 4. Cozy Rest-Cabin Bed (full party heal + Berry regrowth step!), Indoor Bench & Unique Bookshelf
	var rest_bed := BedInteractable.new()
	rest_bed.name = "ResidenceRestBed"
	rest_bed.bed_id = "residence_rest_bed_" + str(prof.get("resident_id", "default"))
	rest_bed.bed_title = "REST CABIN BED"
	rest_bed.position = Vector2(-76.0, 24.0)
	rest_bed.bed_size = Vector2(36.0, 24.0)
	rest_bed.sleep_pos_offset = Vector2(0.0, -2.0)
	rest_bed.wake_pos_offset = Vector2(30.0, 0.0)
	rest_bed.draw_2d_bed = true
	rest_bed.pixel_font = pixel_font
	parent.add_child(rest_bed)

	var indoor_bench := BenchInteractable.new()
	indoor_bench.name = "ResidenceIndoorBench"
	indoor_bench.bench_id = "residence_bench"
	indoor_bench.position = Vector2(68.0, 26.0)
	indoor_bench.bench_size = Vector2(24.0, 10.0)
	indoor_bench.seat_facing = Vector2.UP
	indoor_bench.stand_up_offset = Vector2(0.0, -16.0)
	indoor_bench.follower_seat_offset = Vector2(-22.0, -4.0)
	indoor_bench.draw_2d_bench = true
	parent.add_child(indoor_bench)

	var shelf := FlavorPropInteractable.new()
	shelf.name = "ResidenceBookshelf"
	var custom_shelf_lines: Array = prof.get("bookshelf_lines", []) as Array
	shelf.prop_kind = "custom" if not custom_shelf_lines.is_empty() else "bookshelf"
	shelf.speaker_title = str(prof.get("bookshelf_title", "EXPEDITION BOOKSHELF"))
	if not custom_shelf_lines.is_empty():
		var sl := PackedStringArray()
		for s in custom_shelf_lines:
			sl.append(str(s))
		shelf.custom_lines = sl
	shelf.position = Vector2(-84.0, -48.0)
	shelf.collider_size = Vector2(26.0, 14.0)
	shelf.pixel_font = pixel_font
	shelf.draw_2d_prop = true
	parent.add_child(shelf)

	var hearth_pot := FlavorPropInteractable.new()
	hearth_pot.name = "ResidenceHearthPot"
	var custom_hearth_lines: Array = prof.get("hearth_lines", []) as Array
	hearth_pot.prop_kind = "custom" if not custom_hearth_lines.is_empty() else "stove_pot"
	hearth_pot.speaker_title = str(prof.get("hearth_title", "STONE HEARTH"))
	if not custom_hearth_lines.is_empty():
		var hl := PackedStringArray()
		for h in custom_hearth_lines:
			hl.append(str(h))
		hearth_pot.custom_lines = hl
	hearth_pot.position = Vector2(66.0, -68.0)
	hearth_pot.collider_size = Vector2(54.0, 22.0)
	hearth_pot.pixel_font = pixel_font
	hearth_pot.draw_2d_prop = false
	parent.add_child(hearth_pot)

	# Solid 1:1 colliders for corner potted ferns in Residence / Vex's House!
	var res_props := StaticBody2D.new()
	res_props.name = "ResidenceFurnitureColliders"
	res_props.collision_layer = 2
	res_props.collision_mask = 0
	parent.add_child(res_props)
	for rbox in [
		Rect2(-112.0, -78.0, 16.0, 16.0), # NW potted fern
		Rect2(96.0, 57.0, 16.0, 16.0),    # SE potted fern
	]:
		_add_wall_segment(res_props, rbox)


static func _attach_box_collider(target: Node, size: Vector2) -> void:
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	col.shape = shape
	target.add_child(col)


static func _attach_npc_visual(target: Node, coat_color: Color, trim_color: Color, badge: String) -> void:
	var vis := _NpcSpriteVisual.new()
	vis.coat_color = coat_color
	vis.trim_color = trim_color
	vis.badge_text = badge
	target.add_child(vis)


static func _attach_counter_visual(target: Node, w: float, h: float, accent: Color, secondary: Color, label_text: String) -> void:
	var vis := _HoloCounterVisual.new()
	vis.box_size = Vector2(w, h)
	vis.accent = accent
	vis.secondary = secondary
	vis.caption = label_text
	target.add_child(vis)


static func _attach_terminal_visual(target: Node, accent: Color, secondary: Color, tag: String) -> void:
	var vis := _HoloTerminalVisual.new()
	vis.accent = accent
	vis.secondary = secondary
	vis.tag_text = tag
	target.add_child(vis)


static func _attach_supply_pod_visual(target: Node, accent: Color, secondary: Color) -> void:
	var vis := _SupplyPodVisual.new()
	vis.accent = accent
	vis.secondary = secondary
	target.add_child(vis)


# ==============================================================================
# Procedural Paleo-Tech Interior Visuals & Interactive Station Classes
# ==============================================================================

class _InteriorRoomVisual extends Node2D:
	var owner_interior: BuildingInterior = null
	var _floor_sprite: Sprite2D = null
	var _wall_sprite: Sprite2D = null

	func sync_optional_textures() -> void:
		if owner_interior == null:
			return
		var rect := owner_interior.get_room_rect()
		if owner_interior.room_floor_texture != null:
			if not is_instance_valid(_floor_sprite):
				_floor_sprite = Sprite2D.new()
				_floor_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				add_child(_floor_sprite)
			_floor_sprite.texture = owner_interior.room_floor_texture
			_floor_sprite.position = Vector2.ZERO
			_floor_sprite.visible = true
		elif is_instance_valid(_floor_sprite):
			_floor_sprite.visible = false

		if owner_interior.room_wall_texture != null:
			if not is_instance_valid(_wall_sprite):
				_wall_sprite = Sprite2D.new()
				_wall_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				add_child(_wall_sprite)
			_wall_sprite.texture = owner_interior.room_wall_texture
			_wall_sprite.position = Vector2(0.0, rect.position.y + owner_interior.wall_thickness * 0.5)
			_wall_sprite.visible = true
		elif is_instance_valid(_wall_sprite):
			_wall_sprite.visible = false

	func _draw() -> void:
		if owner_interior == null:
			return
		var rect := owner_interior.get_room_rect()
		var wt := owner_interior.wall_thickness
		var accent := owner_interior.accent_color
		var amber := owner_interior.secondary_accent
		var pulse := 0.68 + 0.32 * sin(owner_interior._anim_time * 3.0)

		# Exterior structural bevel frame against obsidian void
		draw_rect(rect.grow(4.0), Color(0.28, 0.32, 0.40))
		draw_rect(rect.grow(2.0), Color(0.10, 0.12, 0.17))

		# Metallic / basalt tiled floor
		if not (is_instance_valid(_floor_sprite) and _floor_sprite.visible):
			var floor_rect := Rect2(rect.position.x, rect.position.y + wt, rect.size.x, rect.size.y - wt)
			draw_rect(floor_rect, owner_interior._floor_base)
			var tile := 16.0
			var cols := int(ceil(floor_rect.size.x / tile))
			var rows := int(ceil(floor_rect.size.y / tile))
			for r in range(rows):
				for c in range(cols):
					if (r + c) % 2 == 0:
						var tx := floor_rect.position.x + float(c) * tile
						var ty := floor_rect.position.y + float(r) * tile
						draw_rect(Rect2(tx, ty, minf(tile, floor_rect.end.x - tx), minf(tile, floor_rect.end.y - ty)), owner_interior._floor_alt)

			# Glowing inlaid energy conduits guiding toward north focus & exit pad
			draw_line(Vector2(0.0, rect.end.y - 6.0), Vector2(0.0, rect.position.y + wt + 10.0), Color(accent.r, accent.g, accent.b, 0.35 * pulse), 2.0)
			if owner_interior.interior_preset == "trial_arena":
				# Monumental holographic battle stadium ring & combat grid
				var center := Vector2(0.0, -8.0)
				draw_arc(center, 58.0, 0.0, TAU, 40, Color(accent.r, accent.g, accent.b, 0.55 * pulse), 2.0)
				draw_arc(center, 46.0, 0.0, TAU, 36, Color(amber.r, amber.g, amber.b, 0.35 * pulse), 1.0)
				draw_line(Vector2(-74.0, center.y), Vector2(74.0, center.y), Color(accent.r, accent.g, accent.b, 0.40), 1.5)
			else:
				draw_rect(Rect2(rect.position.x + 8.0, rect.position.y + wt + 6.0, rect.size.x - 16.0, rect.size.y - wt - 14.0), Color(accent.r, accent.g, accent.b, 0.18), false, 1.0)

		# Upper wall panel with brushed titanium ribs and glowing monitor strips
		if not (is_instance_valid(_wall_sprite) and _wall_sprite.visible):
			var wall_rect := Rect2(rect.position.x, rect.position.y, rect.size.x, wt)
			draw_rect(wall_rect, owner_interior._wall_base)
			draw_rect(Rect2(wall_rect.position.x, wall_rect.end.y - 4.0, wall_rect.size.x, 4.0), Color(0.11, 0.13, 0.18))
			draw_rect(Rect2(wall_rect.position.x, wall_rect.position.y, wall_rect.size.x, 3.0), Color(0.50, 0.56, 0.66))
			draw_rect(Rect2(wall_rect.position.x + 4.0, wall_rect.end.y - 6.0, wall_rect.size.x - 8.0, 2.0), Color(accent.r, accent.g, accent.b, 0.72 * pulse))

			# Wall recessed storm-glass monitors / fossil displays
			var panel_count := 3
			var spacing := wall_rect.size.x / float(panel_count + 1)
			for i in range(1, panel_count + 1):
				var cx := wall_rect.position.x + spacing * float(i)
				draw_rect(Rect2(cx - 18.0, wall_rect.position.y + 8.0, 36.0, 16.0), Color(0.46, 0.52, 0.62))
				draw_rect(Rect2(cx - 16.0, wall_rect.position.y + 10.0, 32.0, 12.0), Color(0.06, 0.14, 0.22).lerp(accent, 0.28 * pulse))
				draw_line(Vector2(cx - 13.0, wall_rect.position.y + 16.0), Vector2(cx + 13.0, wall_rect.position.y + 16.0), Color(amber.r, amber.g, amber.b, 0.75), 1.0)


class _ExitPadVisual extends Node2D:
	var owner_interior: BuildingInterior = null

	func _draw() -> void:
		if owner_interior == null:
			return
		var w := owner_interior.exit_pad_width
		var accent := owner_interior.accent_color
		var pulse := 0.55 + 0.45 * sin(owner_interior._anim_time * 4.5)
		draw_rect(Rect2(-w * 0.5, -5.0, w, 10.0), Color(0.08, 0.12, 0.18))
		draw_rect(Rect2(-w * 0.5 + 2.0, -3.0, w - 4.0, 6.0), Color(accent.r, accent.g, accent.b, 0.40 + 0.35 * pulse))
		# Directional exit chevron arrows pointing south
		var cy := 0.0
		draw_line(Vector2(-5.0, cy - 2.0), Vector2(0.0, cy + 2.0), Color.WHITE, 1.5)
		draw_line(Vector2(5.0, cy - 2.0), Vector2(0.0, cy + 2.0), Color.WHITE, 1.5)


class _SimpleRangerSprite extends Node2D:
	func _draw() -> void:
		draw_circle(Vector2(0.0, 4.0), 6.0, Color(0.0, 0.0, 0.0, 0.35))
		draw_rect(Rect2(-5.0, -8.0, 10.0, 11.0), Color(0.20, 0.48, 0.86))
		draw_rect(Rect2(-4.0, -14.0, 8.0, 7.0), Color(0.95, 0.80, 0.66))
		draw_rect(Rect2(-5.0, -16.0, 10.0, 3.5), Color(0.92, 0.28, 0.24))


class _NpcSpriteVisual extends Node2D:
	var coat_color: Color = Color(0.9, 0.92, 0.96)
	var trim_color: Color = Color(0.2, 0.9, 0.95)
	var badge_text: String = "NPC"

	func _draw() -> void:
		draw_circle(Vector2(0.0, 5.0), 6.5, Color(0.0, 0.0, 0.0, 0.32))
		draw_rect(Rect2(-6.0, -9.0, 12.0, 13.0), coat_color)
		draw_rect(Rect2(-5.0, -3.0, 10.0, 2.0), trim_color)
		draw_rect(Rect2(-4.5, -16.0, 9.0, 7.5), Color(0.94, 0.78, 0.64))
		draw_rect(Rect2(-5.0, -18.0, 10.0, 3.0), coat_color.darkened(0.35))


class _HoloCounterVisual extends Node2D:
	var box_size: Vector2 = Vector2(56.0, 16.0)
	var accent: Color = Color(0.22, 0.78, 1.0)
	var secondary: Color = Color(1.0, 0.76, 0.24)
	var caption: String = ""

	func _draw() -> void:
		var half := box_size * 0.5
		draw_rect(Rect2(-half.x, -half.y, box_size.x, box_size.y), Color(0.26, 0.30, 0.38))
		draw_rect(Rect2(-half.x + 2.0, -half.y + 2.0, box_size.x - 4.0, box_size.y - 6.0), Color(0.46, 0.52, 0.62))
		draw_rect(Rect2(-half.x + 3.0, half.y - 3.5, box_size.x - 6.0, 2.0), accent)
		draw_rect(Rect2(-half.x + 6.0, -half.y + 4.0, box_size.x - 12.0, 3.0), Color(secondary.r, secondary.g, secondary.b, 0.78))


class _HoloTerminalVisual extends Node2D:
	var accent: Color = Color(0.22, 0.94, 0.90)
	var secondary: Color = Color(0.98, 0.66, 0.20)
	var tag_text: String = "PC"

	func _draw() -> void:
		draw_rect(Rect2(-11.0, -16.0, 22.0, 22.0), Color(0.30, 0.35, 0.44))
		draw_rect(Rect2(-9.0, -14.0, 18.0, 11.0), Color(0.06, 0.18, 0.26).lerp(accent, 0.45))
		draw_line(Vector2(-7.0, -10.0), Vector2(7.0, -10.0), Color.WHITE, 1.0)
		draw_line(Vector2(-7.0, -7.0), Vector2(4.0, -7.0), secondary, 1.0)
		draw_rect(Rect2(-8.0, 0.0, 16.0, 3.0), accent)


class _CryoHealingMachineVisual extends Node2D:
	var accent: Color = Color(0.98, 0.64, 0.20)
	var secondary: Color = Color(0.24, 0.94, 0.88)
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.60 + 0.40 * sin(_t * 4.0)
		# Circular brushed-titanium cryo-pod deck
		draw_circle(Vector2.ZERO, 20.0, Color(0.22, 0.26, 0.34))
		draw_arc(Vector2.ZERO, 20.0, 0.0, TAU, 32, Color(secondary.r, secondary.g, secondary.b, 0.85), 2.0)
		draw_circle(Vector2.ZERO, 13.0, Color(0.10, 0.14, 0.20))
		# Six radial pulsing amber/cyan cryo-pods for party creatures
		for i in range(6):
			var ang := float(i) * (TAU / 6.0) + _t * 0.45
			var pod_pos := Vector2(cos(ang), sin(ang)) * 10.0
			var pod_col := accent if (i % 2 == 0) else secondary
			draw_circle(pod_pos, 3.2, Color(pod_col.r, pod_col.g, pod_col.b, 0.65 + 0.35 * pulse))
			draw_circle(pod_pos, 1.4, Color.WHITE)


class _EnergyBarrierVisual extends Node2D:
	var width: float = 280.0
	var accent: Color = Color(1.0, 0.36, 0.28)
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var half_w := width * 0.5
		var pulse := 0.55 + 0.45 * sin(_t * 5.0)
		draw_rect(Rect2(-half_w, -4.0, width, 8.0), Color(accent.r, accent.g, accent.b, 0.28 * pulse))
		draw_line(Vector2(-half_w, 0.0), Vector2(half_w, 0.0), Color(accent.r, accent.g, accent.b, 0.90), 2.0)
		for side: float in [-1.0, 1.0]:
			draw_rect(Rect2(side * half_w - 5.0, -8.0, 10.0, 16.0), Color(0.42, 0.46, 0.54))
			draw_circle(Vector2(side * half_w, -6.0), 2.5, accent)


class _SupplyPodVisual extends Node2D:
	var accent: Color = Color(0.95, 0.74, 0.32)
	var secondary: Color = Color(0.42, 0.94, 0.64)

	func _draw() -> void:
		draw_circle(Vector2(0.0, 4.0), 6.5, Color(0.0, 0.0, 0.0, 0.32))
		draw_circle(Vector2(0.0, -2.0), 6.5, Color(0.32, 0.38, 0.46))
		draw_circle(Vector2(0.0, -2.0), 4.8, accent)
		draw_rect(Rect2(-5.0, -2.5, 10.0, 1.5), Color(0.10, 0.12, 0.16))
		draw_circle(Vector2(0.0, -2.0), 1.8, secondary)


class _StarterContainmentPod extends StaticBody2D:
	signal starter_selected(species_id: String)

	var species_id: String = "kindlony"
	var pod_accent: Color = Color(1.0, 0.5, 0.25)
	var _sprite: Sprite2D = null
	var _t: float = 0.0

	func _ready() -> void:
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(22.0, 18.0)
		col.shape = shape
		add_child(col)

		_sprite = Sprite2D.new()
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var sp_tex := BW2SpriteAtlas.get_species_texture(species_id)
		_sprite.texture = sp_tex
		var max_dim := maxf(float(sp_tex.get_width()), float(sp_tex.get_height())) if sp_tex != null else 64.0
		var pod_sc := clampf(22.0 / maxf(1.0, max_dim), 0.16, 0.55)
		_sprite.scale = Vector2(pod_sc, pod_sc)
		_sprite.position = Vector2(0.0, -11.0)
		add_child(_sprite)

	func _process(delta: float) -> void:
		_t += delta
		if is_instance_valid(_sprite):
			_sprite.position.y = -11.0 + sin(_t * 3.5) * 1.6
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.60 + 0.40 * sin(_t * 3.8)
		# Basalt & titanium pedestal base
		draw_rect(Rect2(-11.0, -4.0, 22.0, 10.0), Color(0.28, 0.32, 0.40))
		draw_rect(Rect2(-9.0, -2.0, 18.0, 2.5), Color(pod_accent.r, pod_accent.g, pod_accent.b, 0.90))
		# Glass bio-containment cylinder
		draw_rect(Rect2(-9.0, -24.0, 18.0, 20.0), Color(pod_accent.r, pod_accent.g, pod_accent.b, 0.16 * pulse))
		draw_rect(Rect2(-9.0, -24.0, 18.0, 20.0), Color(0.75, 0.94, 1.0, 0.55), false, 1.0)
		draw_rect(Rect2(-10.0, -26.0, 20.0, 3.0), Color(0.52, 0.58, 0.68))

	func interact(_player: OverworldPlayer = null) -> void:
		BattleSFX.play_cue("confirm", self)
		if not bool(GameState.get_flag("prof_valencia_intro_done", false)):
			GameState.select_starter(species_id, true)
			starter_selected.emit(species_id)


class _PaleodexConsole extends StaticBody2D:
	signal console_opened

	var console_title: String = "PALEODEX TERMINAL"
	var accent: Color = Color(0.18, 0.92, 0.98)
	var pixel_font: Font = null
	var _popup: PaleodexPopup = null
	var _player: OverworldPlayer = null

	func _ready() -> void:
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(48.0, 26.0)
		col.shape = shape
		add_child(col)

	func _draw() -> void:
		draw_rect(Rect2(-13.0, -14.0, 26.0, 20.0), Color(0.26, 0.30, 0.38))
		draw_rect(Rect2(-10.0, -11.0, 20.0, 10.0), Color(0.05, 0.16, 0.24).lerp(accent, 0.42))
		draw_line(Vector2(-8.0, -7.0), Vector2(8.0, -7.0), Color.WHITE, 1.0)
		draw_rect(Rect2(-10.0, 1.0, 20.0, 2.5), accent)

	func interact(player: OverworldPlayer = null) -> void:
		if is_instance_valid(_popup):
			return
		_player = player
		if is_instance_valid(_player):
			_player.set_movement_locked(true)
		BattleSFX.play_cue("confirm", self)
		_popup = PaleodexPopup.new(pixel_font)
		_popup.closed.connect(_on_closed)
		add_child(_popup)
		console_opened.emit()

	func _on_closed() -> void:
		if is_instance_valid(_popup):
			_popup.queue_free()
		_popup = null
		if is_instance_valid(_player):
			_player.set_movement_locked(false)
			_player = null


class _TechMartClerk extends StaticBody2D:
	signal shop_opened

	var shop_title: String = "OCHREBASIN TECH-MART"
	var use_warm_greeting: bool = false
	var accent: Color = Color(0.22, 0.72, 1.0)
	var secondary: Color = Color(1.0, 0.82, 0.26)
	var pixel_font: Font = null
	var _active_shop: ShopPopup = null
	var _greeting_layer: CanvasLayer = null
	var _player: OverworldPlayer = null

	func _ready() -> void:
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(26.0, 52.0) if use_warm_greeting else Vector2(52.0, 20.0)
		col.shape = shape
		add_child(col)

	func _draw() -> void:
		# Holographic sales counter + clerk behind it
		draw_rect(Rect2(-6.0, -24.0, 12.0, 12.0), Color(0.18, 0.46, 0.82))
		draw_rect(Rect2(-4.5, -30.0, 9.0, 7.0), Color(0.95, 0.80, 0.66))
		draw_rect(Rect2(-26.0, -10.0, 52.0, 20.0), Color(0.26, 0.30, 0.39))
		draw_rect(Rect2(-24.0, -8.0, 48.0, 12.0), Color(0.46, 0.54, 0.66))
		draw_rect(Rect2(-23.0, 6.0, 46.0, 2.5), accent)
		draw_rect(Rect2(-18.0, -5.0, 36.0, 2.0), secondary)

	func interact(player: OverworldPlayer = null) -> void:
		if is_instance_valid(_active_shop) or is_instance_valid(_greeting_layer):
			return
		_player = player
		if is_instance_valid(_player):
			_player.set_movement_locked(true)
		if use_warm_greeting and DisplayServer.get_name() != "headless" and is_inside_tree():
			_open_mart_greeting()
			return
		_launch_shop_popup()

	func _open_mart_greeting() -> void:
		if AudioManager != null:
			AudioManager.play_ui_sfx("dialogue")
		var dlg := DialogueDatabase.get_dialogue("medbay_mart_clerk")
		var lines: PackedStringArray = dlg.get("lines", PackedStringArray(["Welcome! Stocking up on Capture Orbs or Medicine before heading out to Route 1?"])) as PackedStringArray
		var msg := str(lines[0]) if not lines.is_empty() else "Welcome! Stocking up on Capture Orbs or Medicine before heading out to Route 1?"
		_greeting_layer = CanvasLayer.new()
		_greeting_layer.layer = 66
		add_child(_greeting_layer)
		var panel := PanelContainer.new()
		panel.position = Vector2(18.0, 158.0)
		panel.size = Vector2(348.0, 72.0)
		panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.09, 0.12, 0.96)
		sb.border_color = Color("#C89B4B")
		sb.anti_aliasing = false
		sb.set_border_width_all(2)
		sb.set_content_margin_all(7)
		panel.add_theme_stylebox_override("panel", sb)
		_greeting_layer.add_child(panel)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		panel.add_child(vb)
		var sp := Label.new()
		sp.text = "TECH-MART CLERK"
		if pixel_font != null:
			sp.add_theme_font_override("font", pixel_font)
		sp.add_theme_font_size_override("font_size", 7)
		sp.add_theme_color_override("font_color", Color("#FFB84D"))
		vb.add_child(sp)
		var body := Label.new()
		body.text = msg
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if pixel_font != null:
			body.add_theme_font_override("font", pixel_font)
		body.add_theme_font_size_override("font_size", 6)
		body.add_theme_color_override("font_color", Color("#F5EFE6"))
		vb.add_child(body)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		vb.add_child(row)
		var shop_btn := _make_clerk_btn("BROWSE SHOP", Color("#FFB84D"))
		var bye_btn := _make_clerk_btn("MAYBE LATER", Color(0.62, 0.66, 0.72))
		row.add_child(shop_btn)
		row.add_child(bye_btn)
		shop_btn.call_deferred("grab_focus")
		shop_btn.pressed.connect(func() -> void:
			if is_instance_valid(_greeting_layer):
				_greeting_layer.queue_free()
				_greeting_layer = null
			_launch_shop_popup()
		)
		bye_btn.pressed.connect(func() -> void:
			if AudioManager != null:
				AudioManager.play_ui_sfx("cancel")
			if is_instance_valid(_greeting_layer):
				_greeting_layer.queue_free()
				_greeting_layer = null
			_on_shop_closed()
		)

	func _make_clerk_btn(txt: String, border_col: Color) -> Button:
		var b := Button.new()
		b.text = txt
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if pixel_font != null:
			b.add_theme_font_override("font", pixel_font)
		b.add_theme_font_size_override("font_size", 6)
		var nsb := StyleBoxFlat.new()
		nsb.bg_color = Color(0.11, 0.13, 0.18, 0.96)
		nsb.border_color = border_col.darkened(0.25)
		nsb.set_border_width_all(1)
		nsb.set_content_margin_all(4)
		nsb.anti_aliasing = false
		var fsb := nsb.duplicate() as StyleBoxFlat
		fsb.bg_color = Color(0.18, 0.16, 0.12, 0.98)
		fsb.border_color = border_col
		b.add_theme_stylebox_override("normal", nsb)
		b.add_theme_stylebox_override("hover", fsb)
		b.add_theme_stylebox_override("focus", fsb)
		b.add_theme_color_override("font_color", Color("#F5EFE6"))
		return b

	func _launch_shop_popup() -> void:
		BattleSFX.play_cue("confirm", self)
		var shop := ShopPopup.new()
		shop.pixel_font = pixel_font
		shop.shop_title = shop_title
		shop.closed.connect(_on_shop_closed)
		_active_shop = shop
		add_child(shop)
		shop_opened.emit()

	func _on_shop_closed() -> void:
		_active_shop = null
		if is_instance_valid(_player):
			_player.set_movement_locked(false)
			_player = null


class _MedBayWaitingNPC extends StaticBody2D:
	var pixel_font: Font = null
	var _dlg_layer: CanvasLayer = null
	var _player: OverworldPlayer = null
	var _opened_at_msec: int = 0

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(14.0, 14.0)
		col.shape = shape
		add_child(col)

	func _exit_tree() -> void:
		_close_dialog()

	func _close_dialog() -> void:
		if is_instance_valid(_dlg_layer):
			MesozoicUIStyle.unregister_active_dialogue(_dlg_layer)
			_dlg_layer.queue_free()
			_dlg_layer = null
		if is_instance_valid(_player):
			_player.set_movement_locked(false)
			_player = null

	func _input(event: InputEvent) -> void:
		if not is_instance_valid(_dlg_layer):
			return
		var ack := event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")
		if not ack and event is InputEventKey:
			var k := event as InputEventKey
			if k.pressed and not k.echo and k.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_Z, KEY_ESCAPE]:
				ack = true
		if not ack and event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				ack = true
		if ack:
			get_viewport().set_input_as_handled()
			if Time.get_ticks_msec() - _opened_at_msec < 140:
				return
			if AudioManager != null:
				AudioManager.play_ui_sfx("confirm")
			_close_dialog()

	func interact(player: OverworldPlayer = null) -> Dictionary:
		var dlg := DialogueDatabase.get_dialogue("medbay_waiting_npc")
		var lines: PackedStringArray = dlg.get("lines", PackedStringArray(["There's nothing better than hearing that healing chime after a rough stretch on Route 1. Have you checked out the Guild Desk upstairs yet?"])) as PackedStringArray
		var msg := str(lines[0]) if not lines.is_empty() else ""
		if DisplayServer.get_name() == "headless" or not is_inside_tree():
			return { "ok": true, "speaker": "Resting Scout", "text": msg }
		if is_instance_valid(_dlg_layer):
			return { "ok": true, "speaker": "Resting Scout", "text": msg }
		_player = player
		_opened_at_msec = Time.get_ticks_msec()
		if is_instance_valid(_player):
			_player.set_movement_locked(true)
		var vp := get_viewport()
		if vp != null:
			vp.gui_release_focus()
		if AudioManager != null:
			AudioManager.play_ui_sfx("dialogue")
		_dlg_layer = CanvasLayer.new()
		_dlg_layer.layer = 66
		_dlg_layer.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_dlg_layer)
		MesozoicUIStyle.register_active_dialogue(_dlg_layer)
		var panel := PanelContainer.new()
		panel.position = Vector2(18.0, 158.0)
		panel.size = Vector2(348.0, 72.0)
		panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.09, 0.12, 0.96)
		sb.border_color = Color("#C89B4B")
		sb.anti_aliasing = false
		sb.set_border_width_all(2)
		sb.set_content_margin_all(7)
		panel.add_theme_stylebox_override("panel", sb)
		_dlg_layer.add_child(panel)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		panel.add_child(vb)
		var sp := Label.new()
		sp.text = "RESTING SCOUT"
		if pixel_font != null:
			sp.add_theme_font_override("font", pixel_font)
		sp.add_theme_font_size_override("font_size", 7)
		sp.add_theme_color_override("font_color", Color("#FFB84D"))
		vb.add_child(sp)
		var body := Label.new()
		body.text = msg
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if pixel_font != null:
			body.add_theme_font_override("font", pixel_font)
		body.add_theme_font_size_override("font_size", 6)
		body.add_theme_color_override("font_color", Color("#F5EFE6"))
		vb.add_child(body)
		var ok_btn := Button.new()
		ok_btn.text = "CLOSE [E / ENTER]"
		ok_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if pixel_font != null:
			ok_btn.add_theme_font_override("font", pixel_font)
		ok_btn.add_theme_font_size_override("font_size", 6)
		var fsb := StyleBoxFlat.new()
		fsb.bg_color = Color(0.18, 0.16, 0.12, 0.98)
		fsb.border_color = Color("#FFB84D")
		fsb.set_border_width_all(1)
		fsb.set_content_margin_all(3)
		fsb.anti_aliasing = false
		ok_btn.add_theme_stylebox_override("normal", fsb)
		ok_btn.add_theme_stylebox_override("focus", fsb)
		ok_btn.add_theme_stylebox_override("hover", fsb)
		ok_btn.add_theme_color_override("font_color", Color("#F5EFE6"))
		vb.add_child(ok_btn)
		ok_btn.call_deferred("grab_focus")
		ok_btn.pressed.connect(func() -> void:
			if AudioManager != null:
				AudioManager.play_ui_sfx("confirm")
			_close_dialog()
		)
		return { "ok": true, "speaker": "Resting Scout", "text": msg }


class _MoveReminderStation extends StaticBody2D:
	signal reminder_opened

	var accent: Color = Color(0.42, 0.94, 0.64)
	var secondary: Color = Color(0.95, 0.74, 0.32)
	var pixel_font: Font = null
	var _popup: OverworldPauseMenu.MoveReminderPopup = null
	var _player: OverworldPlayer = null

	func _ready() -> void:
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(24.0, 18.0)
		col.shape = shape
		add_child(col)

	func _draw() -> void:
		draw_rect(Rect2(-12.0, -14.0, 24.0, 20.0), Color(0.28, 0.32, 0.38))
		draw_rect(Rect2(-9.0, -11.0, 18.0, 10.0), Color(0.08, 0.22, 0.18).lerp(accent, 0.42))
		draw_line(Vector2(-6.0, -6.0), Vector2(6.0, -6.0), secondary, 1.5)
		draw_rect(Rect2(-9.0, 1.0, 18.0, 2.5), accent)

	func interact(player: OverworldPlayer = null) -> void:
		if is_instance_valid(_popup) or GameState.party.is_empty():
			return
		_player = player
		if is_instance_valid(_player):
			_player.set_movement_locked(true)
		BattleSFX.play_cue("confirm", self)
		_popup = OverworldPauseMenu.MoveReminderPopup.new(0, pixel_font)
		_popup.closed.connect(_on_closed)
		add_child(_popup)
		reminder_opened.emit()

	func _on_closed() -> void:
		if is_instance_valid(_popup):
			_popup.queue_free()
		_popup = null
		if is_instance_valid(_player):
			_player.set_movement_locked(false)
			_player = null


class _WallPosterFrame extends Area2D:
	## Framed scene-specific pixel-art wall poster (TEXTURE_FILTER_NEAREST) with [E] flavor callout!
	var poster_path: String = ""
	var poster_title: String = "FRAMED ARTWORK"
	var poster_flavor: String = ""
	var pixel_font: Font = null
	var _tex: Texture2D = null
	var _toast_layer: CanvasLayer = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		z_index = -2
		if not is_in_group("interactables"):
			add_to_group("interactables")
		if not poster_path.is_empty() and ResourceLoader.exists(poster_path):
			_tex = ResourceLoader.load(poster_path) as Texture2D
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(36.0, 26.0)
		col.shape = shape
		col.position = Vector2(0.0, 12.0)
		add_child(col)
		queue_redraw()

	func _draw() -> void:
		# Warm dark-walnut museum frame + antique gold inner bevel + crisp pixel-art poster
		draw_rect(Rect2(-18.0, -13.0, 36.0, 26.0), Color(0.24, 0.15, 0.09))
		draw_rect(Rect2(-16.0, -11.0, 32.0, 22.0), Color(0.74, 0.58, 0.28))
		if _tex != null:
			draw_texture_rect(_tex, Rect2(-15.0, -10.0, 30.0, 20.0), false)
		else:
			draw_rect(Rect2(-15.0, -10.0, 30.0, 20.0), Color(0.84, 0.78, 0.66))

	func interact(_player: OverworldPlayer = null) -> void:
		BattleSFX.play_cue("confirm", self)
		if is_instance_valid(_toast_layer):
			_toast_layer.queue_free()
		_toast_layer = CanvasLayer.new()
		_toast_layer.layer = 65
		add_child(_toast_layer)
		var panel := PanelContainer.new()
		panel.position = Vector2(18.0, 186.0)
		panel.size = Vector2(348.0, 44.0)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.07, 0.06, 0.95)
		sb.border_color = Color(0.86, 0.66, 0.28)
		sb.anti_aliasing = false
		sb.set_border_width_all(2)
		sb.set_content_margin_all(5)
		panel.add_theme_stylebox_override("panel", sb)
		_toast_layer.add_child(panel)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 1)
		panel.add_child(vb)
		var tl := Label.new()
		tl.text = poster_title
		if pixel_font != null:
			tl.add_theme_font_override("font", pixel_font)
		tl.add_theme_font_size_override("font_size", 7)
		tl.add_theme_color_override("font_color", Color(0.98, 0.82, 0.36))
		vb.add_child(tl)
		var fl := Label.new()
		fl.text = poster_flavor
		fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if pixel_font != null:
			fl.add_theme_font_override("font", pixel_font)
		fl.add_theme_font_size_override("font_size", 6)
		fl.add_theme_color_override("font_color", Color(0.95, 0.93, 0.88))
		vb.add_child(fl)
		if is_inside_tree() and get_tree() != null:
			var t := get_tree().create_timer(3.2)
			t.timeout.connect(func() -> void:
				if is_instance_valid(_toast_layer):
					_toast_layer.queue_free()
					_toast_layer = null
			)


class _MedBay2FLiftWarp extends StaticBody2D:
	const TARGET_SCENE: String = "res://overworld/interiors/medbay_2f.tscn"
	const TARGET_SPAWN: String = "MedBay2FLiftArrival"

	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(38.0, 22.0)
		col.shape = rect
		add_child(col)
		queue_redraw()

	func get_interact_prompt() -> String:
		return "Take Amber-Glass Lift to 2F Lounge"

	func interact(_player: OverworldPlayer = null, perform_scene_change: bool = true) -> Dictionary:
		if AudioManager != null:
			AudioManager.play_sfx("door_slide", 0.02, -3.0)
		if GameState != null:
			GameState.pending_warp_spawn_id = TARGET_SPAWN
			if perform_scene_change:
				GameState.transition_to_scene(TARGET_SCENE, TARGET_SPAWN, 0.22)
		return { "ok": true, "target_scene": TARGET_SCENE, "spawn_id": TARGET_SPAWN }

	func _draw() -> void:
		draw_rect(Rect2(-13.0, -18.0, 26.0, 24.0), Color(0.14, 0.11, 0.08, 0.96), true)
		draw_rect(Rect2(-10.0, -15.0, 20.0, 18.0), Color(1.0, 0.69, 0.13, 0.55), true)
		draw_rect(Rect2(-13.0, -18.0, 26.0, 24.0), Color(0.95, 0.72, 0.24), false, 1.5)


class _MedBayTownQuestBoard extends StaticBody2D:
	var active_ui: QuestBoardUI = null
	var _locked_player: OverworldPlayer = null

	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(14.0, 24.0)
		col.shape = rect
		add_child(col)
		queue_redraw()

	func get_interact_prompt() -> String:
		return "Inspect Town Quest Board"

	func interact(p: OverworldPlayer = null) -> Dictionary:
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.0, -3.0)
		var tid := WorldProgression.get_current_town_id() if WorldProgression != null else "basalt_haven"
		if is_instance_valid(active_ui):
			active_ui.setup_for_town(tid)
			return { "ok": true, "town_id": tid, "ui": active_ui }
		_locked_player = p
		if is_instance_valid(_locked_player):
			_locked_player.set_movement_locked(true)
		var qb := QuestBoardUI.new()
		qb.name = "MedBayQuestBoardUI"
		qb.setup_for_town(tid)
		add_child(qb)
		active_ui = qb
		qb.closed.connect(func() -> void:
			if is_instance_valid(_locked_player):
				_locked_player.set_movement_locked(false)
			_locked_player = null
			active_ui = null
		)
		return { "ok": true, "town_id": tid, "ui": qb }

	func _draw() -> void:
		draw_rect(Rect2(-7.0, -12.0, 14.0, 24.0), Color(0.36, 0.22, 0.12, 0.96), true)
		draw_rect(Rect2(-5.0, -10.0, 10.0, 20.0), Color(0.72, 0.56, 0.36, 0.96), true)
		draw_rect(Rect2(-3.0, -7.0, 6.0, 6.0), Color(0.96, 0.90, 0.76, 1.0), true)
		draw_rect(Rect2(-3.0, 1.0, 6.0, 7.0), Color(0.95, 0.88, 0.72, 1.0), true)

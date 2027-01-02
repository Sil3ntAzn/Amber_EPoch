class_name BuildingInterior
extends Node2D

const ServicePlan = preload("res://scripts/hd2d/service_plan.gd")
const ResidencePlan = preload("res://scripts/hd2d/residence_plan.gd")
const GymArenas = preload("res://scripts/hd2d/hd2d_gym_arenas.gd")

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
		"title": "PROF. VON VALENCIUS'S PALEO-LAB",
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
		"title": "KINDLE ISLES TRADING POST",
	},
	"trial_arena": {
		"room_size": Vector2(352.0, 256.0),
		"accent_color": Color(1.0, 0.36, 0.28),
		"secondary_accent": Color(1.0, 0.78, 0.22),
		"allow_follower": true,
		"floor_base": Color(0.14, 0.13, 0.17),
		"floor_alt": Color(0.18, 0.16, 0.21),
		"wall_base": Color(0.22, 0.18, 0.22),
		"title": "WARDEN TRIAL ARENA",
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
var pause_menu: OverworldPauseMenu = null

var _void_backdrop: ColorRect = null
var _room_visual: _InteriorRoomVisual = null
var _exit_pad_visual: _ExitPadVisual = null
const Gallery = preload("res://scripts/hd2d/window_gallery.gd")
var gallery: Gallery
var _boundary_walls: StaticBody2D = null
var _floor_base: Color = Color(0.14, 0.17, 0.22)
var _floor_alt: Color = Color(0.17, 0.21, 0.27)
var _wall_base: Color = Color(0.20, 0.24, 0.31)
var _title_text: String = "PALEO-TECH INTERIOR"

var _is_exiting: bool = false
var _restored_from_battle_return: bool = false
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
	var address := _resolve_active_building_id()
	if interior_preset in ["med_bay","residence_workshop","tech_mart","battle_dojo"] and Gallery.LOTS.has(address):
		gallery = Gallery.new(address, room_size)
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
	_mount_pause_menu()
	if AudioManager != null:
		AudioManager.enter_scene_audio(self, "", interior_preset)
	if WeatherManager != null:
		WeatherManager.on_interior_entered()

	interior_ready.emit(interior_preset)


func _mount_pause_menu() -> void:
	pause_menu = get_node_or_null("OverworldPauseMenu") as OverworldPauseMenu
	if pause_menu == null:
		pause_menu = OverworldPauseMenu.new()
		pause_menu.name = "OverworldPauseMenu"
		pause_menu.pixel_font = pixel_font
		add_child(pause_menu)


func is_blocking_pause_menu() -> bool:
	if _is_exiting:
		return true
	if is_instance_valid(_active_story_dlg) and _active_story_dlg.visible:
		return true
	if is_instance_valid(player) and player.is_input_locked() and not player.is_sitting:
		return true
	return false


var _active_story_dlg: HD2DDialogueBox = null
var _residence_partner: AmbientTownCreature = null
var _preset_ambient_creatures: Array[Node] = []


func _connect_story_npc_dialogues(root_node: Node) -> void:
	if root_node == null:
		return
	for ch in root_node.get_children():
		if ch is StoryNPC:
			var sn := ch as StoryNPC
			if not sn.dialogue_emitted.is_connected(_on_interior_story_npc_dialogue):
				sn.dialogue_emitted.connect(_on_interior_story_npc_dialogue.bind(sn))
		_connect_story_npc_dialogues(ch)


func _on_interior_story_npc_dialogue(speaker_name: String, lines: Array[String], src_npc: Node = null) -> void:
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
	var role_hint := ""
	if is_instance_valid(src_npc) and src_npc.has_meta("character_role"):
		role_hint = str(src_npc.get_meta("character_role", "")).strip_edges().to_lower()
	if role_hint.is_empty():
		role_hint = speaker_name.to_lower()
	_active_story_dlg.open_dialogue(speaker_name, packed, Callable(), null, role_hint, player)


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
		"med_bay": sub_txt = "RECOVERY · MOVES & 2F LOUNGE"
		"med_bay_2f": sub_txt = "2F GUILD & SPARRING LOUNGE"
		"tech_mart": sub_txt = "TRADING POST & SUPPLIES"
		"trial_arena": sub_txt = "WARDEN MONTY - ROCK / GROUND"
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
	var active_bid := _resolve_active_building_id()
	if title_txt.contains("VON VALENCIUS") or title_txt.contains("VON VALENCIUS") or get_script() != null and str(get_script().resource_path).contains("valencius_lab"):
		if active_bid == "fernhollow_ginkgo_lab":
			title_txt = "FERNHOLLOW FIELD STATION"
			sub_txt = "VON VALENCIUS BOTANICAL ANNEX"
		elif active_bid == "cycad_fuse_crucible_lab":
			title_txt = "CYCAD FUSE CRUCIBLE LAB"
			sub_txt = "RESONANCE SPLICER OBSERVATORY"
		elif active_bid == "fusion_splice_lab":
			title_txt = "SPLICE PORT FUSION LAB"
			sub_txt = "ARCHIPELAGO TRI-CORE RESEARCH"
		else:
			title_txt = "VON VALENCIUS LAB"
			sub_txt = "PALEO-RESEARCH LAB"
	elif ribbon_key == "med_bay":
		var mprof := _resolve_city_medbay_profile()
		title_txt = str(mprof.get("title", "AMBER-CORE MED-BAY"))
		sub_txt = str(mprof.get("subtitle", "RECOVERY · MOVES & 2F LOUNGE"))
	elif ribbon_key == "tech_mart":
		var tprof := _resolve_city_techmart_profile()
		title_txt = str(tprof.get("title", "KINDLE ISLES TRADING POST"))
		sub_txt = str(tprof.get("subtitle", "TRADING POST & SUPPLIES"))

	var ribbon_accent := ZoneBannerRibbon.DEFAULT_ACCENT
	var gym_el := ""
	if ribbon_key == "trial_arena":
		var tprof := GymArenas.get_trial_profile(_resolve_active_trial_id())
		title_txt = str(tprof.get("title", "WARDEN TRIAL ARENA"))
		sub_txt = str(tprof.get("subtitle", "WARDEN MONTY · ROCK / GROUND"))
		gym_el = str(tprof.get("element", "rock"))
		ribbon_accent = tprof.get("accent", ZoneBannerRibbon.DEFAULT_ACCENT) as Color
	elif ribbon_key == "epoch_council_chamber":
		var e_title: Variant = self.get("era_title")
		if e_title != null and not str(e_title).strip_edges().is_empty():
			sub_txt = str(e_title).strip_edges().to_upper()
		if accent_color.a > 0.01:
			ribbon_accent = accent_color
	elif ribbon_key == "apex_observatory":
		sub_txt = "EPOCH CHAMPION CATHEDRAL"
	elif ribbon_key == "epoch_citadel_hub":
		sub_txt = "EPOCH COUNCIL SANCTUM"
	if ribbon_key == "residence_workshop":
		var rprof := _resolve_residence_profile()
		if not str(rprof.get("title", "")).is_empty():
			title_txt = str(rprof["title"])
		if not str(rprof.get("subtitle", "")).is_empty():
			sub_txt = str(rprof["subtitle"])
	if GameState != null:
		title_txt = GameState.format_story_text(title_txt)
		sub_txt = GameState.format_story_text(sub_txt)
	_title_text = title_txt

	var ribbon := ZoneBannerRibbon.new()
	ribbon.name = "ZoneLocationRibbon"
	root.add_child(ribbon)
	ribbon.setup_banner(title_txt, sub_txt, ribbon_accent, true, gym_el)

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
	var clerk_node: Node2D = entities_layer.get_node_or_null("PresetProps/MedBayMoveNameSpecialist") as Node2D if is_instance_valid(entities_layer) else null
	if clerk_node == null and is_instance_valid(entities_layer):
		clerk_node = entities_layer.get_node_or_null("PresetProps/TechMartClerk") as Node2D
	var spec_node: Node2D = entities_layer.get_node_or_null("PresetProps/WorkshopSpecialist") as Node2D if is_instance_valid(entities_layer) else null
	var extra_npcs: Array[Node] = []
	for cand_name in ["GagNPC_CursedFusionClubInterior","GagNPC_MirrorDoppelganger","PresetProps/MedBayWaitingNPC", "PresetProps/MedBayPatronNPC", "PresetProps/MartBrowserNPC", "PresetProps/MartSecondShopperNPC", "PresetProps/SpliceResearcher"]:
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
		"ambient_creatures": _preset_ambient_creatures.duplicate(),
		"poster_path": str(poster_info.get("path", "")),
		"residence_theme": resolved_theme,
		"residence_id": _resolve_active_building_id(),
		"gallery": gallery,
		"trial_id": _resolve_active_trial_id(),
	}
	var extra_sub := _get_extra_diorama_refs()
	for ek in extra_sub.keys():
		if ek == "assistants" and extra_sub[ek] is Array:
			var merged: Array[Node] = extra_npcs.duplicate()
			for a in (extra_sub[ek] as Array):
				if a is Node and is_instance_valid(a):
					merged.append(a as Node)
			gym_setup["assistants"] = merged
		elif ek == "ambient_creatures" and extra_sub[ek] is Array:
			var merged_c: Array[Node] = _preset_ambient_creatures.duplicate()
			for c_item in (extra_sub[ek] as Array):
				if c_item is Node and is_instance_valid(c_item):
					merged_c.append(c_item as Node)
			gym_setup["ambient_creatures"] = merged_c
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
	# MedBayHealer.run_fast_heal_sequence() already triggers play_medbay_heal_lights() once cleanly.
	# Only trigger here if an instant/non-nurse heal occurred without MedBayHealer running!
	if is_instance_valid(_trial_hd2d_stage) and is_instance_valid(entities_layer):
		var healer := entities_layer.get_node_or_null("PresetProps/MedBayHealer") as HealingSpot
		if is_instance_valid(healer) and healer.use_medbay_nurse_dialogue:
			return
		var tray := _trial_hd2d_stage.medbay_healing_tray
		if not is_instance_valid(tray) or not tray.is_healing_active():
			_trial_hd2d_stage.play_medbay_heal_lights()


const RESIDENCE_PROFILES: Dictionary = {
	"bellwick_shop": {
		"theme": "obsidian_foundry_smithy", "title": "BELLWICK WHISTLE WORKS", "subtitle": "WEST BANK • PLATFORM ONE",
		"resident_id": "bellwick_elsie", "resident_name": "Engine fitter Elsie", "character_role": "engineer",
		"dialogue_by_act": {1: ["My last whistle was for the 8:17. Now I make kettles. You can tell by the way the whole street comes running for tea."]},
		"bookshelf_title": "BRASS ORDER BOOK",
		"bookshelf_lines": ["Thirty-nine steam whistles. One kettle. Under repairs someone has written ‘the whole bay’."],
		"hearth_title": "CASTING SAND", "hearth_lines": ["Two little footprints in the sand. Elsie cast one in brass and left the other for luck."],
		"pet_species": "trilobug", "pet_name": "Punch", "pet_lines": ["Punch stamps a tiny hole in your ticket. You didn't have a ticket."],
		"pickup_id": "bellwick_service", "pickup_item": "great_ball", "pickup_qty": 2,
	},
	"bellwick_archive": {
		"theme": "maritime_museum_hall", "title": "FOSSIL SOUND ARCHIVE", "subtitle": "EAST BANK • RECORDING ROOM",
		"resident_id": "bellwick_joan", "resident_name": "Sound archivist Joan", "character_role": "scientist",
		"dialogue_by_act": {1: ["They sent me a machine that takes all the noise out of old recordings. First thing it did was erase the sea."]},
		"bookshelf_title": "BORROWING SLIPS",
		"bookshelf_lines": ["A field recorder signed out to Prof. von Valencius. Returned with a note. ‘The static is the fossil. Play it slower.’"],
		"hearth_title": "WARMING RACK", "hearth_lines": ["Amber cylinders turn slowly in the heat. A sound trapped in the resin comes back one breath at a time."],
		"pet_species": "magikarp", "pet_name": "Overdub", "pet_lines": ["The recording of a splash plays. Overdub supplies the second splash."],
		"pickup_id": "bellwick_tapes", "pickup_item": "dive_ball", "pickup_qty": 2,
	},
	"bellwick_loft": {
		"theme": "fisherman_cottage", "title": "THE NET LOFT", "subtitle": "LOWER BANK • NURSERY PATROL",
		"resident_id": "bellwick_wes", "resident_name": "Net mender Wes", "character_role": "fisherman",
		"dialogue_by_act": {1: ["This mesh is wide enough to put your head through. I know because my grandson tried. It's for catching driftwood. The little ones swim right out."]},
		"bookshelf_title": "SCHOOL EXERCISE BOOK",
		"bookshelf_lines": ["Draw your family. A kid drew a woman in rubber boots, a string of floats and nineteen tiny fins."],
		"hearth_title": "MENDING POT", "hearth_lines": ["An eel cooking in a pot? No, a length of black rope soaking in beeswax."],
		"pet_species": "finnyx", "pet_name": "Button", "pet_lines": ["Button peers out through a hole in the net and blows a bubble exactly the same size."],
		"pickup_id": "bellwick_net", "pickup_item": "potion", "pickup_qty": 3,
	},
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
				"Professor von Valencius is brilliant, mind you—and my Move Reminder terminal here can always jog a partner's memory!",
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
			"Archive Volume I: 'Before modern Pokeballs, island scouts bonded with dinosaurs through resonant amber chimes.'",
			"Archive Volume III: 'Unearthed Fossils can be revived at von Valencius's Lab using the Revival Matrix.'",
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
		"title": "ROSA'S CHARTROOM",
		"subtitle": "EXPEDITION CARTOGRAPHY",
		"resident_id": "basalt_cartographer_lyra",
		"resident_name": "Cartographer Rosa",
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
		"pet_name": "Rosa's Quillark",
		"pet_pos": Vector2(30.0, -12.0),
		"pet_lines": [
			"Rosa's Quillark ruffles its emerald gliding feathers and peers closely at the wall map!",
			"Quillark gives a crisp scout trill—it surveys Route 1's treetops every morning for Rosa.",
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
			"Strong roasted-root tea steeps beside Rosa's inkwells to fuel late-night star-charting.",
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
		"title": "RORY'S HOUSE",
		"subtitle": "RIVAL RESIDENCE",
		"resident_id": "basalt_vex_sister_kaia",
		"resident_name": "Kaia (Rory's Sister)",
		"character_role": "villager_lass",
		"resident_pos": Vector2(10.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Rory left for the lab in his best boots. He polished the soles. Who's going to see those?",
				"Our old partner used to tap three times on that window for breakfast. My brother still sets out a bowl.",
			],
			2: [
				"Rory sent me a shipping label from Galvona. See those numbers? They're on our old partner's collar.",
				"He said you can have his spare Pokeballs. He also said to tell you I stole them.",
			],
			3: [
				"Rory calls every night. He makes me tap the phone three times before he'll hang up. Says it's how he'll know the line works.",
			],
			4: [
				"Three taps at breakfast. I dropped the soup. Our partner came home, and the first thing it did was lick the floor clean.",
			],
		},
		"pet_species": "microrapt",
		"pet_name": "Kaia's Microrapt",
		"pet_pos": Vector2(-20.0, -16.0),
		"pet_lines": [
			"Kaia's little Microrapt puffs its crest proudly—imitating Rory's dramatic battle pose!",
			"Microrapt hops excitedly on the crimson rug, eager to spar someday.",
		],
		"pickup_id": "basalt_vex_house_stash",
		"pickup_item": "poke_ball",
		"pickup_qty": 2,
		"bookshelf_title": "RORY'S MATCH BOOK",
		"bookshelf_lines": [
			"‘Watch what they send out when they're in trouble. Next time, save a counter for that one.’",
			"A page of your battle habits. Underneath, a drawing of a little snout pressed to a window. Three tiny marks on the glass.",
		],
		"hearth_title": "FAMILY HEARTH",
		"hearth_lines": [
			"A cozy pot of spicy pepper-berry soup simmers neatly—Rory's favorite post-sparring meal.",
		],
	},
	# --- OCHRE TOWN (Oreburgh / Pewter Quarry & Fossil Museum Crossroads) ---
	"ochrebasin_excavation_guildhouse": {
		"theme": "maritime_museum_hall",
		"title": "PALEO-EXCAVATION GUILDHOUSE",
		"subtitle": "OCHRE TOWN FOSSIL ARCHIVE",
		"resident_id": "ochre_guildmaster_garth",
		"resident_name": "Guildmaster Garth",
		"character_role": "ruin_maniac",
		"resident_pos": Vector2(-6.0, -30.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Welcome to Ochre Town's Paleo-Excavation Guildhouse—the oldest quarry archive on the Kindle Isles!",
				"Warden Monty's Basalt Stadium crowns our northwest mesa. Clear his Trial I and we'll open Amber Spine Pass to the north!",
			],
			2: [
				"Our dig teams just unearthed Cretaceous amber cores along the rim—bring any raw fossils to Prof. von Valencius's Revival Matrix!",
			],
			3: [
				"Every fossil in this hall hums when the Caldera wakes. Show the Society that history belongs to the living!",
			],
		},
		"pet_species": "tricerock",
		"pet_name": "Garth's Basaltrike",
		"pet_pos": Vector2(28.0, -14.0),
		"pet_lines": [
			"Guildmaster Garth's Basaltrike stamps a sturdy hoof beside a gleaming ammonite fossil pedestal!",
		],
		"pickup_id": "ochre_guildhouse_dusk_pack",
		"pickup_item": "great_ball",
		"pickup_qty": 2,
		"bookshelf_title": "QUARRY STRATA LEDGER",
		"bookshelf_lines": [
			"Stratum Log #12: 'Ochre Town sits atop a Triassic riverbed—prime ground for Amber Shards and fossilized amber eggs.'",
		],
		"hearth_title": "FOSSIL POLISHING BENCH",
		"hearth_lines": [
			"Warm beeswax and fine basalt sand polish freshly dug fossil specimens until their amber veins shine.",
		],
	},
	"ochrebasin_fossil_appraiser": {
		"theme": "fossil_researcher",
		"title": "FOSSIL APPRAISER'S STUDIO",
		"subtitle": "OCHRE TOWN RELIC GRADING",
		"resident_id": "ochre_appraiser_nadia",
		"resident_name": "Appraiser Nadia",
		"character_role": "relic_appraiser",
		"resident_pos": Vector2(10.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Watch out for that shady fossil peddler outside—he paints river pebbles gold! Real amber always rings warm under my loupe.",
				"Check out Botanist Tala's Berry Stall right beside our oasis pond before heading west to Galvona City!",
			],
			2: [
				"Galvona's skyscrapers are booming, yet collectors still trek back to Ochre Town for genuine Triassic relics.",
			],
			3: [
				"Your Apex Crests shine brighter than any gemstone I've ever appraised—good luck at the Citadel!",
			],
		},
		"pet_species": "ankylith",
		"pet_name": "Nadia's Ankylith",
		"pet_pos": Vector2(-24.0, -12.0),
		"pet_lines": [
			"Appraiser Nadia's Ankylith gently taps a glowing amber core with its armored tail club!",
		],
		"pickup_id": "ochre_appraiser_shard_gift",
		"pickup_item": "super_potion",
		"pickup_qty": 2,
		"bookshelf_title": "RELIC AUTHENTICATION GUIDE",
		"bookshelf_lines": [
			"Rule #1: 'Authentic Fossil Shards emit a steady amber chime—counterfeit quarry pebbles feel ice cold!'",
		],
		"hearth_title": "JEWELER'S LAMP BENCH",
		"hearth_lines": [
			"Precision calipers, magnifying lenses, and amber-oil lamps gleam neatly across Nadia's counter.",
		],
	},
	"ochrebasin_apricorn_smithy": {
		"theme": "obsidian_foundry_smithy",
		"title": "OCHRE TOWN APRICORN SMITHY",
		"subtitle": "CUSTOM POKEBALL FORGE",
		"resident_id": "ochre_smith_kurtis",
		"resident_name": "Artisan Kurtis",
		"character_role": "apricorn_artisan",
		"resident_pos": Vector2(6.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Moved our forge straight from Basalt Haven up to Ochre Town's canyon breeze—much better draft for curing Apricorn Balls!",
				"Heavy Balls, Lure Balls, Fast Balls—and once you reach Bogstilt's Bayou Workshop, you'll unlock even rarer specialty shells!",
			],
			2: [
				"Remember: that giant sleeping Chonk 2.0 over on Route 1's eastern bridge won't budge until you play the Amber Flute!",
			],
			3: [
				"If you ever face a Legendary Bio-Titan, carry plenty of Dusk, Timer, and Ultra Balls from the basin!",
			],
		},
		"pet_species": "kindlony",
		"pet_name": "Kurtis's Forge Kindlony",
		"pet_pos": Vector2(-22.0, -14.0),
		"pet_lines": [
			"Artisan Kurtis's Kindlony puffs gentle ember sparks to keep the Apricorn curing hearth at exact temperature!",
		],
		"pickup_id": "ochre_smithy_apricorn_gift",
		"pickup_item": "heavy_ball",
		"pickup_qty": 2,
		"bookshelf_title": "APRICORN FORGE MANUAL",
		"bookshelf_lines": [
			"Smithing Note: 'Fast Balls excel on speedy raptors, Heavy Balls anchor massive armored titans, and Dusk Balls shine in caves and at night.'",
		],
		"hearth_title": "APRICORN CURING KILN",
		"hearth_lines": [
			"Rows of carved crimson, cobalt, and obsidian Apricorn shells bake gently over glowing volcanic coals.",
		],
	},
	# --- FERNHOLLOW (Cerulean Twin-Bank River & Bike Shop Village) ---
	"fernhollow_player_house": {
		"theme": "botanist_cottage",
		"title": "FERNHOLLOW SCOUT LODGE",
		"subtitle": "RIVERSIDE FAMILY GUEST CABIN",
		"resident_id": "fernhollow_aunt_clara",
		"resident_name": "Aunt Linnea",
		"character_role": "villager_elder_f",
		"resident_pos": Vector2(8.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Oh, welcome to our Fernhollow river cabin! Your Mom sent word from Basalt Haven that you'd be passing through!",
				"Rest on the cot anytime you need a free heal, and don't forget to visit Master Cog's Basalt Wheelworks for your Paleo-Bike!",
			],
			2: [
				"Look how strong your partner's gotten since Basalt Haven! Help yourself to the spare supplies by the wall.",
			],
			3: [
				"No matter how high you climb toward the Caldera, this riverside lodge is always open for you!",
			],
		},
		"pet_species": "ottebble",
		"pet_name": "Linnea's Ottebble",
		"pet_pos": Vector2(-22.0, -14.0),
		"pet_lines": [
			"Aunt Linnea's Ottebble naps beside a bowl of crisp Fernhollow river pebbles!",
		],
		"pickup_id": "fernhollow_lodge_care_pack",
		"pickup_item": "super_potion",
		"pickup_qty": 2,
		"bookshelf_title": "BASALT HAVEN LETTERS",
		"bookshelf_lines": [
			"Postcard from Mom: 'Keep an eye on our rookie Scout when they cross the river bridges in Fernhollow!'",
		],
		"hearth_title": "RIVERSIDE TEA KETTLE",
		"hearth_lines": [
			"Fragrant fern-leaf tea steams quietly above warm river stones.",
		],
	},
	"fernhollow_rival_house": {
		"theme": "trainer_home",
		"title": "RANGER ROWAN'S RIVER LODGE",
		"subtitle": "SCOUT TRAINING CABIN",
		"resident_id": "fernhollow_ranger_rowan",
		"resident_name": "Veteran Ranger Harlen",
		"character_role": "ranger",
		"resident_pos": Vector2(6.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Your rival Rory crashes at this training lodge whenever he passes north from Basalt Haven—he's obsessed with outpacing you!",
				"Try sparring in the Fernhollow Battle Dojo just up the bank before challenging the Canopy Trial.",
			],
			2: [
				"Rory tore through here swearing he'd expose the Preservation Society before anyone else. Keep an eye on him in Galvona!",
			],
			3: [
				"Both you and Rory turned out to be once-in-a-generation trainers. Go claim that Citadel summit!",
			],
		},
		"pet_species": "velorix",
		"pet_name": "Harlen's Velorix",
		"pet_pos": Vector2(-24.0, -14.0),
		"pet_lines": [
			"Harlen's agile Velorix sharpens its talons on a carved cypress training post!",
		],
		"pickup_id": "fernhollow_ranger_lodge_gift",
		"pickup_item": "quick_ball",
		"pickup_qty": 2,
		"bookshelf_title": "RIVER CIRCUIT PLAYBOOK",
		"bookshelf_lines": [
			"Tactics Note: 'Master Cog's Paleo-Bike lets you clear muddy volcanic slopes and amber ramps all across Act 1 & 2!'",
		],
		"hearth_title": "SCOUT CAMP HEARTH",
		"hearth_lines": [
			"Hearty trail rations simmer in an iron kettle beside neatly stacked training charts.",
		],
	},
	"fernhollow_campfire_overlook": {
		"theme": "hearth_bakery",
		"title": "KINDLE CAMPFIRE CABIN",
		"subtitle": "FERNHOLLOW STEW & OVERLOOK",
		"resident_id": "fernhollow_chef_mira",
		"resident_name": "Camp Chef Tova",
		"character_role": "villager_botanist",
		"resident_pos": Vector2(4.0, -26.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Welcome to the Campfire Overlook! Nothing raises a partner's Friendship faster than a hot pot of Amber-Berry Stew!",
				"Use the Move Reminder console on the left if your starter ever needs an earlier technique back.",
			],
			2: [
				"Travelers crossing from Ochre Town toward Caldera Flats always stop here for warm stew and dry boots!",
			],
			3: [
				"Cooking a full-pot Apex Stew before the Epoch Citadel is a Kindle Isles Champion tradition!",
			],
		},
		"pet_species": "sapshell",
		"pet_name": "Tova's Sapshell",
		"pet_pos": Vector2(-26.0, -14.0),
		"pet_lines": [
			"Chef Tova's Sapshell happily sniffs a simmering cauldron of sweet-berry stew!",
		],
		"pickup_id": "fernhollow_campfire_berries",
		"pickup_item": "amber_sitrus_berry",
		"pickup_qty": 3,
		"bookshelf_title": "CAMPFIRE STEW COMPENDIUM",
		"bookshelf_lines": [
			"Chef's Tip: 'High-Friendship partners gain bonus dodge agility and trigger Friendship evolutions cleanly!'",
		],
		"hearth_title": "OVERLOOK STEW CAULDRON",
		"hearth_lines": [
			"Rich golden amber-root broth bubbles merrily, filling the riverside overlook with cozy spice.",
		],
	},
	# --- GALVONA CITY (Saffron / Castelia / Veilstone Skyscraper Metropolis) ---
	"sparkcrag_amber_exchange_tower": {
		"theme": "metropolis_office_tower",
		"title": "AMBER EXCHANGE TOWER",
		"subtitle": "GALVONA FINANCIAL & RELIC FLOOR",
		"resident_id": "sparkcrag_director_hollis",
		"resident_name": "Chief Analyst Hollis",
		"character_role": "relic_appraiser",
		"resident_pos": Vector2(4.0, -30.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"This used to be a fish auction. Stand on the red mat and whisper a price. I can hear it up here.",
				"Last night the Preservation Society bought eight floors across the square. Paid in shards. Every one bore the same little tooth.",
			],
			2: [
				"We sold them light for a clinic. The meter says they draw enough to run a city. Evelyn keeps a second meter in Sky Tower, east of their HQ.",
			],
			3: [
				"I bought the old auction bell back. At noon the fishmongers ring it, and at twelve oh one my Meowth tries to sell it.",
			],
		},
		"pet_species": "meowth",
		"pet_name": "Exchange Meowth",
		"pet_pos": Vector2(28.0, -14.0),
		"pet_lines": [
			"The Exchange Tower's sleek Meowth taps a gleaming golden coin against the amber ticker desk!",
		],
		"pickup_id": "sparkcrag_exchange_bonus",
		"pickup_item": "hyper_potion",
		"pickup_qty": 2,
		"bookshelf_title": "KINDLE ISLES TRADE LEDGER",
		"bookshelf_lines": [
			"Market Report: 'Galvona Guildhall on South Avenue offers Move Tutoring, Nature Mints & Name Rating for competitive teams!'",
		],
		"hearth_title": "AMBER TICKER CONSOLE",
		"hearth_lines": [
			"A receipt is stuck under the ticker. Eight floors. One clinic. The buyer signed with a three-toed stamp.",
		],
	},
	"sparkcrag_stormglass_tower_ne": {
		"theme": "metropolis_office_tower",
		"title": "STORM-GLASS SKY TOWER",
		"subtitle": "METROPOLIS OBSERVATION DECK",
		"resident_id": "sparkcrag_sky_architect",
		"resident_name": "Architect Evelyn",
		"character_role": "aurora",
		"resident_pos": Vector2(8.0, -28.0),
		"resident_facing": Vector2.LEFT,
		"dialogue_by_act": {
			1: [
				"The wind used to make this floor sway. I copied the ribs of a fossil fish. Now my tea stays in its cup.",
				"See the dark tower next door? The Society asked me for a floor with no windows. Then they asked for seven more.",
			],
			2: [
				"Three dips in the power, all a heartbeat apart. Hollis has the bills at the Exchange, west of the arena.",
				"Briggs signed for the new relay. Dr. Florence March sent it straight to the Society headquarters next door.",
			],
			3: [
				"Tonight I'm turning off our beacon for a minute. Watch the ridge. The Pteravolt have their own lights.",
			],
		},
		"pet_species": "pteravolt",
		"pet_name": "Evelyn's Pteravolt",
		"pet_pos": Vector2(-22.0, -14.0),
		"pet_lines": [
			"Architect Evelyn's Pteravolt perches by the panoramic tower glass, watching bronze wind-wheels spin below!",
		],
		"pickup_id": "sparkcrag_skytower_gift",
		"pickup_item": "ultra_ball",
		"pickup_qty": 2,
		"bookshelf_title": "METROPOLIS BLUEPRINTS",
		"bookshelf_lines": [
			"Urban Plan: 'Galvona City links Route 1 to the south, Caldera Flats to the east, and Kilnwick to the north.'",
		],
		"hearth_title": "WEATHER TELEMETRY DESK",
		"hearth_lines": [
			"A strip of paper curls out of the recorder. Three black spikes line up with a note in pencil. ‘Check the Exchange meter.’",
		],
	},
	"sparkcrag_condo_tower_sw": {
		"theme": "trainer_home",
		"title": "GALVONA TRAINER CONDOMINIUMS",
		"subtitle": "DOWNTOWN RESIDENT LOUNGE",
		"resident_id": "sparkcrag_condo_ace",
		"resident_name": "Ace Breeder Juno",
		"character_role": "villager_lass",
		"resident_pos": Vector2(6.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"We put the cheap flats over the rail line. Nobody slept until Eevee started humming along with the trains.",
				"If your partner forgets a trick, try the desk on the left. For new tricks, visit the Guildhall east of here.",
			],
			2: [
				"Eevee woke me up scratching at the wall. Three taps. Then the lights on the Society tower went red.",
			],
			3: [
				"I took down the rent sign. The first floor's a bunk room now. Everybody deserves a soft place to land after a tough match.",
			],
		},
		"pet_species": "eevee",
		"pet_name": "Juno's Condo Eevee",
		"pet_pos": Vector2(-24.0, -14.0),
		"pet_lines": [
			"Juno's fluffy Eevee curls comfortably on the crimson condo rug, wagging its tail at your squad!",
		],
		"pickup_id": "sparkcrag_condo_gift",
		"pickup_item": "revive",
		"pickup_qty": 2,
		"bookshelf_title": "METROPOLIS TRAINER ALMANAC",
		"bookshelf_lines": [
			"League Trivia: 'Galvona's Arena hosts Triassic Circuit challenges, while Warden Winnie's full Hydro-Volt Trial sits on the north bank in Fernhollow!'",
		],
		"hearth_title": "LOUNGE ESPRESSO BAR",
		"hearth_lines": [
			"Warm roasted amber-bean coffee fills the downtown resident lounge with a lively aroma.",
		],
	},
	"sparkcrag_wind_wheel_generator": {
		"theme": "obsidian_foundry_smithy",
		"title": "WIND-WHEEL GENERATOR STATION",
		"subtitle": "GALVONA STORM-GRID TURBINE",
		"resident_id": "sparkcrag_chief_engineer",
		"resident_name": "Chief Engineer Orson",
		"character_role": "paleo_tech_guy",
		"resident_pos": Vector2(4.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Hear that steady hum? Our giant bronze wind-wheels convert mountain updrafts into clean power for all of Galvona City!",
				"Lately our voltage needles keep spiking toward Preservation Society HQ—someone's siphoning municipal current!",
			],
			2: [
				"Electric- and Steel-types thrive around our turbines. Watch out if you run into a wild Rotom hiding in old appliances!",
			],
			3: [
				"With the Society's siphon disconnected, our turbines are running smoother than they have in twenty years!",
			],
		},
		"pet_species": "magnemite",
		"pet_name": "Turbine Magnemite",
		"pet_pos": Vector2(26.0, -14.0),
		"pet_lines": [
			"A humming Magnemite hovers beside the copper coils, syncing its magnets to the generator's rhythm!",
		],
		"pickup_id": "sparkcrag_turbine_gift",
		"pickup_item": "thunder_stone",
		"pickup_qty": 1,
		"bookshelf_title": "STORM-GRID SCHEMATICS",
		"bookshelf_lines": [
			"Grid Note: 'Thunder Stones and Evolution Relics resonate powerfully near Galvona's wind turbines.'",
		],
		"hearth_title": "COPPER DYNAMO FURNACE",
		"hearth_lines": [
			"Polished brass flywheels spin silently behind storm-glass safety shields.",
		],
	},
	# --- CENTRAL STATION (Nimbasa / Mauville Twin-Canal Skyrail Metropolis) ---
	"amberlink_skyrail_tower_nw": {
		"theme": "metropolis_office_tower",
		"title": "AMBERLINK SKYRAIL CONTROL",
		"subtitle": "TWIN-CANAL TRANSIT TOWER",
		"resident_id": "amberlink_dispatcher_ren",
		"resident_name": "Skyrail Dispatcher Ren",
		"character_role": "guild_clerk",
		"resident_pos": Vector2(6.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Welcome to Amberlink Skyrail Control! Our twin cyan canals cool the mag-lev conduits linking Caldera Flats to Canopy Basin!",
			],
			2: [
				"Professor von Valencius just stopped by our telemetry floor looking grim—talk to him by the Central Conduit Plaza!",
				"Don't miss The Amber Arcade on West Canal Island when you need a break from Society chases!",
			],
			3: [
				"All Jurassic Skyrail lines are clear and green! Next stop: the Cretaceous Highlands and Epoch Citadel!",
			],
		},
		"pet_species": "rotom",
		"pet_name": "Dispatch Rotom",
		"pet_pos": Vector2(-22.0, -14.0),
		"pet_lines": [
			"A cheerful plasma Rotom zips across the skyrail route board, blinking green departure lights!",
		],
		"pickup_id": "amberlink_skyrail_gift",
		"pickup_item": "hyper_potion",
		"pickup_qty": 2,
		"bookshelf_title": "SKYRAIL TIMETABLE",
		"bookshelf_lines": [
			"Transit Bulletin: 'Cross the West Canal bridges for The Amber Arcade, Med-Bay & Mart; East Pier hosts the Conduit Ferry!'",
		],
		"hearth_title": "CONDUIT ROUTING CONSOLE",
		"hearth_lines": [
			"Glowing cyan transit lines map every bridge and ferry stop across the Jurassic Basin.",
		],
	},
	"amberlink_amber_tower_ne": {
		"theme": "metropolis_office_tower",
		"title": "AMBERLINK BROADCAST TOWER",
		"subtitle": "PALEO-GRID MEDIA & PRIZE BUREAU",
		"resident_id": "amberlink_producer_celia",
		"resident_name": "Producer Celia",
		"character_role": "arcade_host",
		"resident_pos": Vector2(8.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Live from Amberlink Broadcast Tower! We beam PB Ranked battle replays and Amber Arcade jackpots across every town!",
			],
			2: [
				"Our signal caught encrypted Preservation Society transmissions heading north into Fernwood Canopy—be careful up there!",
			],
			3: [
				"Once you challenge the Epoch Council, every monitor in Galvona and Amberlink will broadcast your match live!",
			],
		},
		"pet_species": "amberglow",
		"pet_name": "Studio Amberglow",
		"pet_pos": Vector2(26.0, -14.0),
		"pet_lines": [
			"Producer Celia's Amberglow illuminates the broadcast studio with a crisp, warm golden glow!",
		],
		"pickup_id": "amberlink_broadcast_gift",
		"pickup_item": "ultra_ball",
		"pickup_qty": 2,
		"bookshelf_title": "BROADCAST ARCHIVE",
		"bookshelf_lines": [
			"Feature Story: 'Win tokens inside The Amber Arcade on West Canal Island to claim rare TMs and Held Relics!'",
		],
		"hearth_title": "TRANSMITTER ARRAY",
		"hearth_lines": [
			"Warm vacuum tubes hum steadily, broadcasting music and trainer bulletins across the Isles.",
		],
	},
	# --- KILNWICK (Lavaridge Volcanic Hot-Spring & Magma-Moat Forge Town) ---
	"ashcradle_ember_smith": {
		"theme": "obsidian_foundry_smithy",
		"title": "EMBER SMITH'S VOLCANIC FORGE",
		"subtitle": "KILNWICK MOVE-FORGE & SMITHY",
		"resident_id": "ashcradle_master_vulcan",
		"resident_name": "Ember Smith Vulcan",
		"character_role": "flint",
		"resident_pos": Vector2(4.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Mind the sparks! We temper our volcanic anvils right over Kilnwick's magma moat—best forge-heat in the Triassic!",
				"Use the Move Reminder console on the left to re-forge any forgotten technique before facing Warden Hector's Caldera Arena!",
			],
			2: [
				"Defeating Warden Hector earns the Thermal Skimmer—and clears the northern road up toward Bogstilt's marsh boardwalks!",
			],
			3: [
				"Even the Preservation Society couldn't quench Kilnwick's hearth fires. Hammer their Project K-Pg flat!",
			],
		},
		"pet_species": "pyrodon",
		"pet_name": "Vulcan's Pyrodon",
		"pet_pos": Vector2(-24.0, -14.0),
		"pet_lines": [
			"Ember Smith Vulcan's Pyrodon exhales a focused ribbon of amber flame into the forge hood!",
		],
		"pickup_id": "ashcradle_forge_fire_stone",
		"pickup_item": "fire_stone",
		"pickup_qty": 1,
		"bookshelf_title": "VOLCANIC METALLURGY",
		"bookshelf_lines": [
			"Forge Secret: 'Fire Stones and Charcoal Relics reach peak resonance in volcanic caldera air.'",
		],
		"hearth_title": "MAGMA QUENCHING FORGE",
		"hearth_lines": [
			"White-hot volcanic coals crackle beneath hammered basalt ingots and gleaming bronze tongs.",
		],
	},
	"ashcradle_cottage_west": {
		"theme": "hearth_bakery",
		"title": "KILNWICK HOT-SPRING BATHHOUSE",
		"subtitle": "GEOTHERMAL MINERAL SPA",
		"resident_id": "ashcradle_spa_keeper_hina",
		"resident_name": "Bathhouse Keeper Hina",
		"character_role": "villager_elder_f",
		"resident_pos": Vector2(8.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Ah, welcome to Kilnwick's geothermal bathhouse! Just like old Lavaridge, our mineral steam soothes every bruise after a volcano trek!",
				"Our Hot-Spring Med-Bay sits right up the west terrace—step in anytime for a free soak and party heal!",
			],
			2: [
				"Notice the volcanic ash clearing up? Ever since you calmed Ignisaur Prime, our mineral springs run crystal clear!",
			],
			3: [
				"Take a moment by the warm hearth before climbing toward Camp Cretacea through the high pass.",
			],
		},
		"pet_species": "torkoal",
		"pet_name": "Bathhouse Torkoal",
		"pet_pos": Vector2(26.0, -14.0),
		"pet_lines": [
			"A serene Torkoal puffs wispy white mineral steam beside the bathhouse hearth!",
		],
		"pickup_id": "ashcradle_bathhouse_gift",
		"pickup_item": "full_heal",
		"pickup_qty": 2,
		"bookshelf_title": "HOT-SPRING WELLNESS GUIDE",
		"bookshelf_lines": [
			"Spa Note: 'Volcanic mineral baths wash away Burn, Poison, and Paralysis—keep Full Heals packed for Caldera Arena!'",
		],
		"hearth_title": "GEOTHERMAL STEAM BASIN",
		"hearth_lines": [
			"Silky turquoise hot-spring water steams gently inside a carved basalt soaking basin.",
		],
	},
	"ashcradle_cottage_east": {
		"theme": "fossil_researcher",
		"title": "CALDERA SEISMOLOGY CABIN",
		"subtitle": "VOLCANIC FAULT MONITOR",
		"resident_id": "ashcradle_seismologist_dev",
		"resident_name": "Seismologist Dev",
		"character_role": "lab_assistant_m",
		"resident_pos": Vector2(4.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"My seismographs track every tremor between Galvona, Kilnwick, and the Great Caldera!",
				"Something artificial is tapping into the deep magma veins—Society hardware, if I had to bet my tenure.",
			],
			2: [
				"The west ridge trail also links all the way up to Camp Cretacea once you've earned late-game clearance!",
			],
			3: [
				"The tremors finally stabilized! Your work against the Society saved the entire volcanic ring.",
			],
		},
		"pet_species": "slugma",
		"pet_name": "Dev's Slugma",
		"pet_pos": Vector2(-22.0, -14.0),
		"pet_lines": [
			"A warm Slugma slithers happily atop a carved basalt slab, keeping Dev's parchment charts dry!",
		],
		"pickup_id": "ashcradle_seismo_gift",
		"pickup_item": "hyper_potion",
		"pickup_qty": 2,
		"bookshelf_title": "VOLCANIC RING CHARTS",
		"bookshelf_lines": [
			"Fault Map: 'Kilnwick bridges Galvona City to the south and Bogstilt's Jurassic bayou to the north.'",
		],
		"hearth_title": "SEISMOGRAPH DRUM",
		"hearth_lines": [
			"Brass styluses trace gentle amber ink lines across rotating parchment cylinders.",
		],
	},
	# --- BOGSTILT (Pacifidlog / Pastoria Flooded Cypress Bayou Stilt Village) ---
	"bogstilt_herbalist_hut": {
		"theme": "botanist_cottage",
		"title": "BOGSTILT BAYOU APOTHECARY",
		"subtitle": "MARSH HERB & ANTIDOTE HUT",
		"resident_id": "bogstilt_herbalist_maren",
		"resident_name": "Apothecary Maren",
		"character_role": "villager_botanist",
		"resident_pos": Vector2(6.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Mind your step on the cypress stilts! I brew bitter-sweet marsh tonics right here above the bayou!",
			],
			2: [
				"Warden Agatha's Mire Arena on the north pier specializes in tricky Water and Poison tactics—stock up on Antidotes and Pecha Berries!",
				"Don't miss the Bogstilt Apricorn Workshop up on the northeast stilt island!",
			],
			3: [
				"Even the fireflies over the bayou dance calmer since you pushed back the Society's siphon crews!",
			],
		},
		"pet_species": "sapshell",
		"pet_name": "Maren's Sapshell",
		"pet_pos": Vector2(26.0, -14.0),
		"pet_lines": [
			"Apothecary Maren's Sapshell lounges beside hanging bundles of glowing marsh-mint!",
		],
		"pickup_id": "bogstilt_herbalist_gift",
		"pickup_item": "antidote",
		"pickup_qty": 3,
		"bookshelf_title": "BAYOU HERBALISM",
		"bookshelf_lines": [
			"Apothecary Tip: 'Cinder-Pecha Berries cure Poison instantly mid-combat so Warden Agatha's toxic traps can't stall your team!'",
		],
		"hearth_title": "HERBAL DISTILLERY POT",
		"hearth_lines": [
			"Sweet-smelling marsh blossoms and cypress sap steep over a gentle lantern flame.",
		],
	},
	"bogstilt_stilt_west": {
		"theme": "fisherman_cottage",
		"title": "BAYOU ANGLER'S STILT-CABIN",
		"subtitle": "WEST BOARDWALK FISHERY",
		"resident_id": "bogstilt_angler_tuck",
		"resident_name": "Bayou Angler Tuck",
		"character_role": "reef_diver",
		"resident_pos": Vector2(8.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Best part of living on wooden stilts? You can drop a fishing line straight off the front porch!",
			],
			2: [
				"Clear Warden Agatha's Mire Arena and you'll have the skill to ride warm sea currents east toward Whitecap Village and Port Nautilus!",
			],
			3: [
				"Caught sight of an Enhydrug raft gliding right under our boardwalk at dawn—good omen for a Champion!",
			],
		},
		"pet_species": "lutrickle",
		"pet_name": "Tuck's Lutrickle",
		"pet_pos": Vector2(-22.0, -14.0),
		"pet_lines": [
			"Angler Tuck's Lutrickle offers you a smooth, river-polished amber pebble with a delighted squeak!",
		],
		"pickup_id": "bogstilt_angler_gift",
		"pickup_item": "net_ball",
		"pickup_qty": 2,
		"bookshelf_title": "BAYOU FISHING LOG",
		"bookshelf_lines": [
			"Angler's Log: 'Ottebble, Lutrickle, and rare Water/Poison swimmers gather beneath Bogstilt's cypress roots!'",
		],
		"hearth_title": "BAYOU GUMBO POT",
		"hearth_lines": [
			"Spicy bayou root-stew simmers warmly as water laps softly against the cypress pilings below.",
		],
	},
	"bogstilt_stilt_center": {
		"theme": "hearth_bakery",
		"title": "LANTERN-MAKER'S STILT HOME",
		"subtitle": "CENTRAL BAYOU DECK",
		"resident_id": "bogstilt_lantern_maker",
		"resident_name": "Lantern-Maker Sula",
		"character_role": "villager_elder_f",
		"resident_pos": Vector2(4.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Every amber lantern along Bogstilt's six stilt islands is hand-carved right in this cozy little cabin!",
			],
			2: [
				"Our fireflies follow the amber glow so travelers never slip off the Z-shaped boardwalks after sunset.",
			],
			3: [
				"We'll light every lantern on the bayou the night you win the Apex League!",
			],
		},
		"pet_species": "amberglow",
		"pet_name": "Sula's Amberglow",
		"pet_pos": Vector2(26.0, -14.0),
		"pet_lines": [
			"Lantern-Maker Sula's Amberglow hovers playfully beside freshly carved cypress lantern frames!",
		],
		"pickup_id": "bogstilt_lantern_gift",
		"pickup_item": "dusk_ball",
		"pickup_qty": 2,
		"bookshelf_title": "CYPRESS STILT CHRONICLE",
		"bookshelf_lines": [
			"Village Lore: 'Built like old Pacifidlog Town, Bogstilt floats gracefully above Jurassic floodwaters.'",
		],
		"hearth_title": "BEESWAX LANTERN HEARTH",
		"hearth_lines": [
			"Golden amber resin melts gently in a copper ladle to glaze weatherproof storm lanterns.",
		],
	},
	"bogstilt_stilt_east": {
		"theme": "cartographer_studio",
		"title": "MARSH RANGER'S WATCHHOUSE",
		"subtitle": "EAST MIREWATCH APPROACH",
		"resident_id": "bogstilt_ranger_kipp",
		"resident_name": "Marsh Ranger Kipp",
		"character_role": "ranger",
		"resident_pos": Vector2(6.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Follow the east boardwalk past the Herbalist Pier and you'll hit Mirewatch Rest Cabin on the way to Whitecap Village!",
			],
			2: [
				"We track Jurassic storm fronts from this watchhouse—stop by Mirewatch Cabin to rest free midway up the mountain.",
			],
			3: [
				"All trails between Bogstilt, Whitecap Village, and Port Nautilus are safe and patrolled, Sovereign!",
			],
		},
		"pet_species": "yanma",
		"pet_name": "Kipp's Yanma",
		"pet_pos": Vector2(-22.0, -14.0),
		"pet_lines": [
			"Ranger Kipp's Yanma hovers briskly above the marsh map table, wings buzzing softly!",
		],
		"pickup_id": "bogstilt_ranger_gift",
		"pickup_item": "hyper_potion",
		"pickup_qty": 2,
		"bookshelf_title": "JURASSIC TRAIL CHARTS",
		"bookshelf_lines": [
			"Route Tip: 'East leads through Mirewatch Rest Cabin to Whitecap Village's alpine lake; south returns to Kilnwick.'",
		],
		"hearth_title": "TRAIL WATCH KETTLE",
		"hearth_lines": [
			"Spiced cedar tea warms the watchhouse against damp evening marsh mist.",
		],
	},
	# --- WHITECAP VILLAGE (Snowpoint / Snowbelle Alpine Frozen-Lake Village) ---
	"frosthearth_council_outpost": {
		"theme": "dragon_citadel_keep",
		"title": "CIRCUIT COUNCIL ALPINE OUTPOST",
		"subtitle": "WHITECAP VILLAGE CREST REGISTRY",
		"resident_id": "frosthearth_envoy_varga",
		"resident_name": "Council Envoy Varga",
		"character_role": "lab_assistant_m",
		"resident_pos": Vector2(4.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"This northern outpost monitors every Challenger climbing the Alpine Circuit toward Cycadia and Pteros Peak.",
			],
			2: [
				"Defeat Warden Ingrid inside our northeast Glacier Arena to earn the Glacier Emblem and Cliff Claw mountain clearance!",
				"East leads down the coastal pass to Port Nautilus; south leads via Canopy Rest Cabin toward Cycadia.",
			],
			3: [
				"Grand Warden Ernest himself has already logged your Crests at the Epoch Citadel. Press onward!",
			],
		},
		"pet_species": "cryodon",
		"pet_name": "Outpost Cryodon",
		"pet_pos": Vector2(26.0, -14.0),
		"pet_lines": [
			"The Council Outpost's frosty Cryodon chills the air with a regal glint in its ice-blue eyes!",
		],
		"pickup_id": "frosthearth_council_gift",
		"pickup_item": "max_potion",
		"pickup_qty": 2,
		"bookshelf_title": "CIRCUIT COUNCIL CHARTER",
		"bookshelf_lines": [
			"Council Seal: 'Eight Apex Crests grant passage beyond Camp Cretacea into the Steamworks and the Epoch Citadel.'",
		],
		"hearth_title": "COUNCIL SEAL BRAZIER",
		"hearth_lines": [
			"A crisp amber-and-gold brazier warms the alpine stone hall without melting its frost crystal trim.",
		],
	},
	"frosthearth_longhouse_w": {
		"theme": "nordic_longhouse",
		"title": "MOUNTAINEER'S HEARTH LODGE",
		"subtitle": "WHITECAP VILLAGE WEST LONGHOUSE",
		"resident_id": "frosthearth_climber_bjorn",
		"resident_name": "Mountaineer Bjorn",
		"character_role": "scout_male",
		"resident_pos": Vector2(6.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Nothing beats stepping out of Whitecap Village's blizzard right into a timber longhouse!",
			],
			2: [
				"Warden Ingrid's Ice/Steel Cryodon hits like an avalanche—bring Fire or Fighting coverage to crack its armor!",
			],
			3: [
				"With Obsidian Cliff Claws strapped on, even Pteros Peak's sheer basalt cliffs can't slow you down!",
			],
		},
		"pet_species": "snorunt",
		"pet_name": "Bjorn's Snorunt",
		"pet_pos": Vector2(-24.0, -14.0),
		"pet_lines": [
			"Bjorn's Snorunt shivers happily on the woven hearth rug, crunching a frosted Oran Berry!",
		],
		"pickup_id": "frosthearth_west_gift",
		"pickup_item": "ice_stone",
		"pickup_qty": 1,
		"bookshelf_title": "ALPINE CLIMBING LOG",
		"bookshelf_lines": [
			"Climbing Note: 'Whitecap Village's circular ring road keeps travelers sheltered around the central Alpine Bonfire.'",
		],
		"hearth_title": "LONGHOUSE HEARTH PIT",
		"hearth_lines": [
			"Crackling pine logs cast warm amber light across frost-kissed windowpanes.",
		],
	},
	"frosthearth_longhouse_c": {
		"theme": "nordic_longhouse",
		"title": "GLACIER SCULPTOR'S LONGHOUSE",
		"subtitle": "WHITECAP VILLAGE EAST RING",
		"resident_id": "frosthearth_sculptor_freya",
		"resident_name": "Ice Sculptor Freya",
		"character_role": "aurora",
		"resident_pos": Vector2(8.0, -28.0),
		"resident_facing": Vector2.LEFT,
		"dialogue_by_act": {
			1: [
				"I carve miniature dinosaur statues out of clear lake ice from our northwest glacier!",
			],
			2: [
				"Rumor says an ancient Dragon of Boundary Ice sleeps inside the Permafrost Chasm right beside our frozen lake...",
			],
			3: [
				"Once you become Epoch Champion, I'll sculpt your whole championship team in crystalline glacier ice!",
			],
		},
		"pet_species": "glaceon",
		"pet_name": "Freya's Glaceon",
		"pet_pos": Vector2(-22.0, -14.0),
		"pet_lines": [
			"Freya's graceful Glaceon breathes delicate diamond-dust crystals that sparkle in the hearthlight!",
		],
		"pickup_id": "frosthearth_sculptor_gift",
		"pickup_item": "ultra_ball",
		"pickup_qty": 2,
		"bookshelf_title": "PERMAFROST LEGENDS",
		"bookshelf_lines": [
			"Alpine Myth: 'When the Cryo Shard resonates by Whitecap Village's frozen lake, the Permafrost Chasm opens to worthy trainers.'",
		],
		"hearth_title": "SCULPTOR'S BRAZIER",
		"hearth_lines": [
			"Warm cedar-smoke drifts gently while fine chisels gleam beside crystal study sketches.",
		],
	},
	"frosthearth_longhouse_e": {
		"theme": "nordic_longhouse",
		"title": "ELDER SKALDS' LONGHOUSE",
		"subtitle": "WHITECAP VILLAGE SOUTH RING",
		"resident_id": "frosthearth_skald_tor",
		"resident_name": "Elder Skald Tor",
		"character_role": "campfire_lorekeeper",
		"resident_pos": Vector2(4.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Sit by the fire, young traveler. Here in Whitecap Village we remember the songs of Snowpoint and the Three Ancient Fossils.",
			],
			2: [
				"Ignition warms the stone, Conduit threads the sky, and Extinction reminds every era to cherish its brief flame.",
			],
			3: [
				"The bards of Whitecap Village already sing of the Scout from Basalt Haven who stood unshaken against Project K-Pg!",
			],
		},
		"pet_species": "lapras",
		"pet_name": "Skald's Lapras",
		"pet_pos": Vector2(26.0, -14.0),
		"pet_lines": [
			"A gentle Lapras hums a soft, melodic northern lullaby from its warm indoor water-mat!",
		],
		"pickup_id": "frosthearth_skald_gift",
		"pickup_item": "full_restore",
		"pickup_qty": 1,
		"bookshelf_title": "SAGAS OF THE KINDLE ISLES",
		"bookshelf_lines": [
			"Elder Verse: 'Never rush the winter summit without Full Restores and a balanced six-partner squad.'",
		],
		"hearth_title": "SKALD'S FEAST HEARTH",
		"hearth_lines": [
			"Spiced alpine berry cider warms above glowing hearth stones.",
		],
	},
	# --- PORT NAUTILUS (Slateport / Olivine Coastal Harbor, Museum & Lighthouse City) ---
	"tideglass_maritime_museum": {
		"theme": "maritime_museum_hall",
		"title": "NAUTILUS MARITIME MUSEUM",
		"subtitle": "OCEANIC & FOSSIL TROPHY HALL",
		"resident_id": "tideglass_curator_stern",
		"resident_name": "Curator Pelagius",
		"character_role": "relic_appraiser",
		"resident_pos": Vector2(6.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Welcome to Port Nautilus's Maritime & Trophy Museum! Just like Slateport's Oceanic Hall, we preserve ancient reef fossils and nautical relics!",
			],
			2: [
				"Our northern Coastal Stone Lighthouse has guided ships safely past the Reef Arena cliffs for three centuries!",
				"Defeat Warden Marina at Reef Arena to claim the Conduit Grapple and Reef Emblem!",
			],
			3: [
				"We've reserved the center glass pedestal for a replica of your Epoch Champion Championship Crest!",
			],
		},
		"pet_species": "nautilore",
		"pet_name": "Museum Nautilore",
		"pet_pos": Vector2(-24.0, -14.0),
		"pet_lines": [
			"A radiant Nautilore floats calmly beside the illuminated reef-fossil display case!",
		],
		"pickup_id": "tideglass_museum_water_stone",
		"pickup_item": "water_stone",
		"pickup_qty": 1,
		"bookshelf_title": "MARITIME ARCHIVE",
		"bookshelf_lines": [
			"Exhibit Plaque: 'Deep beneath Nautilus Bay lies the Abyssal Sea-Cave—said to resonate with the Abyssal Tide Orb!'",
		],
		"hearth_title": "NAUTICAL COMPASS PEDESTAL",
		"hearth_lines": [
			"A gleaming antique brass ship's binnacle points true north toward the Coastal Lighthouse.",
		],
	},
	"tideglass_ferry_dock": {
		"theme": "fisherman_cottage",
		"title": "NAUTILUS HARBOR FERRY TERMINAL",
		"subtitle": "BASALT HAVEN EXPRESS QUAY",
		"resident_id": "tideglass_harbormaster",
		"resident_name": "Harbormaster Brine",
		"character_role": "reef_diver",
		"resident_pos": Vector2(8.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Ahoy, Scout! Our Nautilus Express sails straight down the coast to Basalt Haven whenever the tide's right!",
			],
			2: [
				"Stock up on Dive Balls at Harbor Mart just up the quay, or train in our West Terrace Battle Dojo before facing Warden Marina!",
			],
			3: [
				"Post-Championship charters also run straight out to Splice Port in the Fusion Archipelago—fair winds, Champion!",
			],
		},
		"pet_species": "finnyx",
		"pet_name": "Harbor Finnyx",
		"pet_pos": Vector2(-22.0, -14.0),
		"pet_lines": [
			"The Harbor Terminal's cheerful Finnyx salutes with a playful splash of sea-mist!",
		],
		"pickup_id": "tideglass_ferry_dive_balls",
		"pickup_item": "dive_ball",
		"pickup_qty": 3,
		"bookshelf_title": "HARBOR SAILING SCHEDULES",
		"bookshelf_lines": [
			"Ferry Board: 'Basalt Haven Express — Hourly | Fusion Archipelago Charter (Post-Champion) — Open Boarding!'",
		],
		"hearth_title": "HARBORMASTER'S GALLEY",
		"hearth_lines": [
			"Salty sea-breeze chowder and hot ginger tea wait for sailors stepping off the wooden pier.",
		],
	},
	# --- CYCADIA (Fortree City Elevated Canopy Skybridge Village) ---
	"cycad_treehouse_west": {
		"theme": "canopy_treehouse",
		"title": "CANOPY GLIDER'S TREEHOUSE",
		"subtitle": "WEST BRANCH PLATFORM",
		"resident_id": "cycad_glider_sylvie",
		"resident_name": "Sky-Glider Sylvie",
		"character_role": "scout_female",
		"resident_pos": Vector2(6.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Feels just like living in Fortree City's treetops, doesn't it? Every floorboard here rests in living giant cycad limbs!",
			],
			2: [
				"Watch out for Warden Basil up on the northeast Canopy Arena—his verdant team heals fast unless you press with Fire, Ice, or Flying!",
			],
			3: [
				"From this high up, we watched the amber lightning break over Stormcrest—you really pulled it off!",
			],
		},
		"pet_species": "cycadwing",
		"pet_name": "Sylvie's Frondart",
		"pet_pos": Vector2(26.0, -14.0),
		"pet_lines": [
			"Sylvie's Frondart stretches its emerald leaf-wings happily near the sunlit canopy window!",
		],
		"pickup_id": "cycad_west_leaf_stone",
		"pickup_item": "leaf_stone",
		"pickup_qty": 1,
		"bookshelf_title": "CANOPY GLIDING GUIDE",
		"bookshelf_lines": [
			"Treetop Tip: 'The diagonal NW skybridge climbs straight to the Fuse Crucible Observatory; south descends to Pteros Peak!'",
		],
		"hearth_title": "AMBER-SAP TEA HEARTH",
		"hearth_lines": [
			"Warm canopy-blossom tea steams inside a carved bamboo kettle.",
		],
	},
	"cycad_treehouse_center": {
		"theme": "canopy_treehouse",
		"title": "AMBER SPLICER'S TREEHOUSE",
		"subtitle": "MOTHER-CYCAD SOUTH BRANCH",
		"resident_id": "cycad_splicer_orlo",
		"resident_name": "Resonance Scholar Eamon",
		"character_role": "splicer_geek",
		"resident_pos": Vector2(4.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Did you know Cycadia's NW Fuse Crucible Lab lets you preview both A/B and B/A fusion combinations cleanly?",
			],
			2: [
				"Pick up DNA Reversers from our East Relic Trader deck whenever you want to flip a fused creature's Head & Body stats!",
			],
			3: [
				"Unlike March's forced Tri-Splicer, true Amber Resonance only succeeds when both partners trust their Trainer!",
			],
		},
		"pet_species": "nectaraptor",
		"pet_name": "Eamon's Nectaraptor",
		"pet_pos": Vector2(-24.0, -14.0),
		"pet_lines": [
			"Scholar Eamon's Nectaraptor clicks its amber crest proudly beside hanging canopy vines!",
		],
		"pickup_id": "cycad_center_splicer_gift",
		"pickup_item": "ultra_ball",
		"pickup_qty": 2,
		"bookshelf_title": "HARMONIC SPLICING NOTES",
		"bookshelf_lines": [
			"Research Entry: 'Head species sets Special stats & primary type; Body species sets Physical stats & secondary type!'",
		],
		"hearth_title": "RESIN INFUSION HEARTH",
		"hearth_lines": [
			"Fragrant golden tree-sap simmers gently, lighting the treehouse in honeyed amber tones.",
		],
	},
	"cycad_treehouse_east": {
		"theme": "canopy_treehouse",
		"title": "CANOPY WEAVER'S TREEHOUSE",
		"subtitle": "EAST SUSPENDED BRANCH",
		"resident_id": "cycad_weaver_yuna",
		"resident_name": "Canopy Weaver Yuna",
		"character_role": "villager_botanist",
		"resident_pos": Vector2(8.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"We braid every rope bridge in Cycadia from resilient giant-cycad fibers—strong enough to hold a stomping Tyrantrum!",
			],
			2: [
				"Head south across the timber trunkway when you're ready for Pteros Peak's Dragon Citadel and Trial VIII!",
			],
			3: [
				"May the canopy breeze stay at your back all the way into the Caldera Championship!",
			],
		},
		"pet_species": "tropius",
		"pet_name": "Yuna's Tropius",
		"pet_pos": Vector2(-22.0, -14.0),
		"pet_lines": [
			"Weaver Yuna's gentle Tropius rustles its broad fronds, filling the treehouse with sweet fruit scent!",
		],
		"pickup_id": "cycad_east_gift",
		"pickup_item": "hyper_potion",
		"pickup_qty": 2,
		"bookshelf_title": "SKYBRIDGE WEAVING LORE",
		"bookshelf_lines": [
			"Artisan Note: 'Mother-Cycad at the center of town has sheltered Kindle Isles scouts for over a thousand years.'",
		],
		"hearth_title": "WOVEN HERB HEARTH",
		"hearth_lines": [
			"Dried fern fronds and sweet canopy berries scent the cozy treetop loft.",
		],
	},
	# --- PTEROS PEAK (Blackthorn / Opelucid Fortified Dragon-Cliff Citadel) ---
	"drakeperch_citadel_c": {
		"theme": "dragon_citadel_keep",
		"title": "DRAGON-CLAN LORE HALL",
		"subtitle": "PTEROS PEAK SOVEREIGN WARD",
		"resident_id": "drakeperch_elder_draco",
		"resident_name": "Dragon Elder Cassian",
		"character_role": "campfire_lorekeeper",
		"resident_pos": Vector2(4.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Pteros Peak is the Blackthorn and Opelucid of the Kindle Isles—only trainers who conquer seven Trials stand before Warden Ramona!",
			],
			2: [
				"Warden Ramona commands Apex Dragon and Steel titans inside our NW Keep. Ice, Fighting, and Ground moves break her shield!",
			],
			3: [
				"Beyond the colossal Fossil Ribcage Arch sits both the Apex Battle Colosseum and the Sky-Spine Pillar of the Emerald Sky Dragon!",
			],
		},
		"pet_species": "tyrantrum",
		"pet_name": "Elder's Tyrantrum",
		"pet_pos": Vector2(26.0, -14.0),
		"pet_lines": [
			"Dragon Elder Cassian's regal Tyrantrum lowers its crowned snout in silent respect to your party!",
		],
		"pickup_id": "drakeperch_clan_gift",
		"pickup_item": "full_restore",
		"pickup_qty": 2,
		"bookshelf_title": "CHRONICLES OF PTEROS PEAK",
		"bookshelf_lines": [
			"Dragon Codex: 'Clear Trial VIII under Warden Ramona to open the western skybridge to Camp Cretacea and Steamworks.'",
		],
		"hearth_title": "SOVEREIGN DRAGON BRAZIER",
		"hearth_lines": [
			"Golden flames roar silently atop carved obsidian scales, honoring centuries of Dragon Wardens.",
		],
	},
	"drakeperch_citadel_e": {
		"theme": "dragon_citadel_keep",
		"title": "CHAMPION VETERAN'S QUARTERS",
		"subtitle": "PTEROS PEAK EAST GARRISON",
		"resident_id": "drakeperch_veteran_lydia",
		"resident_name": "Ace Veteran Lydia",
		"character_role": "odessa",
		"resident_pos": Vector2(8.0, -28.0),
		"resident_facing": Vector2.LEFT,
		"dialogue_by_act": {
			1: [
				"Welcome to the East Garrison! Veterans from every corner of the Isles sharpen their teams here before entering the Colosseum.",
			],
			2: [
				"Grab Max Potions and Ultra Balls at Elite Mart just north of here—and don't overlook the Move Reminder console on the left!",
			],
			3: [
				"You've got the eyes of a true Epoch Champion! Go test your squad in the Apex Battle Colosseum or march west to Camp Cretacea!",
			],
		},
		"pet_species": "garchomp",
		"pet_name": "Lydia's Garchomp",
		"pet_pos": Vector2(-24.0, -14.0),
		"pet_lines": [
			"Ace Veteran Lydia's Garchomp folds its sleek fin-blades and nods approvingly at your battle-tested lead!",
		],
		"pickup_id": "drakeperch_veteran_gift",
		"pickup_item": "max_revive",
		"pickup_qty": 1,
		"bookshelf_title": "COLOSSEUM COMBAT MANUAL",
		"bookshelf_lines": [
			"Veteran Tip: 'Time [G] Guard on impact for a zero-chip Perfect Parry, and equip Held Relics on all six team members!'",
		],
		"hearth_title": "GARRISON WARMTH HEARTH",
		"hearth_lines": [
			"Steady iron-grate embers warm the citadel stones against high-altitude ridge winds.",
		],
	},
	# --- CAMP CRETACEA (Battle Frontier / Victory Road Pre-League Basecamp) ---
	"rimwatch_camp_cabin": {
		"theme": "nordic_longhouse",
		"title": "FRONTIER EXPEDITION CABIN",
		"subtitle": "RIMWATCH PRE-LEAGUE BASECAMP",
		"resident_id": "rimwatch_strategist_cole",
		"resident_name": "Frontier Strategist Mara",
		"character_role": "marla",
		"resident_pos": Vector2(6.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Camp Cretacea stands right at the threshold of Steamworks—our Kindle Isles Battle Frontier & League Gate!",
			],
			2: [
				"Test your squad in the Battle Tower up on the north ridge, or enter quick 3-round ribbons in the West Tournament Tent!",
			],
			3: [
				"Everything you've trained for since Basalt Haven comes down to the summit north of here. Give the Epoch Council everything you've got!",
			],
		},
		"pet_species": "spinosurge",
		"pet_name": "Mara's Spinosurge",
		"pet_pos": Vector2(-24.0, -14.0),
		"pet_lines": [
			"Strategist Mara's Spinosurge rumbles proudly, its hydro-sail gleaming in the campfire light!",
		],
		"pickup_id": "rimwatch_cabin_gift",
		"pickup_item": "full_restore",
		"pickup_qty": 2,
		"bookshelf_title": "LEAGUE CHALLENGER DOSSIER",
		"bookshelf_lines": [
			"Pre-League Checklist: 'Rest at Expedition Med-Bay, tune moves here, stock Max Potions at the Supply Tent, then march north to the Steamworks!'",
		],
		"hearth_title": "BASECAMP EXPEDITION HEARTH",
		"hearth_lines": [
			"A hearty pot of mountain stew crackles warmly for League challengers braving the caldera rim.",
		],
	},
	# --- STEAMWORKS · THE ACCORD SANCTUM (Monument to the Three Legendary Fossils) ---
	"worldhearth_accord_sanctum": {
		"theme": "dragon_citadel_keep",
		"title": "THE ACCORD SANCTUM",
		"subtitle": "MONUMENT OF THE THREE FOSSILS",
		"resident_id": "worldhearth_archivist_tessa",
		"resident_name": "High Archivist Tessa",
		"character_role": "lys",
		"resident_pos": Vector2(6.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Welcome to The Accord Sanctum—the quiet hall honoring the Three Legendary Fossils of Ignition, Conduit, and Extinction.",
				"Only challengers who conquer all four Epoch Councilors inside the Steamworks earn the right to ride the Storm-Glass Elevator to Apex Observatory!",
			],
			2: [
				"Prepare well: Magnus commands Triassic Fire, Pearl rules Jurassic Flora, Hugo harnesses Cretaceous Tempest, and Dot wields Tectonic Rock.",
				"Once you defeat all four Councilors in any order, the central elevator will rise to the Champion's Summit!",
			],
			3: [
				"The Accord Sanctum rings with your triumph, Epoch Champion! Both the Fusion Archipelago and the ancient Canon Domains now answer your call!",
			],
		},
		"pet_species": "gildodon",
		"pet_name": "Sanctum Gildodon",
		"pet_pos": Vector2(-24.0, -14.0),
		"pet_lines": [
			"The ancient golden Gildodon bows its crested head respectfully before a challenger of Steamworks!",
		],
		"pickup_id": "accord_sanctum_blessing",
		"pickup_item": "max_revive",
		"pickup_qty": 1,
		"bookshelf_title": "THE FIRST ACCORD CHRONICLE",
		"bookshelf_lines": [
			"Tablet I: 'When Ignition, Conduit, and Extinction walk in balance, the Kindle Isles endure beyond every asteroid.'",
			"Tablet II: 'Challenge Magnus, Pearl, Hugo, and Dot inside the Steamworks—no Med-Bay heals mid-gauntlet, so stock Full Restores!'",
		],
		"hearth_title": "ETERNAL ACCORD BRAZIER",
		"hearth_lines": [
			"Amber light flickers gently inside an obsidian bowl carved with Triassic, Jurassic, and Cretaceous crests.",
		],
	},
	# --- ICONIC POKEMON-INSPIRED LANDMARK BUILDINGS (Radio Tower, Fan Club, Herb Shop, Tea House, Ribbon Society, Battle Cafe) ---
	"amberlink_radio_tower": {
		"theme": "metropolis_office_tower",
		"title": "AMBER-WAVE RADIO TOWER",
		"subtitle": "PALEO-RADIO STUDIO & LUCKY-ID CORNER",
		"resident_id": "amberlink_dj_amber",
		"resident_name": "DJ Amber (On-Air)",
		"character_role": "arcade_host",
		"resident_pos": Vector2(6.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"You're LIVE inside Amber-Wave Radio Tower—the Goldenrod & Jubilife broadcast heart of the Kindle Isles!",
				"We beam weather reports, Wild Swarm alerts, and Trial updates across all three eras straight from East Skyrail Pier!",
			],
			2: [
				"Breaking broadcast: Listeners across the Jurassic Basin report mysterious obsidian interference from Galvona Tower—stay sharp out there, trainer!",
			],
			3: [
				"This is DJ Amber signing on with a special shoutout to our newest Kindle Isles hero—the whole Archipelago is tuned into your climb!",
			],
		},
		"pet_species": "pteravolt",
		"pet_name": "Studio Pteravolt",
		"pet_pos": Vector2(-24.0, -14.0),
		"pet_lines": [
			"DJ Amber's Pteravolt perches by the copper broadcast console, amplifying clean radio waves with tiny cyan sparks!",
		],
		"pickup_id": "amberlink_radio_lucky_prize",
		"pickup_item": "ultra_ball",
		"pickup_qty": 3,
		"bookshelf_title": "PALEO-RADIO BROADCAST SCHEDULE",
		"bookshelf_lines": [
			"Daily Shows: 'Triassic Morning Weather', 'Professor von Valencius's Fossil Talk', and 'Rival Rory's Top 10 Battle Tactics'!",
		],
		"hearth_title": "ON-AIR TRANSMISSION CONSOLE",
		"hearth_lines": [
			"Warm amber vacuum tubes hum smoothly as the broadcast dish sweeps across the Jurassic skyrail.",
		],
	},
	"tideglass_paleo_fan_club": {
		"theme": "maritime_museum_hall",
		"title": "KINDLE PALEO-FAN CLUB",
		"subtitle": "CHAIRMAN ORSON'S BOND PARLOR",
		"resident_id": "tideglass_chairman_orson",
		"resident_name": "Chairman Orson",
		"character_role": "campfire_lorekeeper",
		"resident_pos": Vector2(6.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Aha! Welcome to the Kindle Paleo-Fan Club! Have I told you about my adorable, gleaming, utterly magnificent Kindlony?!",
				"Its tail flame is warm, noble, courageous, clever, and—oh! Your partner looks deeply bonded to you too! Take our club gift on the side stand!",
			],
			2: [
				"Splendid! Every time you raise your partner's friendship through camp stew and battles, our Fan Club cheers from Nautilus Harbor!",
			],
			3: [
				"A Epoch Champion visiting our humble Fan Club?! My Kindlony and Ottebble are practically doing backflips!",
			],
		},
		"pet_species": "ottebble",
		"pet_name": "Orson's Prized Ottebble",
		"pet_pos": Vector2(-24.0, -14.0),
		"pet_lines": [
			"Chairman Orson's prized Ottebble hugs its polished amber pebble proudly, basking in the Fan Club's applause!",
		],
		"pickup_id": "tideglass_fan_club_voucher",
		"pickup_item": "amber_sitrus_berry",
		"pickup_qty": 3,
		"bookshelf_title": "FAN CLUB FRIENDSHIP LEDGER",
		"bookshelf_lines": [
			"Bond Tip: 'Walking with your follower partner, healing at Med-Bays, and cooking campfire stew strengthens friendship rapidly!'",
		],
		"hearth_title": "CLUBHOUSE ADMIRATION HEARTH",
		"hearth_lines": [
			"Framed portraits of beloved Kindlony, Finnyx, Cycylo, and Ottebble line the warm maritime mantel.",
		],
	},
	"ashcradle_herb_apothecary": {
		"theme": "obsidian_foundry_smithy",
		"title": "LAVARIDGE HERB APOTHECARY",
		"subtitle": "VOLCANIC BITTER ROOTS & LAVA BISCUITS",
		"resident_id": "ashcradle_granny_toba",
		"resident_name": "Herbalist Granny Toba",
		"character_role": "villager_elder_f",
		"resident_pos": Vector2(6.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Hehehe, welcome in, young sprout! Just like old Lavaridge Town, our volcanic ash grows the strongest healing roots on the Isles!",
				"Bitter herbs may make your partner frown a little, but my warm Kilnwick Lava Biscuits cure every burn and poison in a flash!",
			],
			2: [
				"Soak in the steaming outdoor bath behind the Med-Bay, then grab a satchel of my volcanic remedies before heading north into Bogstilt!",
			],
			3: [
				"Even the toughest Cretaceous titans appreciate Granny Toba's geothermal ginger broth. Stay healthy up on the Caldera!",
			],
		},
		"pet_species": "cycylo",
		"pet_name": "Toba's Herb Cycylo",
		"pet_pos": Vector2(-24.0, -14.0),
		"pet_lines": [
			"Granny Toba's Cycylo nibbles happily on sun-dried volcanic sage bundles!",
		],
		"pickup_id": "ashcradle_herb_apothecary_gift",
		"pickup_item": "full_restore",
		"pickup_qty": 2,
		"bookshelf_title": "GEOTHERMAL HERB COMPENDIUM",
		"bookshelf_lines": [
			"Apothecary Note: 'Volcanic mineral salts and bitter Energy Roots were prized by travelers crossing fiery calderas for centuries.'",
		],
		"hearth_title": "HERBAL DECOCTION CAULDRON",
		"hearth_lines": [
			"A copper cauldron simmers with spicy ember-mint, dried Oran Sap, and soothing mineral spring water.",
		],
	},
	"frosthearth_alpine_teahouse": {
		"theme": "nordic_longhouse",
		"title": "ALPINE TEA & RELIC HOUSE",
		"subtitle": "GLACIER MINT TEA & SUNDIAL ARCHIVE",
		"resident_id": "frosthearth_master_svala",
		"resident_name": "Tea Master Svala",
		"character_role": "tea_master",
		"resident_pos": Vector2(6.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Come in out of the alpine wind! Warm your hands with a cup of Whitecap Village Glacier Mint Tea.",
				"Have you gazed at our Crystalline Amber Sundial beside the frozen lake? Scholars travel from across the region just to watch its twilight beam!",
			],
			2: [
				"Warden Ingrid stops by for hot pine-needle tea every morning before opening the Glacier Arena doors.",
			],
			3: [
				"Legends say our Sundial once resonated with ancient Snowpoint temples when the Three Titans walked in harmony.",
			],
		},
		"pet_species": "cryodon",
		"pet_name": "Svala's Hearth Cryodon",
		"pet_pos": Vector2(-24.0, -14.0),
		"pet_lines": [
			"Tea Master Svala's Cryodon exhales sparkling frost curls that chill sweet amber sorbet in seconds!",
		],
		"pickup_id": "frosthearth_teahouse_gift",
		"pickup_item": "ice_stone",
		"pickup_qty": 1,
		"bookshelf_title": "SUNDIAL & GLACIER CHRONICLES",
		"bookshelf_lines": [
			"Archive Entry: 'When afternoon sunlight strikes the lakeside Amber Sundial, buried Ice Stones and Mega prisms chime beneath the snow.'",
		],
		"hearth_title": "ALPINE SAMOVAR HEARTH",
		"hearth_lines": [
			"A gleaming brass samovar pours fragrant glacier-mint tea beside carved Nordic frost plaques.",
		],
	},
	"splice_ribbon_syndicate": {
		"theme": "dragon_citadel_keep",
		"title": "SOVEREIGN RIBBON SOCIETY",
		"subtitle": "ARCHIPELAGO CHAMPIONS' PARLOR",
		"resident_id": "splice_concierge_aurelie",
		"resident_name": "Concierge Aurelie",
		"character_role": "aurora",
		"resident_pos": Vector2(6.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Welcome to the Sovereign Ribbon Society—our exclusive post-game sanctuary modeled on the storied Resort Area parlor!",
			],
			2: [
				"Only trainers who conquer the Epoch Council, Battle Tower, and Fusion Archipelago truly understand the elegance of a Sovereign Ribbon.",
			],
			3: [
				"Magnificent! Your partners carry the aura of a true Epoch Champion! Please accept a complimentary Amber Bottle Cap from our velvet lounge!",
			],
		},
		"pet_species": "gildodon",
		"pet_name": "Society Gildodon",
		"pet_pos": Vector2(-24.0, -14.0),
		"pet_lines": [
			"A polished golden Gildodon wears a miniature silk Sovereign Ribbon neatly tied around its crest!",
		],
		"pickup_id": "splice_ribbon_syndicate_gift",
		"pickup_item": "amber_bottle_cap",
		"pickup_qty": 1,
		"bookshelf_title": "HALL OF SOVEREIGN RIBBONS",
		"bookshelf_lines": [
			"Honor Roll: 'Champion Ribbons, Battle Tower Master Ribbons, Fusion Harmonizer Medals, and 154-Domain Explorer Commendations.'",
		],
		"hearth_title": "GILDED PARLOR BRAZIER",
		"hearth_lines": [
			"Scented amber incense drifts gently across crimson velvet banners and polished marble plaques.",
		],
	},
	"splice_battle_cafe": {
		"theme": "hearth_bakery",
		"title": "ARCHIPELAGO BATTLE CAFE",
		"subtitle": "AMBER-SAP ESPRESSO & FUSION LOUNGE",
		"resident_id": "splice_barista_moka",
		"resident_name": "Barista Moka",
		"character_role": "baker_bramble",
		"resident_pos": Vector2(6.0, -28.0),
		"resident_facing": Vector2.DOWN,
		"dialogue_by_act": {
			1: [
				"Pull up a stool! Welcome to the Archipelago Battle Cafe—fresh Amber-Sap Espresso, warm scones, and fusion talk all day long!",
			],
			2: [
				"Trainers sailing in from Central Station swap their wildest DNA Splicer recipes right at this counter!",
			],
			3: [
				"Here's a house special on me, Epoch Champion! Try pairing iconic Kindle Isles dinos at the Grand Splicer Crucible—some pairs unlock bespoke forms!",
			],
		},
		"pet_species": "kindlony",
		"pet_name": "Moka's Roaster Kindlony",
		"pet_pos": Vector2(-24.0, -14.0),
		"pet_lines": [
			"Barista Moka's Kindlony gently toasts amber-cocoa beans with a tiny controlled puff of flame!",
		],
		"pickup_id": "splice_battle_cafe_gift",
		"pickup_item": "dna_splicer",
		"pickup_qty": 2,
		"bookshelf_title": "FUSION BARISTA MENU",
		"bookshelf_lines": [
			"House Blend: 'Try splicing Kindlony, Finnyx, Cycylo, Chonk 2.0, Ottebble, or Apex Titans at the Crucible to discover handcrafted custom fusions!'",
		],
		"hearth_title": "BRASS ESPRESSO HEARTH",
		"hearth_lines": [
			"Rich roasted coffee and sweet Oran-Sap caramel perfume the sunlit seaside cafe.",
		],
	},
}

const CITY_MEDBAY_PROFILES: Dictionary = {
	"ochrebasin_med_bay": {
		"title": "OCHRE TOWN MED-BAY",
		"subtitle": "QUARRY CROSSROADS RECOVERY",
		"scout_name": "Quarry Scout Pip",
		"scout_role": "scout_male",
		"scout_line": "Welcome to your first Med-Bay on the circuit! Heal at the curved counter, check the Town Quest Board on the right wall, or head upstairs to the 2F Guild Lounge!",
	},
	"fernhollow_med_bay": {
		"title": "FERNHOLLOW MED-BAY",
		"subtitle": "RIVER VILLAGE RECOVERY",
		"scout_name": "River Scout Tess",
		"scout_role": "villager_lass",
		"scout_line": "Nothing beats a quick heal after drilling at Fernhollow's Battle Dojo or testing Master Cog's Paleo-Bike across the river bridges!",
	},
	"sparkcrag_med_bay": {
		"title": "GALVONA CITY MED-BAY",
		"subtitle": "METROPOLIS RECOVERY CENTER",
		"scout_name": "Metro Ace Ken",
		"scout_role": "scout_male",
		"scout_line": "Galvona's avenues are huge! Patch up your team here before taking on the Preservation Society HQ tower or visiting Galvona Guildhall downtown!",
	},
	"amberlink_med_bay": {
		"title": "CENTRAL STATION MED-BAY",
		"subtitle": "WEST CANAL RECOVERY",
		"scout_name": "Skyrail Commuter Nia",
		"scout_role": "villager_lass",
		"scout_line": "Between The Amber Arcade next door and the Jurassic Canopy north of here, this West Canal Med-Bay stays busy around the clock!",
	},
	"ashcradle_med_bay": {
		"title": "KILNWICK HOT-SPRING MED-BAY",
		"subtitle": "GEOTHERMAL MINERAL RECOVERY",
		"scout_name": "Caldera Hiker Roan",
		"scout_role": "flint",
		"scout_line": "Our healing trays use warm geothermal steam right off Kilnwick's magma moat—gets your squad fighting-fit for Warden Hector's Caldera Arena!",
	},
	"bogstilt_med_bay": {
		"title": "BOGSTILT STILT MED-BAY",
		"subtitle": "BAYOU BOARDWALK RECOVERY",
		"scout_name": "Bayou Scout Mira",
		"scout_role": "villager_botanist",
		"scout_line": "Poisoned in the marsh? One chime at Bogstilt's counter clears every status! Don't forget the Apricorn Workshop over on the northeast stilt island!",
	},
	"frosthearth_med_bay": {
		"title": "WHITECAP VILLAGE ALPINE MED-BAY",
		"subtitle": "GLACIER RIDGE RECOVERY",
		"scout_name": "Alpine Climber Sven",
		"scout_role": "ranger",
		"scout_line": "Warmest room on the entire Glacier Ridge! Thaw your squad out here before climbing up to Warden Ingrid's Glacier Arena!",
	},
	"tideglass_med_bay": {
		"title": "PORT NAUTILUS MED-BAY",
		"subtitle": "HARBOR RECOVERY CENTER",
		"scout_name": "Harbor Voyager Cora",
		"scout_role": "reef_diver",
		"scout_line": "Nothing refreshes a team like sea air and a Med-Bay heal before stepping into Warden Marina's Reef Arena or browsing the Maritime Museum!",
	},
	"drakeperch_med_bay": {
		"title": "PTEROS PEAK CITADEL MED-BAY",
		"subtitle": "SOVEREIGN GARRISON RECOVERY",
		"scout_name": "Dragon Tamer Roy",
		"scout_role": "rowan",
		"scout_line": "Every challenger who enters Warden Ramona's Apex Arena or the Battle Colosseum stops here first. Keep your Held Relics dialed in!",
	},
	"rimwatch_med_bay": {
		"title": "RIMWATCH EXPEDITION MED-BAY",
		"subtitle": "PRE-LEAGUE BASECAMP RECOVERY",
		"scout_name": "Tower Challenger Dex",
		"scout_role": "flint",
		"scout_line": "Rest up here between Battle Tower streaks and Tournament Tent rounds—the summit gate to the Steamworks is just north!",
	},
	"worldhearth_healing_shrine": {
		"title": "SUMMIT HEALING SHRINE",
		"subtitle": "CALDERA LEAGUE SANCTUM",
		"scout_name": "League Attendant Tess",
		"scout_role": "lys",
		"scout_line": "May the Accord bless your partners! Restore your entire squad here and organize your AmberBox before stepping into the Apex League Chamber.",
	},
	"fusion_abyssal_med_bay": {
		"title": "ABYSSAL TRENCH MED-BAY", "subtitle": "DEEP DIVE RECOVERY",
		"scout_name": "Salvage Diver Maud", "scout_role": "ranger",
		"scout_line": "My first dive, I saw a light blinking in the silt west of the pool. I waved at it. Imagine waving at a fossil.",
	},
	"fusion_apex_med_bay": {
		"title": "APEX SANCTUM MED-BAY", "subtitle": "SUMMIT INFIRMARY",
		"scout_name": "Caretaker Lottie", "scout_role": "villager_lass",
		"scout_line": "On cloudy mornings I bring the sunrise mirror inside. The patients miss the light. The flowers get downright rude.",
	},
	"fusion_verdant_med_bay": {
		"title": "VERDANT HOLLOW MED-BAY", "subtitle": "ORCHARD DISPENSARY",
		"scout_name": "Orchard Hand Clem", "scout_role": "lab_assistant_m",
		"scout_line": "I planted a pear tree just southeast of here. Dug up a leaf as long as my leg. Turns out the orchard grew wings once.",
	},
	"fusion_splice_med_bay": {
		"title": "SPLICE PORT MED-BAY",
		"subtitle": "FUSION ARCHIPELAGO RECOVERY",
		"scout_name": "Archipelago Scout Kai",
		"scout_role": "splicer_geek",
		"scout_line": "Fused creatures across Coral Atoll and Verdant Hollow hit hard—good thing Splice Port's Med-Bay heals spliced pairs in a heartbeat!",
	},
}

const CITY_TECHMART_PROFILES: Dictionary = {
	"ochrebasin_tech_mart": {
		"title": "OCHRE TOWN TECH-MART",
		"subtitle": "QUARRY SUPPLIES & POKEBALLS",
		"shopper_name": "Quarry Collector Bram",
		"shopper_role": "ruin_maniac",
		"shopper_line": "Grab extra Potions, Antidotes, and Great Balls here before taking on Warden Monty's Basalt Stadium!",
	},
	"sparkcrag_tech_mart": {
		"title": "GALVONA TRADING POST",
		"subtitle": "METROPOLIS GEAR & RELICS",
		"shopper_name": "City Shopper Claire",
		"shopper_role": "villager_lass",
		"shopper_line": "Galvona's Trading Post carries everything a downtown trainer needs—and Commerce Tower SE stocks extra expedition gear too!",
	},
	"sparkcrag_commerce_tower_se": {
		"title": "GALVONA COMMERCE DEPT. STORE",
		"subtitle": "PALEO-TECH METROPOLIS OUTLET",
		"shopper_name": "Executive Buyer Dale",
		"shopper_role": "relic_appraiser",
		"shopper_line": "When the Society rented that tower, they bought every blackout curtain in the shop. Eight floors of them. I still have the receipt.",
	},
	"amberlink_tech_mart": {
		"title": "AMBERLINK SKYRAIL MART",
		"subtitle": "WEST CANAL PROVISIONER",
		"shopper_name": "Transit Scout Leo",
		"shopper_role": "scout_male",
		"shopper_line": "Picking up Amber Lures and Super Repels before hopping across the East Skyrail Bridge into Canopy Basin!",
	},
	"tideglass_harbor_mart": {
		"title": "NAUTILUS HARBOR MART",
		"subtitle": "MARITIME BALLS & DIVE GEAR",
		"shopper_name": "Sailor Marco",
		"shopper_role": "reef_diver",
		"shopper_line": "Dive Balls, Net Balls, and Hyper Potions unloaded fresh off the eastern pier right under our Coastal Lighthouse!",
	},
	"cycad_rare_relic_trader": {
		"title": "CYCAD RARE RELIC TRADER",
		"subtitle": "CANOPY SPLICER & RELIC MART",
		"shopper_name": "Splicer Scout Tilda",
		"shopper_role": "splicer_geek",
		"shopper_line": "Nori sent me up here for a DNA Reverser. I told her my partners liked their new faces. Then they both tried to eat the same sandwich.",
	},
	"citadel_approach_tech_mart": {
		"title": "SKYBRIDGE SUPPLY POST",
		"subtitle": "COUNCIL PROVISIONS",
		"shopper_name": "Bridgekeeper Mags",
		"shopper_role": "ruin_maniac",
		"shopper_line": "See those little dents in the brass rail? Every challenger taps it twice on the way in. Once for luck, once for the partner who got them here.",
		"greeting": "Crossing to the Council? Check your Revives. My brother packed six lunches and forgot the medicine.",
	},
	"drakeperch_elite_mart": {
		"title": "PTEROS PEAK ELITE MART",
		"subtitle": "CHAMPION-GRADE SUPPLIES",
		"shopper_name": "Veteran Ace Rhea",
		"shopper_role": "odessa",
		"shopper_line": "I kept trying to outrun Ramona’s dragons. Then my slow old Aggron took a hit and got in a Bullet Punch. I bought him the whole berry basket.",
		"greeting": "Training for the vault? The last lift brought Hyper Potions and Revives. We keep them by the till.",
	},
	"rimwatch_supply_tent": {
		"title": "RIMWATCH EXPEDITION SUPPLY",
		"subtitle": "PRE-LEAGUE QUARTERMASTER",
		"shopper_name": "League Challenger Owen",
		"shopper_role": "flint",
		"shopper_line": "Last stop for Full Restores and Revives before marching north into the Steamworks's Apex League Chamber!",
	},
	"fusion_splice_tech_mart": {
		"title": "SPLICE PORT EXPEDITION MART",
		"subtitle": "ARCHIPELAGO GEAR & SPLICERS",
		"shopper_name": "Fusion Hunter Zeke",
		"shopper_role": "splicer_geek",
		"shopper_line": "Load up on Ultra Balls and Hyper Potions before exploring Coral Atoll, Verdant Hollow, and the Abyssal Trench!",
	},
}


func _resolve_city_medbay_profile() -> Dictionary:
	var bid := _resolve_active_building_id()
	if CITY_MEDBAY_PROFILES.has(bid):
		return (CITY_MEDBAY_PROFILES[bid] as Dictionary).duplicate(true)
	var zid := str(GameState.current_zone_id).strip_edges().to_lower() if GameState != null else ""
	for k in CITY_MEDBAY_PROFILES.keys():
		if not zid.is_empty() and str(k).begins_with(zid.split("_")[0]):
			return (CITY_MEDBAY_PROFILES[k] as Dictionary).duplicate(true)
	return {
		"title": "AMBER-CORE MED-BAY",
		"subtitle": "RECOVERY · MOVES & 2F LOUNGE",
		"scout_name": "Resting Scout",
		"scout_role": "villager_lass",
		"scout_line": "",
	}


func _resolve_city_techmart_profile() -> Dictionary:
	var bid := _resolve_active_building_id()
	if bid == "drakeperch_tech_mart":
		bid = "drakeperch_elite_mart"
	if CITY_TECHMART_PROFILES.has(bid):
		return (CITY_TECHMART_PROFILES[bid] as Dictionary).duplicate(true)
	var zid := str(GameState.current_zone_id).strip_edges().to_lower() if GameState != null else ""
	for k in CITY_TECHMART_PROFILES.keys():
		if not zid.is_empty() and str(k).begins_with(zid.split("_")[0]):
			return (CITY_TECHMART_PROFILES[k] as Dictionary).duplicate(true)
	return {
		"title": "KINDLE ISLES TRADING POST",
		"subtitle": "TRADING POST & SUPPLIES",
		"shopper_name": "Traveling Shopper",
		"shopper_role": "ruin_maniac",
		"shopper_line": "",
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
	const ALL_THEMES := [
		"trainer_home", "fossil_researcher", "fisherman_cottage", "botanist_cottage",
		"cartographer_studio", "hearth_bakery", "metropolis_office_tower", "obsidian_foundry_smithy",
		"maritime_museum_hall", "nordic_longhouse", "canopy_treehouse", "dragon_citadel_keep",
	]
	if explicit in ALL_THEMES:
		return explicit
	var prof := _resolve_residence_profile()
	if not prof.is_empty():
		return str(prof.get("theme", "trainer_home"))
	var ctx := (str(scene_file_path) + " " + str(name) + " " + _resolve_active_building_id()).to_lower()
	if ctx.contains("tower") or ctx.contains("exchange") or ctx.contains("skyrail") or ctx.contains("commerce"):
		return "metropolis_office_tower"
	if ctx.contains("smithy") or ctx.contains("forge") or ctx.contains("ember_smith") or ctx.contains("generator"):
		return "obsidian_foundry_smithy"
	if ctx.contains("museum") or ctx.contains("guildhouse"):
		return "maritime_museum_hall"
	if ctx.contains("longhouse") or ctx.contains("frost") or ctx.contains("camp_cabin"):
		return "nordic_longhouse"
	if ctx.contains("treehouse") or ctx.contains("canopy"):
		return "canopy_treehouse"
	if ctx.contains("citadel") or ctx.contains("drake") or ctx.contains("council"):
		return "dragon_citadel_keep"
	if ctx.contains("fish") or ctx.contains("angler") or ctx.contains("pier") or ctx.contains("harbor") or ctx.contains("cove") or ctx.contains("ferry"):
		return "fisherman_cottage"
	if ctx.contains("fossil") or ctx.contains("research") or ctx.contains("nursery") or ctx.contains("paleo"):
		return "fossil_researcher"
	if ctx.contains("botan") or ctx.contains("mira") or ctx.contains("herb"):
		return "botanist_cottage"
	if ctx.contains("chart") or ctx.contains("cartograph") or ctx.contains("lyra"):
		return "cartographer_studio"
	if ctx.contains("bak") or ctx.contains("bramble") or ctx.contains("hearth") or ctx.contains("campfire"):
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
	var bounds := _main_room()
	if gallery:
		for p in gallery.edge:
			bounds = bounds.expand(p)
	return bounds


func _main_room() -> Rect2:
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

	var rect := _main_room()
	var t := 16.0
	var pad_half := exit_pad_width * 0.5

	# North wall (solid across back wall fascia)
	_add_wall_segment(_boundary_walls, Rect2(rect.position.x - t, rect.position.y - t, rect.size.x + t * 2.0, wall_thickness + t))
	# West & East walls
	if gallery == null or gallery.side > 0:
		_add_wall_segment(_boundary_walls, Rect2(rect.position.x - t, rect.position.y, t, rect.size.y + t))
	if gallery == null or gallery.side < 0:
		_add_wall_segment(_boundary_walls, Rect2(rect.end.x, rect.position.y, t, rect.size.y + t))
	if gallery:
		gallery.build_bounds(self, _boundary_walls)
	# Lower wall and door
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
	var rect := _main_room()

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

	# Only snap to EntrySpawn if not returning from an in-room battle or loading an indoor save
	var restored_from_return := false
	_restored_from_battle_return = false
	if GameState != null and not GameState.return_overworld_state.is_empty():
		var ret_scene := str(GameState.return_overworld_state.get("scene_path", ""))
		if not scene_file_path.is_empty() and ret_scene == scene_file_path:
			var snap := GameState.consume_overworld_return_state()
			var saved_pos := snap.get("position", Vector2.ZERO) as Vector2
			var safe_rect := get_room_rect().grow(-8.0)
			if safe_rect.has_point(saved_pos) and saved_pos.y < (get_room_rect().end.y - 16.0):
				# An older save can now be inside a relocated desk, bank or partition.
				# Recover at this room's entrance without changing the rest of the save.
				if interior_preset in ["residence_workshop","tech_mart","battle_dojo","med_bay"] or scene_file_path.contains("/chambers/"):
					var landing := player.global_transform
					landing.origin = saved_pos
					if player.test_move(landing, Vector2.ZERO, null, 0.01, true):
						saved_pos = entry_spawn.global_position
				player.global_position = saved_pos
				var saved_dir := snap.get("facing_dir", Vector2.DOWN) as Vector2
				if saved_dir.length_squared() > 0.01:
					player.set_facing(saved_dir.normalized())
				restored_from_return = true
				_restored_from_battle_return = true
	if interior_preset == "med_bay" and GameState != null and GameState.pending_warp_spawn_id == "MedBay1FLiftReturn":
		player.global_position = Vector2(-108.0, -40.0)
		player.set_facing(Vector2.DOWN)
		GameState.pending_warp_spawn_id = ""
	elif not restored_from_return and (player.global_position.is_zero_approx() or not get_room_rect().grow(8.0).has_point(player.global_position)):
		player.global_position = entry_spawn.global_position
		player.set_facing(Vector2.UP)
	player.set_movement_locked(false)
	if GameState != null and not scene_file_path.is_empty() and scene_file_path.begins_with("res://") and not scene_file_path.contains("/tools/"):
		GameState.last_saved_scene_path = scene_file_path
		GameState.last_saved_position = player.global_position
		GameState.call_deferred("save_autosave", "interior:" + interior_preset)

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
		var f_back := -player.facing_dir.normalized() if player.facing_dir.length_squared() > 0.01 else Vector2.DOWN
		var desired_fpos := player.global_position + f_back * 14.0
		var r_safe := get_room_rect().grow(-6.0)
		if not r_safe.has_point(desired_fpos):
			desired_fpos = player.global_position + Vector2(-16.0, 0.0)
		follower.global_position = desired_fpos
		if player.has_method("_reset_breadcrumbs"):
			player.call("_reset_breadcrumbs")
		if follower.has_method("reset_trail"):
			follower.call("reset_trail", player.global_position)
	else:
		if is_instance_valid(player) and player.has_method("_reset_breadcrumbs"):
			player.call("_reset_breadcrumbs")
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
	if GameState != null and interior_preset == "trial_arena":
		GameState.current_gym_trial_id = ""
		GameState.active_trial_id = ""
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
		"flavor": "A crisp Med-Bay recovery infographic showing elemental affinities and Pokeball care tips.",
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
	_preset_ambient_creatures.clear()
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
	if gallery:
		gallery.furnish(props_root, pixel_font)
	_mount_contextual_wall_poster(props_root)
	_connect_story_npc_dialogues(props_root)


func _mount_contextual_wall_poster(parent: Node2D) -> void:
	if interior_preset == "trial_arena":
		return
	var info := get_active_wall_poster_info()
	var rect := _main_room()
	var frame := _WallPosterFrame.new()
	frame.name = "ContextualWallPoster"
	frame.poster_path = str(info.get("path", ""))
	frame.poster_title = str(info.get("title", "FRAMED ARTWORK"))
	frame.poster_flavor = str(info.get("flavor", "A finely framed Mesozoic artwork."))
	frame.pixel_font = pixel_font
	var px: float = -rect.size.x * 0.28
	frame.position = Vector2(px, rect.position.y + wall_thickness * 0.56)
	if interior_preset == "tech_mart":
		frame.position = Vector2(118,-15)
	parent.add_child(frame)


func _build_splice_lab(parent: Node2D) -> void:
	preload("res://scripts/hd2d/branch_exhibits.gd").place(parent, "fusion_splice_lab", pixel_font)
	var matrix := RevivalMatrixTerminal.new()
	matrix.name = "RevivalMatrixTerminal"
	matrix.lab_name = "SPLICE PORT"
	matrix.position = Vector2(-60, -36)
	matrix.pixel_font = pixel_font
	parent.add_child(matrix)
	var pc := AmberBoxTerminal.new()
	pc.name = "AmberBoxTerminal"
	pc.position = Vector2(107, -48)
	pc.pixel_font = pixel_font
	_attach_box_collider(pc, Vector2(34, 20))
	parent.add_child(pc)
	var researcher := _MedBayWaitingNPC.new()
	researcher.name = "SpliceResearcher"
	researcher.speaker_name_override = "Dr. Pike"
	researcher.custom_line_override = "Hear that tapping? A Glimray wants breakfast. Restore your finds at the tank on the left. If your party is full, check the PC on the right."
	researcher.set_meta("character_role", "lab_assistant_m")
	researcher.set_meta("base_facing", Vector2.LEFT)
	researcher.pixel_font = pixel_font
	researcher.position = Vector2(35, 3)
	parent.add_child(researcher)


func _build_paleo_lab_preset(parent: Node2D) -> void:
	if _resolve_active_building_id() == "fusion_splice_lab":
		_build_splice_lab(parent)
		return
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

	# 2. Professor von Valencius (Core Cast StoryNPC)
	var prof := StoryNPC.new()
	prof.name = "ProfVonValencia"
	prof.cast_role = "prof_valencia"
	prof.display_name = "Professor von Valencius"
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


func _build_local_display(parent: Node2D, plan: Dictionary) -> void:
	var display := StaticBody2D.new()
	display.name = "DistrictDisplay"
	display.collision_layer = 2
	display.collision_mask = 0
	parent.add_child(display)
	_add_wall_segment(display, plan.divider)
	_add_wall_segment(display, Rect2(plan.display - Vector2(14,9), Vector2(28,18)))


func _build_med_bay_preset(parent: Node2D) -> void:
	var plan := ServicePlan.clinic(_resolve_active_building_id())
	_build_local_display(parent, plan)
	# 1. North-Center Curved Healing Counter, 6-Slot Healing Tray & Med-Bay Nurse (HealingSpot)
	var machine_vis := _CryoHealingMachineVisual.new()
	machine_vis.name = "CryoHealingMachine"
	machine_vis.accent = accent_color
	machine_vis.secondary = secondary_accent
	machine_vis.position = Vector2(-42,-56) + plan.shift
	parent.add_child(machine_vis)

	var mprof := _resolve_city_medbay_profile()
	var healer := HealingSpot.new()
	healer.name = "MedBayHealer"
	healer.spot_name = str(mprof.get("title", "Amber-Core Med-Bay"))
	healer.spot_kind = "spring"
	healer.use_medbay_nurse_dialogue = true
	healer.respawn_offset = Vector2(0.0, 26.0)
	healer.callout_font = pixel_font
	healer.position = Vector2(0,-32) + plan.shift
	_attach_box_collider(healer, Vector2(74.0, 22.0))
	_attach_counter_visual(healer, 62.0, 18.0, accent_color, secondary_accent, "MED-BAY HEAL")
	parent.add_child(healer)

	# 1b. Solid 1:1 Colliders for Curved Horseshoe Counter Wings, HealingTray, Tech-Mart Shelves, Coffee Table & Potted Ferns!
	var med_props := StaticBody2D.new()
	med_props.name = "MedBayFurnitureColliders"
	med_props.collision_layer = 2
	med_props.collision_mask = 0
	parent.add_child(med_props)
	for mbox: Rect2 in [
		Rect2(-52.0, -64.0, 18.0, 38.0),  # Curved counter left wing
		Rect2(34.0, -64.0, 18.0, 38.0),   # Curved counter right wing
		Rect2(-46.0, -86.0, 92.0, 26.0),  # Back nurse enclosure behind counter
		Rect2(-70.0, -82.0, 40.0, 26.0),  # HealingTray 6-slot machine console
		Rect2(-148.0, -18.0, 50.0, 62.0), # West Move-Tutor & Name-Rater desk + scholar bookshelves
		Rect2(60.0, 39.0, 32.0, 17.0),    # Waiting Nook wooden coffee table & teapot
		Rect2(-86.0, -89.0, 16.0, 16.0),  # NW potted fern
		Rect2(121.0, -90.0, 16.0, 16.0),  # NE potted fern
		Rect2(-137.0, 66.0, 16.0, 16.0),  # SW potted fern
		Rect2(121.0, 66.0, 16.0, 16.0),   # SE potted fern
	]:
		if mbox.position.y in [-64.0,-86.0,-82.0]:
			mbox.position += plan.shift
		elif mbox.position.x == -148:
			mbox.position = plan.tutor - Vector2(60 if plan.side == 1 else -10,30)
		elif mbox.position.x == 60:
			mbox.position = plan.bench + Vector2(-16,17)
		_add_wall_segment(med_props, mbox)

	# The local tutor faces the central aisle from the work side of the room.
	var specialist_desk := _MedBayMoveNameSpecialist.new()
	specialist_desk.name = "MedBayMoveNameSpecialist"
	specialist_desk.pixel_font = pixel_font
	specialist_desk.position = plan.tutor
	specialist_desk.set_meta("character_role", "relic_appraiser")
	parent.add_child(specialist_desk)

	# 3. Right Wing — Wall-Mounted AmberBox PC Terminal (flush against North Wall beside Nurse!) + Cozy Waiting Nook
	var terminal := AmberBoxTerminal.new()
	terminal.name = "AmberBoxTerminal"
	terminal.terminal_name = "AMBERBOX STORAGE PC"
	terminal.pixel_font = pixel_font
	terminal.position = Vector2(82.0, -74.0)
	_attach_box_collider(terminal, Vector2(30.0, 18.0))
	_attach_terminal_visual(terminal, secondary_accent, accent_color, "PC")
	parent.add_child(terminal)

	var lounge_bench := BenchInteractable.new()
	lounge_bench.name = "MedBayLoungeBench"
	lounge_bench.bench_id = "med_bay_lounge_bench"
	lounge_bench.position = plan.bench
	lounge_bench.bench_size = Vector2(38.0, 16.0)
	lounge_bench.seat_facing = Vector2.DOWN
	lounge_bench.stand_up_offset = Vector2(-plan.side*29, 4)
	lounge_bench.follower_seat_offset = Vector2(-28.0, 12.0)
	lounge_bench.draw_2d_bench = true
	parent.add_child(lounge_bench)

	var waiting_npc := _MedBayWaitingNPC.new()
	waiting_npc.name = "MedBayWaitingNPC"
	waiting_npc.pixel_font = pixel_font
	waiting_npc.speaker_name_override = str(mprof.get("scout_name", "Resting Scout"))
	waiting_npc.custom_line_override = str(mprof.get("scout_line", ""))
	waiting_npc.position = Vector2(plan.side*116,plan.bench.y + 21)
	waiting_npc.set_meta("character_role", str(mprof.get("scout_role", "villager_lass")))
	waiting_npc.set_meta("base_facing", Vector2.LEFT)
	parent.add_child(waiting_npc)

	# 3a. Second Visiting Trainer browsing the Med-Bay Tech-Mart + Cozy Resting Lounge Partner Creature!
	var wait_role := str(mprof.get("scout_role", "villager_lass"))
	var patron_role := "ranger" if wait_role != "ranger" else "ace_trainer"
	var patron_npc := _MedBayWaitingNPC.new()
	patron_npc.name = "MedBayPatronNPC"
	patron_npc.pixel_font = pixel_font
	patron_npc.speaker_name_override = "Traveling Ace Rafael" if wait_role != "ranger" else "Trail Ranger Bryn"
	patron_npc.custom_line_override = "Need a forgotten move back or a fresh nickname? See Maren at the %s counter. The stairs in the back left lead to the lounge." % ("right" if plan.tutor.x > 0 else "left")
	patron_npc.position = Vector2(-34*plan.side,24)
	patron_npc.enable_stroll = true
	patron_npc.stroll_axis = Vector2.DOWN
	patron_npc.stroll_dist_px = 7.0
	patron_npc.set_meta("character_role", patron_role)
	patron_npc.set_meta("base_facing", Vector2.LEFT)
	parent.add_child(patron_npc)

	var med_bid := _resolve_active_building_id()
	var med_pet_sp := "sapshell"
	if med_bid.contains("sparkcrag") or med_bid.contains("amberlink"):
		med_pet_sp = "pteravolt"
	elif med_bid.contains("ashcradle"):
		med_pet_sp = "velorix"
	elif med_bid.contains("tideglass") or med_bid.contains("bogstilt"):
		med_pet_sp = "nautilore"
	elif med_bid.contains("frosthearth"):
		med_pet_sp = "cryodon"
	elif med_bid.contains("cycad"):
		med_pet_sp = "microrapt"
	elif med_bid.contains("drakeperch") or med_bid.contains("rimwatch") or med_bid.contains("worldhearth"):
		med_pet_sp = "gildodon"
	var lounge_pet := AmbientTownCreature.new()
	lounge_pet.name = "MedBayLoungeCreature"
	lounge_pet.species_id = med_pet_sp
	lounge_pet.display_name = "Resting %s" % med_pet_sp.capitalize()
	lounge_pet.behavior = "nap"
	lounge_pet.sprite_height_m = 0.78
	lounge_pet.position = plan.bench + Vector2(-24*plan.side,27)
	lounge_pet.flavor_lines = PackedStringArray([
		"A freshly healed %s snoozes peacefully beside the Med-Bay lounge bench!" % med_pet_sp.capitalize(),
		"%s stretches happily after its Amber-Core recovery session!" % med_pet_sp.capitalize(),
	])
	parent.add_child(lounge_pet)
	_preset_ambient_creatures.append(lounge_pet)

	var care_shelf := FlavorPropInteractable.new()
	care_shelf.name = "MedBayCareBookshelf"
	care_shelf.prop_kind = "bookshelf"
	care_shelf.speaker_title = "MED-BAY FIELD MANUALS"
	care_shelf.position = Vector2(134*plan.side, -8.0)
	care_shelf.collider_size = Vector2(18.0, 26.0)
	care_shelf.pixel_font = pixel_font
	care_shelf.draw_2d_prop = true
	parent.add_child(care_shelf)

	# 3b. Infinite Fusion-Style Med-Bay Town Quest Board (East wall beside AmberBox PC!)
	var quest_board := _MedBayTownQuestBoard.new()
	quest_board.name = "MedBayTownQuestBoard"
	quest_board.position = Vector2(130.0, -44.0)
	parent.add_child(quest_board)

	# 4. Back-Left Corner — Brightly Illuminated 2F Lounge Staircase
	var lift_2f := _MedBay2FLiftWarp.new()
	lift_2f.name = "MedBay2FStairWarp"
	lift_2f.position = Vector2(-112.0, -68.0)
	parent.add_child(lift_2f)


func _build_tech_mart_preset(parent: Node2D) -> void:
	var plan := ServicePlan.market(_resolve_active_building_id())
	_build_local_display(parent, plan)
	# 1. Tech-Mart / Trading Post Clerk Counter wired directly to ShopPopup (city-aware!)
	var tprof := _resolve_city_techmart_profile()
	var clerk := _TechMartClerk.new()
	clerk.name = "TechMartClerk"
	clerk.shop_title = str(tprof.get("title", "KINDLE ISLES TRADING POST"))
	clerk.use_warm_greeting = true
	clerk.greeting = str(tprof.get("greeting", "Welcome! What do you need for the road?"))
	clerk.accent = accent_color
	clerk.secondary = secondary_accent
	clerk.pixel_font = pixel_font
	clerk.position = plan.clerk
	parent.add_child(clerk)

	# 2. Three Distinct Interactive Stocked Sections:
	#    (a) Pokeball display behind glass
	#    (b) Medicine & Berry Counter (potions, revives, fresh fruit crates)
	#    (c) Field Gear Corner (Amber Lures, Repels, camping packs)
	var orb_shelf := FlavorPropInteractable.new()
	orb_shelf.name = "MartOrbDisplayShelf"
	orb_shelf.prop_kind = "mart_orbs"
	orb_shelf.position = plan.orb
	orb_shelf.collider_size = Vector2(64.0, 18.0)
	orb_shelf.pixel_font = pixel_font
	parent.add_child(orb_shelf)

	var med_shelf := FlavorPropInteractable.new()
	med_shelf.name = "MartMedicineBerryShelf"
	med_shelf.prop_kind = "mart_medicine"
	med_shelf.position = plan.med
	med_shelf.collider_size = Vector2(64.0, 18.0)
	med_shelf.pixel_font = pixel_font
	parent.add_child(med_shelf)

	var gear_shelf := FlavorPropInteractable.new()
	gear_shelf.name = "MartFieldGearCorner"
	gear_shelf.prop_kind = "mart_gear"
	gear_shelf.position = plan.gear
	gear_shelf.collider_size = Vector2(44.0, 20.0)
	gear_shelf.pixel_font = pixel_font
	parent.add_child(gear_shelf)

	# 3. Traveling Shoppers browsing the aisles + Friendly Shop Mascot Creature!
	var browser := _MedBayWaitingNPC.new()
	browser.name = "MartBrowserNPC"
	browser.pixel_font = pixel_font
	browser.speaker_name_override = str(tprof.get("shopper_name", "Traveling Shopper"))
	browser.custom_line_override = str(tprof.get("shopper_line", ""))
	browser.position = Vector2(36,39)
	browser.enable_stroll = true
	browser.stroll_axis = Vector2.DOWN
	browser.stroll_dist_px = 8.0
	browser.set_meta("character_role", str(tprof.get("shopper_role", "ruin_maniac")))
	browser.set_meta("base_facing", Vector2.RIGHT)
	parent.add_child(browser)

	var first_role := str(tprof.get("shopper_role", "ruin_maniac"))
	var second_role := "youngster" if first_role != "youngster" else "scout_female"
	var shopper2 := _MedBayWaitingNPC.new()
	shopper2.name = "MartSecondShopperNPC"
	shopper2.pixel_font = pixel_font
	shopper2.speaker_name_override = "Rookie Shopper Pip" if second_role == "youngster" else "Field Scout Talia"
	shopper2.custom_line_override = "If you buy 10 Pokeballs at once or check the Field Gear shelves, you'll never get caught short when a Shiny pops up!"
	shopper2.position = Vector2(-36,40)
	shopper2.enable_stroll = true
	shopper2.stroll_axis = Vector2.RIGHT
	shopper2.stroll_dist_px = 4.0
	shopper2.set_meta("character_role", second_role)
	shopper2.set_meta("base_facing", Vector2.LEFT)
	parent.add_child(shopper2)

	var mart_pet := AmbientTownCreature.new()
	mart_pet.name = "MartMascotCreature"
	mart_pet.species_id = "trilobug"
	mart_pet.display_name = "Shop Trilobug"
	mart_pet.behavior = "sniff"
	mart_pet.sprite_height_m = 0.72
	mart_pet.position = Vector2(83,46) if plan.gear.x < 0 and plan.display.x < 60 else Vector2(-85,42)
	mart_pet.flavor_lines = PackedStringArray([
		"The shopkeeper's cheerful Trilobug wiggles its antennae near the freshly polished Pokeball display!",
	])
	parent.add_child(mart_pet)
	_preset_ambient_creatures.append(mart_pet)


func _resolve_active_trial_id() -> String:
	var local_tid := trial_id.strip_edges().to_lower()
	if local_tid == "trial_01_taro":
		return "trial_01_taro"
	if GameState != null:
		var gym_tid: String = GameState.current_gym_trial_id.strip_edges().to_lower()
		if not gym_tid.is_empty():
			return gym_tid
		var active_tid: String = GameState.active_trial_id.strip_edges().to_lower()
		if not active_tid.is_empty():
			return active_tid
	return local_tid


func _build_trial_arena_preset(parent: Node2D) -> void:
	# 1. ProgressionGate Energy Barrier gating access to the Warden pedestal
	var barrier := ProgressionGate.new()
	barrier.name = "TrialEnergyBarrier"
	var effective_tid: String = _resolve_active_trial_id()
	var trial_meta: Dictionary = GameState.get_trial_data(effective_tid)
	var tprof: Dictionary = GymArenas.get_trial_profile(effective_tid)
	var trial_idx: int = 0
	for i in range(GameState.APEX_TRIALS.size()):
		if str(GameState.APEX_TRIALS[i].get("trial_id", "")) == str(trial_meta.get("trial_id", effective_tid)):
			trial_idx = i
			break

	barrier.gate_id = "%s_barrier" % effective_tid
	barrier.required_flag = trial_gate_required_flag
	barrier.required_trials_count = maxi(trial_gate_required_trials, trial_idx)
	barrier.blocked_message = "Complete Professor von Valencius's briefing or earn %d Apex Emblem(s) to challenge this Trial!" % barrier.required_trials_count
	barrier.callout_font = pixel_font
	barrier.position = Vector2(0.0, 34.0)
	_attach_box_collider(barrier, Vector2(room_size.x - 40.0, 12.0))
	var barrier_vis := _EnergyBarrierVisual.new()
	barrier_vis.width = room_size.x - 40.0
	barrier_vis.accent = trial_meta.get("emblem_color", tprof.get("accent", accent_color)) as Color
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
	warden.set_meta("character_role", str(tprof.get("warden_role", "warden_taro")))
	warden.set_meta("hd2d_dais_y", float(tprof.get("dais_y", 0.44)))
	parent.add_child(warden)


func _build_residence_workshop_preset(parent: Node2D) -> void:
	var prof := _resolve_residence_profile()
	_residence_partner = null
	var plan := ResidencePlan.for_room(_resolve_residence_theme(), _resolve_active_building_id())

	# 1. Move Reminder Specialist Terminal (opens MoveReminderPopup)
	var reminder := _MoveReminderStation.new()
	reminder.name = "MoveReminderStation"
	reminder.accent = accent_color
	reminder.secondary = secondary_accent
	reminder.pixel_font = pixel_font
	reminder.position = plan.desk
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
	resident.position = plan.get("host", res_pos)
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
		pet.position = plan.get("pet", prof.get("pet_pos", Vector2(26.0, -16.0)))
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
	pod.position = plan.get("gift", Vector2(68, -24))
	_attach_box_collider(pod, Vector2(16.0, 14.0))
	_attach_supply_pod_visual(pod, secondary_accent, accent_color)
	parent.add_child(pod)

	# 4. Cozy Rest-Cabin Bed (full party heal + Berry regrowth step!), Indoor Bench & Unique Bookshelf
	var rest_bed := BedInteractable.new()
	rest_bed.name = "ResidenceRestBed"
	rest_bed.bed_id = "residence_rest_bed_" + str(prof.get("resident_id", "default"))
	rest_bed.bed_title = "REST LOUNGE" if plan.public_room else "REST CABIN BED"
	rest_bed.position = plan.rest
	rest_bed.bed_size = Vector2(36.0, 24.0)
	rest_bed.sleep_pos_offset = Vector2(0.0, -2.0)
	rest_bed.wake_pos_offset = plan.wake
	rest_bed.draw_2d_bed = true
	rest_bed.pixel_font = pixel_font
	parent.add_child(rest_bed)

	var indoor_bench := BenchInteractable.new()
	indoor_bench.name = "ResidenceIndoorBench"
	indoor_bench.bench_id = "residence_bench"
	indoor_bench.position = plan.seat
	indoor_bench.bench_size = Vector2(24.0, 10.0)
	indoor_bench.seat_facing = Vector2.UP
	indoor_bench.stand_up_offset = plan.stand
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
	shelf.position = plan.get("shelf", Vector2(-84, -48))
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

	# Solid 1:1 colliders for corner potted ferns in Residence / Rory's House!
	var res_props := StaticBody2D.new()
	res_props.name = "ResidenceFurnitureColliders"
	res_props.collision_layer = 2
	res_props.collision_mask = 0
	parent.add_child(res_props)
	if plan.has("divider"):
		_add_wall_segment(res_props, plan.divider)
		_add_wall_segment(res_props, Rect2(plan.display - Vector2(14,9), Vector2(28,18)))
		_add_wall_segment(res_props, Rect2(plan.gift - Vector2(9,8), Vector2(18,16)))
		_add_wall_segment(res_props, Rect2(plan.desk - Vector2(17,9), Vector2(34,18)))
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

	var shop_title: String = "OCHRE TOWN TECH-MART"
	var use_warm_greeting: bool = false
	var greeting := ""
	var accent: Color = Color(0.22, 0.72, 1.0)
	var secondary: Color = Color(1.0, 0.82, 0.26)
	var pixel_font: Font = null
	var _active_shop: ShopPopup = null
	var _greeting_layer: CanvasLayer = null
	var _player: OverworldPlayer = null
	var _greeting_opened_msec: int = 0
	var _shop_btn: Button = null
	var _bye_btn: Button = null

	func _ready() -> void:
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		# Match the 2.34 × 0.64 m till in the HD-2D room at 32 px per metre.
		shape.size = Vector2(74.0, 20.0) if use_warm_greeting else Vector2(52.0, 20.0)
		if use_warm_greeting:
			col.position.y = 5.0
		col.shape = shape
		add_child(col)

	func _exit_tree() -> void:
		_close_greeting_only()
		if is_instance_valid(_active_shop):
			_active_shop.queue_free()
			_active_shop = null
		if is_instance_valid(_player):
			_player.set_movement_locked(false)
			_player = null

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
		_greeting_opened_msec = Time.get_ticks_msec()
		var dlg := DialogueDatabase.get_dialogue("medbay_mart_clerk")
		var lines: PackedStringArray = dlg.get("lines", PackedStringArray(["Welcome! Stocking up on Pokeballs or Medicine before heading out to Route 1?"])) as PackedStringArray
		var msg := str(lines[0]) if not lines.is_empty() else "Welcome! Stocking up on Pokeballs or Medicine before heading out to Route 1?"
		if not greeting.is_empty():
			msg = greeting
		_greeting_layer = CanvasLayer.new()
		_greeting_layer.name = "TechMartGreetingLayer"
		_greeting_layer.layer = 66
		add_child(_greeting_layer)
		MesozoicUIStyle.push_modal_overlay(_greeting_layer)
		var panel := PanelContainer.new()
		panel.position = Vector2(22.0, 154.0)
		panel.size = Vector2(340.0, 76.0)
		panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 7.0, 10.0, 7.0))
		_greeting_layer.add_child(panel)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		panel.add_child(hb)
		var clerk_tex := BW2CharacterSprite.load_portrait("mart_clerk")
		if clerk_tex != null:
			var pb := PanelContainer.new()
			pb.custom_minimum_size = Vector2(44.0, 44.0)
			pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			pb.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_bronze", 4.0, 4.0, 4.0, 4.0))
			hb.add_child(pb)
			var tr := TextureRect.new()
			tr.texture = clerk_tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.custom_minimum_size = Vector2(36.0, 36.0)
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			pb.add_child(tr)
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 4)
		hb.add_child(vb)
		var fnt: Font = pixel_font if pixel_font != null else MesozoicUIStyle.get_pixel_font()
		var sp := Label.new()
		sp.text = "TECH-MART CLERK"
		if fnt != null:
			sp.add_theme_font_override("font", fnt)
		sp.add_theme_font_size_override("font_size", 6)
		sp.add_theme_color_override("font_color", Color("#FFE28A"))
		vb.add_child(sp)
		var body := Label.new()
		body.text = msg
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if fnt != null:
			body.add_theme_font_override("font", fnt)
		body.add_theme_font_size_override("font_size", 5)
		body.add_theme_color_override("font_color", Color("#F5EFE6"))
		vb.add_child(body)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		vb.add_child(row)
		var shop_btn := _make_clerk_btn("BROWSE SHOP", Color("#FFB84D"), true)
		var bye_btn := _make_clerk_btn("MAYBE LATER [ESC]", Color(0.62, 0.66, 0.72), false)
		row.add_child(shop_btn)
		row.add_child(bye_btn)
		_shop_btn = shop_btn
		_bye_btn = bye_btn
		var nav_row: Array[Control] = [shop_btn, bye_btn]
		UIFocusHelper.ensure_focus_mode_all(nav_row)
		UIFocusHelper.wire_horizontal_row(nav_row, true)
		shop_btn.call_deferred("grab_focus")
		shop_btn.pressed.connect(func() -> void:
			_close_greeting_only()
			_launch_shop_popup()
		)
		bye_btn.pressed.connect(func() -> void:
			if AudioManager != null:
				AudioManager.play_ui_sfx("cancel")
			_close_greeting_only()
			_on_shop_closed()
		)

	func _close_greeting_only() -> void:
		_shop_btn = null
		_bye_btn = null
		if is_instance_valid(_greeting_layer):
			MesozoicUIStyle.pop_modal_overlay(_greeting_layer)
			_greeting_layer.queue_free()
			_greeting_layer = null

	func _unhandled_input(event: InputEvent) -> void:
		if not is_instance_valid(_greeting_layer):
			return
		if Time.get_ticks_msec() - _greeting_opened_msec < 120:
			return
		var is_joy_b := event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
		if event.is_action_pressed("ui_cancel") or is_joy_b:
			get_viewport().set_input_as_handled()
			if is_instance_valid(_bye_btn):
				_bye_btn.pressed.emit()
			else:
				_close_greeting_only()
				_on_shop_closed()
			return
		if event is InputEventKey:
			var k := event as InputEventKey
			if k.pressed and not k.echo:
				if k.keycode in [KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT]:
					if is_instance_valid(_shop_btn) and is_instance_valid(_bye_btn):
						get_viewport().set_input_as_handled()
						if _shop_btn.has_focus():
							_bye_btn.grab_focus()
						else:
							_shop_btn.grab_focus()
				elif k.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
					get_viewport().set_input_as_handled()
					if is_instance_valid(_bye_btn) and _bye_btn.has_focus():
						_bye_btn.pressed.emit()
					elif is_instance_valid(_shop_btn):
						_shop_btn.pressed.emit()
		elif event is InputEventJoypadButton:
			var jb := event as InputEventJoypadButton
			if jb.pressed and jb.button_index == JOY_BUTTON_A:
				get_viewport().set_input_as_handled()
				if is_instance_valid(_bye_btn) and _bye_btn.has_focus():
					_bye_btn.pressed.emit()
				elif is_instance_valid(_shop_btn):
					_shop_btn.pressed.emit()

	func _make_clerk_btn(txt: String, _border_col: Color, is_primary: bool = false) -> Button:
		var b := Button.new()
		b.text = txt
		b.custom_minimum_size = Vector2(0.0, 16.0)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var fnt: Font = pixel_font if pixel_font != null else MesozoicUIStyle.get_pixel_font()
		MesozoicUIStyle.style_bronze_button(b, fnt, 5, is_primary, false)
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
	var speaker_name_override: String = ""
	var custom_line_override: String = ""
	var enable_stroll: bool = false
	var stroll_axis: Vector2 = Vector2.DOWN
	var stroll_dist_px: float = 14.0
	var is_walking: bool = false
	var current_facing: Vector2 = Vector2.LEFT
	var _dlg_layer: CanvasLayer = null
	var _player: OverworldPlayer = null
	var _opened_at_msec: int = 0
	var _home_pos: Vector2 = Vector2.ZERO
	var _dir_sign: float = 1.0
	var _timer: float = 1.6
	var _rng := RandomNumberGenerator.new()

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(14.0, 14.0)
		col.shape = shape
		add_child(col)
		_home_pos = position
		var bf: Variant = get_meta("base_facing", Vector2.LEFT)
		current_facing = (bf as Vector2) if (bf is Vector2) else Vector2.LEFT
		_rng.seed = absi((name + speaker_name_override + str(int(position.x))).hash()) + 1993
		_timer = _rng.randf_range(1.2, 2.8)

	func _process(delta: float) -> void:
		if is_instance_valid(_dlg_layer) or (GameState != null and GameState.is_pause_menu_open) or (MesozoicUIStyle != null and MesozoicUIStyle.is_any_dialogue_open()):
			is_walking = false
			return
		var pl: OverworldPlayer = null
		if is_inside_tree() and get_tree() != null:
			var rp := get_tree().get_first_node_in_group("player")
			if rp is OverworldPlayer:
				pl = rp as OverworldPlayer
		if is_instance_valid(pl) and global_position.distance_to(pl.global_position) <= 34.0:
			is_walking = false
			var dp := pl.global_position - global_position
			if dp.length_squared() > 1.0:
				current_facing = Vector2.RIGHT if absf(dp.x) >= absf(dp.y) and dp.x >= 0.0 else (Vector2.LEFT if absf(dp.x) >= absf(dp.y) else (Vector2.DOWN if dp.y >= 0.0 else Vector2.UP))
			return
		if not enable_stroll:
			is_walking = false
			_timer -= delta
			if _timer <= 0.0:
				_timer = _rng.randf_range(2.2, 4.4)
				var dirs: Array[Vector2] = [Vector2.LEFT, Vector2.DOWN, Vector2.UP, Vector2.LEFT]
				current_facing = dirs[_rng.randi() % dirs.size()]
			return
		if _timer > 0.0:
			_timer -= delta
			is_walking = false
			return
		var target := _home_pos + stroll_axis * (_dir_sign * stroll_dist_px)
		var diff := target - position
		var dist := diff.length()
		if dist <= 2.0:
			position = target
			_dir_sign = -_dir_sign
			is_walking = false
			var bf: Variant = get_meta("base_facing", Vector2.LEFT)
			current_facing = (bf as Vector2) if (bf is Vector2) else Vector2.LEFT
			_timer = _rng.randf_range(2.0, 3.8)
			return
		var sd := diff / maxf(0.001, dist)
		var next_p := position + sd * minf(dist, 20.0 * delta)
		var par := get_parent()
		var next_global: Vector2 = (par as Node2D).to_global(next_p) if par is Node2D else next_p
		if is_instance_valid(pl) and next_global.distance_to(pl.global_position) < 28.0:
			is_walking = false
			return
		var w2d := get_world_2d()
		if w2d != null and w2d.direct_space_state != null:
			var q := PhysicsRayQueryParameters2D.create(global_position, next_global, 1 | 2 | 4)
			q.exclude = [get_rid()]
			q.collide_with_bodies = true
			q.collide_with_areas = false
			if not w2d.direct_space_state.intersect_ray(q).is_empty():
				_dir_sign = -_dir_sign
				is_walking = false
				_timer = _rng.randf_range(1.4, 2.6)
				return
		position = next_p
		is_walking = true
		current_facing = Vector2.RIGHT if absf(sd.x) >= absf(sd.y) and sd.x >= 0.0 else (Vector2.LEFT if absf(sd.x) >= absf(sd.y) else (Vector2.DOWN if sd.y >= 0.0 else Vector2.UP))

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
		var spk := speaker_name_override if not speaker_name_override.strip_edges().is_empty() else "Resting Scout"
		var msg := custom_line_override.strip_edges()
		if msg.is_empty():
			var dlg := DialogueDatabase.get_dialogue("medbay_waiting_npc")
			var lines: PackedStringArray = dlg.get("lines", PackedStringArray(["There's nothing better than hearing that healing chime after a rough stretch on Route 1. Have you checked out the Guild Desk upstairs yet?"])) as PackedStringArray
			msg = str(lines[0]) if not lines.is_empty() else ""
		if DisplayServer.get_name() == "headless" or not is_inside_tree():
			return { "ok": true, "speaker": spk, "text": msg }
		if is_instance_valid(_dlg_layer):
			return { "ok": true, "speaker": spk, "text": msg }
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
		sp.text = spk.to_upper()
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
		return { "ok": true, "speaker": spk, "text": msg }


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
		add_to_group("wall_posters")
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

	func interact(player: OverworldPlayer = null) -> void:
		BattleSFX.play_cue("confirm", self)
		if is_instance_valid(_toast_layer):
			_toast_layer.queue_free()
			_toast_layer = null
		HD2DDialogueBox.show_quick_dialogue(self, poster_title, poster_flavor, "", player)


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
		rect.size = Vector2(44.0, 24.0)
		col.shape = rect
		add_child(col)
		queue_redraw()

	func get_interact_prompt() -> String:
		return "Climb Stairs to 2F Lounge"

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


class _MedBayMoveNameSpecialist extends StaticBody2D:
	## Med-Bay 1F Left-Wing Specialist Counter (replaces redundant Tech-Mart Clerk!).
	## Offers instant Move Relearner (OverworldPauseMenu.MoveReminderPopup) & Name Rater (NameRaterModal)!
	var pixel_font: Font = null
	var _menu_layer: CanvasLayer = null
	var _active_popup: Node = null
	var _player: OverworldPlayer = null
	var _opened_msec: int = 0
	var _btns: Array[Button] = []

	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(26.0, 52.0)
		col.shape = shape
		add_child(col)

	func _exit_tree() -> void:
		_close_all()

	func get_interact_prompt() -> String:
		return "Talk to Specialist Maren (Moves & Names)"

	func interact(player: OverworldPlayer = null) -> void:
		if is_instance_valid(_menu_layer) or is_instance_valid(_active_popup):
			return
		_player = player
		if is_instance_valid(_player):
			_player.set_movement_locked(true)
		if DisplayServer.get_name() == "headless" or not is_inside_tree():
			if is_instance_valid(_player):
				_player.set_movement_locked(false)
			return
		_open_specialist_menu()

	func _open_specialist_menu() -> void:
		if AudioManager != null:
			AudioManager.play_ui_sfx("dialogue")
		_opened_msec = Time.get_ticks_msec()
		_menu_layer = CanvasLayer.new()
		_menu_layer.name = "MedBaySpecialistMenuLayer"
		_menu_layer.layer = 66
		add_child(_menu_layer)
		MesozoicUIStyle.push_modal_overlay(_menu_layer)

		var panel := PanelContainer.new()
		panel.position = Vector2(22.0, 154.0)
		panel.size = Vector2(340.0, 76.0)
		panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 7.0, 10.0, 7.0))
		_menu_layer.add_child(panel)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		panel.add_child(hb)

		var por_tex := BW2CharacterSprite.load_portrait("relic_appraiser")
		if por_tex != null:
			var pb := PanelContainer.new()
			pb.custom_minimum_size = Vector2(44.0, 44.0)
			pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			pb.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_bronze", 4.0, 4.0, 4.0, 4.0))
			hb.add_child(pb)
			var tr := TextureRect.new()
			tr.texture = por_tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.custom_minimum_size = Vector2(36.0, 36.0)
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			pb.add_child(tr)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 4)
		hb.add_child(vb)

		var fnt: Font = pixel_font if pixel_font != null else MesozoicUIStyle.get_pixel_font()
		var sp := Label.new()
		sp.text = "SPECIALIST MAREN · MOVES & NAMES"
		if fnt != null:
			sp.add_theme_font_override("font", fnt)
		sp.add_theme_font_size_override("font_size", 6)
		sp.add_theme_color_override("font_color", Color("#76F0C8"))
		vb.add_child(sp)

		var has_party: bool = GameState != null and not GameState.party.is_empty()
		var body := Label.new()
		body.text = "Welcome! I can help your partners recall forgotten techniques or give them a brand-new nickname!" if has_party else "Welcome! Once you receive your first partner from Prof. von Valencius, stop by anytime to relearn moves or bestow nicknames!"
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if fnt != null:
			body.add_theme_font_override("font", fnt)
		body.add_theme_font_size_override("font_size", 5)
		body.add_theme_color_override("font_color", Color("#F5EFE6"))
		vb.add_child(body)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)
		vb.add_child(row)

		if not has_party:
			var b_ok := _make_btn("GOT IT! [E]", true, fnt)
			row.add_child(b_ok)
			_btns = [b_ok]
			b_ok.call_deferred("grab_focus")
			b_ok.pressed.connect(_close_all)
			return

		var b_move := _make_btn("MOVE RELEARNER", true, fnt)
		var b_name := _make_btn("NAME RATER", true, fnt)
		var b_bye := _make_btn("NOT NOW [ESC]", false, fnt)
		row.add_child(b_move)
		row.add_child(b_name)
		row.add_child(b_bye)
		_btns = [b_move, b_name, b_bye]

		var nav: Array[Control] = [b_move, b_name, b_bye]
		UIFocusHelper.ensure_focus_mode_all(nav)
		UIFocusHelper.wire_horizontal_row(nav, true)
		b_move.call_deferred("grab_focus")

		b_move.pressed.connect(func() -> void:
			_close_menu_only()
			var pop := OverworldPauseMenu.MoveReminderPopup.new(0, fnt)
			_active_popup = pop
			pop.closed.connect(_on_subpopup_closed)
			add_child(pop)
		)
		b_name.pressed.connect(func() -> void:
			_close_menu_only()
			var nr := NameRaterModal.new()
			_active_popup = nr
			nr.closed.connect(_on_subpopup_closed)
			add_child(nr)
		)
		b_bye.pressed.connect(_close_all)

	func _make_btn(label_txt: String, accent_b: bool, fnt: Font) -> Button:
		var b := Button.new()
		b.text = label_txt
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0.0, 16.0)
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if fnt != null:
			b.add_theme_font_override("font", fnt)
		b.add_theme_font_size_override("font_size", 5)
		b.add_theme_color_override("font_color", Color("#FFF8E2") if accent_b else Color("#D0C8B8"))
		b.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected" if accent_b else "plaque_slate_row", 6.0, 2.0, 6.0, 2.0))
		b.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("header_bronze_bar" if accent_b else "plaque_slate_hover", 6.0, 2.0, 6.0, 2.0))
		b.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("header_bronze_bar", 6.0, 2.0, 6.0, 2.0))
		return b

	func _unhandled_input(event: InputEvent) -> void:
		if not is_instance_valid(_menu_layer):
			return
		if Time.get_ticks_msec() - _opened_msec < 120:
			return
		var is_joy_b := event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
		if event.is_action_pressed("ui_cancel") or is_joy_b:
			get_viewport().set_input_as_handled()
			_close_all()
			return
		if event is InputEventKey:
			var k := event as InputEventKey
			if k.pressed and not k.echo:
				if k.keycode in [KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT] and _btns.size() > 1:
					get_viewport().set_input_as_handled()
					var cur_idx := 0
					for i in range(_btns.size()):
						if is_instance_valid(_btns[i]) and _btns[i].has_focus():
							cur_idx = i
							break
					var step := -1 if k.keycode in [KEY_A, KEY_LEFT] else 1
					var nxt := posmod(cur_idx + step, _btns.size())
					if is_instance_valid(_btns[nxt]):
						_btns[nxt].grab_focus()
					return
				if k.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
					for b in _btns:
						if is_instance_valid(b) and b.has_focus():
							get_viewport().set_input_as_handled()
							b.pressed.emit()
							return
					if not _btns.is_empty() and is_instance_valid(_btns[0]):
						get_viewport().set_input_as_handled()
						_btns[0].pressed.emit()
						return
		elif event is InputEventJoypadButton:
			var jb := event as InputEventJoypadButton
			if jb.pressed and jb.button_index == JOY_BUTTON_A:
				for b in _btns:
					if is_instance_valid(b) and b.has_focus():
						get_viewport().set_input_as_handled()
						b.pressed.emit()
						return

	func _close_menu_only() -> void:
		if is_instance_valid(_menu_layer):
			MesozoicUIStyle.pop_modal_overlay(_menu_layer)
			_menu_layer.queue_free()
			_menu_layer = null
		_btns.clear()

	func _on_subpopup_closed() -> void:
		if is_instance_valid(_active_popup):
			_active_popup.queue_free()
		_active_popup = null
		if is_instance_valid(_player):
			_player.set_movement_locked(false)
			_player = null

	func _close_all() -> void:
		_close_menu_only()
		if is_instance_valid(_active_popup):
			_active_popup.queue_free()
			_active_popup = null
		if is_instance_valid(_player):
			_player.set_movement_locked(false)
			_player = null

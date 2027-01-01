class_name EpochCitadelHub
extends BuildingInterior

## Gen 5 (Black 2 & White 2) Paleo-Tech Epoch Citadel Central Plaza.
## Features 4 any-order Epoch Council chamber portals (Magnus, Pearl, Hugo, Dolores)
## with pulsing era conduit beacons that lock into solid gold once cleared,
## a central storm-glass elevator to ApexObservatory (unlocked at 4/4 cleared),
## and a run-commitment exit confirmation modal when leaving mid-gauntlet.

signal chamber_entered(councilor_id: String, scene_path: String)
signal chamber_reentry_blocked(councilor_id: String)
signal elevator_blocked(cleared_count: int, total_count: int)
signal elevator_ascended(target_scene: String)
signal leave_confirm_opened
signal citadel_abandoned

const Hall := preload("res://scripts/hd2d/citadel_art.gd")
const CHAMBER_SPECS: Array[Dictionary] = [
	{
		"councilor_id": "kaelen",
		"label": "MAGNUS",
		"era": "TRIASSIC",
		"pos": Hall.DOORS.kaelen,
		"color": Color(1.0, 0.44, 0.16),
		"scene_path": "res://overworld/chambers/council_kaelen.tscn",
	},
	{
		"councilor_id": "lyra",
		"label": "PEARL",
		"era": "JURASSIC",
		"pos": Hall.DOORS.lyra,
		"color": Color(0.26, 0.92, 0.48),
		"scene_path": "res://overworld/chambers/council_lyra.tscn",
	},
	{
		"councilor_id": "vance",
		"label": "HUGO",
		"era": "CRETACEOUS",
		"pos": Hall.DOORS.vance,
		"color": Color(0.18, 0.90, 1.0),
		"scene_path": "res://overworld/chambers/council_vance.tscn",
	},
	{
		"councilor_id": "petra",
		"label": "DOLORES",
		"era": "TECTONIC",
		"pos": Hall.DOORS.petra,
		"color": Color(0.96, 0.72, 0.24),
		"scene_path": "res://overworld/chambers/council_petra.tscn",
	},
]

@export_group("Epoch Citadel Routing")
@export_file("*.tscn") var observatory_scene_path: String = "res://overworld/apex_observatory.tscn"
@export var perform_scene_change: bool = true

var chamber_portals: Dictionary = {} # councilor_id -> _ChamberPortalNode
var central_elevator: _CitadelElevatorNode = null
var league_nurse_npc: Node2D = null
var league_mart_npc: Node2D = null
var league_guide_npc: Node2D = null

var _hub_hud_layer: CanvasLayer = null
var _status_banner_panel: PanelContainer = null
var _status_label: Label = null
var _toast_label: Label = null
var _toast_tween: Tween = null
var _hub_triggers_armed: bool = false
var _confirm_layer: CanvasLayer = null
var _confirm_yes_btn: Button = null
var _confirm_no_btn: Button = null
var _portal_busy: bool = false
var _citadel_dlg_layer: CanvasLayer = null
var _citadel_shop: ShopPopup = null


func _ready() -> void:
	interior_preset = "custom"
	hd2d_room_kind_override = "epoch_citadel_hub"
	if room_size.x <= 16.0 or room_size.y <= 16.0:
		room_size = Hall.HALL_SIZE
	if accent_color.a <= 0.01:
		accent_color = Color(0.20, 0.92, 1.0)
	if secondary_accent.a <= 0.01:
		secondary_accent = Color(1.0, 0.78, 0.26)
	override_follower_policy = true
	allow_follower = true
	_title_text = "EPOCH CITADEL PLAZA"

	super._ready()
	if GameState != null:
		GameState.mark_zone_visited("epoch_citadel_hub", false, false)
		GameState.set_flag("map_discovered_epoch_citadel_hub", true, false)
	_build_citadel_hud()
	if not GameState.citadel_run_changed.is_connected(_on_citadel_run_changed):
		GameState.citadel_run_changed.connect(_on_citadel_run_changed)
	refresh_hub_state()
	call_deferred("_arm_hub_triggers")


func _arm_hub_triggers() -> void:
	if not is_inside_tree():
		return
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	await get_tree().physics_frame
	if is_inside_tree():
		_hub_triggers_armed = true


func _exit_tree() -> void:
	if GameState.citadel_run_changed.is_connected(_on_citadel_run_changed):
		GameState.citadel_run_changed.disconnect(_on_citadel_run_changed)


func _populate_preset_contents() -> void:
	if entities_layer.get_node_or_null("CitadelPlaza") != null:
		return
	var plaza := Node2D.new()
	plaza.name = "CitadelPlaza"
	plaza.y_sort_enabled = true
	plaza.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	entities_layer.add_child(plaza)
	preload("res://scripts/hd2d/branch_exhibits.gd").place(plaza, _resolve_active_building_id(), pixel_font)

	# Keep the central red carpet open, with service counters off both sides.
	for side in [-1, 1]:
		for item in [[Vector2(side * 112, 135), Vector2(73, 15)], [Vector2(side * 262, 152), Vector2(22, 22)], [Vector2(side * 254, 0), Vector2(28, 26)]]:
			var fixture := StaticBody2D.new()
			fixture.position = item[0]
			_attach_box_collider(fixture, item[1])
			add_child(fixture)

	# 1. Four Any-Order Chamber Portals around the central plaza
	chamber_portals.clear()
	for spec in CHAMBER_SPECS:
		var cid: String = str(spec["councilor_id"])
		var portal := _ChamberPortalNode.new()
		portal.name = "Portal_%s" % cid.capitalize()
		portal.councilor_id = cid
		portal.councilor_label = str(spec["label"])
		portal.era_label = str(spec["era"])
		portal.era_color = spec["color"] as Color
		portal.target_scene_path = str(spec["scene_path"])
		portal.position = spec["pos"] as Vector2
		portal.owner_hub = self
		plaza.add_child(portal)
		chamber_portals[cid] = portal

	# 2. Central Storm-Glass Elevator to Apex Observatory
	central_elevator = _CitadelElevatorNode.new()
	central_elevator.name = "CentralStormGlassElevator"
	central_elevator.position = Hall.LIFT
	central_elevator.owner_hub = self
	plaza.add_child(central_elevator)

	# 3. Classic Pokémon League Reception Foyer: Pre-Gauntlet Med-Nurse, Quartermaster Mart & League Guide Clyde!
	league_nurse_npc = _CitadelLobbyNPC.new()
	league_nurse_npc.name = "CitadelLeagueNurse"
	league_nurse_npc.npc_role = "nurse"
	league_nurse_npc.owner_hub = self
	league_nurse_npc.position = Vector2(-112, 158)
	league_nurse_npc.set_meta("character_role", "med_nurse")
	league_nurse_npc.set_meta("base_facing", Vector2.RIGHT)
	plaza.add_child(league_nurse_npc)

	league_mart_npc = _CitadelLobbyNPC.new()
	league_mart_npc.name = "CitadelLeagueMart"
	league_mart_npc.npc_role = "mart"
	league_mart_npc.owner_hub = self
	league_mart_npc.position = Vector2(112, 158)
	league_mart_npc.set_meta("character_role", "mart_clerk")
	league_mart_npc.set_meta("base_facing", Vector2.LEFT)
	plaza.add_child(league_mart_npc)

	league_guide_npc = _CitadelLobbyNPC.new()
	league_guide_npc.name = "CitadelLeagueGuide"
	league_guide_npc.npc_role = "guide"
	league_guide_npc.owner_hub = self
	league_guide_npc.position = Vector2(-60, 110)
	league_guide_npc.set_meta("character_role", "trial_guide")
	league_guide_npc.set_meta("base_facing", Vector2.RIGHT)
	plaza.add_child(league_guide_npc)

	# 4. Ceremonial Accord Honor Guards, Fellow League Challengers & Sanctum Golden Gildodon!
	_extra_lobby_npcs.clear()
	_extra_lobby_creatures.clear()
	var foyer_specs: Array[Dictionary] = [
		{
			"name": "CitadelHonorGuardWest", "id": "citadel_honor_guard_w", "display": "Accord Guard Rowan",
			"role": "rowan", "pos": Vector2(-72, -158), "facing": Vector2.DOWN,
			"lines": ["Stand proud, Challenger! Once all four Epoch Councilors yield, the Storm-Glass Lift behind us ascends directly to Apex Observatory Summit!"],
		},
		{
			"name": "CitadelHonorGuardEast", "id": "citadel_honor_guard_e", "display": "Accord Guard Odessa",
			"role": "odessa", "pos": Vector2(72, -158), "facing": Vector2.DOWN,
			"lines": ["Grand Warden Ernest watched your progress all across the Kindle Isles — though rumor says your rival arrived just ahead of you!"],
		},
		{
			"name": "CitadelChallengerBram", "id": "citadel_challenger_bram", "display": "Veteran Bram",
			"role": "flint", "pos": Vector2(-207, 149), "facing": Vector2.RIGHT,
			"lines": ["See that scorch mark on my cuff? Magnus. I changed my team three times before I thought to bring a Burn Heal."],
		},
		{
			"name": "CitadelScoutTessa", "id": "citadel_scout_tessa", "display": "Challenger Tessa",
			"role": "scout_female", "pos": Vector2(207, 149), "facing": Vector2.LEFT,
			"lines": ["My little brother made me promise I'd start with Dolores. He wants to know if the vault really shakes when Ankylith takes a step."],
		},
	]
	for fspec in foyer_specs:
		var fn := DynamicLoreNPC.new()
		fn.name = str(fspec["name"])
		fn.npc_id = str(fspec["id"])
		fn.dialogue_id = fn.npc_id
		fn.npc_name = str(fspec["display"])
		fn.character_role_hint = str(fspec["role"])
		fn.prop_style = "npc"
		fn.enable_ambient_bark = false
		fn.pixel_font = pixel_font
		fn.position = fspec["pos"] as Vector2
		fn.set_meta("character_role", str(fspec["role"]))
		fn.set_meta("base_facing", fspec["facing"] as Vector2)
		fn.dialogue_by_act = { 1: fspec["lines"], 2: fspec["lines"], 3: fspec["lines"] }
		plaza.add_child(fn)
		_extra_lobby_npcs.append(fn)

	var cit_pet := AmbientTownCreature.new()
	cit_pet.name = "CitadelGoldenGildodon"
	cit_pet.species_id = "gildodon"
	cit_pet.display_name = "Citadel Gildodon"
	cit_pet.behavior = "nap"
	cit_pet.sprite_height_m = 0.84
	cit_pet.facing_flip_h = true
	cit_pet.position = Vector2(172, 158)
	cit_pet.flavor_lines = PackedStringArray([
		"The Epoch Citadel's ceremonial golden Gildodon gleams warmly under the cathedral lights and lets out a dignified hum!",
	])
	plaza.add_child(cit_pet)
	_extra_lobby_creatures.append(cit_pet)


var _extra_lobby_npcs: Array[Node] = []
var _extra_lobby_creatures: Array[Node] = []


func _get_extra_diorama_refs() -> Dictionary:
	var npcs: Array[Node] = []
	for nd in [league_nurse_npc, league_mart_npc, league_guide_npc]:
		if is_instance_valid(nd):
			npcs.append(nd)
	for ex in _extra_lobby_npcs:
		if is_instance_valid(ex):
			npcs.append(ex)
	return { "assistants": npcs, "ambient_creatures": _extra_lobby_creatures.duplicate() }


func _build_citadel_hud() -> void:
	_hub_hud_layer = CanvasLayer.new()
	_hub_hud_layer.name = "CitadelHubHUD"
	_hub_hud_layer.layer = 62
	add_child(_hub_hud_layer)

	var top_right := MarginContainer.new()
	top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top_right.offset_left = -168.0
	top_right.offset_right = -6.0
	top_right.offset_top = 6.0
	top_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_right.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hub_hud_layer.add_child(top_right)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_BEGIN
	vbox.size_flags_horizontal = Control.SIZE_SHRINK_END
	vbox.add_theme_constant_override("separation", 3)
	top_right.add_child(vbox)

	_status_banner_panel = PanelContainer.new()
	_status_banner_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	_status_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_banner_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_status_banner_panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 9.0, 4.0, 9.0, 4.0)
	)
	vbox.add_child(_status_banner_panel)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_status_label, 7, Color(1.0, 0.90, 0.42))
	_status_banner_panel.add_child(_status_label)

	var toast_panel := PanelContainer.new()
	toast_panel.name = "CitadelToastPanel"
	toast_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	toast_panel.visible = false
	toast_panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 7.0, 3.0, 7.0, 3.0)
	)
	vbox.add_child(toast_panel)

	_toast_label = Label.new()
	_toast_label.visible = false
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_toast_label, 6, Color(0.55, 0.96, 1.0))
	_toast_label.visibility_changed.connect(func() -> void:
		if is_instance_valid(toast_panel):
			toast_panel.visible = _toast_label.visible
	)
	toast_panel.add_child(_toast_label)


func _on_citadel_run_changed(_active: bool, _cleared: Array[String]) -> void:
	refresh_hub_state()


func refresh_hub_state() -> void:
	var cleared_count: int = GameState.citadel_cleared_councilors.size()
	var total_count: int = GameState.CITADEL_COUNCILOR_IDS.size()
	var all_done: bool = GameState.all_councilors_cleared()

	for raw_id in chamber_portals.keys():
		var cid: String = str(raw_id)
		var portal: _ChamberPortalNode = chamber_portals[cid] as _ChamberPortalNode
		portal.set_cleared(GameState.is_councilor_cleared(cid))

	if is_instance_valid(central_elevator):
		central_elevator.set_unlocked(all_done, cleared_count, total_count)

	if is_instance_valid(_status_label):
		if all_done:
			_status_label.text = "COUNCIL %d/%d  •  NORTH LIFT OPEN" % [cleared_count, total_count]
			_status_label.add_theme_color_override("font_color", Color(0.45, 0.98, 0.88))
		else:
			_status_label.text = "EPOCH COUNCIL: %d / %d CLEARED" % [cleared_count, total_count]
			_status_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))


func _show_toast(msg: String, col: Color = Color(0.55, 0.96, 1.0)) -> void:
	if not is_instance_valid(_toast_label):
		return
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_label.text = msg
	_toast_label.add_theme_color_override("font_color", col)
	_toast_label.visible = true
	if is_inside_tree():
		_toast_tween = create_tween()
		_toast_tween.tween_interval(3.4)
		_toast_tween.tween_callback(func() -> void:
			if is_instance_valid(_toast_label):
				_toast_label.visible = false
		)


func enter_chamber(councilor_id: String) -> bool:
	if _portal_busy or is_instance_valid(_confirm_layer):
		return false
	var key := councilor_id.strip_edges().to_lower()
	if not chamber_portals.has(key):
		return false

	# Authentic Pokémon League 8-Emblem Gate Check (respects epoch_citadel_unlocked story flag!)
	var emblems: int = GameState.get_cleared_trials_count() if GameState != null else 8
	var league_ready: bool = (
		emblems >= 8
		or (GameState != null and (
			bool(GameState.get_flag("epoch_citadel_unlocked", false))
			or GameState.is_trial_cleared("trial_08_draka")
			or GameState.citadel_run_active
		))
	)
	if not league_ready:
		BattleSFX.play_cue("cancel", self)
		_show_toast("8 APEX EMBLEMS REQUIRED FOR EPOCH COUNCIL (%d / 8)" % emblems, Color(1.0, 0.46, 0.36))
		return false

	if GameState.is_councilor_cleared(key):
		BattleSFX.play_cue("cancel", self)
		_show_toast("CHAMBER SEALED — %s ALREADY DEFEATED!" % key.to_upper(), Color(1.0, 0.82, 0.30))
		chamber_reentry_blocked.emit(key)
		return false

	_portal_busy = true
	GameState.start_citadel_run()
	if is_instance_valid(player):
		player.set_movement_locked(true)

	var portal: _ChamberPortalNode = chamber_portals[key] as _ChamberPortalNode
	BattleSFX.play_cue("door_slide", self)
	chamber_entered.emit(key, portal.target_scene_path)

	if perform_scene_change and not portal.target_scene_path.is_empty():
		await GameState.transition_to_scene(portal.target_scene_path, "", fade_duration)
	else:
		_portal_busy = false
		if is_instance_valid(player):
			player.set_movement_locked(false)
	return true


func enter_elevator() -> bool:
	if _portal_busy or is_instance_valid(_confirm_layer):
		return false

	var cleared_count: int = GameState.citadel_cleared_councilors.size()
	var total_count: int = GameState.CITADEL_COUNCILOR_IDS.size()
	if not GameState.all_councilors_cleared():
		BattleSFX.play_cue("cancel", self)
		_show_toast("ELEVATOR LOCKED — CLEAR ALL %d COUNCILORS" % total_count, Color(1.0, 0.46, 0.36))
		elevator_blocked.emit(cleared_count, total_count)
		return false

	_portal_busy = true
	if is_instance_valid(player):
		player.set_movement_locked(true)

	BattleSFX.play_cue("evolve", self)
	elevator_ascended.emit(observatory_scene_path)

	if perform_scene_change and not observatory_scene_path.is_empty():
		await GameState.transition_to_scene(observatory_scene_path, "", fade_duration)
	else:
		_portal_busy = false
		if is_instance_valid(player):
			player.set_movement_locked(false)
	return true


func is_leave_confirm_open() -> bool:
	return is_instance_valid(_confirm_layer)


func trigger_exit(triggering_player: Node2D = null, do_scene_change: bool = true) -> void:
	if _is_exiting or _portal_busy:
		return

	# Run Commitment Check: leaving mid-gauntlet requires explicit confirmation
	if GameState.citadel_run_active or not GameState.citadel_cleared_councilors.is_empty():
		_open_leave_confirmation(triggering_player, do_scene_change)
		return

	await super.trigger_exit(triggering_player, do_scene_change and perform_scene_change)


func _open_leave_confirmation(triggering_player: Node2D, do_scene_change: bool) -> void:
	if is_instance_valid(_confirm_layer):
		return
	var actor := triggering_player if is_instance_valid(triggering_player) else player
	if is_instance_valid(actor) and actor.has_method("set_movement_locked"):
		actor.call("set_movement_locked", true)

	_confirm_layer = CanvasLayer.new()
	_confirm_layer.name = "CitadelLeaveConfirm"
	_confirm_layer.layer = 88
	_confirm_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_confirm_layer)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirm_layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_confirm_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(288.0, 0.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 12.0, 9.0, 12.0, 9.0))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 7)
	panel.add_child(vbox)

	var warn := Label.new()
	warn.text = "LEAVE THE CITADEL?\nCURRENT COUNCIL PROGRESS WILL RESET."
	warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(warn, 8, Color(1.0, 0.86, 0.36))
	vbox.add_child(warn)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vbox.add_child(row)

	_confirm_yes_btn = _make_btn("YES — LEAVE", Color(0.32, 0.12, 0.14), Color(1.0, 0.42, 0.36))
	_confirm_yes_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_yes_btn.pressed.connect(confirm_leave_citadel.bind(actor, do_scene_change))
	row.add_child(_confirm_yes_btn)

	_confirm_no_btn = _make_btn("NO — STAY", Color(0.10, 0.22, 0.30), Color(0.20, 0.94, 1.0))
	_confirm_no_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_no_btn.pressed.connect(cancel_leave_citadel.bind(actor))
	row.add_child(_confirm_no_btn)

	_confirm_no_btn.grab_focus()
	BattleSFX.play_cue("parry", self)
	leave_confirm_opened.emit()


func confirm_leave_citadel(actor: Node2D = null, do_scene_change: bool = true) -> void:
	if is_instance_valid(_confirm_layer):
		_confirm_layer.queue_free()
	_confirm_layer = null
	GameState.reset_citadel_run()
	citadel_abandoned.emit()
	await super.trigger_exit(actor, do_scene_change and perform_scene_change)


func cancel_leave_citadel(actor: Node2D = null) -> void:
	if is_instance_valid(_confirm_layer):
		_confirm_layer.queue_free()
	_confirm_layer = null
	BattleSFX.play_cue("cancel", self)
	var target_actor := actor if is_instance_valid(actor) else player
	if is_instance_valid(target_actor):
		# Nudge player slightly north of the exit pad so it does not re-trigger immediately
		target_actor.global_position.y = minf(target_actor.global_position.y - 18.0, 192.0)
		if target_actor.has_method("set_movement_locked"):
			target_actor.call("set_movement_locked", false)
	_exit_grace_timer = 0.40


func _make_btn(text: String, _bg: Color, border: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 7)
	var is_danger := border.r > 0.8 and border.g < 0.6
	btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze" if is_danger else "plaque_slate_row", 8.0, 4.0, 8.0, 4.0))
	btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus" if is_danger else "plaque_slate_hover", 8.0, 4.0, 8.0, 4.0))
	btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus" if is_danger else "plaque_amber_selected", 8.0, 4.0, 8.0, 4.0))
	btn.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))
	return btn


func interact_league_nurse() -> void:
	var run_active := GameState != null and (GameState.citadel_run_active or not GameState.citadel_cleared_councilors.is_empty())
	if run_active:
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.0, -2.0)
		_show_citadel_dialogue(
			"LEAGUE MED-NURSE",
			PackedStringArray([
				"The Epoch Council gauntlet is already underway!",
				"Per Pokémon League protocol, full Med-Bay recovery is sealed between Councilors — rely on your Bag medicine until your challenge concludes!",
			]),
			"med_nurse"
		)
		return
	if GameState != null:
		GameState.heal_full_party(false)
	if AudioManager != null:
		AudioManager.play_jingle("heal_jingle")
	else:
		BattleSFX.play_cue("heal", self)
	_show_toast("PARTY FULLY RESTORED FOR THE EPOCH COUNCIL!", Color(0.45, 0.98, 0.72))
	_show_citadel_dialogue(
		"LEAGUE MED-NURSE",
		PackedStringArray([
			"Welcome to the Epoch Citadel! Your partners are restored to full fighting strength.",
			"Remember: once you step into your first Council chamber, full Med-Bay healing locks until the gauntlet ends. Good luck, challenger!",
		]),
		"med_nurse"
	)


func interact_league_mart() -> void:
	if is_instance_valid(_citadel_shop):
		return
	if is_instance_valid(player):
		player.set_movement_locked(true)
	BattleSFX.play_cue("confirm", self)
	var shop := ShopPopup.new()
	shop.pixel_font = pixel_font
	shop.shop_title = "EPOCH CITADEL QUARTERMASTER"
	shop.closed.connect(func() -> void:
		_citadel_shop = null
		if is_instance_valid(player):
			player.set_movement_locked(false)
	)
	_citadel_shop = shop
	add_child(shop)


func interact_league_guide() -> void:
	var gift_flag := "citadel_league_guide_gift_claimed"
	var already_claimed := GameState != null and bool(GameState.get_flag(gift_flag, false))
	var lines := PackedStringArray()
	if not already_claimed:
		if GameState != null:
			GameState.bag["full_restore"] = int(GameState.bag.get("full_restore", 0)) + 1
			GameState.set_flag(gift_flag, true, false)
		if AudioManager != null:
			AudioManager.play_jingle("key_item")
		lines.append("This Full Restore is yours. My first time here, I needed one more than I packed.")
	else:
		lines.append("Each win turns a gate gold. See the paths running into the shell? Those are your four keys.")
	lines.append("On the left you'll find Magnus by the flames and Pearl under the leaves. On the right, Hugo has the lightning and Dolores has the amber.")
	lines.append("Heal on the left and buy supplies on the right before you start. Win all four in any order, then ride the lift at the far end.")
	_show_citadel_dialogue("LEAGUE GUIDE CLYDE", lines, "scientist")


func _show_citadel_dialogue(speaker: String, lines: PackedStringArray, portrait_id: String = "") -> void:
	if GagEncounterManager != null and GagEncounterManager.has_method("show_gag_dialogue"):
		GagEncounterManager.show_gag_dialogue(speaker, lines, portrait_id, player)
	elif not lines.is_empty():
		_show_toast("%s: %s" % [speaker, lines[0]], Color(1.0, 0.90, 0.42))


func _style_label(lbl: Label, sz: int, col: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)


# ==============================================================================
# Procedural Chamber Portal & Central Storm-Glass Elevator Nodes
# ==============================================================================

class _ChamberPortalNode extends Area2D:
	var councilor_id: String = "kaelen"
	var councilor_label: String = "MAGNUS"
	var era_label: String = "TRIASSIC"
	var era_color: Color = Color(1.0, 0.44, 0.16)
	var target_scene_path: String = ""
	var owner_hub: EpochCitadelHub = null

	var _cleared: bool = false
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		monitoring = true
		monitorable = true
		add_to_group("interactables")
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(36.0, 26.0)
		col.shape = shape
		add_child(col)
		body_entered.connect(_on_body_entered)

	func set_cleared(val: bool) -> void:
		_cleared = val
		queue_redraw()

	func is_cleared() -> bool:
		return _cleared

	func interact(_player: OverworldPlayer = null) -> void:
		if is_instance_valid(owner_hub):
			owner_hub.enter_chamber(councilor_id)

	func _on_body_entered(body: Node) -> void:
		if body is Node2D and body.is_in_group("player") and is_instance_valid(owner_hub) and owner_hub._hub_triggers_armed:
			if (body as Node2D).global_position.distance_to(global_position) <= 36.0:
				owner_hub.enter_chamber(councilor_id)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.62 + 0.38 * sin(_t * 4.2)
		var locked_gold := Color(1.0, 0.82, 0.24)
		var active_col := locked_gold if _cleared else era_color

		# Basalt-titanium portal threshold pad
		draw_rect(Rect2(-22.0, -16.0, 44.0, 32.0), Color(0.14, 0.17, 0.24))
		draw_rect(Rect2(-22.0, -16.0, 44.0, 32.0), active_col, false, 2.0)

		# Inner glowing conduit beacon (pulsing era color when open, solid gold seal when cleared)
		if _cleared:
			draw_rect(Rect2(-18.0, -12.0, 36.0, 24.0), Color(0.28, 0.22, 0.08, 0.92))
			draw_circle(Vector2.ZERO, 8.0, locked_gold)
			draw_circle(Vector2.ZERO, 4.0, Color(1.0, 0.96, 0.72))
		else:
			draw_rect(Rect2(-18.0, -12.0, 36.0, 24.0), Color(era_color.r, era_color.g, era_color.b, 0.22 * pulse))
			draw_arc(Vector2.ZERO, 9.5 + 1.5 * pulse, 0.0, TAU, 24, Color(era_color.r, era_color.g, era_color.b, 0.92 * pulse), 2.0)
			draw_circle(Vector2.ZERO, 4.5, Color(era_color.r, era_color.g, era_color.b, 0.85))

		var f := ThemeDB.fallback_font
		var caption := ("%s ★" % councilor_label) if _cleared else councilor_label
		draw_string(f, Vector2(-24.0, -20.0), caption, HORIZONTAL_ALIGNMENT_CENTER, 48, 7, active_col.lightened(0.20))
		var sub := "CLEARED" if _cleared else era_label
		draw_string(f, Vector2(-24.0, 24.0), sub, HORIZONTAL_ALIGNMENT_CENTER, 48, 6, Color(0.84, 0.90, 0.98))


class _CitadelElevatorNode extends Area2D:
	var owner_hub: EpochCitadelHub = null
	var _unlocked: bool = false
	var _cleared_count: int = 0
	var _total_count: int = 4
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		monitoring = true
		monitorable = true
		add_to_group("interactables")
		var col := CollisionShape2D.new()
		var shape := CircleShape2D.new()
		shape.radius = 24.0
		col.shape = shape
		add_child(col)
		body_entered.connect(_on_body_entered)

	func set_unlocked(unlocked: bool, cleared: int, total: int) -> void:
		_unlocked = unlocked
		_cleared_count = cleared
		_total_count = total
		queue_redraw()

	func is_unlocked() -> bool:
		return _unlocked

	func interact(_player: OverworldPlayer = null) -> void:
		if is_instance_valid(owner_hub):
			owner_hub.enter_elevator()

	func _on_body_entered(body: Node) -> void:
		if body is Node2D and body.is_in_group("player") and is_instance_valid(owner_hub) and owner_hub._hub_triggers_armed:
			if (body as Node2D).global_position.distance_to(global_position) <= 36.0:
				owner_hub.enter_elevator()

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.60 + 0.40 * sin(_t * 5.0)
		var ring_col := Color(0.20, 0.94, 1.0) if _unlocked else Color(0.45, 0.50, 0.60)
		var amber_col := Color(1.0, 0.80, 0.24)

		# Octagonal storm-glass lift platform
		draw_circle(Vector2.ZERO, 26.0, Color(0.10, 0.14, 0.22))
		draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 32, ring_col, 2.5)
		draw_arc(Vector2.ZERO, 19.0, _t * 1.4, _t * 1.4 + TAU * 0.72, 24, amber_col if _unlocked else Color(0.32, 0.36, 0.44), 1.5)

		# Four radial councilor progress pips around the elevator rim
		for i in range(4):
			var ang := -PI * 0.75 + float(i) * (TAU * 0.25)
			var pip_pos := Vector2(cos(ang), sin(ang)) * 22.0
			var lit := i < _cleared_count
			draw_circle(pip_pos, 3.2, amber_col if lit else Color(0.20, 0.24, 0.32))

		if _unlocked:
			# Glowing vertical amber-cyan ascension lift beam
			draw_rect(Rect2(-14.0, -76.0, 28.0, 76.0), Color(0.20, 0.94, 1.0, 0.18 + 0.14 * pulse))
			draw_rect(Rect2(-7.0, -76.0, 14.0, 76.0), Color(1.0, 0.84, 0.32, 0.22 + 0.16 * pulse))
			draw_circle(Vector2.ZERO, 12.0, Color(0.26, 0.96, 1.0, 0.45 * pulse))

		var f := ThemeDB.fallback_font
		var txt := "APEX LIFT READY" if _unlocked else ("%d / %d CLEARED" % [_cleared_count, _total_count])
		draw_string(f, Vector2(-42.0, 38.0), txt, HORIZONTAL_ALIGNMENT_CENTER, 84, 7, Color(0.45, 0.98, 1.0) if _unlocked else Color(0.84, 0.88, 0.94))


class _CitadelLobbyNPC extends StaticBody2D:
	var npc_role: String = "guide" # "nurse" | "mart" | "guide"
	var owner_hub: EpochCitadelHub = null

	func _ready() -> void:
		collision_layer = 4
		collision_mask = 0
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(14.0, 12.0)
		col.shape = sh
		add_child(col)

	func interact(_player: OverworldPlayer = null) -> void:
		if not is_instance_valid(owner_hub):
			return
		match npc_role:
			"nurse":
				owner_hub.interact_league_nurse()
			"mart":
				owner_hub.interact_league_mart()
			_:
				owner_hub.interact_league_guide()

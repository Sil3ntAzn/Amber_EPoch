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
	"tech_mart": {
		"room_size": Vector2(256.0, 184.0),
		"accent_color": Color(0.22, 0.72, 1.0),
		"secondary_accent": Color(1.0, 0.82, 0.26),
		"allow_follower": true,
		"floor_base": Color(0.13, 0.16, 0.23),
		"floor_alt": Color(0.16, 0.20, 0.28),
		"wall_base": Color(0.18, 0.22, 0.31),
		"title": "SPARKCRAG TECH-MART",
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
@export_enum("paleo_lab", "med_bay", "tech_mart", "trial_arena", "residence_workshop", "custom") var interior_preset: String = "paleo_lab"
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


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("building_interiors"):
		add_to_group("building_interiors")

	_resolve_preset_defaults()
	_build_base_layers()
	_build_perimeter_walls()
	_build_exit_pad_and_spawn()
	_populate_preset_contents()
	_setup_player_and_follower()
	_setup_clamped_camera()
	if AudioManager != null:
		AudioManager.enter_scene_audio(self, "", interior_preset)

	interior_ready.emit(interior_preset)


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
	exit_pad.position = Vector2(0.0, rect.end.y - 4.0)

	var col := exit_pad.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col == null:
		col = CollisionShape2D.new()
		col.name = "CollisionShape2D"
		exit_pad.add_child(col)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(exit_pad_width, 14.0)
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
	if player.global_position.is_zero_approx() or not get_room_rect().grow(8.0).has_point(player.global_position):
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
	# 1. Circular Cryo-Healing Machine & Healer NPC (HealingSpot)
	var machine_vis := _CryoHealingMachineVisual.new()
	machine_vis.name = "CryoHealingMachine"
	machine_vis.accent = accent_color
	machine_vis.secondary = secondary_accent
	machine_vis.position = Vector2(0.0, -56.0)
	parent.add_child(machine_vis)

	var healer := HealingSpot.new()
	healer.name = "MedBayHealer"
	healer.spot_name = "AMBER-CORE MED-BAY"
	healer.spot_kind = "spring"
	healer.respawn_offset = Vector2(0.0, 26.0)
	healer.callout_font = pixel_font
	healer.position = Vector2(0.0, -32.0)
	_attach_box_collider(healer, Vector2(56.0, 18.0))
	_attach_counter_visual(healer, 56.0, 18.0, accent_color, secondary_accent, "MED-BAY HEAL")
	parent.add_child(healer)

	# 2. Holographic AmberBox Storage Terminal
	var terminal := AmberBoxTerminal.new()
	terminal.name = "AmberBoxTerminal"
	terminal.terminal_name = "AMBERBOX STORAGE TERMINAL"
	terminal.pixel_font = pixel_font
	terminal.position = Vector2(88.0, -42.0)
	_attach_box_collider(terminal, Vector2(24.0, 18.0))
	_attach_terminal_visual(terminal, secondary_accent, accent_color, "BOX")
	parent.add_child(terminal)


func _build_tech_mart_preset(parent: Node2D) -> void:
	# 1. Tech-Mart Clerk Counter wired directly to ShopPopup
	var clerk := _TechMartClerk.new()
	clerk.name = "TechMartClerk"
	clerk.shop_title = "SPARKCRAG TECH-MART"
	clerk.accent = accent_color
	clerk.secondary = secondary_accent
	clerk.pixel_font = pixel_font
	clerk.position = Vector2(-46.0, -30.0)
	parent.add_child(clerk)

	# 2. Illuminated Holographic Display Shelves (Vitamins, EV Berries, Orbs, Relics)
	var shelves: Array[Dictionary] = [
		{ "pos": Vector2(56.0, -34.0), "label": "ORBS / VITAMINS" },
		{ "pos": Vector2(56.0, 16.0),  "label": "BERRIES / RELICS" },
	]
	for idx in range(shelves.size()):
		var shelf := StaticBody2D.new()
		shelf.name = "HoloDisplayRack_%d" % idx
		shelf.position = shelves[idx]["pos"] as Vector2
		_attach_box_collider(shelf, Vector2(64.0, 16.0))
		_attach_counter_visual(shelf, 64.0, 16.0, accent_color, secondary_accent, str(shelves[idx]["label"]))
		parent.add_child(shelf)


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
	# 1. Move Reminder Specialist Terminal (opens MoveReminderPopup)
	var reminder := _MoveReminderStation.new()
	reminder.name = "MoveReminderStation"
	reminder.accent = accent_color
	reminder.secondary = secondary_accent
	reminder.pixel_font = pixel_font
	reminder.position = Vector2(-56.0, -34.0)
	parent.add_child(reminder)

	# 2. Lore Specialist NPC
	var specialist := StoryNPC.new()
	specialist.name = "WorkshopSpecialist"
	specialist.cast_role = "npc"
	specialist.display_name = "Paleo-Tech Archivist"
	specialist.default_lines = [
		"Every Amber-Core building fuses Mesozoic basalt foundations with titanium solar conduits.",
		"Use the Move Reminder console on the left to restore forgotten techniques anytime!",
	]
	specialist.position = Vector2(8.0, -32.0)
	_attach_box_collider(specialist, Vector2(18.0, 14.0))
	_attach_npc_visual(specialist, Color(0.36, 0.72, 0.56), secondary_accent, "TECH")
	parent.add_child(specialist)

	# 3. One-Time OverworldPickup Supply Pod (auto-frees in _ready if already collected)
	var pod := OverworldPickup.new()
	pod.name = "WorkshopSupplyPod"
	pod.pickup_id = workshop_pickup_id
	pod.item_id = workshop_pickup_item_id
	pod.quantity = maxi(1, workshop_pickup_quantity)
	pod.callout_font = pixel_font
	pod.position = Vector2(68.0, -24.0)
	_attach_box_collider(pod, Vector2(16.0, 14.0))
	_attach_supply_pod_visual(pod, secondary_accent, accent_color)
	parent.add_child(pod)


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
		shape.size = Vector2(26.0, 18.0)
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

	var shop_title: String = "SPARKCRAG TECH-MART"
	var accent: Color = Color(0.22, 0.72, 1.0)
	var secondary: Color = Color(1.0, 0.82, 0.26)
	var pixel_font: Font = null
	var _active_shop: ShopPopup = null
	var _player: OverworldPlayer = null

	func _ready() -> void:
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(52.0, 20.0)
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
		if is_instance_valid(_active_shop):
			return
		_player = player
		if is_instance_valid(_player):
			_player.set_movement_locked(true)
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

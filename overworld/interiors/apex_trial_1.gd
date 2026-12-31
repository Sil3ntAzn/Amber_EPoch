class_name ApexTrial1Interior
extends "res://scenes/gyms/WardenGymBase.gd"

## Warden Trial #1 — Warden Monty's 3-Tier Tectonic Quarry Gym (res://overworld/interiors/apex_trial_1.gd).
## Extends WardenGymBase for indoor Elemental Crest HUD header, classic Trial Guide NPC + Statues,
## persistent StoryFlags puzzle switches, stone-rumble + camera shake, and [R] Reset Puzzle protection:
##  - Tier 1 (Entrance Lobby, y: +92..+216): Trial Guide Clyde (+free Amber Tonic), twin Trial Statues,
##    [R] Reset Pedestal, and 1-boulder tutorial onto recessed Amber Pressure Plate raising Bridge 1.
##  - Tier 2 (Quarry Chasm & Trainers, y: -76..+64): Sunken basalt quarry guarded by Rock/Ground
##    Trial Trainers (Hiker Walt, Fossil Scout Brina, Quarry Disciple Wes) with [!] sightline alerts,
##    plus 2 cracked basalt boulders pushed onto recessed Amber Sockets to raise the Dual-Slab Bridge.
##  - Tier 3 (Warden Monty's Sanctum, y: -214..-112): Elevated torchlit stone dais with carved pillars
##    and Warden Monty awaiting challengers at the summit!

signal plate_activated(plate_id: String, active_count: int, total_count: int)
signal puzzle_solved

const TRIAL_1_ID: String = "trial_01_taro"
const PLATE_IDS: Array[String] = ["plate_center", "plate_west", "plate_east"]

var pressure_plates: Array[Node2D] = []
var activated_plates: Dictionary = {}
var conduit_gate: StaticBody2D = null
var conduit_gate_col: CollisionShape2D = null
var trial_trainers: Array[OverworldTrainer] = []
var warden_taro: ApexWardenNPC = null
var is_puzzle_solved: bool = false
var _conduit_visual: _TrialConduitFloorVisual = null


func _ready() -> void:
	interior_preset = "trial_arena"
	trial_id = TRIAL_1_ID
	gym_title = "TECTONIC QUARRY GYM"
	gym_subtitle = "WARDEN MONTY - ROCK / GROUND"
	gym_element = "rock"
	warden_display_name = "Warden Monty"
	trial_badge_name = "Basalt Emblem"
	guide_gift_item_id = "amber_tonic"
	guide_gift_display_name = "Amber Tonic"
	guide_type_hint = "Water, Grass, and Fighting moves shatter Warden Monty's Rock & Ground team! Push cracked basalt boulders onto the recessed Amber Plates to raise the quarry bridges."
	room_size = Vector2(360.0, 448.0)
	allow_follower = true
	super._ready()
	_sync_initial_hd2d_puzzle_state()
	if is_instance_valid(player) and not _restored_from_battle_return:
		player.global_position = Vector2(0.0, 184.0)
		player.set_facing(Vector2.UP)
		if is_instance_valid(follower):
			follower.global_position = Vector2(0.0, 200.0)
	if AudioManager != null:
		AudioManager.enter_scenario("CITY_HUB")


func _populate_preset_contents() -> void:
	var props_root := Node2D.new()
	props_root.name = "ApexTrial1Props"
	entities_layer.add_child(props_root)

	pressure_plates.clear()
	trial_trainers.clear()
	trial_statues.clear()
	push_boulders.clear()
	puzzle_bridges.clear()
	activated_plates.clear()

	# Floor conduit channels (2D fallback visual, hidden behind HD-2D 3D diorama)
	_conduit_visual = _TrialConduitFloorVisual.new()
	_conduit_visual.name = "AmberConduitTracks"
	_conduit_visual.owner_trial = self
	_conduit_visual.z_index = -2
	props_root.add_child(_conduit_visual)

	# Check persisted completion / individual switches in StoryFlags!
	var legacy_solved: bool = (
		GameState != null
		and (
			GameState.is_trial_cleared(TRIAL_1_ID)
			or bool(GameState.get_flag(StoryFlags.APEX_TRIAL_1_CLEARED, false))
			or bool(GameState.get_flag("apex_trial_1_puzzle_solved", false))
			or bool(GameState.get_flag(StoryFlags.get_gym_puzzle_solved_flag(TRIAL_1_ID), false))
		)
	)
	if legacy_solved:
		for pid in PLATE_IDS:
			puzzle_switches_solved[pid] = true
	is_puzzle_solved = _are_all_plates_solved_in_flags()

	# ==========================================================================
	# TIER 1: Classic Gym Entrance Lobby (y: +92 .. +216)
	# ==========================================================================
	build_trial_statue("TrialStatueWest", Vector2(-68.0, 178.0), props_root)
	build_trial_statue("TrialStatueEast", Vector2(68.0, 178.0), props_root)
	build_trial_guide_npc(Vector2(-108.0, 152.0), props_root)
	build_reset_puzzle_pedestal(Vector2(108.0, 152.0), props_root)

	# Solid Gorge Walls flanking Chasm 1 (y: +64 .. +94) & Chasm 2 (y: -112 .. -76) + Side Ledge Walls
	_add_solid_barrier(props_root, "Chasm1WallWest", Vector2(-108.0, 79.0), Vector2(146.0, 30.0))
	_add_solid_barrier(props_root, "Chasm1WallEast", Vector2(108.0, 79.0), Vector2(146.0, 30.0))
	_add_solid_barrier(props_root, "Chasm2WallWest", Vector2(-112.0, -94.0), Vector2(138.0, 36.0))
	_add_solid_barrier(props_root, "Chasm2WallEast", Vector2(112.0, -94.0), Vector2(138.0, 36.0))
	# Elevated gallery wall side rims (keep player smoothly inside quarry floor & side ledges!)
	_add_solid_barrier(props_root, "Tier2OuterWallWest", Vector2(-158.0, -6.0), Vector2(44.0, 140.0))
	_add_solid_barrier(props_root, "Tier2OuterWallEast", Vector2(158.0, -6.0), Vector2(44.0, 140.0))

	# Recessed Amber Pressure Plates (1 in Tier 1 Lobby, 2 in Tier 2 Quarry Chasm)
	var plate_specs: Array[Dictionary] = [
		{ "id": "plate_center", "pos": Vector2(0.0, 114.0),    "label": "LOBBY BRIDGE PLATE", "tier": 1 },
		{ "id": "plate_west",   "pos": Vector2(-46.0, -18.0),  "label": "WEST QUARRY SOCKET", "tier": 2 },
		{ "id": "plate_east",   "pos": Vector2(46.0, -18.0),   "label": "EAST QUARRY SOCKET", "tier": 2 },
	]
	for ps in plate_specs:
		var pid: String = str(ps["id"])
		var solved_now: bool = is_puzzle_switch_solved(pid) or legacy_solved
		var plate := _TrialPressurePlate.new()
		plate.name = "PressurePlate_%s" % pid
		plate.plate_id = pid
		plate.position = ps["pos"] as Vector2
		plate.owner_trial = self
		plate.is_pressed = solved_now
		if solved_now:
			activated_plates[pid] = true
		props_root.add_child(plate)
		pressure_plates.append(plate)

	# Pushable Cracked Basalt Boulders (1 tutorial boulder in Tier 1, 2 quarry boulders in Tier 2)
	var boulder_specs: Array[Dictionary] = [
		{
			"id": "boulder_tier1",
			"plate_id": "plate_center",
			"pos": Vector2(-24.0, 134.0),
			"plate_pos": Vector2(0.0, 114.0),
			"bounds": Rect2(-126.0, 98.0, 252.0, 74.0),
		},
		{
			"id": "boulder_tier2_west",
			"plate_id": "plate_west",
			"pos": Vector2(-72.0, 14.0),
			"plate_pos": Vector2(-46.0, -18.0),
			"bounds": Rect2(-124.0, -64.0, 122.0, 118.0),
		},
		{
			"id": "boulder_tier2_east",
			"plate_id": "plate_east",
			"pos": Vector2(72.0, 14.0),
			"plate_pos": Vector2(46.0, -18.0),
			"bounds": Rect2(2.0, -64.0, 122.0, 118.0),
		},
	]
	for bs in boulder_specs:
		var bid: String = str(bs["id"])
		var target_pid: String = str(bs["plate_id"])
		var locked_init: bool = activated_plates.has(target_pid)
		var b := _GymPushBoulder.new()
		b.name = "GymBoulder_%s" % bid
		b.boulder_id = bid
		b.target_plate_id = target_pid
		b.origin_pos = bs["pos"] as Vector2
		b.tier_bounds = bs["bounds"] as Rect2
		b.owner_trial = self
		b.position = (bs["plate_pos"] as Vector2) if locked_init else (bs["pos"] as Vector2)
		b.is_locked = locked_init
		props_root.add_child(b)
		push_boulders.append(b)

	# Bridge 1 (Tier 1 -> Tier 2) — raises when Tier 1 tutorial plate_center locks!
	var b1_raised: bool = activated_plates.has("plate_center")
	register_gym_bridge("bridge_tier1", Vector2(0.0, 79.0), Vector2(70.0, 30.0), props_root, b1_raised)

	# Bridge 2 (Tier 2 -> Tier 3 Warden Dais) — dual stone slabs controlled by plate_west + plate_east!
	# Preserves conduit_gate & conduit_gate_col API for automated QA & smooth chasm blocking!
	var b2_west_raised: bool = activated_plates.has("plate_west")
	var b2_east_raised: bool = activated_plates.has("plate_east")
	register_gym_bridge("bridge_tier2_west", Vector2(-21.0, -94.0), Vector2(40.0, 36.0), props_root, b2_west_raised and b2_east_raised)
	register_gym_bridge("bridge_tier2_east", Vector2(21.0, -94.0), Vector2(40.0, 36.0), props_root, b2_west_raised and b2_east_raised)

	conduit_gate = StaticBody2D.new()
	conduit_gate.name = "AmberConduitGate"
	conduit_gate.position = Vector2(0.0, -94.0)
	conduit_gate.collision_layer = 2
	conduit_gate.collision_mask = 0
	conduit_gate_col = CollisionShape2D.new()
	var g_shape := RectangleShape2D.new()
	g_shape.size = Vector2(86.0, 34.0)
	conduit_gate_col.shape = g_shape
	conduit_gate.add_child(conduit_gate_col)
	props_root.add_child(conduit_gate)
	_apply_gate_state(is_puzzle_solved)

	# ==========================================================================
	# TIER 2: Rock/Ground Quarry Chasm Trainers with [!] Line-of-Sight Alerts
	# ==========================================================================
	var trainer_specs: Array[Dictionary] = [
		{
			"id": "trial1_acolyte_kael",
			"name": "Hiker Walt",
			"role": "ranger",
			"pos": Vector2(-104.0, 22.0),
			"facing": Vector2.RIGHT,
			"sight": 62.0,
			"prize": 380,
			"roster": [{ "species_id": "geodude", "level": 8 }, { "species_id": "trilobug", "level": 9 }],
			"intro": ["Think you can haul quarry boulders past the West Ledge? Let's test your Rock-solid footing!"],
			"defeat": ["Whoa, solid balance! Shove that West boulder into the glowing socket to raise half the summit bridge."],
		},
		{
			"id": "trial1_smith_brina",
			"name": "Fossil Scout Brina",
			"role": "ace_trainer",
			"pos": Vector2(104.0, 22.0),
			"facing": Vector2.LEFT,
			"sight": 62.0,
			"prize": 420,
			"roster": [{ "species_id": "sandshrew", "level": 9 }, { "species_id": "geodude", "level": 10 }],
			"intro": ["Warden Monty carved this whole quarry by hand! Show me your Fossil-grade resolve!"],
			"defeat": ["Not a scratch left standing! Lock the East boulder onto its Amber Plate to lift the rest of the bridge."],
		},
		{
			"id": "trial1_disciple_orin",
			"name": "Quarry Disciple Wes",
			"role": "lab_assistant_m",
			"pos": Vector2(-92.0, -44.0),
			"facing": Vector2.RIGHT,
			"sight": 50.0,
			"prize": 460,
			"roster": [{ "species_id": "onix", "level": 10 }],
			"intro": ["One last tectonic test before you cross the dual-slab bridge to Warden Monty's Sanctum!"],
			"defeat": ["You've earned your shot at the summit. Watch out for Monty's Primal Awakening!"],
		},
		{
			"id": "trial1_excavator_ren",
			"name": "Excavator Ren",
			"role": "ruin_maniac",
			"pos": Vector2(92.0, -44.0),
			"facing": Vector2.LEFT,
			"sight": 50.0,
			"prize": 480,
			"roster": [{ "species_id": "rhyhorn", "level": 9 }, { "species_id": "trilobug", "level": 10 }],
			"intro": ["We unearthed these ancient amber plates straight from Ochre Town's quarry floor! Let's test your mettle!"],
			"defeat": ["Rock-solid battle! Lock both quarry sockets and climb right up to Warden Monty!"],
		},
	]
	for ts in trainer_specs:
		var tr := OverworldTrainer.new()
		tr.name = "TrialTrainer_%s" % str(ts["id"])
		tr.position = ts["pos"] as Vector2
		tr.trainer_id = str(ts["id"])
		tr.display_name = str(ts["name"])
		tr.facing_dir = ts["facing"] as Vector2
		tr.sight_range_px = float(ts["sight"])
		tr.prize_money = int(ts["prize"])
		tr.gym_trial_id = trial_id
		tr.set_gym_role(str(ts["role"]))
		tr.set_meta("base_facing", ts["facing"] as Vector2)
		var r_arr: Array[Dictionary] = []
		for rm in (ts["roster"] as Array):
			r_arr.append((rm as Dictionary).duplicate(true))
		tr.party_roster = r_arr
		var i_lines: Array[String] = []
		for il in (ts["intro"] as Array):
			i_lines.append(str(il))
		tr.intro_lines = i_lines
		var d_lines: Array[String] = []
		for dl in (ts["defeat"] as Array):
			d_lines.append(str(dl))
		tr.defeated_lines = d_lines
		props_root.add_child(tr)
		trial_trainers.append(tr)

	# ==========================================================================
	# TIER 3: Warden Monty's Elevated Torchlit Summit Sanctum (y: -214 .. -112)
	# ==========================================================================
	warden_taro = ApexWardenNPC.new()
	warden_taro.name = "WardenTaroBoss"
	warden_taro.position = Vector2(0.0, -172.0)
	warden_taro.trial_id = TRIAL_1_ID
	warden_taro.required_previous_trial_id = ""
	warden_taro.warden_roster = [
		{ "species_id": "geodude",   "level": 10, "nature": "impish" },
		{ "species_id": "trilobug",  "level": 11, "nature": "adamant" },
		{ "species_id": "tricerock", "level": 12, "nature": "adamant", "held_item": "oran_sap_berry", "is_boss_ace": true },
	]
	warden_taro.pre_battle_lines = PackedStringArray([
		"You raised the tectonic quarry bridges and stood firm against every tremor—steady hands, challenger.",
		"I am Warden Monty of Ochre Town's Quarry! Face my Basaltrike's Primal Awakening and claim the Basalt Emblem!",
	])
	warden_taro.victory_lines = PackedStringArray([
		"What a roar! The Basalt Emblem, TM01 Rock Slide, and the Sonic Breaker are yours—your name now stands on our Trial Statues!",
	])
	props_root.add_child(warden_taro)


func _add_solid_barrier(parent_node: Node, barrier_name: String, pos: Vector2, sz: Vector2) -> void:
	var sb := StaticBody2D.new()
	sb.name = barrier_name
	sb.position = pos
	sb.collision_layer = 2
	sb.collision_mask = 0
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = sz
	col.shape = sh
	sb.add_child(col)
	parent_node.add_child(sb)


func _are_all_plates_solved_in_flags() -> bool:
	for pid in PLATE_IDS:
		if not is_puzzle_switch_solved(pid):
			return false
	return true


func activate_pressure_plate(plate_id: String) -> bool:
	var key := plate_id.strip_edges().to_lower()
	if key.is_empty() or activated_plates.has(key):
		return false
	activated_plates[key] = true
	var plate_pos := Vector2.ZERO
	for p in pressure_plates:
		if p is _TrialPressurePlate and (p as _TrialPressurePlate).plate_id == key:
			(p as _TrialPressurePlate).is_pressed = true
			plate_pos = p.position
			p.queue_redraw()
	# Snap & lock the matching boulder into its recessed socket (disabling solid collision so follower never snags!)
	for b in push_boulders:
		if b is _GymPushBoulder and (b as _GymPushBoulder).target_plate_id == key:
			(b as _GymPushBoulder).lock_into_socket(plate_pos)

	mark_puzzle_switch_solved(key, PLATE_IDS.size())

	# Raise individual stone bridge slabs immediately with tactile rumble!
	if key == "plate_center":
		set_gym_bridge_raised("bridge_tier1", true)
	elif key == "plate_west":
		if is_instance_valid(_trial_hd2d_stage) and _trial_hd2d_stage.has_method("set_gym_bridge_visual_raised"):
			_trial_hd2d_stage.call("set_gym_bridge_visual_raised", "bridge_tier2_west", true)
	elif key == "plate_east":
		if is_instance_valid(_trial_hd2d_stage) and _trial_hd2d_stage.has_method("set_gym_bridge_visual_raised"):
			_trial_hd2d_stage.call("set_gym_bridge_visual_raised", "bridge_tier2_east", true)

	if is_instance_valid(_trial_hd2d_stage) and _trial_hd2d_stage.has_method("set_gym_plate_lit"):
		_trial_hd2d_stage.call("set_gym_plate_lit", key, true)

	plate_activated.emit(key, activated_plates.size(), PLATE_IDS.size())

	var tier2_done: bool = activated_plates.has("plate_west") and activated_plates.has("plate_east")
	if tier2_done:
		set_gym_bridge_raised("bridge_tier2_west", true)
		set_gym_bridge_raised("bridge_tier2_east", true)

	if activated_plates.size() >= PLATE_IDS.size() and not is_puzzle_solved:
		is_puzzle_solved = true
		if GameState != null:
			GameState.set_flag("apex_trial_1_puzzle_solved", true, false)
			GameState.set_flag(StoryFlags.get_gym_puzzle_solved_flag(TRIAL_1_ID), true, true)
		_apply_gate_state(true)
		trigger_stone_rumble_feedback(0.32, 0.18)
		if AudioManager != null:
			AudioManager.play_jingle("key_item")
		else:
			BattleSFX.play_cue("level_up", self)
		puzzle_solved.emit()

	if is_instance_valid(_conduit_visual):
		_conduit_visual.queue_redraw()
	return true


func _sync_initial_hd2d_puzzle_state() -> void:
	## Ensures 3D plates, conduit inlays, and raised stone bridges visually match persisted solved state on re-entry!
	for pid in activated_plates.keys():
		if is_instance_valid(_trial_hd2d_stage) and _trial_hd2d_stage.has_method("set_gym_plate_lit"):
			_trial_hd2d_stage.call("set_gym_plate_lit", str(pid), true)
	if activated_plates.has("plate_center") or is_puzzle_solved:
		set_gym_bridge_raised("bridge_tier1", true)
	if activated_plates.has("plate_west") or is_puzzle_solved:
		if is_instance_valid(_trial_hd2d_stage) and _trial_hd2d_stage.has_method("set_gym_bridge_visual_raised"):
			_trial_hd2d_stage.call("set_gym_bridge_visual_raised", "bridge_tier2_west", true)
	if activated_plates.has("plate_east") or is_puzzle_solved:
		if is_instance_valid(_trial_hd2d_stage) and _trial_hd2d_stage.has_method("set_gym_bridge_visual_raised"):
			_trial_hd2d_stage.call("set_gym_bridge_visual_raised", "bridge_tier2_east", true)
	if (activated_plates.has("plate_west") and activated_plates.has("plate_east")) or is_puzzle_solved:
		set_gym_bridge_raised("bridge_tier2_west", true)
		set_gym_bridge_raised("bridge_tier2_east", true)
	if is_puzzle_solved:
		_apply_gate_state(true)
	_refresh_gym_progress_pill(PLATE_IDS.size())


func _apply_gate_state(open: bool) -> void:
	if is_instance_valid(conduit_gate):
		conduit_gate.visible = not open
	if is_instance_valid(conduit_gate_col):
		conduit_gate_col.set_deferred("disabled", open)
		conduit_gate_col.disabled = open
	if open:
		set_gym_bridge_raised("bridge_tier1", true)
		set_gym_bridge_raised("bridge_tier2_west", true)
		set_gym_bridge_raised("bridge_tier2_east", true)


func get_activated_plate_count() -> int:
	return activated_plates.size()


func get_plate_by_id(plate_id: String) -> Node2D:
	for p in pressure_plates:
		if p is _TrialPressurePlate and (p as _TrialPressurePlate).plate_id == plate_id:
			return p
	return null


class _GymPushBoulder extends StaticBody2D:
	## Pushable cracked basalt boulder: walk into it or press [E] to slide 1 tile (20px) cleanly!
	## Automatically locks flush into its recessed Amber Socket & disables collision so followers never snag.
	const STEP_PX: float = 20.0

	var boulder_id: String = ""
	var target_plate_id: String = ""
	var origin_pos: Vector2 = Vector2.ZERO
	var tier_bounds: Rect2 = Rect2(-140.0, -140.0, 280.0, 280.0)
	var owner_trial: ApexTrial1Interior = null
	var is_locked: bool = false
	var _is_sliding: bool = false
	var _push_hold_t: float = 0.0
	var _col: CollisionShape2D = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		collision_layer = 0 if is_locked else 2
		collision_mask = 0
		if not is_in_group("interactables"):
			add_to_group("interactables")
		if not is_in_group("gym_push_boulders"):
			add_to_group("gym_push_boulders")
		_col = CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(14.0, 12.0)
		_col.shape = sh
		_col.disabled = is_locked
		add_child(_col)

	func lock_into_socket(socket_pos: Vector2) -> void:
		is_locked = true
		_is_sliding = false
		position = socket_pos
		collision_layer = 0
		if is_instance_valid(_col):
			_col.set_deferred("disabled", true)
			_col.disabled = true
		queue_redraw()

	func reset_to_origin_if_unsolved() -> bool:
		if is_locked:
			return false
		if position.distance_to(origin_pos) < 1.5:
			return false
		_is_sliding = false
		position = origin_pos
		queue_redraw()
		return true

	func interact(p: OverworldPlayer = null) -> void:
		if is_locked or _is_sliding or not is_instance_valid(p):
			return
		var diff := global_position - p.global_position
		var push_dir := Vector2.ZERO
		if absf(diff.x) >= absf(diff.y):
			push_dir = Vector2(signf(diff.x), 0.0)
		else:
			push_dir = Vector2(0.0, signf(diff.y))
		try_push(push_dir)

	func try_push(push_dir: Vector2) -> bool:
		if is_locked or _is_sliding or push_dir.length_squared() < 0.25 or owner_trial == null:
			return false
		var cardinal := Vector2(signf(push_dir.x), 0.0) if absf(push_dir.x) >= absf(push_dir.y) else Vector2(0.0, signf(push_dir.y))
		var dest := position + cardinal * STEP_PX
		# Clamp strictly inside this quarry tier so boulders never leave the floor or enter chasms
		if not tier_bounds.has_point(dest):
			if AudioManager != null:
				AudioManager.play_sfx("ui_cancel", 0.02, -6.0)
			return false
		# Prevent pushing onto another boulder or trainer
		for other in owner_trial.push_boulders:
			if other != self and is_instance_valid(other) and not (other as _GymPushBoulder).is_locked:
				if other.position.distance_to(dest) < 16.0:
					return false
		for tr in owner_trial.trial_trainers:
			if is_instance_valid(tr) and tr.position.distance_to(dest) < 18.0:
				return false
		if is_instance_valid(owner_trial.gym_guide_npc) and owner_trial.gym_guide_npc.position.distance_to(dest) < 18.0:
			return false
		if is_instance_valid(owner_trial.reset_pedestal) and owner_trial.reset_pedestal.position.distance_to(dest) < 18.0:
			return false
		for st in owner_trial.trial_statues:
			if is_instance_valid(st) and st.position.distance_to(dest) < 18.0:
				return false

		# Check if destination lands on or adjacent to this boulder's target pressure socket -> snap cleanly!
		var target_plate := owner_trial.get_plate_by_id(target_plate_id)
		var snapped_socket := false
		if is_instance_valid(target_plate) and dest.distance_to(target_plate.position) <= 18.0:
			dest = target_plate.position
			snapped_socket = true

		if AudioManager != null:
			AudioManager.play_sfx("sfx_sledge_hit", 0.05, -5.0)

		if DisplayServer.get_name() == "headless" or not is_inside_tree():
			position = dest
			if snapped_socket:
				owner_trial.activate_pressure_plate(target_plate_id)
			return true

		_is_sliding = true
		var tw := create_tween()
		tw.tween_property(self, "position", dest, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_callback(_on_slide_done.bind(snapped_socket))
		return true

	func _on_slide_done(snapped_socket: bool) -> void:
		_is_sliding = false
		if snapped_socket and owner_trial != null:
			owner_trial.activate_pressure_plate(target_plate_id)

	func _physics_process(delta: float) -> void:
		if is_locked or _is_sliding or owner_trial == null or not is_instance_valid(owner_trial.player):
			_push_hold_t = 0.0
			return
		var p: OverworldPlayer = owner_trial.player
		if p.movement_locked or p.velocity.length_squared() < 25.0:
			_push_hold_t = 0.0
			return
		var to_boulder := global_position - p.global_position
		if to_boulder.length() <= 18.0 and to_boulder.normalized().dot(p.velocity.normalized()) > 0.65:
			_push_hold_t += delta
			if _push_hold_t >= 0.10:
				_push_hold_t = 0.0
				try_push(p.velocity)
		else:
			_push_hold_t = 0.0


class _TrialPressurePlate extends Area2D:
	var plate_id: String = ""
	var is_pressed: bool = false
	var owner_trial: ApexTrial1Interior = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var cs := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(24.0, 24.0)
		cs.shape = rect
		add_child(cs)
		body_entered.connect(_on_body_entered)

	func _on_body_entered(body: Node) -> void:
		if body is _GymPushBoulder:
			var gb := body as _GymPushBoulder
			if gb.target_plate_id == plate_id:
				owner_trial.activate_pressure_plate(plate_id)

	func interact(_player: OverworldPlayer = null) -> void:
		if is_pressed or owner_trial == null:
			return
		owner_trial.open_gym_dialogue(
			"RECESSED AMBER SOCKET",
			PackedStringArray(["A heavy basalt stone socket etched with warm bronze runes. Push a cracked boulder onto it to lock the bridge mechanism!"]),
			""
		)


class _TrialConduitFloorVisual extends Node2D:
	var owner_trial: ApexTrial1Interior = null

	func _draw() -> void:
		if owner_trial == null:
			return
		var bronze := Color("#8C6239")
		var lit := Color("#F4A236")
		var w_on: bool = owner_trial.activated_plates.has("plate_west")
		var e_on: bool = owner_trial.activated_plates.has("plate_east")
		var c_on: bool = owner_trial.activated_plates.has("plate_center")
		draw_line(Vector2(0.0, 114.0), Vector2(0.0, 79.0), lit if c_on else bronze, 3.0)
		draw_line(Vector2(-46.0, -18.0), Vector2(-21.0, -94.0), lit if w_on else bronze, 3.0)
		draw_line(Vector2(46.0, -18.0), Vector2(21.0, -94.0), lit if e_on else bronze, 3.0)

class_name RivalVexOverworldEncounter
extends Area2D

## Classic Pokémon-style Walk-Up Rival Vex Overworld Encounter
## (res://overworld/rival_vex_overworld_encounter.gd).
##
## Features authentic mainline Pokémon rival choreography synced 1:1 between
## 2D (OverworldZone2D) and 3D (HD2DOverworldStage):
##   - '!' exclamation alert + CutsceneDirector letterbox + sightline SFX
##   - Rival Vex visibly walks/jogs up to face the player (full 3D walk cycle!)
##   - Carved basalt-and-amber portrait dialogue box (manual advance + QA auto-advance)
##   - Either runs off toward the Lab (morning greeting) or launches a dynamic
##     counter-starter Rival Battle with post-battle heal & banter!
##
## Supported modes:
##   - "basalt_morning_greeting": Pre-starter greeting outside Player's House in Basalt Haven.
##   - "basalt_departure_battle": Post-starter 1v1 Rival Battle before leaving Basalt Haven
##     for Route 1 (transitions into peaceful hometown dialogue outside Vex's House after clear).
##   - "sparkcrag_boulevard_rematch": Walk-up Act 2 Rival Rematch on Sparkcrag City's Grand Boulevard.

signal encounter_started(mode: String)
signal rival_arrived(mode: String)
signal battle_launched(battle_context: Dictionary)
signal encounter_completed(mode: String)

const INPUT_LOCKOUT_SEC: float = 0.22
const TRAINER_ID_BASALT_DEPARTURE: String = "rival_vex_basalt_departure"
const TRAINER_ID_SPARKCRAG_REMATCH: String = "rival_vex_sparkcrag_rematch"
const TRAINER_ID_RIMWATCH_PRE_LEAGUE: String = "rival_vex_rimwatch_pre_league"

@export_enum("basalt_morning_greeting", "basalt_departure_battle", "sparkcrag_boulevard_rematch", "rimwatch_pre_league")
var encounter_mode: String = "basalt_morning_greeting"
@export var trigger_box_size: Vector2 = Vector2(118.0, 52.0)
@export var actor_home_pos: Vector2 = Vector2(226.0, 378.0)
@export var post_clear_pos: Vector2 = Vector2(500.0, 424.0)
@export var walk_speed_px: float = 112.0
@export var battle_scene_path: String = "res://scenes/arena_battle.tscn"
@export var auto_launch_battle: bool = true
@export var auto_advance_for_qa: bool = false

# Live synced actor state read every frame by HD2DOverworldStage!
var actor_2d_pos: Vector2 = Vector2.ZERO
var actor_facing: Vector2 = Vector2.DOWN
var actor_is_walking: bool = false
var actor_is_running: bool = false
var _actor_hidden_override: bool = false

var vex_sprite_2d: BW2CharacterSprite = null
var _interact_body: StaticBody2D = null
var _zone: OverworldZone2D = null
var _hd2d_stage: HD2DOverworldStage = null
var _director: CutsceneDirector = null

var _is_running: bool = false
var _active_player: OverworldPlayer = null
var _dlg_layer: CanvasLayer = null
var _speaker_lbl: Label = null
var _body_lbl: Label = null
var _chevron_lbl: Control = null
var _lines: Array[Dictionary] = []
var _line_idx: int = 0
var _is_typing: bool = false
var _visible_chars: float = 0.0
var _input_lockout: float = 0.0
var _waiting_for_dialogue_finish: bool = false
signal _dialogue_finished


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = 0
	collision_mask = 1 | 2 | 4
	monitoring = true
	monitorable = false

	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("rival_vex_encounters"):
		add_to_group("rival_vex_encounters")

	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var sh := RectangleShape2D.new()
		sh.size = trigger_box_size
		col.shape = sh
		add_child(col)

	# 2D sprite (visible in 2D mode; mirrored by HD2DOverworldStage in 3D)
	actor_2d_pos = _resolve_initial_actor_pos()
	vex_sprite_2d = BW2CharacterSprite.new()
	vex_sprite_2d.name = "RivalVex2DSprite"
	vex_sprite_2d.target_height_px = 28.0
	vex_sprite_2d.position = actor_2d_pos - position
	add_child(vex_sprite_2d)
	vex_sprite_2d.set_character_role("rival")
	vex_sprite_2d.set_facing_dir(Vector2.DOWN)

	# Solid talkable collider positioned right at the actor so pressing [E] facing Vex works!
	_interact_body = _RivalInteractProxy.new()
	_interact_body.name = "RivalVexInteractBody"
	_interact_body.owner_encounter = self
	_interact_body.position = actor_2d_pos - position
	add_child(_interact_body)

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if GameState != null and not GameState.story_flag_changed.is_connected(_on_story_flag_changed):
		GameState.story_flag_changed.connect(_on_story_flag_changed)

	call_deferred("_bind_zone_refs")
	refresh_spawn_state()


func _exit_tree() -> void:
	if GameState != null and GameState.story_flag_changed.is_connected(_on_story_flag_changed):
		GameState.story_flag_changed.disconnect(_on_story_flag_changed)
	_close_dialogue_ui(true)


func _bind_zone_refs() -> void:
	var p: Node = get_parent()
	while p != null:
		if p is OverworldZone2D:
			_zone = p as OverworldZone2D
			break
		p = p.get_parent()
	if is_instance_valid(_zone):
		_hd2d_stage = _zone.hd2d_stage
	refresh_spawn_state()


func _on_story_flag_changed(_flag_name: String, _val: Variant) -> void:
	refresh_spawn_state()


func _resolve_initial_actor_pos() -> Vector2:
	if is_post_clear_ambient_mode():
		return post_clear_pos
	return actor_home_pos


func is_walkup_trigger_active() -> bool:
	## True when walking into the Area2D should automatically trigger the walk-up rival scene!
	if _is_running or _actor_hidden_override or GameState == null:
		return false
	match encounter_mode:
		"basalt_morning_greeting":
			if bool(GameState.get_flag(StoryFlags.HAS_STARTER, false)):
				return false
			if bool(GameState.get_flag(StoryFlags.ACT1_VEX_TOWN_GREETING_DONE, false)):
				return false
			return true
		"basalt_departure_battle":
			if not bool(GameState.get_flag(StoryFlags.HAS_STARTER, false)):
				return false
			# Never ambush the player before they rescue Prof. Von Valencius on Route 1!
			if not bool(GameState.get_flag(StoryFlags.ACT1_PROF_BIRCH_RESCUE_DONE, false)):
				return false
			# Skip redundant Lv. 5 town ambush if Rival Battle #1 was already fought inside Von Valencius's Lab!
			if bool(GameState.get_flag(StoryFlags.DEFEATED_VEX_R1, false)) or GameState.is_trainer_defeated("rival_vex_lab_first"):
				return false
			if bool(GameState.get_flag(StoryFlags.ACT1_VEX_TOWN_BATTLE_DONE, false)):
				return false
			if GameState.is_trainer_defeated(TRAINER_ID_BASALT_DEPARTURE):
				return false
			return true
		"sparkcrag_boulevard_rematch":
			if GameState.cleared_apex_trials.size() < 1:
				return false
			if bool(GameState.get_flag(StoryFlags.ACT1_VEX_SPARKCRAG_REMATCH_DONE, false)):
				return false
			if GameState.is_trainer_defeated(TRAINER_ID_SPARKCRAG_REMATCH):
				return false
			return true
		"rimwatch_pre_league":
			if GameState.cleared_apex_trials.size() < 8 and not bool(GameState.get_flag("epoch_citadel_unlocked", false)):
				return false
			if GameState.is_prime_sovereign or bool(GameState.get_flag("champion_defeated", false)):
				return false
			if bool(GameState.get_flag(StoryFlags.ACT3_VEX_RIMWATCH_FINAL_DUEL, false)):
				return false
			if GameState.is_trainer_defeated(TRAINER_ID_RIMWATCH_PRE_LEAGUE):
				return false
			return true
	return false


func is_post_clear_ambient_mode() -> bool:
	## Strict single-presence rule: Rival Vex never lingers behind as a duplicate once
	## an encounter is cleared or before it is story-ready—he moves forward to the next zone!
	return false


func is_actor_visible() -> bool:
	if _actor_hidden_override:
		return false
	if _is_running:
		return true
	return is_walkup_trigger_active() or is_post_clear_ambient_mode()


func should_show_alert_cue() -> bool:
	return is_walkup_trigger_active() and not _is_running


func get_interact_prompt() -> String:
	var rname := GameState.get_rival_name() if GameState != null else "Vex"
	return "Talk to Rival %s" % rname


func refresh_spawn_state() -> void:
	var vis := is_actor_visible()
	visible = vis
	if not _is_running:
		actor_2d_pos = _resolve_initial_actor_pos()
		_sync_2d_actor_nodes()
	set_deferred("monitoring", is_walkup_trigger_active())
	if is_instance_valid(_interact_body):
		_interact_body.collision_layer = 4 if vis else 0
		_interact_body.collision_mask = 0


func _sync_2d_actor_nodes() -> void:
	var local_off := actor_2d_pos - position
	if is_instance_valid(vex_sprite_2d):
		vex_sprite_2d.position = local_off
		vex_sprite_2d.set_facing_dir(actor_facing)
	if is_instance_valid(_interact_body):
		_interact_body.position = local_off


func _physics_process(_delta: float) -> void:
	if not is_walkup_trigger_active() or _is_running:
		return
	var pl: OverworldPlayer = null
	if monitoring:
		for body in get_overlapping_bodies():
			if body is OverworldPlayer:
				pl = body as OverworldPlayer
				break
	if pl == null and is_instance_valid(_zone) and is_instance_valid(_zone.player):
		var zp := _zone.player
		if _is_player_in_unskippable_corridor(zp.global_position):
			pl = zp
	if is_instance_valid(pl) and not pl.movement_locked:
		trigger_encounter(pl, true)


func _is_player_in_unskippable_corridor(ppos: Vector2) -> bool:
	## Full-width choke-point guard so players can NEVER skirt the edge of a town road
	## or boulevard to dodge Rival Vex's story walk-up encounter!
	match encounter_mode:
		"basalt_morning_greeting":
			# Covers the entire front yard & porch lanes of Player's House (176, 412)
			return ppos.x >= 72.0 and ppos.x <= 292.0 and ppos.y >= 380.0 and ppos.y <= 474.0
		"basalt_departure_battle":
			# Seals the entire NW Route 1 exit quadrant so you can't sneak around behind the Lab or trees!
			return ppos.x <= 296.0 and ppos.y <= 246.0
		"sparkcrag_boulevard_rematch":
			# Seals Sparkcrag Grand Boulevard South/Plaza, East Caldera exit approach, and North Ashcradle approach!
			var in_plaza := (ppos.x >= 250.0 and ppos.x <= 550.0 and ppos.y >= 304.0 and ppos.y <= 390.0)
			var heading_east := (ppos.x >= 540.0 and ppos.y >= 190.0 and ppos.y <= 380.0)
			var heading_north := (ppos.y <= 104.0 and ppos.x >= 300.0 and ppos.x <= 500.0)
			return in_plaza or heading_east or heading_north
		"rimwatch_pre_league":
			# Seals the northern League Ascent approaching Geyserwind Hall's 8-Emblem Gate!
			return ppos.x >= 344.0 and ppos.x <= 488.0 and ppos.y >= 80.0 and ppos.y <= 162.0
	return false


func _on_body_entered(body: Node) -> void:
	if not is_walkup_trigger_active() or _is_running:
		return
	if body is OverworldPlayer:
		var pl := body as OverworldPlayer
		if not pl.movement_locked:
			trigger_encounter(pl, true)


func interact(player: OverworldPlayer = null) -> Dictionary:
	refresh_spawn_state()
	if not is_actor_visible():
		return { "ok": false, "reason": "inactive" }
	if _is_running:
		return { "ok": false, "reason": "busy" }
	if is_walkup_trigger_active():
		return trigger_encounter(player, false)
	# Peaceful post-clear / pre-trial hometown chat!
	return _run_ambient_chat(player)


func trigger_encounter(player: OverworldPlayer = null, walked_into_trigger: bool = true) -> Dictionary:
	if _is_running or not is_walkup_trigger_active():
		return { "ok": false, "reason": "inactive" }
	var pl: OverworldPlayer = player
	if pl == null and is_instance_valid(_zone):
		pl = _zone.player

	_is_running = true
	_active_player = pl
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)
		_active_player.velocity = Vector2.ZERO
	encounter_started.emit(encounter_mode)

	# Headless deterministic shortcut (for fast automated verification suites)
	if DisplayServer.get_name() == "headless":
		return _resolve_headless_shortcut()

	_run_choreographed_sequence(walked_into_trigger)
	return { "ok": true, "mode": encounter_mode, "running": true }


func _resolve_headless_shortcut() -> Dictionary:
	if encounter_mode == "basalt_morning_greeting":
		if GameState != null:
			GameState.set_flag(StoryFlags.ACT1_VEX_TOWN_GREETING_DONE, true, false)
			GameState.set_flag(StoryFlags.ACT1_VEX_OUTSIDE_SEEN, true, false)
		_actor_hidden_override = true
		_is_running = false
		if is_instance_valid(_active_player):
			_active_player.set_movement_locked(false)
		refresh_spawn_state()
		encounter_completed.emit(encounter_mode)
		return { "ok": true, "mode": encounter_mode, "greeting_completed": true }

	var ctx := build_battle_context()
	battle_launched.emit(ctx)
	_is_running = false
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)
	return { "ok": true, "mode": encounter_mode, "battle_context": ctx }


func _run_choreographed_sequence(walked_into_trigger: bool) -> void:
	# 1. Pop classic Pokémon '!' alert + sightline SFX + subtle 2.35:1 letterbox!
	if is_instance_valid(_zone) and _hd2d_stage == null:
		_hd2d_stage = _zone.hd2d_stage
	_ensure_director()

	if AudioManager != null:
		if encounter_mode == "basalt_morning_greeting":
			AudioManager.play_world_sfx("exclamation_alert")
		else:
			AudioManager.trigger_trainer_sight()

	if is_instance_valid(_director):
		_director.set_letterbox(true, 0.12 if auto_advance_for_qa else 0.24)
		if is_instance_valid(_hd2d_stage) and is_instance_valid(_hd2d_stage.player_billboard):
			_director.spawn_emote_above_3d(
				_hd2d_stage.player_billboard,
				"!",
				0.70 if auto_advance_for_qa else 1.05,
				1.88
			)

	# Face player & Vex toward each other
	if is_instance_valid(_active_player):
		var to_vex := actor_2d_pos - _active_player.global_position
		if to_vex.length() > 1.0:
			_active_player.set_facing(_cardinal_dir(to_vex))
			actor_facing = _cardinal_dir(-to_vex)
			_sync_2d_actor_nodes()

	await _wait_sec(0.08 if auto_advance_for_qa else 0.45)

	# 2. Rival Vex walks/jogs right up to face the player!
	if is_instance_valid(_active_player):
		var player_pos := _active_player.global_position
		var delta_pv := actor_2d_pos - player_pos
		if delta_pv.length() > 26.0:
			var stop_dir := _cardinal_dir(delta_pv)
			var stop_pos := player_pos + stop_dir * 22.0
			var wps := _build_clean_approach_waypoints(actor_2d_pos, stop_pos)
			await _walk_actor_along_path(wps, walk_speed_px * (1.18 if encounter_mode == "basalt_morning_greeting" else 1.0), encounter_mode == "basalt_morning_greeting")
		var face_p := _cardinal_dir(player_pos - actor_2d_pos)
		actor_facing = face_p
		_active_player.set_facing(-face_p)
		_sync_2d_actor_nodes()
	rival_arrived.emit(encounter_mode)

	# 3. Play Rival Vex portrait dialogue!
	_lines = _build_encounter_lines()
	await _play_dialogue_and_wait()

	# 4. Branch: Morning Greeting jogs off toward Lab, while Battle modes launch Rival Battle!
	if encounter_mode == "basalt_morning_greeting":
		if GameState != null:
			GameState.set_flag(StoryFlags.ACT1_VEX_TOWN_GREETING_DONE, true, false)
			GameState.set_flag(StoryFlags.ACT1_VEX_OUTSIDE_SEEN, true, false)
		# Classic Pokémon rival dash up the sunlit garden lane toward Von Valencius's Lab doorway!
		var lab_wps: Array[Vector2] = [
			Vector2(252.0, actor_2d_pos.y),
			Vector2(252.0, 286.0),
			Vector2(352.0, 286.0),
			Vector2(352.0, 218.0),
		]
		await _walk_actor_along_path(lab_wps, 146.0, true)
		if AudioManager != null:
			AudioManager.play_world_sfx("door_open")
		_actor_hidden_override = true
		if is_instance_valid(_director):
			_director.set_letterbox(false, 0.12 if auto_advance_for_qa else 0.24)
		if is_instance_valid(_active_player):
			_active_player.set_movement_locked(false)
		_is_running = false
		refresh_spawn_state()
		encounter_completed.emit(encounter_mode)
		return

	# Launch Rival Battle!
	if is_instance_valid(_director):
		_director.set_letterbox(false, 0.12)
	var ctx := build_battle_context()
	battle_launched.emit(ctx)
	if auto_launch_battle and not battle_scene_path.is_empty() and GameState != null:
		await GameState.launch_battle(ctx, _active_player, battle_scene_path)
	else:
		if is_instance_valid(_active_player):
			_active_player.set_movement_locked(false)
		_is_running = false
		refresh_spawn_state()


func _run_ambient_chat(player: OverworldPlayer) -> Dictionary:
	_is_running = true
	_active_player = player
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)
		var to_p := _active_player.global_position - actor_2d_pos
		if to_p.length() > 1.0:
			actor_facing = _cardinal_dir(to_p)
			_sync_2d_actor_nodes()
	if GameState != null and encounter_mode == "basalt_departure_battle":
		GameState.set_flag(StoryFlags.ACT1_VEX_OUTSIDE_SEEN, true, false)

	if DisplayServer.get_name() == "headless":
		_is_running = false
		if is_instance_valid(_active_player):
			_active_player.set_movement_locked(false)
		return { "ok": true, "mode": encounter_mode, "ambient_chat": true }

	_lines = _build_ambient_chat_lines()
	_play_ambient_chat_async()
	return { "ok": true, "mode": encounter_mode, "ambient_chat": true }


func _play_ambient_chat_async() -> void:
	await _play_dialogue_and_wait()
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)
	_is_running = false


func _build_encounter_lines() -> Array[Dictionary]:
	var p_name: String = GameState.get_player_display_name() if GameState != null else "Aurora"
	var p_starter: String = _resolve_player_starter_name()
	var vex_sp: String = GameState.resolve_rival_counter_starter() if GameState != null else "finnyx"
	var vex_name: String = vex_sp.capitalize()
	match encounter_mode:
		"basalt_morning_greeting":
			return [
				{
					"speaker": "Rival Vex",
					"accent": Color("#FFB84D"),
					"text": "Still thawing out, %s? That amber tremor rattled half the Basin an hour ago—thought you went extinct!" % p_name,
				},
				{
					"speaker": "Rival Vex",
					"accent": Color("#FF8E3C"),
					"text": "I already checked the Lab, and Prof. Von Valencius isn't even there—his aides say he rushed north onto ROUTE 1! I'll wait at the Lab while you go track him down!",
				},
			]
		"basalt_departure_battle":
			return [
				{
					"speaker": "Rival Vex",
					"accent": Color("#FFB84D"),
					"text": "Hold it, %s. Strutting toward Route 1 with %s like you already own the Basin?" % [p_name, p_starter],
				},
				{
					"speaker": "Rival Vex",
					"accent": Color("#FF8E3C"),
					"text": "My family's old partner vanished when the conduits first cracked. If I'm tracking the Syndicate down, I need a rival worth sharpening against—show me what you've got!",
				},
			]
		"sparkcrag_boulevard_rematch":
			return [
				{
					"speaker": "Rival Vex",
					"accent": Color("#FFB84D"),
					"text": "Took you long enough, %s. I already cleared Warden Taro's ring—and I just caught Syndicate scouts hauling stasis crates into that tower." % p_name,
				},
				{
					"speaker": "Rival Vex",
					"accent": Color("#FF8E3C"),
					"text": "If you're marching into Sparkcrag's storm with me, prove your squad won't crumble when Vespera's enforcers strike!",
				},
			]
		"rimwatch_pre_league":
			return [
				{
					"speaker": "Rival Vex",
					"accent": Color("#FFB84D"),
					"text": "Eight Apex Emblems, %s—and we actually broke Vespera's Tri-Core Chimera without losing a single soul. I owe you one." % p_name,
				},
				{
					"speaker": "Rival Vex",
					"accent": Color("#FF8E3C"),
					"text": "No Syndicate left. No stasis cages. Just you, me, and the road to the Epoch Council—let's see who claims the Prime Sovereign crown first!",
				},
			]
	return []


func _build_ambient_chat_lines() -> Array[Dictionary]:
	var act := GameState.get_current_story_act() if (GameState != null and GameState.has_method("get_current_story_act")) else 1
	if encounter_mode == "rimwatch_pre_league":
		return [
			{
				"speaker": "Rival Vex",
				"accent": Color("#FFB84D"),
				"text": "Don't waste time dawdling at camp—heal at Expedition Med-Bay and meet me at the top of Geyserwind Hall!",
			},
		]
	if encounter_mode == "sparkcrag_boulevard_rematch":
		return [
			{
				"speaker": "Rival Vex",
				"accent": Color("#FFB84D"),
				"text": "Hmph... don't let one lucky match go to your head. Keep digging—I'll be an era ahead of you by Caldera Flats.",
			},
		]
	var txt := "Route 1 leads north to Ochrebasin's Med-Bay and Warden Taro's forge. Try not to go extinct before I lap you!"
	if act >= 4:
		txt = "Basalt Haven looks smaller from the top of the Epoch Citadel. Whenever you think you can take my crown again, climb back up."
	elif act == 3:
		txt = "Nobody locks a living world in amber and calls it mercy. Meet me at Stormcrest—you're the only other scout fast enough to watch my flank."
	elif act == 2:
		txt = "The Obsidian Syndicate thinks they're the apex of these Isles. Let's remind them who actually owns this epoch."
	return [
		{
			"speaker": "Rival Vex",
			"accent": Color("#FFB84D"),
			"text": txt,
		},
	]


func _resolve_player_starter_name() -> String:
	if GameState != null:
		var sp := str(GameState.player_starter_id).strip_edges().to_lower()
		if sp.is_empty() and not GameState.party.is_empty():
			sp = str((GameState.party[0] as Dictionary).get("species_id", "partner")).strip_edges().to_lower()
		if not sp.is_empty():
			return sp.capitalize()
	return "Partner"


func build_battle_context() -> Dictionary:
	var vex_sp: String = GameState.resolve_rival_counter_starter() if GameState != null else "finnyx"
	var rname: String = GameState.get_rival_name() if GameState != null else "Vex"
	var rival_trainer_label: String = "Rival %s" % rname
	if GameState != null:
		GameState.rival_starter_id = vex_sp
		GameState.set_flag("rival_vex_starter", vex_sp, false)

	if encounter_mode == "rimwatch_pre_league":
		var evolved_map: Dictionary = { "kindlony": "pyrodon", "finnyx": "tidalyx", "cycylo": "verdalo" }
		var ace_sp: String = str(evolved_map.get(vex_sp, "tidalyx"))
		var diff_offset: int = DifficultyManager.get_warden_level_offset()
		var specs: Array[Dictionary] = [
			{ "species": "aerodactyl", "level": 69, "item": "focus_sash" },
			{ "species": "cryodon",    "level": 70, "item": "assault_vest" },
			{ "species": "fulgurops",  "level": 71, "item": "scope_lens" },
			{ "species": "spinosurge", "level": 72, "item": "leftovers" },
			{ "species": ace_sp,       "level": 74, "item": "sitrus_berry" },
		]
		var roster_pre: Array[Dictionary] = []
		if GameState != null:
			for s_idx in range(specs.size()):
				var sp_cfg: Dictionary = specs[s_idx]
				var lv: int = clampi(int(sp_cfg["level"]) + diff_offset, 1, GameState.MAX_LEVEL)
				var m: Dictionary = GameState.create_creature(str(sp_cfg["species"]), lv)
				m["moves"] = GameState.get_default_moves_for_level(str(sp_cfg["species"]), lv)
				m["held_item"] = str(sp_cfg["item"])
				if DifficultyManager.is_hard_mode():
					DifficultyManager.apply_hard_mode_ev_spread(m, "physical" if s_idx == specs.size() - 1 else "balanced")
				roster_pre.append(m)
		return {
			"mode": "trainer",
			"trainer_id": TRAINER_ID_RIMWATCH_PRE_LEAGUE,
			"trainer_name": rival_trainer_label,
			"boss_id": "rival_vex",
			"vex_counter_starter": vex_sp,
			"ai_archetype": "tactical",
			"party_roster": roster_pre,
			"prize_money": 7400,
			"is_doubles": false,
			"battle_format": "singles_1v1",
			"show_spectators": true,
			"arena_mode": "natural",
			"arena_theme": "volcanic",
			"battle_bgm": "rival_battle",
			"event_flag_to_set": StoryFlags.ACT3_VEX_RIMWATCH_FINAL_DUEL,
			"no_story_side_effects": false,
			"zone_id": "rimwatch_camp",
			"habitat_id": "obsidian_peak",
			"weather": GameState.current_overworld_weather if GameState != null else 0,
		}

	if encounter_mode == "sparkcrag_boulevard_rematch":
		var roster2: Array[Dictionary] = GameState.get_rival_vex_roster(2) if GameState != null else []
		return {
			"mode": "trainer",
			"trainer_id": TRAINER_ID_SPARKCRAG_REMATCH,
			"trainer_name": rival_trainer_label,
			"boss_id": "rival_vex",
			"vex_counter_starter": vex_sp,
			"ai_archetype": "tactical",
			"party_roster": roster2,
			"prize_money": 960,
			"is_doubles": false,
			"battle_format": "singles_1v1",
			"show_spectators": true,
			"arena_mode": "natural",
			"arena_theme": "town",
			"battle_bgm": "rival_battle",
			"event_flag_to_set": StoryFlags.ACT1_VEX_SPARKCRAG_REMATCH_DONE,
			"no_story_side_effects": false,
			"zone_id": "sparkcrag_city",
			"habitat_id": "amber_marsh",
			"weather": GameState.current_overworld_weather if GameState != null else 0,
		}

	# Default: Starting-Town 1v1 Departure Rival Battle (Basalt Haven)!
	var ace := GameState.create_starter_instance(vex_sp, 5)
	ace["nature"] = "jolly"
	return {
		"mode": "trainer",
		"trainer_id": TRAINER_ID_BASALT_DEPARTURE,
		"trainer_name": rival_trainer_label,
		"boss_id": "rival_vex",
		"vex_counter_starter": vex_sp,
		"ai_archetype": "aggressive",
		"party_roster": [ace],
		"prize_money": 320,
		"is_doubles": false,
		"battle_format": "singles_1v1",
		"show_spectators": false,
		"arena_mode": "natural",
		"arena_theme": "town",
		"battle_bgm": "rival_battle",
		"event_flag_to_set": StoryFlags.ACT1_VEX_TOWN_BATTLE_DONE,
		"no_story_side_effects": false,
		"zone_id": "basalt_haven",
		"habitat_id": "cycad_trail",
		"weather": GameState.current_overworld_weather if GameState != null else 0,
	}


# ==============================================================================
# Smooth Overworld Walk Choreography (2D + synced 3D HD2DSpriteBillboard)
# ==============================================================================

func _build_clean_approach_waypoints(from_p: Vector2, to_p: Vector2) -> Array[Vector2]:
	var wps: Array[Vector2] = []
	if absf(from_p.x - to_p.x) > 10.0 and absf(from_p.y - to_p.y) > 10.0:
		# Classic 2-axis RPG walk (orthogonal L-turn, never clips diagonally!)
		wps.append(Vector2(to_p.x, from_p.y))
	wps.append(to_p)
	return wps


func _walk_actor_along_path(waypoints: Array[Vector2], speed_px: float, running: bool) -> void:
	actor_is_walking = true
	actor_is_running = running
	for wp: Vector2 in waypoints:
		while is_inside_tree():
			var diff := wp - actor_2d_pos
			var dist := diff.length()
			if dist <= 2.5:
				actor_2d_pos = wp
				_sync_2d_actor_nodes()
				break
			var dir := diff / dist
			actor_facing = _cardinal_dir(dir)
			var dt := get_process_delta_time()
			if dt <= 0.0:
				dt = 1.0 / 60.0
			var step := minf(dist, speed_px * (2.4 if auto_advance_for_qa else 1.0) * dt)
			actor_2d_pos += dir * step
			_sync_2d_actor_nodes()
			await get_tree().process_frame
	actor_is_walking = false
	actor_is_running = false
	_sync_2d_actor_nodes()


static func _cardinal_dir(v: Vector2) -> Vector2:
	if absf(v.x) >= absf(v.y):
		return Vector2.RIGHT if v.x >= 0.0 else Vector2.LEFT
	return Vector2.DOWN if v.y >= 0.0 else Vector2.UP


func _ensure_director() -> void:
	if is_instance_valid(_director):
		return
	var host: Node = _zone if is_instance_valid(_zone) else self
	var existing := host.get_node_or_null("CutsceneDirector") as CutsceneDirector
	if existing != null:
		_director = existing
		return
	_director = CutsceneDirector.new()
	_director.name = "CutsceneDirector"
	host.add_child(_director)


func _wait_sec(sec: float) -> void:
	if not is_inside_tree() or sec <= 0.0:
		return
	await get_tree().create_timer(sec).timeout


# ==============================================================================
# Carved Basalt & Amber HD-2D Portrait Dialogue Box
# ==============================================================================

func _play_dialogue_and_wait() -> void:
	if _lines.is_empty():
		return
	_open_dialogue_ui()
	_waiting_for_dialogue_finish = true
	if auto_advance_for_qa:
		_auto_advance_dialogue_for_qa()
	await _dialogue_finished
	_waiting_for_dialogue_finish = false
	_close_dialogue_ui(false)


func _auto_advance_dialogue_for_qa() -> void:
	while _waiting_for_dialogue_finish and is_inside_tree():
		await _wait_sec(0.18)
		if not _waiting_for_dialogue_finish:
			break
		if _is_typing:
			_finish_line_instantly()
		else:
			_advance_line()


func _open_dialogue_ui() -> void:
	_close_dialogue_ui(false)
	_line_idx = 0
	_dlg_layer = CanvasLayer.new()
	_dlg_layer.name = "RivalVexWalkupDialogueLayer"
	_dlg_layer.layer = 110
	add_child(_dlg_layer)
	MesozoicUIStyle.register_active_dialogue(_dlg_layer)

	var title_f: Font = ZoneBannerRibbon.get_title_font()
	var body_f: Font = ZoneBannerRibbon.get_subtitle_font()

	var panel := PanelContainer.new()
	panel.name = "RivalVexDialoguePanel"
	panel.position = Vector2(10.0, 160.0)
	panel.size = Vector2(364.0, 66.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var main_tex := load(HD2DDialogueBox.MAIN_FRAME_TEX_PATH) as Texture2D
	if main_tex != null:
		var main_sb := StyleBoxTexture.new()
		main_sb.texture = main_tex
		main_sb.texture_margin_left = 10.0
		main_sb.texture_margin_top = 10.0
		main_sb.texture_margin_right = 10.0
		main_sb.texture_margin_bottom = 10.0
		main_sb.content_margin_left = 10.0
		main_sb.content_margin_right = 10.0
		main_sb.content_margin_top = 8.0
		main_sb.content_margin_bottom = 8.0
		panel.add_theme_stylebox_override("panel", main_sb)
	else:
		MesozoicUIStyle.apply_carved_basalt_dialogue_frame(panel, 10.0, 8.0)
	_dlg_layer.add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	panel.add_child(hbox)

	var p_tex := BW2CharacterSprite.load_portrait("vex")
	if p_tex != null:
		var p_frame := PanelContainer.new()
		p_frame.name = "SpeakerPortraitFrame"
		p_frame.custom_minimum_size = Vector2(48.0, 48.0)
		p_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var p_frame_tex := load(HD2DDialogueBox.PORTRAIT_FRAME_TEX_PATH) as Texture2D
		if p_frame_tex != null:
			var p_sb := StyleBoxTexture.new()
			p_sb.texture = p_frame_tex
			p_sb.texture_margin_left = 4.0
			p_sb.texture_margin_top = 4.0
			p_sb.texture_margin_right = 4.0
			p_sb.texture_margin_bottom = 4.0
			p_sb.content_margin_left = 3.0
			p_sb.content_margin_right = 3.0
			p_sb.content_margin_top = 3.0
			p_sb.content_margin_bottom = 3.0
			p_frame.add_theme_stylebox_override("panel", p_sb)
		else:
			MesozoicUIStyle.apply_carved_basalt_portrait_frame(p_frame, 3.0)
		hbox.add_child(p_frame)
		var ptr := TextureRect.new()
		ptr.texture = p_tex
		ptr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ptr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ptr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		p_frame.add_child(ptr)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 3)
	hbox.add_child(vb)

	_speaker_lbl = Label.new()
	_speaker_lbl.add_theme_font_override("font", title_f)
	_speaker_lbl.add_theme_font_size_override("font_size", 10)
	_speaker_lbl.add_theme_color_override("font_shadow_color", Color(0.03, 0.03, 0.05, 0.94))
	_speaker_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_speaker_lbl.add_theme_constant_override("shadow_offset_y", 1)
	vb.add_child(_speaker_lbl)

	_body_lbl = Label.new()
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_lbl.add_theme_font_override("font", body_f)
	_body_lbl.add_theme_font_size_override("font_size", 10)
	_body_lbl.add_theme_color_override("font_color", Color("#F2EAD3"))
	_body_lbl.add_theme_color_override("font_shadow_color", Color(0.03, 0.03, 0.05, 0.90))
	_body_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_body_lbl.add_theme_constant_override("shadow_offset_y", 1)
	vb.add_child(_body_lbl)

	_chevron_lbl = MesozoicUIStyle.attach_pulsing_continue_caret(panel, title_f, "[E]", 8, 11.0, 6.0)
	_chevron_lbl.visible = false

	_display_current_line()


func _display_current_line() -> void:
	if _line_idx < 0 or _line_idx >= _lines.size() or not is_instance_valid(_body_lbl):
		return
	var entry: Dictionary = _lines[_line_idx]
	var raw_spk := str(entry.get("speaker", "RIVAL VEX"))
	_speaker_lbl.text = (GameState.format_story_text(raw_spk) if GameState != null else raw_spk).to_upper()
	_speaker_lbl.add_theme_color_override("font_color", entry.get("accent", Color("#FFB84D")) as Color)
	var raw_txt := str(entry.get("text", ""))
	var txt := GameState.format_story_text(raw_txt) if GameState != null else raw_txt
	_body_lbl.text = txt
	_input_lockout = INPUT_LOCKOUT_SEC
	var instant_mode := auto_advance_for_qa or (TrainerSettings != null and TrainerSettings.is_instant_text_active())
	var cps := TrainerSettings.get_typewriter_cps() if TrainerSettings != null else 38.0
	if instant_mode or cps <= 0.0 or cps >= 500.0 or txt.is_empty():
		_finish_line_instantly()
	else:
		_is_typing = true
		_visible_chars = 0.0
		_body_lbl.visible_characters = 0
		if is_instance_valid(_chevron_lbl):
			_chevron_lbl.visible = false


func _finish_line_instantly() -> void:
	_is_typing = false
	_input_lockout = INPUT_LOCKOUT_SEC
	if is_instance_valid(_body_lbl):
		_body_lbl.visible_characters = -1
	if is_instance_valid(_chevron_lbl):
		_chevron_lbl.visible = true


func _advance_line() -> void:
	if AudioManager != null:
		AudioManager.play_ui_sfx("confirm")
	_line_idx += 1
	if _line_idx >= _lines.size():
		_dialogue_finished.emit()
	else:
		_display_current_line()


func _close_dialogue_ui(release_lock: bool) -> void:
	if is_instance_valid(_dlg_layer):
		MesozoicUIStyle.unregister_active_dialogue(_dlg_layer)
		_dlg_layer.queue_free()
		_dlg_layer = null
	_speaker_lbl = null
	_body_lbl = null
	_chevron_lbl = null
	_is_typing = false
	if release_lock and is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)


func _process(delta: float) -> void:
	if not is_instance_valid(_dlg_layer):
		return
	if _input_lockout > 0.0:
		_input_lockout = maxf(0.0, _input_lockout - delta)
	if _is_typing and is_instance_valid(_body_lbl):
		var cps := TrainerSettings.get_typewriter_cps() if TrainerSettings != null else 38.0
		_visible_chars += delta * maxf(12.0, cps)
		if int(_visible_chars) >= _body_lbl.text.length():
			_finish_line_instantly()
		else:
			_body_lbl.visible_characters = int(_visible_chars)


func _input(event: InputEvent) -> void:
	if not is_instance_valid(_dlg_layer):
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return
	var advance := false
	if event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact")):
		advance = true
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_Z]:
			advance = true
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			advance = true
	if not advance:
		return
	get_viewport().set_input_as_handled()
	if _input_lockout > 0.0:
		return
	if _is_typing:
		_finish_line_instantly()
	else:
		_advance_line()


class _RivalInteractProxy extends StaticBody2D:
	var owner_encounter: RivalVexOverworldEncounter = null

	func _ready() -> void:
		collision_layer = 4
		collision_mask = 0
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(18.0, 14.0)
		col.shape = sh
		add_child(col)

	func get_interact_prompt() -> String:
		return "Talk to Rival Vex"

	func interact(player: OverworldPlayer = null) -> Dictionary:
		if is_instance_valid(owner_encounter):
			return owner_encounter.interact(player)
		return { "ok": false }

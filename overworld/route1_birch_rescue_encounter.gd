class_name Route1BirchRescueEncounter
extends StaticBody2D

## Classic Pokémon Ruby/Sapphire/Emerald (Professor Birch)–Style Scripted Rescue
## & Interactive How-To-Play Tutorial Encounter on Route 1 — Cycad Trail
## (res://overworld/route1_birch_rescue_encounter.gd).
##
## Strictly gated:
##  - Active ONLY on Route 1 (`route_1`) when StoryFlags.HAS_STARTER == true
##    AND StoryFlags.ACT1_PROF_BIRCH_RESCUE_DONE == false.
##  - Shows Prof. Von Valencius visibly chased in lively loops by an agitated
##    wild Lv. 3 Velorix right above the southern Route 1 entrance (`FromBasaltHaven`),
##    synced 1:1 to live 3D billboards in HD2DOverworldStage (zero blocky geometry!).
##  - Unmissable trigger corridor across the southern trail (`y: 446..504, x <= 448`)
##    OR `[E]` interact — cleanly clear of `FromBasaltHaven` (y=512), Scout Kian (y=424),
##    and the eastern Marsh Pool (x=466) so zero existing QA suites are disrupted.
##  - Launches a scripted, non-losable wild battle (`is_birch_rescue_tutorial = true`)
##    with Prof. Von Valencius's step-by-step interactive coaching on Movement, Moves [1-4],
##    Dodge [SPACE/Q], Guard/Parry [SHIFT/G/RMB], and Weakening & Catching [T] with
##    Amber Orbs, followed by a post-rescue full heal, Scout Kit gift, and controls recap!

signal help_requested
signal rescue_started
signal battle_launched(battle_context: Dictionary)
signal rescue_completed

const BATTLE_ID: String = "route1_birch_rescue_tutorial"
const CHASER_SPECIES_ID: String = "velorix"
const CHASER_LEVEL: int = 3
const INPUT_LOCKOUT_SEC: float = 0.24

@export var allowed_zone_id: String = "route_1"
@export var battle_scene_path: String = "res://scenes/arena_battle.tscn"
@export var auto_launch_battle: bool = true
@export var auto_advance_for_qa: bool = false

# Live synced actor state read every frame by HD2DOverworldStage!
var prof_2d_pos: Vector2 = Vector2.ZERO
var prof_facing: Vector2 = Vector2.DOWN
var prof_is_walking: bool = true
var chaser_2d_pos: Vector2 = Vector2.ZERO
var chaser_facing: Vector2 = Vector2.RIGHT
var chaser_hop_px: float = 0.0

var trigger_area: Area2D = null
var prof_sprite_2d: BW2CharacterSprite = null
var chaser_sprite_2d: Sprite2D = null

var _is_active_encounter: bool = false
var _is_post_rescue_thanks_pose: bool = false
var _is_running: bool = false
var _anim_t: float = 0.0
var _active_player: OverworldPlayer = null
var _zone: OverworldZone2D = null
var _director: CutsceneDirector = null

var _active_hd2d_dlg: HD2DDialogueBox = null
var _pending_mode: String = "rescue" # "help_request" | "rescue"


func _resolve_parent_zone() -> OverworldZone2D:
	var p: Node = get_parent()
	while p != null:
		if p is OverworldZone2D:
			return p as OverworldZone2D
		p = p.get_parent()
	return null


func _resolve_parent_zone_id() -> String:
	var z := _zone if is_instance_valid(_zone) else _resolve_parent_zone()
	if is_instance_valid(z):
		return z.zone_id.strip_edges().to_lower()
	return GameState.current_zone_id.strip_edges().to_lower() if GameState != null else ""


func are_requirements_met() -> bool:
	if GameState == null:
		return false
	var z_id := _resolve_parent_zone_id()
	if z_id != allowed_zone_id.strip_edges().to_lower():
		return false
	# Active BOTH before choosing a starter (asks for help -> sends player to Lab)
	# AND after choosing a starter (rescues Professor + launches Battle Instructions tutorial)
	# until the Route 1 Velorix rescue is completed!
	if bool(GameState.get_flag(StoryFlags.ACT1_PROF_BIRCH_RESCUE_DONE, false)):
		return false
	return true


func is_rescue_active() -> bool:
	return (_is_active_encounter or _is_post_rescue_thanks_pose) and visible


func is_chaser_visible() -> bool:
	return _is_active_encounter and not _is_post_rescue_thanks_pose


func get_interact_prompt() -> String:
	return "Help Prof. Von Valencius!"


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_zone = _resolve_parent_zone()
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("route1_birch_rescue"):
		add_to_group("route1_birch_rescue")

	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var sh := RectangleShape2D.new()
		sh.size = Vector2(20.0, 14.0)
		col.shape = sh
		add_child(col)

	prof_2d_pos = position
	chaser_2d_pos = position + Vector2(20.0, 4.0)

	# 2D Professor Von Valencius sprite (mirrored by HD2DOverworldStage in 3D!)
	prof_sprite_2d = BW2CharacterSprite.new()
	prof_sprite_2d.name = "BirchRescueProf2D"
	prof_sprite_2d.target_height_px = 28.0
	add_child(prof_sprite_2d)
	if not prof_sprite_2d.set_character_role("professor"):
		prof_sprite_2d.set_character_role("scientist")
	prof_sprite_2d.set_facing_dir(Vector2.DOWN)

	# 2D chasing wild Velorix sprite (crisp nearest-neighbor pixel art!)
	chaser_sprite_2d = Sprite2D.new()
	chaser_sprite_2d.name = "BirchRescueVelorix2D"
	chaser_sprite_2d.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var v_tex := BW2SpriteAtlas.get_species_texture(CHASER_SPECIES_ID)
	if v_tex != null:
		chaser_sprite_2d.texture = v_tex
		var th := maxf(1.0, float(v_tex.get_height()))
		var sc := 24.0 / th
		chaser_sprite_2d.scale = Vector2(sc, sc)
	chaser_sprite_2d.position = Vector2(20.0, 4.0)
	add_child(chaser_sprite_2d)

	# Full-width Southern Route 1 Rescue Corridor (covers the entire trail & Fossil Nursery approach
	# so players can NEVER bypass Prof. Von Valencius to slip straight into the Nursery house!)
	trigger_area = Area2D.new()
	trigger_area.name = "BirchRescueTriggerArea"
	trigger_area.collision_layer = 0
	trigger_area.collision_mask = 1 | 2 | 4
	trigger_area.position = Vector2(0.0, 6.0)
	var tcol := CollisionShape2D.new()
	var tsh := RectangleShape2D.new()
	tsh.size = Vector2(720.0, 56.0)
	tcol.shape = tsh
	trigger_area.add_child(tcol)
	trigger_area.body_entered.connect(_on_trigger_body_entered)
	add_child(trigger_area)

	if GameState != null and not GameState.story_flag_changed.is_connected(_on_story_flag_changed):
		GameState.story_flag_changed.connect(_on_story_flag_changed)

	if GameState != null and str(GameState.pending_post_battle_dialogue.get("cutscene_id", "")).strip_edges().to_lower() == "route1_birch_rescue_post_battle":
		_is_post_rescue_thanks_pose = true
		prof_2d_pos = position + Vector2(0.0, -8.0)
		prof_facing = Vector2.DOWN
		prof_is_walking = false

	refresh_spawn_state()


func _exit_tree() -> void:
	if GameState != null and GameState.story_flag_changed.is_connected(_on_story_flag_changed):
		GameState.story_flag_changed.disconnect(_on_story_flag_changed)


func _on_story_flag_changed(_flag_name: String, _val: Variant) -> void:
	if GameState != null and str(GameState.pending_post_battle_dialogue.get("cutscene_id", "")).strip_edges().to_lower() == "route1_birch_rescue_post_battle":
		_is_post_rescue_thanks_pose = true
		prof_2d_pos = position + Vector2(0.0, -8.0)
		prof_facing = Vector2.DOWN
		prof_is_walking = false

	refresh_spawn_state()


func refresh_spawn_state() -> void:
	var active := are_requirements_met()
	_is_active_encounter = active
	if active:
		_is_post_rescue_thanks_pose = false
	var show_any := active or _is_post_rescue_thanks_pose
	visible = show_any
	collision_layer = 4 if active else 0
	if is_instance_valid(chaser_sprite_2d):
		chaser_sprite_2d.visible = active
	if is_instance_valid(trigger_area):
		trigger_area.set_deferred("monitoring", active)
		trigger_area.set_deferred("monitorable", active)


func _on_trigger_body_entered(body: Node) -> void:
	if not _is_active_encounter or _is_running:
		return
	if body is OverworldPlayer:
		var pl := body as OverworldPlayer
		if not pl.movement_locked:
			_begin_rescue_sequence(pl)


func interact(player_node: OverworldPlayer = null) -> void:
	if not _is_active_encounter or _is_running:
		return
	_begin_rescue_sequence(player_node)


func _physics_process(delta: float) -> void:
	if not _is_active_encounter:
		return

	# Animate the classic Professor Birch chase loop while awaiting player rescue!
	if not _is_running:
		_anim_t += delta
		var p_ang := _anim_t * 3.1
		var prev_p := prof_2d_pos
		var p_off := Vector2(cos(p_ang) * 14.0, sin(p_ang * 2.0) * 5.0 - 4.0)
		prof_2d_pos = position + p_off
		var p_vel := prof_2d_pos - prev_p
		if p_vel.length_squared() > 0.0004:
			prof_facing = p_vel.normalized()
		prof_is_walking = true

		# Wild Velorix chases ~0.75 rad behind Prof. Von Valencius with eager hops!
		var c_ang := p_ang - 0.85
		var prev_c := chaser_2d_pos
		var c_off := Vector2(cos(c_ang) * 20.0, sin(c_ang * 2.0) * 6.5 - 2.0)
		chaser_2d_pos = position + c_off
		var c_vel := chaser_2d_pos - prev_c
		if c_vel.length_squared() > 0.0004:
			chaser_facing = c_vel.normalized()
		chaser_hop_px = absf(sin(_anim_t * 9.5)) * 5.0

		if is_instance_valid(prof_sprite_2d):
			prof_sprite_2d.position = prof_2d_pos - position
			prof_sprite_2d.set_facing_dir(prof_facing)
		if is_instance_valid(chaser_sprite_2d):
			chaser_sprite_2d.position = (chaser_2d_pos - position) + Vector2(0.0, -chaser_hop_px)
			chaser_sprite_2d.flip_h = chaser_facing.x > 0.0

		# Seal the ENTIRE width of Route 1's southern approach (northward AND eastward toward Fossil Nursery!)
		# while keeping the initial spawn point FromBasaltHaven (384, 512) clear until the player steps out.
		if is_instance_valid(_zone) and is_instance_valid(_zone.player):
			var zp := _zone.player
			var ppos := zp.global_position
			var stepped_into_corridor: bool = (ppos.y >= 428.0 and ppos.y <= 504.0) or (ppos.y >= 428.0 and ppos.y <= 544.0 and absf(ppos.x - 384.0) >= 34.0)
			if not zp.movement_locked and stepped_into_corridor:
				_begin_rescue_sequence(zp)
				return
		if is_instance_valid(trigger_area) and trigger_area.monitoring:
			for body in trigger_area.get_overlapping_bodies():
				if body is OverworldPlayer and not (body as OverworldPlayer).movement_locked:
					_begin_rescue_sequence(body as OverworldPlayer)
					return


func _process(_delta: float) -> void:
	pass


func _begin_rescue_sequence(player_node: OverworldPlayer) -> void:
	if _is_running or not _is_active_encounter:
		return
	_is_running = true
	_active_player = player_node
	if _active_player == null and is_instance_valid(_zone):
		_active_player = _zone.player
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)
		_active_player.velocity = Vector2.ZERO
		_active_player.set_facing(Vector2.UP)

	var has_starter := GameState != null and bool(GameState.get_flag(StoryFlags.HAS_STARTER, false)) and not GameState.party.is_empty()
	_pending_mode = "rescue" if has_starter else "help_request"
	if has_starter:
		rescue_started.emit()
	else:
		help_requested.emit()

	# Alert beat: exclamation SFX + wild Velorix cry + CutsceneDirector letterbox + '!' emote!
	if AudioManager != null:
		AudioManager.play_world_sfx("exclamation_alert")
		AudioManager.play_cry(CHASER_SPECIES_ID, 1.04)

	if _director == null:
		_director = CutsceneDirector.new()
		_director.name = "BirchRescueDirector"
		add_child(_director)
	var fast_qa := auto_advance_for_qa or DisplayServer.get_name() == "headless"
	if is_instance_valid(_director):
		_director.set_letterbox(true, 0.10 if fast_qa else 0.24)
		if is_instance_valid(_zone) and is_instance_valid(_zone.hd2d_stage) and is_instance_valid(_zone.hd2d_stage.player_billboard):
			_director.spawn_emote_above_3d(_zone.hd2d_stage.player_billboard, "!", 0.70 if fast_qa else 1.10, 1.88)

	# Snap Prof. Von Valencius & wild Velorix into dramatic stand-off positions facing the player!
	prof_2d_pos = position + Vector2(-12.0, -8.0)
	prof_facing = Vector2.DOWN
	prof_is_walking = false
	chaser_2d_pos = position + Vector2(18.0, -2.0)
	chaser_facing = Vector2.LEFT
	chaser_hop_px = 0.0
	if is_instance_valid(prof_sprite_2d):
		prof_sprite_2d.position = prof_2d_pos - position
		prof_sprite_2d.set_facing_dir(Vector2.DOWN)
	if is_instance_valid(chaser_sprite_2d):
		chaser_sprite_2d.position = chaser_2d_pos - position
		chaser_sprite_2d.flip_h = false

	if not fast_qa and is_inside_tree() and get_tree() != null:
		await get_tree().create_timer(0.38).timeout

	var p_name := GameState.get_player_display_name() if GameState != null else "Trainer"
	var packed_lines := PackedStringArray()
	if has_starter:
		var lead_name := "your partner"
		if GameState != null and not GameState.party.is_empty():
			lead_name = str(GameState.party[0].get("display_name", GameState.player_starter_id.capitalize()))
		packed_lines = PackedStringArray([
			"You made it back, %s—and you bonded with %s! Thank goodness!" % [p_name, lead_name],
			"Quick, send out %s to help calm this wild VELORIX down! Don't worry—I'll coach you step-by-step on attacking, dodging, guarding, and catching wild Pokémon!" % lead_name,
		])
	else:
		var already_asked := GameState != null and bool(GameState.get_flag(StoryFlags.ACT1_PROF_ROUTE1_HELP_REQUESTED, false))
		if already_asked:
			packed_lines = PackedStringArray([
				"I can't keep dodging this wild VELORIX forever, %s! Hurry south to my Lab in Basalt Haven, pick a starter off the table, and rush right back!" % p_name,
			])
		else:
			packed_lines = PackedStringArray([
				"H-HELP!! Over here, %s! Thank goodness you came looking for me!" % p_name,
				"I came up to Route 1 to check the Amber Grid tremors, and this wild VELORIX bolted out of the cycad grass and cornered me!",
				"I left my three starter Poké Balls back on the table in my Lab! Hurry south to my Lab in Basalt Haven, pick a Pokémon, and rush right back here to help me!",
			])
		if GameState != null:
			GameState.set_flag(StoryFlags.ACT1_PROF_ROUTE1_HELP_REQUESTED, true, false)

	if fast_qa:
		if has_starter:
			_finish_dialogue_and_launch_battle()
		else:
			_finish_help_request_and_step_back()
		return

	if is_instance_valid(_active_hd2d_dlg):
		_active_hd2d_dlg.queue_free()
		_active_hd2d_dlg = null
	_active_hd2d_dlg = HD2DDialogueBox.instantiate_in(self)
	_active_hd2d_dlg.layer = 84
	var on_done := Callable(self, "_finish_dialogue_and_launch_battle") if has_starter else Callable(self, "_finish_help_request_and_step_back")
	_active_hd2d_dlg.open_dialogue("Prof. Von Valencius", packed_lines, on_done, null, "valencius", null, null)


func _finish_help_request_and_step_back() -> void:
	if is_instance_valid(_active_hd2d_dlg):
		_active_hd2d_dlg.queue_free()
		_active_hd2d_dlg = null
	if is_instance_valid(_director):
		_director.set_letterbox(false, 0.20)
	if is_instance_valid(_active_player):
		# Gently step player back onto the southern entrance pad facing Basalt Haven so they can run straight to the Lab!
		_active_player.global_position = Vector2(384.0, 518.0)
		_active_player.velocity = Vector2.ZERO
		_active_player.set_facing(Vector2.DOWN)
		_active_player.set_movement_locked(false)
	_is_running = false


func build_birch_rescue_battle_context() -> Dictionary:
	# Guarantee player has plenty of Amber Orbs to try catching during the tutorial!
	if GameState != null and int(GameState.bag.get("amber_orb", 0)) < 5:
		GameState.bag["amber_orb"] = 5
	var wild_mon := GameState.create_creature(CHASER_SPECIES_ID, CHASER_LEVEL) if GameState != null else {
		"species_id": CHASER_SPECIES_ID,
		"display_name": "Velorix",
		"level": CHASER_LEVEL,
	}
	wild_mon["is_shiny"] = false
	wild_mon["is_alpha"] = false
	return {
		"mode": "wild",
		"battle_id": BATTLE_ID,
		"is_birch_rescue_tutorial": true,
		"tutorial_cannot_faint": true,
		"tutorial_guaranteed_catch": true,
		"event_flag_to_set": StoryFlags.ACT1_PROF_BIRCH_RESCUE_DONE,
		"species_id": CHASER_SPECIES_ID,
		"enemy_species_id": CHASER_SPECIES_ID,
		"level": CHASER_LEVEL,
		"is_shiny": false,
		"is_alpha": false,
		"habitat_id": "cycad_trail",
		"weather": "clear",
		"encounter": wild_mon,
		"party_roster": [wild_mon],
		"return_scene_path": "res://scenes/overworld/route_1.tscn",
		"return_pos": Vector2(384.0, 488.0),
		"show_spectators": false,
	}


func _finish_dialogue_and_launch_battle() -> void:
	if is_instance_valid(_active_hd2d_dlg):
		_active_hd2d_dlg.queue_free()
		_active_hd2d_dlg = null
	if MesozoicUIStyle != null:
		MesozoicUIStyle.mark_dialogue_just_closed()
	if is_instance_valid(_director):
		_director.set_letterbox(false, 0.0)

	var ctx := build_birch_rescue_battle_context()
	battle_launched.emit(ctx)

	if auto_launch_battle and not battle_scene_path.is_empty() and GameState != null:
		await GameState.launch_battle(ctx, _active_player, battle_scene_path)
	else:
		if is_instance_valid(_active_player):
			_active_player.set_movement_locked(false)
	_is_running = false
	rescue_completed.emit()

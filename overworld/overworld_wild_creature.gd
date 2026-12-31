class_name OverworldWildCreature
extends Area2D

## Visible Roaming Tall-Grass Wild Creature with Pokémon: Let's Go! Overworld Shiny Presence.
## - Lives in OverworldZone2D.ysort_entities for authoritative 2D collision with OverworldPlayer.
## - Syncs 1:1 with HD2DOverworldStage for crisp Sprite3D cutouts, grass leaf rustle particles,
##   species-flavored AI (curious / timid / territorial), and persistent golden star aura + spatial
##   audio cues when is_shiny == true.
## - Anti-despawn protection: active Shiny spawns NEVER auto-despawn on a timer, warp, save/load,
##   flee, or blackout — they persist in GameState until explicitly caught or defeated!

signal contact_encounter_triggered(creature: OverworldWildCreature, encounter_data: Dictionary)
signal back_strike_landed(creature: OverworldWildCreature, encounter_data: Dictionary)
signal despawn_requested(creature: OverworldWildCreature)

const TEMPERAMENT_CURIOUS: String = "curious"
const TEMPERAMENT_TIMID: String = "timid"
const TEMPERAMENT_TERRITORIAL: String = "territorial"

const CURIOUS_SPECIES: PackedStringArray = [
	"eevee", "pidgey", "archaoplume", "trilobug", "sentret", "audino", "chansey",
	"pikachu", "joltik", "riolu", "amberglow", "nectaraptor", "cycadwing",
]
const TIMID_SPECIES: PackedStringArray = [
	"sapshell", "zigzagoon", "nidoran_f", "hoothoot", "lotad", "wooper",
	"slugma", "spinarak", "zubat", "gildodon", "pidgeotto",
]
const TERRITORIAL_SPECIES: PackedStringArray = [
	"microrapt", "velorix", "pyrodon", "ashenmaw", "monsoodon", "fulgurops",
	"shinx", "poochyena", "growlithe", "houndour", "nidoran_m", "resinmaw", "torkoal",
]

@export var battle_scene_path: String = "res://scenes/arena_battle.tscn"
@export var auto_launch_battle: bool = true

var species_id: String = "microrapt"
var level: int = 4
var is_shiny: bool = false
var persistent_shiny_uid: String = ""
var is_alpha: bool = false
var is_static_alpha: bool = false
var static_alpha_id: String = ""
var alpha_zone_id: String = ""
var alpha_relic_shards: int = 0
var alpha_exp_candy_id: String = ""
var is_outbreak_spawn: bool = false
var has_hidden_ability: bool = false
var rare_egg_move: String = ""
var alpha_loot_item: String = ""
var habitat_id: String = "cycad_trail"
var ai_temperament: String = TEMPERAMENT_CURIOUS
var spawn_data: Dictionary = {}
var encounter_dict: Dictionary = {}
var home_rect_2d: Rect2 = Rect2()
var last_contact_was_back_strike: bool = false

var facing_dir: Vector2 = Vector2.DOWN
var move_velocity: Vector2 = Vector2.ZERO
var is_moving: bool = false
var is_alerted: bool = false
var hop_phase: float = 0.0
var age_sec: float = 0.0
var max_lifetime_sec: float = 48.0
var spawn_chime_played: bool = false
var twinkle_count: int = 0

var _wander_target: Vector2 = Vector2.ZERO
var _wander_pause_t: float = 0.0
var _encounter_consumed: bool = false
var _alert_timer: float = 0.0
var _contact_grace_sec: float = 0.0
var _grace_cleared_by_distance: bool = false
var _sprite_2d: Sprite2D = null
var shiny_cue: OverworldShinyCue = null
var was_relocated_from_blocked_spawn: bool = false


static func resolve_temperament(sp_id: String) -> String:
	var key := sp_id.strip_edges().to_lower()
	if TERRITORIAL_SPECIES.has(key):
		return TEMPERAMENT_TERRITORIAL
	if TIMID_SPECIES.has(key):
		return TEMPERAMENT_TIMID
	if CURIOUS_SPECIES.has(key):
		return TEMPERAMENT_CURIOUS
	# Deterministic fallback temperament
	var h := key.hash()
	match absi(h) % 3:
		0:
			return TEMPERAMENT_CURIOUS
		1:
			return TEMPERAMENT_TIMID
		_:
			return TEMPERAMENT_TERRITORIAL


static func build_spawn_data(p_species_id: String, rolled_level: int, pre_rolled_shiny: Variant = null) -> Dictionary:
	var sp := p_species_id.strip_edges().to_lower()
	var max_lv := GameState.MAX_LEVEL if GameState != null else 100
	var lv := clampi(rolled_level, 1, max_lv)
	var rolled_shiny: bool = bool(pre_rolled_shiny) if pre_rolled_shiny != null else (GameState.roll_is_shiny() if GameState != null else false)
	return {
		"species_id": sp,
		"level": lv,
		"is_shiny": rolled_shiny,
	}


func get_spawn_data() -> Dictionary:
	var out: Dictionary = spawn_data.duplicate(true)
	out["species_id"] = species_id
	out["level"] = level
	out["is_shiny"] = is_shiny
	if not persistent_shiny_uid.is_empty():
		out["persistent_shiny_uid"] = persistent_shiny_uid
	return out


func configure_from_spawn_data(
	p_spawn_data: Dictionary,
	p_home_rect: Rect2 = Rect2(),
	p_spawn_pos: Vector2 = Vector2.ZERO,
	p_habitat_id: String = "cycad_trail"
) -> void:
	## Configures this overworld creature directly from `{ "species_id", "level", "is_shiny" }`
	## without re-rolling shininess, preserving exact parity into BattleArena on collision.
	var normalized: Dictionary = p_spawn_data.duplicate(true)
	if not normalized.has("is_shiny"):
		normalized["is_shiny"] = GameState.roll_is_shiny() if GameState != null else false
	var hydrated: Dictionary = GameState.prepare_wild_encounter_from_spawn_data(normalized) if GameState != null else normalized
	configure_from_encounter(hydrated, p_home_rect, p_spawn_pos, p_habitat_id)
	spawn_data = get_spawn_data()


func configure_from_encounter(enc: Dictionary, p_home_rect: Rect2, p_spawn_pos: Vector2, p_habitat_id: String = "cycad_trail") -> void:
	encounter_dict = enc.duplicate(true)
	species_id = str(encounter_dict.get("species_id", "microrapt")).strip_edges().to_lower()
	level = clampi(int(encounter_dict.get("level", 4)), 1, GameState.MAX_LEVEL if GameState != null else 100)
	is_shiny = bool(encounter_dict.get("is_shiny", false))
	persistent_shiny_uid = str(encounter_dict.get("persistent_shiny_uid", persistent_shiny_uid)).strip_edges()
	spawn_data = {
		"species_id": species_id,
		"level": level,
		"is_shiny": is_shiny,
	}
	if not persistent_shiny_uid.is_empty():
		spawn_data["persistent_shiny_uid"] = persistent_shiny_uid
		encounter_dict["persistent_shiny_uid"] = persistent_shiny_uid
	is_alpha = bool(encounter_dict.get("is_alpha", false))
	is_static_alpha = bool(encounter_dict.get("is_static_alpha", false))
	static_alpha_id = str(encounter_dict.get("static_alpha_id", "")).strip_edges().to_lower()
	alpha_zone_id = str(encounter_dict.get("alpha_zone_id", p_habitat_id)).strip_edges().to_lower()
	alpha_relic_shards = int(encounter_dict.get("alpha_relic_shards", 0))
	alpha_exp_candy_id = str(encounter_dict.get("alpha_exp_candy_id", "")).strip_edges().to_lower()
	is_outbreak_spawn = bool(encounter_dict.get("is_mass_outbreak", false))
	has_hidden_ability = bool(encounter_dict.get("has_hidden_ability", encounter_dict.get("hidden_ability_unlocked", false)))
	rare_egg_move = str(encounter_dict.get("rare_egg_move", "")).strip_edges().to_lower()
	alpha_loot_item = str(encounter_dict.get("alpha_loot_item", "")).strip_edges().to_lower()
	habitat_id = p_habitat_id if not p_habitat_id.is_empty() else str(encounter_dict.get("habitat_id", "cycad_trail"))
	ai_temperament = TEMPERAMENT_TERRITORIAL if is_alpha else resolve_temperament(species_id)
	home_rect_2d = p_home_rect
	position = p_spawn_pos
	_wander_target = p_spawn_pos
	_wander_pause_t = randf_range(0.4, 1.8)
	hop_phase = randf() * TAU
	max_lifetime_sec = randf_range(38.0, 58.0)
	_refresh_2d_fallback_sprite()


func get_radar_preview_data() -> Dictionary:
	return {
		"species_id": species_id,
		"level": level,
		"is_shiny": is_shiny,
		"is_alpha": is_alpha,
		"potential_stars": ShinyVisuals.compute_potential_stars(encounter_dict),
		"has_hidden_ability": has_hidden_ability,
		"rare_egg_move": rare_egg_move,
		"source_type": "alpha" if is_alpha else "wild",
	}


func is_repelled_by_player() -> bool:
	# Visible Overworld Shinies are NEVER scared off or blocked by Repel!
	if is_shiny:
		return false
	if GameState == null or not GameState.is_repel_active():
		return false
	return level < GameState.get_lead_party_level()


func is_back_strike_approach(player_pos: Vector2, player_sneaking: bool) -> bool:
	var to_player := player_pos - global_position
	if to_player.length_squared() <= 0.01:
		return player_sneaking
	var dir_to_player := to_player.normalized()
	var face := facing_dir.normalized() if facing_dir.length_squared() > 0.01 else Vector2.DOWN
	var dot_val := face.dot(dir_to_player)
	# Behind the creature's back (dot < -0.20), or flanking while quietly sneaking (dot < 0.15)!
	return (dot_val < -0.20) or (player_sneaking and dot_val < 0.15)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	monitoring = true
	monitorable = false
	collision_layer = 0
	collision_mask = 1
	if not is_in_group("overworld_wild_creatures"):
		add_to_group("overworld_wild_creatures")
	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var sh := CircleShape2D.new()
		sh.radius = 10.5
		col.shape = sh
		add_child(col)
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	validate_and_relocate_spawn()
	_refresh_2d_fallback_sprite()
	# Arm brief post-flee / spawn-overlap contact grace so fleeing a persistent Shiny lets the player
	# safely walk away (e.g. to heal or buy Poke Balls) without getting caught in an instant collision loop.
	if is_shiny and not persistent_shiny_uid.is_empty() and GameState != null:
		if GameState.recent_fled_shiny_uid == persistent_shiny_uid:
			_contact_grace_sec = 2.5
			GameState.recent_fled_shiny_uid = ""
	var p_init := _find_overworld_player()
	if is_shiny and p_init != null and p_init.global_position.distance_to(global_position) < 26.0:
		_contact_grace_sec = maxf(_contact_grace_sec, 2.0)


func _exit_tree() -> void:
	# Persist the latest wandered position of any unresolved overworld Shiny when leaving the zone
	if is_shiny and not persistent_shiny_uid.is_empty() and GameState != null and GameState.has_persistent_overworld_shiny(persistent_shiny_uid):
		GameState.update_persistent_overworld_shiny_pos(persistent_shiny_uid, position)


func _find_owner_zone() -> OverworldZone2D:
	var cur := get_parent()
	while cur != null:
		if cur is OverworldZone2D:
			return cur as OverworldZone2D
		cur = cur.get_parent()
	return null


func validate_and_relocate_spawn(zone: OverworldZone2D = null) -> bool:
	## Relocates this wild creature to the nearest valid walkable grass/path tile if it ever initializes
	## inside a building footprint, roof overhang, water, cliff, or solid prop collider.
	var z: OverworldZone2D = zone if is_instance_valid(zone) else _find_owner_zone()
	if z == null or not z.is_point_blocked_for_creature_spawn(position, self):
		return false
	var safe_pos := z.find_nearest_walkable_ground_pos(position, self, 160.0, home_rect_2d)
	position = safe_pos
	_wander_target = safe_pos
	was_relocated_from_blocked_spawn = true
	return true


func _refresh_2d_fallback_sprite() -> void:
	if not is_inside_tree():
		return
	if _sprite_2d == null:
		_sprite_2d = Sprite2D.new()
		_sprite_2d.name = "WildCreatureSprite2D"
		_sprite_2d.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_sprite_2d)
	var dedicated_shiny_tex: Texture2D = ShinyVisuals.load_dedicated_shiny_texture(species_id) if is_shiny else null
	var tex: Texture2D = dedicated_shiny_tex
	if tex == null:
		tex = FusionSpriteBuilder._resolve_base_texture(species_id)
	if tex == null:
		tex = BW2SpriteAtlas.get_species_texture(species_id)
	_sprite_2d.texture = tex
	_sprite_2d.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if tex != null:
		var sc := clampf(22.0 / maxf(1.0, float(tex.get_height())), 0.16, 1.0)
		if is_alpha:
			sc *= BalanceConfig.get_active().alpha_sprite_scale
		_sprite_2d.scale = Vector2(sc, sc)
	_sprite_2d.position = Vector2(0.0, -5.0)
	# Tier 1 dedicated PNG renders directly without double-shifting; Tier 2/3 apply curated or deterministic hue shift
	ShinyVisuals.apply_to_canvas_item(_sprite_2d, species_id, is_shiny and dedicated_shiny_tex == null)
	_sync_overworld_shiny_cue()


func _sync_overworld_shiny_cue() -> void:
	if not is_inside_tree():
		return
	if is_shiny:
		if not is_instance_valid(shiny_cue):
			shiny_cue = get_node_or_null("OverworldShinyCue") as OverworldShinyCue
		if not is_instance_valid(shiny_cue):
			shiny_cue = OverworldShinyCue.new()
			shiny_cue.is_shiny = true
			add_child(shiny_cue)
		else:
			shiny_cue.set_shiny_active(true)
	elif is_instance_valid(shiny_cue):
		shiny_cue.set_shiny_active(false)


func _physics_process(delta: float) -> void:
	if _encounter_consumed:
		return
	age_sec += delta
	if _contact_grace_sec > 0.0:
		_contact_grace_sec = maxf(0.0, _contact_grace_sec - delta)
		var p_gr := _find_overworld_player()
		if p_gr != null and p_gr.global_position.distance_to(global_position) >= 32.0:
			# Once player steps cleanly away from the post-flee spot, allow immediate re-engagement if they walk back in
			_contact_grace_sec = 0.0
			_grace_cleared_by_distance = true
	# Anti-despawn protection: NEVER auto-despawn an active overworld Shiny, Mass Outbreak, or Static Alpha on a timer!
	if (not is_shiny) and (not is_outbreak_spawn) and (not is_static_alpha) and age_sec >= max_lifetime_sec:
		var p_far := _find_overworld_player()
		if p_far == null or p_far.global_position.distance_to(global_position) > 96.0:
			_encounter_consumed = true
			despawn_requested.emit(self)
			queue_free()
			return

	var player_node := _find_overworld_player()
	var player_locked := player_node != null and ("movement_locked" in player_node) and bool(player_node.get("movement_locked"))
	var player_sneaking := player_node != null and ("is_sneaking" in player_node) and bool(player_node.get("is_sneaking"))
	var player_running := player_node != null and ("is_running" in player_node) and bool(player_node.get("is_running"))
	var player_biking := player_node != null and ("is_riding_bike" in player_node) and bool(player_node.get("is_riding_bike"))
	var player_fast_moving := false
	if player_node != null and (player_running or player_biking):
		var pvel: Variant = player_node.get("velocity")
		player_fast_moving = (pvel is Vector2 and (pvel as Vector2).length() > 16.0)
	var desired_vel := Vector2.ZERO
	var now_alert := false

	if player_node != null and not player_locked:
		var to_player: Vector2 = player_node.global_position - global_position
		var dist: float = to_player.length()
		# Calm overworld wild AI: creatures wander peacefully unless the player RUNS/BIKES past nearby
		# OR walks right up close (< 24px standard, < 30px Alpha; sneaking lets you slip past calmly).
		var run_trigger_dist: float = 48.0 if is_alpha else 44.0
		var close_trigger_dist: float = 30.0 if is_alpha else 24.0
		var provoked: bool = (player_fast_moving and dist < run_trigger_dist) or ((not player_sneaking) and dist < close_trigger_dist)
		if is_repelled_by_player():
			# Repel active & creature is lower level than lead: actively hop away / never ambush!
			if dist < 56.0 and dist > 2.0:
				desired_vel = (-to_player.normalized()) * 30.0
		else:
			match ai_temperament:
				TEMPERAMENT_CURIOUS:
					if provoked and dist > 6.0:
						now_alert = true
						desired_vel = to_player.normalized() * 24.0
				TEMPERAMENT_TIMID:
					# Sneaking prevents timid creatures from spooking; walking calmly at a distance won't scatter them!
					if provoked and dist > 2.0:
						now_alert = false
						desired_vel = (-to_player.normalized()) * 32.0
				TEMPERAMENT_TERRITORIAL:
					if provoked and dist > 4.0:
						now_alert = true
						desired_vel = to_player.normalized() * (40.0 if is_alpha else 34.0)

	if now_alert and not is_alerted:
		_alert_timer = 1.6
	is_alerted = now_alert or _alert_timer > 0.0
	if _alert_timer > 0.0:
		_alert_timer = maxf(0.0, _alert_timer - delta)

	if desired_vel.length_squared() < 0.1:
		# Organic idle wandering & hopping inside home tall-grass rect
		if _wander_pause_t > 0.0:
			_wander_pause_t = maxf(0.0, _wander_pause_t - delta)
		else:
			var to_t := _wander_target - position
			if to_t.length() < 4.0:
				_pick_new_wander_target()
				_wander_pause_t = randf_range(0.7, 2.2)
			else:
				desired_vel = to_t.normalized() * 18.0

	move_velocity = desired_vel
	is_moving = desired_vel.length_squared() > 1.0
	if is_moving:
		facing_dir = desired_vel.normalized()
		hop_phase += delta * (12.0 if ai_temperament == TEMPERAMENT_TERRITORIAL and now_alert else 8.8)
		var next_pos := position + desired_vel * delta
		if home_rect_2d.size.x > 8.0 and home_rect_2d.size.y > 8.0:
			var pad := 10.0
			next_pos.x = clampf(next_pos.x, home_rect_2d.position.x + pad, home_rect_2d.end.x - pad)
			next_pos.y = clampf(next_pos.y, home_rect_2d.position.y + pad, home_rect_2d.end.y - pad)
		var owner_z := _find_owner_zone()
		if owner_z != null and owner_z.is_point_blocked_for_creature_spawn(next_pos, self):
			# Never step onto a building footprint/roof or non-walkable tile: pick a fresh unobstructed waypoint!
			_pick_new_wander_target()
			_wander_pause_t = 0.25
		else:
			position = next_pos
	else:
		hop_phase += delta * 3.0


func _pick_new_wander_target() -> void:
	var owner_z := _find_owner_zone()
	if home_rect_2d.size.x <= 12.0 or home_rect_2d.size.y <= 12.0:
		for _i in range(10):
			var cand := position + Vector2(randf_range(-20.0, 20.0), randf_range(-20.0, 20.0))
			if owner_z == null or not owner_z.is_point_blocked_for_creature_spawn(cand, self):
				_wander_target = cand
				return
		_wander_target = position
		return
	var pad := 12.0
	for _i in range(12):
		var cand := Vector2(
			randf_range(home_rect_2d.position.x + pad, home_rect_2d.end.x - pad),
			randf_range(home_rect_2d.position.y + pad, home_rect_2d.end.y - pad)
		)
		if owner_z == null or not owner_z.is_point_blocked_for_creature_spawn(cand, self):
			_wander_target = cand
			return
	_wander_target = position


func _find_overworld_player() -> Node2D:
	if not is_inside_tree() or get_tree() == null:
		return null
	var players := get_tree().get_nodes_in_group("player")
	for p in players:
		if p is Node2D and is_instance_valid(p):
			return p as Node2D
	return null


func _on_body_entered(body: Node) -> void:
	if _encounter_consumed or _contact_grace_sec > 0.0:
		return
	if body is Node2D and body.is_in_group("player"):
		if "movement_locked" in body and bool(body.get("movement_locked")):
			return
		# Repelled lower-level creatures never ambush/block the player passively!
		if is_repelled_by_player():
			return
		trigger_contact_encounter(body as Node2D)


func trigger_contact_encounter(player_node: Node = null, perform_scene_launch: bool = true, force_back_strike: bool = false) -> Dictionary:
	## Triggers a battle with THIS EXACT species, level, IVs, Shiny, Alpha & Back-Strike state, then despawns cleanly.
	if _encounter_consumed:
		return {}
	if GameState != null and GameState.party.is_empty():
		return {}
	_encounter_consumed = true

	var player_sneaking := player_node != null and ("is_sneaking" in player_node) and bool(player_node.get("is_sneaking"))
	var is_back_strike := force_back_strike
	if not is_back_strike and player_node is Node2D:
		is_back_strike = is_back_strike_approach((player_node as Node2D).global_position, player_sneaking)
	last_contact_was_back_strike = is_back_strike

	var enc: Dictionary = encounter_dict.duplicate(true)
	var current_spawn_data: Dictionary = get_spawn_data()
	if enc.is_empty():
		enc = GameState.prepare_wild_encounter_from_spawn_data(current_spawn_data)
	enc["species_id"] = species_id
	enc["level"] = level
	enc["is_shiny"] = is_shiny
	if is_shiny and GameState != null:
		if persistent_shiny_uid.is_empty():
			var owner_z_id := _find_owner_zone().zone_id if _find_owner_zone() != null else (GameState.current_zone_id if GameState != null else habitat_id)
			persistent_shiny_uid = GameState.register_persistent_overworld_shiny(owner_z_id, enc, position, home_rect_2d, habitat_id)
		else:
			GameState.update_persistent_overworld_shiny_pos(persistent_shiny_uid, position)
	if not persistent_shiny_uid.is_empty():
		enc["persistent_shiny_uid"] = persistent_shiny_uid
		current_spawn_data["persistent_shiny_uid"] = persistent_shiny_uid
	enc["spawn_data"] = current_spawn_data.duplicate(true)
	enc["is_alpha"] = is_alpha
	enc["is_static_alpha"] = is_static_alpha
	if not static_alpha_id.is_empty():
		enc["static_alpha_id"] = static_alpha_id
	if not alpha_zone_id.is_empty():
		enc["alpha_zone_id"] = alpha_zone_id
	if alpha_relic_shards > 0:
		enc["alpha_relic_shards"] = alpha_relic_shards
	if not alpha_exp_candy_id.is_empty():
		enc["alpha_exp_candy_id"] = alpha_exp_candy_id
	enc["is_mass_outbreak"] = is_outbreak_spawn
	enc["has_hidden_ability"] = has_hidden_ability
	if not rare_egg_move.is_empty():
		enc["rare_egg_move"] = rare_egg_move
	if not alpha_loot_item.is_empty():
		enc["alpha_loot_item"] = alpha_loot_item
	enc["habitat_id"] = habitat_id
	enc["from_overworld_spawn"] = true
	enc["is_back_strike"] = is_back_strike
	if is_back_strike:
		enc["catch_rate_multiplier"] = 1.5
		enc["opening_stun_sec"] = 1.5

	if is_instance_valid(player_node) and player_node.has_method("set_movement_locked"):
		player_node.call("set_movement_locked", true)

	if AudioManager != null:
		AudioManager.play_world_sfx("grass_rustle")
		if is_back_strike:
			AudioManager.play_sfx("hit_crit", 0.0, 0.5, "SFX_UI")
		if is_alpha:
			# Distinct low-pitched Alpha roar SFX on encounter!
			AudioManager.play_cry(species_id, 0.72)
			AudioManager.play_sfx("primal_awaken", -0.25, -4.5, "SFX_BATTLE")
		else:
			AudioManager.play_cry(species_id, 1.0)
	if GameState != null:
		GameState.mark_species_seen(species_id, is_shiny, false)

	if is_back_strike:
		back_strike_landed.emit(self, enc)
		if is_instance_valid(player_node) and player_node.has_signal("back_strike_triggered"):
			player_node.emit_signal("back_strike_triggered", self)

	contact_encounter_triggered.emit(self, enc)

	if perform_scene_launch and auto_launch_battle and not battle_scene_path.is_empty() and GameState != null:
		var combo_exp_mult: float = maxf(float(enc.get("bonus_exp_multiplier", 1.0)), CatchComboManager.get_exp_multiplier())
		var context: Dictionary = {
			"mode": "wild",
			"spawn_data": current_spawn_data.duplicate(true),
			"species_id": species_id,
			"level": level,
			"is_shiny": is_shiny,
			"persistent_shiny_uid": persistent_shiny_uid,
			"encounter": enc,
			"habitat_id": habitat_id,
			"weather": int(enc.get("weather", GameState.current_overworld_weather)),
			"time_phase": str(enc.get("time_phase", TimeOfDayManager.current_phase if TimeOfDayManager != null else "day")),
			"from_overworld_spawn": true,
			"is_alpha_encounter": is_alpha,
			"is_static_alpha": is_static_alpha,
			"static_alpha_id": static_alpha_id,
			"alpha_zone_id": alpha_zone_id,
			"alpha_relic_shards": alpha_relic_shards,
			"alpha_exp_candy_id": alpha_exp_candy_id,
			"alpha_loot_item": alpha_loot_item,
			"is_mass_outbreak": is_outbreak_spawn,
			"is_back_strike": is_back_strike,
			"catch_rate_multiplier": 1.5 if is_back_strike else 1.0,
			"opening_stun_sec": 1.5 if is_back_strike else 0.0,
			"bonus_exp_multiplier": combo_exp_mult,
		}
		GameState.apply_wild_encounter_weather(context)
		GameState.launch_battle(context, player_node, battle_scene_path)
	else:
		if is_instance_valid(player_node) and player_node.has_method("set_movement_locked"):
			player_node.call("set_movement_locked", false)

	despawn_requested.emit(self)
	queue_free()
	return enc

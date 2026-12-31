class_name HabitatEncounterZone
extends Area2D

## Tall-grass / habitat zone that syncs GameState.current_habitat_id & ambient weather
## on player entry and rolls weighted wild encounters (with Shiny Charm & default movesets)
## as OverworldPlayer moves inside the area.

signal player_entered_zone(zone_id: String)
signal encounter_triggered(encounter_data: Dictionary)

const AUTHENTIC_GRASS_STEP_RATE: float = 0.09
const AUTHENTIC_CAVE_STEP_RATE: float = 0.045
const ENTRY_GRACE_STEPS: int = 4

@export var zone_id: String = "cycad_trail"
@export var use_postgame_encounters: bool = false
@export_range(0.0, 1.0, 0.01) var encounter_rate_per_step: float = AUTHENTIC_GRASS_STEP_RATE
@export var step_distance_px: float = 16.0
@export var battle_scene_path: String = "res://scenes/arena_battle.tscn"
@export var auto_launch_battle: bool = true

var _tracked_player: Node2D = null
var _last_player_pos: Vector2 = Vector2.ZERO
var _accumulated_dist: float = 0.0
var _grace_steps_remaining: int = ENTRY_GRACE_STEPS
var _encounter_in_progress: bool = false


static func is_cave_like_habitat(hab: String) -> bool:
	var h := hab.strip_edges().to_lower()
	for kw in ["cave", "cavern", "crypt", "chasm", "vault", "trench", "mine", "catacomb", "tunnel", "grotto", "hollow"]:
		if h.contains(kw):
			return true
	return false


func get_effective_step_encounter_rate() -> float:
	var base := clampf(encounter_rate_per_step, 0.0, 1.0)
	# Normalize legacy exported 0.14 tall-grass/cave defaults to authentic mainline Pokémon rates (~9% grass / ~4.5% cave)
	if is_equal_approx(base, 0.14) or base > 0.11:
		base = AUTHENTIC_CAVE_STEP_RATE if is_cave_like_habitat(zone_id) else AUTHENTIC_GRASS_STEP_RATE
	elif is_cave_like_habitat(zone_id) and base > 0.06:
		base = AUTHENTIC_CAVE_STEP_RATE
	return base


func _ready() -> void:
	monitoring = true
	if zone_id.strip_edges().is_empty():
		push_warning("[HabitatEncounterZone:%s] Empty zone_id exported — defaulting to 'cycad_trail'." % name)
		zone_id = "cycad_trail"
	elif not use_postgame_encounters:
		PostgameEncounterManager.ensure_loaded()
		var clean_z := zone_id.strip_edges().to_lower()
		var is_known_main := GameState != null and (GameState.HABITAT_ENCOUNTERS.has(clean_z) or HabitatEncounterTables.ZONE_ID_ALIASES.has(clean_z))
		var is_known_fusion := not PostgameEncounterManager.get_habitat_table(clean_z).is_empty()
		if not is_known_main and not is_known_fusion:
			push_warning("[HabitatEncounterZone:%s] Unknown zone_id '%s' — resolving via HabitatEncounterTables." % [name, zone_id])
			zone_id = HabitatEncounterTables.resolve_habitat_id(clean_z)
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)


func _physics_process(_delta: float) -> void:
	if _encounter_in_progress or not is_instance_valid(_tracked_player):
		return
	if "movement_locked" in _tracked_player and bool(_tracked_player.get("movement_locked")):
		_last_player_pos = _tracked_player.global_position
		return

	var moved: float = _tracked_player.global_position.distance_to(_last_player_pos)
	_last_player_pos = _tracked_player.global_position
	if moved <= 0.05:
		return

	_accumulated_dist += moved
	var step_rate := get_effective_step_encounter_rate()
	while _accumulated_dist >= maxf(4.0, step_distance_px):
		_accumulated_dist -= maxf(4.0, step_distance_px)
		if _grace_steps_remaining > 0:
			_grace_steps_remaining -= 1
			continue
		if randf() < step_rate:
			_grace_steps_remaining = ENTRY_GRACE_STEPS
			trigger_encounter(_tracked_player)
			break


func _on_body_entered(body: Node) -> void:
	if body is Node2D and body.is_in_group("player"):
		_tracked_player = body as Node2D
		_last_player_pos = _tracked_player.global_position
		_accumulated_dist = 0.0
		_grace_steps_remaining = ENTRY_GRACE_STEPS
		GameState.set_current_habitat(zone_id)
		player_entered_zone.emit(zone_id)


func _on_body_exited(body: Node) -> void:
	if body == _tracked_player:
		_tracked_player = null
		_accumulated_dist = 0.0


func trigger_encounter(player_node: Node = null, force_shiny: bool = false) -> Dictionary:
	if _encounter_in_progress:
		return {}
	_encounter_in_progress = true
	var p_node: Node = player_node if is_instance_valid(player_node) else _tracked_player
	if is_instance_valid(p_node) and p_node.has_method("set_movement_locked"):
		p_node.call("set_movement_locked", true)

	var effective_zone := zone_id.strip_edges().to_lower()
	if effective_zone.is_empty():
		push_warning("[HabitatEncounterZone:%s] Triggered with empty zone_id — resolving to 'cycad_trail'." % name)
		effective_zone = "cycad_trail"
	GameState.set_current_habitat(effective_zone, GameState.current_overworld_weather)
	var encounter: Dictionary = {}
	var is_fusion_zone: bool = use_postgame_encounters
	if not is_fusion_zone:
		PostgameEncounterManager.ensure_loaded()
		is_fusion_zone = not PostgameEncounterManager.get_habitat_table(effective_zone).is_empty()

	if is_fusion_zone:
		encounter = PostgameEncounterManager.roll_fusion_region_encounter(effective_zone, false, force_shiny)
	elif GameState.is_prime_sovereign and not GameState.get_outbreak_for_zone(effective_zone).is_empty() and randf() < 0.35:
		encounter = PostgameEncounterManager.roll_outbreak_encounter(effective_zone, force_shiny)
	else:
		var field := HabitatEncounterTables.field_pool_id(effective_zone, GameState.current_zone_id)
		encounter = GameState.roll_habitat_encounter(field, GameState.BASE_SHINY_ODDS, force_shiny)

	# Scent / Super / Max Repel suppression: silently skip wild encounters below lead party member's level!
	if not encounter.is_empty() and EncounterQoL.should_repel_suppress_encounter(int(encounter.get("level", 5))):
		_encounter_in_progress = false
		if is_instance_valid(p_node) and p_node.has_method("set_movement_locked"):
			p_node.call("set_movement_locked", false)
		return { "suppressed_by_repel": true, "encounter_level": int(encounter.get("level", 5)), "lead_level": EncounterQoL.get_lead_party_level() }

	encounter_triggered.emit(encounter)

	if auto_launch_battle and not battle_scene_path.is_empty():
		var context: Dictionary = {
			"mode": "wild",
			"encounter": encounter,
			"habitat_id": zone_id,
			"weather": int(encounter.get("weather", GameState.current_overworld_weather)),
			"time_phase": str(encounter.get("time_phase", TimeOfDayManager.current_phase if TimeOfDayManager != null else "day")),
		}
		GameState.apply_wild_encounter_weather(context)
		GameState.launch_battle(context, p_node, battle_scene_path)
	else:
		_encounter_in_progress = false
		if is_instance_valid(p_node) and p_node.has_method("set_movement_locked"):
			p_node.call("set_movement_locked", false)

	return encounter

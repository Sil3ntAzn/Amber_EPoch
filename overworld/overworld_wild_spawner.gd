class_name OverworldWildSpawner
extends Node

## Manages Visible Tall-Grass OverworldWildCreature Spawns (2-4 per HabitatEncounterZone)
## and Gen 5 BW2 Shaking Grass Phenomena (every 20-30 steps near tall grass, max 1 per route).
## Pulls strictly from HabitatEncounterTables (respecting Day/Night, Weather, mixed canon/custom
## tables, and zero starters in regular grass).

signal wild_creature_spawned(creature: OverworldWildCreature)
signal wild_creature_despawned(creature: OverworldWildCreature)
signal shaking_grass_spawned(node: ShakingGrassNode)
signal shaking_grass_cleared

const WILD_CREATURE_SCENE_PATH: String = "res://overworld/OverworldWildCreature.tscn"
const SHAKING_GRASS_SCENE_PATH: String = "res://overworld/ShakingGrassNode.tscn"

const MIN_CREATURES_PER_ZONE: int = 1
const MAX_CREATURES_PER_ZONE: int = 2
const LURE_BONUS_SPAWNS_PER_ZONE: int = 1
const MAX_REGULAR_SPAWNS_PER_MAP: int = 5
const ALPHA_SPAWN_CHANCE: float = BalanceConfig.WILD_ALPHA_BASE_CHANCE
const SHAKING_GRASS_MIN_STEPS: int = 22
const SHAKING_GRASS_MAX_STEPS: int = 34
const STEP_PIXELS: float = 16.0
const RESPAWN_INTERVAL_SEC: float = 9.0

## Section 2B verification toggle: forces the next random wild spawn to roll as a Wild Alpha
## (bypassing the 1.5% / 2.5% roll & starter-route gate) while still testing caps & rewards cleanly.
@export var debug_force_alpha: bool = false

var zone_ref: OverworldZone2D = null
var encounter_zones: Array[HabitatEncounterZone] = []
var active_creatures: Array[OverworldWildCreature] = []
var active_shaking_grass: ShakingGrassNode = null

var _zone_targets: Dictionary = {} # instance_id -> int (2..4)
var _zone_rects: Dictionary = {} # instance_id -> Rect2
var _respawn_timer: float = 0.0
var _last_player_pos: Vector2 = Vector2.ZERO
var _has_last_pos: bool = false
var _step_dist_accum: float = 0.0
var _steps_near_grass: int = 0
var _next_shaking_step_threshold: int = 24


func setup_for_zone(zone: OverworldZone2D) -> void:
	zone_ref = zone
	encounter_zones.clear()
	_zone_targets.clear()
	_zone_rects.clear()
	_next_shaking_step_threshold = randi_range(SHAKING_GRASS_MIN_STEPS, SHAKING_GRASS_MAX_STEPS)
	_steps_near_grass = 0
	_step_dist_accum = 0.0
	_has_last_pos = false

	if zone_ref == null or zone_ref.ysort_entities == null:
		return

	for ch in zone_ref.ysort_entities.get_children():
		if ch is HabitatEncounterZone:
			var hz := ch as HabitatEncounterZone
			var rect := _compute_zone_rect(hz)
			if rect.size.x >= 24.0 and rect.size.y >= 24.0:
				encounter_zones.append(hz)
				var zid := hz.get_instance_id()
				_zone_rects[zid] = rect
				# Scale target count gently in [1, 2] based on patch area so routes stay spacious & authentic
				var area_tiles: float = (rect.size.x / 16.0) * (rect.size.y / 16.0)
				var target_cnt: int = clampi(int(round(area_tiles / 52.0)), MIN_CREATURES_PER_ZONE, MAX_CREATURES_PER_ZONE)
				_zone_targets[zid] = target_cnt
				# Connect encounter trigger so entering another wild battle clears active Shaking Grass cleanly!
				if not hz.encounter_triggered.is_connected(_on_other_battle_started):
					hz.encounter_triggered.connect(_on_other_battle_started)

	# 1. FIRST restore any unresolved persistent overworld Shinies in this zone (never lost across warps/saves/flees!)
	restore_persistent_shinies_for_zone()
	# 2. Connect live Mass Outbreak updates & initial population of 2-4 visible creatures per tall-grass patch!
	if GameState != null and not GameState.mass_outbreak_changed.is_connected(_on_mass_outbreak_changed):
		GameState.mass_outbreak_changed.connect(_on_mass_outbreak_changed)
	populate_initial_spawns()
	_sync_mass_outbreak_cluster_for_zone()


func restore_persistent_shinies_for_zone() -> Array[OverworldWildCreature]:
	## Re-instantiates every unresolved overworld Shiny recorded in GameState for this zone,
	## preserving exact species, level, IVs, nature, moves, Alpha/Outbreak flags, and position
	## until the player catches or defeats it.
	var restored: Array[OverworldWildCreature] = []
	if zone_ref == null or zone_ref.ysort_entities == null or GameState == null:
		return restored
	var zkey := _get_effective_zone_key("")
	if zkey.is_empty():
		return restored
	var saved_list: Array[Dictionary] = GameState.get_persistent_overworld_shinies_for_zone(zkey)
	for rec in saved_list:
		var uid := str(rec.get("uid", "")).strip_edges()
		if uid.is_empty():
			continue
		var already_active := false
		for existing_c in active_creatures:
			if is_instance_valid(existing_c) and existing_c.persistent_shiny_uid == uid:
				already_active = true
				break
		if already_active:
			continue
		var enc_raw: Variant = rec.get("encounter", {})
		if not (enc_raw is Dictionary):
			continue
		var enc: Dictionary = (enc_raw as Dictionary).duplicate(true)
		enc["is_shiny"] = true
		enc["persistent_shiny_uid"] = uid
		var hab_id := str(rec.get("habitat_id", enc.get("habitat_id", "cycad_trail"))).strip_edges().to_lower()
		var raw_pos: Variant = rec.get("pos", [0.0, 0.0])
		var spos := Vector2(float(raw_pos[0]), float(raw_pos[1])) if (raw_pos is Array and (raw_pos as Array).size() >= 2) else Vector2.ZERO
		var raw_hr: Variant = rec.get("home_rect", [])
		var rect := Rect2(float(raw_hr[0]), float(raw_hr[1]), float(raw_hr[2]), float(raw_hr[3])) if (raw_hr is Array and (raw_hr as Array).size() >= 4) else Rect2()
		var matched_hz: HabitatEncounterZone = _find_matching_zone_for_point(spos, hab_id)
		if (rect.size.x < 12.0 or rect.size.y < 12.0) and matched_hz != null:
			rect = _zone_rects.get(matched_hz.get_instance_id(), _compute_zone_rect(matched_hz)) as Rect2
		if spos.length_squared() <= 1.0:
			spos = _pick_reachable_pos_in_rect(rect, false) if rect.size.x >= 12.0 else Vector2(float(zone_ref.map_tiles_w) * 8.0, float(zone_ref.map_tiles_h) * 8.0)
		var c := _instantiate_creature(matched_hz, enc, rect, spos, hab_id)
		if c != null:
			restored.append(c)
	return restored


func _find_matching_zone_for_point(pt: Vector2, hab_id: String = "") -> HabitatEncounterZone:
	var best_hab: HabitatEncounterZone = null
	for hz in encounter_zones:
		if not is_instance_valid(hz):
			continue
		var r: Rect2 = _zone_rects.get(hz.get_instance_id(), _compute_zone_rect(hz)) as Rect2
		if r.has_point(pt):
			return hz
		if best_hab == null and not hab_id.is_empty() and hz.zone_id.strip_edges().to_lower() == hab_id:
			best_hab = hz
	if best_hab != null:
		return best_hab
	return encounter_zones[0] if not encounter_zones.is_empty() else null


func get_effective_target_for_zone(hz: HabitatEncounterZone) -> int:
	var base_target: int = int(_zone_targets.get(hz.get_instance_id(), MIN_CREATURES_PER_ZONE))
	if GameState != null and GameState.is_amber_lure_active():
		return base_target + LURE_BONUS_SPAWNS_PER_ZONE
	return base_target


func _count_regular_map_spawns() -> int:
	var cnt := 0
	for c in active_creatures:
		if is_instance_valid(c) and (not c.is_shiny) and (not c.is_outbreak_spawn) and (not c.is_static_alpha):
			cnt += 1
	return cnt


func populate_initial_spawns() -> void:
	# Reserve one visible encounter on arrival while the survey has local gaps.
	var survey_lead := OperationSynapseManager.get_current_act() >= 1
	var map_cap := MAX_REGULAR_SPAWNS_PER_MAP + (2 if (GameState != null and GameState.is_amber_lure_active()) else 0)
	for hz in encounter_zones:
		if not is_instance_valid(hz):
			continue
		if _count_regular_map_spawns() >= map_cap:
			break
		var target_cnt: int = get_effective_target_for_zone(hz)
		var existing := _count_creatures_for_zone(hz)
		for _i in range(maxi(0, target_cnt - existing)):
			if _count_regular_map_spawns() >= map_cap:
				break
			_spawn_random_creature_in_zone(hz, false, false, survey_lead)
			if not hz.use_postgame_encounters:
				survey_lead = false


func _on_mass_outbreak_changed(outbreak: Dictionary, _announcement: String) -> void:
	if zone_ref == null or not is_instance_valid(zone_ref):
		return
	if outbreak.is_empty():
		return
	if str(outbreak.get("zone_id", "")).strip_edges().to_lower() == zone_ref.zone_id.strip_edges().to_lower():
		_sync_mass_outbreak_cluster_for_zone()


func _sync_mass_outbreak_cluster_for_zone() -> Array[OverworldWildCreature]:
	var spawned: Array[OverworldWildCreature] = []
	if zone_ref == null or encounter_zones.is_empty():
		return spawned
	var ob := MassOutbreakManager.get_active_outbreak_for_zone(zone_ref.zone_id)
	if ob.is_empty():
		return spawned
	var sp_id := str(ob.get("species_id", "archaoplume")).strip_edges().to_lower()
	var want_cnt: int = clampi(int(ob.get("remaining", 6)), 1, MassOutbreakManager.MAX_CLUSTER_COUNT)
	var cur_outbreak_cnt := 0
	for c in active_creatures:
		if is_instance_valid(c) and c.is_outbreak_spawn:
			cur_outbreak_cnt += 1
	var to_spawn := maxi(0, want_cnt - cur_outbreak_cnt)
	if to_spawn <= 0:
		return spawned

	var host_hz := encounter_zones[0]
	var rect: Rect2 = _zone_rects.get(host_hz.get_instance_id(), _compute_zone_rect(host_hz)) as Rect2
	var cluster_center := rect.get_center()
	var hab_id := host_hz.zone_id.strip_edges().to_lower()
	var extra_rolls: int = 3 + (1 if GameState.is_amber_lure_active() else 0) # 4x Shiny boost (+ Lure reroll)

	for i in range(to_spawn):
		var ang := (float(i) / float(maxi(1, to_spawn))) * TAU + randf_range(-0.2, 0.2)
		var rad := randf_range(16.0, minf(rect.size.x, rect.size.y) * 0.42)
		var spos := Vector2(
			clampf(cluster_center.x + cos(ang) * rad, rect.position.x + 12.0, rect.end.x - 12.0),
			clampf(cluster_center.y + sin(ang) * rad, rect.position.y + 12.0, rect.end.y - 12.0)
		)
		if zone_ref.is_point_blocked_for_creature_spawn(spos):
			spos = zone_ref.find_nearest_walkable_ground_pos(spos, null, 144.0, rect)
		var sample_enc := HabitatEncounterTables.roll_habitat_encounter(_pool_id(hab_id), GameState.BASE_SHINY_ODDS, false)
		var lv := clampi(int(sample_enc.get("level", randi_range(5, 8))), 2, GameState.MAX_LEVEL)
		var enc := GameState.create_creature(sp_id, lv)
		enc["moves"] = GameState.get_default_moves_for_level(sp_id, lv)
		enc["is_shiny"] = GameState.roll_is_shiny(GameState.BOOSTED_SHINY_ODDS, true, true, sp_id, extra_rolls)
		enc["is_mass_outbreak"] = true
		enc["habitat_id"] = hab_id
		var creature := _instantiate_creature(host_hz, enc, rect, spos, hab_id)
		if creature != null:
			spawned.append(creature)
	return spawned


func get_active_outbreak_creatures() -> Array[OverworldWildCreature]:
	var out: Array[OverworldWildCreature] = []
	for c in active_creatures:
		if is_instance_valid(c) and c.is_outbreak_spawn:
			out.append(c)
	return out


func _exit_tree() -> void:
	if GameState != null and GameState.mass_outbreak_changed.is_connected(_on_mass_outbreak_changed):
		GameState.mass_outbreak_changed.disconnect(_on_mass_outbreak_changed)
	active_shaking_grass = null
	active_creatures.clear()


func _physics_process(delta: float) -> void:
	if zone_ref == null or not is_instance_valid(zone_ref) or encounter_zones.is_empty():
		return

	# Clean pruned references
	for i in range(active_creatures.size() - 1, -1, -1):
		if not is_instance_valid(active_creatures[i]):
			active_creatures.remove_at(i)

	# Periodic respawn check with calm map-wide cap so overworld stays clean and breathable
	_respawn_timer += delta
	if _respawn_timer >= RESPAWN_INTERVAL_SEC:
		_respawn_timer = 0.0
		var map_cap := MAX_REGULAR_SPAWNS_PER_MAP + (2 if (GameState != null and GameState.is_amber_lure_active()) else 0)
		if _count_regular_map_spawns() < map_cap:
			for hz in encounter_zones:
				if not is_instance_valid(hz):
					continue
				var target_cnt: int = get_effective_target_for_zone(hz)
				if _count_creatures_for_zone(hz) < target_cnt:
					_spawn_random_creature_in_zone(hz, false)
					break # Smoothly trickle 1 spawn per cycle

	# Step tracking near tall grass -> Gen 5 BW2 Shaking Grass Phenomena (every 20-30 steps, max 1 per route!)
	var p := zone_ref.player
	if not is_instance_valid(p) or p.movement_locked:
		_has_last_pos = false
		return

	if not _has_last_pos:
		_last_player_pos = p.global_position
		_has_last_pos = true
		return

	var moved: float = p.global_position.distance_to(_last_player_pos)
	_last_player_pos = p.global_position
	if moved <= 0.1 or moved > 64.0:
		return

	var near_hz := _find_nearest_grass_zone(p.global_position, 96.0)
	if near_hz == null:
		return

	_step_dist_accum += moved
	while _step_dist_accum >= STEP_PIXELS:
		_step_dist_accum -= STEP_PIXELS
		_steps_near_grass += 1
		if not is_instance_valid(active_shaking_grass) and _steps_near_grass >= _next_shaking_step_threshold:
			_steps_near_grass = 0
			_next_shaking_step_threshold = randi_range(SHAKING_GRASS_MIN_STEPS, SHAKING_GRASS_MAX_STEPS)
			spawn_shaking_grass(near_hz)


func _on_other_battle_started(_enc: Dictionary = {}) -> void:
	# Never wipe an active Shaking Grass tile if it holds a pre-rolled Shiny!
	if is_instance_valid(active_shaking_grass) and bool(active_shaking_grass.preview_encounter.get("is_shiny", false)):
		return
	clear_active_shaking_grass()


func _compute_zone_rect(hz: HabitatEncounterZone) -> Rect2:
	var col := hz.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col != null and col.shape is RectangleShape2D:
		var sz: Vector2 = (col.shape as RectangleShape2D).size
		var ctr: Vector2 = hz.position + col.position
		return Rect2(ctr - sz * 0.5, sz)
	return Rect2(hz.position - Vector2(48.0, 48.0), Vector2(96.0, 96.0))


func _count_creatures_for_zone(hz: HabitatEncounterZone) -> int:
	var zid := hz.get_instance_id()
	var cnt := 0
	for c in active_creatures:
		if is_instance_valid(c) and int(c.get_meta("source_zone_iid", 0)) == zid:
			cnt += 1
	return cnt


func _pick_reachable_pos_in_rect(rect: Rect2, avoid_player: bool = true) -> Vector2:
	var pad := 14.0
	var p_pos := zone_ref.player.global_position if (zone_ref != null and is_instance_valid(zone_ref.player)) else Vector2(-9999.0, -9999.0)
	var best_pos := rect.get_center()
	var found_unblocked := false
	for _try in range(18):
		var cand := Vector2(
			randf_range(rect.position.x + pad, maxf(rect.position.x + pad, rect.end.x - pad)),
			randf_range(rect.position.y + pad, maxf(rect.position.y + pad, rect.end.y - pad))
		)
		if zone_ref != null and zone_ref.is_point_blocked_for_creature_spawn(cand):
			continue
		if avoid_player and cand.distance_to(p_pos) < 34.0:
			if not found_unblocked:
				best_pos = cand
				found_unblocked = true
			continue
		var too_close := false
		for c in active_creatures:
			if is_instance_valid(c) and c.position.distance_to(cand) < 26.0:
				too_close = true
				break
		if not too_close:
			return cand
		best_pos = cand
		found_unblocked = true
	if zone_ref != null and zone_ref.is_point_blocked_for_creature_spawn(best_pos):
		return zone_ref.find_nearest_walkable_ground_pos(best_pos, null, 160.0, rect)
	return best_pos


func _find_nearest_grass_zone(pos_2d: Vector2, max_dist: float) -> HabitatEncounterZone:
	var best: HabitatEncounterZone = null
	var best_d := max_dist
	for hz in encounter_zones:
		if not is_instance_valid(hz):
			continue
		var rect: Rect2 = _zone_rects.get(hz.get_instance_id(), _compute_zone_rect(hz)) as Rect2
		var clamped := Vector2(
			clampf(pos_2d.x, rect.position.x, rect.end.x),
			clampf(pos_2d.y, rect.position.y, rect.end.y)
		)
		var d := pos_2d.distance_to(clamped)
		if d <= best_d:
			best_d = d
			best = hz
	return best


func _pool_id(habitat: String) -> String:
	return HabitatEncounterTables.field_pool_id(habitat, zone_ref.zone_id)


func place_route_roamers() -> void:
	if not is_instance_valid(zone_ref) or not is_instance_valid(zone_ref.player):
		return
	var roamers := RoamingLegendaryManager.get_roamers_on_route(zone_ref.zone_id)
	if roamers.is_empty():
		return
	# A trainer may enter through the two-tile warp margin or a doorway,
	# both excluded from the creature navigation grid.
	var center := zone_ref.find_nearest_walkable_ground_pos(zone_ref.player.global_position)
	var taken: Array[Vector2] = []
	var present: Array[String] = []
	for creature in active_creatures:
		if is_instance_valid(creature):
			taken.append(creature.global_position)
			if creature.encounter_dict.get("is_roamer", false):
				present.append(creature.species_id)
	for state in roamers:
		var species := str(state.get("species_id", ""))
		if species.is_empty() or species in present:
			continue
		var point := _nearby_roamer_position(center, taken)
		if not point.is_finite():
			continue
		var encounter := RoamingLegendaryManager.build_roamer_encounter_dict(species)
		if encounter.is_empty():
			continue
		var habitat := zone_ref.canonical_habitat_id
		encounter["habitat_id"] = habitat
		var territory := Rect2(point - Vector2(20, 20), Vector2(40, 40))
		_instantiate_creature(null, encounter, territory, point, habitat)
		taken.append(point)
		present.append(species)


func _nearby_roamer_position(center: Vector2, occupied: Array[Vector2]) -> Vector2:
	# Look for open ground on the same side of walls and water as the trainer.
	for radius in [64, 88, 48]:
		for i in range(16):
			var offset := Vector2.RIGHT.rotated(i * TAU / 16.0) * float(radius)
			var point := center + offset
			if occupied.any(func(p: Vector2) -> bool: return p.distance_to(point) < 28.0):
				continue
			var clear := true
			for step in range(2, 9):
				if zone_ref.is_point_blocked_for_creature_spawn(center + offset * (step / 8.0)):
					clear = false
					break
			if clear:
				return point
	return Vector2.INF


func _get_effective_zone_key(hab_id: String = "") -> String:
	var zk := zone_ref.zone_id.strip_edges().to_lower() if is_instance_valid(zone_ref) else ""
	if zk.is_empty():
		zk = hab_id.strip_edges().to_lower()
	return zk


func count_active_random_wild_alphas() -> int:
	## Counts active random Wild Alphas in this zone (strictly excluding Fixed/Static landmark Alphas!).
	var cnt := 0
	for c in active_creatures:
		if is_instance_valid(c) and c.is_alpha and not c.is_static_alpha:
			cnt += 1
	return cnt


func get_effective_wild_alpha_chance(hab_id: String = "") -> float:
	var cfg := BalanceConfig.get_active()
	var zkey := _get_effective_zone_key(hab_id)
	var cleared: Array = GameState.cleared_apex_trials if GameState != null else []
	return cfg.get_wild_alpha_spawn_chance(zkey, cleared)


func can_spawn_random_wild_alpha(hab_id: String = "", ignore_cooldown_for_debug: bool = false) -> bool:
	var cfg := BalanceConfig.get_active()
	if count_active_random_wild_alphas() >= maxi(1, cfg.max_active_wild_alphas_per_zone):
		return false
	var zkey := _get_effective_zone_key(hab_id)
	if (not ignore_cooldown_for_debug) and GameState != null and GameState.is_wild_alpha_on_cooldown(zkey):
		return false
	return true


func _spawn_random_creature_in_zone(hz: HabitatEncounterZone, force_shiny: bool = false, force_alpha: bool = false, survey_lead: bool = false) -> OverworldWildCreature:
	if zone_ref == null or zone_ref.ysort_entities == null or not is_instance_valid(hz):
		return null
	var rect: Rect2 = _zone_rects.get(hz.get_instance_id(), _compute_zone_rect(hz)) as Rect2
	var hab_id := hz.zone_id.strip_edges().to_lower()
	if hab_id.is_empty():
		hab_id = "cycad_trail"

	var lure_on: bool = GameState != null and GameState.is_amber_lure_active()
	var combo_rare: bool = CatchComboManager.are_rare_spawns_unlocked()
	var combo_shiny_mult: int = CatchComboManager.get_shiny_roll_multiplier()
	var combo_ivs: int = CatchComboManager.get_guaranteed_max_ivs()
	var combo_exp: float = CatchComboManager.get_exp_multiplier()

	var enc: Dictionary = {}
	if survey_lead and not hz.use_postgame_encounters:
		enc = HabitatEncounterTables.roll_synapse_anomaly_encounter(_pool_id(hab_id), GameState.BASE_SHINY_ODDS, force_shiny, -1.0, true)
	# Rare Route Spawn unlock (Catch Combo 21+ OR Amber Lure rare boost)
	var rare_chance: float = (0.28 if combo_rare else 0.0) + (0.22 if lure_on else 0.0)
	if enc.is_empty() and (not hz.use_postgame_encounters) and rare_chance > 0.0 and randf() < rare_chance:
		var valid_rares: Array[String] = []
		for rsp in CatchComboManager.RARE_COMBO_SPECIES:
			if GameState.has_species(rsp) and not HabitatEncounterTables.is_starter_species(rsp):
				valid_rares.append(rsp)
		if not valid_rares.is_empty():
			var chosen_r := valid_rares[randi() % valid_rares.size()]
			var sample_rare := HabitatEncounterTables.roll_habitat_encounter(_pool_id(hab_id), GameState.BASE_SHINY_ODDS, false)
			var rare_lv := clampi(int(sample_rare.get("level", randi_range(5, 8))), 2, GameState.MAX_LEVEL)
			enc = GameState.prepare_wild_encounter(chosen_r, rare_lv, GameState.BASE_SHINY_ODDS, force_shiny)
			enc["habitat_id"] = hab_id
			enc["is_rare_spawn"] = true

	if enc.is_empty():
		if hz.use_postgame_encounters:
			PostgameEncounterManager.ensure_loaded()
			enc = PostgameEncounterManager.roll_fusion_region_encounter(hab_id, false, force_shiny)
		else:
			enc = HabitatEncounterTables.roll_habitat_encounter(_pool_id(hab_id), GameState.BASE_SHINY_ODDS, force_shiny)

	# Hard safety guard: NEVER spawn starters in regular tall grass!
	var sp_id := str(enc.get("species_id", "microrapt")).strip_edges().to_lower()
	if HabitatEncounterTables.is_starter_species(sp_id):
		enc = GameState.prepare_wild_encounter("microrapt", clampi(int(enc.get("level", 4)), 3, 8), GameState.BASE_SHINY_ODDS, force_shiny)
		enc["habitat_id"] = hab_id
		sp_id = "microrapt"

	var is_roamer_enc := bool(enc.get("is_roamer", false))

	# Extra Shiny rerolls from Catch Combo (11+: 2x, 21+: 3x, 31+: 4x) & Amber Lure (+1 reroll)!
	# Preserves a Roaming Legendary's persisted shininess & IVs untouched.
	if not is_roamer_enc:
		var extra_shiny_rolls: int = maxi(0, combo_shiny_mult - 1) + (1 if lure_on else 0)
		if (not bool(enc.get("is_shiny", false))) and extra_shiny_rolls > 0:
			if GameState.roll_is_shiny(GameState.BASE_SHINY_ODDS, false, false, sp_id, extra_shiny_rolls - 1):
				enc["is_shiny"] = true
				GameState.shiny_pity_counter = 0

		# Catch Combo guaranteed IVs & EXP bonus
		if combo_ivs > 0:
			CatchComboManager.apply_guaranteed_ivs(enc, combo_ivs)
		if combo_exp > 1.0:
			enc["bonus_exp_multiplier"] = maxf(float(enc.get("bonus_exp_multiplier", 1.0)), combo_exp)

		# Section 2B Rare Wild Alpha Roll:
		#  - 0.0% in Act 1 starter routes until first Elemental Crest is earned
		#  - 1.5% base chance; 2.5% after defeating the regional Warden
		#  - Hard cap: MAX_ACTIVE_WILD_ALPHAS_PER_ZONE (1) + 180.0s zone respawn cooldown
		#  - debug_force_alpha bypasses the roll probability for instant QA verification (still respects zone cap!)
		var cfg_bal := BalanceConfig.get_active()
		var want_forced := force_alpha or debug_force_alpha
		var alpha_eligible := can_spawn_random_wild_alpha(hab_id, want_forced)
		var alpha_chance := get_effective_wild_alpha_chance(hab_id)
		if alpha_eligible and (want_forced or (alpha_chance > 0.0 and randf() < alpha_chance)):
			var zone_cap := HabitatEncounterTables.get_zone_wild_level_cap(hab_id, maxi(5, int(enc.get("level", 5))))
			# Preserve authentic single 1/4096 shiny roll (3/4096 with Shiny Charm) — never double-roll Alphas!
			var alpha_shiny := force_shiny or bool(enc.get("is_shiny", false))
			enc["is_shiny"] = alpha_shiny
			enc["is_static_alpha"] = false
			enc["alpha_zone_id"] = _get_effective_zone_key(hab_id)
			GameState.upgrade_encounter_to_alpha(enc, zone_cap)

	var spawn_pos := _pick_reachable_pos_in_rect(rect, true)
	return _instantiate_creature(hz, enc, rect, spawn_pos, hab_id)


func spawn_static_alpha(
	static_alpha_id: String,
	species_id: String,
	zone_wild_cap: int = 18,
	pos_2d: Vector2 = Vector2.ZERO,
	hz: HabitatEncounterZone = null,
	force_shiny: bool = false
) -> OverworldWildCreature:
	## Spawns a Fixed / Static Landmark Guardian Alpha cleanly separated from random wild Alpha rolls & cap.
	## Respawns on a 2 in-game day timer tracked via GameState.static_alpha_cleared_day.
	if zone_ref == null or zone_ref.ysort_entities == null:
		return null
	var sid := static_alpha_id.strip_edges().to_lower()
	if GameState != null and not GameState.is_static_alpha_available(sid):
		return null
	var target_hz := hz if is_instance_valid(hz) else (encounter_zones[0] if not encounter_zones.is_empty() else null)
	if target_hz == null:
		return null
	var rect: Rect2 = _zone_rects.get(target_hz.get_instance_id(), _compute_zone_rect(target_hz)) as Rect2
	var hab_id := target_hz.zone_id.strip_edges().to_lower()
	var cfg_bal := BalanceConfig.get_active()
	var is_sh := cfg_bal.roll_alpha_is_shiny(GameState.has_shiny_charm() if GameState != null else false, force_shiny)
	var enc := GameState.prepare_wild_encounter(species_id, maxi(6, zone_wild_cap), GameState.BASE_SHINY_ODDS, is_sh)
	enc["is_shiny"] = is_sh
	enc["habitat_id"] = hab_id
	enc["is_static_alpha"] = true
	enc["static_alpha_id"] = sid
	enc["alpha_zone_id"] = _get_effective_zone_key(hab_id)
	GameState.upgrade_encounter_to_alpha(enc, maxi(6, zone_wild_cap))
	var spawn_pos := pos_2d if pos_2d.length_squared() > 1.0 else _pick_reachable_pos_in_rect(rect, false)
	return _instantiate_creature(target_hz, enc, rect, spawn_pos, hab_id)


func force_spawn_wild_creature(
	hz: HabitatEncounterZone = null,
	species_id: String = "microrapt",
	level: int = 5,
	force_shiny: bool = false,
	pos_2d: Vector2 = Vector2.ZERO,
	force_alpha: bool = false
) -> OverworldWildCreature:
	## Deterministic spawn helper for QA tests & visual showcases.
	if zone_ref == null or zone_ref.ysort_entities == null:
		return null
	var target_hz := hz if is_instance_valid(hz) else (encounter_zones[0] if not encounter_zones.is_empty() else null)
	if target_hz == null:
		return null
	var rect: Rect2 = _zone_rects.get(target_hz.get_instance_id(), _compute_zone_rect(target_hz)) as Rect2
	var hab_id := target_hz.zone_id.strip_edges().to_lower()
	var enc := GameState.prepare_wild_encounter(species_id, level, GameState.BASE_SHINY_ODDS, force_shiny)
	enc["habitat_id"] = hab_id
	if force_alpha or debug_force_alpha:
		var cfg_bal := BalanceConfig.get_active()
		var alpha_sh := force_shiny or cfg_bal.roll_alpha_is_shiny(GameState.has_shiny_charm() if GameState != null else false, false)
		enc["is_shiny"] = alpha_sh
		enc["is_static_alpha"] = false
		enc["alpha_zone_id"] = _get_effective_zone_key(hab_id)
		GameState.upgrade_encounter_to_alpha(enc, level)
	var spawn_pos := pos_2d if pos_2d.length_squared() > 1.0 else _pick_reachable_pos_in_rect(rect, false)
	return _instantiate_creature(target_hz, enc, rect, spawn_pos, hab_id)


func spawn_from_spawn_data(
	spawn_data: Dictionary,
	pos_2d: Vector2 = Vector2.ZERO,
	hz: HabitatEncounterZone = null
) -> OverworldWildCreature:
	## Spawns a visible overworld creature directly from `{ "species_id", "level", "is_shiny" }`
	## preserving exact shininess across overworld visuals and BattleArena collision handoff.
	if zone_ref == null or zone_ref.ysort_entities == null:
		return null
	var target_hz := hz if is_instance_valid(hz) else (encounter_zones[0] if not encounter_zones.is_empty() else null)
	if target_hz == null:
		return null
	var rect: Rect2 = _zone_rects.get(target_hz.get_instance_id(), _compute_zone_rect(target_hz)) as Rect2
	var hab_id := target_hz.zone_id.strip_edges().to_lower()
	var normalized: Dictionary = spawn_data.duplicate(true)
	if not normalized.has("is_shiny"):
		normalized["is_shiny"] = GameState.roll_is_shiny() if GameState != null else false
	var enc := GameState.prepare_wild_encounter_from_spawn_data(normalized)
	enc["habitat_id"] = hab_id
	var spawn_pos := pos_2d if pos_2d.length_squared() > 1.0 else _pick_reachable_pos_in_rect(rect, false)
	return _instantiate_creature(target_hz, enc, rect, spawn_pos, hab_id)


func _instantiate_creature(
	hz: HabitatEncounterZone,
	enc: Dictionary,
	rect: Rect2,
	spawn_pos: Vector2,
	hab_id: String
) -> OverworldWildCreature:
	var creature: OverworldWildCreature = null
	if ResourceLoader.exists(WILD_CREATURE_SCENE_PATH):
		var ps := ResourceLoader.load(WILD_CREATURE_SCENE_PATH) as PackedScene
		if ps != null:
			creature = ps.instantiate() as OverworldWildCreature
	if creature == null:
		creature = OverworldWildCreature.new()
	var validated_pos := spawn_pos
	if zone_ref != null and zone_ref.is_point_blocked_for_creature_spawn(validated_pos):
		validated_pos = zone_ref.find_nearest_walkable_ground_pos(validated_pos, null, 160.0, rect)
	creature.name = "Wild_%s_%d" % [str(enc.get("species_id", "mon")).capitalize(), randi() % 99999]
	if is_instance_valid(hz):
		creature.set_meta("source_zone_iid", hz.get_instance_id())
	creature.configure_from_encounter(enc, rect, validated_pos, hab_id)
	# Auto-persist EVERY overworld Shiny in GameState immediately upon spawning so it stays
	# across warps, save/load, other battles, flees, and blackouts until caught or defeated!
	if creature.is_shiny and GameState != null and not bool(enc.get("is_roamer", false)):
		var zkey := _get_effective_zone_key(hab_id)
		var existing_uid := creature.persistent_shiny_uid
		if existing_uid.is_empty() or not GameState.has_persistent_overworld_shiny(existing_uid):
			var uid := GameState.register_persistent_overworld_shiny(zkey, creature.encounter_dict, validated_pos, rect, hab_id, existing_uid)
			creature.persistent_shiny_uid = uid
			creature.encounter_dict["persistent_shiny_uid"] = uid
			creature.spawn_data["persistent_shiny_uid"] = uid
	creature.contact_encounter_triggered.connect(_on_creature_contact_encounter)
	creature.despawn_requested.connect(_on_creature_despawn_requested)
	zone_ref.ysort_entities.add_child(creature)
	active_creatures.append(creature)
	wild_creature_spawned.emit(creature)
	return creature


func _on_creature_contact_encounter(_creature: OverworldWildCreature, _enc: Dictionary) -> void:
	# Entering a battle clears any active non-Shiny Shaking Grass on this route cleanly!
	if is_instance_valid(active_shaking_grass) and bool(active_shaking_grass.preview_encounter.get("is_shiny", false)):
		return
	clear_active_shaking_grass()


func _on_creature_despawn_requested(creature: OverworldWildCreature) -> void:
	active_creatures.erase(creature)
	wild_creature_despawned.emit(creature)


func spawn_shaking_grass(hz: HabitatEncounterZone = null, pos_2d: Vector2 = Vector2.ZERO) -> ShakingGrassNode:
	if zone_ref == null or zone_ref.ysort_entities == null:
		return null
	clear_active_shaking_grass()
	var target_hz := hz if is_instance_valid(hz) else (encounter_zones[0] if not encounter_zones.is_empty() else null)
	if target_hz == null:
		return null
	var rect: Rect2 = _zone_rects.get(target_hz.get_instance_id(), _compute_zone_rect(target_hz)) as Rect2
	var spawn_pos := pos_2d if pos_2d.length_squared() > 1.0 else _pick_reachable_pos_in_rect(rect, true)

	var node: ShakingGrassNode = null
	if ResourceLoader.exists(SHAKING_GRASS_SCENE_PATH):
		var ps := ResourceLoader.load(SHAKING_GRASS_SCENE_PATH) as PackedScene
		if ps != null:
			node = ps.instantiate() as ShakingGrassNode
	if node == null:
		node = ShakingGrassNode.new()
	node.name = "ActiveShakingGrassPhenomenon"
	node.habitat_id = _pool_id(target_hz.zone_id.strip_edges().to_lower())
	node.position = spawn_pos
	node.phenomenon_cleared.connect(func(_n: ShakingGrassNode) -> void:
		if active_shaking_grass == _n:
			active_shaking_grass = null
		shaking_grass_cleared.emit()
	)
	zone_ref.ysort_entities.add_child(node)
	active_shaking_grass = node
	shaking_grass_spawned.emit(node)
	return node


func force_spawn_shaking_grass(hz: HabitatEncounterZone = null, pos_2d: Vector2 = Vector2.ZERO) -> ShakingGrassNode:
	return spawn_shaking_grass(hz, pos_2d)


func clear_active_shaking_grass() -> void:
	if is_instance_valid(active_shaking_grass):
		var old := active_shaking_grass
		active_shaking_grass = null
		old.clear_phenomenon()


func get_active_wild_creatures() -> Array[OverworldWildCreature]:
	var out: Array[OverworldWildCreature] = []
	for c in active_creatures:
		if is_instance_valid(c):
			out.append(c)
	return out


func get_active_shaking_grass() -> ShakingGrassNode:
	return active_shaking_grass if is_instance_valid(active_shaking_grass) else null

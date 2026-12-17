class_name MoveDatabase
extends RefCounted

## Complete data-driven registry and cache of 119 competitive MoveVFXData entries
## spanning all 18 elemental types, setup/debuff/status/recovery moves, hazards,
## weather, terrain, critical hits, recoil/drain, Knock Off, pivot switches, and Baton Pass.

const TYPE_COLORS: Dictionary = {
	"Normal":   Color(0.84, 0.84, 0.78),
	"Fire":     Color(1.00, 0.44, 0.18),
	"Water":    Color(0.28, 0.68, 1.00),
	"Grass":    Color(0.36, 0.86, 0.42),
	"Electric": Color(1.00, 0.90, 0.24),
	"Ice":      Color(0.54, 0.92, 1.00),
	"Fighting": Color(0.86, 0.30, 0.24),
	"Poison":   Color(0.74, 0.34, 0.90),
	"Ground":   Color(0.84, 0.68, 0.36),
	"Flying":   Color(0.64, 0.78, 1.00),
	"Psychic":  Color(0.98, 0.42, 0.72),
	"Bug":      Color(0.68, 0.82, 0.22),
	"Rock":     Color(0.76, 0.66, 0.42),
	"Ghost":    Color(0.50, 0.40, 0.78),
	"Dragon":   Color(0.46, 0.42, 0.98),
	"Dark":     Color(0.42, 0.36, 0.46),
	"Steel":    Color(0.74, 0.78, 0.86),
	"Fairy":    Color(0.98, 0.66, 0.86),
}

const SOUND_MOVE_IDS: PackedStringArray = [
	"hyper_voice",
	"bug_buzz",
	"disarming_voice",
	"perish_song",
	"growl",
	"screech",
	"parting_shot",
	"heal_bell",
	"roar",
]

static var _cache: Dictionary = {}
static var _initialized: bool = false


static func get_move(move_id: String) -> MoveVFXData:
	_ensure_initialized()
	var key: String = move_id.strip_edges().to_lower()
	if not _cache.has(key):
		return null
	return _cache[key] as MoveVFXData


static func has_move(move_id: String) -> bool:
	_ensure_initialized()
	return _cache.has(move_id.strip_edges().to_lower())


static func get_all_move_ids() -> Array[String]:
	_ensure_initialized()
	var ids: Array[String] = []
	for k in _cache.keys():
		ids.append(str(k))
	return ids


static func get_moves_by_type(element_type: String) -> Array[MoveVFXData]:
	_ensure_initialized()
	var needle: String = element_type.strip_edges().to_lower()
	var list: Array[MoveVFXData] = []
	for mv_raw in _cache.values():
		var mv: MoveVFXData = mv_raw as MoveVFXData
		if mv != null and mv.element_type.to_lower() == needle:
			list.append(mv)
	return list


static func clear_cache() -> void:
	_cache.clear()
	_initialized = false


static func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_register_elemental_attacks()
	_register_status_setup_recovery_debuff()
	_register_field_control_and_switch()


static func _reg(
	id: String,
	title: String,
	elem: String,
	cat: MoveVFXData.Category,
	pwr: int,
	acc: float,
	cd: float,
	opts: Dictionary = {}
) -> void:
	var mv := MoveVFXData.new()
	mv.move_id = id
	mv.display_name = title
	mv.element_type = elem
	mv.category = cat
	mv.power = pwr
	mv.accuracy = acc
	mv.cooldown = cd
	mv.priority = int(opts.get("priority", 0))
	mv.range_px = float(opts.get("range_px", 105.0 if cat == MoveVFXData.Category.PHYSICAL else 195.0))
	mv.is_contact = bool(opts.get("is_contact", false))
	mv.is_multi_hit = bool(opts.get("is_multi_hit", false))
	mv.hit_count = int(opts.get("hit_count", 1))

	mv.inflicts_status = int(opts.get("inflicts_status", ArenaBattler.StatusCondition.NONE))
	mv.status_chance = float(opts.get("status_chance", 1.0 if mv.inflicts_status != ArenaBattler.StatusCondition.NONE else 0.0))
	if mv.inflicts_status != ArenaBattler.StatusCondition.NONE:
		mv.status_effect = ArenaBattler.status_to_string(mv.inflicts_status)

	var self_sc: Variant = opts.get("self_stat_changes", {})
	if self_sc is Dictionary:
		mv.self_stat_changes = (self_sc as Dictionary).duplicate(true)
	var target_sc: Variant = opts.get("target_stat_changes", {})
	if target_sc is Dictionary:
		mv.target_stat_changes = (target_sc as Dictionary).duplicate(true)
	mv.stat_change_chance = float(opts.get("stat_change_chance", 1.0))

	mv.crit_stage_bonus = int(opts.get("crit_stage_bonus", 0))
	mv.grants_focus_energy = bool(opts.get("grants_focus_energy", false))

	mv.sets_weather = int(opts.get("sets_weather", GameState.Weather.NONE))
	mv.weather_duration = float(opts.get("weather_duration", 18.0))
	mv.sets_terrain = int(opts.get("sets_terrain", GameState.Terrain.NONE))
	mv.terrain_duration = float(opts.get("terrain_duration", 16.0))
	mv.sets_hazard = str(opts.get("sets_hazard", ""))
	mv.clears_hazards = bool(opts.get("clears_hazards", false))
	mv.clears_own_hazards = bool(opts.get("clears_own_hazards", false))
	mv.clears_all_hazards = bool(opts.get("clears_all_hazards", false))
	mv.clears_screens = bool(opts.get("clears_screens", false))
	mv.sets_screen = str(opts.get("sets_screen", ""))
	mv.screen_duration = float(opts.get("screen_duration", 18.0))
	mv.toggles_trick_room = bool(opts.get("toggles_trick_room", false))
	mv.trick_room_duration = float(opts.get("trick_room_duration", 14.0))

	mv.triggers_baton_pass = bool(opts.get("triggers_baton_pass", false))
	mv.triggers_pivot_switch = bool(opts.get("triggers_pivot_switch", false))
	mv.traps_target = bool(opts.get("traps_target", false))
	mv.applies_perish_song = bool(opts.get("applies_perish_song", false))
	mv.grants_protect = bool(opts.get("grants_protect", false))
	mv.protect_duration = float(opts.get("protect_duration", 1.6))
	mv.bypasses_protect = bool(opts.get("bypasses_protect", false))
	mv.creates_substitute = bool(opts.get("creates_substitute", false))
	mv.bypasses_substitute = bool(opts.get("bypasses_substitute", false))
	mv.is_sound_based = bool(opts.get("is_sound_based", false))
	if SOUND_MOVE_IDS.has(mv.move_id):
		mv.is_sound_based = true
		mv.bypasses_substitute = true

	mv.applies_taunt = bool(opts.get("applies_taunt", false))
	mv.taunt_duration = float(opts.get("taunt_duration", 12.0))
	mv.resets_all_stat_stages = bool(opts.get("resets_all_stat_stages", false))
	mv.min_hits = int(opts.get("min_hits", 1))
	mv.max_hits = int(opts.get("max_hits", mv.hit_count if mv.is_multi_hit else 1))
	mv.multi_hit_interval = float(opts.get("multi_hit_interval", 0.14))
	mv.removes_held_item = bool(opts.get("removes_held_item", false))
	mv.heal_percent = float(opts.get("heal_percent", 0.0))
	mv.drain_percent = float(opts.get("drain_percent", 0.0))
	mv.recoil_percent = float(opts.get("recoil_percent", 0.0))
	mv.wish_delay = float(opts.get("wish_delay", 0.0))
	mv.cures_party_status = bool(opts.get("cures_party_status", false))
	mv.dash_telegraph_sec = float(opts.get("dash_telegraph_sec", 0.12 if mv.priority > 0 and cat != MoveVFXData.Category.STATUS else 0.0))
	mv.requires_fresh_switch_in_sec = float(opts.get("requires_fresh_switch_in_sec", 0.0))
	mv.flinch_duration = float(opts.get("flinch_duration", 0.0))
	mv.requires_target_winding_up = bool(opts.get("requires_target_winding_up", false))
	mv.untargetable_duration = float(opts.get("untargetable_duration", 0.0))
	mv.applies_encore_duration = float(opts.get("applies_encore_duration", 0.0))
	mv.destiny_bond_duration = float(opts.get("destiny_bond_duration", 0.0))
	mv.forces_target_switch = bool(opts.get("forces_target_switch", false))

	var fallback_col: Color = TYPE_COLORS.get(elem, Color.WHITE) as Color
	mv.vfx_color = opts.get("vfx_color", fallback_col) as Color
	var default_style: String = "aura" if cat == MoveVFXData.Category.STATUS else ("slash" if mv.is_contact else "projectile")
	mv.vfx_style = str(opts.get("vfx_style", default_style))

	_cache[id] = mv


static func _register_elemental_attacks() -> void:
	const P := MoveVFXData.Category.PHYSICAL
	const S := MoveVFXData.Category.SPECIAL
	const BRN := ArenaBattler.StatusCondition.BURN
	const PSN := ArenaBattler.StatusCondition.POISON
	const PAR := ArenaBattler.StatusCondition.PARALYSIS
	const FRZ := ArenaBattler.StatusCondition.FREEZE

	# --- NORMAL (9) ---
	_reg("struggle", "Struggle", "Normal", P, 50, 0.0, 1.8, { "is_contact": true, "range_px": 95.0, "recoil_percent": 0.25, "vfx_style": "burst" })
	_reg("tackle", "Tackle", "Normal", P, 40, 1.0, 1.4, { "is_contact": true, "range_px": 90.0, "vfx_style": "burst" })
	_reg("quick_attack", "Quick Attack", "Normal", P, 40, 1.0, 1.2, { "is_contact": true, "priority": 1, "dash_telegraph_sec": 0.12, "range_px": 115.0, "vfx_style": "slash" })
	_reg("extreme_speed", "Extreme Speed", "Normal", P, 80, 1.0, 2.2, { "is_contact": true, "priority": 2, "dash_telegraph_sec": 0.12, "range_px": 135.0, "vfx_style": "slash" })
	_reg("fake_out", "Fake Out", "Normal", P, 40, 1.0, 2.0, { "is_contact": true, "priority": 3, "dash_telegraph_sec": 0.12, "requires_fresh_switch_in_sec": 3.0, "flinch_duration": 1.2, "range_px": 110.0, "vfx_style": "burst" })
	_reg("body_slam", "Body Slam", "Normal", P, 85, 1.0, 2.4, { "is_contact": true, "range_px": 100.0, "inflicts_status": PAR, "status_chance": 0.30, "vfx_style": "burst" })
	_reg("slash", "Slash", "Normal", P, 70, 1.0, 1.8, { "is_contact": true, "range_px": 105.0, "crit_stage_bonus": 1, "vfx_style": "slash" })
	_reg("hyper_voice", "Hyper Voice", "Normal", S, 90, 1.0, 2.6, { "range_px": 185.0, "bypasses_substitute": true, "vfx_style": "burst" })
	_reg("double_edge", "Double-Edge", "Normal", P, 120, 1.0, 3.2, { "is_contact": true, "range_px": 110.0, "recoil_percent": 0.25, "vfx_style": "burst" })

	# --- FIRE (5) ---
	_reg("ember", "Ember", "Fire", S, 40, 1.0, 1.4, { "range_px": 175.0, "inflicts_status": BRN, "status_chance": 0.10, "vfx_style": "projectile" })
	_reg("flame_charge", "Flame Charge", "Fire", P, 50, 1.0, 1.8, { "is_contact": true, "range_px": 110.0, "self_stat_changes": { "spd": 1 }, "vfx_style": "burst" })
	_reg("flamethrower", "Flamethrower", "Fire", S, 90, 1.0, 2.5, { "range_px": 205.0, "inflicts_status": BRN, "status_chance": 0.10, "vfx_style": "beam" })
	_reg("fire_blast", "Fire Blast", "Fire", S, 110, 0.85, 3.2, { "range_px": 215.0, "inflicts_status": BRN, "status_chance": 0.10, "vfx_style": "burst" })
	_reg("heat_wave", "Heat Wave", "Fire", S, 95, 0.90, 2.7, { "range_px": 195.0, "inflicts_status": BRN, "status_chance": 0.10, "vfx_style": "burst" })
	_reg("flare_blitz", "Flare Blitz", "Fire", P, 120, 1.0, 3.4, { "is_contact": true, "range_px": 120.0, "recoil_percent": 0.25, "inflicts_status": BRN, "status_chance": 0.10, "vfx_style": "burst" })

	# --- WATER (8) ---
	_reg("water_gun", "Water Gun", "Water", S, 40, 1.0, 1.4, { "range_px": 175.0, "vfx_style": "projectile" })
	_reg("aqua_jet", "Aqua Jet", "Water", P, 40, 1.0, 1.2, { "is_contact": true, "priority": 1, "dash_telegraph_sec": 0.12, "range_px": 120.0, "vfx_style": "slash" })
	_reg("scald", "Scald", "Water", S, 80, 1.0, 2.3, { "range_px": 195.0, "inflicts_status": BRN, "status_chance": 0.30, "vfx_style": "beam" })
	_reg("surf", "Surf", "Water", S, 90, 1.0, 2.5, { "range_px": 200.0, "vfx_style": "burst" })
	_reg("waterfall", "Waterfall", "Water", P, 80, 1.0, 2.2, { "is_contact": true, "range_px": 110.0, "vfx_style": "burst" })
	_reg("liquidation", "Liquidation", "Water", P, 85, 1.0, 2.3, { "is_contact": true, "range_px": 110.0, "target_stat_changes": { "def": -1 }, "stat_change_chance": 0.20, "vfx_style": "slash" })
	_reg("dive", "Dive", "Water", P, 80, 1.0, 3.0, { "is_contact": true, "range_px": 135.0, "untargetable_duration": 1.1, "vfx_style": "burst" })
	_reg("hydro_pump", "Hydro Pump", "Water", S, 110, 0.80, 3.2, { "range_px": 220.0, "vfx_style": "beam" })

	# --- GRASS (6) ---
	_reg("vine_whip", "Vine Whip", "Grass", P, 45, 1.0, 1.4, { "is_contact": true, "range_px": 120.0, "vfx_style": "slash" })
	_reg("leaf_blade", "Leaf Blade", "Grass", P, 90, 1.0, 2.3, { "is_contact": true, "range_px": 105.0, "crit_stage_bonus": 1, "vfx_style": "slash" })
	_reg("giga_drain", "Giga Drain", "Grass", S, 75, 1.0, 2.4, { "range_px": 190.0, "drain_percent": 0.50, "vfx_style": "beam" })
	_reg("energy_ball", "Energy Ball", "Grass", S, 90, 1.0, 2.5, { "range_px": 205.0, "target_stat_changes": { "sp_def": -1 }, "stat_change_chance": 0.10, "vfx_style": "projectile" })
	_reg("solar_beam", "Solar Beam", "Grass", S, 120, 1.0, 3.6, { "range_px": 230.0, "vfx_style": "beam" })
	_reg("wood_hammer", "Wood Hammer", "Grass", P, 120, 1.0, 3.3, { "is_contact": true, "range_px": 105.0, "recoil_percent": 0.33, "vfx_style": "burst" })

	# --- ELECTRIC (5) ---
	_reg("thunder_shock", "Thunder Shock", "Electric", S, 40, 1.0, 1.4, { "range_px": 180.0, "inflicts_status": PAR, "status_chance": 0.10, "vfx_style": "projectile" })
	_reg("thunderbolt", "Thunderbolt", "Electric", S, 90, 1.0, 2.5, { "range_px": 205.0, "inflicts_status": PAR, "status_chance": 0.10, "vfx_style": "beam" })
	_reg("discharge", "Discharge", "Electric", S, 80, 1.0, 2.4, { "range_px": 190.0, "inflicts_status": PAR, "status_chance": 0.30, "vfx_style": "burst" })
	_reg("thunder", "Thunder", "Electric", S, 110, 0.70, 3.2, { "range_px": 215.0, "inflicts_status": PAR, "status_chance": 0.30, "vfx_style": "beam" })
	_reg("wild_charge", "Wild Charge", "Electric", P, 90, 1.0, 2.4, { "is_contact": true, "range_px": 115.0, "recoil_percent": 0.25, "vfx_style": "burst" })
	_reg("volt_switch", "Volt Switch", "Electric", S, 70, 1.0, 2.4, { "range_px": 200.0, "triggers_pivot_switch": true, "vfx_style": "beam" })

	# --- ICE (5) ---
	_reg("ice_shard", "Ice Shard", "Ice", P, 40, 1.0, 1.2, { "priority": 1, "range_px": 165.0, "vfx_style": "projectile" })
	_reg("ice_beam", "Ice Beam", "Ice", S, 90, 1.0, 2.5, { "range_px": 205.0, "inflicts_status": FRZ, "status_chance": 0.10, "vfx_style": "beam" })
	_reg("blizzard", "Blizzard", "Ice", S, 110, 0.70, 3.3, { "range_px": 215.0, "inflicts_status": FRZ, "status_chance": 0.10, "vfx_style": "burst" })
	_reg("icicle_crash", "Icicle Crash", "Ice", P, 85, 0.90, 2.4, { "range_px": 155.0, "vfx_style": "projectile" })
	_reg("frost_breath", "Frost Breath", "Ice", S, 60, 0.90, 2.2, { "range_px": 190.0, "crit_stage_bonus": 3, "vfx_style": "beam" })

	# --- FIGHTING (5) ---
	_reg("mach_punch", "Mach Punch", "Fighting", P, 40, 1.0, 1.2, { "is_contact": true, "priority": 1, "range_px": 95.0, "vfx_style": "burst" })
	_reg("drain_punch", "Drain Punch", "Fighting", P, 75, 1.0, 2.3, { "is_contact": true, "range_px": 95.0, "drain_percent": 0.50, "vfx_style": "burst" })
	_reg("aura_sphere", "Aura Sphere", "Fighting", S, 80, 0.0, 2.3, { "range_px": 210.0, "vfx_style": "projectile" })
	_reg("close_combat", "Close Combat", "Fighting", P, 120, 1.0, 3.2, { "is_contact": true, "range_px": 100.0, "self_stat_changes": { "def": -1, "sp_def": -1 }, "vfx_style": "burst" })
	_reg("storm_throw", "Storm Throw", "Fighting", P, 60, 1.0, 2.2, { "is_contact": true, "range_px": 95.0, "crit_stage_bonus": 3, "vfx_style": "burst" })

	# --- POISON (4) ---
	_reg("poison_jab", "Poison Jab", "Poison", P, 80, 1.0, 2.1, { "is_contact": true, "range_px": 100.0, "inflicts_status": PSN, "status_chance": 0.30, "vfx_style": "slash" })
	_reg("sludge_bomb", "Sludge Bomb", "Poison", S, 90, 1.0, 2.5, { "range_px": 195.0, "inflicts_status": PSN, "status_chance": 0.30, "vfx_style": "projectile" })
	_reg("venoshock", "Venoshock", "Poison", S, 65, 1.0, 2.0, { "range_px": 195.0, "vfx_style": "projectile" })
	_reg("gunk_shot", "Gunk Shot", "Poison", P, 120, 0.80, 3.2, { "range_px": 180.0, "inflicts_status": PSN, "status_chance": 0.30, "vfx_style": "projectile" })

	# --- GROUND (5) ---
	_reg("mud_shot", "Mud Shot", "Ground", S, 55, 0.95, 1.8, { "range_px": 175.0, "target_stat_changes": { "spd": -1 }, "stat_change_chance": 1.0, "vfx_style": "projectile" })
	_reg("dig", "Dig", "Ground", P, 80, 1.0, 3.0, { "is_contact": true, "range_px": 135.0, "untargetable_duration": 1.1, "vfx_style": "burst" })
	_reg("earth_power", "Earth Power", "Ground", S, 90, 1.0, 2.5, { "range_px": 195.0, "target_stat_changes": { "sp_def": -1 }, "stat_change_chance": 0.10, "vfx_style": "burst" })
	_reg("earthquake", "Earthquake", "Ground", P, 100, 1.0, 2.8, { "range_px": 185.0, "vfx_style": "burst" })
	_reg("precipice_blades", "Precipice Blades", "Ground", P, 120, 0.85, 3.4, { "range_px": 195.0, "vfx_style": "burst" })

	# --- FLYING (5) ---
	_reg("aerial_ace", "Aerial Ace", "Flying", P, 60, 0.0, 1.7, { "is_contact": true, "range_px": 120.0, "vfx_style": "slash" })
	_reg("air_slash", "Air Slash", "Flying", S, 75, 0.95, 2.1, { "range_px": 195.0, "vfx_style": "slash" })
	_reg("fly", "Fly", "Flying", P, 90, 0.95, 3.1, { "is_contact": true, "range_px": 140.0, "untargetable_duration": 1.1, "vfx_style": "slash" })
	_reg("hurricane", "Hurricane", "Flying", S, 110, 0.70, 3.2, { "range_px": 215.0, "vfx_style": "burst" })
	_reg("brave_bird", "Brave Bird", "Flying", P, 120, 1.0, 3.3, { "is_contact": true, "range_px": 125.0, "recoil_percent": 0.25, "vfx_style": "slash" })

	# --- PSYCHIC (5) ---
	_reg("psybeam", "Psybeam", "Psychic", S, 65, 1.0, 1.9, { "range_px": 195.0, "vfx_style": "beam" })
	_reg("psychic", "Psychic", "Psychic", S, 90, 1.0, 2.5, { "range_px": 205.0, "target_stat_changes": { "sp_def": -1 }, "stat_change_chance": 0.10, "vfx_style": "beam" })
	_reg("psyshock", "Psyshock", "Psychic", S, 80, 1.0, 2.3, { "range_px": 195.0, "vfx_style": "burst" })
	_reg("zen_headbutt", "Zen Headbutt", "Psychic", P, 80, 0.90, 2.2, { "is_contact": true, "range_px": 105.0, "vfx_style": "burst" })
	_reg("psycho_cut", "Psycho Cut", "Psychic", P, 70, 1.0, 1.9, { "range_px": 160.0, "crit_stage_bonus": 1, "vfx_style": "slash" })

	# --- BUG (4) ---
	_reg("x_scissor", "X-Scissor", "Bug", P, 80, 1.0, 2.1, { "is_contact": true, "range_px": 100.0, "vfx_style": "slash" })
	_reg("bug_buzz", "Bug Buzz", "Bug", S, 90, 1.0, 2.5, { "range_px": 190.0, "target_stat_changes": { "sp_def": -1 }, "stat_change_chance": 0.10, "bypasses_substitute": true, "vfx_style": "burst" })
	_reg("leech_life", "Leech Life", "Bug", P, 80, 1.0, 2.4, { "is_contact": true, "range_px": 100.0, "drain_percent": 0.50, "vfx_style": "burst" })
	_reg("u_turn", "U-turn", "Bug", P, 70, 1.0, 2.4, { "is_contact": true, "range_px": 115.0, "triggers_pivot_switch": true, "vfx_style": "slash" })

	# --- ROCK (4) ---
	_reg("rock_throw", "Rock Throw", "Rock", P, 50, 0.90, 1.6, { "range_px": 170.0, "vfx_style": "projectile" })
	_reg("rock_slide", "Rock Slide", "Rock", P, 75, 0.90, 2.2, { "range_px": 180.0, "vfx_style": "burst" })
	_reg("power_gem", "Power Gem", "Rock", S, 80, 1.0, 2.2, { "range_px": 195.0, "vfx_style": "beam" })
	_reg("stone_edge", "Stone Edge", "Rock", P, 100, 0.80, 2.9, { "range_px": 165.0, "crit_stage_bonus": 1, "vfx_style": "slash" })

	# --- GHOST (4) ---
	_reg("shadow_sneak", "Shadow Sneak", "Ghost", P, 40, 1.0, 1.2, { "is_contact": true, "priority": 1, "range_px": 120.0, "vfx_style": "slash" })
	_reg("shadow_ball", "Shadow Ball", "Ghost", S, 80, 1.0, 2.3, { "range_px": 200.0, "target_stat_changes": { "sp_def": -1 }, "stat_change_chance": 0.20, "vfx_style": "projectile" })
	_reg("shadow_claw", "Shadow Claw", "Ghost", P, 70, 1.0, 1.9, { "is_contact": true, "range_px": 105.0, "crit_stage_bonus": 1, "vfx_style": "slash" })
	_reg("poltergeist", "Poltergeist", "Ghost", P, 110, 0.90, 3.0, { "range_px": 175.0, "vfx_style": "burst" })

	# --- DRAGON (4) ---
	_reg("dragon_claw", "Dragon Claw", "Dragon", P, 80, 1.0, 2.1, { "is_contact": true, "range_px": 105.0, "vfx_style": "slash" })
	_reg("dragon_pulse", "Dragon Pulse", "Dragon", S, 85, 1.0, 2.4, { "range_px": 200.0, "vfx_style": "beam" })
	_reg("outrage", "Outrage", "Dragon", P, 120, 1.0, 3.3, { "is_contact": true, "range_px": 110.0, "vfx_style": "burst" })
	_reg("draco_meteor", "Draco Meteor", "Dragon", S, 130, 0.90, 3.5, { "range_px": 215.0, "self_stat_changes": { "sp_atk": -2 }, "vfx_style": "burst" })

	# --- DARK (5) ---
	_reg("bite", "Bite", "Dark", P, 60, 1.0, 1.7, { "is_contact": true, "range_px": 95.0, "vfx_style": "burst" })
	_reg("sucker_punch", "Sucker Punch", "Dark", P, 70, 1.0, 1.8, { "is_contact": true, "priority": 1, "dash_telegraph_sec": 0.12, "requires_target_winding_up": true, "range_px": 115.0, "vfx_style": "slash" })
	_reg("crunch", "Crunch", "Dark", P, 80, 1.0, 2.2, { "is_contact": true, "range_px": 95.0, "target_stat_changes": { "def": -1 }, "stat_change_chance": 0.20, "vfx_style": "burst" })
	_reg("dark_pulse", "Dark Pulse", "Dark", S, 80, 1.0, 2.3, { "range_px": 195.0, "vfx_style": "burst" })
	_reg("knock_off", "Knock Off", "Dark", P, 65, 1.0, 2.2, { "is_contact": true, "range_px": 105.0, "removes_held_item": true, "vfx_style": "slash" })

	# --- STEEL (4) ---
	_reg("bullet_punch", "Bullet Punch", "Steel", P, 40, 1.0, 1.2, { "is_contact": true, "priority": 1, "range_px": 105.0, "vfx_style": "burst" })
	_reg("iron_head", "Iron Head", "Steel", P, 80, 1.0, 2.2, { "is_contact": true, "range_px": 100.0, "vfx_style": "burst" })
	_reg("flash_cannon", "Flash Cannon", "Steel", S, 80, 1.0, 2.3, { "range_px": 205.0, "target_stat_changes": { "sp_def": -1 }, "stat_change_chance": 0.10, "vfx_style": "beam" })
	_reg("meteor_mash", "Meteor Mash", "Steel", P, 90, 0.90, 2.6, { "is_contact": true, "range_px": 105.0, "self_stat_changes": { "atk": 1 }, "stat_change_chance": 0.20, "vfx_style": "burst" })

	# --- FAIRY (4) ---
	_reg("disarming_voice", "Disarming Voice", "Fairy", S, 40, 0.0, 1.5, { "range_px": 185.0, "bypasses_substitute": true, "vfx_style": "burst" })
	_reg("dazzling_gleam", "Dazzling Gleam", "Fairy", S, 80, 1.0, 2.3, { "range_px": 195.0, "vfx_style": "burst" })
	_reg("moonblast", "Moonblast", "Fairy", S, 95, 1.0, 2.6, { "range_px": 210.0, "target_stat_changes": { "sp_atk": -1 }, "stat_change_chance": 0.30, "vfx_style": "projectile" })
	_reg("play_rough", "Play Rough", "Fairy", P, 90, 0.90, 2.5, { "is_contact": true, "range_px": 105.0, "target_stat_changes": { "atk": -1 }, "stat_change_chance": 0.10, "vfx_style": "burst" })


static func _register_status_setup_recovery_debuff() -> void:
	const ST := MoveVFXData.Category.STATUS
	const BRN := ArenaBattler.StatusCondition.BURN
	const TOX := ArenaBattler.StatusCondition.BADLY_POISONED
	const PAR := ArenaBattler.StatusCondition.PARALYSIS
	const SLP := ArenaBattler.StatusCondition.SLEEP

	# --- SETUP (9) ---
	_reg("swords_dance", "Swords Dance", "Normal", ST, 0, 0.0, 2.4, { "range_px": 0.0, "self_stat_changes": { "atk": 2 }, "vfx_style": "aura" })
	_reg("nasty_plot", "Nasty Plot", "Dark", ST, 0, 0.0, 2.4, { "range_px": 0.0, "self_stat_changes": { "sp_atk": 2 }, "vfx_style": "aura" })
	_reg("dragon_dance", "Dragon Dance", "Dragon", ST, 0, 0.0, 2.6, { "range_px": 0.0, "self_stat_changes": { "atk": 1, "spd": 1 }, "vfx_style": "aura" })
	_reg("calm_mind", "Calm Mind", "Psychic", ST, 0, 0.0, 2.4, { "range_px": 0.0, "self_stat_changes": { "sp_atk": 1, "sp_def": 1 }, "vfx_style": "aura" })
	_reg("bulk_up", "Bulk Up", "Fighting", ST, 0, 0.0, 2.4, { "range_px": 0.0, "self_stat_changes": { "atk": 1, "def": 1 }, "vfx_style": "aura" })
	_reg("iron_defense", "Iron Defense", "Steel", ST, 0, 0.0, 2.2, { "range_px": 0.0, "self_stat_changes": { "def": 2 }, "vfx_style": "aura" })
	_reg("agility", "Agility", "Psychic", ST, 0, 0.0, 2.0, { "range_px": 0.0, "self_stat_changes": { "spd": 2 }, "vfx_style": "aura" })
	_reg("shell_smash", "Shell Smash", "Normal", ST, 0, 0.0, 3.2, {
		"range_px": 0.0,
		"self_stat_changes": { "atk": 2, "sp_atk": 2, "spd": 2, "def": -1, "sp_def": -1 },
		"vfx_style": "aura",
	})
	_reg("focus_energy", "Focus Energy", "Normal", ST, 0, 0.0, 2.2, { "range_px": 0.0, "grants_focus_energy": true, "vfx_style": "aura" })

	# --- DEBUFF (5) ---
	_reg("growl", "Growl", "Normal", ST, 0, 1.0, 1.6, { "range_px": 180.0, "target_stat_changes": { "atk": -1 }, "bypasses_substitute": true, "vfx_style": "aura" })
	_reg("leer", "Leer", "Normal", ST, 0, 1.0, 1.6, { "range_px": 180.0, "target_stat_changes": { "def": -1 }, "vfx_style": "aura" })
	_reg("screech", "Screech", "Normal", ST, 0, 0.85, 2.0, { "range_px": 185.0, "target_stat_changes": { "def": -2 }, "bypasses_substitute": true, "vfx_style": "burst" })
	_reg("fake_tears", "Fake Tears", "Dark", ST, 0, 1.0, 2.0, { "range_px": 185.0, "target_stat_changes": { "sp_def": -2 }, "vfx_style": "aura" })
	_reg("parting_shot", "Parting Shot", "Dark", ST, 0, 1.0, 2.5, {
		"range_px": 185.0,
		"target_stat_changes": { "atk": -1, "sp_atk": -1 },
		"triggers_pivot_switch": true,
		"bypasses_substitute": true,
		"vfx_style": "aura",
	})

	# --- STATUS INFLICTION (6) ---
	_reg("will_o_wisp", "Will-O-Wisp", "Fire", ST, 0, 0.85, 2.4, { "range_px": 195.0, "inflicts_status": BRN, "status_chance": 1.0, "vfx_style": "projectile" })
	_reg("thunder_wave", "Thunder Wave", "Electric", ST, 0, 0.90, 2.2, { "range_px": 195.0, "inflicts_status": PAR, "status_chance": 1.0, "vfx_style": "beam" })
	_reg("toxic", "Toxic", "Poison", ST, 0, 0.90, 2.6, { "range_px": 195.0, "inflicts_status": TOX, "status_chance": 1.0, "vfx_style": "projectile" })
	_reg("spore", "Spore", "Grass", ST, 0, 1.0, 3.0, { "range_px": 175.0, "inflicts_status": SLP, "status_chance": 1.0, "vfx_style": "burst" })
	_reg("sleep_powder", "Sleep Powder", "Grass", ST, 0, 0.75, 2.8, { "range_px": 175.0, "inflicts_status": SLP, "status_chance": 1.0, "vfx_style": "burst" })
	_reg("glare", "Glare", "Normal", ST, 0, 1.0, 2.3, { "range_px": 185.0, "inflicts_status": PAR, "status_chance": 1.0, "vfx_style": "aura" })

	# --- RECOVERY & CLERIC (5) ---
	_reg("recover", "Recover", "Normal", ST, 0, 0.0, 10.0, { "range_px": 0.0, "heal_percent": 0.50, "vfx_style": "aura" })
	_reg("roost", "Roost", "Flying", ST, 0, 0.0, 10.0, { "range_px": 0.0, "heal_percent": 0.50, "vfx_style": "aura" })
	_reg("synthesis", "Synthesis", "Grass", ST, 0, 0.0, 10.0, { "range_px": 0.0, "heal_percent": 0.50, "vfx_style": "aura" })
	_reg("wish", "Wish", "Normal", ST, 0, 0.0, 10.0, { "range_px": 0.0, "heal_percent": 0.50, "wish_delay": 3.5, "vfx_style": "aura" })
	_reg("heal_bell", "Heal Bell", "Normal", ST, 0, 0.0, 8.0, { "range_px": 0.0, "cures_party_status": true, "vfx_style": "aura" })
	_reg("double_team", "Double Team", "Normal", ST, 0, 0.0, 5.5, { "range_px": 0.0, "vfx_style": "aura" })


static func _register_field_control_and_switch() -> void:
	const P := MoveVFXData.Category.PHYSICAL
	const ST := MoveVFXData.Category.STATUS

	# --- ENTRY HAZARDS (6) ---
	_reg("stealth_rock", "Stealth Rock", "Rock", ST, 0, 0.0, 2.8, { "range_px": 0.0, "sets_hazard": "stealth_rock", "vfx_style": "burst" })
	_reg("spikes", "Spikes", "Ground", ST, 0, 0.0, 2.6, { "range_px": 0.0, "sets_hazard": "spikes", "vfx_style": "burst" })
	_reg("toxic_spikes", "Toxic Spikes", "Poison", ST, 0, 0.0, 2.6, { "range_px": 0.0, "sets_hazard": "toxic_spikes", "vfx_style": "burst" })
	_reg("sticky_web", "Sticky Web", "Bug", ST, 0, 0.0, 2.8, { "range_px": 0.0, "sets_hazard": "sticky_web", "vfx_style": "burst" })
	_reg("rapid_spin", "Rapid Spin", "Normal", P, 50, 1.0, 2.0, {
		"is_contact": true,
		"range_px": 100.0,
		"clears_hazards": true,
		"clears_own_hazards": true,
		"self_stat_changes": { "spd": 1 },
		"vfx_style": "burst",
	})
	_reg("defog", "Defog", "Flying", ST, 0, 0.0, 2.6, {
		"range_px": 0.0,
		"clears_hazards": true,
		"clears_all_hazards": true,
		"clears_screens": true,
		"vfx_style": "aura",
	})

	# --- WEATHER (4) ---
	_reg("sunny_day", "Sunny Day", "Fire", ST, 0, 0.0, 3.2, { "range_px": 0.0, "sets_weather": GameState.Weather.SUN, "weather_duration": 18.0, "vfx_style": "aura" })
	_reg("rain_dance", "Rain Dance", "Water", ST, 0, 0.0, 3.2, { "range_px": 0.0, "sets_weather": GameState.Weather.RAIN, "weather_duration": 18.0, "vfx_style": "aura" })
	_reg("sandstorm", "Sandstorm", "Rock", ST, 0, 0.0, 3.2, { "range_px": 0.0, "sets_weather": GameState.Weather.SANDSTORM, "weather_duration": 18.0, "vfx_style": "aura" })
	_reg("snowscape", "Snowscape", "Ice", ST, 0, 0.0, 3.2, { "range_px": 0.0, "sets_weather": GameState.Weather.SNOW, "weather_duration": 18.0, "vfx_style": "aura" })

	# --- TERRAIN (4) ---
	_reg("electric_terrain", "Electric Terrain", "Electric", ST, 0, 0.0, 3.2, { "range_px": 0.0, "sets_terrain": GameState.Terrain.ELECTRIC, "terrain_duration": 16.0, "vfx_style": "aura" })
	_reg("grassy_terrain", "Grassy Terrain", "Grass", ST, 0, 0.0, 3.2, { "range_px": 0.0, "sets_terrain": GameState.Terrain.GRASSY, "terrain_duration": 16.0, "vfx_style": "aura" })
	_reg("psychic_terrain", "Psychic Terrain", "Psychic", ST, 0, 0.0, 3.2, { "range_px": 0.0, "sets_terrain": GameState.Terrain.PSYCHIC, "terrain_duration": 16.0, "vfx_style": "aura" })
	_reg("misty_terrain", "Misty Terrain", "Fairy", ST, 0, 0.0, 3.2, { "range_px": 0.0, "sets_terrain": GameState.Terrain.MISTY, "terrain_duration": 16.0, "vfx_style": "aura" })

	# --- SCREENS & FIELD CONTROL (5) ---
	_reg("reflect", "Reflect", "Psychic", ST, 0, 0.0, 4.0, { "range_px": 0.0, "sets_screen": "reflect", "screen_duration": 18.0, "vfx_style": "aura" })
	_reg("light_screen", "Light Screen", "Psychic", ST, 0, 0.0, 4.0, { "range_px": 0.0, "sets_screen": "light_screen", "screen_duration": 18.0, "vfx_style": "aura" })
	_reg("aurora_veil", "Aurora Veil", "Ice", ST, 0, 0.0, 4.5, { "range_px": 0.0, "sets_screen": "aurora_veil", "screen_duration": 18.0, "vfx_style": "aura" })
	_reg("brick_break", "Brick Break", "Fighting", P, 75, 1.0, 2.2, { "range_px": 88.0, "is_contact": true, "clears_screens": true, "vfx_style": "slash" })
	_reg("tailwind", "Tailwind", "Flying", ST, 0, 0.0, 5.0, { "range_px": 0.0, "sets_screen": "tailwind", "screen_duration": 12.0, "vfx_style": "aura" })
	_reg("trick_room", "Trick Room", "Psychic", ST, 0, 0.0, 5.5, { "range_px": 0.0, "priority": -6, "toggles_trick_room": true, "trick_room_duration": 14.0, "vfx_style": "aura" })

	# --- SWITCH, TRAPPING, PERISH & PROTECTION ---
	_reg("baton_pass", "Baton Pass", "Normal", ST, 0, 0.0, 2.8, { "range_px": 0.0, "triggers_baton_pass": true, "vfx_style": "aura" })
	_reg("mean_look", "Mean Look", "Normal", ST, 0, 0.0, 2.6, { "range_px": 195.0, "traps_target": true, "vfx_style": "aura" })
	_reg("block", "Block", "Normal", ST, 0, 0.0, 2.6, { "range_px": 150.0, "traps_target": true, "vfx_style": "burst" })
	_reg("spider_web", "Spider Web", "Bug", ST, 0, 0.0, 2.6, { "range_px": 185.0, "traps_target": true, "vfx_style": "projectile" })
	_reg("perish_song", "Perish Song", "Normal", ST, 0, 0.0, 3.6, { "range_px": 0.0, "applies_perish_song": true, "bypasses_substitute": true, "vfx_style": "aura" })
	_reg("protect", "Protect", "Normal", ST, 0, 0.0, 2.2, { "range_px": 0.0, "priority": 4, "grants_protect": true, "protect_duration": 1.6, "vfx_style": "aura" })
	_reg("detect", "Detect", "Fighting", ST, 0, 0.0, 2.2, { "range_px": 0.0, "priority": 4, "grants_protect": true, "protect_duration": 1.6, "vfx_style": "aura" })
	_reg("feint", "Feint", "Normal", P, 30, 1.0, 1.4, { "range_px": 120.0, "priority": 2, "dash_telegraph_sec": 0.12, "bypasses_protect": true, "vfx_style": "slash" })
	_reg("phantom_force", "Phantom Force", "Ghost", P, 90, 1.0, 3.0, { "is_contact": true, "range_px": 135.0, "untargetable_duration": 1.1, "bypasses_protect": true, "vfx_style": "slash" })
	_reg("substitute", "Substitute", "Normal", ST, 0, 0.0, 3.0, { "range_px": 0.0, "creates_substitute": true, "vfx_style": "aura" })

	# --- DISRUPTION & MULTI-HIT ---
	_reg("taunt", "Taunt", "Dark", ST, 0, 1.0, 2.6, { "range_px": 190.0, "applies_taunt": true, "taunt_duration": 12.0, "bypasses_substitute": true, "vfx_style": "aura" })
	_reg("encore", "Encore", "Normal", ST, 0, 1.0, 3.6, { "range_px": 190.0, "applies_encore_duration": 6.0, "bypasses_substitute": true, "vfx_style": "aura" })
	_reg("destiny_bond", "Destiny Bond", "Ghost", ST, 0, 0.0, 4.5, { "range_px": 0.0, "destiny_bond_duration": 3.0, "vfx_style": "aura" })
	_reg("roar", "Roar", "Normal", ST, 0, 0.0, 3.5, { "range_px": 210.0, "priority": -6, "forces_target_switch": true, "bypasses_substitute": true, "vfx_style": "burst" })
	_reg("whirlwind", "Whirlwind", "Normal", ST, 0, 0.0, 3.5, { "range_px": 210.0, "priority": -6, "forces_target_switch": true, "bypasses_substitute": true, "vfx_style": "burst" })
	_reg("dragon_tail", "Dragon Tail", "Dragon", P, 60, 0.90, 3.2, { "range_px": 92.0, "priority": -6, "is_contact": true, "forces_target_switch": true, "vfx_style": "slash" })
	_reg("haze", "Haze", "Ice", ST, 0, 0.0, 2.8, { "range_px": 0.0, "resets_all_stat_stages": true, "vfx_style": "aura" })
	_reg("bullet_seed", "Bullet Seed", "Grass", P, 25, 1.0, 2.2, { "range_px": 195.0, "is_multi_hit": true, "min_hits": 2, "max_hits": 5, "multi_hit_interval": 0.14, "vfx_style": "projectile" })
	_reg("icicle_spear", "Icicle Spear", "Ice", P, 25, 1.0, 2.2, { "range_px": 195.0, "is_multi_hit": true, "min_hits": 2, "max_hits": 5, "multi_hit_interval": 0.14, "vfx_style": "projectile" })
	_reg("rock_blast", "Rock Blast", "Rock", P, 25, 0.90, 2.2, { "range_px": 190.0, "is_multi_hit": true, "min_hits": 2, "max_hits": 5, "multi_hit_interval": 0.14, "vfx_style": "projectile" })

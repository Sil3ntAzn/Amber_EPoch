class_name MoveDatabase
extends RefCounted

## Complete data-driven registry and cache of 119 competitive MoveVFXData entries
## spanning all 18 elemental types, setup/debuff/status/recovery moves, hazards,
## weather, terrain, critical hits, recoil/drain, Knock Off, pivot switches, and Baton Pass.

const TYPE_COLORS: Dictionary = {
	"Normal":   Color(0.84, 0.84, 0.78),
	"Amber":    Color(0.96, 0.64, 0.21),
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
	"bio_plasma_scream",
	"relic_song",
	"harmonic_gale",
	"clanging_scales",
	"sparkling_aria",
	"boomburst",
	"snarl",
	"torch_song",
	"overdrive",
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
	_register_anomaly_signature_moves()
	for kit in preload("res://systems/trio_skills.gd").KITS.values():
		var category := MoveVFXData.Category.PHYSICAL if kit.physical else MoveVFXData.Category.SPECIAL
		_reg(kit.move, kit.title, kit.type, category, kit.power, 1.0, 2.6 + kit.power * 0.02, kit.opts)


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
	mv.cant_be_dodged = bool(opts.get("cant_be_dodged", false))
	mv.ignores_evasion = bool(opts.get("ignores_evasion", false))
	mv.description = str(opts.get("description", ""))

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
	var timed_db: Variant = opts.get("timed_target_debuff", {})
	if timed_db is Dictionary:
		mv.timed_target_debuff = (timed_db as Dictionary).duplicate(true)
	mv.stat_change_chance = float(opts.get("stat_change_chance", 1.0))
	mv.pb_cooldown_override = float(opts.get("pb_cooldown_override", 0.0))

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
	mv.is_slicing = bool(opts.get("is_slicing", false))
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
	mv.flinch_chance = float(opts.get("flinch_chance", 1.0))
	mv.requires_target_winding_up = bool(opts.get("requires_target_winding_up", false))
	mv.untargetable_duration = float(opts.get("untargetable_duration", 0.0))
	mv.applies_encore_duration = float(opts.get("applies_encore_duration", 0.0))
	mv.destiny_bond_duration = float(opts.get("destiny_bond_duration", 0.0))
	mv.forces_target_switch = bool(opts.get("forces_target_switch", false))

	var fallback_col: Color = TYPE_COLORS.get(elem, Color.WHITE) as Color
	mv.vfx_color = opts.get("vfx_color", opts.get("accent_color", fallback_col)) as Color
	var default_style: String = "aura" if cat == MoveVFXData.Category.STATUS else ("slash" if mv.is_contact else "projectile")
	mv.vfx_style = str(opts.get("vfx_style", default_style))
	mv.vfx_id = str(opts.get("vfx_id", MesozoicVFXManager.resolve_vfx_id_for_move(mv)))
	mv.signature_vfx_id = str(opts.get("signature_vfx_id", ""))
	mv.sfx_id = str(opts.get("sfx_id", MesozoicVFXManager.resolve_sfx_id_for_move(mv)))

	_cache[id] = mv


static func _register_elemental_attacks() -> void:
	const P := MoveVFXData.Category.PHYSICAL
	const S := MoveVFXData.Category.SPECIAL
	const BRN := ArenaBattler.StatusCondition.BURN
	const PSN := ArenaBattler.StatusCondition.POISON
	const PAR := ArenaBattler.StatusCondition.PARALYSIS
	const FRZ := ArenaBattler.StatusCondition.FREEZE

	# --- NORMAL (11) ---
	_reg("struggle", "Struggle", "Normal", P, 50, 0.0, 1.8, { "is_contact": true, "range_px": 95.0, "recoil_percent": 0.25, "vfx_style": "burst" })
	_reg("tackle", "Tackle", "Normal", P, 40, 1.0, 2.3, { "is_contact": true, "range_px": 92.0, "pb_cooldown_override": 2.3, "vfx_style": "burst" })
	_reg("scratch", "Scratch", "Normal", P, 40, 1.0, 2.3, { "is_contact": true, "range_px": 92.0, "pb_cooldown_override": 2.3, "vfx_style": "slash" })
	_reg("pound", "Pound", "Normal", P, 40, 1.0, 2.3, { "is_contact": true, "range_px": 92.0, "pb_cooldown_override": 2.3, "vfx_style": "burst" })
	_reg("quick_attack", "Quick Attack", "Normal", P, 40, 1.0, 2.5, { "is_contact": true, "priority": 1, "dash_telegraph_sec": 0.12, "range_px": 118.0, "pb_cooldown_override": 2.5, "vfx_style": "slash" })
	_reg("extreme_speed", "Extreme Speed", "Normal", P, 80, 1.0, 2.2, { "is_contact": true, "priority": 2, "dash_telegraph_sec": 0.12, "range_px": 135.0, "vfx_style": "slash" })
	_reg("fake_out", "Fake Out", "Normal", P, 40, 1.0, 2.0, { "is_contact": true, "priority": 3, "dash_telegraph_sec": 0.12, "requires_fresh_switch_in_sec": 3.0, "flinch_duration": 1.2, "range_px": 110.0, "vfx_style": "burst" })
	_reg("body_slam", "Body Slam", "Normal", P, 85, 1.0, 2.4, { "is_contact": true, "range_px": 100.0, "inflicts_status": PAR, "status_chance": 0.30, "vfx_style": "burst" })
	_reg("slash", "Slash", "Normal", P, 70, 1.0, 1.8, { "is_contact": true, "range_px": 105.0, "crit_stage_bonus": 1, "vfx_style": "slash" })
	_reg("hyper_voice", "Hyper Voice", "Normal", S, 90, 1.0, 2.6, { "range_px": 185.0, "bypasses_substitute": true, "vfx_style": "burst" })
	_reg("double_edge", "Double-Edge", "Normal", P, 120, 1.0, 3.2, { "is_contact": true, "range_px": 110.0, "recoil_percent": 0.25, "vfx_style": "burst" })

	# --- FIRE (9) ---
	_reg("ember", "Ember", "Fire", S, 40, 1.0, 2.5, { "range_px": 175.0, "inflicts_status": BRN, "status_chance": 0.10, "pb_cooldown_override": 2.5, "vfx_style": "projectile" })
	_reg("flame_charge", "Flame Charge", "Fire", P, 50, 1.0, 3.1, { "is_contact": true, "dash_telegraph_sec": 0.14, "range_px": 120.0, "self_stat_changes": { "spd": 1 }, "pb_cooldown_override": 3.1, "vfx_style": "burst" })
	_reg("fire_fang", "Fire Fang", "Fire", P, 65, 0.95, 3.35, { "is_contact": true, "range_px": 102.0, "inflicts_status": BRN, "status_chance": 0.10, "flinch_duration": 0.70, "flinch_chance": 0.10, "pb_cooldown_override": 3.35, "vfx_style": "burst" })
	_reg("flamethrower", "Flamethrower", "Fire", S, 90, 1.0, 2.5, { "range_px": 205.0, "inflicts_status": BRN, "status_chance": 0.10, "vfx_style": "beam" })
	_reg("fire_blast", "Fire Blast", "Fire", S, 110, 0.85, 3.2, { "range_px": 215.0, "inflicts_status": BRN, "status_chance": 0.10, "vfx_style": "burst" })
	_reg("heat_wave", "Heat Wave", "Fire", S, 95, 0.90, 2.7, { "range_px": 195.0, "inflicts_status": BRN, "status_chance": 0.10, "vfx_style": "burst" })
	_reg("flare_blitz", "Flare Blitz", "Fire", P, 120, 1.0, 3.4, { "is_contact": true, "range_px": 120.0, "recoil_percent": 0.25, "inflicts_status": BRN, "status_chance": 0.10, "vfx_style": "burst" })
	_reg("incinerate", "Incinerate", "Fire", S, 65, 1.0, 5.5, { "range_px": 190.0, "inflicts_status": BRN, "status_chance": 0.15, "vfx_style": "burst", "vfx_color": Color(1.0, 0.48, 0.18) })
	_reg("overheat", "Overheat", "Fire", S, 130, 0.90, 3.6, { "range_px": 215.0, "self_stat_changes": { "sp_atk": -2 }, "vfx_style": "burst", "vfx_color": Color(1.0, 0.34, 0.12) })
	_reg("pyroclastic_drift", "Pyroclastic Drift", "Fire", S, 95, 1.0, 10.0, { "range_px": 165.0, "dash_telegraph_sec": 0.14, "untargetable_duration": 0.45, "inflicts_status": BRN, "status_chance": 0.20, "vfx_style": "slash", "vfx_color": Color(1.0, 0.36, 0.16) })

	# --- WATER (10) ---
	_reg("water_gun", "Water Gun", "Water", S, 40, 1.0, 2.5, { "range_px": 175.0, "pb_cooldown_override": 2.5, "vfx_style": "projectile" })
	_reg("aqua_jet", "Aqua Jet", "Water", P, 40, 1.0, 2.5, { "is_contact": true, "priority": 1, "dash_telegraph_sec": 0.12, "range_px": 122.0, "pb_cooldown_override": 2.5, "vfx_style": "slash" })
	_reg("water_pulse", "Water Pulse", "Water", S, 60, 1.0, 3.2, { "range_px": 190.0, "pb_cooldown_override": 3.2, "vfx_style": "projectile" })
	_reg("scald", "Scald", "Water", S, 80, 1.0, 2.3, { "range_px": 195.0, "inflicts_status": BRN, "status_chance": 0.30, "vfx_style": "beam" })
	_reg("surf", "Surf", "Water", S, 90, 1.0, 2.5, { "range_px": 200.0, "vfx_style": "burst" })
	_reg("waterfall", "Waterfall", "Water", P, 80, 1.0, 2.2, { "is_contact": true, "range_px": 110.0, "vfx_style": "burst" })
	_reg("liquidation", "Liquidation", "Water", P, 85, 1.0, 2.3, { "is_contact": true, "range_px": 110.0, "target_stat_changes": { "def": -1 }, "stat_change_chance": 0.20, "vfx_style": "slash" })
	_reg("dive", "Dive", "Water", P, 80, 1.0, 3.0, { "is_contact": true, "range_px": 135.0, "untargetable_duration": 1.1, "vfx_style": "burst" })
	_reg("hydro_pump", "Hydro Pump", "Water", S, 110, 0.80, 3.2, { "range_px": 220.0, "vfx_style": "beam" })
	_reg("deluge_fang", "Deluge Fang", "Water", P, 95, 0.95, 9.5, { "is_contact": true, "dash_telegraph_sec": 0.14, "range_px": 150.0, "vfx_style": "burst", "vfx_color": Color(0.18, 0.78, 0.96) })

	# --- GRASS (8) ---
	_reg("leafage", "Leafage", "Grass", P, 40, 1.0, 2.5, { "range_px": 175.0, "pb_cooldown_override": 2.5, "vfx_style": "projectile" })
	_reg("vine_whip", "Vine Whip", "Grass", P, 45, 1.0, 2.65, { "is_contact": true, "range_px": 132.0, "pb_cooldown_override": 2.65, "vfx_style": "slash" })
	_reg("razor_leaf", "Razor Leaf", "Grass", P, 55, 0.95, 3.0, { "range_px": 185.0, "crit_stage_bonus": 1, "pb_cooldown_override": 3.0, "vfx_style": "projectile" })
	_reg("leaf_blade", "Leaf Blade", "Grass", P, 90, 1.0, 2.3, { "is_contact": true, "range_px": 105.0, "crit_stage_bonus": 1, "vfx_style": "slash" })
	_reg("giga_drain", "Giga Drain", "Grass", S, 75, 1.0, 2.4, { "range_px": 190.0, "drain_percent": 0.50, "vfx_style": "beam" })
	_reg("energy_ball", "Energy Ball", "Grass", S, 90, 1.0, 2.5, { "range_px": 205.0, "target_stat_changes": { "sp_def": -1 }, "stat_change_chance": 0.10, "vfx_style": "projectile" })
	_reg("solar_beam", "Solar Beam", "Grass", S, 120, 1.0, 3.6, { "range_px": 230.0, "vfx_style": "beam" })
	_reg("leaf_storm", "Leaf Storm", "Grass", S, 130, 0.90, 3.6, { "range_px": 215.0, "self_stat_changes": { "sp_atk": -2 }, "vfx_style": "burst", "vfx_color": Color(0.28, 0.86, 0.36) })
	_reg("wood_hammer", "Wood Hammer", "Grass", P, 120, 1.0, 3.3, { "is_contact": true, "range_px": 105.0, "recoil_percent": 0.33, "vfx_style": "burst" })

	# --- ELECTRIC (7) ---
	_reg("thunder_shock", "Thunder Shock", "Electric", S, 40, 1.0, 1.4, { "range_px": 180.0, "inflicts_status": PAR, "status_chance": 0.10, "vfx_style": "projectile" })
	_reg("spark_dash", "Spark Dash", "Electric", P, 65, 1.0, 3.0, { "is_contact": true, "priority": 1, "dash_telegraph_sec": 0.12, "range_px": 135.0, "inflicts_status": PAR, "status_chance": 0.15, "vfx_style": "slash" })
	_reg("spark_charge", "Spark Charge", "Electric", P, 70, 1.0, 4.0, { "is_contact": true, "priority": 1, "dash_telegraph_sec": 0.14, "range_px": 135.0, "self_stat_changes": { "def": 1 }, "stat_change_chance": 0.30, "vfx_style": "slash", "vfx_color": Color(1.0, 0.86, 0.26) })
	_reg("voltaic_stampede", "Voltaic Stampede", "Electric", P, 105, 0.95, 10.5, { "is_contact": true, "dash_telegraph_sec": 0.16, "range_px": 160.0, "inflicts_status": PAR, "status_chance": 0.25, "vfx_style": "burst", "vfx_color": Color(1.0, 0.72, 0.18) })
	_reg("amber_lantern", "Amber Lantern", "Electric", S, 90, 1.0, 9.0, { "range_px": 195.0, "inflicts_status": PAR, "status_chance": 0.20, "vfx_style": "burst", "vfx_color": Color(1.0, 0.84, 0.24) })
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
	_reg("aura_sphere", "Aura Sphere", "Fighting", S, 80, 0.0, 2.3, { "range_px": 210.0, "cant_be_dodged": true, "vfx_style": "projectile" })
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

	# --- FLYING (6) ---
	_reg("aerial_ace", "Aerial Ace", "Flying", P, 60, 0.0, 1.7, { "is_contact": true, "range_px": 120.0, "cant_be_dodged": true, "vfx_style": "slash" })
	_reg("air_slash", "Air Slash", "Flying", S, 75, 0.95, 2.1, { "range_px": 195.0, "vfx_style": "slash" })
	_reg("canopy_gale", "Canopy Gale", "Flying", S, 85, 1.0, 9.0, { "range_px": 205.0, "self_stat_changes": { "spd": 1 }, "vfx_style": "burst", "vfx_color": Color(0.46, 0.92, 0.44) })
	_reg("fly", "Fly", "Flying", P, 90, 0.95, 3.1, { "is_contact": true, "range_px": 140.0, "untargetable_duration": 1.1, "vfx_style": "slash" })
	_reg("hurricane", "Hurricane", "Flying", S, 110, 0.70, 3.2, { "range_px": 215.0, "vfx_style": "burst" })
	_reg("brave_bird", "Brave Bird", "Flying", P, 120, 1.0, 3.3, { "is_contact": true, "range_px": 125.0, "recoil_percent": 0.25, "vfx_style": "slash" })

	# --- PSYCHIC (5) ---
	_reg("psybeam", "Psybeam", "Psychic", S, 65, 1.0, 1.9, { "range_px": 195.0, "vfx_style": "beam" })
	_reg("psychic", "Psychic", "Psychic", S, 90, 1.0, 2.5, { "range_px": 205.0, "target_stat_changes": { "sp_def": -1 }, "stat_change_chance": 0.10, "vfx_style": "beam" })
	_reg("psyshock", "Psyshock", "Psychic", S, 80, 1.0, 2.3, { "range_px": 195.0, "vfx_style": "burst" })
	_reg("zen_headbutt", "Zen Headbutt", "Psychic", P, 80, 0.90, 2.2, { "is_contact": true, "range_px": 105.0, "vfx_style": "burst" })
	_reg("psycho_cut", "Psycho Cut", "Psychic", P, 70, 1.0, 1.9, { "range_px": 160.0, "crit_stage_bonus": 1, "vfx_style": "slash" })

	# --- BUG (7) ---
	_reg("x_scissor", "X-Scissor", "Bug", P, 80, 1.0, 2.1, { "is_contact": true, "range_px": 100.0, "vfx_style": "slash" })
	_reg("bug_bite", "Bug Bite", "Bug", P, 60, 1.0, 5.0, { "is_contact": true, "range_px": 98.0, "removes_held_item": true, "vfx_style": "burst" })
	_reg("signal_beam", "Signal Beam", "Bug", S, 75, 1.0, 5.0, { "range_px": 205.0, "vfx_style": "beam", "vfx_color": Color(0.56, 0.96, 0.48) })
	_reg("sap_scythe", "Sap-Scythe", "Bug", P, 85, 1.0, 8.0, { "is_contact": true, "range_px": 132.0, "crit_stage_bonus": 1, "vfx_style": "slash", "vfx_color": Color(1.0, 0.68, 0.20) })
	_reg("bug_buzz", "Bug Buzz", "Bug", S, 90, 1.0, 2.5, { "range_px": 190.0, "target_stat_changes": { "sp_def": -1 }, "stat_change_chance": 0.10, "bypasses_substitute": true, "bypasses_protect": true, "vfx_style": "burst" })
	_reg("leech_life", "Leech Life", "Bug", P, 80, 1.0, 2.4, { "is_contact": true, "range_px": 100.0, "drain_percent": 0.50, "vfx_style": "burst" })
	_reg("u_turn", "U-turn", "Bug", P, 70, 1.0, 2.4, { "is_contact": true, "range_px": 115.0, "triggers_pivot_switch": true, "vfx_style": "slash" })

	# --- ROCK (5) ---
	_reg("rock_throw", "Rock Throw", "Rock", P, 50, 0.90, 1.6, { "range_px": 170.0, "vfx_style": "projectile" })
	_reg("rock_slide", "Rock Slide", "Rock", P, 75, 0.90, 2.2, { "range_px": 180.0, "flinch_duration": 0.65, "flinch_chance": 0.30, "vfx_style": "burst" })
	_reg("fossil_clamp", "Fossil Clamp", "Rock", P, 85, 0.95, 10.0, { "is_contact": true, "range_px": 108.0, "traps_target": true, "flinch_duration": 1.5, "flinch_chance": 0.30, "vfx_style": "burst", "vfx_color": Color(0.96, 0.68, 0.22) })
	_reg("power_gem", "Power Gem", "Rock", S, 80, 1.0, 2.2, { "range_px": 195.0, "vfx_style": "beam" })
	_reg("stone_edge", "Stone Edge", "Rock", P, 100, 0.80, 2.9, { "range_px": 165.0, "crit_stage_bonus": 1, "vfx_style": "slash" })

	# --- GHOST (4) ---
	_reg("shadow_sneak", "Shadow Sneak", "Ghost", P, 40, 1.0, 1.2, { "is_contact": true, "priority": 1, "range_px": 120.0, "vfx_style": "slash" })
	_reg("shadow_ball", "Shadow Ball", "Ghost", S, 80, 1.0, 2.3, { "range_px": 200.0, "target_stat_changes": { "sp_def": -1 }, "stat_change_chance": 0.20, "vfx_style": "projectile" })
	_reg("shadow_claw", "Shadow Claw", "Ghost", P, 70, 1.0, 1.9, { "is_contact": true, "range_px": 105.0, "crit_stage_bonus": 1, "vfx_style": "slash" })
	_reg("poltergeist", "Poltergeist", "Ghost", P, 110, 0.90, 3.0, { "range_px": 175.0, "vfx_style": "burst" })

	# --- DRAGON (5) ---
	_reg("dragon_claw", "Dragon Claw", "Dragon", P, 80, 1.0, 2.1, { "is_contact": true, "range_px": 105.0, "vfx_style": "slash" })
	_reg("dragon_rush", "Dragon Rush", "Dragon", P, 100, 0.75, 7.0, { "is_contact": true, "range_px": 135.0, "flinch_duration": 0.8, "flinch_chance": 0.20, "vfx_style": "burst" })
	_reg("dragon_pulse", "Dragon Pulse", "Dragon", S, 85, 1.0, 2.4, { "range_px": 200.0, "vfx_style": "beam" })
	_reg("outrage", "Outrage", "Dragon", P, 120, 1.0, 3.3, { "is_contact": true, "range_px": 110.0, "vfx_style": "burst" })
	_reg("draco_meteor", "Draco Meteor", "Dragon", S, 130, 0.90, 3.5, { "range_px": 215.0, "self_stat_changes": { "sp_atk": -2 }, "vfx_style": "burst" })

	# --- DARK (5) ---
	_reg("bite", "Bite", "Dark", P, 60, 1.0, 3.2, { "is_contact": true, "range_px": 98.0, "flinch_duration": 0.85, "flinch_chance": 0.30, "pb_cooldown_override": 3.2, "vfx_style": "burst" })
	_reg("sucker_punch", "Sucker Punch", "Dark", P, 70, 1.0, 1.8, { "is_contact": true, "priority": 1, "dash_telegraph_sec": 0.12, "requires_target_winding_up": true, "range_px": 115.0, "vfx_style": "slash" })
	_reg("crunch", "Crunch", "Dark", P, 80, 1.0, 2.2, { "is_contact": true, "range_px": 95.0, "target_stat_changes": { "def": -1 }, "stat_change_chance": 0.20, "vfx_style": "burst" })
	_reg("dark_pulse", "Dark Pulse", "Dark", S, 80, 1.0, 2.3, { "range_px": 195.0, "flinch_duration": 0.55, "flinch_chance": 0.20, "vfx_style": "burst" })
	_reg("knock_off", "Knock Off", "Dark", P, 65, 1.0, 2.2, { "is_contact": true, "range_px": 105.0, "removes_held_item": true, "vfx_style": "slash" })

	# --- STEEL (4) ---
	_reg("bullet_punch", "Bullet Punch", "Steel", P, 40, 1.0, 1.2, { "is_contact": true, "priority": 1, "range_px": 105.0, "vfx_style": "burst" })
	_reg("iron_head", "Iron Head", "Steel", P, 80, 1.0, 2.2, { "is_contact": true, "range_px": 100.0, "flinch_duration": 0.55, "flinch_chance": 0.30, "vfx_style": "burst" })
	_reg("flash_cannon", "Flash Cannon", "Steel", S, 80, 1.0, 2.3, { "range_px": 205.0, "target_stat_changes": { "sp_def": -1 }, "stat_change_chance": 0.10, "vfx_style": "beam" })
	_reg("meteor_mash", "Meteor Mash", "Steel", P, 90, 0.90, 2.6, { "is_contact": true, "range_px": 105.0, "self_stat_changes": { "atk": 1 }, "stat_change_chance": 0.20, "vfx_style": "burst" })

	# --- FAIRY (5) ---
	_reg("disarming_voice", "Disarming Voice", "Fairy", S, 40, 0.0, 1.5, { "range_px": 185.0, "cant_be_dodged": true, "bypasses_substitute": true, "vfx_style": "burst" })
	_reg("dazzling_gleam", "Dazzling Gleam", "Fairy", S, 80, 1.0, 2.3, { "range_px": 195.0, "vfx_style": "burst" })
	_reg("moonblast", "Moonblast", "Fairy", S, 95, 1.0, 2.6, { "range_px": 210.0, "target_stat_changes": { "sp_atk": -1 }, "stat_change_chance": 0.30, "vfx_style": "projectile" })
	_reg("play_rough", "Play Rough", "Fairy", P, 90, 0.90, 2.5, { "is_contact": true, "range_px": 105.0, "target_stat_changes": { "atk": -1 }, "stat_change_chance": 0.10, "vfx_style": "burst" })
	_reg("gilded_meteor", "Gilded Meteor", "Fairy", P, 95, 0.95, 10.0, { "range_px": 170.0, "sets_hazard": "stealth_rock", "vfx_style": "burst", "vfx_color": Color(1.0, 0.82, 0.34) })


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
	_reg("cosmic_power", "Cosmic Power", "Psychic", ST, 0, 0.0, 2.4, { "range_px": 0.0, "self_stat_changes": { "def": 1, "sp_def": 1 }, "vfx_style": "aura" })
	_reg("bulk_up", "Bulk Up", "Fighting", ST, 0, 0.0, 2.4, { "range_px": 0.0, "self_stat_changes": { "atk": 1, "def": 1 }, "vfx_style": "aura" })
	_reg("magnet_rise", "Magnet Rise", "Electric", ST, 0, 0.0, 10.0, { "range_px": 0.0, "self_stat_changes": { "def": 1, "spd": 1 }, "vfx_style": "aura", "vfx_color": Color(0.32, 0.92, 1.0) })
	_reg("iron_defense", "Iron Defense", "Steel", ST, 0, 0.0, 2.2, { "range_px": 0.0, "self_stat_changes": { "def": 2 }, "vfx_style": "aura" })
	_reg("agility", "Agility", "Psychic", ST, 0, 0.0, 2.0, { "range_px": 0.0, "self_stat_changes": { "spd": 2 }, "vfx_style": "aura" })
	_reg("shell_smash", "Shell Smash", "Normal", ST, 0, 0.0, 3.2, {
		"range_px": 0.0,
		"self_stat_changes": { "atk": 2, "sp_atk": 2, "spd": 2, "def": -1, "sp_def": -1 },
		"vfx_style": "aura",
	})
	_reg("focus_energy", "Focus Energy", "Normal", ST, 0, 0.0, 2.2, { "range_px": 0.0, "grants_focus_energy": true, "vfx_style": "aura" })

	# --- DEBUFF (6) ---
	_reg("growl", "Growl", "Normal", ST, 0, 1.0, 6.0, { "range_px": 180.0, "target_stat_changes": { "atk": -1 }, "timed_target_debuff": { "stat": "atk", "mult": 0.85, "duration": 8.0 }, "bypasses_substitute": true, "pb_cooldown_override": 6.0, "vfx_style": "aura" })
	_reg("tail_whip", "Tail Whip", "Normal", ST, 0, 1.0, 6.0, { "range_px": 175.0, "target_stat_changes": { "def": -1 }, "timed_target_debuff": { "stat": "def", "mult": 0.85, "duration": 8.0 }, "pb_cooldown_override": 6.0, "vfx_style": "aura" })
	_reg("leer", "Leer", "Normal", ST, 0, 1.0, 6.0, { "range_px": 180.0, "target_stat_changes": { "def": -1 }, "timed_target_debuff": { "stat": "def", "mult": 0.85, "duration": 8.0 }, "pb_cooldown_override": 6.0, "vfx_style": "aura" })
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

	# --- RECOVERY & CLERIC (6) ---
	_reg("recover", "Recover", "Normal", ST, 0, 0.0, 10.0, { "range_px": 0.0, "heal_percent": 0.50, "vfx_style": "aura" })
	_reg("roost", "Roost", "Flying", ST, 0, 0.0, 10.0, { "range_px": 0.0, "heal_percent": 0.50, "vfx_style": "aura" })
	_reg("synthesis", "Synthesis", "Grass", ST, 0, 0.0, 11.0, { "range_px": 0.0, "heal_percent": 0.35, "pb_cooldown_override": 11.0, "vfx_style": "aura" })
	_reg("moonlight", "Moonlight", "Fairy", ST, 0, 0.0, 12.0, { "range_px": 0.0, "heal_percent": 0.45, "vfx_style": "aura", "vfx_color": Color(1.0, 0.86, 0.56) })
	_reg("wish", "Wish", "Normal", ST, 0, 0.0, 10.0, { "range_px": 0.0, "heal_percent": 0.50, "wish_delay": 3.5, "vfx_style": "aura" })
	_reg("heal_bell", "Heal Bell", "Normal", ST, 0, 0.0, 8.0, { "range_px": 0.0, "cures_party_status": true, "vfx_style": "aura" })
	_reg("double_team", "Double Team", "Normal", ST, 0, 0.0, 5.5, { "range_px": 0.0, "self_stat_changes": { "spd": 1 }, "untargetable_duration": 0.65, "vfx_style": "aura" })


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
	_reg("spiky_shield", "Spiky Shield", "Grass", ST, 0, 0.0, 2.4, { "range_px": 0.0, "priority": 4, "grants_protect": true, "protect_duration": 1.6, "vfx_style": "aura" })
	_reg("endure", "Endure", "Normal", ST, 0, 0.0, 2.4, { "range_px": 0.0, "priority": 4, "grants_protect": true, "protect_duration": 1.8, "vfx_style": "aura" })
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


static func _register_anomaly_signature_moves() -> void:
	var P := MoveVFXData.Category.PHYSICAL
	var S := MoveVFXData.Category.SPECIAL
	var ST := MoveVFXData.Category.STATUS

	# --- ECLIPSE (Shadow Lugia XD001 / Shadow Mewtwo Authentic Moveset; canonical shadow_blast registered below) ---
	_reg("shadow_storm", "Shadow Storm", "Dark", S, 95, 1.0, 5.2, {
		"range_px": 215.0,
		"pb_cooldown_override": 6.0,
		"vfx_style": "burst",
		"accent_color": Color(0.96, 0.20, 0.36),
	})
	_reg("shadow_down", "Shadow Down", "Dark", ST, 0, 1.0, 4.6, {
		"range_px": 210.0,
		"target_stat_changes": { "def": -2 },
		"pb_cooldown_override": 5.5,
		"vfx_style": "aura",
		"accent_color": Color(0.58, 0.18, 0.86),
	})
	_reg("shadow_shed", "Shadow Shed", "Dark", ST, 0, 1.0, 4.8, {
		"range_px": 220.0,
		"clears_screens": true,
		"pb_cooldown_override": 5.8,
		"vfx_style": "aura",
		"accent_color": Color(0.84, 0.34, 1.0),
	})
	_reg("psycho_boost", "Psycho Boost", "Psychic", S, 120, 0.95, 6.2, {
		"range_px": 215.0,
		"self_stat_changes": { "sp_atk": -2 },
		"pb_cooldown_override": 7.0,
		"vfx_style": "beam",
		"accent_color": Color(1.0, 0.84, 0.34),
	})

	# --- WEATHER, COSMIC, TAO, CREATION & MYTHICAL LEGENDARY SIGNATURES ---
	_reg("origin_pulse", "Origin Pulse", "Water", S, 110, 0.85, 5.4, {
		"range_px": 215.0,
		"pb_cooldown_override": 6.2,
		"vfx_style": "burst",
		"accent_color": Color(0.18, 0.68, 1.0),
	})
	_reg("dragon_ascent", "Dragon Ascent", "Flying", P, 120, 1.0, 5.8, {
		"range_px": 205.0,
		"is_contact": true,
		"self_stat_changes": { "def": -1, "sp_def": -1 },
		"untargetable_duration": 0.35,
		"pb_cooldown_override": 6.4,
		"vfx_style": "burst",
		"accent_color": Color(0.28, 0.96, 0.62),
	})
	_reg("blue_flare", "Blue Flare", "Fire", S, 130, 0.85, 6.2, {
		"range_px": 215.0,
		"inflicts_status": ArenaBattler.StatusCondition.BURN,
		"status_chance": 0.20,
		"pb_cooldown_override": 6.8,
		"vfx_style": "burst",
		"accent_color": Color(0.32, 0.78, 1.0),
	})
	_reg("bolt_strike", "Bolt Strike", "Electric", P, 130, 0.85, 6.2, {
		"range_px": 195.0,
		"is_contact": true,
		"inflicts_status": ArenaBattler.StatusCondition.PARALYSIS,
		"status_chance": 0.20,
		"pb_cooldown_override": 6.8,
		"vfx_style": "burst",
		"accent_color": Color(0.38, 0.88, 1.0),
	})
	_reg("roar_of_time", "Roar of Time", "Dragon", S, 150, 0.90, 7.2, {
		"range_px": 230.0,
		"pb_cooldown_override": 7.6,
		"vfx_style": "beam",
		"accent_color": Color(0.36, 0.76, 1.0),
	})
	_reg("spacial_rend", "Spacial Rend", "Dragon", S, 100, 0.95, 5.2, {
		"range_px": 220.0,
		"crit_stage_bonus": 1,
		"pb_cooldown_override": 5.8,
		"vfx_style": "slash",
		"accent_color": Color(0.94, 0.42, 0.98),
	})
	_reg("shadow_force", "Shadow Force", "Ghost", P, 120, 1.0, 6.0, {
		"range_px": 200.0,
		"is_contact": true,
		"untargetable_duration": 0.35,
		"bypasses_protect": true,
		"clears_screens": true,
		"pb_cooldown_override": 6.6,
		"vfx_style": "slash",
		"accent_color": Color(0.68, 0.18, 0.92),
	})
	_reg("judgment", "Judgment", "Normal", S, 100, 1.0, 5.4, {
		"range_px": 230.0,
		"pb_cooldown_override": 6.0,
		"vfx_style": "burst",
		"accent_color": Color(1.0, 0.88, 0.42),
	})
	_reg("psystrike", "Psystrike", "Psychic", S, 100, 1.0, 5.0, {
		"range_px": 215.0,
		"pb_cooldown_override": 5.6,
		"vfx_style": "burst",
		"accent_color": Color(0.92, 0.38, 0.96),
	})
	_reg("dark_void", "Dark Void", "Dark", ST, 0, 0.80, 5.8, {
		"range_px": 210.0,
		"inflicts_status": ArenaBattler.StatusCondition.SLEEP,
		"status_chance": 0.80,
		"target_stat_changes": { "spd": -1 },
		"pb_cooldown_override": 6.4,
		"vfx_style": "aura",
		"accent_color": Color(0.32, 0.14, 0.56),
	})
	_reg("doom_desire", "Doom Desire", "Steel", S, 140, 1.0, 6.6, {
		"range_px": 235.0,
		"pb_cooldown_override": 7.0,
		"vfx_style": "beam",
		"accent_color": Color(1.0, 0.86, 0.40),
	})

	# --- PRIMAL_RIFT (Primal Dialga Temporal Tower Signature) ---
	_reg("temporal_rift", "Temporal Rift", "Dragon", S, 115, 0.95, 6.0, {
		"range_px": 225.0,
		"pb_cooldown_override": 6.8,
		"vfx_style": "burst",
		"accent_color": Color(1.0, 0.56, 0.14),
	})

	# --- ARMORED (Team Talon Suppressor Plate Signature) ---
	_reg("suppressor_bash", "Suppressor Bash", "Steel", P, 85, 1.0, 4.0, {
		"range_px": 98.0,
		"is_contact": true,
		"self_stat_changes": { "def": 1 },
		"pb_cooldown_override": 4.6,
		"vfx_style": "slash",
		"accent_color": Color(0.68, 0.84, 0.98),
	})

	# --- CRYSTAL (Crystal Onix Prismatic Signature) ---
	_reg("crystal_prism_beam", "Prism Refract", "Rock", S, 90, 1.0, 4.2, {
		"range_px": 210.0,
		"pb_cooldown_override": 4.8,
		"vfx_style": "beam",
		"accent_color": Color(0.46, 0.96, 1.0),
	})

	# --- LEGENDARY FORM-CHANGE & FUSION SIGNATURES ---
	_reg("relic_song", "Relic Song", "Normal", S, 75, 1.0, 4.4, {
		"range_px": 195.0,
		"is_sound_based": true,
		"bypasses_substitute": true,
		"inflicts_status": ArenaBattler.StatusCondition.SLEEP,
		"status_chance": 0.10,
		"pb_cooldown_override": 4.8,
		"vfx_style": "burst",
		"accent_color": Color(0.98, 0.62, 0.88),
	})
	_reg("glaciate", "Glaciate", "Ice", S, 65, 0.95, 3.5, {
		"range_px": 190.0,
		"target_stat_changes": { "spd": -1 },
		"pb_cooldown_override": 3.5,
		"vfx_style": "burst",
		"accent_color": Color(0.56, 0.92, 1.0),
	})
	_reg("ice_burn", "Ice Burn", "Ice", S, 140, 0.90, 6.2, {
		"range_px": 225.0,
		"inflicts_status": ArenaBattler.StatusCondition.BURN,
		"status_chance": 0.30,
		"pb_cooldown_override": 6.8,
		"vfx_style": "burst",
		"accent_color": Color(1.0, 0.56, 0.28),
	})
	_reg("freeze_shock", "Freeze Shock", "Ice", P, 140, 0.90, 6.2, {
		"range_px": 205.0,
		"inflicts_status": ArenaBattler.StatusCondition.PARALYSIS,
		"status_chance": 0.30,
		"pb_cooldown_override": 6.8,
		"vfx_style": "burst",
		"accent_color": Color(0.32, 0.86, 1.0),
	})
	_reg("primordial_tri_flare", "Primordial Tri-Flare", "Dragon", S, 150, 0.95, 5.6, {
		"range_px": 265.0,
		"inflicts_status": ArenaBattler.StatusCondition.BURN,
		"status_chance": 0.25,
		"pb_cooldown_override": 6.2,
		"vfx_id": "sig_leg_primordial_tri_flare",
		"sfx_id": "beam_clash",
		"vfx_style": "beam",
		"accent_color": Color("#62ECFF"),
	})
	_reg("photon_geyser", "Photon Geyser", "Psychic", S, 100, 1.0, 5.2, {
		"range_px": 225.0,
		"pb_cooldown_override": 5.8,
		"vfx_id": "sig_leg_photon_geyser",
		"sfx_id": "beam_clash",
		"vfx_style": "beam",
		"accent_color": Color(1.0, 0.90, 0.42),
	})
	_reg("sunsteel_strike", "Sunsteel Strike", "Steel", P, 100, 1.0, 5.2, {
		"range_px": 185.0,
		"is_contact": true,
		"pb_cooldown_override": 5.6,
		"vfx_id": "sig_leg_sunsteel_strike",
		"sfx_id": "crit_impact",
		"vfx_style": "slash",
		"accent_color": Color(1.0, 0.72, 0.22),
	})
	_reg("moongeist_beam", "Moongeist Beam", "Ghost", S, 100, 1.0, 5.2, {
		"range_px": 225.0,
		"pb_cooldown_override": 5.6,
		"vfx_id": "sig_leg_moongeist_beam",
		"sfx_id": "beam_clash",
		"vfx_style": "beam",
		"accent_color": Color(0.56, 0.48, 1.0),
	})
	_reg("light_that_burns_the_sky", "Light That Burns the Sky", "Psychic", S, 200, 1.0, 6.8, {
		"range_px": 250.0,
		"pb_cooldown_override": 6.8,
		"vfx_id": "sig_leg_light_that_burns_the_sky",
		"sfx_id": "primal_awaken",
		"vfx_style": "burst",
		"accent_color": Color("#FFF080"),
	})
	_reg("glacial_lance", "Glacial Lance", "Ice", P, 120, 1.0, 5.6, {
		"range_px": 200.0,
		"pb_cooldown_override": 6.2,
		"vfx_style": "slash",
		"accent_color": Color(0.46, 0.90, 1.0),
	})
	_reg("astral_barrage", "Astral Barrage", "Ghost", S, 120, 1.0, 5.6, {
		"range_px": 225.0,
		"pb_cooldown_override": 6.2,
		"vfx_style": "burst",
		"accent_color": Color(0.72, 0.34, 1.0),
	})
	_reg("core_enforcer", "Core Enforcer", "Dragon", S, 100, 1.0, 5.2, {
		"range_px": 220.0,
		"pb_cooldown_override": 5.8,
		"vfx_style": "beam",
		"accent_color": Color(0.32, 0.96, 0.56),
	})
	_reg("hyperspace_fury", "Hyperspace Fury", "Dark", P, 100, 1.0, 5.0, {
		"range_px": 195.0,
		"bypasses_substitute": true,
		"self_stat_changes": { "def": -1 },
		"pb_cooldown_override": 5.4,
		"vfx_style": "slash",
		"accent_color": Color(0.74, 0.26, 0.94),
	})
	_reg("seed_flare", "Seed Flare", "Grass", S, 120, 0.85, 5.6, {
		"range_px": 215.0,
		"target_stat_changes": { "sp_def": -2 },
		"stat_change_chance": 0.40,
		"pb_cooldown_override": 6.2,
		"vfx_style": "burst",
		"accent_color": Color(0.42, 0.94, 0.52),
	})

	# --- 13 ORIGINAL AMBER EPOCH LEGENDARY & MYTHICAL 3-STAGE SIGNATURES ---
	_reg("caldera_collapse", "Caldera Collapse", "Fire", P, 120, 0.95, 5.8, {
		"range_px": 215.0,
		"inflicts_status": ArenaBattler.StatusCondition.BURN,
		"status_chance": 0.30,
		"pb_cooldown_override": 6.2,
		"vfx_style": "burst",
		"accent_color": Color("#FF6424"),
	})
	_reg("geyserwind_tempest", "Geyserwind Tempest", "Flying", S, 120, 0.95, 5.6, {
		"range_px": 230.0,
		"self_stat_changes": { "spd": 1 },
		"pb_cooldown_override": 6.0,
		"vfx_style": "beam",
		"accent_color": Color("#38E698"),
	})
	_reg("stratosphere_plume", "Stratosphere Plume", "Dragon", S, 130, 0.95, 5.6, {
		"range_px": 240.0,
		"self_stat_changes": { "spd": 1 },
		"pb_cooldown_override": 6.0,
		"vfx_style": "beam",
		"accent_color": Color("#3CE894"),
	})
	_reg("extinction_fang", "Extinction Fang", "Steel", P, 120, 0.95, 5.4, {
		"range_px": 170.0,
		"is_contact": true,
		"target_stat_changes": { "def": -1 },
		"pb_cooldown_override": 5.8,
		"vfx_style": "slash",
		"accent_color": Color("#D4A04C"),
	})
	_reg("permafrost_maelstrom", "Permafrost Maelstrom", "Ice", S, 105, 0.95, 5.2, {
		"range_px": 215.0,
		"target_stat_changes": { "spd": -1 },
		"sets_weather": GameState.Weather.SNOW,
		"pb_cooldown_override": 5.6,
		"vfx_style": "burst",
		"accent_color": Color("#5CE4FF"),
	})
	_reg("voltaic_ambush", "Voltaic Ambush", "Electric", P, 100, 1.0, 4.6, {
		"range_px": 190.0,
		"is_contact": true,
		"priority": 1,
		"inflicts_status": ArenaBattler.StatusCondition.PARALYSIS,
		"status_chance": 0.25,
		"pb_cooldown_override": 5.0,
		"vfx_style": "slash",
		"accent_color": Color("#FFE038"),
	})
	_reg("primordial_mire", "Primordial Mire", "Ground", S, 105, 0.95, 5.2, {
		"range_px": 210.0,
		"inflicts_status": ArenaBattler.StatusCondition.POISON,
		"status_chance": 0.35,
		"target_stat_changes": { "spd": -1 },
		"pb_cooldown_override": 5.6,
		"vfx_style": "burst",
		"accent_color": Color("#A852E0"),
	})
	_reg("cycad_bloom", "Cycad Bloom", "Grass", S, 105, 1.0, 5.0, {
		"range_px": 205.0,
		"drain_percent": 0.35,
		"pb_cooldown_override": 5.4,
		"vfx_style": "burst",
		"accent_color": Color("#52E87A"),
	})
	_reg("crucible_slam", "Crucible Slam", "Rock", P, 110, 0.95, 5.2, {
		"range_px": 175.0,
		"is_contact": true,
		"self_stat_changes": { "def": 1 },
		"pb_cooldown_override": 5.6,
		"vfx_style": "burst",
		"accent_color": Color("#C89048"),
	})
	_reg("harmonic_gale", "Harmonic Gale", "Psychic", S, 105, 1.0, 5.0, {
		"range_px": 225.0,
		"is_sound_based": true,
		"bypasses_substitute": true,
		"target_stat_changes": { "sp_def": -1 },
		"pb_cooldown_override": 5.4,
		"vfx_style": "beam",
		"accent_color": Color("#7CE0FF"),
	})
	_reg("amber_requiem", "Amber Requiem", "Ghost", S, 105, 1.0, 5.2, {
		"range_px": 210.0,
		"traps_target": true,
		"self_stat_changes": { "sp_atk": 1 },
		"pb_cooldown_override": 5.6,
		"vfx_style": "burst",
		"accent_color": Color("#C86EFF"),
	})
	_reg("epoch_stasis", "Epoch Stasis", "Bug", S, 110, 1.0, 5.4, {
		"range_px": 215.0,
		"target_stat_changes": { "spd": -1, "sp_def": -1 },
		"pb_cooldown_override": 5.8,
		"vfx_style": "burst",
		"accent_color": Color("#FFB838"),
	})
	_reg("impact_winter", "Impact Winter", "Dark", S, 125, 0.90, 6.0, {
		"range_px": 230.0,
		"flinch_duration": 0.45,
		"flinch_chance": 0.20,
		"inflicts_status": ArenaBattler.StatusCondition.BURN,
		"status_chance": 0.20,
		"pb_cooldown_override": 6.4,
		"vfx_style": "beam",
		"accent_color": Color("#FF4830"),
	})
	_reg("primal_covenant", "Primal Covenant", "Dragon", S, 130, 1.0, 6.2, {
		"range_px": 235.0,
		"bypasses_substitute": true,
		"self_stat_changes": { "sp_atk": 1 },
		"pb_cooldown_override": 6.6,
		"vfx_style": "beam",
		"accent_color": Color("#FFE066"),
	})
	# --- Ancient Paradox Beast Signature Moves ---
	_reg("hydro_steam", "Hydro Steam", "Water", S, 80, 1.0, 4.2, {
		"range_px": 225.0,
		"pb_cooldown_override": 4.4,
		"vfx_style": "beam",
		"accent_color": Color("#54E4FF"),
	})
	_reg("burning_bulwark", "Burning Bulwark", "Fire", MoveVFXData.Category.STATUS, 0, 1.0, 6.5, {
		"range_px": 0.0,
		"priority": 4,
		"grants_protect": true,
		"protect_duration": 1.5,
		"pb_cooldown_override": 6.8,
		"vfx_style": "burst",
		"accent_color": Color("#FF6A28"),
	})
	_reg("thunderclap", "Thunderclap", "Electric", S, 70, 1.0, 3.6, {
		"range_px": 220.0,
		"priority": 2,
		"dash_telegraph_sec": 0.0,
		"pb_cooldown_override": 3.8,
		"vfx_style": "beam",
		"accent_color": Color("#FFE842"),
	})
	# --- Shadow & Exclusive Anomaly Signature Moves ---
	_reg("shadow_blast", "Shadow Blast", "Dark", S, 120, 0.95, 5.6, {
		"range_px": 230.0,
		"crit_stage_bonus": 1,
		"pb_cooldown_override": 5.8,
		"vfx_style": "beam",
		"accent_color": Color("#9E34E8"),
	})
	_reg("sacred_fire_plus", "Sacred Fire+", "Fire", P, 115, 0.95, 5.4, {
		"range_px": 210.0,
		"inflicts_status": ArenaBattler.StatusCondition.BURN,
		"status_chance": 0.50,
		"pb_cooldown_override": 5.6,
		"vfx_style": "burst",
		"accent_color": Color("#E63946"),
	})
	_reg("roar_of_time_dark", "Dark Roar of Time", "Dragon", S, 155, 0.90, 7.4, {
		"range_px": 235.0,
		"target_stat_changes": { "spd": -1 },
		"pb_cooldown_override": 7.6,
		"vfx_style": "beam",
		"accent_color": Color("#E64A28"),
	})
	_reg("psystrike_barrier", "Psystrike Barrier", "Psychic", S, 105, 1.0, 5.2, {
		"range_px": 225.0,
		"self_stat_changes": { "def": 1, "sp_def": 1 },
		"pb_cooldown_override": 5.4,
		"vfx_style": "beam",
		"accent_color": Color("#B458FF"),
	})
	_reg("crystal_avalanche", "Crystal Avalanche", "Ice", P, 95, 0.95, 4.6, {
		"range_px": 205.0,
		"flinch_duration": 0.55,
		"flinch_chance": 0.25,
		"pb_cooldown_override": 4.8,
		"vfx_style": "burst",
		"accent_color": Color("#68EAFF"),
	})
	# --- Chrono-Rift Legendary Archetype Signature Moves ---
	_reg("eternabeam", "Eternabeam", "Dragon", S, 150, 0.90, 6.8, {
		"range_px": 240.0,
		"pb_cooldown_override": 7.0,
		"vfx_style": "beam",
		"accent_color": Color("#E038FF"),
	})
	_reg("oblivion_wing", "Oblivion Wing", "Flying", S, 85, 1.0, 4.6, {
		"range_px": 220.0,
		"drain_percent": 0.50,
		"pb_cooldown_override": 4.8,
		"vfx_style": "beam",
		"accent_color": Color("#E63946"),
	})
	_reg("collision_course", "Collision Course", "Fighting", P, 100, 1.0, 4.8, {
		"range_px": 175.0,
		"dash_telegraph_sec": 0.26,
		"pb_cooldown_override": 5.0,
		"vfx_style": "lunge",
		"accent_color": Color("#FF5430"),
	})
	_reg("electro_drift", "Electro Drift", "Electric", S, 100, 1.0, 4.8, {
		"range_px": 185.0,
		"dash_telegraph_sec": 0.26,
		"pb_cooldown_override": 5.0,
		"vfx_style": "lunge",
		"accent_color": Color("#54E0FF"),
	})
	_reg("behemoth_blade", "Behemoth Blade", "Steel", P, 100, 1.0, 4.8, {
		"range_px": 165.0,
		"pb_cooldown_override": 5.0,
		"vfx_style": "slash",
		"accent_color": Color("#56CCFF"),
	})
	_reg("behemoth_bash", "Behemoth Bash", "Steel", P, 100, 1.0, 4.8, {
		"range_px": 160.0,
		"pb_cooldown_override": 5.0,
		"vfx_style": "slash",
		"accent_color": Color("#FF4870"),
	})
	_reg("sacred_sword", "Sacred Sword", "Fighting", P, 90, 1.0, 4.2, {
		"range_px": 155.0,
		"pb_cooldown_override": 4.4,
		"vfx_style": "slash",
		"accent_color": Color("#6CE8FF"),
	})
	_reg("geomancy", "Geomancy", "Fairy", MoveVFXData.Category.STATUS, 0, 1.0, 6.4, {
		"range_px": 0.0,
		"self_stat_changes": { "sp_atk": 2, "sp_def": 2, "spd": 2 },
		"pb_cooldown_override": 6.6,
		"vfx_style": "aura_up",
		"accent_color": Color("#FF8CE8"),
	})
	_reg("thousand_arrows", "Thousand Arrows", "Ground", P, 90, 1.0, 4.6, {
		"range_px": 215.0,
		"pb_cooldown_override": 4.8,
		"vfx_style": "burst",
		"accent_color": Color("#54E888"),
	})
	_reg("natures_madness", "Nature's Madness", "Fairy", S, 90, 0.95, 4.6, {
		"range_px": 210.0,
		"pb_cooldown_override": 4.8,
		"vfx_style": "burst",
		"accent_color": Color("#FFE048"),
	})
	_reg("tera_starstorm", "Tera Starstorm", "Normal", S, 120, 1.0, 5.8, {
		"range_px": 235.0,
		"pb_cooldown_override": 6.0,
		"vfx_style": "burst",
		"accent_color": Color("#68F4FF"),
	})
	_reg("aeroblast", "Aeroblast", "Flying", S, 100, 0.95, 4.8, {
		"range_px": 225.0,
		"crit_stage_bonus": 2,
		"pb_cooldown_override": 5.0,
		"vfx_style": "beam",
		"accent_color": Color("#8CE4FF"),
	})
	_reg("crush_grip", "Crush Grip", "Normal", P, 120, 1.0, 5.4, {
		"range_px": 165.0,
		"pb_cooldown_override": 5.6,
		"vfx_style": "burst",
		"accent_color": Color("#F4C244"),
	})
	# --- Chonk 2.0 Signature & Core Moves ---
	_reg("tectonic_belly_flop", "Tectonic Belly Flop", "Normal", P, 110, 0.95, 4.6, {
		"is_contact": true,
		"ignores_evasion": true,
		"cant_be_dodged": true,
		"range_px": 155.0,
		"pb_cooldown_override": 4.8,
		"vfx_style": "burst",
		"accent_color": Color("#E8B84B"),
		"description": "Drops all 999.9 kg onto the target. Ignores evasion and shakes the arena.",
	})
	_reg("heavy_slam", "Heavy Slam", "Steel", P, 120, 1.0, 3.6, {
		"is_contact": true,
		"range_px": 120.0,
		"vfx_style": "burst",
		"accent_color": Color("#B8C4D8"),
		"description": "Crushes the foe under titanic body mass.",
	})
	_reg("slack_off", "Slack Off", "Normal", MoveVFXData.Category.STATUS, 0, 0.0, 10.0, {
		"range_px": 0.0,
		"heal_percent": 0.50,
		"vfx_style": "aura",
		"accent_color": Color("#FFF5D6"),
		"description": "Lounges contentedly, restoring 50% of max HP.",
	})
	# --- Operation Synapse Flagship Signature Moves ---
	_reg("bone_sabre_cleave", "Bone-Sabre Cleave", "Bug", P, 115, 0.95, 4.8, {
		"is_contact": true,
		"is_slicing": true,
		"crit_stage_bonus": 1,
		"range_px": 165.0,
		"pb_cooldown_override": 4.8,
		"vfx_style": "slash",
		"signature_vfx_id": "bone_sabre_cleave",
		"accent_color": Color("#E83858"),
		"description": "The Swarmlord unleashes a quadruple psychic Bone-Sabre cross-cleave that rends defenses.",
	})
	_reg("bio_plasma_scream", "Bio-Plasma Scream", "Fire", S, 110, 0.95, 4.6, {
		"range_px": 225.0,
		"pb_cooldown_override": 4.8,
		"vfx_style": "beam",
		"signature_vfx_id": "bio_plasma_scream",
		"accent_color": Color("#FF5A1F"),
		"description": "Shrieks a blinding bio-plasma torrent capable of liquefying volcanic armor.",
	})
	_reg("psychic_overload", "Psychic Overload", "Psychic", S, 115, 0.95, 5.0, {
		"range_px": 220.0,
		"pb_cooldown_override": 5.0,
		"vfx_style": "burst",
		"signature_vfx_id": "psychic_overload",
		"accent_color": Color("#9D4EDD"),
		"description": "Channels the Shadow in the Amber into a crushing telepathic shockwave.",
	})
	_reg("harpoon_impale", "Harpoon Impale", "Steel", P, 110, 0.95, 4.6, {
		"is_contact": true,
		"range_px": 190.0,
		"pb_cooldown_override": 4.6,
		"vfx_style": "slash",
		"signature_vfx_id": "harpoon_impale",
		"accent_color": Color("#E63946"),
		"description": "Launches barbed toxinjector harpoons to pierce armor and reel prey into crushing talons.",
	})
	_reg("bio_titan_barrage", "Bio-Titan Barrage", "Dragon", S, 125, 0.90, 5.6, {
		"range_px": 240.0,
		"pb_cooldown_override": 5.6,
		"vfx_style": "beam",
		"signature_vfx_id": "bio_titan_barrage",
		"accent_color": Color("#68FF9E"),
		"description": "Unleashes an apocalyptic salvo of living bio-cannon shells across the entire arena.",
	})
	# --- Enhydrug (#054) Signature Move ---
	_reg("heart_wave_splash", "Heart-Wave Splash", "Water", P, 95, 1.0, 4.0, {
		"range_px": 195.0,
		"drain_percent": 0.25,
		"pb_cooldown_override": 4.2,
		"vfx_style": "burst",
		"signature_vfx_id": "heart_wave_splash",
		"accent_color": Color("#FF8EC6"),
		"description": "Rides a warm amber-lit river wave shaped like a glowing heart, crashing gently through foes while restoring 25% of damage dealt.",
	})
	# --- Champion Alder, Proving Pit, Obsidian Syndicate & Core Learnset Completeness (27 Moves) ---
	var BRN := ArenaBattler.StatusCondition.BURN
	var PAR := ArenaBattler.StatusCondition.PARALYSIS
	var FRZ := ArenaBattler.StatusCondition.FREEZE
	_reg("quiver_dance", "Quiver Dance", "Bug", ST, 0, 0.0, 6.0, {
		"range_px": 0.0,
		"self_stat_changes": { "sp_atk": 1, "sp_def": 1, "spd": 1 },
		"vfx_style": "aura",
		"accent_color": Color("#B6F052"),
		"description": "Performs a mystical, fiery dance that boosts Sp. Atk, Sp. Def, and Speed.",
	})
	_reg("fiery_dance", "Fiery Dance", "Fire", S, 80, 1.0, 3.8, {
		"range_px": 195.0,
		"self_stat_changes": { "sp_atk": 1 },
		"stat_change_chance": 0.50,
		"vfx_style": "burst",
		"accent_color": Color("#FF7424"),
		"description": "Cloaks the foe in fluttering embers with a 50% chance to raise the user's Sp. Atk.",
	})
	_reg("head_charge", "Head Charge", "Normal", P, 120, 1.0, 4.4, {
		"is_contact": true,
		"range_px": 125.0,
		"recoil_percent": 0.25,
		"vfx_style": "burst",
		"accent_color": Color("#F2D2A4"),
		"description": "Charges recklessly with an armored headbutt; also deals 25% recoil damage.",
	})
	_reg("megahorn", "Megahorn", "Bug", P, 120, 0.85, 4.4, {
		"is_contact": true,
		"range_px": 120.0,
		"vfx_style": "slash",
		"accent_color": Color("#9AE63A"),
		"description": "Rams the target mercilessly with a massive, hardened horn.",
	})
	_reg("superpower", "Superpower", "Fighting", P, 120, 1.0, 4.4, {
		"is_contact": true,
		"range_px": 110.0,
		"self_stat_changes": { "atk": -1, "def": -1 },
		"vfx_style": "burst",
		"accent_color": Color("#FF5238"),
		"description": "Strikes with titanic force, lowering the user's Attack and Defense.",
	})
	_reg("focus_blast", "Focus Blast", "Fighting", S, 120, 0.70, 4.6, {
		"range_px": 215.0,
		"target_stat_changes": { "sp_def": -1 },
		"stat_change_chance": 0.10,
		"vfx_style": "projectile",
		"accent_color": Color("#FF9438"),
		"description": "Hurls a concentrated sphere of fighting spirit that may lower Sp. Def.",
	})
	_reg("acid_armor", "Acid Armor", "Poison", ST, 0, 0.0, 4.8, {
		"range_px": 0.0,
		"self_stat_changes": { "def": 2 },
		"vfx_style": "aura",
		"accent_color": Color("#B85CE8"),
		"description": "Liquefies cellular armor to sharply raise Defense by 2 stages.",
	})
	_reg("night_slash", "Night Slash", "Dark", P, 70, 1.0, 2.2, {
		"is_contact": true,
		"is_slicing": true,
		"crit_stage_bonus": 1,
		"range_px": 115.0,
		"vfx_style": "slash",
		"accent_color": Color("#6A4E94"),
		"description": "Slashes the target the instant an opening appears. High critical-hit ratio.",
	})
	_reg("acid_spray", "Acid Spray", "Poison", S, 40, 1.0, 2.0, {
		"range_px": 185.0,
		"target_stat_changes": { "sp_def": -2 },
		"stat_change_chance": 1.0,
		"vfx_style": "projectile",
		"accent_color": Color("#B45CE6"),
		"description": "Spits corrosive fluid that harshly lowers the target's Sp. Def by 2 stages.",
	})
	_reg("hyper_beam", "Hyper Beam", "Normal", S, 150, 0.90, 5.8, {
		"range_px": 235.0,
		"vfx_style": "beam",
		"accent_color": Color("#FFD868"),
		"description": "Unleashes an overwhelming beam of concentrated energy with a heavy cooldown.",
	})
	_reg("lava_plume", "Lava Plume", "Fire", S, 80, 1.0, 2.6, {
		"range_px": 190.0,
		"inflicts_status": BRN,
		"status_chance": 0.30,
		"vfx_style": "burst",
		"accent_color": Color("#FF5618"),
		"description": "Scorches everything around the user in scarlet magma. 30% chance to burn.",
	})
	_reg("acrobatics", "Acrobatics", "Flying", P, 85, 1.0, 2.4, {
		"is_contact": true,
		"range_px": 140.0,
		"vfx_style": "slash",
		"accent_color": Color("#88D4FF"),
		"description": "Nimbly dives and strikes the target with an acrobatic aerial sweep.",
	})
	_reg("ancient_power", "Ancient Power", "Rock", S, 60, 1.0, 3.0, {
		"range_px": 190.0,
		"self_stat_changes": { "atk": 1, "def": 1, "sp_atk": 1, "sp_def": 1, "spd": 1 },
		"stat_change_chance": 0.10,
		"vfx_style": "projectile",
		"accent_color": Color("#D4AF6A"),
		"description": "Hurls prehistoric stone energy; 10% chance to raise all stats.",
	})
	_reg("bulldoze", "Bulldoze", "Ground", P, 60, 1.0, 2.2, {
		"range_px": 175.0,
		"target_stat_changes": { "spd": -1 },
		"stat_change_chance": 1.0,
		"vfx_style": "burst",
		"accent_color": Color("#D2A452"),
		"description": "Stomps the ground to shake nearby foes and lower their Speed.",
	})
	_reg("crush_claw", "Crush Claw", "Normal", P, 75, 0.95, 2.3, {
		"is_contact": true,
		"range_px": 108.0,
		"target_stat_changes": { "def": -1 },
		"stat_change_chance": 0.50,
		"vfx_style": "slash",
		"accent_color": Color("#E6DCC4"),
		"description": "Rends the target with razor claws; 50% chance to lower Defense.",
	})
	_reg("gear_grind", "Gear Grind", "Steel", P, 50, 0.85, 2.6, {
		"is_contact": true,
		"range_px": 135.0,
		"is_multi_hit": true,
		"min_hits": 2,
		"max_hits": 2,
		"multi_hit_interval": 0.16,
		"vfx_style": "projectile",
		"accent_color": Color("#B8C8DC"),
		"description": "Hurls two interlocking steel gears that strike the target twice in a row.",
	})
	_reg("shift_gear", "Shift Gear", "Steel", ST, 0, 0.0, 5.4, {
		"range_px": 0.0,
		"self_stat_changes": { "atk": 1, "spd": 2 },
		"vfx_style": "aura",
		"accent_color": Color("#C4D4E6"),
		"description": "Rotates internal gears to raise Attack and sharply raise Speed by 2 stages.",
	})
	_reg("hammer_arm", "Hammer Arm", "Fighting", P, 100, 0.90, 3.4, {
		"is_contact": true,
		"range_px": 105.0,
		"self_stat_changes": { "spd": -1 },
		"vfx_style": "burst",
		"accent_color": Color("#E4543E"),
		"description": "Swings down a heavy fist with crushing force, lowering the user's Speed.",
	})
	_reg("head_smash", "Head Smash", "Rock", P, 150, 0.80, 5.2, {
		"is_contact": true,
		"range_px": 130.0,
		"recoil_percent": 0.40,
		"vfx_style": "burst",
		"accent_color": Color("#D8B86A"),
		"description": "Delivers a life-risking volcanic headbutt with catastrophic power and heavy recoil.",
	})
	_reg("headbutt", "Headbutt", "Normal", P, 70, 1.0, 2.2, {
		"is_contact": true,
		"range_px": 105.0,
		"flinch_chance": 0.30,
		"flinch_duration": 0.55,
		"vfx_style": "burst",
		"accent_color": Color("#E8E4D2"),
		"description": "Sticks out its head and charges straight in. 30% chance to flinch.",
	})
	_reg("ice_punch", "Ice Punch", "Ice", P, 75, 1.0, 2.2, {
		"is_contact": true,
		"range_px": 102.0,
		"inflicts_status": FRZ,
		"status_chance": 0.10,
		"vfx_style": "burst",
		"accent_color": Color("#7EE8FF"),
		"description": "Punches with an icy fist that may freeze the target solid.",
	})
	_reg("thunder_punch", "Thunder Punch", "Electric", P, 75, 1.0, 2.2, {
		"is_contact": true,
		"range_px": 102.0,
		"inflicts_status": PAR,
		"status_chance": 0.10,
		"vfx_style": "burst",
		"accent_color": Color("#FFE44A"),
		"description": "Punches with an electrified fist that may paralyze the target.",
	})
	_reg("thunder_fang", "Thunder Fang", "Electric", P, 65, 0.95, 2.2, {
		"is_contact": true,
		"range_px": 105.0,
		"inflicts_status": PAR,
		"status_chance": 0.10,
		"flinch_chance": 0.10,
		"flinch_duration": 0.50,
		"vfx_style": "burst",
		"accent_color": Color("#FFE852"),
		"description": "Bites down with electrified fangs. May paralyze or cause flinching.",
	})
	_reg("rock_tomb", "Rock Tomb", "Rock", P, 60, 0.95, 2.2, {
		"range_px": 175.0,
		"target_stat_changes": { "spd": -1 },
		"stat_change_chance": 1.0,
		"vfx_style": "projectile",
		"accent_color": Color("#C6A868"),
		"description": "Buries the target in falling boulders, lowering its Speed.",
	})
	_reg("take_down", "Take Down", "Normal", P, 90, 0.85, 2.6, {
		"is_contact": true,
		"range_px": 122.0,
		"recoil_percent": 0.25,
		"vfx_style": "burst",
		"accent_color": Color("#EAE4D6"),
		"description": "A reckless full-body charge that also deals recoil damage to the user.",
	})
	_reg("tri_attack", "Tri Attack", "Normal", S, 80, 1.0, 2.6, {
		"range_px": 205.0,
		"inflicts_status": PAR,
		"status_chance": 0.20,
		"vfx_style": "beam",
		"accent_color": Color("#FFD67A"),
		"description": "Fires a tri-elemental beam of fire, ice, and lightning that may inflict status.",
	})
	_reg("hydro_pulse", "Hydro Pulse", "Water", S, 85, 1.0, 2.5, {
		"range_px": 205.0,
		"vfx_style": "beam",
		"accent_color": Color("#3CC4FF"),
		"description": "Blasts a pressurized ring of surging tidal water at the target.",
	})
	# --- Canonical Legendary, Mythical & Iconic Pokemon Signature Moves (50 Moves) ---
	var PSN := ArenaBattler.StatusCondition.POISON
	_reg("sacred_fire", "Sacred Fire", "Fire", P, 100, 0.95, 4.8, {
		"range_px": 210.0,
		"inflicts_status": BRN,
		"status_chance": 0.50,
		"pb_cooldown_override": 5.0,
		"vfx_style": "burst",
		"accent_color": Color("#FF5A24"),
		"description": "Razes the target with mystical golden-crimson flames; 50% chance to inflict Burn.",
	})
	_reg("thunder_cage", "Thunder Cage", "Electric", S, 80, 0.90, 4.4, {
		"range_px": 215.0,
		"traps_target": true,
		"pb_cooldown_override": 4.6,
		"vfx_style": "burst",
		"accent_color": Color("#FFE838"),
		"description": "Traps the foe inside a crackling hexagonal cage of high-voltage lightning.",
	})
	_reg("dragon_energy", "Dragon Energy", "Dragon", S, 150, 1.0, 5.8, {
		"range_px": 235.0,
		"pb_cooldown_override": 6.0,
		"vfx_style": "beam",
		"accent_color": Color("#FF3864"),
		"description": "Converts primordial draconic life force into a catastrophic crimson breath wave.",
	})
	_reg("v_create", "V-create", "Fire", P, 180, 0.95, 6.2, {
		"is_contact": true,
		"range_px": 165.0,
		"self_stat_changes": { "def": -1, "sp_def": -1, "spd": -1 },
		"pb_cooldown_override": 6.4,
		"vfx_style": "lunge",
		"accent_color": Color("#FF5218"),
		"description": "Ignites a blazing V-shaped flame crest and slams down with devastating power.",
	})
	_reg("searing_shot", "Searing Shot", "Fire", S, 100, 1.0, 4.6, {
		"range_px": 215.0,
		"inflicts_status": BRN,
		"status_chance": 0.30,
		"pb_cooldown_override": 4.8,
		"vfx_style": "burst",
		"accent_color": Color("#FF6A28"),
		"description": "Unleashes an inferno of scarlet fireballs around the arena; 30% chance to burn.",
	})
	_reg("fusion_flare", "Fusion Flare", "Fire", S, 100, 1.0, 4.8, {
		"range_px": 225.0,
		"pb_cooldown_override": 5.0,
		"vfx_style": "burst",
		"accent_color": Color("#FF7830"),
		"description": "Drops a miniature blazing sun forged of Reshiram's incandescent truth flames.",
	})
	_reg("fusion_bolt", "Fusion Bolt", "Electric", P, 100, 1.0, 4.8, {
		"range_px": 215.0,
		"pb_cooldown_override": 5.0,
		"vfx_style": "lunge",
		"accent_color": Color("#54E4FF"),
		"description": "Crashes down as a towering thunderbolt supercharged with Zekrom's cobalt lightning.",
	})
	_reg("secret_sword", "Secret Sword", "Fighting", S, 85, 1.0, 4.0, {
		"range_px": 185.0,
		"is_slicing": true,
		"pb_cooldown_override": 4.2,
		"vfx_style": "slash",
		"accent_color": Color("#58E4FF"),
		"description": "Slices the foe with a luminous azure horn-blade that strikes physical Defense.",
	})
	_reg("techno_blast", "Techno Blast", "Normal", S, 120, 1.0, 5.2, {
		"range_px": 230.0,
		"pb_cooldown_override": 5.4,
		"vfx_style": "beam",
		"accent_color": Color("#A878FF"),
		"description": "Fires an ancient high-energy laser cannon calibrated to the user's equipped Drive.",
	})
	_reg("diamond_storm", "Diamond Storm", "Rock", P, 100, 0.95, 4.8, {
		"range_px": 205.0,
		"self_stat_changes": { "def": 2 },
		"stat_change_chance": 0.50,
		"pb_cooldown_override": 5.0,
		"vfx_style": "burst",
		"accent_color": Color("#FF9EE8"),
		"description": "Whips up a glittering storm of razor diamonds; 50% chance to sharply raise Defense.",
	})
	_reg("steam_eruption", "Steam Eruption", "Water", S, 110, 0.95, 5.0, {
		"range_px": 220.0,
		"inflicts_status": BRN,
		"status_chance": 0.30,
		"pb_cooldown_override": 5.2,
		"vfx_style": "beam",
		"accent_color": Color("#7CE4FF"),
		"description": "Immerses the target in superheated volcanic steam; 30% chance to inflict Burn.",
	})
	_reg("hyperspace_hole", "Hyperspace Hole", "Psychic", S, 80, 1.0, 4.2, {
		"range_px": 215.0,
		"cant_be_dodged": true,
		"ignores_evasion": true,
		"bypasses_protect": true,
		"bypasses_substitute": true,
		"pb_cooldown_override": 4.4,
		"vfx_style": "slash",
		"accent_color": Color("#D46BFF"),
		"description": "Warps right beside the target through a golden ring portal, bypassing defenses.",
	})
	_reg("multi_attack", "Multi-Attack", "Normal", P, 120, 1.0, 5.0, {
		"is_contact": true,
		"range_px": 155.0,
		"pb_cooldown_override": 5.2,
		"vfx_style": "lunge",
		"accent_color": Color("#7EE8FF"),
		"description": "Cloaks itself in pure RKS energy and unleashes a prismatic multi-strike barrage.",
	})
	_reg("prismatic_laser", "Prismatic Laser", "Psychic", S, 160, 1.0, 6.4, {
		"range_px": 240.0,
		"pb_cooldown_override": 6.6,
		"vfx_style": "beam",
		"accent_color": Color("#FF74E8"),
		"description": "Focuses blinding multi-spectrum prism beams into a devastating celestial laser.",
	})
	_reg("fleur_cannon", "Fleur Cannon", "Fairy", S, 130, 0.90, 5.6, {
		"range_px": 230.0,
		"self_stat_changes": { "sp_atk": -2 },
		"pb_cooldown_override": 5.8,
		"vfx_style": "beam",
		"accent_color": Color("#FF94DA"),
		"description": "Fires a radiant floral starlight cannon that harshly lowers the user's Sp. Atk.",
	})
	_reg("spectral_thief", "Spectral Thief", "Ghost", P, 90, 1.0, 4.4, {
		"is_contact": true,
		"range_px": 165.0,
		"bypasses_substitute": true,
		"pb_cooldown_override": 4.6,
		"vfx_style": "lunge",
		"accent_color": Color("#8A5CFF"),
		"description": "Slips into the target's shadow and strikes from beneath, stealing stat boosts.",
	})
	_reg("plasma_fists", "Plasma Fists", "Electric", P, 100, 1.0, 4.6, {
		"is_contact": true,
		"range_px": 150.0,
		"pb_cooldown_override": 4.8,
		"vfx_style": "burst",
		"accent_color": Color("#54F0FF"),
		"description": "Strikes with supercharged plasma fists that ionize the surrounding battlefield.",
	})
	_reg("double_iron_bash", "Double Iron Bash", "Steel", P, 60, 1.0, 4.4, {
		"is_contact": true,
		"range_px": 135.0,
		"is_multi_hit": true,
		"min_hits": 2,
		"max_hits": 2,
		"multi_hit_interval": 0.18,
		"flinch_chance": 0.30,
		"flinch_duration": 0.55,
		"pb_cooldown_override": 4.6,
		"vfx_style": "burst",
		"accent_color": Color("#C4D8F0"),
		"description": "Spins its colossal hexagonal torso to smash the foe twice; 30% chance to flinch.",
	})
	_reg("dynamax_cannon", "Dynamax Cannon", "Dragon", S, 100, 1.0, 4.8, {
		"range_px": 235.0,
		"pb_cooldown_override": 5.0,
		"vfx_style": "beam",
		"accent_color": Color("#FF46B8"),
		"description": "Unleashes a concentrated magenta-crimson beam straight from Eternatus's core.",
	})
	_reg("wicked_blow", "Wicked Blow", "Dark", P, 75, 1.0, 4.2, {
		"is_contact": true,
		"range_px": 150.0,
		"crit_stage_bonus": 3,
		"pb_cooldown_override": 4.4,
		"vfx_style": "lunge",
		"accent_color": Color("#B83258"),
		"description": "Delivers a mastered Single Strike fist of dark aura that always lands a critical hit.",
	})
	_reg("surging_strikes", "Surging Strikes", "Water", P, 25, 1.0, 4.2, {
		"is_contact": true,
		"range_px": 150.0,
		"is_multi_hit": true,
		"min_hits": 3,
		"max_hits": 3,
		"multi_hit_interval": 0.14,
		"crit_stage_bonus": 3,
		"pb_cooldown_override": 4.4,
		"vfx_style": "lunge",
		"accent_color": Color("#38B8FF"),
		"description": "Executes three flowing Rapid Strike tidal blows that always land critical hits.",
	})
	_reg("jungle_healing", "Jungle Healing", "Grass", ST, 0, 0.0, 6.2, {
		"range_px": 0.0,
		"heal_percent": 0.30,
		"cures_party_status": true,
		"pb_cooldown_override": 6.4,
		"vfx_style": "aura",
		"accent_color": Color("#58F088"),
		"description": "Envelops itself in emerald jungle vines, restoring HP and curing status conditions.",
	})
	_reg("ruination", "Ruination", "Dark", S, 100, 0.90, 5.0, {
		"range_px": 215.0,
		"pb_cooldown_override": 5.2,
		"vfx_style": "burst",
		"accent_color": Color("#A848FF"),
		"description": "Summons a ruinous calamity from cursed treasures that cleaves the foe's vitality.",
	})
	_reg("psyblade", "Psyblade", "Psychic", P, 80, 1.0, 4.0, {
		"is_contact": true,
		"is_slicing": true,
		"range_px": 160.0,
		"pb_cooldown_override": 4.2,
		"vfx_style": "slash",
		"accent_color": Color("#FF64C8"),
		"description": "Tears through the target with shimmering holographic plasma leaf-blades.",
	})
	_reg("mighty_cleave", "Mighty Cleave", "Rock", P, 95, 1.0, 4.4, {
		"is_contact": true,
		"is_slicing": true,
		"bypasses_protect": true,
		"bypasses_substitute": true,
		"clears_screens": true,
		"range_px": 160.0,
		"pb_cooldown_override": 4.6,
		"vfx_style": "slash",
		"accent_color": Color("#70F4FF"),
		"description": "Cleaves straight through Protect and barriers with blazing cyan-crystal horns.",
	})
	_reg("tachyon_cutter", "Tachyon Cutter", "Steel", S, 50, 1.0, 4.2, {
		"range_px": 220.0,
		"is_multi_hit": true,
		"min_hits": 2,
		"max_hits": 2,
		"multi_hit_interval": 0.16,
		"cant_be_dodged": true,
		"ignores_evasion": true,
		"pb_cooldown_override": 4.4,
		"vfx_style": "slash",
		"accent_color": Color("#64D8FF"),
		"description": "Fires twin unavoidable tachyon particle blades that slice twice in rapid succession.",
	})
	_reg("ivy_cudgel", "Ivy Cudgel", "Grass", P, 100, 1.0, 4.4, {
		"range_px": 165.0,
		"crit_stage_bonus": 1,
		"pb_cooldown_override": 4.6,
		"vfx_style": "burst",
		"accent_color": Color("#54E878"),
		"description": "Strikes with an ivy-wrapped festival cudgel infused with mask power. High crit ratio.",
	})
	_reg("malignant_chain", "Malignant Chain", "Poison", S, 100, 1.0, 4.8, {
		"range_px": 215.0,
		"inflicts_status": PSN,
		"status_chance": 0.50,
		"pb_cooldown_override": 5.0,
		"vfx_style": "burst",
		"accent_color": Color("#C458FF"),
		"description": "Binds the target in toxic amethyst chains; 50% chance to badly poison.",
	})
	_reg("bleakwind_storm", "Bleakwind Storm", "Flying", S, 100, 0.80, 4.8, {
		"range_px": 220.0,
		"target_stat_changes": { "spd": -1 },
		"stat_change_chance": 0.30,
		"pb_cooldown_override": 5.0,
		"vfx_style": "burst",
		"accent_color": Color("#88E8FF"),
		"description": "Engulfs foes in a frigid tempest whirlwind that may lower Speed.",
	})
	_reg("wildbolt_storm", "Wildbolt Storm", "Electric", S, 100, 0.80, 4.8, {
		"range_px": 220.0,
		"inflicts_status": PAR,
		"status_chance": 0.20,
		"pb_cooldown_override": 5.0,
		"vfx_style": "burst",
		"accent_color": Color("#FFE644"),
		"description": "Calls down an untamed storm of thunderbolts that may paralyze targets.",
	})
	_reg("sandsear_storm", "Sandsear Storm", "Ground", S, 100, 0.80, 4.8, {
		"range_px": 220.0,
		"inflicts_status": BRN,
		"status_chance": 0.20,
		"pb_cooldown_override": 5.0,
		"vfx_style": "burst",
		"accent_color": Color("#F0A442"),
		"description": "Sweeps the arena in blistering volcanic sandstorms that may burn targets.",
	})
	_reg("springtide_storm", "Springtide Storm", "Fairy", S, 100, 0.80, 4.8, {
		"range_px": 220.0,
		"target_stat_changes": { "atk": -1 },
		"stat_change_chance": 0.30,
		"pb_cooldown_override": 5.0,
		"vfx_style": "burst",
		"accent_color": Color("#FF94DC"),
		"description": "Wraps foes in a swirling tempest of love and spring winds that may lower Attack.",
	})
	_reg("mist_ball", "Mist Ball", "Psychic", S, 95, 1.0, 4.4, {
		"range_px": 220.0,
		"target_stat_changes": { "sp_atk": -1 },
		"stat_change_chance": 0.50,
		"pb_cooldown_override": 4.6,
		"vfx_style": "projectile",
		"accent_color": Color("#FF9CE8"),
		"description": "Hurls a shimmering sphere of psychic mist; 50% chance to lower Sp. Atk.",
	})
	_reg("luster_purge", "Luster Purge", "Psychic", S, 95, 1.0, 4.4, {
		"range_px": 225.0,
		"target_stat_changes": { "sp_def": -1 },
		"stat_change_chance": 0.50,
		"pb_cooldown_override": 4.6,
		"vfx_style": "beam",
		"accent_color": Color("#A4F0FF"),
		"description": "Blasts a blinding flash of radiant cerulean light; 50% chance to lower Sp. Def.",
	})
	_reg("magma_storm", "Magma Storm", "Fire", S, 100, 0.75, 4.8, {
		"range_px": 215.0,
		"traps_target": true,
		"inflicts_status": BRN,
		"status_chance": 0.20,
		"pb_cooldown_override": 5.0,
		"vfx_style": "burst",
		"accent_color": Color("#FF4C18"),
		"description": "Traps the target inside a raging vortex of molten volcanic magma.",
	})
	_reg("lunar_dance", "Lunar Dance", "Psychic", ST, 0, 0.0, 7.0, {
		"range_px": 0.0,
		"heal_percent": 0.50,
		"cures_party_status": true,
		"pb_cooldown_override": 7.0,
		"vfx_style": "aura",
		"accent_color": Color("#FFD6F8"),
		"description": "Bathes the user in silvery crescent moonlight, restoring vitality and curing status.",
	})
	_reg("tail_glow", "Tail Glow", "Bug", ST, 0, 0.0, 6.2, {
		"range_px": 0.0,
		"self_stat_changes": { "sp_atk": 3 },
		"pb_cooldown_override": 6.4,
		"vfx_style": "aura",
		"accent_color": Color("#A8FF64"),
		"description": "Stares at a dazzling bioluminescent glow, drastically boosting Sp. Atk by 3 stages.",
	})
	_reg("heart_swap", "Heart Swap", "Psychic", ST, 0, 0.0, 5.8, {
		"range_px": 210.0,
		"self_stat_changes": { "sp_atk": 1, "sp_def": 1 },
		"pb_cooldown_override": 6.0,
		"vfx_style": "aura",
		"accent_color": Color("#FF88D4"),
		"description": "Harmonizes psychic waves with the foe, shifting resonance and bolstering defenses.",
	})
	_reg("thousand_waves", "Thousand Waves", "Ground", P, 90, 1.0, 4.6, {
		"range_px": 210.0,
		"traps_target": true,
		"pb_cooldown_override": 4.8,
		"vfx_style": "burst",
		"accent_color": Color("#48E488"),
		"description": "Crawls emerald tectonic waves across the ground, trapping foes in place.",
	})
	_reg("lands_wrath", "Land's Wrath", "Ground", P, 90, 1.0, 4.6, {
		"range_px": 210.0,
		"pb_cooldown_override": 4.8,
		"vfx_style": "burst",
		"accent_color": Color("#62E87A"),
		"description": "Gathers the energy of the earth and erupts hexagonal tectonic ridges across the field.",
	})
	# --- Iconic Non-Legendary & Starter Signature Moves (10 Moves) ---
	_reg("volt_tackle", "Volt Tackle", "Electric", P, 120, 1.0, 4.6, {
		"is_contact": true,
		"range_px": 165.0,
		"recoil_percent": 0.30,
		"inflicts_status": PAR,
		"status_chance": 0.10,
		"pb_cooldown_override": 4.8,
		"vfx_style": "lunge",
		"accent_color": Color("#FFEE38"),
		"description": "Cloaks itself in blinding golden thunder and charges like a meteor; causes recoil.",
	})
	_reg("blast_burn", "Blast Burn", "Fire", S, 150, 0.90, 5.8, {
		"range_px": 230.0,
		"pb_cooldown_override": 6.0,
		"vfx_style": "burst",
		"accent_color": Color("#FF4618"),
		"description": "Razes the target with an apocalyptic volcanic firestorm with a heavy recharge.",
	})
	_reg("frenzy_plant", "Frenzy Plant", "Grass", S, 150, 0.90, 5.8, {
		"range_px": 230.0,
		"pb_cooldown_override": 6.0,
		"vfx_style": "burst",
		"accent_color": Color("#3CE462"),
		"description": "Summons colossal thorny emerald roots from the earth with a heavy recharge.",
	})
	_reg("hydro_cannon", "Hydro Cannon", "Water", S, 150, 0.90, 5.8, {
		"range_px": 235.0,
		"pb_cooldown_override": 6.0,
		"vfx_style": "beam",
		"accent_color": Color("#28A8FF"),
		"description": "Fires an overwhelming twin-jet abyssal hydro cannon with a heavy recharge.",
	})
	_reg("muddy_water", "Muddy Water", "Water", S, 90, 0.85, 3.8, {
		"range_px": 205.0,
		"vfx_style": "burst",
		"accent_color": Color("#5494B8"),
		"description": "Sweeps nearby foes in a surging murky tidal wave around the user.",
	})
	_reg("night_daze", "Night Daze", "Dark", S, 85, 0.95, 4.2, {
		"range_px": 215.0,
		"pb_cooldown_override": 4.4,
		"vfx_style": "burst",
		"accent_color": Color("#A834D8"),
		"description": "Releases a pitch-black illusion shockwave that engulfs the arena in shadow.",
	})
	_reg("bonemerang", "Bonemerang", "Ground", P, 50, 0.90, 3.2, {
		"range_px": 195.0,
		"is_multi_hit": true,
		"min_hits": 2,
		"max_hits": 2,
		"multi_hit_interval": 0.22,
		"vfx_style": "projectile",
		"accent_color": Color("#F0DCAA"),
		"description": "Hurls a spinning fossil boomerang that strikes the foe going out and coming back.",
	})
	_reg("crabhammer", "Crabhammer", "Water", P, 100, 0.90, 3.8, {
		"is_contact": true,
		"range_px": 125.0,
		"crit_stage_bonus": 1,
		"vfx_style": "slash",
		"accent_color": Color("#46B8FF"),
		"description": "Hammers the target with a titanic pressurized pincer smash. High crit ratio.",
	})
	_reg("sheer_cold", "Sheer Cold", "Ice", S, 130, 0.70, 5.8, {
		"range_px": 220.0,
		"inflicts_status": FRZ,
		"status_chance": 0.30,
		"pb_cooldown_override": 6.0,
		"vfx_style": "burst",
		"accent_color": Color("#7CF4FF"),
		"description": "Plunges the battlefield to absolute zero in a shattering glacial blast.",
	})
	_reg("giga_impact", "Giga Impact", "Normal", P, 150, 0.90, 5.8, {
		"is_contact": true,
		"range_px": 165.0,
		"pb_cooldown_override": 6.0,
		"vfx_style": "lunge",
		"accent_color": Color("#FFD668"),
		"description": "Charges at full titanic force into a shockwave slam with a heavy recharge.",
	})
	# --- 12 Elemental Regi Titan Signature Moves ---
	_reg("pyre_reactor", "Pyre Reactor", "Fire", S, 130, 0.95, 5.4, {
		"range_px": 225.0,
		"inflicts_status": BRN,
		"status_chance": 0.30,
		"pb_cooldown_override": 5.6,
		"vfx_style": "burst",
		"accent_color": Color("#FF5A18"),
		"description": "Unleashes superheated molten energy from seven volcanic Braille seals; 30% chance to burn.",
	})
	_reg("abyssal_deluge", "Abyssal Deluge", "Water", S, 120, 0.95, 5.0, {
		"range_px": 225.0,
		"traps_target": true,
		"pb_cooldown_override": 5.2,
		"vfx_style": "beam",
		"accent_color": Color("#38C8FF"),
		"description": "Crushes the foe under pressurized abyssal ocean currents that trap the target in a vortex.",
	})
	_reg("verdant_monolith", "Verdant Monolith", "Grass", S, 110, 1.0, 4.8, {
		"range_px": 215.0,
		"drain_percent": 0.50,
		"pb_cooldown_override": 5.0,
		"vfx_style": "burst",
		"accent_color": Color("#4AE868"),
		"description": "Summons living jade-vine monoliths around the foe, restoring 50% of damage dealt.",
	})
	_reg("titan_breaker", "Titan Breaker", "Fighting", P, 130, 0.95, 5.4, {
		"is_contact": true,
		"clears_screens": true,
		"range_px": 155.0,
		"pb_cooldown_override": 5.6,
		"vfx_style": "lunge",
		"accent_color": Color("#E83C28"),
		"description": "Shatters barriers and terrain with a monumental boulder-gauntlet strike.",
	})
	_reg("venom_crucible", "Venom Crucible", "Poison", S, 110, 1.0, 4.8, {
		"range_px": 215.0,
		"inflicts_status": PSN,
		"status_chance": 0.50,
		"pb_cooldown_override": 5.0,
		"vfx_style": "burst",
		"accent_color": Color("#9E3CE8"),
		"description": "Submerges the arena in boiling alchemical venom; 50% chance to poison.",
	})
	_reg("fault_line", "Fault Line", "Ground", P, 120, 0.95, 5.2, {
		"range_px": 215.0,
		"target_stat_changes": { "def": -1 },
		"stat_change_chance": 0.30,
		"pb_cooldown_override": 5.4,
		"vfx_style": "burst",
		"accent_color": Color("#D8963C"),
		"description": "Splits the bedrock beneath the battlefield along ancient tectonic fault lines.",
	})
	_reg("cyclone_seal", "Cyclone Seal", "Flying", S, 115, 0.95, 4.8, {
		"range_px": 225.0,
		"target_stat_changes": { "spd": -1 },
		"stat_change_chance": 0.50,
		"pb_cooldown_override": 5.0,
		"vfx_style": "beam",
		"accent_color": Color("#7EE8FF"),
		"description": "Fires a howling four-turbine tempest spiral; 50% chance to lower target Speed.",
	})
	_reg("astral_glyph", "Astral Glyph", "Psychic", S, 125, 1.0, 5.4, {
		"range_px": 230.0,
		"ignores_evasion": true,
		"pb_cooldown_override": 5.6,
		"vfx_style": "beam",
		"accent_color": Color("#E064FF"),
		"description": "Aligns seven orbiting telekinetic astrolabe runes into an inescapable starlight blast.",
	})
	_reg("amber_swarm", "Amber Swarm", "Bug", P, 110, 1.0, 4.8, {
		"is_contact": true,
		"is_slicing": true,
		"crit_stage_bonus": 1,
		"range_px": 165.0,
		"pb_cooldown_override": 5.0,
		"vfx_style": "slash",
		"accent_color": Color("#A8E838"),
		"description": "Carves through foes with fossil-amber scythes and a razor hive barrage. High crit ratio.",
	})
	_reg("tomb_requiem", "Tomb Requiem", "Ghost", S, 115, 1.0, 5.0, {
		"range_px": 220.0,
		"bypasses_substitute": true,
		"pb_cooldown_override": 5.2,
		"vfx_style": "burst",
		"accent_color": Color("#54E4FF"),
		"description": "Channels cerulean lantern spirit flames through shattered stone seals, bypassing Substitute.",
	})
	_reg("eclipse_grasp", "Eclipse Grasp", "Dark", P, 115, 1.0, 5.0, {
		"is_contact": true,
		"crit_stage_bonus": 1,
		"range_px": 165.0,
		"pb_cooldown_override": 5.2,
		"vfx_style": "slash",
		"accent_color": Color("#C82854"),
		"description": "Crushes the target inside orbiting obsidian void-rings. High critical-hit ratio.",
	})
	_reg("prism_benediction", "Prism Benediction", "Fairy", S, 120, 1.0, 5.2, {
		"range_px": 225.0,
		"self_stat_changes": { "sp_atk": 1 },
		"stat_change_chance": 0.30,
		"pb_cooldown_override": 5.4,
		"vfx_style": "beam",
		"accent_color": Color("#FF98DC"),
		"description": "Refracts harmonic moonlit prism rays across the arena; 30% chance to raise Sp. Atk.",
	})

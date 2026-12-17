class_name AbilityManager
extends RefCounted

## Hook-Driven Competitive, Infinite Fusion & Paleo-Tech Ability Engine (res://battle/ability_manager.gd).
## Data-driven registry + decoupled lifecycle hooks:
##   - on_switch_in(battler)
##   - on_switch_out(battler)
##   - on_before_hit(attacker, defender, move_data, hit_ctx)
##   - on_after_hit(attacker, defender, move_data, damage_dealt)
##   - on_cooldown_tick(battler, delta, is_moving)
##   - on_faint(fainted_battler, killer)
##   - on_weather_tick(battler, weather)
##   - get_speed_and_cooldown_modifiers(battler, move_data)

const WEATHER_SPEED_BONUS: float = 1.35 # +35% move speed & cooldown recovery in matching weather
const SPEED_BOOST_INTERVAL: float = 6.0
const TECTONIC_MOMENTUM_CHARGE_TIME: float = 2.0

const ABILITIES: Dictionary = {
	# --- 1. Weather & Terrain Setters ---
	"drought": {
		"name": "Drought", "category": "weather_setter",
		"weather": GameState.Weather.SUN, "rock_item": "heat_rock",
		"callout": "DROUGHT: HARSH SUN!", "color": Color(1.0, 0.70, 0.22),
	},
	"drizzle": {
		"name": "Drizzle", "category": "weather_setter",
		"weather": GameState.Weather.RAIN, "rock_item": "damp_rock",
		"callout": "DRIZZLE: HEAVY RAIN!", "color": Color(0.35, 0.74, 1.0),
	},
	"sand_stream": {
		"name": "Sand Stream", "category": "weather_setter",
		"weather": GameState.Weather.SANDSTORM, "rock_item": "smooth_rock",
		"callout": "SAND STREAM!", "color": Color(0.88, 0.75, 0.44),
	},
	"snow_warning": {
		"name": "Snow Warning", "category": "weather_setter",
		"weather": GameState.Weather.SNOW, "rock_item": "icy_rock",
		"callout": "SNOW WARNING: SNOWSCAPE!", "color": Color(0.72, 0.94, 1.0),
	},
	"electric_surge": {
		"name": "Electric Surge", "category": "terrain_setter",
		"terrain": GameState.Terrain.ELECTRIC,
		"callout": "ELECTRIC SURGE!", "color": Color(1.0, 0.90, 0.25),
	},
	"grassy_surge": {
		"name": "Grassy Surge", "category": "terrain_setter",
		"terrain": GameState.Terrain.GRASSY,
		"callout": "GRASSY SURGE!", "color": Color(0.38, 0.92, 0.45),
	},
	"psychic_surge": {
		"name": "Psychic Surge", "category": "terrain_setter",
		"terrain": GameState.Terrain.PSYCHIC,
		"callout": "PSYCHIC SURGE!", "color": Color(0.95, 0.42, 0.82),
	},
	"misty_surge": {
		"name": "Misty Surge", "category": "terrain_setter",
		"terrain": GameState.Terrain.MISTY,
		"callout": "MISTY SURGE!", "color": Color(0.98, 0.72, 0.90),
	},

	# --- Weather Speed / Cooldown Abusers (+35%) & Weather Recovery ---
	"swift_swim":  { "name": "Swift Swim",  "category": "weather_speed", "weather": GameState.Weather.RAIN,      "mult": WEATHER_SPEED_BONUS },
	"chlorophyll": { "name": "Chlorophyll", "category": "weather_speed", "weather": GameState.Weather.SUN,       "mult": WEATHER_SPEED_BONUS },
	"sand_rush":   { "name": "Sand Rush",   "category": "weather_speed", "weather": GameState.Weather.SANDSTORM, "mult": WEATHER_SPEED_BONUS, "sand_immune": true },
	"slush_rush":  { "name": "Slush Rush",  "category": "weather_speed", "weather": GameState.Weather.SNOW,      "mult": WEATHER_SPEED_BONUS },
	"rain_dish":   { "name": "Rain Dish",   "category": "weather_heal",  "weather": GameState.Weather.RAIN,      "heal_ratio": 0.0625, "callout": "RAIN DISH" },

	# --- 2. Immunity & Absorption ---
	"levitate":      { "name": "Levitate",      "category": "immunity", "immune_type": "ground",   "ungrounded": true, "callout": "LEVITATE!" },
	"flash_fire":    { "name": "Flash Fire",    "category": "absorb",   "immune_type": "fire",     "boost_type": "fire", "boost_mult": 1.5, "callout": "FLASH FIRE BOOST!" },
	"water_absorb":  { "name": "Water Absorb",  "category": "absorb",   "immune_type": "water",    "heal_ratio": 0.25, "callout": "WATER ABSORB!" },
	"volt_absorb":   { "name": "Volt Absorb",   "category": "absorb",   "immune_type": "electric", "heal_ratio": 0.25, "callout": "VOLT ABSORB!" },
	"earth_eater":   { "name": "Earth Eater",   "category": "absorb",   "immune_type": "ground",   "heal_ratio": 0.25, "callout": "EARTH EATER!" },
	"lightning_rod": { "name": "Lightning Rod", "category": "absorb",   "immune_type": "electric", "boost_stat": "sp_atk", "boost_delta": 1, "callout": "LIGHTNING ROD!" },
	"storm_drain":   { "name": "Storm Drain",   "category": "absorb",   "immune_type": "water",    "boost_stat": "sp_atk", "boost_delta": 1, "callout": "STORM DRAIN!" },
	"sap_sipper":    { "name": "Sap Sipper",    "category": "absorb",   "immune_type": "grass",    "boost_stat": "atk",    "boost_delta": 1, "callout": "SAP SIPPER!" },

	# --- 3. Offensive Multipliers & Modifiers ---
	"intimidate":  { "name": "Intimidate",  "category": "switch_debuff", "stat": "atk", "delta": -1 },
	"huge_power":  { "name": "Huge Power",  "category": "offense", "phys_atk_mult": 2.0 },
	"pure_power":  { "name": "Pure Power",  "category": "offense", "phys_atk_mult": 2.0 },
	"technician":  { "name": "Technician",  "category": "offense", "low_bp_threshold": 60, "low_bp_mult": 1.5 },
	"adaptability":{ "name": "Adaptability","category": "offense", "stab_mult": 2.0 },
	"sheer_force": { "name": "Sheer Force", "category": "offense", "secondary_power_mult": 1.3, "strips_secondaries": true },
	"tough_claws": { "name": "Tough Claws", "category": "offense", "contact_mult": 1.3 },
	"moxie":       { "name": "Moxie",       "category": "on_ko",   "ko_stat": "atk", "ko_delta": 1, "callout": "MOXIE ATK +1!" },
	"beast_boost": { "name": "Beast Boost", "category": "on_ko",   "ko_highest_stat": true, "ko_delta": 1, "callout": "BEAST BOOST!" },
	"skill_link":  { "name": "Skill Link",  "category": "offense", "max_multi_hit": true },
	"no_guard":    { "name": "No Guard",    "category": "offense", "always_hit": true },
	"protean":     { "name": "Protean",     "category": "type_shift", "shift_on_cast": true, "callout": "PROTEAN!" },
	"libero":      { "name": "Libero",      "category": "type_shift", "shift_on_cast": true, "callout": "LIBERO!" },
	"mold_breaker":{ "name": "Mold Breaker","category": "offense", "ignores_defender_ability": true },
	"sniper":      { "name": "Sniper",      "category": "offense", "crit_mult": 2.25 },
	"infiltrator": { "name": "Infiltrator", "category": "offense", "bypasses_sub_and_screens": true },
	"blaze":       { "name": "Blaze",       "category": "pinch", "pinch_type": "fire",  "pinch_mult": 1.5 },
	"torrent":     { "name": "Torrent",     "category": "pinch", "pinch_type": "water", "pinch_mult": 1.5 },
	"overgrow":    { "name": "Overgrow",    "category": "pinch", "pinch_type": "grass", "pinch_mult": 1.5 },

	# --- 4. Defensive & Utility ---
	"sturdy":       { "name": "Sturdy",       "category": "defense", "survive_full_hp": true },
	"multiscale":   { "name": "Multiscale",   "category": "defense", "full_hp_dmg_mult": 0.5, "callout": "MULTISCALE!" },
	"magic_guard":  { "name": "Magic Guard",  "category": "defense", "indirect_immune": true },
	"magic_bounce": { "name": "Magic Bounce", "category": "defense", "reflects_status_and_hazards": true, "callout": "MAGIC BOUNCE!" },
	"regenerator":  { "name": "Regenerator",  "category": "switch_out", "switch_out_heal_ratio": 0.30, "callout": "REGENERATOR!" },
	"unaware":      { "name": "Unaware",      "category": "defense", "ignores_enemy_stages": true },
	"prankster":    { "name": "Prankster",    "category": "utility", "status_cooldown_mult": 0.60, "status_priority_bonus": 1 },
	"speed_boost":  { "name": "Speed Boost",  "category": "tick",    "speed_boost_interval": SPEED_BOOST_INTERVAL },
	"disguise":     { "name": "Disguise",     "category": "defense", "blocks_first_hit": true, "callout": "DISGUISE BUSTED!" },
	"rough_skin":   { "name": "Rough Skin",   "category": "contact_chip", "contact_chip_ratio": 0.125, "callout": "ROUGH SKIN!" },
	"iron_barbs":   { "name": "Iron Barbs",   "category": "contact_chip", "contact_chip_ratio": 0.125, "callout": "IRON BARBS!" },
	"clear_body":   { "name": "Clear Body",   "category": "defense", "blocks_stat_drops": true },
	"natural_cure": { "name": "Natural Cure", "category": "switch_out", "cures_status_on_switch": true },
	"soundproof":   { "name": "Soundproof",   "category": "immunity", "sound_immune": true },
	"oblivious":    { "name": "Oblivious",    "category": "defense", "taunt_immune": true },
	"inner_focus":  { "name": "Inner Focus",  "category": "defense", "flinch_immune": true, "intimidate_immune": true },
	"shadow_tag":   { "name": "Shadow Tag",   "category": "trap" },
	"arena_trap":   { "name": "Arena Trap",   "category": "trap" },
	"rock_head":    { "name": "Rock Head",    "category": "defense", "recoil_immune": true },
	"defiant":      { "name": "Defiant",      "category": "reactive", "on_stat_drop": { "atk": 2 } },
	"competitive":  { "name": "Competitive",  "category": "reactive", "on_stat_drop": { "sp_atk": 2 } },

	# --- 5. Original Paleo-Tech / Mesozoic Signature Abilities ---
	"amber_carapace": {
		"name": "Amber Carapace", "category": "paleo_signature",
		"first_hit_mult": 0.65, "callout": "AMBER CARAPACE (-35%)!",
		"color": Color(1.0, 0.72, 0.22),
	},
	"tectonic_momentum": {
		"name": "Tectonic Momentum", "category": "paleo_signature",
		"charge_time": TECTONIC_MOMENTUM_CHARGE_TIME, "melee_mult": 1.25,
		"callout": "TECTONIC MOMENTUM (+25%)!", "color": Color(0.95, 0.64, 0.28),
	},
	"conduit_overclock": {
		"name": "Conduit Overclock", "category": "paleo_signature",
		"overclock_cooldown_mult": 0.85,
		"callout": "CONDUIT OVERCLOCK!", "color": Color(0.24, 0.94, 1.0),
	},
	"apex_predator": {
		"name": "Apex Predator", "category": "paleo_signature",
		"ko_primal_charge": 35.0,
		"callout": "APEX PREDATOR +35% PRIMAL!", "color": Color(1.0, 0.50, 0.18),
	},
}


static func normalize_id(ability_id: String) -> String:
	return ability_id.strip_edges().to_lower().replace(" ", "_")


static func has_ability_def(ability_id: String) -> bool:
	return ABILITIES.has(normalize_id(ability_id))


static func get_ability_data(ability_id: String) -> Dictionary:
	var key := normalize_id(ability_id)
	if ABILITIES.has(key):
		return ABILITIES[key] as Dictionary
	return {}


static func get_all_ability_ids() -> Array[String]:
	var ids: Array[String] = []
	for k in ABILITIES.keys():
		ids.append(str(k))
	return ids


static func _get_game_state() -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("GameState")
	return null


static func _get_arena_environment(battler: ArenaBattler) -> Node:
	if battler == null or not battler.is_inside_tree() or battler.get_tree() == null:
		return null
	var env := battler.get_tree().get_first_node_in_group("arena_environment")
	if env != null:
		return env
	var p := battler.get_parent()
	while p != null:
		if p is ArenaEnvironment:
			return p
		var child := p.get_node_or_null("ArenaEnvironment")
		if child != null:
			return child
		p = p.get_parent()
	return null


static func _is_ability_suppressed(attacker: ArenaBattler, _defender: ArenaBattler) -> bool:
	if attacker == null:
		return false
	var a_def := get_ability_data(attacker.ability)
	return bool(a_def.get("ignores_defender_ability", false))


static func is_magic_bounce_reflectable(move_data: MoveVFXData) -> bool:
	if move_data == null:
		return false
	if move_data.sets_hazard != "":
		return true
	if move_data.category == MoveVFXData.Category.STATUS:
		if move_data.applies_taunt or move_data.applies_encore_duration > 0.0:
			return true
		if move_data.inflicts_status != 0 or not move_data.status_effect.is_empty():
			return true
		if not move_data.target_stat_changes.is_empty() or move_data.traps_target or move_data.forces_target_switch:
			return true
	return false


static func move_has_secondary_effect(move_data: MoveVFXData) -> bool:
	if move_data == null or move_data.category == MoveVFXData.Category.STATUS:
		return false
	if move_data.inflicts_status != 0 or not move_data.status_effect.is_empty():
		return true
	if not move_data.target_stat_changes.is_empty():
		return true
	if move_data.flinch_duration > 0.0:
		return true
	if not move_data.self_stat_changes.is_empty():
		for delta in move_data.self_stat_changes.values():
			if int(delta) > 0:
				return true
	return false


# ==============================================================================
# Hook 1: on_switch_in
# ==============================================================================

static func on_switch_in(battler: ArenaBattler) -> void:
	if battler == null or battler.hp <= 0 or battler.state == ArenaBattler.State.FAINT:
		return

	# Reset per-switch-in ability runtime flags
	battler._protean_used_this_switch = false
	battler._flash_fire_boosted = false
	battler._speed_boost_timer = 0.0
	battler._tectonic_move_timer = 0.0
	battler._tectonic_empowered = false
	battler._amber_carapace_ready = battler.has_ability("amber_carapace")

	var ab := get_ability_data(battler.ability)
	if ab.is_empty():
		return
	var gs := _get_game_state()
	var cat := str(ab.get("category", ""))

	if cat == "weather_setter" and gs != null:
		var target_w: int = int(ab.get("weather", 0))
		if int(gs.get("active_weather")) != target_w:
			var rock_item := str(ab.get("rock_item", ""))
			var dur: float = 24.0 if (not rock_item.is_empty() and battler.get_held_item_id() == rock_item) else 18.0
			gs.call("set_weather", target_w, dur)
			battler._trigger_weather_ability_feedback(str(ab.get("callout", "WEATHER!")), ab.get("color", Color.WHITE) as Color)
	elif cat == "terrain_setter" and gs != null:
		var target_t: int = int(ab.get("terrain", 0))
		if int(gs.get("active_terrain")) != target_t:
			var dur: float = 24.0 if battler.get_held_item_id() == "terrain_extender" else 16.0
			gs.call("set_terrain", target_t, dur)
			battler._trigger_weather_ability_feedback(str(ab.get("callout", "TERRAIN!")), ab.get("color", Color.WHITE) as Color)
	elif cat == "switch_debuff":
		battler.trigger_switch_in_intimidate()
	elif battler.has_ability("amber_carapace"):
		battler._emit_callout("AMBER CARAPACE READY!", ab.get("color", Color(1.0, 0.72, 0.22)) as Color, Vector2(0, -14))


# ==============================================================================
# Hook 2: on_switch_out (Regenerator & Natural Cure)
# ==============================================================================

static func on_switch_out(battler: ArenaBattler) -> void:
	if battler == null or battler.hp <= 0 or battler.state == ArenaBattler.State.FAINT:
		return
	var ab := get_ability_data(battler.ability)
	if ab.is_empty():
		return

	if float(ab.get("switch_out_heal_ratio", 0.0)) > 0.0 and battler.hp < battler.max_hp:
		var ratio: float = float(ab["switch_out_heal_ratio"])
		var heal_amt: int = maxi(1, int(round(float(battler.max_hp) * ratio)))
		battler.hp = mini(battler.max_hp, battler.hp + heal_amt)
		battler._sync_hp_to_party()
		battler.hp_changed.emit(battler.hp, battler.max_hp)
		battler._emit_callout("REGENERATOR +%d!" % heal_amt, Color(0.42, 0.96, 0.62), Vector2(0, -14))

	if bool(ab.get("cures_status_on_switch", false)) and battler.status != ArenaBattler.StatusCondition.NONE:
		battler.clear_status()
		battler._emit_callout("NATURAL CURE!", Color(0.55, 0.96, 0.84), Vector2(0, -14))


# ==============================================================================
# Hook 3: on_before_hit (Type Shift, Magic Bounce, Absorption, Multipliers, Disguise)
# ==============================================================================

static func should_ignore_accuracy(attacker: ArenaBattler, defender: ArenaBattler) -> bool:
	var a_def := get_ability_data(attacker.ability) if attacker != null else {}
	var d_def := get_ability_data(defender.ability) if defender != null else {}
	var suppressed := _is_ability_suppressed(attacker, defender)
	return bool(a_def.get("always_hit", false)) or (not suppressed and bool(d_def.get("always_hit", false)))


static func try_apply_protean(attacker: ArenaBattler, move_data: MoveVFXData) -> bool:
	if attacker == null or move_data == null or attacker._protean_used_this_switch:
		return false
	var a_def := get_ability_data(attacker.ability)
	if not bool(a_def.get("shift_on_cast", false)):
		return false
	var move_type := move_data.element_type.strip_edges()
	if move_type.is_empty():
		return false
	attacker._protean_used_this_switch = true
	attacker.types = [move_type]
	attacker._emit_callout("%s (%s)" % [str(a_def.get("callout", "TYPE SHIFT!")), move_type.to_upper()], Color(0.52, 0.94, 1.0), Vector2(0, -16))
	return true


static func on_before_hit(
	attacker: ArenaBattler,
	defender: ArenaBattler,
	move_data: MoveVFXData,
	hit_ctx: Dictionary = {}
) -> Dictionary:
	var result: Dictionary = {
		"cancelled": false,
		"reflected": false,
		"reason": "",
		"power_mult": 1.0,
		"damage_mult": 1.0,
		"atk_mult": 1.0,
		"stab_override": -1.0,
		"strip_secondaries": false,
		"ignore_accuracy": false,
		"ignore_attacker_stages": false,
		"ignore_defender_stages": false,
		"bypass_screens": false,
	}
	if move_data == null:
		return result

	var a_def := get_ability_data(attacker.ability) if attacker != null else {}
	var d_def := get_ability_data(defender.ability) if defender != null else {}
	var suppressed := _is_ability_suppressed(attacker, defender)
	var preview_only := bool(hit_ctx.get("preview_only", false))
	var elem_lower := move_data.element_type.strip_edges().to_lower()

	# 1. Protean / Libero: shift caster type to match move once per switch-in
	if not preview_only and attacker != null and bool(a_def.get("shift_on_cast", false)) and not attacker._protean_used_this_switch:
		var move_type := move_data.element_type.strip_edges()
		if not move_type.is_empty():
			attacker._protean_used_this_switch = true
			attacker.types = [move_type]
			attacker._emit_callout("%s (%s)" % [str(a_def.get("callout", "TYPE SHIFT!")), move_type.to_upper()], Color(0.52, 0.94, 1.0), Vector2(0, -16))

	# 2. No Guard (either side): telegraphs auto-track & bypass accuracy checks
	if bool(a_def.get("always_hit", false)) or (not suppressed and bool(d_def.get("always_hit", false))):
		result["ignore_accuracy"] = true

	# 3. Infiltrator: bypasses screens & Substitute
	if bool(a_def.get("bypasses_sub_and_screens", false)):
		result["bypass_screens"] = true

	# 4. Magic Bounce: reflect enemy hazards, Taunt, Encore, and Status moves back at caster
	if (
		not preview_only
		and defender != null
		and defender != attacker
		and not suppressed
		and not bool(hit_ctx.get("is_reflected", false))
		and bool(d_def.get("reflects_status_and_hazards", false))
		and is_magic_bounce_reflectable(move_data)
	):
		defender._emit_callout("MAGIC BOUNCE!", Color(0.95, 0.56, 1.0), Vector2(0, -16))
		result["cancelled"] = true
		result["reflected"] = true
		result["reason"] = "magic_bounce"
		return result

	# 5. Defender Immunities & Type Absorptions (offensive moves only)
	if defender != null and defender != attacker and not suppressed and move_data.category != MoveVFXData.Category.STATUS:
		var imm_type := str(d_def.get("immune_type", ""))
		if not imm_type.is_empty() and imm_type == elem_lower:
			if not preview_only:
				var callout_lbl := str(d_def.get("callout", "IMMUNE!"))
				# Healing absorption (Water Absorb / Volt Absorb / Earth Eater)
				var heal_r: float = float(d_def.get("heal_ratio", 0.0))
				if heal_r > 0.0 and defender.hp < defender.max_hp:
					var heal_amt := maxi(1, int(round(float(defender.max_hp) * heal_r)))
					defender.hp = mini(defender.max_hp, defender.hp + heal_amt)
					defender._sync_hp_to_party()
					defender.hp_changed.emit(defender.hp, defender.max_hp)
					defender._emit_callout("%s +%d" % [callout_lbl, heal_amt], Color(0.45, 0.96, 0.64), Vector2(0, -14))
				# Stat-boosting absorption (Lightning Rod / Storm Drain / Sap Sipper)
				elif not str(d_def.get("boost_stat", "")).is_empty():
					defender.modify_stat_stage(str(d_def["boost_stat"]), int(d_def.get("boost_delta", 1)), true)
					defender._emit_callout(callout_lbl, Color(1.0, 0.88, 0.34), Vector2(0, -14))
				# Flash Fire boost
				elif str(d_def.get("boost_type", "")) == elem_lower:
					defender._flash_fire_boosted = true
					defender._emit_callout(callout_lbl, Color(1.0, 0.48, 0.18), Vector2(0, -14))
				else:
					defender._emit_callout(callout_lbl, Color(0.75, 0.88, 1.0), Vector2(0, -14))

			result["cancelled"] = true
			result["reason"] = normalize_id(defender.ability)
			return result

		# Disguise: blocks first damaging hit per battle
		if not preview_only and bool(d_def.get("blocks_first_hit", false)) and not defender._disguise_broken:
			defender._disguise_broken = true
			defender._emit_callout("DISGUISE BUSTED!", Color(0.84, 0.64, 1.0), Vector2(0, -16))
			defender._flash_tint(Color(1.3, 1.1, 1.4, 1.0))
			result["cancelled"] = true
			result["reason"] = "disguise"
			return result

	# 6. Offensive Multipliers (Attacker)
	if attacker != null and move_data.category != MoveVFXData.Category.STATUS:
		if move_data.category == MoveVFXData.Category.PHYSICAL and float(a_def.get("phys_atk_mult", 1.0)) > 1.0:
			result["atk_mult"] = float(result["atk_mult"]) * float(a_def["phys_atk_mult"])

		var tech_cap: int = int(a_def.get("low_bp_threshold", 0))
		if tech_cap > 0 and move_data.power > 0 and move_data.power <= tech_cap:
			result["power_mult"] = float(result["power_mult"]) * float(a_def.get("low_bp_mult", 1.5))

		if float(a_def.get("stab_mult", 0.0)) > 0.0:
			result["stab_override"] = float(a_def["stab_mult"])

		if bool(a_def.get("strips_secondaries", false)) and move_has_secondary_effect(move_data):
			result["power_mult"] = float(result["power_mult"]) * float(a_def.get("secondary_power_mult", 1.3))
			result["strip_secondaries"] = true

		if move_data.is_contact and float(a_def.get("contact_mult", 1.0)) > 1.0:
			result["damage_mult"] = float(result["damage_mult"]) * float(a_def["contact_mult"])

		# Flash Fire stored 1.5x Fire boost
		if attacker._flash_fire_boosted and elem_lower == "fire":
			result["damage_mult"] = float(result["damage_mult"]) * 1.5

		# Starter Pinch abilities (Blaze / Torrent / Overgrow at <= 33% HP)
		var pinch_t := str(a_def.get("pinch_type", ""))
		if not pinch_t.is_empty() and pinch_t == elem_lower and attacker.hp <= int(floor(float(attacker.max_hp) / 3.0)):
			result["damage_mult"] = float(result["damage_mult"]) * float(a_def.get("pinch_mult", 1.5))

		# Paleo-Tech Signature: Tectonic Momentum (+25% next melee strike after 2.0s continuous motion)
		if move_data.is_contact and attacker._tectonic_empowered and attacker.has_ability("tectonic_momentum"):
			result["damage_mult"] = float(result["damage_mult"]) * float(a_def.get("melee_mult", 1.25))

		if bool(a_def.get("ignores_enemy_stages", false)):
			result["ignore_defender_stages"] = true

	# 7. Defensive Multipliers (Defender)
	if defender != null and not suppressed and move_data.category != MoveVFXData.Category.STATUS:
		if bool(d_def.get("ignores_enemy_stages", false)):
			result["ignore_attacker_stages"] = true

		# Multiscale: -50% damage at full HP
		var full_mult: float = float(d_def.get("full_hp_dmg_mult", 1.0))
		if full_mult < 1.0 and defender.hp >= defender.max_hp:
			result["damage_mult"] = float(result["damage_mult"]) * full_mult
			if bool(hit_ctx.get("apply_visuals", false)):
				defender._emit_callout("MULTISCALE!", Color(0.54, 0.88, 1.0), Vector2(0, -14))

		# Paleo-Tech Signature: Amber Carapace (-35% first incoming hit after switch-in)
		if defender._amber_carapace_ready and defender.has_ability("amber_carapace"):
			result["damage_mult"] = float(result["damage_mult"]) * float(d_def.get("first_hit_mult", 0.65))
			if bool(hit_ctx.get("apply_visuals", false)):
				defender._emit_callout("AMBER CARAPACE (-35%)!", Color(1.0, 0.72, 0.22), Vector2(0, -16))
				defender._flash_tint(Color(1.4, 1.05, 0.55, 1.0))

	return result


# ==============================================================================
# Hook 4: on_after_hit (Rough Skin / Iron Barbs, Tectonic Momentum & Amber Carapace)
# ==============================================================================

static func on_after_hit(
	attacker: ArenaBattler,
	defender: ArenaBattler,
	move_data: MoveVFXData,
	damage_dealt: int
) -> void:
	if move_data == null or damage_dealt <= 0:
		return

	# Consume Tectonic Momentum charge after melee hit
	if attacker != null and move_data.is_contact and attacker._tectonic_empowered:
		attacker._tectonic_empowered = false
		attacker._tectonic_move_timer = 0.0
		attacker._emit_callout("TECTONIC MOMENTUM!", Color(0.95, 0.64, 0.28), Vector2(0, -16))

	# Consume Amber Carapace first-hit shield
	if defender != null and defender._amber_carapace_ready:
		defender._amber_carapace_ready = false

	# Rough Skin / Iron Barbs contact chip on attacker
	if attacker != null and defender != null and move_data.is_contact and attacker.hp > 0:
		var d_def := get_ability_data(defender.ability)
		var chip_r: float = float(d_def.get("contact_chip_ratio", 0.0))
		if chip_r > 0.0 and not attacker.has_ability("magic_guard"):
			var chip := maxi(1, int(round(float(attacker.max_hp) * chip_r)))
			attacker.hp = maxi(0, attacker.hp - chip)
			attacker._sync_hp_to_party()
			attacker.hp_changed.emit(attacker.hp, attacker.max_hp)
			attacker._emit_callout("%s -%d" % [str(d_def.get("callout", "BARBS!")), chip], Color(0.98, 0.44, 0.36), Vector2(0, -14))
			if attacker.hp <= 0:
				attacker._handle_faint()


# ==============================================================================
# Hook 5: on_cooldown_tick (Speed Boost every 6.0s & Tectonic Momentum 2.0s run)
# ==============================================================================

static func on_cooldown_tick(battler: ArenaBattler, delta: float, is_moving: bool = false) -> void:
	if battler == null or battler.hp <= 0 or battler.state == ArenaBattler.State.FAINT or delta <= 0.0:
		return
	var ab := get_ability_data(battler.ability)
	if ab.is_empty():
		return

	# Speed Boost: +1 Speed stage every 6.0s
	var sb_int: float = float(ab.get("speed_boost_interval", 0.0))
	if sb_int > 0.0:
		battler._speed_boost_timer += delta
		if battler._speed_boost_timer >= sb_int:
			battler._speed_boost_timer -= sb_int
			if battler.modify_stat_stage("spd", 1, true) > 0:
				battler._emit_callout("SPEED BOOST!", Color(0.32, 0.94, 1.0), Vector2(0, -16))

	# Tectonic Momentum: continuous movement for 2.0s empowers next melee strike by +25%
	var tm_dur: float = float(ab.get("charge_time", 0.0))
	if tm_dur > 0.0 and not battler._tectonic_empowered:
		if is_moving:
			battler._tectonic_move_timer += delta
			if battler._tectonic_move_timer >= tm_dur:
				battler._tectonic_empowered = true
				battler._emit_callout("TECTONIC MOMENTUM CHARGED!", Color(1.0, 0.68, 0.24), Vector2(0, -16))
		else:
			battler._tectonic_move_timer = 0.0


# ==============================================================================
# Hook 6: on_faint (Moxie, Beast Boost, Apex Predator +35% Primal Awakening)
# ==============================================================================

static func on_faint(fainted_battler: ArenaBattler, killer: ArenaBattler) -> void:
	if killer == null or killer == fainted_battler or killer.hp <= 0 or killer.state == ArenaBattler.State.FAINT:
		return
	var ab := get_ability_data(killer.ability)
	if ab.is_empty():
		return

	# Moxie: +1 Atk on KO
	var ko_stat := str(ab.get("ko_stat", ""))
	if not ko_stat.is_empty():
		killer.modify_stat_stage(ko_stat, int(ab.get("ko_delta", 1)), true)
		killer._emit_callout(str(ab.get("callout", "MOXIE!")), Color(1.0, 0.56, 0.28), Vector2(0, -16))

	# Beast Boost: +1 highest stat on KO
	if bool(ab.get("ko_highest_stat", false)):
		var best_key := "atk"
		var best_val := -1
		for sk in ["atk", "def", "sp_atk", "sp_def", "spd"]:
			var v := int(killer.get(sk))
			if v > best_val:
				best_val = v
				best_key = sk
		killer.modify_stat_stage(best_key, int(ab.get("ko_delta", 1)), true)
		killer._emit_callout("BEAST BOOST (%s +1)!" % best_key.to_upper(), Color(0.86, 0.52, 1.0), Vector2(0, -16))

	# Paleo-Tech Signature: Apex Predator (+35% instant Primal Awakening meter charge on KO)
	var ko_primal: float = float(ab.get("ko_primal_charge", 0.0))
	if ko_primal > 0.0:
		killer.add_primal_charge(ko_primal)
		killer._emit_callout(str(ab.get("callout", "APEX PREDATOR!")), Color(1.0, 0.50, 0.18), Vector2(0, -18))


# ==============================================================================
# Hook 7: on_weather_tick & Speed/Cooldown Modifiers
# ==============================================================================

static func on_weather_tick(battler: ArenaBattler, weather: int) -> void:
	if battler == null or battler.hp <= 0 or battler.state == ArenaBattler.State.FAINT:
		return
	if weather == GameState.Weather.SANDSTORM:
		battler._apply_sandstorm_tick()
	elif weather == GameState.Weather.SNOW and battler.pb_ranked_rules_enabled:
		battler._apply_hail_tick()
	var ab := get_ability_data(battler.ability)
	if str(ab.get("category", "")) == "weather_heal" and weather == int(ab.get("weather", -1)):
		var ratio: float = float(ab.get("heal_ratio", 0.0625))
		if ratio > 0.0 and battler.hp < battler.max_hp:
			var heal_amt: int = maxi(1, int(round(float(battler.max_hp) * ratio)))
			battler.hp = mini(battler.max_hp, battler.hp + heal_amt)
			battler._sync_hp_to_party()
			battler.hp_changed.emit(battler.hp, battler.max_hp)
			battler._emit_callout("%s +%d" % [str(ab.get("callout", "WEATHER HEAL")), heal_amt], Color(0.42, 0.88, 1.0), Vector2(0, -14))


static func get_speed_and_cooldown_modifiers(battler: ArenaBattler, move_data: MoveVFXData = null) -> Dictionary:
	var move_speed_mult: float = 1.0
	var cooldown_mult: float = 1.0
	if battler == null:
		return { "move_speed_mult": 1.0, "cooldown_mult": 1.0 }

	var ab := get_ability_data(battler.ability)
	var gs := _get_game_state()
	var active_w: int = int(gs.get("active_weather")) if gs != null else GameState.Weather.NONE
	var active_t: int = int(gs.get("active_terrain")) if gs != null else GameState.Terrain.NONE

	# Weather speed/cooldown abusers: Swift Swim, Chlorophyll, Sand Rush, Slush Rush (+35% faster cooldowns & stride)
	if str(ab.get("category", "")) == "weather_speed" and active_w == int(ab.get("weather", -1)):
		move_speed_mult *= 1.5
		cooldown_mult *= 0.65

	# Prankster: Status moves cast 40% faster
	if move_data != null and move_data.category == MoveVFXData.Category.STATUS and float(ab.get("status_cooldown_mult", 1.0)) < 1.0:
		cooldown_mult *= float(ab["status_cooldown_mult"])

	# Paleo-Tech Signature: Conduit Overclock (-15% cooldowns in Electric Terrain or storm_conduits)
	var oc_mult: float = float(ab.get("overclock_cooldown_mult", 1.0))
	if oc_mult < 1.0:
		var env := _get_arena_environment(battler)
		var in_storm_conduits := env != null and str(env.get("active_hazard_preset_id")) == "storm_conduits"
		if active_t == GameState.Terrain.ELECTRIC or in_storm_conduits:
			cooldown_mult *= oc_mult

	return {
		"move_speed_mult": move_speed_mult,
		"cooldown_mult": cooldown_mult,
	}

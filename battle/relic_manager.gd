class_name RelicManager
extends RefCounted

## Hook-Driven Competitive & Paleo-Tech Held-Relic Engine (res://battle/relic_manager.gd).
## Mirrors AbilityManager's decoupled lifecycle hooks:
##   - on_switch_in(battler)
##   - on_before_hit(attacker, defender, move_data, hit_ctx)
##   - on_lethal_check(defender, incoming_damage, was_full_hp)
##   - on_after_hit(attacker, defender, move_data, damage_dealt, hit_ctx)
##   - on_tick(battler, delta)
##   - on_cooldown_calc(battler, move_data)

const LEFTOVERS_TICK_INTERVAL: float = 4.0
const LEFTOVERS_HEAL_RATIO: float = 0.04      # 4% max HP every 4.0s
const LIFE_ORB_DMG_MULT: float = 1.30         # 1.3x all move damage
const LIFE_ORB_RECOIL_RATIO: float = 0.08     # 8% max HP recoil (negated by Magic Guard / Sheer Force)
const CHOICE_OFFENSE_MULT: float = 1.40       # 1.4x Atk (Band) / Sp.Atk (Specs)
const CHOICE_SCARF_SPEED_MULT: float = 1.35   # 1.35x Move Speed & Cooldown Recovery
const ASSAULT_VEST_SPDEF_MULT: float = 1.45   # 1.45x Sp.Def (disables Status moves)
const ROCKY_HELMET_CHIP_RATIO: float = 0.12   # 12% max HP melee contact chip

const RELICS: Dictionary = {
	# --- Classic Competitive Staples (Paleo-Tech Aliases) ---
	"focus_sash": {
		"name": "Focus Sash",
		"paleo_alias": "Stasis Ribbon",
		"category": "survival",
		"survive_full_hp": true,
		"consumed_on_trigger": true,
		"callout": "FOCUS SASH!",
		"color": Color(1.0, 0.86, 0.34),
		"desc": "Survives a lethal hit from 100% HP at 1 HP (restored after Tower/Dojo bouts).",
	},
	"leftovers": {
		"name": "Leftovers",
		"paleo_alias": "Amber Siphon",
		"category": "sustain",
		"tick_interval": LEFTOVERS_TICK_INTERVAL,
		"heal_ratio": LEFTOVERS_HEAL_RATIO,
		"callout": "AMBER SIPHON",
		"color": Color(0.55, 0.96, 0.52),
		"desc": "Restores 4% max HP every 4.0s in real time.",
	},
	"life_orb": {
		"name": "Life Orb",
		"paleo_alias": "Volatile Core",
		"category": "offense",
		"dmg_mult": LIFE_ORB_DMG_MULT,
		"recoil_ratio": LIFE_ORB_RECOIL_RATIO,
		"callout": "VOLATILE CORE",
		"color": Color(1.0, 0.38, 0.42),
		"desc": "Boosts all move damage by 1.3x; costs 8% max HP recoil per attack.",
	},
	"choice_band": {
		"name": "Choice Band",
		"paleo_alias": "Apex Lockband",
		"category": "choice",
		"phys_atk_mult": CHOICE_OFFENSE_MULT,
		"choice_lock": true,
		"callout": "CHOICE BAND!",
		"color": Color(1.0, 0.56, 0.24),
		"desc": "Boosts Attack by 1.4x, but locks the holder into its first move until bench-swap.",
	},
	"choice_specs": {
		"name": "Choice Specs",
		"paleo_alias": "Resonance Visor",
		"category": "choice",
		"spec_atk_mult": CHOICE_OFFENSE_MULT,
		"choice_lock": true,
		"callout": "CHOICE SPECS!",
		"color": Color(0.26, 0.92, 1.0),
		"desc": "Boosts Sp. Atk by 1.4x, but locks the holder into its first move until bench-swap.",
	},
	"choice_scarf": {
		"name": "Choice Scarf",
		"paleo_alias": "Chrono Streamer",
		"category": "choice",
		"move_speed_mult": CHOICE_SCARF_SPEED_MULT,
		"cooldown_mult": 1.0 / CHOICE_SCARF_SPEED_MULT,
		"choice_lock": true,
		"callout": "CHOICE SCARF!",
		"color": Color(0.92, 0.88, 0.34),
		"desc": "Boosts Move Speed & Cooldown Recovery by 1.35x; locks into first move until switch.",
	},
	"assault_vest": {
		"name": "Assault Vest",
		"paleo_alias": "Basalt Plate",
		"category": "defense",
		"sp_def_mult": ASSAULT_VEST_SPDEF_MULT,
		"blocks_status": true,
		"callout": "BASALT PLATE!",
		"color": Color(0.56, 0.72, 0.94),
		"desc": "Boosts Sp. Def by 1.45x, but disables non-damaging Status/Utility moves.",
	},
	"heavy_duty_boots": {
		"name": "Heavy-Duty Boots",
		"paleo_alias": "Conduit Treads",
		"category": "utility",
		"blocks_hazards": true,
		"callout": "CONDUIT TREADS!",
		"color": Color(0.45, 0.92, 1.0),
		"desc": "Complete immunity to Stealth Rock, Spikes, Toxic Spikes, and Sticky Web.",
	},
	"rocky_helmet": {
		"name": "Rocky Helmet",
		"paleo_alias": "Spiked Carapace",
		"category": "contact_chip",
		"contact_chip_ratio": ROCKY_HELMET_CHIP_RATIO,
		"callout": "SPIKED CARAPACE",
		"color": Color(0.92, 0.68, 0.34),
		"desc": "Deals 12% max HP chip damage to melee attackers on contact.",
	},

	# --- Primal & Tech Relics ---
	"primal_fang": {
		"name": "Primal Fang",
		"paleo_alias": "Primal Fang",
		"category": "paleo_relic",
		"dmg_mult": 1.15,
		"primal_charge_mult": 1.20,
		"color": Color(1.0, 0.56, 0.20),
		"desc": "+15% Attack burst & +20% Primal Awakening charge rate.",
	},
	"amber_heart": {
		"name": "Amber Heart",
		"paleo_alias": "Amber Heart",
		"category": "paleo_relic",
		"primal_charge_mult": 1.45,
		"color": Color(1.0, 0.76, 0.24),
		"desc": "+45% Primal Awakening charge speed.",
	},
	"chrono_capacitor": {
		"name": "Chrono Capacitor",
		"paleo_alias": "Chrono Capacitor",
		"category": "paleo_relic",
		"cooldown_mult": 0.88,
		"color": Color(0.24, 0.94, 1.0),
		"desc": "Reduces real-time move cooldowns by 12%.",
	},
	"resonance_amp": {
		"name": "Resonance Amp",
		"paleo_alias": "Resonance Amp",
		"category": "paleo_relic",
		"sound_dmg_mult": 1.15,
		"protect_dur_mult": 1.20,
		"color": Color(0.76, 0.58, 1.0),
		"desc": "+15% Sound move power & +20% Protect window duration.",
	},
	"eviolite": {
		"name": "Eviolite",
		"paleo_alias": "Amber Nucleus",
		"category": "defense",
		"eviolite_def_mult": 1.50,
		"color": Color(0.86, 0.66, 1.0),
		"desc": "Boosts Defense & Sp. Def by 1.5x if holder can still evolve.",
	},
	"weakness_policy": {
		"name": "Weakness Policy",
		"paleo_alias": "Counter Matrix",
		"category": "reactive",
		"consumed_on_trigger": true,
		"color": Color(1.0, 0.56, 0.20),
		"desc": "Doubles outgoing damage after surviving a super-effective hit.",
	},
}


static func normalize_id(item_id: String) -> String:
	return item_id.strip_edges().to_lower().replace(" ", "_")


static func has_relic_def(item_id: String) -> bool:
	return RELICS.has(normalize_id(item_id))


static func get_relic_data(item_id: String) -> Dictionary:
	var key := normalize_id(item_id)
	if RELICS.has(key):
		return RELICS[key] as Dictionary
	return {}


static func is_choice_item(item_id: String) -> bool:
	var data := get_relic_data(item_id)
	return bool(data.get("choice_lock", false))


static func blocks_entry_hazards(battler: ArenaBattler) -> bool:
	if battler == null:
		return false
	var data := get_relic_data(battler.get_held_item_id())
	return bool(data.get("blocks_hazards", false))


static func blocks_status_moves(battler: ArenaBattler) -> bool:
	if battler == null:
		return false
	var data := get_relic_data(battler.get_held_item_id())
	return bool(data.get("blocks_status", false))


# ==============================================================================
# Hook 1: on_switch_in
# ==============================================================================

static func on_switch_in(battler: ArenaBattler) -> void:
	if battler == null or battler.hp <= 0 or battler.state == ArenaBattler.State.FAINT:
		return
	battler._choice_locked_move_id = ""
	battler._leftovers_timer = 0.0
	battler.check_amulet_coin_participation()


# ==============================================================================
# Hook 2: on_before_hit (Choice Band/Specs, Life Orb, Primal Fang, Resonance Amp, Assault Vest)
# ==============================================================================

static func on_before_hit(
	attacker: ArenaBattler,
	defender: ArenaBattler,
	move_data: MoveVFXData,
	_hit_ctx: Dictionary = {}
) -> Dictionary:
	var result: Dictionary = {
		"atk_mult": 1.0,
		"sp_def_mult": 1.0,
		"damage_mult": 1.0,
		"life_orb_active": false,
	}
	if move_data == null or move_data.category == MoveVFXData.Category.STATUS:
		return result

	if attacker != null:
		var a_id := attacker.get_held_item_id()
		var a_def := get_relic_data(a_id)
		if not a_def.is_empty():
			# Choice Band (1.4x Atk) / Choice Specs (1.4x Sp.Atk)
			if move_data.category == MoveVFXData.Category.PHYSICAL and float(a_def.get("phys_atk_mult", 1.0)) > 1.0:
				result["atk_mult"] = float(result["atk_mult"]) * float(a_def["phys_atk_mult"])
			elif move_data.category == MoveVFXData.Category.SPECIAL and float(a_def.get("spec_atk_mult", 1.0)) > 1.0:
				result["atk_mult"] = float(result["atk_mult"]) * float(a_def["spec_atk_mult"])

			# Life Orb (1.3x all moves) & Primal Fang (1.15x all moves)
			var dm: float = float(a_def.get("dmg_mult", 1.0))
			if dm != 1.0:
				result["damage_mult"] = float(result["damage_mult"]) * dm
			if a_id == "life_orb":
				result["life_orb_active"] = true

			# Resonance Amp (+15% Sound moves)
			if move_data.is_sound_based and float(a_def.get("sound_dmg_mult", 1.0)) > 1.0:
				result["damage_mult"] = float(result["damage_mult"]) * float(a_def["sound_dmg_mult"])

	if defender != null:
		var d_id := defender.get_held_item_id()
		var d_def := get_relic_data(d_id)
		if not d_def.is_empty():
			# Assault Vest / Basalt Plate (1.45x Sp.Def vs Special moves)
			if move_data.category == MoveVFXData.Category.SPECIAL and float(d_def.get("sp_def_mult", 1.0)) > 1.0:
				result["sp_def_mult"] = float(result["sp_def_mult"]) * float(d_def["sp_def_mult"])

	return result


# ==============================================================================
# Hook 3: on_lethal_check (Focus Sash)
# ==============================================================================

static func on_lethal_check(defender: ArenaBattler, incoming_damage: int, was_full_hp: bool) -> Dictionary:
	var out: Dictionary = { "triggered": false, "damage": incoming_damage }
	if defender == null or not was_full_hp or incoming_damage < defender.hp or defender.hp <= 1:
		return out
	var d_def := get_relic_data(defender.get_held_item_id())
	if bool(d_def.get("survive_full_hp", false)):
		defender.consume_held_item()
		defender._flash_tint(Color(1.0, 0.96, 0.82, 1.0))
		defender._spawn_callout(str(d_def.get("callout", "FOCUS SASH!")), d_def.get("color", Color(1.0, 0.86, 0.34)) as Color)
		out["triggered"] = true
		out["damage"] = defender.hp - 1
	return out


# ==============================================================================
# Hook 4: on_after_hit (Life Orb 8% Recoil & Rocky Helmet 12% Melee Contact Chip)
# ==============================================================================

static func on_after_hit(
	attacker: ArenaBattler,
	defender: ArenaBattler,
	move_data: MoveVFXData,
	damage_dealt: int,
	hit_ctx: Dictionary = {}
) -> void:
	if move_data == null or damage_dealt <= 0 or move_data.category == MoveVFXData.Category.STATUS:
		return

	# 1. Life Orb (Volatile Core): 8% max HP recoil per attack (negated by Magic Guard or Sheer Force)
	if attacker != null and attacker.hp > 0 and attacker.state != ArenaBattler.State.FAINT:
		var a_id := attacker.get_held_item_id()
		var a_def := get_relic_data(a_id)
		var recoil_r: float = float(a_def.get("recoil_ratio", 0.0))
		if recoil_r > 0.0:
			var negated_by_ability: bool = attacker.has_ability("magic_guard") or bool(hit_ctx.get("strip_secondaries", false))
			if not negated_by_ability:
				var recoil_dmg: int = maxi(1, int(round(float(attacker.max_hp) * recoil_r)))
				attacker.hp = maxi(0, attacker.hp - recoil_dmg)
				attacker._sync_hp_to_party()
				attacker.hp_changed.emit(attacker.hp, attacker.max_hp)
				attacker._emit_callout("%s -%d!" % [str(a_def.get("callout", "LIFE ORB")), recoil_dmg], a_def.get("color", Color(1.0, 0.38, 0.42)) as Color, Vector2(0, -14))
				if attacker.hp <= 0:
					attacker._handle_faint(null)

	# 2. Rocky Helmet (Spiked Carapace): 12% max HP chip damage to melee attackers on direct contact
	var direct_dmg: int = int(hit_ctx.get("direct_damage", damage_dealt))
	if attacker != null and defender != null and move_data.is_contact and direct_dmg > 0 and attacker.hp > 0 and attacker.state != ArenaBattler.State.FAINT:
		var d_id := defender.get_held_item_id()
		var d_def := get_relic_data(d_id)
		var chip_r: float = float(d_def.get("contact_chip_ratio", 0.0))
		if chip_r > 0.0 and not attacker.has_ability("magic_guard"):
			var chip_dmg: int = maxi(1, int(round(float(attacker.max_hp) * chip_r)))
			attacker.hp = maxi(0, attacker.hp - chip_dmg)
			attacker._sync_hp_to_party()
			attacker.hp_changed.emit(attacker.hp, attacker.max_hp)
			attacker._emit_callout("%s -%d!" % [str(d_def.get("callout", "ROCKY HELMET")), chip_dmg], d_def.get("color", Color(0.92, 0.68, 0.34)) as Color, Vector2(0, -14))
			if attacker.hp <= 0:
				attacker._handle_faint(defender)


# ==============================================================================
# Hook 5: on_tick (Leftovers / Amber Siphon 4% max HP every 4.0s)
# ==============================================================================

static func on_tick(battler: ArenaBattler, delta: float) -> void:
	if battler == null or battler.hp <= 0 or battler.state == ArenaBattler.State.FAINT or delta <= 0.0:
		return
	var item_id := battler.get_held_item_id()
	var data := get_relic_data(item_id)
	var tick_int: float = float(data.get("tick_interval", 0.0))
	var heal_r: float = float(data.get("heal_ratio", 0.0))
	if tick_int <= 0.0 or heal_r <= 0.0 or battler.hp >= battler.max_hp:
		battler._leftovers_timer = 0.0
		return

	battler._leftovers_timer += delta
	if battler._leftovers_timer >= tick_int:
		battler._leftovers_timer -= tick_int
		var heal_amt: int = maxi(1, int(round(float(battler.max_hp) * heal_r)))
		battler.hp = mini(battler.max_hp, battler.hp + heal_amt)
		battler._sync_hp_to_party()
		battler.hp_changed.emit(battler.hp, battler.max_hp)
		battler._spawn_callout("+%d %s" % [heal_amt, str(data.get("callout", "LEFTOVERS"))], data.get("color", Color(0.55, 0.96, 0.52)) as Color)


# ==============================================================================
# Hook 6: on_cooldown_calc (Choice Scarf 1.35x Speed/CD Recovery & Chrono Capacitor)
# ==============================================================================

static func on_cooldown_calc(battler: ArenaBattler, _move_data: MoveVFXData = null) -> Dictionary:
	var move_speed_mult: float = 1.0
	var cooldown_mult: float = 1.0
	if battler == null:
		return { "move_speed_mult": 1.0, "cooldown_mult": 1.0 }

	var data := get_relic_data(battler.get_held_item_id())
	if not data.is_empty():
		move_speed_mult *= float(data.get("move_speed_mult", 1.0))
		cooldown_mult *= float(data.get("cooldown_mult", 1.0))

	return {
		"move_speed_mult": move_speed_mult,
		"cooldown_mult": cooldown_mult,
	}

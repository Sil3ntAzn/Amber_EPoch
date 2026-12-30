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
const HELD_RELICS_JSON_PATH: String = "res://data/held_relics.json"
const SUPERBOSS_RELIC_IDS: PackedStringArray = [
	"summit_crest",
	"sinnoh_mythic_slate",
	"monarchs_band",
	"meteorite_core",
	"accord_prism",
	"kanto_badge_case",
	"dragons_cape",
	"grand_champions_seal",
]

static var _json_relics_cache: Dictionary = {}
static var _json_relics_loaded: bool = false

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
	"booster_energy": {
		"name": "Booster Energy",
		"paleo_alias": "Solar Paradox Core",
		"category": "realtime_tech",
		"triggers_protosynthesis": true,
		"consumed_on_trigger": true,
		"callout": "BOOSTER ENERGY!",
		"color": Color(1.0, 0.78, 0.28),
		"desc": "Consumed on entry to activate Protosynthesis (+30% highest stat, or +25% dash velocity & -20% CD if Speed) until switched out.",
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
	"apex_scarf": {
		"name": "Apex Scarf",
		"paleo_alias": "Apex Scarf",
		"category": "paleo_relic",
		"cooldown_mult": 0.75,
		"move_speed_mult": 1.12,
		"incoming_dmg_mult": 1.15,
		"callout": "APEX SCARF (-25% CD)",
		"color": Color(1.0, 0.44, 0.24),
		"desc": "High-tempo velocity weave. Reduces move cooldowns by 25% (0.85s floor) and boosts speed by 12%, but takes +15% incoming damage.",
	},
	"geyser_feather": {
		"name": "Geyser Feather",
		"paleo_alias": "Geyser Feather",
		"category": "paleo_relic",
		"cooldown_mult": 0.88,
		"move_speed_mult": 1.12,
		"callout": "GEYSER FEATHER (-12% CD)",
		"color": Color(0.38, 0.92, 0.98),
		"desc": "Steam-tempered thermal plume. Reduces real-time move cooldowns by 12% and boosts arena speed by 12%.",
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
		"desc": "Grants +2 Attack & +2 Sp. Atk stages after surviving a super-effective hit.",
	},
	# --- Weather-Exclusive Held Relics ---
	"charred_relic": {
		"name": "Charred Relic",
		"paleo_alias": "Charred Relic",
		"category": "weather_relic",
		"fire_dmg_mult": 1.15,
		"callout": "CHARRED RELIC (+15%)",
		"color": Color(1.0, 0.44, 0.18),
		"desc": "Volcanic ash-forged relic that boosts Fire-type move power by 15%.",
	},
	"damp_amber_shard": {
		"name": "Damp Amber Shard",
		"paleo_alias": "Damp Amber Shard",
		"category": "weather_relic",
		"extends_tropical_rain": true,
		"callout": "DAMP AMBER SHARD",
		"color": Color(0.28, 0.82, 1.0),
		"desc": "Resonates with monsoon moisture, extending Tropical Rain benefits for the holder.",
	},
	"conductive_core": {
		"name": "Conductive Core",
		"paleo_alias": "Conductive Core",
		"category": "weather_relic",
		"electric_dmg_mult": 1.15,
		"steel_dmg_mult": 1.15,
		"callout": "CONDUCTIVE CORE (+15%)",
		"color": Color(1.0, 0.84, 0.28),
		"desc": "Charged bronze-amber core that boosts Electric and Steel move power by 15%.",
	},
	# --- Phase 5 Fused Relics (Amber Forge Dual-Synergy Relics!) ---
	"aegis_root": {
		"name": "Aegis Root",
		"paleo_alias": "Fused Relic",
		"category": "fused_relic",
		"survive_full_hp": true,
		"tick_interval": LEFTOVERS_TICK_INTERVAL,
		"heal_ratio": LEFTOVERS_HEAL_RATIO,
		"callout": "AEGIS ROOT!",
		"color": Color("#76F0A8"),
		"desc": "Fused Leftovers + Focus Sash. Endures 1 lethal hit from full HP and heals 4% max HP every 4.0s.",
	},
	"apex_fang_lens": {
		"name": "Apex Fang Lens",
		"paleo_alias": "Fused Relic",
		"category": "fused_relic",
		"dmg_mult": 1.15,
		"primal_charge_mult": 1.20,
		"crit_stage_bonus": 1,
		"callout": "APEX FANG LENS!",
		"color": Color("#FF9E44"),
		"desc": "Fused Primal Fang + Scope Lens. +15% damage, +20% Primal Charge & +1 Crit Stage.",
	},
	"chrono_treads": {
		"name": "Chrono Treads",
		"paleo_alias": "Fused Relic",
		"category": "fused_relic",
		"cooldown_mult": 0.86,
		"blocks_hazards": true,
		"callout": "CHRONO TREADS!",
		"color": Color("#5AE8FF"),
		"desc": "Fused Chrono Capacitor + Heavy-Duty Boots. -14% cooldowns & full entry hazard immunity.",
	},
	"volcanic_carapace": {
		"name": "Volcanic Carapace",
		"paleo_alias": "Fused Relic",
		"category": "fused_relic",
		"sp_def_mult": 1.35,
		"contact_chip_ratio": ROCKY_HELMET_CHIP_RATIO,
		"callout": "VOLCANIC CARAPACE!",
		"color": Color("#F08A4B"),
		"desc": "Fused Assault Vest + Rocky Helmet. +35% Sp.Def (keeps Status moves!) & 12% melee contact chip.",
	},
	"storm_capacitor": {
		"name": "Storm Capacitor",
		"paleo_alias": "Fused Relic",
		"category": "fused_relic",
		"move_speed_mult": 1.22,
		"cooldown_mult": 0.82,
		"electric_dmg_mult": 1.15,
		"steel_dmg_mult": 1.15,
		"callout": "STORM CAPACITOR!",
		"color": Color("#FFE05A"),
		"desc": "Fused Choice Scarf + Conductive Core. +22% Speed, -18% CD & +15% Electric/Steel without Choice lock.",
	},
	"sovereign_heart": {
		"name": "Sovereign Heart",
		"paleo_alias": "Fused Relic",
		"category": "fused_relic",
		"dmg_mult": 1.22,
		"recoil_ratio": 0.04,
		"primal_charge_mult": 1.45,
		"callout": "SOVEREIGN HEART!",
		"color": Color("#FF6478"),
		"desc": "Fused Amber Heart + Life Orb. +22% damage & +45% Primal Charge with halved 4% recoil.",
	},
	# --- Utility, Weather Extension, Crit, Breeding & Armored Relics ---
	"amulet_coin": {
		"name": "Amulet Coin",
		"paleo_alias": "Amulet Coin",
		"category": "utility",
		"prize_mult": 2.0,
		"callout": "AMULET COIN (2x ₽)",
		"color": Color(0.98, 0.82, 0.28),
		"desc": "Doubles battle prize money if the holder participates in battle.",
	},
	"heat_rock": {
		"name": "Heat Rock",
		"paleo_alias": "Heat Rock",
		"category": "weather_relic",
		"extends_weather": "sun",
		"weather_duration_sec": 24.0,
		"callout": "HEAT ROCK",
		"color": Color(0.96, 0.44, 0.20),
		"desc": "Extends Harsh Sunlight duration from Drought or Sunny Day to 24s.",
	},
	"damp_rock": {
		"name": "Damp Rock",
		"paleo_alias": "Damp Rock",
		"category": "weather_relic",
		"extends_weather": "rain",
		"weather_duration_sec": 24.0,
		"callout": "DAMP ROCK",
		"color": Color(0.32, 0.68, 0.96),
		"desc": "Extends Heavy Rain duration from Drizzle or Rain Dance to 24s.",
	},
	"smooth_rock": {
		"name": "Smooth Rock",
		"paleo_alias": "Smooth Rock",
		"category": "weather_relic",
		"extends_weather": "sandstorm",
		"weather_duration_sec": 24.0,
		"callout": "SMOOTH ROCK",
		"color": Color(0.86, 0.72, 0.48),
		"desc": "Extends Sandstorm duration from Sand Stream or Sandstorm to 24s.",
	},
	"icy_rock": {
		"name": "Icy Rock",
		"paleo_alias": "Icy Rock",
		"category": "weather_relic",
		"extends_weather": "snow",
		"weather_duration_sec": 24.0,
		"callout": "ICY ROCK",
		"color": Color(0.68, 0.92, 1.0),
		"desc": "Extends Snowscape duration from Snow Warning or Snowscape to 24s (8 turns in Classic).",
	},
	"black_sludge": {
		"name": "Black Sludge",
		"paleo_alias": "Tar Sludge",
		"category": "sustain",
		"tick_interval": 4.0,
		"heal_ratio": 0.04,
		"poison_only_heal": true,
		"callout": "BLACK SLUDGE",
		"color": Color(0.68, 0.34, 0.88),
		"desc": "Restores HP over time to Poison-types; damages non-Poison-types.",
	},
	"terrain_extender": {
		"name": "Terrain Extender",
		"paleo_alias": "Terrain Extender",
		"category": "utility",
		"extends_terrain": true,
		"terrain_duration_sec": 24.0,
		"callout": "TERRAIN EXTENDER",
		"color": Color(0.36, 0.84, 0.56),
		"desc": "Extends Electric, Grassy, Psychic, and Misty Terrain duration to 24s.",
	},
	"clear_amulet": {
		"name": "Clear Amulet",
		"paleo_alias": "Clear Amulet",
		"category": "defense",
		"blocks_stat_drops": true,
		"callout": "CLEAR AMULET!",
		"color": Color(0.82, 0.96, 1.0),
		"desc": "Prevents Intimidate and opponent moves from lowering the holder's stats.",
	},
	"scope_lens": {
		"name": "Scope Lens",
		"paleo_alias": "Scope Lens",
		"category": "offense",
		"crit_stage_bonus": 1,
		"callout": "SCOPE LENS",
		"color": Color(0.34, 0.82, 0.98),
		"desc": "Boosts the holder's Critical Hit stage by +1.",
	},
	"razor_claw": {
		"name": "Razor Claw",
		"paleo_alias": "Razor Claw",
		"category": "offense",
		"crit_stage_bonus": 1,
		"callout": "RAZOR CLAW",
		"color": Color(0.88, 0.34, 0.46),
		"desc": "Boosts the holder's Critical Hit stage by +1.",
	},
	"sitrus_berry": {
		"name": "Sitrus Berry",
		"paleo_alias": "Sitrus Berry",
		"category": "sustain",
		"is_berry": true,
		"pinch_heal_ratio": 0.25,
		"pinch_hp_threshold": 0.50,
		"consumed_on_trigger": true,
		"callout": "SITRUS BERRY!",
		"color": Color(0.98, 0.80, 0.24),
		"desc": "Automatically restores 25% max HP when the holder drops to half HP.",
	},
	"amber_sitrus_berry": {
		"name": "Amber-Sitrus Berry",
		"paleo_alias": "Amber-Sitrus Berry",
		"category": "sustain",
		"is_berry": true,
		"pinch_heal_ratio": 0.25,
		"pinch_hp_threshold": 0.50,
		"consumed_on_trigger": true,
		"callout": "AMBER-SITRUS!",
		"color": Color(0.98, 0.78, 0.20),
		"desc": "Automatically restores 25% max HP when the holder drops to half HP.",
	},
	"oran_sap_berry": {
		"name": "Oran-Sap Berry",
		"paleo_alias": "Oran-Sap Berry",
		"category": "sustain",
		"is_berry": true,
		"consumed_on_trigger": true,
		"callout": "ORAN-SAP BERRY!",
		"color": Color(0.24, 0.64, 0.98),
		"desc": "Automatically restores 25 HP when the holder drops to half HP.",
	},
	"cinder_pecha_berry": {
		"name": "Cinder-Pecha Berry",
		"paleo_alias": "Cinder-Pecha Berry",
		"category": "sustain",
		"is_berry": true,
		"cures_statuses": ["poison", "badly_poisoned", "burn"],
		"consumed_on_trigger": true,
		"callout": "CINDER-PECHA!",
		"color": Color(0.96, 0.42, 0.62),
		"desc": "Automatically cures Poison or Burn once when afflicted in battle.",
	},
	"frost_cheri_berry": {
		"name": "Frost-Cheri Berry",
		"paleo_alias": "Frost-Cheri Berry",
		"category": "sustain",
		"is_berry": true,
		"cures_statuses": ["paralysis", "freeze"],
		"consumed_on_trigger": true,
		"callout": "FROST-CHERI!",
		"color": Color(0.94, 0.26, 0.30),
		"desc": "Automatically cures Paralysis or Freeze once when afflicted in battle.",
	},
	"lum_amber_berry": {
		"name": "Lum-Amber Berry",
		"paleo_alias": "Lum-Amber Berry",
		"category": "sustain",
		"is_berry": true,
		"cures_statuses": ["poison", "badly_poisoned", "burn", "paralysis", "freeze", "sleep"],
		"consumed_on_trigger": true,
		"callout": "LUM-AMBER BERRY!",
		"color": Color(0.38, 0.92, 0.54),
		"desc": "Automatically cures any primary status condition once when afflicted in battle.",
	},
	"lum_berry": {
		"name": "Lum-Amber Berry",
		"paleo_alias": "Lum-Amber Berry",
		"category": "sustain",
		"is_berry": true,
		"cures_statuses": ["poison", "badly_poisoned", "burn", "paralysis", "freeze", "sleep"],
		"consumed_on_trigger": true,
		"icon_path": "res://assets/ui/icons/lum_amber_berry.png",
		"callout": "LUM-AMBER BERRY!",
		"color": Color(0.38, 0.92, 0.54),
		"desc": "Automatically cures any primary status condition once when afflicted in battle.",
	},
	"swift_salac_berry": {
		"name": "Swift-Salac Berry",
		"paleo_alias": "Swift-Salac Berry",
		"category": "sustain",
		"is_berry": true,
		"consumed_on_trigger": true,
		"callout": "SWIFT-SALAC!",
		"color": Color(0.34, 0.86, 0.94),
		"desc": "Boosts Move Speed & Cooldown Haste by +20% for 8s when HP drops below 35%.",
	},
	"sweet_strawberry": {
		"name": "Sweet Strawberry",
		"paleo_alias": "Sweet Strawberry",
		"category": "sustain",
		"is_berry": true,
		"pinch_heal_ratio": 0.33,
		"pinch_hp_threshold": 0.33,
		"consumed_on_trigger": true,
		"species_only": "chonk_2_0",
		"boost_types": ["fairy", "normal"],
		"type_dmg_mult": 1.20,
		"callout": "SWEET STRAWBERRY!",
		"color": Color(0.96, 0.25, 0.37),
		"desc": "Chonk 2.0's prized berry. Restores 33% max HP in a pinch (50% with Gluttony) and boosts Chonk 2.0's Fairy & Normal moves by +20%.",
	},
	"light_clay": {
		"name": "Light Clay",
		"paleo_alias": "Light Clay",
		"category": "defense",
		"extends_screens": true,
		"screen_duration_mult": 1.60,
		"callout": "LIGHT CLAY",
		"color": Color(0.92, 0.88, 0.72),
		"desc": "Extends Reflect, Light Screen, and Aurora Veil duration on the field.",
	},
	"lucky_egg": {
		"name": "Lucky Egg",
		"paleo_alias": "Lucky Egg",
		"category": "training",
		"exp_mult": 1.50,
		"callout": "LUCKY EGG",
		"color": Color(0.98, 0.88, 0.72),
		"desc": "Grants 1.5x EXP from every battle victory.",
	},
	"everstone": {
		"name": "Everstone",
		"paleo_alias": "Everstone",
		"category": "breeding",
		"prevents_evo": true,
		"passes_nature": true,
		"callout": "EVERSTONE",
		"color": Color(0.64, 0.68, 0.76),
		"desc": "Prevents automatic level-up evolution and passes Nature in the Fossil Nursery.",
	},
	"amber_anchor": {
		"name": "Amber Anchor",
		"paleo_alias": "Amber Anchor",
		"category": "breeding",
		"passes_nature": true,
		"callout": "AMBER ANCHOR",
		"color": Color(0.94, 0.68, 0.26),
		"desc": "Paleo-Tech Everstone relic: locks holder's Nature onto Fossil Nursery Eggs.",
	},
	"destiny_knot": {
		"name": "Destiny Knot",
		"paleo_alias": "Destiny Knot",
		"category": "breeding",
		"passes_ivs": 5,
		"callout": "DESTINY KNOT",
		"color": Color(0.94, 0.34, 0.46),
		"desc": "Passes 5 random IVs from parents to Eggs at the Fossil Nursery.",
	},
	"conduit_knot": {
		"name": "Conduit Knot",
		"paleo_alias": "Conduit Knot",
		"category": "breeding",
		"passes_ivs": 5,
		"callout": "CONDUIT KNOT",
		"color": Color(0.28, 0.82, 0.96),
		"desc": "Paleo-Tech genetic relay: passes 5 random IVs from parents to Nursery Eggs.",
	},
	"macho_brace": {
		"name": "Macho Brace",
		"paleo_alias": "Macho Brace",
		"category": "training",
		"ev_mult": 2.0,
		"move_speed_mult": 0.88,
		"callout": "MACHO BRACE",
		"color": Color(0.76, 0.56, 0.34),
		"desc": "Doubles Effort Values (EVs) earned from battle.",
	},
	"shed_shell": {
		"name": "Shed Shell",
		"paleo_alias": "Shed Shell",
		"category": "utility",
		"bypass_trap": true,
		"callout": "SHED SHELL",
		"color": Color(0.86, 0.78, 0.62),
		"desc": "Allows switching out even against Shadow Tag, Arena Trap, or Mean Look.",
	},
	"suppressor_plate": {
		"name": "Syndicate Suppressor Plate",
		"paleo_alias": "Suppressor Plate",
		"category": "defense",
		"armored_form": true,
		"incoming_dmg_mult": 0.90,
		"blocks_crits": true,
		"callout": "ARMORED PLATE!",
		"color": Color(0.86, 0.30, 0.34),
		"desc": "Reversible Obsidian Syndicate (Talon Unit) armor relic: transforms holder into ARMORED form (+DEF/+SP.DEF, crit immunity).",
	},

	# --- Primal, Origin & Mega Legendary Relics ---
	"red_orb": {
		"name": "Red Orb", "paleo_alias": "Red Orb", "category": "legendary_relic",
		"boost_types": ["Fire", "Ground"], "type_dmg_mult": 1.15,
		"callout": "PRIMAL REVERSION!", "color": Color("#FF5828"),
		"desc": "Awakens Primal Groudon automatically upon entering battle with Desolate Land.",
	},
	"blue_orb": {
		"name": "Blue Orb", "paleo_alias": "Blue Orb", "category": "legendary_relic",
		"boost_types": ["Water"], "type_dmg_mult": 1.15,
		"callout": "PRIMAL REVERSION!", "color": Color("#38A4FF"),
		"desc": "Awakens Primal Kyogre automatically upon entering battle with Primordial Sea.",
	},
	"jade_orb": {
		"name": "Jade Orb", "paleo_alias": "Jade Orb", "category": "legendary_relic",
		"boost_types": ["Dragon", "Flying"], "type_dmg_mult": 1.15,
		"callout": "EMERALD ASCENT!", "color": Color("#38E88C"),
		"desc": "Resonates with Rayquaza's emerald ozone core (+15% Dragon/Flying power & Mega Ascent readiness).",
	},
	"adamant_crystal": {
		"name": "Adamant Crystal", "paleo_alias": "Adamant Crystal", "category": "legendary_relic",
		"boost_types": ["Steel", "Dragon"], "type_dmg_mult": 1.20,
		"callout": "ORIGIN FORM!", "color": Color("#48C4FF"),
		"desc": "Resonates with Dialga on equip to assume Dialga-Origin Forme (+20% Dragon/Steel).",
	},
	"lustrous_globe": {
		"name": "Lustrous Globe", "paleo_alias": "Lustrous Globe", "category": "legendary_relic",
		"boost_types": ["Water", "Dragon"], "type_dmg_mult": 1.20,
		"callout": "ORIGIN FORM!", "color": Color("#F478DF"),
		"desc": "Resonates with Palkia on equip to assume Palkia-Origin Forme (+20% Water/Dragon).",
	},
	"griseous_core": {
		"name": "Griseous Core", "paleo_alias": "Griseous Core", "category": "legendary_relic",
		"boost_types": ["Ghost", "Dragon"], "type_dmg_mult": 1.20,
		"callout": "ORIGIN FORM!", "color": Color("#E03858"),
		"desc": "Resonates with Giratina on equip to assume Giratina-Origin Forme (+20% Ghost/Dragon).",
	},
	"suppressor_armor": {
		"name": "Suppressor Armor", "paleo_alias": "Suppressor Armor", "category": "legendary_relic",
		"incoming_dmg_mult": 0.90, "blocks_crits": true, "armored_form": true,
		"callout": "ARMORED MEWTWO!", "color": Color("#94B8E8"),
		"desc": "Transforms Mewtwo into Armored Mewtwo (Psychic/Steel) on equip with crit immunity and -10% damage taken.",
	},
	"shadow_core": {
		"name": "Shadow Core", "paleo_alias": "Shadow Core", "category": "legendary_relic",
		"is_shadow_relic": true,
		"callout": "SHADOW AURA!", "color": Color("#9E34E8"),
		"desc": "Resonates with Lugia, Ho-Oh, or Dialga once defeated in the Corrupted Rift to toggle their Shadow/Primal form (+20% dmg / -10% Def & SpD).",
	},
	"mewtwonite_x": {
		"name": "Mewtwonite X", "paleo_alias": "Mewtwonite X", "category": "legendary_relic",
		"is_mega_stone": true, "mega_species_id": "mewtwo", "mega_form_id": "mewtwo_mega_x",
		"icon_path": "res://assets/ui/icons/mewtwonite_x.png",
		"callout": "MEGA MEWTWO X!", "color": Color("#5894FF"),
		"desc": "Allows Mewtwo to Mega Evolve into Mega Mewtwo X via [R] MEGA (replaces Primal Awakening).",
	},
	"mewtwonite_y": {
		"name": "Mewtwonite Y", "paleo_alias": "Mewtwonite Y", "category": "legendary_relic",
		"is_mega_stone": true, "mega_species_id": "mewtwo", "mega_form_id": "mewtwo_mega_y",
		"icon_path": "res://assets/ui/icons/mewtwonite_y.png",
		"callout": "MEGA MEWTWO Y!", "color": Color("#E268FF"),
		"desc": "Allows Mewtwo to Mega Evolve into Mega Mewtwo Y via [R] MEGA (replaces Primal Awakening).",
	},
	# --- 43 Classic & Legendary Mega Stones ---
	"venusaurite": { "name": "Venusaurite", "paleo_alias": "Venusaurite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "venusaur", "mega_form_id": "venusaur_mega", "icon_path": "res://assets/ui/icons/venusaurite.png", "callout": "MEGA VENUSAUR!", "color": Color("#3CE87A"), "desc": "Allows Venusaur to Mega Evolve into Mega Venusaur via [R] MEGA (replaces Primal Awakening)." },
	"charizardite_x": { "name": "Charizardite X", "paleo_alias": "Charizardite X", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "charizard", "mega_form_id": "charizard_mega_x", "icon_path": "res://assets/ui/icons/charizardite_x.png", "callout": "MEGA CHARIZARD X!", "color": Color("#3AC8FF"), "desc": "Allows Charizard to Mega Evolve into Mega Charizard X via [R] MEGA (replaces Primal Awakening)." },
	"charizardite_y": { "name": "Charizardite Y", "paleo_alias": "Charizardite Y", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "charizard", "mega_form_id": "charizard_mega_y", "icon_path": "res://assets/ui/icons/charizardite_y.png", "callout": "MEGA CHARIZARD Y!", "color": Color("#FF6E2C"), "desc": "Allows Charizard to Mega Evolve into Mega Charizard Y via [R] MEGA (replaces Primal Awakening)." },
	"blastoisinite": { "name": "Blastoisinite", "paleo_alias": "Blastoisinite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "blastoise", "mega_form_id": "blastoise_mega", "icon_path": "res://assets/ui/icons/blastoisinite.png", "callout": "MEGA BLASTOISE!", "color": Color("#3C94FF"), "desc": "Allows Blastoise to Mega Evolve into Mega Blastoise via [R] MEGA (replaces Primal Awakening)." },
	"beedrillite": { "name": "Beedrillite", "paleo_alias": "Beedrillite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "beedrill", "mega_form_id": "beedrill_mega", "icon_path": "res://assets/ui/icons/beedrillite.png", "callout": "MEGA BEEDRILL!", "color": Color("#FFD638"), "desc": "Allows Beedrill to Mega Evolve into Mega Beedrill via [R] MEGA (replaces Primal Awakening)." },
	"pidgeotite": { "name": "Pidgeotite", "paleo_alias": "Pidgeotite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "pidgeot", "mega_form_id": "pidgeot_mega", "icon_path": "res://assets/ui/icons/pidgeotite.png", "callout": "MEGA PIDGEOT!", "color": Color("#FF6070"), "desc": "Allows Pidgeot to Mega Evolve into Mega Pidgeot via [R] MEGA (replaces Primal Awakening)." },
	"alakazite": { "name": "Alakazite", "paleo_alias": "Alakazite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "alakazam", "mega_form_id": "alakazam_mega", "icon_path": "res://assets/ui/icons/alakazite.png", "callout": "MEGA ALAKAZAM!", "color": Color("#F4C844"), "desc": "Allows Alakazam to Mega Evolve into Mega Alakazam via [R] MEGA (replaces Primal Awakening)." },
	"slowbronite": { "name": "Slowbronite", "paleo_alias": "Slowbronite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "slowbro", "mega_form_id": "slowbro_mega", "icon_path": "res://assets/ui/icons/slowbronite.png", "callout": "MEGA SLOWBRO!", "color": Color("#F48CB2"), "desc": "Allows Slowbro to Mega Evolve into Mega Slowbro via [R] MEGA (replaces Primal Awakening)." },
	"gengarite": { "name": "Gengarite", "paleo_alias": "Gengarite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "gengar", "mega_form_id": "gengar_mega", "icon_path": "res://assets/ui/icons/gengarite.png", "callout": "MEGA GENGAR!", "color": Color("#A258FF"), "desc": "Allows Gengar to Mega Evolve into Mega Gengar via [R] MEGA (replaces Primal Awakening)." },
	"kangaskhanite": { "name": "Kangaskhanite", "paleo_alias": "Kangaskhanite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "kangaskhan", "mega_form_id": "kangaskhan_mega", "icon_path": "res://assets/ui/icons/kangaskhanite.png", "callout": "MEGA KANGASKHAN!", "color": Color("#E8BA78"), "desc": "Allows Kangaskhan to Mega Evolve into Mega Kangaskhan via [R] MEGA (replaces Primal Awakening)." },
	"pinsirite": { "name": "Pinsirite", "paleo_alias": "Pinsirite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "pinsir", "mega_form_id": "pinsir_mega", "icon_path": "res://assets/ui/icons/pinsirite.png", "callout": "MEGA PINSIR!", "color": Color("#D8A860"), "desc": "Allows Pinsir to Mega Evolve into Mega Pinsir via [R] MEGA (replaces Primal Awakening)." },
	"gyaradosite": { "name": "Gyaradosite", "paleo_alias": "Gyaradosite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "gyarados", "mega_form_id": "gyarados_mega", "icon_path": "res://assets/ui/icons/gyaradosite.png", "callout": "MEGA GYARADOS!", "color": Color("#3A88FF"), "desc": "Allows Gyarados to Mega Evolve into Mega Gyarados via [R] MEGA (replaces Primal Awakening)." },
	"aerodactylite": { "name": "Aerodactylite", "paleo_alias": "Aerodactylite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "aerodactyl", "mega_form_id": "aerodactyl_mega", "icon_path": "res://assets/ui/icons/aerodactylite.png", "callout": "MEGA AERODACTYL!", "color": Color("#A292C8"), "desc": "Allows Aerodactyl to Mega Evolve into Mega Aerodactyl via [R] MEGA (replaces Primal Awakening)." },
	"ampharosite": { "name": "Ampharosite", "paleo_alias": "Ampharosite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "ampharos", "mega_form_id": "ampharos_mega", "icon_path": "res://assets/ui/icons/ampharosite.png", "callout": "MEGA AMPHAROS!", "color": Color("#FFE048"), "desc": "Allows Ampharos to Mega Evolve into Mega Ampharos via [R] MEGA (replaces Primal Awakening)." },
	"steelixite": { "name": "Steelixite", "paleo_alias": "Steelixite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "steelix", "mega_form_id": "steelix_mega", "icon_path": "res://assets/ui/icons/steelixite.png", "callout": "MEGA STEELIX!", "color": Color("#8CE8FF"), "desc": "Allows Steelix to Mega Evolve into Mega Steelix via [R] MEGA (replaces Primal Awakening)." },
	"scizorite": { "name": "Scizorite", "paleo_alias": "Scizorite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "scizor", "mega_form_id": "scizor_mega", "icon_path": "res://assets/ui/icons/scizorite.png", "callout": "MEGA SCIZOR!", "color": Color("#FF4444"), "desc": "Allows Scizor to Mega Evolve into Mega Scizor via [R] MEGA (replaces Primal Awakening)." },
	"heracronite": { "name": "Heracronite", "paleo_alias": "Heracronite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "heracross", "mega_form_id": "heracross_mega", "icon_path": "res://assets/ui/icons/heracronite.png", "callout": "MEGA HERACROSS!", "color": Color("#4884FF"), "desc": "Allows Heracross to Mega Evolve into Mega Heracross via [R] MEGA (replaces Primal Awakening)." },
	"houndoominite": { "name": "Houndoominite", "paleo_alias": "Houndoominite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "houndoom", "mega_form_id": "houndoom_mega", "icon_path": "res://assets/ui/icons/houndoominite.png", "callout": "MEGA HOUNDOOM!", "color": Color("#FF5A2C"), "desc": "Allows Houndoom to Mega Evolve into Mega Houndoom via [R] MEGA (replaces Primal Awakening)." },
	"tyranitarite": { "name": "Tyranitarite", "paleo_alias": "Tyranitarite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "tyranitar", "mega_form_id": "tyranitar_mega", "icon_path": "res://assets/ui/icons/tyranitarite.png", "callout": "MEGA TYRANITAR!", "color": Color("#78D064"), "desc": "Allows Tyranitar to Mega Evolve into Mega Tyranitar via [R] MEGA (replaces Primal Awakening)." },
	"sceptilite": { "name": "Sceptilite", "paleo_alias": "Sceptilite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "sceptile", "mega_form_id": "sceptile_mega", "icon_path": "res://assets/ui/icons/sceptilite.png", "callout": "MEGA SCEPTILE!", "color": Color("#3AE87C"), "desc": "Allows Sceptile to Mega Evolve into Mega Sceptile via [R] MEGA (replaces Primal Awakening)." },
	"blazikenite": { "name": "Blazikenite", "paleo_alias": "Blazikenite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "blaziken", "mega_form_id": "blaziken_mega", "icon_path": "res://assets/ui/icons/blazikenite.png", "callout": "MEGA BLAZIKEN!", "color": Color("#FF5634"), "desc": "Allows Blaziken to Mega Evolve into Mega Blaziken via [R] MEGA (replaces Primal Awakening)." },
	"swampertite": { "name": "Swampertite", "paleo_alias": "Swampertite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "swampert", "mega_form_id": "swampert_mega", "icon_path": "res://assets/ui/icons/swampertite.png", "callout": "MEGA SWAMPERT!", "color": Color("#449EFF"), "desc": "Allows Swampert to Mega Evolve into Mega Swampert via [R] MEGA (replaces Primal Awakening)." },
	"gardevoirite": { "name": "Gardevoirite", "paleo_alias": "Gardevoirite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "gardevoir", "mega_form_id": "gardevoir_mega", "icon_path": "res://assets/ui/icons/gardevoirite.png", "callout": "MEGA GARDEVOIR!", "color": Color("#FF88C8"), "desc": "Allows Gardevoir to Mega Evolve into Mega Gardevoir via [R] MEGA (replaces Primal Awakening)." },
	"sablenite": { "name": "Sablenite", "paleo_alias": "Sablenite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "sableye", "mega_form_id": "sableye_mega", "icon_path": "res://assets/ui/icons/sablenite.png", "callout": "MEGA SABLEYE!", "color": Color("#FF3C64"), "desc": "Allows Sableye to Mega Evolve into Mega Sableye via [R] MEGA (replaces Primal Awakening)." },
	"mawilite": { "name": "Mawilite", "paleo_alias": "Mawilite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "mawile", "mega_form_id": "mawile_mega", "icon_path": "res://assets/ui/icons/mawilite.png", "callout": "MEGA MAWILE!", "color": Color("#FF74B8"), "desc": "Allows Mawile to Mega Evolve into Mega Mawile via [R] MEGA (replaces Primal Awakening)." },
	"aggronite": { "name": "Aggronite", "paleo_alias": "Aggronite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "aggron", "mega_form_id": "aggron_mega", "icon_path": "res://assets/ui/icons/aggronite.png", "callout": "MEGA AGGRON!", "color": Color("#8AD8F4"), "desc": "Allows Aggron to Mega Evolve into Mega Aggron via [R] MEGA (replaces Primal Awakening)." },
	"medichamite": { "name": "Medichamite", "paleo_alias": "Medichamite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "medicham", "mega_form_id": "medicham_mega", "icon_path": "res://assets/ui/icons/medichamite.png", "callout": "MEGA MEDICHAM!", "color": Color("#FF5488"), "desc": "Allows Medicham to Mega Evolve into Mega Medicham via [R] MEGA (replaces Primal Awakening)." },
	"manectite": { "name": "Manectite", "paleo_alias": "Manectite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "manectric", "mega_form_id": "manectric_mega", "icon_path": "res://assets/ui/icons/manectite.png", "callout": "MEGA MANECTRIC!", "color": Color("#FFE440"), "desc": "Allows Manectric to Mega Evolve into Mega Manectric via [R] MEGA (replaces Primal Awakening)." },
	"sharpedonite": { "name": "Sharpedonite", "paleo_alias": "Sharpedonite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "sharpedo", "mega_form_id": "sharpedo_mega", "icon_path": "res://assets/ui/icons/sharpedonite.png", "callout": "MEGA SHARPEDO!", "color": Color("#3E84FF"), "desc": "Allows Sharpedo to Mega Evolve into Mega Sharpedo via [R] MEGA (replaces Primal Awakening)." },
	"cameruptite": { "name": "Cameruptite", "paleo_alias": "Cameruptite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "camerupt", "mega_form_id": "camerupt_mega", "icon_path": "res://assets/ui/icons/cameruptite.png", "callout": "MEGA CAMERUPT!", "color": Color("#FF6430"), "desc": "Allows Camerupt to Mega Evolve into Mega Camerupt via [R] MEGA (replaces Primal Awakening)." },
	"altarianite": { "name": "Altarianite", "paleo_alias": "Altarianite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "altaria", "mega_form_id": "altaria_mega", "icon_path": "res://assets/ui/icons/altarianite.png", "callout": "MEGA ALTARIA!", "color": Color("#88D8FF"), "desc": "Allows Altaria to Mega Evolve into Mega Altaria via [R] MEGA (replaces Primal Awakening)." },
	"banettite": { "name": "Banettite", "paleo_alias": "Banettite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "banette", "mega_form_id": "banette_mega", "icon_path": "res://assets/ui/icons/banettite.png", "callout": "MEGA BANETTE!", "color": Color("#9E78F0"), "desc": "Allows Banette to Mega Evolve into Mega Banette via [R] MEGA (replaces Primal Awakening)." },
	"absolite": { "name": "Absolite", "paleo_alias": "Absolite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "absol", "mega_form_id": "absol_mega", "icon_path": "res://assets/ui/icons/absolite.png", "callout": "MEGA ABSOL!", "color": Color("#E8F0FF"), "desc": "Allows Absol to Mega Evolve into Mega Absol via [R] MEGA (replaces Primal Awakening)." },
	"glalitite": { "name": "Glalitite", "paleo_alias": "Glalitite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "glalie", "mega_form_id": "glalie_mega", "icon_path": "res://assets/ui/icons/glalitite.png", "callout": "MEGA GLALIE!", "color": Color("#84ECFF"), "desc": "Allows Glalie to Mega Evolve into Mega Glalie via [R] MEGA (replaces Primal Awakening)." },
	"salamencite": { "name": "Salamencite", "paleo_alias": "Salamencite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "salamence", "mega_form_id": "salamence_mega", "icon_path": "res://assets/ui/icons/salamencite.png", "callout": "MEGA SALAMENCE!", "color": Color("#48A2FF"), "desc": "Allows Salamence to Mega Evolve into Mega Salamence via [R] MEGA (replaces Primal Awakening)." },
	"metagrossite": { "name": "Metagrossite", "paleo_alias": "Metagrossite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "metagross", "mega_form_id": "metagross_mega", "icon_path": "res://assets/ui/icons/metagrossite.png", "callout": "MEGA METAGROSS!", "color": Color("#76B6F8"), "desc": "Allows Metagross to Mega Evolve into Mega Metagross via [R] MEGA (replaces Primal Awakening)." },
	"latiasite": { "name": "Latiasite", "paleo_alias": "Latiasite", "category": "legendary_relic", "is_mega_stone": true, "mega_species_id": "latias", "mega_form_id": "latias_mega", "icon_path": "res://assets/ui/icons/latiasite.png", "callout": "MEGA LATIAS!", "color": Color("#C47AFF"), "desc": "Allows Latias to Mega Evolve into Mega Latias via [R] MEGA (replaces Primal Awakening)." },
	"latiosite": { "name": "Latiosite", "paleo_alias": "Latiosite", "category": "legendary_relic", "is_mega_stone": true, "mega_species_id": "latios", "mega_form_id": "latios_mega", "icon_path": "res://assets/ui/icons/latiosite.png", "callout": "MEGA LATIOS!", "color": Color("#7898FF"), "desc": "Allows Latios to Mega Evolve into Mega Latios via [R] MEGA (replaces Primal Awakening)." },
	"lopunnite": { "name": "Lopunnite", "paleo_alias": "Lopunnite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "lopunny", "mega_form_id": "lopunny_mega", "icon_path": "res://assets/ui/icons/lopunnite.png", "callout": "MEGA LOPUNNY!", "color": Color("#E8B078"), "desc": "Allows Lopunny to Mega Evolve into Mega Lopunny via [R] MEGA (replaces Primal Awakening)." },
	"garchompite": { "name": "Garchompite", "paleo_alias": "Garchompite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "garchomp", "mega_form_id": "garchomp_mega", "icon_path": "res://assets/ui/icons/garchompite.png", "callout": "MEGA GARCHOMP!", "color": Color("#4E7CE8"), "desc": "Allows Garchomp to Mega Evolve into Mega Garchomp via [R] MEGA (replaces Primal Awakening)." },
	"lucarionite": { "name": "Lucarionite", "paleo_alias": "Lucarionite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "lucario", "mega_form_id": "lucario_mega", "icon_path": "res://assets/ui/icons/lucarionite.png", "callout": "MEGA LUCARIO!", "color": Color("#48A4FF"), "desc": "Allows Lucario to Mega Evolve into Mega Lucario via [R] MEGA (replaces Primal Awakening)." },
	"galladite": { "name": "Galladite", "paleo_alias": "Galladite", "category": "mega_stone", "is_mega_stone": true, "mega_species_id": "gallade", "mega_form_id": "gallade_mega", "icon_path": "res://assets/ui/icons/galladite.png", "callout": "MEGA GALLADE!", "color": Color("#52EA9C"), "desc": "Allows Gallade to Mega Evolve into Mega Gallade via [R] MEGA (replaces Primal Awakening)." },
	"diancite": { "name": "Diancite", "paleo_alias": "Diancite", "category": "legendary_relic", "is_mega_stone": true, "mega_species_id": "diancie", "mega_form_id": "diancie_mega", "icon_path": "res://assets/ui/icons/diancite.png", "callout": "MEGA DIANCIE!", "color": Color("#FFA0D8"), "desc": "Allows Diancie to Mega Evolve into Mega Diancie via [R] MEGA (replaces Primal Awakening)." },
	"ultranecrozium_z": {
		"name": "Ultranecrozium Z", "paleo_alias": "Ultranecrozium Z", "category": "legendary_relic",
		"boost_types": ["Psychic", "Dragon"], "type_dmg_mult": 1.15,
		"callout": "ULTRA BURST!", "color": Color("#FFF068"),
		"desc": "Triggers Ultra Burst on battle entry or PRML when held by Dusk Mane or Dawn Wings Necrozma, awakening Ultra Necrozma and Light That Burns the Sky.",
	},
	"ultranecrozium_relic": {
		"name": "Ultranecrozium Relic", "paleo_alias": "Ultranecrozium Relic", "category": "legendary_relic",
		"boost_types": ["Psychic", "Dragon"], "type_dmg_mult": 1.15,
		"callout": "ULTRA BURST!", "color": Color("#FFE658"),
		"desc": "Triggers Ultra Burst on battle entry or PRML when held by Dusk Mane or Dawn Wings Necrozma.",
	},

	# --- All 17 Arceus Multitype Elemental Plates (+20% Elemental Power + Arceus Type/Shader/Judgment Tint) ---
	"flame_plate":  { "name": "Flame Plate",  "paleo_alias": "Flame Plate",  "category": "arceus_plate", "boost_types": ["Fire"],     "type_dmg_mult": 1.20, "color": Color("#F05832"), "desc": "Fire-attuned Mythic Plate (+20% Fire; shifts Arceus & Judgment to Fire)." },
	"splash_plate": { "name": "Splash Plate", "paleo_alias": "Splash Plate", "category": "arceus_plate", "boost_types": ["Water"],    "type_dmg_mult": 1.20, "color": Color("#3E96F4"), "desc": "Water-attuned Mythic Plate (+20% Water; shifts Arceus & Judgment to Water)." },
	"zap_plate":    { "name": "Zap Plate",    "paleo_alias": "Zap Plate",    "category": "arceus_plate", "boost_types": ["Electric"], "type_dmg_mult": 1.20, "color": Color("#F6CE30"), "desc": "Electric-attuned Mythic Plate (+20% Electric; shifts Arceus & Judgment to Electric)." },
	"meadow_plate": { "name": "Meadow Plate", "paleo_alias": "Meadow Plate", "category": "arceus_plate", "boost_types": ["Grass"],    "type_dmg_mult": 1.20, "color": Color("#4EC85A"), "desc": "Grass-attuned Mythic Plate (+20% Grass; shifts Arceus & Judgment to Grass)." },
	"icicle_plate": { "name": "Icicle Plate", "paleo_alias": "Icicle Plate", "category": "arceus_plate", "boost_types": ["Ice"],      "type_dmg_mult": 1.20, "color": Color("#74E2F0"), "desc": "Ice-attuned Mythic Plate (+20% Ice; shifts Arceus & Judgment to Ice)." },
	"fist_plate":   { "name": "Fist Plate",   "paleo_alias": "Fist Plate",   "category": "arceus_plate", "boost_types": ["Fighting"], "type_dmg_mult": 1.20, "color": Color("#C84838"), "desc": "Fighting-attuned Mythic Plate (+20% Fighting; shifts Arceus & Judgment to Fighting)." },
	"toxic_plate":  { "name": "Toxic Plate",  "paleo_alias": "Toxic Plate",  "category": "arceus_plate", "boost_types": ["Poison"],   "type_dmg_mult": 1.20, "color": Color("#A648C8"), "desc": "Poison-attuned Mythic Plate (+20% Poison; shifts Arceus & Judgment to Poison)." },
	"earth_plate":  { "name": "Earth Plate",  "paleo_alias": "Earth Plate",  "category": "arceus_plate", "boost_types": ["Ground"],   "type_dmg_mult": 1.20, "color": Color("#D4A44C"), "desc": "Ground-attuned Mythic Plate (+20% Ground; shifts Arceus & Judgment to Ground)." },
	"sky_plate":    { "name": "Sky Plate",    "paleo_alias": "Sky Plate",    "category": "arceus_plate", "boost_types": ["Flying"],   "type_dmg_mult": 1.20, "color": Color("#8CA6F8"), "desc": "Flying-attuned Mythic Plate (+20% Flying; shifts Arceus & Judgment to Flying)." },
	"mind_plate":   { "name": "Mind Plate",   "paleo_alias": "Mind Plate",   "category": "arceus_plate", "boost_types": ["Psychic"],  "type_dmg_mult": 1.20, "color": Color("#F85896"), "desc": "Psychic-attuned Mythic Plate (+20% Psychic; shifts Arceus & Judgment to Psychic)." },
	"insect_plate": { "name": "Insect Plate", "paleo_alias": "Insect Plate", "category": "arceus_plate", "boost_types": ["Bug"],      "type_dmg_mult": 1.20, "color": Color("#9AB82E"), "desc": "Bug-attuned Mythic Plate (+20% Bug; shifts Arceus & Judgment to Bug)." },
	"stone_plate":  { "name": "Stone Plate",  "paleo_alias": "Stone Plate",  "category": "arceus_plate", "boost_types": ["Rock"],     "type_dmg_mult": 1.20, "color": Color("#B89A48"), "desc": "Rock-attuned Mythic Plate (+20% Rock; shifts Arceus & Judgment to Rock)." },
	"spooky_plate": { "name": "Spooky Plate", "paleo_alias": "Spooky Plate", "category": "arceus_plate", "boost_types": ["Ghost"],    "type_dmg_mult": 1.20, "color": Color("#6E52A4"), "desc": "Ghost-attuned Mythic Plate (+20% Ghost; shifts Arceus & Judgment to Ghost)." },
	"draco_plate":  { "name": "Draco Plate",  "paleo_alias": "Draco Plate",  "category": "arceus_plate", "boost_types": ["Dragon"],   "type_dmg_mult": 1.20, "color": Color("#6C46F4"), "desc": "Dragon-attuned Mythic Plate (+20% Dragon; shifts Arceus & Judgment to Dragon)." },
	"dread_plate":  { "name": "Dread Plate",  "paleo_alias": "Dread Plate",  "category": "arceus_plate", "boost_types": ["Dark"],     "type_dmg_mult": 1.20, "color": Color("#4C4054"), "desc": "Dark-attuned Mythic Plate (+20% Dark; shifts Arceus & Judgment to Dark)." },
	"iron_plate":   { "name": "Iron Plate",   "paleo_alias": "Iron Plate",   "category": "arceus_plate", "boost_types": ["Steel"],    "type_dmg_mult": 1.20, "color": Color("#A2AEBE"), "desc": "Steel-attuned Mythic Plate (+20% Steel; shifts Arceus & Judgment to Steel)." },
	"pixie_plate":  { "name": "Pixie Plate",  "paleo_alias": "Pixie Plate",  "category": "arceus_plate", "boost_types": ["Fairy"],    "type_dmg_mult": 1.20, "color": Color("#F48EC4"), "desc": "Fairy-attuned Mythic Plate (+20% Fairy; shifts Arceus & Judgment to Fairy)." },
	# --- Amber Hollow Exclusive Relics ---
	"amber_claw":    { "name": "Amber Claw",    "paleo_alias": "Amber Claw",    "category": "offense", "crit_stage_bonus": 1, "phys_atk_mult": 1.12, "color": Color("#FFBE3B"), "desc": "Fossilized raptor talon (+1 Crit stage & +12% Physical Attack)." },
	"obsidian_lens": { "name": "Obsidian Lens", "paleo_alias": "Obsidian Lens", "category": "offense", "crit_stage_bonus": 1, "sp_atk_mult": 1.12, "color": Color("#9D4EDD"), "desc": "Volcanic glass focus lens (+1 Crit stage & +12% Special Attack)." },
	"tidal_shell":   { "name": "Tidal Shell",   "paleo_alias": "Tidal Shell",   "category": "sustain", "boost_types": ["Water"], "type_dmg_mult": 1.20, "regen_ratio": 0.03, "color": Color("#48CAE4"), "desc": "Ancient ammonite shell (+20% Water power & 3% periodic HP recovery)." },
	"focus_fossil":  { "name": "Focus Fossil",  "paleo_alias": "Focus Fossil",  "category": "defense", "survive_full_hp": true, "boost_types": ["Rock", "Ground"], "type_dmg_mult": 1.12, "color": Color("#C8964E"), "desc": "Endures one lethal hit from full HP and boosts Rock/Ground moves by 12%." },
	# --- Classic Homage Signature Relics ---
	"red_scale":        { "name": "Red Scale",        "paleo_alias": "Red Scale",        "category": "offense", "boost_types": ["Water", "Dragon"], "type_dmg_mult": 1.15, "color": Color("#E2383E"), "desc": "A gleaming crimson scale shed by the legendary red serpent of Tideglass Cove (+15% Water/Dragon power)." },
	"sun_forged_relic": { "name": "Sun-Forged Relic", "paleo_alias": "Sun-Forged Relic", "category": "offense", "boost_types": ["Fire", "Bug"], "type_dmg_mult": 1.15, "primal_charge_mult": 1.12, "color": Color("#FF9436"), "desc": "Champion Alder's blazing keepsake (+15% Fire/Bug power and +12% Primal Charge)." },
	# --- Ambree (#494) Held Evolution Items (+20% Type Power) ---
	"black_belt":    { "name": "Black Belt",    "paleo_alias": "Black Belt",    "category": "offense", "boost_types": ["Fighting"], "type_dmg_mult": 1.20, "color": Color("#C84838"), "desc": "+20% Fighting power. Evolves Ambree into Brawbreon at Level 30+." },
	"poison_barb":   { "name": "Poison Barb",   "paleo_alias": "Poison Barb",   "category": "offense", "boost_types": ["Poison"],   "type_dmg_mult": 1.20, "color": Color("#A648C8"), "desc": "+20% Poison power. Evolves Ambree into Venobreon at Level 30+." },
	"soft_sand":     { "name": "Soft Sand",     "paleo_alias": "Soft Sand",     "category": "offense", "boost_types": ["Ground"],   "type_dmg_mult": 1.20, "color": Color("#D4A44C"), "desc": "+20% Ground power. Evolves Ambree into Terrabreon at Level 30+." },
	"silver_powder": { "name": "Silver Powder", "paleo_alias": "Silver Powder", "category": "offense", "boost_types": ["Bug"],      "type_dmg_mult": 1.20, "color": Color("#9AB82E"), "desc": "+20% Bug power. Evolves Ambree into Chitinbreon at Level 30+." },
	"spell_tag":     { "name": "Spell Tag",     "paleo_alias": "Spell Tag",     "category": "offense", "boost_types": ["Ghost"],    "type_dmg_mult": 1.20, "color": Color("#6E52A4"), "desc": "+20% Ghost power. Evolves Ambree into Spectbreon at Night (Level 30+)." },
	"dragon_scale":  { "name": "Dragon Scale",  "paleo_alias": "Dragon Scale",  "category": "offense", "boost_types": ["Dragon"],   "type_dmg_mult": 1.20, "color": Color("#6C46F4"), "desc": "+20% Dragon power. Evolves Ambree into Dracobreon at Level 30+." },
	"metal_coat":    { "name": "Metal Coat",    "paleo_alias": "Metal Coat",    "category": "offense", "boost_types": ["Steel"],    "type_dmg_mult": 1.20, "color": Color("#A2AEBE"), "desc": "+20% Steel power. Evolves Ambree into Ferrobreon at Level 30+." },
}


static func normalize_id(item_id: String) -> String:
	return item_id.strip_edges().to_lower().replace(" ", "_")


static func ensure_json_relics_loaded() -> void:
	if _json_relics_loaded:
		return
	_json_relics_loaded = true
	_json_relics_cache.clear()
	if not FileAccess.file_exists(HELD_RELICS_JSON_PATH):
		return
	var raw := FileAccess.get_file_as_string(HELD_RELICS_JSON_PATH)
	if raw.strip_edges().is_empty():
		return
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		var relics_var: Variant = (parsed as Dictionary).get("relics", {})
		if relics_var is Dictionary:
			for k in (relics_var as Dictionary).keys():
				var row_var: Variant = (relics_var as Dictionary)[k]
				if row_var is Dictionary:
					var d := (row_var as Dictionary).duplicate(true)
					d["name"] = str(d.get("display_name", str(k).capitalize()))
					var col_hex := str(d.get("color_hex", "#F4A236"))
					d["color"] = Color(col_hex)
					_json_relics_cache[normalize_id(str(k))] = d


static func reload_json_relics() -> void:
	_json_relics_loaded = false
	ensure_json_relics_loaded()


static func get_superboss_relic_catalog() -> Dictionary:
	ensure_json_relics_loaded()
	return _json_relics_cache.duplicate(true)


static func get_relic_icon_texture(item_id: String) -> Texture2D:
	var norm_id := normalize_id(item_id)
	var data := get_relic_data(norm_id)
	var candidates: Array[String] = []
	var ui_path := "res://assets/ui/icons/%s.png" % norm_id
	candidates.append(ui_path)
	var data_path := str(data.get("icon_path", "")).strip_edges()
	if not data_path.is_empty() and not candidates.has(data_path):
		candidates.append(data_path)
	var legacy_path := "res://assets/icons/relics/%s.png" % norm_id
	if not candidates.has(legacy_path):
		candidates.append(legacy_path)
	for icon_path in candidates:
		if ResourceLoader.exists(icon_path):
			var loaded := ResourceLoader.load(icon_path)
			if loaded is Texture2D:
				return loaded as Texture2D
		var abs_p := ProjectSettings.globalize_path(icon_path)
		if FileAccess.file_exists(abs_p):
			var img := Image.new()
			if img.load(abs_p) == OK:
				return ImageTexture.create_from_image(img)
	return null


static func has_relic_def(item_id: String) -> bool:
	ensure_json_relics_loaded()
	var key := normalize_id(item_id)
	return RELICS.has(key) or _json_relics_cache.has(key)


static func get_relic_data(item_id: String) -> Dictionary:
	ensure_json_relics_loaded()
	var key := normalize_id(item_id)
	if _json_relics_cache.has(key):
		var out_j: Dictionary = (_json_relics_cache[key] as Dictionary).duplicate(true)
		if str(out_j.get("icon_path", "")).is_empty():
			out_j["icon_path"] = "res://assets/ui/icons/%s.png" % key
		return out_j
	if RELICS.has(key):
		var out_r: Dictionary = (RELICS[key] as Dictionary).duplicate(true)
		out_r["icon_path"] = "res://assets/ui/icons/%s.png" % key
		return out_r
	return {}


static func blocks_stat_drops(battler: ArenaBattler) -> bool:
	if battler == null:
		return false
	var data := get_relic_data(battler.get_held_item_id())
	return bool(data.get("blocks_stat_drops", false))


static func get_primal_charge_mult(battler: ArenaBattler) -> float:
	if battler == null:
		return 1.0
	var data := get_relic_data(battler.get_held_item_id())
	if data.is_empty():
		return 1.0
	return maxf(0.1, float(data.get("primal_charge_mult", 1.0)))


static func get_crit_stage_bonus(battler: ArenaBattler) -> int:
	if battler == null:
		return 0
	var data := get_relic_data(battler.get_held_item_id())
	if data.is_empty():
		return 0
	var bonus := int(data.get("crit_stage_bonus", 0))
	var low_hp_bonus := int(data.get("low_hp_crit_stage", 0))
	if low_hp_bonus > 0 and battler.max_hp > 0 and float(battler.hp) / float(battler.max_hp) <= 0.50:
		bonus += low_hp_bonus
	return bonus


static func ignores_burn_atk_drop(battler: ArenaBattler) -> bool:
	if battler == null:
		return false
	var data := get_relic_data(battler.get_held_item_id())
	return bool(data.get("ignore_burn_atk_drop", false))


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


static func has_damp_amber_shard(battler: ArenaBattler) -> bool:
	if battler == null:
		return false
	var data := get_relic_data(battler.get_held_item_id())
	return bool(data.get("extends_tropical_rain", false))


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
			# Choice Band (1.4x Atk) / Choice Specs (1.4x Sp.Atk) / Amber Claw / Obsidian Lens
			if move_data.category == MoveVFXData.Category.PHYSICAL and float(a_def.get("phys_atk_mult", 1.0)) > 1.0:
				result["atk_mult"] = float(result["atk_mult"]) * float(a_def["phys_atk_mult"])
			elif move_data.category == MoveVFXData.Category.SPECIAL:
				var sp_m: float = float(a_def.get("spec_atk_mult", a_def.get("sp_atk_mult", 1.0)))
				if sp_m > 1.0:
					result["atk_mult"] = float(result["atk_mult"]) * sp_m

			# Life Orb (1.3x all moves) & Primal Fang (1.15x all moves)
			var dm: float = float(a_def.get("dmg_mult", 1.0))
			if dm != 1.0:
				result["damage_mult"] = float(result["damage_mult"]) * dm
			if a_id == "life_orb":
				result["life_orb_active"] = true

			# Resonance Amp (+15% Sound moves)
			if move_data.is_sound_based and float(a_def.get("sound_dmg_mult", 1.0)) > 1.0:
				result["damage_mult"] = float(result["damage_mult"]) * float(a_def["sound_dmg_mult"])

			# Weather-Exclusive Elemental Relics & Arceus Plates (uses dynamic Judgment type via MultitypeHelper!)
			var elem_l := attacker.get_effective_move_type(move_data).strip_edges().to_lower()
			if elem_l == "fire" and float(a_def.get("fire_dmg_mult", 1.0)) > 1.0:
				result["damage_mult"] = float(result["damage_mult"]) * float(a_def["fire_dmg_mult"])
			elif elem_l == "electric" and float(a_def.get("electric_dmg_mult", 1.0)) > 1.0:
				result["damage_mult"] = float(result["damage_mult"]) * float(a_def["electric_dmg_mult"])
			elif elem_l == "steel" and float(a_def.get("steel_dmg_mult", 1.0)) > 1.0:
				result["damage_mult"] = float(result["damage_mult"]) * float(a_def["steel_dmg_mult"])

			# Superboss & Signature Held Relics: type boosts (optionally species-gated), super-effective boost, fusion synergy
			var boost_types_var: Variant = a_def.get("boost_types", [])
			var type_mult: float = float(a_def.get("type_dmg_mult", 1.0))
			var sp_only: String = str(a_def.get("species_only", "")).strip_edges().to_lower()
			var sp_matches: bool = sp_only.is_empty() or attacker.species_id.strip_edges().to_lower() == sp_only
			var type_boosted := false
			if sp_matches and type_mult > 1.0 and boost_types_var is Array:
				for bt in (boost_types_var as Array):
					if str(bt).strip_edges().to_lower() == elem_l:
						result["damage_mult"] = float(result["damage_mult"]) * type_mult
						type_boosted = true
						break
			var fusion_mult: float = float(a_def.get("fusion_dmg_mult", 1.0))
			if not type_boosted and fusion_mult > 1.0:
				var is_fused := attacker.is_fused or attacker.is_triple_fused or attacker.species_id.contains("_x_") or attacker.species_id.contains("+")
				if is_fused:
					result["damage_mult"] = float(result["damage_mult"]) * fusion_mult
			var se_mult: float = float(a_def.get("se_dmg_mult", 1.0))
			if se_mult > 1.0 and float(_hit_ctx.get("effectiveness", 1.0)) > 1.0:
				result["damage_mult"] = float(result["damage_mult"]) * se_mult

	if defender != null:
		var d_id := defender.get_held_item_id()
		var d_def := get_relic_data(d_id)
		if not d_def.is_empty():
			# Assault Vest / Basalt Plate (1.45x Sp.Def vs Special moves)
			if move_data.category == MoveVFXData.Category.SPECIAL and float(d_def.get("sp_def_mult", 1.0)) > 1.0:
				result["sp_def_mult"] = float(result["sp_def_mult"]) * float(d_def["sp_def_mult"])
			# Defensive & Glass-Cannon Signature Relics (Meteorite Core 0.84x; Grand Champion's Seal 0.88x; Apex Scarf 1.15x)
			var inc_mult: float = float(d_def.get("incoming_dmg_mult", 1.0))
			if inc_mult > 0.0 and not is_equal_approx(inc_mult, 1.0):
				result["damage_mult"] = float(result["damage_mult"]) * inc_mult

	return result


# ==============================================================================
# Hook 3: on_lethal_check (Focus Sash & Monarch's Band 1x Endure)
# ==============================================================================

static func on_lethal_check(defender: ArenaBattler, incoming_damage: int, was_full_hp: bool) -> Dictionary:
	var out: Dictionary = { "triggered": false, "damage": incoming_damage, "relic_id": "" }
	if defender == null or incoming_damage < defender.hp or defender.hp <= 1:
		return out
	var d_id := defender.get_held_item_id()
	var d_def := get_relic_data(d_id)
	if d_def.is_empty():
		return out
	if was_full_hp and bool(d_def.get("survive_full_hp", false)):
		defender.consume_held_item()
		defender._flash_tint(Color(1.0, 0.96, 0.82, 1.0))
		defender._spawn_callout(str(d_def.get("callout", "FOCUS SASH!")), d_def.get("color", Color(1.0, 0.86, 0.34)) as Color)
		defender.battle_vfx_cue.emit("barrier_hex", d_def.get("color", Color(1.0, 0.86, 0.34)) as Color, "normal")
		out["triggered"] = true
		out["damage"] = defender.hp - 1
		out["relic_id"] = d_id
		return out
	# Monarch's Band (Ash): 1x Endure proc per battle from ANY HP > 1 + Monarch Haste surge!
	if bool(d_def.get("once_endure", false)) and not defender._monarch_endure_used:
		defender._monarch_endure_used = true
		defender._monarch_haste_timer = maxf(defender._monarch_haste_timer, float(d_def.get("endure_haste_sec", 10.0)))
		defender._flash_tint(Color(0.65, 0.92, 1.0, 1.0))
		defender._spawn_callout(str(d_def.get("callout", "MONARCH'S BAND! ENDURED!")), d_def.get("color", Color(0.24, 0.62, 1.0)) as Color)
		defender.battle_vfx_cue.emit("barrier_hex", d_def.get("color", Color(0.24, 0.62, 1.0)) as Color, "electric")
		out["triggered"] = true
		out["damage"] = defender.hp - 1
		out["relic_id"] = d_id
		return out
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
	var skip_attacker_relics: bool = bool(hit_ctx.get("skip_attacker_relics", false))
	var skip_defender_relics: bool = bool(hit_ctx.get("skip_defender_relics", false))
	if not skip_attacker_relics and attacker != null and attacker.hp > 0 and attacker.state != ArenaBattler.State.FAINT:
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
				attacker.battle_vfx_cue.emit("recoil_hit", a_def.get("color", Color(1.0, 0.38, 0.42)) as Color, "fire")
				if attacker.hp <= 0:
					attacker._handle_faint(null)

	if skip_defender_relics:
		return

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
			attacker.battle_vfx_cue.emit("contact_chip", d_def.get("color", Color(0.92, 0.68, 0.34)) as Color, "steel")
			if attacker.hp <= 0:
				attacker._handle_faint(null)

	# 3. Pinch-Heal Berries (Sweet Strawberry, Sitrus Berry) — requires direct HP damage (never off Substitute); Gluttony elevates trigger threshold to 50% HP! (Blocked by opposing Unnerve)
	if defender != null and direct_dmg > 0 and defender.hp > 0 and defender.state != ArenaBattler.State.FAINT:
		var def_item_id := defender.get_held_item_id()
		var def_relic := get_relic_data(def_item_id)
		var pinch_heal: float = float(def_relic.get("pinch_heal_ratio", 0.0))
		if pinch_heal > 0.0 and defender.max_hp > 0 and not (bool(def_relic.get("is_berry", false)) and AbilityManager.has_opponent_ability(defender, "unnerve")):
			var hp_thresh: float = float(def_relic.get("pinch_hp_threshold", 0.50))
			var gluttony_boosted := false
			if bool(def_relic.get("is_berry", false)) and defender.has_ability("gluttony") and hp_thresh < 0.50:
				hp_thresh = 0.50
				gluttony_boosted = true
			if float(defender.hp) / float(defender.max_hp) <= hp_thresh:
				var restore_amt: int = maxi(1, int(round(float(defender.max_hp) * pinch_heal)))
				defender.hp = mini(defender.max_hp, defender.hp + restore_amt)
				defender._sync_hp_to_party()
				defender.hp_changed.emit(defender.hp, defender.max_hp)
				if gluttony_boosted:
					AbilityManager.emit_ability_proc(defender, "gluttony", "EARLY BERRY!")
				defender._spawn_callout("+%d %s" % [restore_amt, str(def_relic.get("callout", "BERRY!"))], def_relic.get("color", Color(0.96, 0.35, 0.48)) as Color)
				defender.battle_vfx_cue.emit("heal_rise", def_relic.get("color", Color(0.45, 0.94, 0.58)) as Color, "grass")
				if bool(def_relic.get("consumed_on_trigger", true)):
					defender.consume_held_item()


# ==============================================================================
# Hook 5: on_tick (Leftovers / Aegis Root / Tidal Shell / Black Sludge)
# ==============================================================================

static func blocks_crits(battler: ArenaBattler) -> bool:
	if battler == null:
		return false
	return bool(get_relic_data(battler.get_held_item_id()).get("blocks_crits", false))


static func on_tick(battler: ArenaBattler, delta: float) -> void:
	if battler == null or battler.hp <= 0 or battler.state == ArenaBattler.State.FAINT or delta <= 0.0:
		return
	var item_id := battler.get_held_item_id()
	var data := get_relic_data(item_id)
	var heal_r: float = float(data.get("heal_ratio", data.get("regen_ratio", 0.0)))
	var tick_int: float = float(data.get("tick_interval", 4.0 if heal_r > 0.0 else 0.0))
	var poison_only := bool(data.get("poison_only_heal", false)) or item_id == "black_sludge"
	if tick_int <= 0.0 or heal_r <= 0.0:
		battler._leftovers_timer = 0.0
		return
	var is_sludge_hurt := poison_only and (not battler.has_type("poison"))
	if not is_sludge_hurt and battler.hp >= battler.max_hp:
		battler._leftovers_timer = 0.0
		return

	battler._leftovers_timer += delta
	if battler._leftovers_timer >= tick_int:
		battler._leftovers_timer -= tick_int
		if is_sludge_hurt:
			if not battler.has_ability("magic_guard"):
				var hurt_amt: int = maxi(1, int(round(float(battler.max_hp) * 0.06)))
				battler.hp = maxi(0, battler.hp - hurt_amt)
				battler._sync_hp_to_party()
				battler.hp_changed.emit(battler.hp, battler.max_hp)
				battler._spawn_callout("-%d BLACK SLUDGE!" % hurt_amt, Color(0.76, 0.34, 0.94))
				battler.battle_vfx_cue.emit("status_poison", Color(0.76, 0.34, 0.94), "poison")
				if battler.hp <= 0:
					battler._handle_faint(null)
			return
		var heal_amt: int = maxi(1, int(round(float(battler.max_hp) * heal_r)))
		battler.hp = mini(battler.max_hp, battler.hp + heal_amt)
		battler._sync_hp_to_party()
		battler.hp_changed.emit(battler.hp, battler.max_hp)
		battler._spawn_callout("+%d %s" % [heal_amt, str(data.get("callout", "LEFTOVERS"))], data.get("color", Color(0.55, 0.96, 0.52)) as Color)
		battler.battle_vfx_cue.emit("heal_rise", data.get("color", Color(0.55, 0.96, 0.52)) as Color, "grass")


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
		if battler._monarch_haste_timer > 0.0 and bool(data.get("once_endure", false)):
			move_speed_mult *= float(data.get("endure_speed_mult", 1.20))
			cooldown_mult *= float(data.get("endure_cooldown_mult", 0.80))

	return {
		"move_speed_mult": move_speed_mult,
		"cooldown_mult": cooldown_mult,
	}

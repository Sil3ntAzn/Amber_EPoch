class_name MoveVFXData
extends Resource

## Unified data resource describing a competitive battle move's mechanics,
## category, typing, secondary effects, field control, switching, and VFX metadata.

enum Category {
	PHYSICAL,
	SPECIAL,
	STATUS,
}

@export_group("Core")
@export var move_id: String = ""
@export var display_name: String = ""
@export var element_type: String = "Normal"
@export var category: Category = Category.PHYSICAL
@export var power: int = 40
@export_range(0.0, 1.0, 0.01) var accuracy: float = 1.0 # 0.0 = bypasses accuracy checks
@export var cooldown: float = 2.0
@export_range(-6, 6, 1) var priority: int = 0
@export var range_px: float = 120.0
@export var is_contact: bool = false
@export var is_multi_hit: bool = false
@export var hit_count: int = 1
@export var cant_be_dodged: bool = false
@export var ignores_evasion: bool = false
@export var description: String = ""

@export_group("Status Effects")
@export var inflicts_status: int = 0 # Maps to ArenaBattler.StatusCondition
@export_range(0.0, 1.0, 0.05) var status_chance: float = 1.0
@export var status_effect: String = "" # Legacy string alias

@export_group("Stat Stage Effects")
@export var self_stat_changes: Dictionary = {}   # e.g. {"atk": 2} or {"atk": 1, "spd": 1}
@export var target_stat_changes: Dictionary = {} # e.g. {"atk": -1} or {"def": -2}
@export var timed_target_debuff: Dictionary = {} # e.g. {"stat": "atk", "mult": 0.85, "duration": 8.0}
@export_range(0.0, 1.0, 0.05) var stat_change_chance: float = 1.0
@export var pb_cooldown_override: float = 0.0    # Optional exact PB Ranked cooldown override in seconds

@export_group("Critical Hits")
@export_range(0, 3, 1) var crit_stage_bonus: int = 0 # 0 = normal, 1 = high-crit, 3 = always crits
@export var grants_focus_energy: bool = false        # Focus Energy (+2 crit stage until switch-out)

@export_group("Field & Hazard Effects")
@export var sets_weather: int = 0 # Maps to GameState.Weather
@export var weather_duration: float = 18.0
@export var sets_terrain: int = 0 # Maps to GameState.Terrain
@export var terrain_duration: float = 16.0
@export var sets_hazard: String = "" # "", "stealth_rock", "spikes", "toxic_spikes", "sticky_web"
@export var clears_hazards: bool = false     # Rapid Spin / Defog
@export var clears_own_hazards: bool = false # Rapid Spin (own side)
@export var clears_all_hazards: bool = false # Defog (both sides)
@export var clears_screens: bool = false     # Defog clears Reflect / Light Screen / Aurora Veil
@export var sets_screen: String = "" # "", "reflect", "light_screen", "aurora_veil", "tailwind"
@export var screen_duration: float = 18.0
@export var toggles_trick_room: bool = false
@export var trick_room_duration: float = 14.0

@export_group("Switch Effects")
@export var triggers_baton_pass: bool = false   # Switches out and passes stat stages + Focus Energy + Substitute
@export var triggers_pivot_switch: bool = false # U-turn, Volt Switch, Parting Shot (no boost transfer)
@export var traps_target: bool = false          # Mean Look, Block, Spider Web
@export var applies_perish_song: bool = false   # Perish Song (3-2-1-FAINT on all active battlers)

@export_group("Protection")
@export var grants_protect: bool = false      # Protect, Detect
@export var protect_duration: float = 1.6     # Active guard window in seconds
@export var bypasses_protect: bool = false    # Feint, Phantom Force, etc.
@export var creates_substitute: bool = false  # Substitute (25% max HP decoy)
@export var bypasses_substitute: bool = false # Non-sound bypass moves
@export var is_sound_based: bool = false      # Hyper Voice, Bug Buzz, Perish Song, etc.
@export var is_slicing: bool = false          # Sharpness-boosted blade/slash/cut moves

@export_group("Disruption & Multi-Hit")
@export var applies_taunt: bool = false          # Taunt (blocks STATUS moves)
@export var taunt_duration: float = 12.0         # Duration in seconds
@export var resets_all_stat_stages: bool = false # Haze (clears all stages on field)
@export var min_hits: int = 1                    # 2 for Bullet Seed / Icicle Spear / Rock Blast
@export var max_hits: int = 1                    # 5 for standard 2-5 multi-hit moves
@export var multi_hit_interval: float = 0.14     # Delay between consecutive hits

@export_group("Utility Effects")
@export var removes_held_item: bool = false     # Knock Off (1.5x vs item holder, removes item)
@export_range(0.0, 1.0, 0.05) var heal_percent: float = 0.0
@export_range(0.0, 1.0, 0.05) var drain_percent: float = 0.0
@export_range(0.0, 1.0, 0.05) var recoil_percent: float = 0.0
@export var wish_delay: float = 0.0             # Wish delayed heal (3.5s, transfers on bench swap)
@export var cures_party_status: bool = false    # Heal Bell clears party-wide status

@export_group("Real-Time Combat Archetypes")
@export var dash_telegraph_sec: float = 0.0           # 0.12s ultra-fast priority dash
@export var requires_fresh_switch_in_sec: float = 0.0 # Fake Out (3.0s window after switch-in)
@export var flinch_duration: float = 0.0              # Fake Out / Bite / Fire Fang interrupt/flinch
@export_range(0.0, 1.0, 0.05) var flinch_chance: float = 1.0
@export var requires_target_winding_up: bool = false  # Sucker Punch counter-strike
@export var untargetable_duration: float = 0.0        # Dig, Fly, Dive, Phantom Force (1.1s phase)
@export var applies_encore_duration: float = 0.0      # Encore (locks last move for 6.0s)
@export var destiny_bond_duration: float = 0.0        # Destiny Bond (3.0s retaliation link)
@export var forces_target_switch: bool = false        # Roar / Whirlwind forced bench swap

@export_group("VFX")
@export var vfx_color: Color = Color.WHITE
@export_enum("slash", "projectile", "beam", "burst", "aura") var vfx_style: String = "burst"
@export var vfx_id: String = ""
@export var signature_vfx_id: String = ""
@export var sfx_id: String = ""

# Compatibility aliases for existing weather_to_set / terrain_to_set references
var weather_to_set: int:
	get:
		return sets_weather
	set(value):
		sets_weather = value

var terrain_to_set: int:
	get:
		return sets_terrain
	set(value):
		sets_terrain = value


static func create_move(
	p_move_id: String,
	p_display_name: String,
	p_element_type: String,
	p_category: Category,
	p_power: int = 40,
	p_cooldown: float = 2.0
) -> MoveVFXData:
	var mv := MoveVFXData.new()
	mv.move_id = p_move_id
	mv.display_name = p_display_name
	mv.element_type = p_element_type
	mv.category = p_category
	mv.power = p_power
	mv.cooldown = p_cooldown
	return mv

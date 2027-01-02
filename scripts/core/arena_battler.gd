class_name ArenaBattler
extends Node2D

## Real-time arena battler supporting held items (Amulet Coin, Lucky Egg, Eviolite,
## Focus Sash, Weakness Policy, Assault Vest, Choice items, Leftovers), abilities
## (Sturdy, Mold Breaker, Magic Guard), AI move scoring, and battle-wide Weather effects.

signal hp_changed(current_hp: int, max_hp: int)
signal status_changed(new_status: int)
signal held_item_changed(new_item_id: String)
signal choice_lock_changed(locked_move_id: String)
signal stat_stages_changed(stages: Dictionary)
signal focus_energy_changed(is_active: bool)
signal baton_pass_requested(battler: ArenaBattler, payload: Dictionary)
signal pivot_switch_requested(battler: ArenaBattler, move_id: String)
signal forced_switch_requested(target: ArenaBattler, move_id: String)
signal hazard_clear_ring_requested(center: Vector2, color: Color)
signal trapped_state_changed
signal perish_count_changed(count: int)
signal protect_state_changed(is_active: bool)
signal substitute_hp_changed(current_hp: int, max_hp: int)
signal taunt_state_changed(is_active: bool)
signal primal_charge_changed(charge: float, is_awakened: bool)
signal primal_awakened(battler: ArenaBattler)
signal boss_shield_changed(bars_left: int, max_bars: int)
signal boss_shield_shattered(battler: ArenaBattler)
signal move_executed(move_data: MoveVFXData, target: ArenaBattler, result: Dictionary)
signal fainted(battler: ArenaBattler)
signal callout_triggered(text: String, color: Color)
signal ability_proc_triggered(ability_name: String, accent_color: Color, detail_text: String)
signal battle_vfx_cue(cue_kind: String, accent_color: Color, element_type: String)
signal tutorial_safety_heal_triggered(battler: ArenaBattler)

enum State {
	IDLE,
	ACTING,
	FAINT,
}

enum StatusCondition {
	NONE,
	BURN,
	POISON,
	BADLY_POISONED,
	PARALYSIS,
	SLEEP,
	FREEZE,
}

const WEATHER_TICK_INTERVAL: float = 3.0
const LEFTOVERS_TICK_INTERVAL: float = 4.0
const BASE_WEATHER_DURATION: float = 15.0
const EXTENDED_WEATHER_DURATION: float = 24.0
const BASE_TERRAIN_DURATION: float = 15.0
const EXTENDED_TERRAIN_DURATION: float = 24.0
const WEATHER_SPEED_MOVE_MULT: float = 1.5
const WEATHER_SPEED_COOLDOWN_MULT: float = 0.65
const MIN_STAT_STAGE: int = -6
const MAX_STAT_STAGE: int = 6
const STAT_STAGE_KEYS: Array[String] = ["atk", "def", "sp_atk", "sp_def", "spd"]
const CRIT_MULTIPLIER: float = 1.5
const SNIPER_CRIT_MULTIPLIER: float = 2.25
const CRIT_CHANCES: Array[float] = [1.0 / 24.0, 1.0 / 12.0, 1.0 / 4.0, 1.0]
const PERISH_START_COUNT: int = 3
const PERISH_TICK_INTERVAL: float = 4.0 # Seconds per countdown tick (12s total)
const PROTECT_DECAY_DIVISOR: float = 3.0 # 1.0 -> 0.33 -> 0.11 on consecutive uses
const PRIMAL_MAX_CHARGE: float = 100.0
const PRIMAL_STAT_MULT: float = 1.25
const PRIMAL_COOLDOWN_MULT: float = 0.80
const BOSS_SHIELD_DR_MULT: float = 0.45
const SLEEP_BASE_DURATION: float = 3.5
const STATUS_DOT_INTERVAL: float = 3.0

const DEFAULT_TYPE_CHART: Dictionary = {
	"normal":   { "rock": 0.5, "ghost": 0.0, "steel": 0.5 },
	"fire":     { "fire": 0.5, "water": 0.5, "grass": 2.0, "ice": 2.0, "bug": 2.0, "rock": 0.5, "dragon": 0.5, "steel": 2.0 },
	"water":    { "fire": 2.0, "water": 0.5, "grass": 0.5, "ground": 2.0, "rock": 2.0, "dragon": 0.5 },
	"electric": { "water": 2.0, "electric": 0.5, "grass": 0.5, "ground": 0.0, "flying": 2.0, "dragon": 0.5 },
	"grass":    { "fire": 0.5, "water": 2.0, "grass": 0.5, "poison": 0.5, "ground": 2.0, "flying": 0.5, "bug": 0.5, "rock": 2.0, "dragon": 0.5, "steel": 0.5 },
	"ice":      { "fire": 0.5, "water": 0.5, "grass": 2.0, "ice": 0.5, "ground": 2.0, "flying": 2.0, "dragon": 2.0, "steel": 0.5 },
	"fighting": { "normal": 2.0, "ice": 2.0, "poison": 0.5, "flying": 0.5, "psychic": 0.5, "bug": 0.5, "rock": 2.0, "ghost": 0.0, "dark": 2.0, "steel": 2.0, "fairy": 0.5 },
	"poison":   { "grass": 2.0, "poison": 0.5, "ground": 0.5, "rock": 0.5, "ghost": 0.5, "steel": 0.0, "fairy": 2.0 },
	"ground":   { "fire": 2.0, "electric": 2.0, "grass": 0.5, "poison": 2.0, "flying": 0.0, "bug": 0.5, "rock": 2.0, "steel": 2.0 },
	"flying":   { "electric": 0.5, "grass": 2.0, "fighting": 2.0, "bug": 2.0, "rock": 0.5, "steel": 0.5 },
	"psychic":  { "fighting": 2.0, "poison": 2.0, "psychic": 0.5, "dark": 0.0, "steel": 0.5 },
	"bug":      { "fire": 0.5, "grass": 2.0, "fighting": 0.5, "poison": 0.5, "flying": 0.5, "psychic": 2.0, "ghost": 0.5, "dark": 2.0, "steel": 0.5, "fairy": 0.5 },
	"rock":     { "fire": 2.0, "ice": 2.0, "fighting": 0.5, "ground": 0.5, "flying": 2.0, "bug": 2.0, "steel": 0.5 },
	"ghost":    { "normal": 0.0, "psychic": 2.0, "ghost": 2.0, "dark": 0.5 },
	"dragon":   { "dragon": 2.0, "steel": 0.5, "fairy": 0.0 },
	"dark":     { "fighting": 0.5, "psychic": 2.0, "ghost": 2.0, "dark": 0.5, "fairy": 0.5 },
	"steel":    { "fire": 0.5, "water": 0.5, "electric": 0.5, "ice": 2.0, "rock": 2.0, "steel": 0.5, "fairy": 2.0 },
	"fairy":    { "fire": 0.5, "fighting": 2.0, "poison": 0.5, "dragon": 2.0, "dark": 2.0, "steel": 0.5 },
}

@export var display_name: String = "Battler"
@export var species_id: String = ""
@export var current_form_id: String = ""
@export var party_index: int = -1
@export var is_player: bool = false
@export var is_shiny: bool = false
@export var anomaly_variant: String = ""
var purified_eclipse: bool = false
var friendship: int = 70
var is_battle_tower_match: bool = false
var tutorial_cannot_faint: bool = false
var _loyalty_endure_used: bool = false
var _monarch_endure_used: bool = false
var _monarch_haste_timer: float = 0.0
@export var ai_profile: String = ""
@export var level: int = 5
@export var max_hp: int = 100
@export var hp: int = 100
@export var atk: int = 50
@export var def: int = 50
@export var sp_atk: int = 50
@export var sp_def: int = 50
@export var spd: int = 50
@export var types: Array[String] = ["Normal"]
var is_alpha: bool = false
var is_fused: bool = false
var head_species_id: String = ""
var body_species_id: String = ""
var is_triple_fused: bool = false
var is_unstable_chimera: bool = false
var boss_hp_segments: int = 1:
	get:
		# A captured guardian has one HP pool, even in a legacy boss snapshot.
		return 1 if is_player else boss_hp_segments
	set(value):
		boss_hp_segments = maxi(1, value)
@export var ability: String = ""
@export var held_item: String = ""
@export var status: int = StatusCondition.NONE
@export var moves: Array[MoveVFXData] = []
@export var callout_font: Font
@export var base_move_speed: float = 96.0

var held_item_id: String:
	get:
		return held_item
	set(value):
		held_item = value

var state: State = State.IDLE
var velocity: Vector2 = Vector2.ZERO
var text_fx: Node = null
var stat_stages: Dictionary = {
	"atk": 0,
	"def": 0,
	"sp_atk": 0,
	"sp_def": 0,
	"spd": 0,
}
var beast_boost_stat: String = ""
var beast_boost_bonus: float = 0.0 # Stacks +0.15 per KO / 3-Head Break up to +0.45 (+45%)!
var protosynthesis_active: bool = false
var protosynthesis_stat: String = "" # "atk" | "def" | "sp_atk" | "sp_def" | "spd"
var protosynthesis_source: String = "" # "sun" | "booster_energy"
var is_shadow: bool = false # Shadow Aura: +20% outgoing damage, -10% Def/SpD, dark-violet/crimson flames
var is_apex_overdrive: bool = false # +20% cast speed (0.80x CD) on final Triple Fusion Boss head
var _protosynthesis_aura: CPUParticles2D = null
var _shadow_aura_particles: CPUParticles2D = null
var _move_cooldowns: Dictionary = {}
var _move_cooldown_max: Dictionary = {}

# Hard real-time move cooldown floor to preserve GRD / DDG telegraph readability
const MIN_MOVE_COOLDOWN_SEC: float = 0.85

# PB Ranked real-time 1v1 combat state
var pb_ranked_rules_enabled: bool = false
var turn_based_mode: bool = false
var is_simulated_match: bool = false
var classic_move_multiplier: float = 1.0
var pb_damage_multiplier: float = 1.0 # Ramps up to 4.0x during Sudden Death
var pb_guard_active: bool = false     # True during 0.5s Balanced Guard brace window (-65% dmg)
var pb_perfect_parry_active: bool = false # True on exact <=0.18s Perfect Parry (0 dmg, blocks unblockables)
var pb_whiff_counter_active: bool = false # True when struck during 0.45s Parry Whiff Recovery (1.15x dmg)
var pb_heal_uses_this_battle: int = 0
var pb_stat_boost_uses_this_switch: int = 0
var pb_protect_escalation_uses: int = 0
var _suppress_secondary_tick_procs: bool = false
var _suppress_attacker_once_per_cast: bool = false
var _suppress_faint_for_triple_boss: bool = false
var status_heads: TripleFusionBossController = null
var _two_turn_vanished: bool = false
var _active_beam_uid: int = -1
var _beam_endured_uid: int = -1
const PB_HEAL_PERCENT: float = 0.30
const PB_MAX_HEAL_USES_PER_BATTLE: int = 2
const PB_MAX_STAT_BOOST_USES_PER_SWITCH: int = 2
const PB_PROTECT_BASE_COOLDOWN_SEC: float = 7.0
const PB_PROTECT_ESCALATION_SEC: float = 3.0
const PB_GUARD_DAMAGE_MULT: float = 0.35
const PB_DOUBLES_SPREAD_MULT: float = 0.75
const PB_UNDODGEABLE_MOVE_IDS: PackedStringArray = [
	"swift", "aura_sphere", "aerial_ace", "shock_wave", "disarming_voice",
	"magical_leaf", "shadow_punch", "feint_attack", "vital_throw", "smart_strike",
	"tachyon_cutter",
]
const PB_SPREAD_MOVE_IDS: PackedStringArray = [
	"earthquake", "surf", "rock_slide", "heat_wave", "discharge",
	"blizzard", "hyper_voice", "dazzling_gleam", "muddy_water", "lava_plume",
	"icy_wind", "snarl", "bulldoze", "sludge_wave", "eruption", "water_spout",
	"dragon_energy", "bleakwind_storm", "wildbolt_storm", "sandsear_storm", "springtide_storm",
	"precipice_blades", "origin_pulse", "diamond_storm", "fault_line",
	"glacial_lance", "astral_barrage", "core_enforcer", "thousand_arrows",
]
const PB_EVASION_DECOY_MOVE_IDS: PackedStringArray = [
	"double_team", "minimize",
]
var _choice_locked_move_id: String = ""
var _leftovers_timer: float = 0.0
var _salac_haste_timer: float = 0.0
var _storm_sail_timer: float = 0.0
var _magnet_rise_timer: float = 0.0
var _grounded_by_move: bool = false
var _weakness_policy_active: bool = false
var _weather_tick_timer: float = 0.0
var _grassy_regen_timer: float = 0.0
var _weather_speed_was_active: bool = false
var _focus_energy_active: bool = false
var _trapped_by_move_source: ArenaBattler = null
var _trapped_by_move_name: String = ""
var _trapped_by_move_source_gen: int = -1
var _switch_generation: int = 0
var _perish_count: int = 0
var _perish_tick_timer: float = 0.0
var _protect_timer: float = 0.0
var _endure_timer: float = 0.0
var _spiky_shield_active: bool = false
var _burning_bulwark_active: bool = false
var _consecutive_protects: int = 0
var _protect_shield: ProtectShieldRing = null
var _active_substitute: SubstituteDecoy = null
var _taunt_timer: float = 0.0
var _swap_invuln_timer: float = 0.0
var combat_paused: bool = false
var primal_charge: float = 0.0
var is_primal_awakened: bool = false
var boss_shield_active: bool = false
var boss_shield_bars: int = 0
var boss_shield_max_bars: int = 3
var _type_chart: Dictionary = {}
var _flash_tween: Tween = null

# AbilityManager runtime state
var _protean_used_this_switch: bool = false
var _pre_protean_types: Array[String] = []
var _protean_form_id: String = ""
var _protean_move_type: String = ""
var _flash_fire_boosted: bool = false
var _speed_boost_timer: float = 0.0
var _tectonic_move_timer: float = 0.0
var _tectonic_empowered: bool = false
var _amber_carapace_ready: bool = false
var _disguise_broken: bool = false
var party_ability_history: Dictionary = {}
var _ability_history_party_index: int = -1
var _unburden_active: bool = false
var _shed_skin_timer: float = 0.0
var _cycad_bloom_timer: float = 0.0
var _pickup_used_this_battle: bool = false
var _berserk_armed: bool = true
var _last_consumed_item_id: String = ""
var _traced_original_ability: String = ""
var _cursed_body_disabled_move: String = ""
var _cursed_body_disabled_turns: int = 0

# 13 Original Legendary signature ability runtime timers & once-per-battle flags
var _apex_carapace_ready: bool = false
var _thermal_updraft_timer: float = 0.0
var _ash_squall_cd_timer: float = 0.0
var _ash_squall_empowered: bool = false
var _abyssal_chill_cd_timer: float = 0.0
var _primeval_renewal_timer: float = 0.0
var _geyser_resonance_cd_timer: float = 0.0
var _ossuary_echo_cd_timer: float = 0.0
var _amber_stasis_used_this_battle: bool = false

# PRML flat base-stat boost snapshot & calc metadata (reverted cleanly on PRML end / battle end)
var _pre_prml_snapshot: Dictionary = {}
var _prml_flat_boosts_applied: Dictionary = {}
var _source_ivs: Dictionary = {}
var _source_evs: Dictionary = {}
var _source_nature: String = "hardy"
var _source_nature_override: String = ""

# Real-time combat move state (Fake Out, Sucker Punch, Sticky Web, Sleep/DoT, Dig/Fly/Dive, Encore, Destiny Bond)
var _time_since_switch_in: float = 0.0
var _flinch_timer: float = 0.0
var _timed_stat_debuffs: Dictionary = {} # stat_key -> { "mult": float, "time_left": float }
var _is_winding_up_attack: bool = false
var _windup_timer: float = 0.0
var _sticky_web_debuffed: bool = false
var _sleep_timer: float = 0.0
var _freeze_timer: float = 0.0
var _status_dot_timer: float = 0.0
var _toxic_counter: int = 1
var _untargetable_timer: float = 0.0
var _untargetable_move_id: String = ""
var _pending_erupt_move: MoveVFXData = null
var _pending_erupt_target: ArenaBattler = null
var _last_used_move_id: String = ""
var _encore_move_id: String = ""
var _encore_timer: float = 0.0
var _destiny_bond_timer: float = 0.0
var _is_continuously_moving: bool = false


func _ready() -> void:
	_load_type_chart()
	if is_player:
		if not is_in_group("player_battlers"):
			add_to_group("player_battlers")
	elif not is_in_group("player_battlers") and not is_in_group("enemy_battlers"):
		add_to_group("enemy_battlers")
	if is_in_group("player_battlers") and party_index >= 0:
		sync_from_party(party_index)
	if not GameState.weather_changed.is_connected(_on_weather_changed):
		GameState.weather_changed.connect(_on_weather_changed)

	_protect_shield = ProtectShieldRing.new()
	_protect_shield.z_index = 5 # Render cleanly above the battler sprite
	add_child(_protect_shield)
	if not protect_state_changed.is_connected(_on_protect_state_changed):
		protect_state_changed.connect(_on_protect_state_changed)

	hp = clampi(hp, 0, maxi(1, max_hp))


func _exit_tree() -> void:
	clear_move_trap(false)
	clear_substitute(false)
	if GameState.weather_changed.is_connected(_on_weather_changed):
		GameState.weather_changed.disconnect(_on_weather_changed)


func _on_protect_state_changed(is_active: bool) -> void:
	if is_instance_valid(_protect_shield):
		_protect_shield.set_active(is_active)


func load_species(p_species_id: String, p_is_shiny: bool = false, p_level: int = -1, extra_data: Dictionary = {}) -> Dictionary:
	## Loads a species (and its shiny state) directly onto this ArenaBattler, hydrating
	## base stats, types, ability, and moveset while applying curated shiny visuals to any 2D sprite.
	var sp_id := p_species_id.strip_edges().to_lower()
	if sp_id.is_empty():
		sp_id = "microrapt"
	var eff_lv := clampi(p_level if p_level > 0 else maxi(1, level), 1, GameState.MAX_LEVEL if GameState != null else 100)
	var hydrated: Dictionary = {}
	if GameState != null:
		hydrated = GameState.create_creature(sp_id, eff_lv)
		hydrated["moves"] = GameState.get_default_moves_for_level(sp_id, eff_lv)
	for k in extra_data.keys():
		var ks := str(k)
		if ks == "species_id" or ks == "is_shiny":
			continue
		hydrated[ks] = extra_data[k]
	hydrated["species_id"] = sp_id
	hydrated["level"] = eff_lv
	hydrated["is_shiny"] = p_is_shiny

	species_id = sp_id
	is_fused = bool(hydrated.get("is_fused", false))
	head_species_id = str(hydrated.get("head_species_id", hydrated.get("head_id", ""))).strip_edges().to_lower()
	body_species_id = str(hydrated.get("body_species_id", hydrated.get("body_id", ""))).strip_edges().to_lower()
	_traced_original_ability = ""
	_cursed_body_disabled_move = ""
	_cursed_body_disabled_turns = 0
	level = eff_lv
	is_shiny = p_is_shiny
	display_name = str(hydrated.get("display_name", sp_id.capitalize()))
	max_hp = maxi(1, int(hydrated.get("max_hp", max_hp)))
	hp = clampi(int(hydrated.get("hp", max_hp)), 1, max_hp)
	atk = maxi(1, int(hydrated.get("atk", atk)))
	def = maxi(1, int(hydrated.get("def", def)))
	sp_atk = maxi(1, int(hydrated.get("sp_atk", sp_atk)))
	sp_def = maxi(1, int(hydrated.get("sp_def", sp_def)))
	spd = maxi(1, int(hydrated.get("spd", spd)))
	is_alpha = bool(hydrated.get("is_alpha", false))
	is_shadow = bool(hydrated.get("is_shadow", false)) or ExclusiveAnomaliesDB.is_shadow_species(sp_id)
	set_shadow_aura_active(is_shadow)
	types.clear()
	for t in hydrated.get("types", ["Normal"]):
		types.append(str(t))
	ability = str(hydrated.get("ability", ability))
	held_item = str(hydrated.get("held_item", held_item))
	current_form_id = str(hydrated.get("current_form_id", ""))
	var move_ids_raw: Array = hydrated.get("moves", []) as Array
	if not move_ids_raw.is_empty():
		moves.clear()
		for mid_raw in move_ids_raw:
			var mv_obj := MoveDatabase.get_move(str(mid_raw))
			if mv_obj != null:
				moves.append(mv_obj)
	sync_multitype_from_held_item()
	for ch in get_children():
		if ch is Sprite2D:
			(ch as Sprite2D).texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ShinyVisuals.apply_to_canvas_item(ch as Sprite2D, species_id, is_shiny)
	hp_changed.emit(hp, max_hp)
	return hydrated


func _physics_process(delta: float) -> void:
	if hp <= 0 or combat_paused or turn_based_mode:
		return

	# Tick move cooldowns
	if not _move_cooldowns.is_empty():
		var expired: Array[String] = []
		for mv_id in _move_cooldowns.keys():
			var rem: float = float(_move_cooldowns[mv_id]) - delta
			if rem <= 0.0:
				expired.append(str(mv_id))
			else:
				_move_cooldowns[mv_id] = rem
		for mv_id in expired:
			_move_cooldowns.erase(mv_id)

	# RelicManager periodic recovery (Leftovers / Amber Siphon: 4% max HP every 4.0s)
	RelicManager.on_tick(self, delta)

	# Sandstorm / Weather periodic tick (every 3.0s via AbilityManager)
	if GameState.active_weather != GameState.Weather.NONE:
		_weather_tick_timer += delta
		if _weather_tick_timer >= WEATHER_TICK_INTERVAL:
			_weather_tick_timer -= WEATHER_TICK_INTERVAL
			AbilityManager.on_weather_tick(self, GameState.active_weather)
	else:
		_weather_tick_timer = 0.0

	# Grassy Terrain periodic healing tick (every 3.0s)
	_tick_grassy_terrain_regen(delta)

	# Protect active window, Taunt, Swap Invuln, Perish Song, Flinch, Encore, Destiny Bond, Status, Wish, Untargetable & Ability ticks
	_time_since_switch_in += delta
	_tick_protect(delta)
	_tick_taunt(delta)
	_tick_perish_song(delta)
	if _swap_invuln_timer > 0.0:
		_swap_invuln_timer = maxf(0.0, _swap_invuln_timer - delta)
	if _monarch_haste_timer > 0.0:
		_monarch_haste_timer = maxf(0.0, _monarch_haste_timer - delta)
	if _flinch_timer > 0.0:
		_flinch_timer = maxf(0.0, _flinch_timer - delta)
	if _windup_timer > 0.0:
		_windup_timer = maxf(0.0, _windup_timer - delta)
		if _windup_timer == 0.0:
			_is_winding_up_attack = false
	if _encore_timer > 0.0:
		_encore_timer = maxf(0.0, _encore_timer - delta)
		if _encore_timer == 0.0:
			_encore_move_id = ""
			_emit_callout("ENCORE ENDED", Color(0.75, 0.85, 0.96), Vector2(0, -14))
	if _destiny_bond_timer > 0.0:
		_destiny_bond_timer = maxf(0.0, _destiny_bond_timer - delta)
	if _salac_haste_timer > 0.0:
		_salac_haste_timer = maxf(0.0, _salac_haste_timer - delta)
	_tick_timed_stat_debuffs(delta)

	_tick_status_effects(delta)
	if hp <= 0:
		return

	# Transferable Wish heal on this battler's side
	var wish_heal: int = GameState.tick_side_wish(get_battle_side(), delta)
	if wish_heal > 0 and hp > 0 and state != State.FAINT:
		var old_hp: int = hp
		hp = mini(max_hp, hp + wish_heal)
		var gained: int = hp - old_hp
		if gained > 0:
			_sync_hp_to_party()
			hp_changed.emit(hp, max_hp)
			_emit_callout("WISH CAME TRUE +%d!" % gained, Color(1.0, 0.94, 0.56), Vector2(0, -16))

	# Two-stage invulnerable reposition (Dig / Fly / Dive / Phantom Force)
	_tick_untargetable_phase(delta)

	# AbilityManager real-time cooldown & movement ticks (Speed Boost, Tectonic Momentum)
	AbilityManager.on_cooldown_tick(self, delta, _is_continuously_moving or velocity.length_squared() > 4.0)


var exhibition_level := 0
var party_vitals_restored := false


func exhibition_member(source: Dictionary) -> Dictionary:
	if exhibition_level <= 0:
		return source
	var copy := source.duplicate(true)
	var ratio := float(copy.hp) / maxf(1.0, copy.max_hp)
	copy.level = exhibition_level
	GameState._recalculate_member_stats(copy)
	copy.hp = clampi(roundi(copy.max_hp * ratio), 1 if ratio > 0 else 0, copy.max_hp)
	return copy


func sync_from_party(index: int = -1) -> void:
	var idx: int = index if index >= 0 else party_index
	if idx < 0 or idx >= GameState.party.size():
		return
	if idx != _ability_history_party_index:
		load_once_per_battle_abilities(party_ability_history.get(idx, {}))
		_ability_history_party_index = idx
	party_index = idx
	var member := exhibition_member(GameState.party[idx])
	var keep_live_prml_form: bool = (
		is_primal_awakened
		and not _pre_prml_snapshot.is_empty()
		and str(member.get("species_id", "")).strip_edges().to_lower() == species_id.strip_edges().to_lower()
	)
	if keep_live_prml_form:
		# Preserve active Mega Evolution / Ultra Burst / Primal form mid-battle (e.g. Bag heal or multi-Pokemon trainer EXP gain)
		# while syncing fresh HP, level, status, held item, and friendship from GameState.party!
		var prev_max_hp := maxi(1, max_hp)
		var new_base_max_hp := maxi(1, int(member.get("max_hp", max_hp)))
		var hp_delta := new_base_max_hp - int(_pre_prml_snapshot.get("max_hp", prev_max_hp))
		if hp_delta > 0:
			max_hp = maxi(1, max_hp + hp_delta)
			_pre_prml_snapshot["max_hp"] = new_base_max_hp
			_pre_prml_snapshot["atk"] = maxi(1, int(member.get("atk", _pre_prml_snapshot.get("atk", atk))))
			_pre_prml_snapshot["def"] = maxi(1, int(member.get("def", _pre_prml_snapshot.get("def", def))))
			_pre_prml_snapshot["sp_atk"] = maxi(1, int(member.get("sp_atk", _pre_prml_snapshot.get("sp_atk", sp_atk))))
			_pre_prml_snapshot["sp_def"] = maxi(1, int(member.get("sp_def", _pre_prml_snapshot.get("sp_def", sp_def))))
			_pre_prml_snapshot["spd"] = maxi(1, int(member.get("spd", _pre_prml_snapshot.get("spd", spd))))
		level = int(member.get("level", level))
		hp = clampi(int(member.get("hp", hp)), 0, max_hp)
		var raw_held_prml := str(member.get("held_item", ""))
		held_item = "" if (GameState != null and GameState.is_party_item_knocked_off(idx)) else raw_held_prml
		status = parse_status_value(member.get("status", StatusCondition.NONE))
		friendship = clampi(int(member.get("friendship", 70)), 0, 255)
		hp_changed.emit(hp, max_hp)
		status_changed.emit(status)
		return
	species_id = str(member.get("species_id", species_id)).to_lower()
	current_form_id = DeoxysFormDB.get_member_form_id(member) if DeoxysFormDB.is_deoxys_member(member) else str(member.get("current_form_id", "")).strip_edges().to_lower()
	display_name = str(member.get("display_name", display_name))
	level = int(member.get("level", level))
	max_hp = maxi(1, int(member.get("max_hp", max_hp)))
	hp = clampi(int(member.get("hp", max_hp)), 0, max_hp)
	atk = maxi(1, int(member.get("atk", atk)))
	def = maxi(1, int(member.get("def", def)))
	sp_atk = maxi(1, int(member.get("sp_atk", sp_atk)))
	sp_def = maxi(1, int(member.get("sp_def", sp_def)))
	spd = maxi(1, int(member.get("spd", spd)))
	var raw_held := str(member.get("held_item", ""))
	held_item = "" if (GameState != null and GameState.is_party_item_knocked_off(idx)) else raw_held
	status = parse_status_value(member.get("status", StatusCondition.NONE))
	ability = str(member.get("ability", ability))
	is_shiny = bool(member.get("is_shiny", member.get("shiny", is_shiny)))
	is_shadow = bool(member.get("is_shadow", false)) or ExclusiveAnomaliesDB.is_shadow_species(species_id) or ExclusiveAnomaliesDB.is_shadow_species(current_form_id)
	set_shadow_aura_active(is_shadow)
	friendship = clampi(int(member.get("friendship", 70)), 0, 255)
	_loyalty_endure_used = false
	_monarch_endure_used = false
	_monarch_haste_timer = 0.0
	anomaly_variant = AnomalyVariantDB.resolve_effective_variant(member)
	purified_eclipse = bool(member.get("purified_eclipse", false))
	var anom_ab := AnomalyVariantDB.get_ability_override(anomaly_variant)
	if not anom_ab.is_empty():
		ability = anom_ab

	var member_types = member.get("types", [])
	if member_types is Array and not member_types.is_empty():
		types.clear()
		for t in member_types:
			types.append(str(t))
	# Phase 5: Paleo-Aspect Attunement grants clean secondary typing in live combat (zero sprite breakage!)
	var aspect_type := str(member.get("attuned_aspect_type", "")).strip_edges()
	if not aspect_type.is_empty():
		var has_t := false
		for existing_t in types:
			if str(existing_t).to_lower() == aspect_type.to_lower():
				has_t = true
				break
		if not has_t:
			if types.size() >= 2:
				types[1] = aspect_type
			else:
				types.append(aspect_type)
	sync_multitype_from_held_item()
	is_fused = bool(member.get("is_fused", false))
	head_species_id = str(member.get("head_species_id", member.get("head_id", ""))).strip_edges().to_lower()
	body_species_id = str(member.get("body_species_id", member.get("body_id", ""))).strip_edges().to_lower()
	_traced_original_ability = ""
	_cursed_body_disabled_move = ""
	_cursed_body_disabled_turns = 0
	is_triple_fused = bool(member.get("is_triple_fused", false))
	is_unstable_chimera = bool(member.get("is_unstable_chimera", false))
	boss_hp_segments = maxi(1, int(member.get("boss_hp_segments", 1)))
	_source_ivs = (member["ivs"] as Dictionary).duplicate(true) if (member.get("ivs") is Dictionary) else {}
	_source_evs = (member["evs"] as Dictionary).duplicate(true) if (member.get("evs") is Dictionary) else {}
	_source_nature = str(member.get("nature", "hardy"))
	_source_nature_override = str(member.get("nature_stat_override", ""))


func _sync_hp_to_party() -> void:
	# Recoil and contact effects can finish after the victory signal.
	if party_vitals_restored:
		return
	if is_in_group("player_battlers") and party_index >= 0 and party_index < GameState.party.size():
		var value:=hp
		if exhibition_level>0 and hp>0:
			value=maxi(1,roundi(float(hp)*GameState.party[party_index].max_hp/maxi(1,max_hp)))
		GameState.party[party_index]["hp"] = value


static func parse_status_value(raw_status: Variant) -> int:
	if raw_status is int:
		return clampi(int(raw_status), StatusCondition.NONE, StatusCondition.FREEZE)
	match str(raw_status).strip_edges().to_lower():
		"burn", "brn":
			return StatusCondition.BURN
		"poison", "psn":
			return StatusCondition.POISON
		"badly_poisoned", "toxic", "tox":
			return StatusCondition.BADLY_POISONED
		"paralysis", "par":
			return StatusCondition.PARALYSIS
		"sleep", "slp":
			return StatusCondition.SLEEP
		"freeze", "frz":
			return StatusCondition.FREEZE
		_:
			return StatusCondition.NONE


static func status_to_string(status_code: int) -> String:
	match status_code:
		StatusCondition.BURN:
			return "burn"
		StatusCondition.POISON:
			return "poison"
		StatusCondition.BADLY_POISONED:
			return "badly_poisoned"
		StatusCondition.PARALYSIS:
			return "paralysis"
		StatusCondition.SLEEP:
			return "sleep"
		StatusCondition.FREEZE:
			return "freeze"
		_:
			return ""


func clear_status() -> void:
	status = StatusCondition.NONE
	_sleep_timer = 0.0
	_freeze_timer = 0.0
	_status_dot_timer = 0.0
	_toxic_counter = 1
	if is_in_group("player_battlers") and party_index >= 0 and party_index < GameState.party.size():
		GameState.party[party_index]["status"] = ""
	status_changed.emit(status)


func reset_move_cooldowns() -> void:
	_move_cooldowns.clear()
	_choice_locked_move_id = ""
	_leftovers_timer = 0.0
	_grassy_regen_timer = 0.0
	_time_since_switch_in = 0.0
	_flinch_timer = 0.0
	_is_winding_up_attack = false
	_windup_timer = 0.0
	_sticky_web_debuffed = false
	_grounded_by_move = false
	_untargetable_timer = 0.0
	_untargetable_move_id = ""
	_pending_erupt_move = null
	_pending_erupt_target = null
	_last_used_move_id = ""
	_encore_move_id = ""
	_encore_timer = 0.0
	_destiny_bond_timer = 0.0
	_is_continuously_moving = false
	reset_weakness_policy()
	reset_stat_stages()
	reset_focus_energy()
	clear_move_trap(true)
	clear_perish_song(true)
	reset_protect_state()
	clear_substitute(true)
	clear_taunt(true)
	MesozoicVFXManager.clear_beast_boost_aura(self)
	set_protosynthesis_aura_active(false)
	_swap_invuln_timer = 0.0


func reset_stat_stages_only() -> void:
	## Canon Haze reset: clears the 5 stat stages (-6..+6) and timed/Sticky Web stat debuffs
	## without wiping Protosynthesis, Beast Boost, or Apex Overdrive!
	for key in STAT_STAGE_KEYS:
		stat_stages[key] = 0
	_timed_stat_debuffs.clear()
	_sticky_web_debuffed = false
	stat_stages_changed.emit(stat_stages.duplicate())


func reset_stat_stages() -> void:
	for key in STAT_STAGE_KEYS:
		stat_stages[key] = 0
	beast_boost_stat = ""
	beast_boost_bonus = 0.0
	MesozoicVFXManager.clear_beast_boost_aura(self)
	protosynthesis_active = false
	protosynthesis_stat = ""
	protosynthesis_source = ""
	is_apex_overdrive = false
	set_protosynthesis_aura_active(false)
	_timed_stat_debuffs.clear()
	_sticky_web_debuffed = false
	stat_stages_changed.emit(stat_stages.duplicate())


func _tick_timed_stat_debuffs(delta: float) -> void:
	if _timed_stat_debuffs.is_empty():
		return
	var expired: Array[String] = []
	for raw_k in _timed_stat_debuffs.keys():
		var k := str(raw_k)
		var entry: Dictionary = _timed_stat_debuffs[k] as Dictionary
		var rem := float(entry.get("time_left", 0.0)) - delta
		if rem <= 0.0:
			expired.append(k)
		else:
			entry["time_left"] = rem
			_timed_stat_debuffs[k] = entry
	for k in expired:
		_timed_stat_debuffs.erase(k)
	if not expired.is_empty():
		stat_stages_changed.emit(stat_stages.duplicate())


func apply_timed_stat_debuff(stat_key: String, mult: float, duration: float, show_callout: bool = true, attacker: ArenaBattler = null, move_data: MoveVFXData = null) -> bool:
	var key := stat_key.strip_edges().to_lower()
	if not stat_stages.has(key) or duration <= 0.0:
		return false
	if is_immune_to_stat_drop(key, attacker, move_data):
		if show_callout:
			_emit_callout("STAT DROP BLOCKED!", Color(0.75, 0.85, 1.0), Vector2(0, -14))
		return false
	var clamped_mult := clampf(mult, 0.40, 1.0)
	_timed_stat_debuffs[key] = { "mult": clamped_mult, "time_left": duration }
	stat_stages_changed.emit(stat_stages.duplicate())
	if show_callout:
		var short_name := key.replace("sp_atk", "SPA").replace("sp_def", "SPD").replace("spd", "SPE").to_upper()
		var pct := int(round((1.0 - clamped_mult) * 100.0))
		_emit_callout("-%d%% %s (%.0fs)!" % [pct, short_name, duration], Color(0.98, 0.56, 0.36), Vector2(0, -14))
	return true


func has_timed_stat_debuff(stat_key: String) -> bool:
	var key := stat_key.strip_edges().to_lower()
	if not _timed_stat_debuffs.has(key):
		return false
	return float((_timed_stat_debuffs[key] as Dictionary).get("time_left", 0.0)) > 0.0


func modify_stat_stage(stat_key: String, delta: int, show_callout: bool = true) -> int:
	var key := stat_key.strip_edges().to_lower()
	if not stat_stages.has(key) or delta == 0:
		return 0

	var eff_delta := delta
	if has_ability("contrary"):
		eff_delta = -delta
		AbilityManager.emit_ability_proc(self, "contrary", "INVERTED")

	var old_stage := int(stat_stages[key])
	var new_stage := clampi(old_stage + eff_delta, MIN_STAT_STAGE, MAX_STAT_STAGE)
	var actual_delta := new_stage - old_stage
	if actual_delta == 0:
		return 0

	stat_stages[key] = new_stage
	stat_stages_changed.emit(stat_stages.duplicate())

	if show_callout:
		var short_name := key.replace("sp_atk", "SPA").replace("sp_def", "SPD").replace("spd", "SPE").to_upper()
		var sign_str := "+" if actual_delta > 0 else ""
		var col := Color(0.40, 0.94, 0.65) if actual_delta > 0 else Color(0.98, 0.45, 0.42)
		_emit_callout("%s%d %s!" % [sign_str, actual_delta, short_name], col, Vector2(0, -14))

	return actual_delta


func get_stage_multiplier_from_value(stage: int) -> float:
	var clamped := clampi(stage, MIN_STAT_STAGE, MAX_STAT_STAGE)
	if clamped >= 0:
		return float(2 + clamped) / 2.0
	return 2.0 / float(2 - clamped)


func get_stat_stage(stat_key: String) -> int:
	var key := stat_key.strip_edges().to_lower()
	return int(stat_stages.get(key, 0))


func get_stat_stage_multiplier(stat_key: String) -> float:
	var key := stat_key.strip_edges().to_lower()
	var base_mult := get_stage_multiplier_from_value(int(stat_stages.get(key, 0)))
	if not beast_boost_stat.is_empty() and key == beast_boost_stat and beast_boost_bonus > 0.0:
		base_mult *= (1.0 + clampf(beast_boost_bonus, 0.0, 0.45))
	if protosynthesis_active and not protosynthesis_stat.is_empty() and key == protosynthesis_stat and key != "spd":
		base_mult *= 1.30
	if is_shadow and (key == "def" or key == "sp_def"):
		base_mult *= ExclusiveAnomaliesDB.SHADOW_DEFENSE_MULT # -10% Def/SpD from Shadow Aura
	if _timed_stat_debuffs.has(key):
		var entry: Dictionary = _timed_stat_debuffs[key] as Dictionary
		if float(entry.get("time_left", 0.0)) > 0.0:
			base_mult *= float(entry.get("mult", 1.0))
	return base_mult


static func get_hud_stat_abbr(stat_key: String) -> String:
	match stat_key.strip_edges().to_lower():
		"atk", "attack":
			return "ATK"
		"def", "defense":
			return "DEF"
		"sp_atk", "spa", "special_attack":
			return "SPA"
		"sp_def", "spd_def", "special_defense":
			return "SPD"
		"spd", "spe", "speed":
			return "SPE"
		"acc", "accuracy":
			return "ACC"
		"eva", "evasion":
			return "EVA"
		_:
			return stat_key.strip_edges().left(3).to_upper()


func get_active_hud_stat_modifiers() -> Array[Dictionary]:
	## Returns all live battle stat modifiers (standard -6..+6 stages, accuracy/evasion if set,
	## timed debuffs, Protosynthesis/Quark Drive, Beast Boost, and Focus Energy crit boosts)
	## formatted for PB Ranked HUD stat strips and overhead indicators.
	var mods: Array[Dictionary] = []
	var ordered_keys: Array[String] = ["atk", "def", "sp_atk", "sp_def", "spd", "acc", "eva"]
	for key in ordered_keys:
		var stg: int = int(stat_stages.get(key, 0))
		if stg == 0:
			continue
		var abbr := get_hud_stat_abbr(key)
		var is_pos := stg > 0
		var sign_str := "+" if is_pos else ""
		mods.append({
			"id": key,
			"kind": "stage",
			"abbr": abbr,
			"stage": stg,
			"is_positive": is_pos,
			"label": "%s %s%d" % [abbr, sign_str, stg],
			"compact": "%s%s%d" % [abbr, sign_str, stg],
			"mult": get_stage_multiplier_from_value(stg),
		})

	for raw_dk in _timed_stat_debuffs.keys():
		var dk := str(raw_dk)
		var entry: Dictionary = _timed_stat_debuffs[dk] as Dictionary
		var rem := float(entry.get("time_left", 0.0))
		if rem <= 0.0:
			continue
		var mult := float(entry.get("mult", 1.0))
		var pct := int(round((1.0 - mult) * 100.0))
		var abbr := get_hud_stat_abbr(dk)
		mods.append({
			"id": "timed_" + dk,
			"kind": "timed_debuff",
			"abbr": abbr,
			"stage": -1,
			"is_positive": false,
			"label": "%s -%d%%" % [abbr, pct],
			"compact": "%s-%d%%" % [abbr, pct],
			"time_left": rem,
		})

	if protosynthesis_active and not protosynthesis_stat.is_empty():
		var p_abbr := get_hud_stat_abbr(protosynthesis_stat)
		var is_quark := has_ability("quark_drive")
		var prefix := "QRK" if is_quark else "PRO"
		mods.append({
			"id": "paradox_" + protosynthesis_stat,
			"kind": "paradox",
			"abbr": p_abbr,
			"stage": 1,
			"is_positive": true,
			"label": "%s %s" % [prefix, p_abbr],
			"compact": "%s·%s" % [prefix, p_abbr],
		})

	if not beast_boost_stat.is_empty() and beast_boost_bonus > 0.0:
		var bb_abbr := get_hud_stat_abbr(beast_boost_stat)
		var bb_pct := int(round(clampf(beast_boost_bonus, 0.0, 0.45) * 100.0))
		mods.append({
			"id": "beast_" + beast_boost_stat,
			"kind": "beast",
			"abbr": bb_abbr,
			"stage": maxi(1, int(round(beast_boost_bonus / 0.15))),
			"is_positive": true,
			"label": "BB %s+%d%%" % [bb_abbr, bb_pct],
			"compact": "BB %s" % bb_abbr,
		})

	if _focus_energy_active:
		mods.append({
			"id": "crit",
			"kind": "crit",
			"abbr": "CRT",
			"stage": 2,
			"is_positive": true,
			"label": "CRIT +2",
			"compact": "CRT+2",
		})

	return mods


func has_active_hud_stat_modifiers() -> bool:
	for key in ["atk", "def", "sp_atk", "sp_def", "spd", "acc", "eva"]:
		if int(stat_stages.get(key, 0)) != 0:
			return true
	for raw_dk in _timed_stat_debuffs.keys():
		var entry: Dictionary = _timed_stat_debuffs[raw_dk] as Dictionary
		if float(entry.get("time_left", 0.0)) > 0.0:
			return true
	if protosynthesis_active and not protosynthesis_stat.is_empty():
		return true
	if not beast_boost_stat.is_empty() and beast_boost_bonus > 0.0:
		return true
	return _focus_energy_active


func is_focus_energy_active() -> bool:
	return _focus_energy_active


func reset_focus_energy() -> void:
	if not _focus_energy_active:
		return
	_focus_energy_active = false
	focus_energy_changed.emit(false)


func apply_focus_energy() -> bool:
	if _focus_energy_active or state == State.FAINT or hp <= 0:
		return false

	_focus_energy_active = true
	focus_energy_changed.emit(true)

	_emit_callout("FOCUS ENERGY (+2 CRIT)!", Color(1.0, 0.72, 0.25), Vector2(0, -14))

	if is_inside_tree():
		_play_modulate_pulse(Color(1.40, 1.05, 0.65), 0.08, 0.18)

		var sfx := get_tree().get_first_node_in_group("battle_sfx") as BattleSFX
		if sfx:
			sfx.play(BattleSFX.Cue.PARRY, 0.02, 1.25)

	return true


func is_immune_to_crits(attacker: ArenaBattler = null, move_data: MoveVFXData = null) -> bool:
	if RelicManager.blocks_crits(self):
		return true
	if AbilityManager.move_ignores_defender_ability(attacker, move_data, self):
		return false
	return has_ability("battle_armor") or has_ability("shell_armor")


func get_crit_stage(move_data: MoveVFXData) -> int:
	var stage := move_data.crit_stage_bonus if move_data else 0
	if _focus_energy_active:
		stage += 2
	var ab_crit: int = int(AbilityManager.get_ability_data(ability).get("crit_stage_bonus", 0))
	if ab_crit > 0:
		stage += ab_crit
	elif has_ability("super_luck"):
		stage += 1
	stage += RelicManager.get_crit_stage_bonus(self)
	return clampi(stage, 0, CRIT_CHANCES.size() - 1)


func roll_critical_hit(move_data: MoveVFXData, target: ArenaBattler) -> bool:
	if move_data == null or move_data.power <= 0:
		return false
	# Never roll extra crits on follow-up ticks of multi-tick sustained beams!
	if _suppress_secondary_tick_procs:
		return false
	if is_instance_valid(target) and target.is_immune_to_crits(self, move_data):
		return false
	# Merciless: attacks against Poisoned or Badly Poisoned targets always land a Critical Hit!
	if has_ability("merciless") and is_instance_valid(target) and (target.status == StatusCondition.POISON or target.status == StatusCondition.BADLY_POISONED):
		AbilityManager.emit_ability_proc(self, "merciless", "ALWAYS CRIT")
		return true

	var stage := get_crit_stage(move_data)
	# Early-game anti-spike cushion: standard wild/early enemies (non-Alpha, stage 0) do not surprise-crit Lv. <= 10 starters
	if (not is_player) and (not is_alpha) and stage == 0 and is_instance_valid(target) and target.is_player and target.level <= 10:
		return false
	# Mainline Pokémon balanced crit table: 1/24 (~4.17%) base chance at stage 0
	return randf() < CRIT_CHANCES[stage]


func try_trigger_anger_point(is_crit: bool) -> bool:
	if not is_crit or state == State.FAINT or hp <= 0:
		return false
	if not has_ability("anger_point"):
		return false

	var current_atk := int(stat_stages.get("atk", 0))
	var needed := MAX_STAT_STAGE - current_atk
	if needed <= 0:
		return false

	_emit_callout("ANGER POINT: MAX ATK!", Color(1.0, 0.28, 0.22), Vector2(0, -14))

	if is_inside_tree():
		_play_modulate_pulse(Color(1.55, 0.50, 0.45), 0.08, 0.22)

		var sfx := get_tree().get_first_node_in_group("battle_sfx") as BattleSFX
		if sfx:
			sfx.play(BattleSFX.Cue.PARRY, 0.03, 0.78)

	modify_stat_stage("atk", needed, false)
	return true


func export_baton_pass_payload() -> Dictionary:
	return {
		"stat_stages": stat_stages.duplicate(true),
		"focus_energy": _focus_energy_active,
		"substitute_hp": get_substitute_hp(),
		"substitute_max_hp": get_substitute_max_hp(),
	}


func apply_baton_pass_payload(payload: Dictionary) -> void:
	if payload.is_empty():
		return

	var incoming_stages: Variant = payload.get("stat_stages", {})
	if incoming_stages is Dictionary:
		for key in STAT_STAGE_KEYS:
			stat_stages[key] = clampi(int(incoming_stages.get(key, 0)), MIN_STAT_STAGE, MAX_STAT_STAGE)
		stat_stages_changed.emit(stat_stages.duplicate())

	var incoming_focus := bool(payload.get("focus_energy", false))
	if incoming_focus != _focus_energy_active:
		_focus_energy_active = incoming_focus
		focus_energy_changed.emit(_focus_energy_active)

	var sub_hp: int = int(payload.get("substitute_hp", 0))
	var sub_max: int = int(payload.get("substitute_max_hp", sub_hp))
	if sub_hp > 0:
		_spawn_substitute_decoy(sub_hp, maxi(sub_hp, sub_max), _get_substitute_spawn_pos())
	else:
		clear_substitute(true)

	_emit_callout("BATON PASS RECEIVED!", Color(0.45, 0.94, 1.0), Vector2(0, -14))


func execute_baton_pass() -> void:
	if state == State.FAINT or hp <= 0:
		return

	_emit_callout("BATON PASS!", Color(0.45, 0.94, 1.0), Vector2(0, -14))

	if is_inside_tree():
		var sfx := get_tree().get_first_node_in_group("battle_sfx") as BattleSFX
		if sfx:
			sfx.play(BattleSFX.Cue.PARRY, 0.02, 1.45)

	baton_pass_requested.emit(self, export_baton_pass_payload())


func execute_pivot_switch(move_data: MoveVFXData = null) -> void:
	if state == State.FAINT or hp <= 0:
		return

	# The controller may reject the request (no reserve, trio core or final KO).
	# The battle scene announces a pivot after the replacement actually arrives.
	pivot_switch_requested.emit(self, move_data.move_id if move_data else "")


# ==============================================================================
# Trapping (Shadow Tag, Arena Trap, Mean Look / Block / Spider Web, Shed Shell)
# ==============================================================================

func is_immune_to_trapping() -> bool:
	if has_type("ghost"):
		return true
	if get_held_item_id() == "shed_shell":
		return true
	return false


func apply_move_trap(source: ArenaBattler, move_name: String) -> bool:
	if state == State.FAINT or hp <= 0 or not is_instance_valid(source):
		return false

	if is_immune_to_trapping():
		_emit_callout("CANNOT BE TRAPPED!", Color(0.75, 0.85, 1.0), Vector2(0, -14))
		return false

	if _trapped_by_move_source == source and _trapped_by_move_source_gen == source._switch_generation:
		return false # Already trapped by this battler

	clear_move_trap(false)
	_trapped_by_move_source = source
	_trapped_by_move_source_gen = source._switch_generation
	_trapped_by_move_name = move_name.strip_edges().to_upper()
	if _trapped_by_move_name == "":
		_trapped_by_move_name = "MEAN LOOK"

	if source.has_signal("fainted") and not source.fainted.is_connected(_on_trap_source_fainted):
		source.fainted.connect(_on_trap_source_fainted)
	if not source.tree_exiting.is_connected(_on_trap_source_left):
		source.tree_exiting.connect(_on_trap_source_left)

	_emit_callout("TRAPPED BY %s!" % _trapped_by_move_name, Color(0.95, 0.36, 0.44), Vector2(0, -14))

	if is_inside_tree():
		var sfx := get_tree().get_first_node_in_group("battle_sfx") as BattleSFX
		if sfx:
			sfx.play(BattleSFX.Cue.PARRY, 0.02, 0.72)

	trapped_state_changed.emit()
	return true


func clear_move_trap(emit_change: bool = true) -> void:
	if is_instance_valid(_trapped_by_move_source):
		if _trapped_by_move_source.has_signal("fainted") and _trapped_by_move_source.fainted.is_connected(_on_trap_source_fainted):
			_trapped_by_move_source.fainted.disconnect(_on_trap_source_fainted)
		if _trapped_by_move_source.tree_exiting.is_connected(_on_trap_source_left):
			_trapped_by_move_source.tree_exiting.disconnect(_on_trap_source_left)

	var was_trapped := _trapped_by_move_source != null or _trapped_by_move_name != ""
	_trapped_by_move_source = null
	_trapped_by_move_name = ""
	_trapped_by_move_source_gen = -1

	if emit_change and was_trapped:
		trapped_state_changed.emit()


func _on_trap_source_fainted(_battler: ArenaBattler) -> void:
	_on_trap_source_left()


func _on_trap_source_left() -> void:
	clear_move_trap(true)


func get_trapping_ability_name() -> String:
	if state == State.FAINT or hp <= 0 or is_immune_to_trapping():
		return ""

	# 1. Persistent move trap (Mean Look, Block, Spider Web, Fossil Clamp, Magma Storm, etc.)
	if _trapped_by_move_source != null:
		if (
			is_instance_valid(_trapped_by_move_source)
			and _trapped_by_move_source.is_inside_tree()
			and _trapped_by_move_source.state != State.FAINT
			and _trapped_by_move_source.hp > 0
			and _trapped_by_move_source._switch_generation == _trapped_by_move_source_gen
		):
			return _trapped_by_move_name
		clear_move_trap(false)

	# 2. Passive ability traps (Shadow Tag, Arena Trap, Magnet Pull)
	for opp in get_opposing_battlers():
		if not is_instance_valid(opp) or opp.state == State.FAINT or opp.hp <= 0:
			continue
		if opp.has_ability("shadow_tag") and not has_ability("shadow_tag"):
			return "SHADOW TAG"
		if opp.has_ability("arena_trap") and is_grounded():
			return "ARENA TRAP"
		if opp.has_ability("magnet_pull") and has_type("steel"):
			return "MAGNET PULL"

	return ""


func can_manually_switch() -> bool:
	return get_trapping_ability_name() == ""


# ==============================================================================
# Perish Song
# ==============================================================================

func get_perish_count() -> int:
	return _perish_count


func is_immune_to_perish_song(caster: ArenaBattler = null, move_data: MoveVFXData = null) -> bool:
	if caster != null and AbilityManager.move_ignores_defender_ability(caster, move_data, self):
		return false
	return has_ability("soundproof")


func clear_perish_song(emit_change: bool = true) -> void:
	var was_active := _perish_count > 0
	_perish_count = 0
	_perish_tick_timer = 0.0
	if emit_change and was_active:
		perish_count_changed.emit(0)


func apply_perish_song(caster: ArenaBattler = null, move_data: MoveVFXData = null) -> bool:
	if state == State.FAINT or hp <= 0 or _perish_count > 0:
		return false

	if is_immune_to_perish_song(caster, move_data):
		_emit_callout("SOUNDPROOF!", Color(0.75, 0.85, 1.0), Vector2(0, -14))
		return false

	_perish_count = PERISH_START_COUNT
	_perish_tick_timer = 0.0
	perish_count_changed.emit(_perish_count)

	_emit_callout("PERISH COUNT: 3!", Color(0.86, 0.48, 1.0), Vector2(0, -16))
	return true


func execute_perish_song() -> void:
	var ps_mv := MoveDatabase.get_move("perish_song")
	var affected_any := apply_perish_song(self, ps_mv)
	for opp in get_opposing_battlers():
		if is_instance_valid(opp) and opp.apply_perish_song(self, ps_mv):
			affected_any = true

	if affected_any and is_inside_tree():
		var sfx := get_tree().get_first_node_in_group("battle_sfx") as BattleSFX
		if sfx:
			sfx.play(BattleSFX.Cue.PARRY, 0.02, 0.65)


func _tick_perish_song(delta: float) -> void:
	if _perish_count <= 0 or state == State.FAINT or hp <= 0:
		return

	_perish_tick_timer += delta
	if _perish_tick_timer < PERISH_TICK_INTERVAL:
		return

	_perish_tick_timer = 0.0
	_perish_count -= 1
	perish_count_changed.emit(_perish_count)

	if _perish_count > 0:
		var col := Color(1.0, 0.30, 0.30) if _perish_count == 1 else Color(0.86, 0.48, 1.0)
		_emit_callout("PERISH COUNT: %d!" % _perish_count, col, Vector2(0, -16))
	else:
		_emit_callout("PERISHED!", Color(1.0, 0.22, 0.28), Vector2(0, -16))
		_handle_faint()


# ==============================================================================
# Protection (Protect / Detect / Spiky Shield / Endure / Screens)
# ==============================================================================

func is_protected() -> bool:
	return _protect_timer > 0.0 and state != State.FAINT and hp > 0


func is_enduring() -> bool:
	return _endure_timer > 0.0 and state != State.FAINT and hp > 0


func has_active_defensive_screen() -> bool:
	if GameState == null:
		return false
	var side := get_battle_side()
	return (
		GameState.has_side_screen(side, "reflect")
		or GameState.has_side_screen(side, "light_screen")
		or GameState.has_side_screen(side, "aurora_veil")
	)


func get_protect_success_chance() -> float:
	if _consecutive_protects <= 0:
		return 1.0
	return 1.0 / pow(PROTECT_DECAY_DIVISOR, float(_consecutive_protects))


func reset_protect_state() -> void:
	var was_active := _protect_timer > 0.0
	_protect_timer = 0.0
	_endure_timer = 0.0
	_spiky_shield_active = false
	_burning_bulwark_active = false
	_consecutive_protects = 0
	if was_active:
		protect_state_changed.emit(false)


func on_non_protect_move_used() -> void:
	_consecutive_protects = 0


func try_activate_protect(move_data: MoveVFXData) -> bool:
	if state == State.FAINT or hp <= 0 or move_data == null:
		return false

	var success_chance := get_protect_success_chance()
	if success_chance < 1.0 and randf() > success_chance:
		_consecutive_protects = 0
		_emit_callout("PROTECT FAILED!", Color(0.88, 0.45, 0.45), Vector2(0, -14))
		return false

	_consecutive_protects += 1
	var prot_dur := maxf(0.4, move_data.protect_duration)
	if get_held_item_id() == "resonance_amp":
		prot_dur *= 1.20

	var mid := str(move_data.move_id).strip_edges().to_lower()
	if mid == "endure":
		_endure_timer = prot_dur
		_emit_callout("BRACED!", Color(1.0, 0.84, 0.36), Vector2(0, -14))
	else:
		_protect_timer = prot_dur
		_spiky_shield_active = (mid == "spiky_shield")
		_burning_bulwark_active = (mid == "burning_bulwark")
		protect_state_changed.emit(true)
		var shield_label := "BURNING BULWARK!" if _burning_bulwark_active else ("SPIKY SHIELD!" if _spiky_shield_active else "PROTECTED!")
		var shield_col := Color(1.0, 0.48, 0.16) if _burning_bulwark_active else (Color(0.48, 0.94, 0.44) if _spiky_shield_active else Color(0.42, 0.94, 0.88))
		_emit_callout(shield_label, shield_col, Vector2(0, -14))

	if is_inside_tree():
		_play_modulate_pulse(Color(0.75, 1.35, 1.35), 0.08, 0.20)

		var sfx := get_tree().get_first_node_in_group("battle_sfx") as BattleSFX
		if sfx:
			sfx.play(BattleSFX.Cue.PARRY, 0.02, 1.50)

	return true


func _tick_protect(delta: float) -> void:
	if _endure_timer > 0.0:
		_endure_timer = maxf(0.0, _endure_timer - delta)
	if _protect_timer <= 0.0:
		return
	_protect_timer = maxf(0.0, _protect_timer - delta)
	if _protect_timer == 0.0:
		_spiky_shield_active = false
		_burning_bulwark_active = false
		protect_state_changed.emit(false)


func try_block_with_protect(move_data: MoveVFXData, attacker: ArenaBattler = null) -> bool:
	if not is_protected():
		return false
	if move_data != null and move_data.bypasses_protect:
		if move_data.move_id == "feint":
			_protect_timer = 0.0
			_spiky_shield_active = false
			_burning_bulwark_active = false
			protect_state_changed.emit(false)
			_emit_callout("PROTECT BROKEN!", Color(1.0, 0.72, 0.34), Vector2(0, -16))
		return false
	# Unseen Fist: contact attacks pierce Protect / Detect barriers!
	if move_data != null and move_data.is_contact and is_instance_valid(attacker) and attacker.has_ability("unseen_fist"):
		attacker._emit_callout("UNSEEN FIST PIERCE!", Color("#6A84C8"), Vector2(0, -16))
		AbilityManager.emit_ability_proc(attacker, "unseen_fist", "PIERCED PROTECT")
		return false

	if is_instance_valid(_protect_shield):
		_protect_shield.flash_block()

	_emit_callout("BLOCKED!", Color(0.42, 0.94, 0.88), Vector2(0, -16))

	if _spiky_shield_active and move_data != null and move_data.is_contact and is_instance_valid(attacker) and attacker != self and attacker.hp > 0:
		if not attacker.has_ability("magic_guard"):
			var spiky_dmg: int = maxi(1, int(floor(float(attacker.max_hp) / 8.0)))
			attacker.hp = maxi(0, attacker.hp - spiky_dmg)
			attacker._sync_hp_to_party()
			attacker.hp_changed.emit(attacker.hp, attacker.max_hp)
			attacker._emit_callout("SPIKY RECOIL!", Color(0.54, 0.96, 0.44), Vector2(0, -14))
			if attacker.hp <= 0:
				attacker._handle_faint(null)

	if _burning_bulwark_active and move_data != null and move_data.is_contact and is_instance_valid(attacker) and attacker != self and attacker.hp > 0:
		attacker.try_apply_status(StatusCondition.BURN)
		refund_active_cooldowns_pct(0.25)
		_emit_callout("BULWARK BURN! -25% CD", Color(1.0, 0.56, 0.18), Vector2(0, -18))

	# Classic & Real-Time Protect parity for Carved Bastion & Amber Conduit!
	if has_ability("carved_bastion"):
		AbilityManager.on_perfect_guard(self)
	if has_ability("amber_conduit") and is_instance_valid(attacker) and attacker != self and attacker.hp > 0:
		if not attacker.has_type("ground") and not attacker.has_ability("magic_guard"):
			var ac_shock: int = maxi(1, int(floor(float(attacker.max_hp) / 8.0)))
			attacker.hp = maxi(0, attacker.hp - ac_shock)
			attacker._sync_hp_to_party()
			attacker.hp_changed.emit(attacker.hp, attacker.max_hp)
			_emit_callout("AMBER CONDUIT -%d!" % ac_shock, Color(1.0, 0.82, 0.28), Vector2(0, -16))
			AbilityManager.emit_ability_proc(self, "amber_conduit", "-%d SHOCK" % ac_shock)
			attacker.battle_vfx_cue.emit("contact_chip", Color(1.0, 0.86, 0.28), "electric")
			if attacker.hp <= 0:
				attacker._handle_faint(null)

	if is_inside_tree():
		var sfx := get_tree().get_first_node_in_group("battle_sfx") as BattleSFX
		if sfx:
			sfx.play(BattleSFX.Cue.PARRY, 0.03, 1.65)

	return true


# ==============================================================================
# Substitute Decoy, Soundproof, Soundwave VFX, Taunt, Haze & Multi-Hit
# ==============================================================================

func has_substitute() -> bool:
	return is_instance_valid(_active_substitute) and _active_substitute.hp > 0 and state != State.FAINT and hp > 0


func has_active_substitute() -> bool:
	return has_substitute()


func get_substitute_node() -> SubstituteDecoy:
	return _active_substitute if has_substitute() else null


func get_substitute_hp() -> int:
	return _active_substitute.hp if has_substitute() else 0


func get_substitute_max_hp() -> int:
	return _active_substitute.max_hp if has_substitute() else 0


func is_immune_to_move(move_data: MoveVFXData, attacker: ArenaBattler = null) -> bool:
	if move_data != null and move_data.is_sound_based and has_ability("soundproof"):
		if not AbilityManager.move_ignores_defender_ability(attacker, move_data, self):
			return true
	return false


func does_move_bypass_substitute(move_data: MoveVFXData, attacker: ArenaBattler = null) -> bool:
	if move_data != null and (move_data.bypasses_substitute or move_data.is_sound_based):
		return true
	if is_instance_valid(attacker) and attacker.has_ability("infiltrator"):
		return true
	return false


func get_effective_attack_target(opponent: ArenaBattler, move_data: MoveVFXData = null) -> Node2D:
	if not is_instance_valid(opponent):
		return null
	if opponent.has_substitute() and not opponent.does_move_bypass_substitute(move_data, self):
		return opponent.get_substitute_node()
	return opponent


func can_create_substitute() -> bool:
	if state == State.FAINT or hp <= 0 or has_substitute():
		return false
	var cost: int = maxi(1, int(floor(float(max_hp) * 0.25)))
	return hp > cost


func _get_substitute_forward_dir() -> Vector2:
	var forward := Vector2.RIGHT if is_in_group("player_battlers") else Vector2.LEFT
	var opponents := get_opposing_battlers()
	if not opponents.is_empty() and is_instance_valid(opponents[0]):
		var dir := global_position.direction_to(opponents[0].global_position)
		if dir.length_squared() > 0.01:
			forward = dir
	return forward


func _get_substitute_spawn_pos() -> Vector2:
	return global_position + _get_substitute_forward_dir() * 32.0


func try_create_substitute() -> bool:
	if not can_create_substitute():
		var msg := "ALREADY HAS SUBSTITUTE!" if has_substitute() else "NOT ENOUGH HP!"
		_emit_callout(msg, Color(0.88, 0.45, 0.45), Vector2(0, -14))
		return false

	var cost := maxi(1, int(floor(float(max_hp) * 0.25)))
	hp = maxi(1, hp - cost)
	_sync_hp_to_party()
	hp_changed.emit(hp, max_hp)
	try_trigger_held_berry()

	var forward := _get_substitute_forward_dir()
	var spawn_pos := global_position + forward * 32.0
	_spawn_substitute_decoy(cost, cost, spawn_pos)

	# Nudge caster slightly behind the decoy
	if is_inside_tree():
		var step_back := create_tween()
		step_back.tween_property(self, "global_position", global_position - forward * 16.0, 0.14).set_trans(Tween.TRANS_SINE)

	_emit_callout("SUBSTITUTE DEPLOYED!", Color(0.55, 0.94, 0.68), Vector2(0, -14))
	return true


func _spawn_substitute_decoy(sub_hp: int, sub_max_hp: int, spawn_pos: Vector2) -> void:
	clear_substitute(false)
	var decoy := SubstituteDecoy.new()
	var host_parent: Node = get_parent() if get_parent() != null else self
	host_parent.add_child(decoy)
	decoy.setup(self, sub_hp, spawn_pos, sub_max_hp)
	decoy.hp_changed.connect(_on_substitute_hp_changed)
	decoy.destroyed.connect(_on_substitute_destroyed)
	_active_substitute = decoy
	substitute_hp_changed.emit(sub_hp, sub_max_hp)


func clear_substitute(emit_change: bool = true) -> void:
	var had_sub := is_instance_valid(_active_substitute)
	if had_sub:
		if _active_substitute.hp_changed.is_connected(_on_substitute_hp_changed):
			_active_substitute.hp_changed.disconnect(_on_substitute_hp_changed)
		if _active_substitute.destroyed.is_connected(_on_substitute_destroyed):
			_active_substitute.destroyed.disconnect(_on_substitute_destroyed)
		_active_substitute.queue_free()
	_active_substitute = null
	if emit_change and had_sub:
		substitute_hp_changed.emit(0, 0)


func _on_substitute_hp_changed(cur_hp: int, max_sub_hp: int) -> void:
	substitute_hp_changed.emit(cur_hp, max_sub_hp)


func _on_substitute_destroyed() -> void:
	_active_substitute = null
	substitute_hp_changed.emit(0, 0)


func spawn_soundwave_vfx(move_data: MoveVFXData) -> void:
	if move_data == null or not move_data.is_sound_based:
		return

	var parent_node := get_parent()
	if parent_node == null:
		return

	var ring_color := move_data.vfx_color
	if ring_color == Color.WHITE or ring_color.a <= 0.05:
		ring_color = Color(0.55, 0.88, 1.0) # Default sonic cyan

	var max_radius := clampf(move_data.range_px, 84.0, 180.0) if move_data.range_px > 0.0 else 110.0

	var vfx := SoundwaveRingVFX.new()
	vfx.global_position = global_position
	vfx.z_index = 6
	parent_node.add_child(vfx)
	vfx.start(ring_color, max_radius)


func is_taunted() -> bool:
	return _taunt_timer > 0.0 and state != State.FAINT and hp > 0


func clear_taunt(emit_change: bool = true) -> void:
	var was_taunted := _taunt_timer > 0.0
	_taunt_timer = 0.0
	if emit_change and was_taunted:
		taunt_state_changed.emit(false)


func apply_taunt(duration: float = 12.0, attacker: ArenaBattler = null, move_data: MoveVFXData = null) -> bool:
	if state == State.FAINT or hp <= 0:
		return false

	if has_ability("oblivious") and not AbilityManager.move_ignores_defender_ability(attacker, move_data, self):
		_emit_callout("OBLIVIOUS!", Color(0.75, 0.85, 1.0), Vector2(0, -14))
		return false

	var was_taunted := _taunt_timer > 0.0
	_taunt_timer = maxf(_taunt_timer, maxf(1.0, duration))
	if not was_taunted:
		taunt_state_changed.emit(true)

	_emit_callout("TAUNTED!", Color(1.0, 0.38, 0.42), Vector2(0, -14))

	if is_inside_tree():
		var sfx := get_tree().get_first_node_in_group("battle_sfx") as BattleSFX
		if sfx:
			sfx.play(BattleSFX.Cue.PARRY, 0.02, 0.80)

	return true


func _tick_taunt(delta: float) -> void:
	if _taunt_timer <= 0.0:
		return
	_taunt_timer = maxf(0.0, _taunt_timer - delta)
	if _taunt_timer == 0.0:
		taunt_state_changed.emit(false)
		_emit_callout("TAUNT WORE OFF", Color(0.75, 0.85, 0.95), Vector2(0, -14))


func execute_haze() -> void:
	var seen: Dictionary = {}
	reset_stat_stages_only()
	seen[get_instance_id()] = true
	if is_inside_tree():
		for grp in ["player_battlers", "enemy_battlers"]:
			for raw_n in get_tree().get_nodes_in_group(grp):
				if raw_n is ArenaBattler and is_instance_valid(raw_n):
					var ab := raw_n as ArenaBattler
					if not seen.has(ab.get_instance_id()) and ab.state != State.FAINT and ab.hp > 0:
						seen[ab.get_instance_id()] = true
						ab.reset_stat_stages_only()
	for opp in get_opposing_battlers():
		if is_instance_valid(opp) and not seen.has(opp.get_instance_id()) and opp.state != State.FAINT and opp.hp > 0:
			seen[opp.get_instance_id()] = true
			opp.reset_stat_stages_only()

	_emit_callout("ALL STAT CHANGES RESET!", Color(0.72, 0.84, 0.96), Vector2(0, -16))

	if is_inside_tree():
		var sfx := get_tree().get_first_node_in_group("battle_sfx") as BattleSFX
		if sfx:
			sfx.play(BattleSFX.Cue.PARRY, 0.02, 1.10)


func _roll_multi_hit_count(move_data: MoveVFXData) -> int:
	if move_data == null:
		return 1
	var lo := maxi(1, move_data.min_hits)
	var hi := maxi(lo, move_data.max_hits)
	if hi <= 1 and move_data.is_multi_hit and move_data.hit_count > 1:
		return move_data.hit_count
	if lo == hi:
		return lo
	if has_ability("skill_link"):
		return hi

	# Standard competitive 2-5 distribution: 35% 2, 35% 3, 15% 4, 15% 5
	if lo == 2 and hi == 5:
		var r := randf()
		if r < 0.35:
			return 2
		if r < 0.70:
			return 3
		if r < 0.85:
			return 4
		return 5

	return randi_range(lo, hi)


func execute_multi_hit_attack(move_data: MoveVFXData, target: ArenaBattler) -> int:
	if not is_instance_valid(target) or move_data == null:
		return 0

	var eff_move_type: String = get_effective_move_type(move_data)
	var eff: float = get_type_effectiveness(eff_move_type, target, move_data.move_id)
	if eff <= 0.0:
		target._spawn_callout("IMMUNE!", Color(0.72, 0.76, 0.85))
		return 0

	var total_hits := _roll_multi_hit_count(move_data)
	var hits_landed := 0

	for i in range(total_hits):
		if state == State.FAINT or hp <= 0:
			break
		if not is_instance_valid(target) or target.state == State.FAINT or target.hp <= 0:
			break
		if target.try_block_with_protect(move_data, self):
			break

		var is_crit := roll_critical_hit(move_data, target)
		var damage := _calculate_move_damage(move_data, target, is_crit, eff)

		# Re-check every hit so breaking SubstituteDecoy exposes the real battler immediately
		var combat_target := get_effective_attack_target(target, move_data)
		if combat_target is SubstituteDecoy:
			(combat_target as SubstituteDecoy).take_damage(damage, move_data, self)
		else:
			var dealt: int = target.take_damage(damage, move_data.category, eff, self, move_data)
			if dealt > 0 and is_crit:
				target._emit_callout("CRITICAL HIT!", Color(1.0, 0.35, 0.25), Vector2(0, -18))
				target.try_trigger_anger_point(true)

		hits_landed += 1

		if i < total_hits - 1 and move_data.multi_hit_interval > 0.0 and is_inside_tree():
			await get_tree().create_timer(move_data.multi_hit_interval).timeout

	if hits_landed > 1:
		_emit_callout("HIT %d TIMES!" % hits_landed, Color(0.96, 0.88, 0.42), Vector2(0, -18))

	return hits_landed


func get_opposing_battlers() -> Array[ArenaBattler]:
	if not is_inside_tree() or get_tree() == null:
		return []
	var target_group := "enemy_battlers" if is_in_group("player_battlers") else "player_battlers"
	var opponents: Array[ArenaBattler] = []
	for node in get_tree().get_nodes_in_group(target_group):
		if node is ArenaBattler and node.state != State.FAINT and node.hp > 0:
			opponents.append(node)
	return opponents


func is_immune_to_intimidate() -> bool:
	if RelicManager.blocks_stat_drops(self):
		return true
	if AbilityManager.has_synapse_link_aura(self):
		return true
	if bool(AbilityManager.get_ability_data(ability).get("blocks_stat_drops", false)):
		AbilityManager.emit_ability_proc(self, ability, "STAT BLOCKED")
		return true
	return (
		has_ability("clear_body")
		or has_ability("white_smoke")
		or has_ability("hyper_cutter")
		or has_ability("inner_focus")
		or has_ability("oblivious")
		or has_ability("own_tempo")
		or has_ability("scrappy")
	)


func is_immune_to_stat_drop(stat_key: String, attacker: ArenaBattler = null, move_data: MoveVFXData = null) -> bool:
	if RelicManager.blocks_stat_drops(self):
		return true
	if AbilityManager.has_synapse_link_aura(self):
		return true
	if AbilityManager.move_ignores_defender_ability(attacker, move_data, self):
		return false
	if bool(AbilityManager.get_ability_data(ability).get("blocks_stat_drops", false)):
		AbilityManager.emit_ability_proc(self, ability, "STAT BLOCKED")
		return true
	if has_ability("clear_body") or has_ability("white_smoke"):
		return true
	if stat_key == "atk" and has_ability("hyper_cutter"):
		return true
	return false


func trigger_switch_in_intimidate() -> bool:
	if state == State.FAINT or hp <= 0 or not has_ability("intimidate"):
		return false

	var opponents := get_opposing_battlers()
	if opponents.is_empty():
		return false

	_emit_callout("INTIMIDATE!", Color(1.0, 0.48, 0.30), Vector2(0, -14))

	if is_inside_tree():
		_play_modulate_pulse(Color(1.35, 0.72, 0.58), 0.08, 0.18)

		var sfx := get_tree().get_first_node_in_group("battle_sfx") as BattleSFX
		if sfx:
			sfx.play(BattleSFX.Cue.PARRY, 0.02, 0.82)

	var affected_any := false
	for opp in opponents:
		if not is_instance_valid(opp) or opp.state == State.FAINT or opp.hp <= 0:
			continue
		if opp.has_substitute():
			opp._emit_callout("BLOCKED BY SUBSTITUTE!", Color(0.55, 0.94, 0.68), Vector2(0, -14))
			continue
		if opp.has_ability("guard_dog"):
			opp.modify_stat_stage("atk", 1, true)
			opp._emit_callout("GUARD DOG ATK +1!", Color("#C89668"), Vector2(0, -14))
			AbilityManager.emit_ability_proc(opp, "guard_dog", "ATK +1")
			affected_any = true
			continue
		if opp.is_immune_to_intimidate():
			opp._emit_callout("INTIMIDATE BLOCKED!", Color(0.75, 0.85, 1.0), Vector2(0, -14))
			continue

		var delta := opp.modify_stat_stage("atk", -1, true)
		if delta != 0:
			affected_any = true
			if delta < 0:
				if opp.has_ability("defiant"):
					opp.modify_stat_stage("atk", 2, true)
				elif opp.has_ability("competitive"):
					opp.modify_stat_stage("sp_atk", 2, true)

	return affected_any


func reset_weakness_policy() -> void:
	_weakness_policy_active = false


func get_held_item_id() -> String:
	return held_item.to_lower()


func is_multitype_plate_locked() -> bool:
	return (species_id.strip_edges().to_lower() == "arceus" or has_ability("multitype")) and MultitypeHelper.is_plate(get_held_item_id())


func is_item_knock_off_locked() -> bool:
	## Authentic Gen 6-9 Knock Off immunity: Arceus Plates, Silvally Memories, Genesect Drives,
	## Paradox Booster Energy, Mega Stones, Primal Orbs, Origin Orbs, Rusted Sword/Shield & Ultranecrozium cannot be Knocked Off!
	var iid := get_held_item_id()
	if iid.is_empty():
		return false
	if is_multitype_plate_locked():
		return true
	var sp := species_id.strip_edges().to_lower()
	if iid.ends_with("_memory") and (sp == "silvally" or has_ability("rks_system")):
		return true
	if iid in ["burn_drive", "chill_drive", "douse_drive", "shock_drive"] and sp == "genesect":
		return true
	if iid == "booster_energy" and (has_ability("protosynthesis") or has_ability("quark_drive")):
		return true
	if iid in [
		"red_orb", "blue_orb", "ultranecrozium_z", "ultranecrozium_relic",
		"griseous_orb", "griseous_core", "adamant_crystal", "lustrous_globe",
		"rusted_sword", "rusted_shield",
	]:
		return true
	var rdata := RelicManager.get_relic_data(iid)
	if bool(rdata.get("is_mega_stone", false)):
		return true
	return false


func sync_multitype_from_held_item() -> String:
	var sp := species_id.strip_edges().to_lower()
	if sp != "arceus" and sp != "silvally" and not has_ability("multitype") and not has_ability("rks_system"):
		return ""
	var item_id := get_held_item_id()
	var resolved_lower := MultitypeHelper.resolve_arceus_type(item_id)
	if item_id.ends_with("_memory"):
		resolved_lower = item_id.trim_suffix("_memory")
	var resolved_display := resolved_lower.capitalize()
	types = [resolved_display]
	if sp == "arceus" or has_ability("multitype"):
		if MultitypeHelper.is_plate(item_id):
			current_form_id = "arceus_%s" % resolved_lower
			if sp == "arceus" and ability.strip_edges().is_empty():
				ability = "multitype"
		elif current_form_id.begins_with("arceus_"):
			current_form_id = ""
	return resolved_display


func get_effective_move_type(move_data: MoveVFXData) -> String:
	if move_data == null:
		return "Normal"
	var mid := move_data.move_id.strip_edges().to_lower()
	if mid == "techno_blast":
		match get_held_item_id():
			"burn_drive": return "Fire"
			"chill_drive": return "Ice"
			"douse_drive": return "Water"
			"shock_drive": return "Electric"
		return move_data.element_type
	if mid == "judgment" or mid == "multi_attack":
		var item_id := get_held_item_id()
		if item_id.ends_with("_memory"):
			return item_id.trim_suffix("_memory").capitalize()
		if MultitypeHelper.is_plate(item_id):
			return MultitypeHelper.resolve_arceus_display_type(item_id)
		if species_id.strip_edges().to_lower() == "arceus" or has_ability("multitype") or has_ability("rks_system"):
			return MultitypeHelper.resolve_arceus_display_type(item_id)
	if move_data.category != MoveVFXData.Category.STATUS and move_data.element_type.strip_edges().to_lower() == "normal":
		var conv_t := str(AbilityManager.get_ability_data(ability).get("normal_convert_type", ""))
		if not conv_t.is_empty():
			return conv_t
	return move_data.element_type


func has_type(type_name: String) -> bool:
	var needle := type_name.to_lower()
	for t in types:
		if t.to_lower() == needle:
			return true
	return false


func has_ability(ability_name: String) -> bool:
	var norm_a := AbilityManager.normalize_id(ability)
	var norm_b := AbilityManager.normalize_id(ability_name)
	return not norm_a.is_empty() and norm_a == norm_b


func get_battle_side() -> String:
	return "player" if is_in_group("player_battlers") else "enemy"


func get_opposing_side() -> String:
	return "enemy" if get_battle_side() == "player" else "player"


func has_heavy_duty_boots() -> bool:
	return RelicManager.blocks_entry_hazards(self)


func get_choice_locked_move_id() -> String:
	return _choice_locked_move_id


func is_grounded() -> bool:
	if _grounded_by_move:
		return true
	if has_type("flying"):
		return false
	if has_ability("levitate") or bool(AbilityManager.get_ability_data(ability).get("ungrounded", false)):
		return false
	if _magnet_rise_timer > 0.0:
		return false
	return true


func _handle_faint(killer: ArenaBattler = null) -> void:
	if state == State.FAINT:
		return
	var had_destiny_bond: bool = _destiny_bond_timer > 0.0
	var actual_killer := killer if is_instance_valid(killer) else null
	hp = 0
	state = State.FAINT
	_remember_party_ability_state()
	_switch_generation += 1
	_clear_active_ability_state()
	_flinch_timer = 0.0
	_is_winding_up_attack = false
	_windup_timer = 0.0
	_untargetable_timer = 0.0
	_untargetable_move_id = ""
	_two_turn_vanished = false
	_pending_erupt_move = null
	_pending_erupt_target = null
	_encore_timer = 0.0
	_encore_move_id = ""
	_destiny_bond_timer = 0.0
	modulate.a = 1.0
	clear_move_trap(true)
	clear_perish_song(true)
	reset_protect_state()
	clear_substitute(true)
	clear_taunt(true)
	_swap_invuln_timer = 0.0
	_sync_hp_to_party()
	hp_changed.emit(hp, max_hp)

	# AbilityManager on_faint (Moxie, Beast Boost, Apex Predator) BEFORE battle-end signals
	AbilityManager.on_faint(self, actual_killer)

	# Destiny Bond: take the attacker down BEFORE declaring victory on the fainted target
	if had_destiny_bond and is_instance_valid(actual_killer) and actual_killer != self and actual_killer.hp > 0:
		actual_killer._emit_callout("DESTINY BOND!", Color(0.68, 0.34, 0.96), Vector2(0, -18))
		actual_killer._handle_faint(self)

	fainted.emit(self)


func try_apply_status(status_input: Variant, source_battler: ArenaBattler = null, source_move: MoveVFXData = null) -> bool:
	if state == State.FAINT or hp <= 0:
		return false
	if status != StatusCondition.NONE:
		return false

	var new_status: int = parse_status_value(status_input)
	if new_status == StatusCondition.NONE:
		return false

	var ignore_def_ab := AbilityManager.move_ignores_defender_ability(source_battler, source_move, self)

	# Leaf Guard: blocks status conditions during Harsh Sunlight (bypassed by Mold Breaker / Teravolt / Turboblaze)
	if not ignore_def_ab and has_ability("leaf_guard") and GameState != null and GameState.active_weather == GameState.Weather.SUN:
		_emit_callout("LEAF GUARD!", Color("#6CE068"), Vector2(0, -10))
		AbilityManager.emit_ability_proc(self, "leaf_guard", "STATUS BLOCKED")
		return false

	# Terrain status blocks (grounded battlers only)
	if is_grounded():
		if GameState.active_terrain == GameState.Terrain.MISTY:
			_emit_callout("MISTY TERRAIN!", Color(0.98, 0.72, 0.90), Vector2(0, -10))
			return false
		if GameState.active_terrain == GameState.Terrain.ELECTRIC and new_status == StatusCondition.SLEEP:
			_emit_callout("ELECTRIC TERRAIN!", Color(1.0, 0.92, 0.30), Vector2(0, -10))
			return false

	# Type immunities (Corrosion bypasses Poison/Steel immunity to Poison & Badly Poisoned!)
	var src_corrosion := is_instance_valid(source_battler) and source_battler.has_ability("corrosion")
	if (new_status == StatusCondition.POISON or new_status == StatusCondition.BADLY_POISONED) and (has_type("poison") or has_type("steel")) and not src_corrosion:
		return false
	if src_corrosion and (new_status == StatusCondition.POISON or new_status == StatusCondition.BADLY_POISONED) and (has_type("poison") or has_type("steel")):
		AbilityManager.emit_ability_proc(source_battler, "corrosion", "ARMOR CORRODED")
	if new_status == StatusCondition.BURN and (has_type("fire") or (not ignore_def_ab and has_ability("water_veil"))):
		if not ignore_def_ab and has_ability("water_veil"):
			_emit_callout("WATER VEIL!", Color("#5CE1FF"), Vector2(0, -10))
		return false
	if new_status == StatusCondition.SLEEP and not ignore_def_ab and has_ability("insomnia"):
		_emit_callout("INSOMNIA!", Color("#D888FF"), Vector2(0, -10))
		AbilityManager.emit_ability_proc(self, "insomnia", "SLEEP IMMUNE")
		return false
	if new_status == StatusCondition.PARALYSIS and has_type("electric"):
		return false
	if new_status == StatusCondition.FREEZE and has_type("ice"):
		return false

	status = new_status
	_status_dot_timer = 0.0
	if new_status == StatusCondition.SLEEP:
		_sleep_timer = randf_range(2.5, 5.0) if pb_ranked_rules_enabled else SLEEP_BASE_DURATION
	elif new_status == StatusCondition.FREEZE:
		_freeze_timer = randf_range(2.2, 3.8) if pb_ranked_rules_enabled else 3.2
	elif new_status == StatusCondition.BADLY_POISONED:
		_toxic_counter = 1
	if is_in_group("player_battlers") and party_index >= 0 and party_index < GameState.party.size():
		GameState.party[party_index]["status"] = status_to_string(status)
	status_changed.emit(status)
	# Synchronize: mirrors Burn / Poison / Badly Poisoned / Paralysis back onto the inflictor!
	if has_ability("synchronize") and is_instance_valid(source_battler) and source_battler != self and source_battler.hp > 0:
		if new_status in [StatusCondition.BURN, StatusCondition.POISON, StatusCondition.BADLY_POISONED, StatusCondition.PARALYSIS]:
			if source_battler.try_apply_status(new_status, null):
				_emit_callout("SYNCHRONIZE!", Color("#D87CFF"), Vector2(0, -16))
				AbilityManager.emit_ability_proc(self, "synchronize", "MIRRORED")
	try_trigger_held_berry()
	return true


func _tick_status_effects(delta: float) -> void:
	if state == State.FAINT or hp <= 0 or status == StatusCondition.NONE:
		return

	if status == StatusCondition.SLEEP:
		var rec_mult: float = CampBondingUI.get_loyalty_status_recovery_mult(friendship, is_battle_tower_match) if is_player else 1.0
		_sleep_timer = maxf(0.0, _sleep_timer - delta * rec_mult)
		if _sleep_timer == 0.0:
			clear_status()
			_emit_callout("WOKE UP!", Color(0.65, 0.94, 1.0), Vector2(0, -14))
		return

	if status == StatusCondition.FREEZE:
		var frz_mult: float = CampBondingUI.get_loyalty_status_recovery_mult(friendship, is_battle_tower_match) if is_player else 1.0
		if _freeze_timer <= 0.0:
			_freeze_timer = 2.6
		_freeze_timer = maxf(0.0, _freeze_timer - delta * frz_mult)
		if _freeze_timer == 0.0:
			clear_status()
			_emit_callout("THAWED OUT!", Color(0.70, 0.96, 1.0), Vector2(0, -14))
		return

	if status in [StatusCondition.BURN, StatusCondition.POISON, StatusCondition.BADLY_POISONED]:
		if has_ability("magic_guard"):
			return
		_status_dot_timer += delta
		if _status_dot_timer < STATUS_DOT_INTERVAL:
			return
		_status_dot_timer -= STATUS_DOT_INTERVAL

		# A Tri-Core guardian has one health pool per head. A tick on the
		# aggregate alone would be undone by the next move.
		var status_max := residual_max_hp()
		var chip: int = 1
		var label: String = ""
		var col: Color = Color(1.0, 0.50, 0.24)
		match status:
			StatusCondition.BURN:
				chip = maxi(1, int(floor(float(status_max) / 16.0)))
				label = "BURN"
				col = Color(1.0, 0.44, 0.20)
			StatusCondition.POISON:
				chip = maxi(1, int(floor(float(status_max) / 12.0)))
				label = "POISON"
				col = Color(0.76, 0.36, 0.95)
			StatusCondition.BADLY_POISONED:
				var mult_n: int = clampi(_toxic_counter, 1, 6)
				chip = maxi(1, int(floor(float(status_max) * float(mult_n) / 16.0)))
				_toxic_counter = mini(6, _toxic_counter + 1)
				label = "TOXIC"
				col = Color(0.64, 0.24, 0.88)

		chip = apply_residual_damage(chip)
		label += " -%d" % chip
		_sync_hp_to_party()
		hp_changed.emit(hp, max_hp)
		_emit_callout(label, col, Vector2(0, -14))
		battle_vfx_cue.emit("status_burn" if status == StatusCondition.BURN else "status_poison", col, "fire" if status == StatusCondition.BURN else "poison")
		if hp <= 0:
			_handle_faint(null)
		else:
			try_trigger_held_berry()


func is_salac_haste_active() -> bool:
	return _salac_haste_timer > 0.0


func try_trigger_held_berry() -> bool:
	## Unified PB Ranked auto-consuming Held Berry evaluator for all 6 Mesozoic Berries
	## (Oran-Sap, Amber-Sitrus, Cinder-Pecha, Frost-Cheri, Lum-Amber, Swift-Salac) + legacy Sitrus/Lum.
	if state == State.FAINT or hp <= 0:
		return false
	var item_id := get_held_item_id()
	if item_id.is_empty():
		return false
	if AbilityManager.opposing_ability_blocks_berries(self):
		return false

	# 1. Oran-Sap Berry / legacy Oran Berry: restores 25 HP at <= 50% HP
	if item_id == "oran_sap_berry" or item_id == "oran_berry":
		if hp > int(floor(float(max_hp) * 0.50)):
			return false
		consume_held_item()
		var heal_amt := mini(25, max_hp - hp)
		hp = mini(max_hp, hp + 25)
		_sync_hp_to_party()
		hp_changed.emit(hp, max_hp)
		var oran_lbl := "ORAN-SAP BERRY +%d!" % maxi(1, heal_amt) if item_id == "oran_sap_berry" else "ORAN BERRY +%d!" % maxi(1, heal_amt)
		_emit_callout(oran_lbl, Color(0.32, 0.78, 1.0), Vector2(0, -12))
		battle_vfx_cue.emit("heal_rise", Color(0.38, 0.88, 1.0), "water")
		return true

	# 2. Amber-Sitrus Berry / legacy Sitrus Berry: restores 25% Max HP at <= 50% HP
	if item_id == "amber_sitrus_berry" or item_id == "sitrus_berry":
		if hp > int(floor(float(max_hp) * 0.50)):
			return false
		consume_held_item()
		var heal_amt: int = maxi(1, int(round(float(max_hp) * 0.25)))
		hp = mini(max_hp, hp + heal_amt)
		_sync_hp_to_party()
		hp_changed.emit(hp, max_hp)
		var lbl := "AMBER-SITRUS +%d!" % heal_amt if item_id == "amber_sitrus_berry" else "SITRUS BERRY +%d!" % heal_amt
		_emit_callout(lbl, Color(0.98, 0.84, 0.28), Vector2(0, -12))
		battle_vfx_cue.emit("heal_rise", Color(0.98, 0.86, 0.32), "grass")
		return true

	# 3. Cinder-Pecha Berry: cures Poison / Badly Poisoned / Burn immediately
	if item_id == "cinder_pecha_berry":
		if not (status in [StatusCondition.POISON, StatusCondition.BADLY_POISONED, StatusCondition.BURN]):
			return false
		consume_held_item()
		clear_status()
		_emit_callout("CINDER-PECHA BERRY!", Color(0.98, 0.48, 0.68), Vector2(0, -12))
		battle_vfx_cue.emit("cleanse", Color(0.98, 0.54, 0.74), "fairy")
		return true

	# 4. Frost-Cheri Berry: cures Paralysis / Freeze immediately
	if item_id == "frost_cheri_berry":
		if not (status in [StatusCondition.PARALYSIS, StatusCondition.FREEZE]):
			return false
		consume_held_item()
		clear_status()
		_emit_callout("FROST-CHERI BERRY!", Color(0.98, 0.36, 0.38), Vector2(0, -12))
		battle_vfx_cue.emit("cleanse", Color(0.68, 0.94, 1.0), "ice")
		return true

	# 5. Lum-Amber Berry / legacy Lum Berry: cures any status condition once
	if item_id == "lum_amber_berry" or item_id == "lum_berry":
		if status == StatusCondition.NONE:
			return false
		consume_held_item()
		clear_status()
		var lbl := "LUM-AMBER BERRY!" if item_id == "lum_amber_berry" else "LUM BERRY!"
		_emit_callout(lbl, Color(0.45, 0.96, 0.64), Vector2(0, -12))
		battle_vfx_cue.emit("cleanse", Color(0.48, 0.96, 0.68), "grass")
		return true

	# 6. Swift-Salac Berry: boosts Move Speed & Cooldown Haste by +20% (and +1 Speed stage in Classic Turn-Based!) below 35% HP
	if item_id == "swift_salac_berry":
		var salac_thresh := 0.50 if has_ability("gluttony") else 0.35
		if float(hp) / float(maxi(1, max_hp)) >= salac_thresh:
			return false
		consume_held_item()
		_salac_haste_timer = 8.0
		if turn_based_mode:
			modify_stat_stage("spd", 1, true)
			_emit_callout("SWIFT-SALAC +1 SPD!", Color(0.36, 0.94, 1.0), Vector2(0, -14))
		else:
			_emit_callout("SWIFT-SALAC +20% HASTE!", Color(0.36, 0.94, 1.0), Vector2(0, -14))
		battle_vfx_cue.emit("aura_up", Color(0.36, 0.94, 1.0), "electric")
		return true

	# 7. Sweet Strawberry: Chonk 2.0's prized pinch berry (33% max HP heal at <= 33% HP, or <= 50% HP with Gluttony!)
	if item_id == "sweet_strawberry":
		var sb_thresh := 0.50 if has_ability("gluttony") else 0.33
		if float(hp) / float(maxi(1, max_hp)) > sb_thresh:
			return false
		consume_held_item()
		var heal_amt := maxi(1, int(round(float(max_hp) * 0.33)))
		hp = mini(max_hp, hp + heal_amt)
		_sync_hp_to_party()
		hp_changed.emit(hp, max_hp)
		_emit_callout("SWEET STRAWBERRY +%d!" % heal_amt, Color(0.96, 0.25, 0.37), Vector2(0, -12))
		battle_vfx_cue.emit("heal_rise", Color(0.96, 0.35, 0.48), "grass")
		return true

	return false


func try_trigger_lum_berry() -> bool:
	if get_held_item_id() in ["lum_berry", "lum_amber_berry"]:
		return try_trigger_held_berry()
	return false


func try_trigger_sitrus_berry() -> bool:
	if get_held_item_id() in ["sitrus_berry", "amber_sitrus_berry", "oran_sap_berry"]:
		return try_trigger_held_berry()
	return false


func apply_entry_hazards_on_switch_in() -> void:
	if state == State.FAINT or hp <= 0:
		return

	var side := get_battle_side()
	if not GameState.has_any_hazards(side):
		return

	var h := GameState.get_side_hazards(side)
	var grounded := is_grounded()
	if has_heavy_duty_boots():
		# Canon Gen 8-9: grounded Poison-types wearing Heavy-Duty Boots still absorb & clear Toxic Spikes!
		if grounded and has_type("poison") and int(h["toxic_spikes"]) > 0:
			if GameState.clear_toxic_spikes(side):
				_emit_callout("ABSORBED TOXIC SPIKES!", Color(0.75, 0.40, 0.95), Vector2(0, -12))
		_emit_callout("HEAVY-DUTY BOOTS!", Color(0.65, 0.85, 1.0), Vector2(0, -10))
		return

	var magic_guard := has_ability("magic_guard")

	# 1. Stealth Rock (hits all targets, scaled by Rock effectiveness)
	if bool(h["stealth_rock"]) and not magic_guard:
		var rock_eff := get_type_effectiveness("rock", self)
		var sr_dmg := maxi(1, int(floor((float(max_hp) / 8.0) * rock_eff)))
		hp = maxi(0, hp - sr_dmg)
		_sync_hp_to_party()
		hp_changed.emit(hp, max_hp)
		_emit_callout("STEALTH ROCK -%d!" % sr_dmg, Color(0.85, 0.72, 0.45), Vector2(0, -12))
		if hp <= 0:
			_handle_faint()
			return
		try_trigger_held_berry()

	# 2. Spikes (grounded only: 1/8, 1/6, or 1/4 max HP)
	var spike_layers := int(h["spikes"])
	if spike_layers > 0 and grounded and not magic_guard:
		var ratios := [0.0, 1.0 / 8.0, 1.0 / 6.0, 1.0 / 4.0]
		var spike_dmg := maxi(1, int(floor(float(max_hp) * ratios[clampi(spike_layers, 1, 3)])))
		hp = maxi(0, hp - spike_dmg)
		_sync_hp_to_party()
		hp_changed.emit(hp, max_hp)
		_emit_callout("SPIKES -%d!" % spike_dmg, Color(0.82, 0.76, 0.65), Vector2(0, -12))
		if hp <= 0:
			_handle_faint()
			return
		try_trigger_held_berry()

	# 3. Toxic Spikes (grounded only; Poison-types absorb & clear them)
	var toxic_layers := int(h["toxic_spikes"])
	if toxic_layers > 0 and grounded:
		if has_type("poison"):
			if GameState.clear_toxic_spikes(side):
				_emit_callout("ABSORBED TOXIC SPIKES!", Color(0.75, 0.40, 0.95), Vector2(0, -12))
		elif not has_type("steel"):
			var status_to_apply := StatusCondition.BADLY_POISONED if toxic_layers >= 2 else StatusCondition.POISON
			if try_apply_status(status_to_apply):
				var lbl := "BADLY POISONED!" if toxic_layers >= 2 else "POISONED!"
				_emit_callout("TOXIC SPIKES: %s" % lbl, Color(0.78, 0.35, 0.95), Vector2(0, -12))

	# 4. Sticky Web (grounded only: -20% movement speed & cooldown recovery; Contrary inverts to +1 Speed!)
	if bool(h.get("sticky_web", false)) and grounded:
		if has_ability("contrary"):
			modify_stat_stage("spd", -1, true)
			_emit_callout("CONTRARY: STICKY WEB SPD +1!", Color(0.96, 0.48, 0.72), Vector2(0, -14))
			AbilityManager.emit_ability_proc(self, "contrary", "SPD +1")
		elif is_immune_to_stat_drop("spd"):
			_emit_callout("STICKY WEB BLOCKED!", Color(0.75, 0.85, 1.0), Vector2(0, -12))
		else:
			_sticky_web_debuffed = true
			_emit_callout("CAUGHT IN STICKY WEB (-20% SPD)!", Color(0.76, 0.94, 0.52), Vector2(0, -14))
			if has_ability("defiant"):
				modify_stat_stage("atk", 2, true)
			elif has_ability("competitive"):
				modify_stat_stage("sp_atk", 2, true)


func _apply_move_hazard_effects(move_data: MoveVFXData) -> void:
	if move_data == null:
		return

	if move_data.sets_hazard != "":
		var opp_side := get_opposing_side()
		if GameState.add_entry_hazard(opp_side, move_data.sets_hazard):
			var label := move_data.sets_hazard.replace("_", " ").to_upper()
			_emit_callout("%s SET!" % label, Color(0.95, 0.80, 0.45), Vector2(0, -12))

	var clears_all: bool = move_data.clears_all_hazards or (move_data.clears_hazards and not move_data.clears_own_hazards and move_data.category == MoveVFXData.Category.STATUS)
	var clears_own: bool = move_data.clears_own_hazards or (move_data.clears_hazards and not clears_all)

	if clears_own:
		hazard_clear_ring_requested.emit(global_position, Color(0.35, 0.94, 1.0))
		if GameState.clear_side_hazards(get_battle_side()):
			_emit_callout("HAZARDS CLEARED!", Color(0.55, 0.95, 1.0), Vector2(0, -12))

	if clears_all:
		hazard_clear_ring_requested.emit(global_position, Color(0.76, 0.94, 1.0))
		var cleared_h := GameState.clear_all_hazards()
		var cleared_s := false
		if move_data.clears_screens:
			# Canon Gen 6-9 Defog clears screens ONLY on the opposing side, never the user's own screens!
			cleared_s = GameState.clear_side_screens(get_opposing_side())
		var cleared_t := false
		if move_data.move_id == "defog" and GameState.active_terrain != GameState.Terrain.NONE:
			# Canon Gen 8-9 Defog also clears active Terrain!
			GameState.clear_terrain()
			cleared_t = true
		if cleared_h or cleared_s or cleared_t:
			_emit_callout("DEFOG CLEARED FIELD!", Color(0.75, 0.92, 1.0), Vector2(0, -12))
	elif move_data.clears_screens and move_data.category == MoveVFXData.Category.STATUS:
		# Status screen-clearing moves without hazard clear (e.g. Shadow Shed) shatter opposing Reflect/Light Screen/Aurora Veil!
		if GameState.clear_side_screens(get_opposing_side()):
			_emit_callout("BARRIERS SHATTERED!", Color(0.98, 0.74, 0.34), Vector2(0, -16))


func consume_held_item(is_knock_off: bool = false) -> String:
	var prev: String = held_item
	held_item = ""
	if not prev.is_empty():
		_last_consumed_item_id = prev.strip_edges().to_lower()
		if has_ability("unburden") and not _unburden_active:
			_unburden_active = true
			_emit_callout("UNBURDEN! (+35% SPD)", Color("#94E8C4"), Vector2(0, -16))
			AbilityManager.emit_ability_proc(self, "unburden", "SPD +35%")
	if is_in_group("player_battlers") and party_index >= 0 and party_index < GameState.party.size():
		if is_knock_off or is_simulated_match or is_battle_tower_match or GameState.is_simulated_battle():
			# Authentic Gen 5-9 Knock Off & Simulated Bouts (Battle Tower / Tournament / Catch-Evolve / Factory):
			# disables item ONLY for the remainder of this battle without erasing player save data!
			GameState.mark_party_item_knocked_off(party_index)
		else:
			GameState.party[party_index]["held_item"] = ""
	if RelicManager.is_choice_item(prev):
		_choice_locked_move_id = ""
		choice_lock_changed.emit("")
	held_item_changed.emit("")
	return prev


func apply_shiny_visuals() -> void:
	if is_shiny:
		modulate = Color(1.06, 1.02, 0.90, 1.0)
	else:
		modulate = Color.WHITE


func spawn_shiny_sparkle_burst() -> void:
	if not is_inside_tree():
		return
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = 18
	p.lifetime = 0.65
	p.spread = 180.0
	p.gravity = Vector2(0, 24)
	p.initial_velocity_min = 28.0
	p.initial_velocity_max = 68.0
	p.scale_amount_min = 1.8
	p.scale_amount_max = 3.2
	p.color = Color(1.0, 0.92, 0.36, 0.95)
	add_child(p)
	p.emitting = true
	if get_tree() != null:
		get_tree().create_timer(p.lifetime + 0.15).timeout.connect(p.queue_free, CONNECT_ONE_SHOT)
	_emit_callout("★ Shiny %s!" % display_name.trim_prefix("Wild "), Color(1.0, 0.90, 0.32), Vector2(0, -18))


func trigger_switch_in_weather_ability() -> bool:
	if state == State.FAINT or hp <= 0:
		return false

	var target_weather := GameState.Weather.NONE
	var callout_text := ""
	var callout_color := Color.WHITE
	var rock_item := ""

	if has_ability("drought"):
		target_weather = GameState.Weather.SUN
		callout_text = "DROUGHT: HARSH SUN!"
		callout_color = Color(1.0, 0.70, 0.22)
		rock_item = "heat_rock"
	elif has_ability("drizzle"):
		target_weather = GameState.Weather.RAIN
		callout_text = "DRIZZLE: HEAVY RAIN!"
		callout_color = Color(0.35, 0.74, 1.0)
		rock_item = "damp_rock"
	elif has_ability("sand_stream"):
		target_weather = GameState.Weather.SANDSTORM
		callout_text = "SAND STREAM!"
		callout_color = Color(0.88, 0.75, 0.44)
		rock_item = "smooth_rock"
	elif has_ability("snow_warning"):
		target_weather = GameState.Weather.SNOW
		callout_text = "SNOW WARNING: SNOWSCAPE!"
		callout_color = Color(0.72, 0.94, 1.0)
		rock_item = "icy_rock"
	else:
		return false

	# Don't re-trigger if the same weather is already active
	if GameState.active_weather == target_weather:
		return false

	var duration := EXTENDED_WEATHER_DURATION if get_held_item_id() == rock_item else BASE_WEATHER_DURATION
	GameState.set_weather(target_weather, duration)
	_trigger_weather_ability_feedback(callout_text, callout_color)
	return true


func _trigger_weather_ability_feedback(label: String, accent: Color) -> void:
	_emit_callout(label, accent, Vector2(0, -14))

	if is_inside_tree():
		_play_modulate_pulse(accent.lightened(0.35), 0.08, 0.20)

		var sfx := get_tree().get_first_node_in_group("battle_sfx") as BattleSFX
		if sfx:
			sfx.play(BattleSFX.Cue.PARRY, 0.03, 1.15)


func get_active_weather_speed_ability() -> String:
	match GameState.active_weather:
		GameState.Weather.RAIN:
			if has_ability("swift_swim"):
				return "swift_swim"
		GameState.Weather.SUN:
			if has_ability("chlorophyll"):
				return "chlorophyll"
		GameState.Weather.SANDSTORM:
			if has_ability("sand_rush"):
				return "sand_rush"
		GameState.Weather.SNOW:
			if has_ability("slush_rush"):
				return "slush_rush"
	return ""


func is_weather_speed_active() -> bool:
	return get_active_weather_speed_ability() != ""


func is_sticky_webbed() -> bool:
	return _sticky_web_debuffed


func is_flinched() -> bool:
	return _flinch_timer > 0.0 and state != State.FAINT and hp > 0


func apply_flinch(duration: float = 1.2, attacker: ArenaBattler = null, move_data: MoveVFXData = null) -> bool:
	if state == State.FAINT or hp <= 0 or duration <= 0.0:
		return false
	if AbilityManager.is_flinch_immune(self, attacker, move_data):
		var fl_lbl := "INNER FOCUS!" if has_ability("inner_focus") else "SYNAPSE LINK!"
		var fl_col := Color(0.75, 0.88, 1.0) if has_ability("inner_focus") else Color("#B458FF")
		_emit_callout(fl_lbl, fl_col, Vector2(0, -14))
		AbilityManager.emit_ability_proc(self, "inner_focus" if has_ability("inner_focus") else "synapse_link", "FLINCH IMMUNE")
		return false
	_flinch_timer = maxf(_flinch_timer, duration)
	_is_winding_up_attack = false
	_windup_timer = 0.0
	_emit_callout("FLINCHED!", Color(1.0, 0.78, 0.34), Vector2(0, -16))
	if has_ability("steadfast"):
		modify_stat_stage("spd", 1, true)
		_emit_callout("STEADFAST SPD +1!", Color("#64A8FF"), Vector2(0, -24))
		AbilityManager.emit_ability_proc(self, "steadfast", "SPD +1")
	return true


func set_winding_up_attack(active: bool, duration: float = 0.0) -> void:
	_is_winding_up_attack = active
	_windup_timer = maxf(0.0, duration) if active else 0.0


func is_winding_up_attack() -> bool:
	return _is_winding_up_attack and state != State.FAINT and hp > 0


func is_untargetable() -> bool:
	return _untargetable_timer > 0.0 and state != State.FAINT and hp > 0


static func can_hit_untargetable_target(move_data: MoveVFXData, target: ArenaBattler) -> bool:
	if move_data == null or not is_instance_valid(target) or not target.is_untargetable():
		return true
	var mid := move_data.move_id.strip_edges().to_lower()
	match target._untargetable_move_id.strip_edges().to_lower():
		"dig":
			return mid in ["earthquake", "bulldoze", "magnitude", "fissure"]
		"dive":
			return mid in ["surf", "whirlpool"]
		"fly":
			return mid in ["thunder", "hurricane", "gust", "twister", "sky_uppercut", "smack_down", "thousand_arrows"]
	return false


static func get_untargetable_damage_mult(move_data: MoveVFXData, target: ArenaBattler) -> float:
	if move_data == null or not is_instance_valid(target) or not target.is_untargetable():
		return 1.0
	var mid := move_data.move_id.strip_edges().to_lower()
	match target._untargetable_move_id.strip_edges().to_lower():
		"dig":
			if mid == "earthquake" or mid == "magnitude":
				return 2.0
		"dive":
			if mid == "surf" or mid == "whirlpool":
				return 2.0
		"fly":
			if mid == "gust" or mid == "twister":
				return 2.0
	return 1.0


func is_encored() -> bool:
	return _encore_timer > 0.0 and not _encore_move_id.is_empty() and state != State.FAINT and hp > 0


func get_encore_move_id() -> String:
	return _encore_move_id if is_encored() else ""


func apply_encore(duration: float = 6.0) -> bool:
	if state == State.FAINT or hp <= 0 or _last_used_move_id.is_empty():
		return false
	_encore_move_id = _last_used_move_id
	_encore_timer = maxf(1.0, duration)
	_emit_callout("ENCORED (%s)!" % _encore_move_id.replace("_", " ").to_upper(), Color(0.95, 0.65, 1.0), Vector2(0, -16))
	return true


func is_destiny_bond_active() -> bool:
	return _destiny_bond_timer > 0.0 and state != State.FAINT and hp > 0


func get_dash_velocity_multiplier() -> float:
	if protosynthesis_active and protosynthesis_stat == "spd":
		return 1.25
	return 1.0


func set_protosynthesis_aura_active(active: bool) -> void:
	## Attaches or removes a subtle nearest-neighbor golden-amber solar-mote CPUParticles2D aura!
	if not active:
		if is_instance_valid(_protosynthesis_aura):
			_protosynthesis_aura.emitting = false
			_protosynthesis_aura.visible = false
		return
	if not is_instance_valid(_protosynthesis_aura):
		var p := CPUParticles2D.new()
		p.name = "ProtosynthesisSolarAura"
		p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		p.z_index = 4
		p.position = Vector2(0.0, -8.0)
		p.amount = 18
		p.lifetime = 1.15
		p.preprocess = 0.6
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		p.emission_rect_extents = Vector2(18.0, 14.0)
		p.direction = Vector2(0.0, -1.0)
		p.spread = 28.0
		p.gravity = Vector2(0.0, -12.0)
		p.initial_velocity_min = 8.0
		p.initial_velocity_max = 18.0
		p.scale_amount_min = 1.0
		p.scale_amount_max = 1.6
		var mote_img := Image.create(3, 3, false, Image.FORMAT_RGBA8)
		mote_img.fill(Color(0, 0, 0, 0))
		mote_img.set_pixel(1, 0, Color("#FFE278"))
		mote_img.set_pixel(0, 1, Color("#FFB838"))
		mote_img.set_pixel(1, 1, Color("#FFF9D4"))
		mote_img.set_pixel(2, 1, Color("#FFB838"))
		mote_img.set_pixel(1, 2, Color("#F49024"))
		p.texture = ImageTexture.create_from_image(mote_img)
		var grad := Gradient.new()
		grad.colors = PackedColorArray([Color(1.0, 0.94, 0.72, 0.0), Color(1.0, 0.80, 0.28, 0.95), Color(1.0, 0.52, 0.14, 0.0)])
		grad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		p.color_ramp = grad
		add_child(p)
		_protosynthesis_aura = p
	_protosynthesis_aura.visible = true
	_protosynthesis_aura.emitting = true


func set_shadow_aura_active(active: bool) -> void:
	## Attaches or removes a nearest-neighbor dark-violet (#4A0E4E) & crimson (#E63946) pixel flame CPUParticles2D aura!
	if not active:
		if is_instance_valid(_shadow_aura_particles):
			_shadow_aura_particles.emitting = false
			_shadow_aura_particles.visible = false
		return
	if not is_instance_valid(_shadow_aura_particles):
		var p := CPUParticles2D.new()
		p.name = "ShadowAuraFlameParticles"
		p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		p.z_index = 5
		p.position = Vector2(0.0, -6.0)
		p.amount = 24
		p.lifetime = 0.95
		p.preprocess = 0.55
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		p.emission_rect_extents = Vector2(20.0, 14.0)
		p.direction = Vector2(0.0, -1.0)
		p.spread = 22.0
		p.gravity = Vector2(0.0, -24.0)
		p.initial_velocity_min = 12.0
		p.initial_velocity_max = 26.0
		p.scale_amount_min = 1.0
		p.scale_amount_max = 1.8
		var f_img := Image.create(4, 5, false, Image.FORMAT_RGBA8)
		f_img.fill(Color(0, 0, 0, 0))
		var violet := ExclusiveAnomaliesDB.SHADOW_FLAME_PRIMARY # #4A0E4E
		var crimson := ExclusiveAnomaliesDB.SHADOW_FLAME_SECONDARY # #E63946
		var core := Color("#FF8A9A")
		for px_pt in [[1, 0], [2, 0], [0, 2], [3, 2], [0, 3], [3, 3], [1, 4], [2, 4]]:
			f_img.set_pixel(int(px_pt[0]), int(px_pt[1]), violet)
		for px_pt in [[1, 1], [2, 1], [1, 2], [2, 2], [1, 3], [2, 3]]:
			f_img.set_pixel(int(px_pt[0]), int(px_pt[1]), crimson)
		f_img.set_pixel(1, 2, core)
		p.texture = ImageTexture.create_from_image(f_img)
		var grad := Gradient.new()
		grad.colors = PackedColorArray([
			Color(0.29, 0.055, 0.306, 0.0),
			Color(0.902, 0.224, 0.275, 0.95),
			Color(0.29, 0.055, 0.306, 0.85),
			Color(0.18, 0.03, 0.20, 0.0),
		])
		grad.offsets = PackedFloat32Array([0.0, 0.28, 0.72, 1.0])
		p.color_ramp = grad
		add_child(p)
		_shadow_aura_particles = p
	_shadow_aura_particles.visible = true
	_shadow_aura_particles.emitting = true


func get_effective_move_speed() -> float:
	var speed := base_move_speed * get_stat_stage_multiplier("spd")
	var ab_mods := AbilityManager.get_speed_and_cooldown_modifiers(self, null)
	speed *= float(ab_mods.get("move_speed_mult", 1.0))
	var relic_mods := RelicManager.on_cooldown_calc(self, null)
	speed *= float(relic_mods.get("move_speed_mult", 1.0))
	if _sticky_web_debuffed:
		speed *= 0.80
	if status == StatusCondition.PARALYSIS and not has_ability("quick_feet"):
		speed *= 0.65
	if GameState.has_side_screen(get_battle_side(), "tailwind"):
		speed *= 1.35
	if GameState.is_trick_room_active():
		var tr_ratio := clampf(float(spd) / 70.0, 0.45, 2.0)
		speed *= (1.0 / tr_ratio)
	if is_pure_primal_awakened():
		speed *= PRIMAL_STAT_MULT
	if not current_form_id.is_empty():
		speed *= DeoxysFormDB.get_move_speed_scale(current_form_id)
	return speed


static func compute_effective_move_cooldown(base_cooldown: float, battler: Dictionary) -> float:
	var cd: float = base_cooldown

	# Stack real-time cooldown modifiers
	var proto_stat := str(battler.get("protosynthesis_stat", "")).strip_edges().to_lower()
	if proto_stat == "spe" or proto_stat == "spd":
		cd *= 0.80 # -20% CD from Protosynthesis (Speed)
	var relic_id := str(battler.get("held_relic", battler.get("held_item", ""))).strip_edges().to_lower()
	if relic_id == "apex_scarf":
		cd *= 0.75 # -25% CD from Apex Scarf
	elif relic_id == "geyser_feather":
		cd *= 0.88 # -12% CD from Geyser Feather
	if bool(battler.get("is_apex_overdrive", false)):
		cd *= 0.80 # +20% cast speed on final boss head

	# Hard floor to preserve GRD / DDG telegraph readability
	return maxf(cd, MIN_MOVE_COOLDOWN_SEC)


func to_cooldown_context() -> Dictionary:
	return {
		"protosynthesis_stat": "spe" if (protosynthesis_active and (protosynthesis_stat == "spd" or protosynthesis_stat == "spe")) else protosynthesis_stat,
		"held_relic": get_held_item_id(),
		"is_apex_overdrive": is_apex_overdrive,
	}


func get_effective_move_cooldown(base_cooldown: float, move_data: MoveVFXData = null) -> float:
	if base_cooldown <= 0.0:
		return 0.0
	var cd: float = base_cooldown
	var ab_mods := AbilityManager.get_speed_and_cooldown_modifiers(self, move_data)
	cd *= float(ab_mods.get("cooldown_mult", 1.0))
	var relic_mods := RelicManager.on_cooldown_calc(self, move_data)
	cd *= float(relic_mods.get("cooldown_mult", 1.0))
	if is_apex_overdrive:
		cd *= 0.80 # +20% cast speed on final boss head
	if _sticky_web_debuffed:
		cd /= 0.80 # -20% cooldown recovery speed
	if status == StatusCondition.PARALYSIS and not has_ability("quick_feet"):
		cd /= 0.65 # -35% cooldown recovery speed
	if GameState.has_side_screen(get_battle_side(), "tailwind"):
		cd /= 1.35 # +35% cooldown recovery speed
	if GameState.is_trick_room_active():
		var tr_ratio := clampf(float(spd) / 70.0, 0.45, 2.0)
		cd *= tr_ratio # Slow battlers recover faster under Trick Room
	if is_pure_primal_awakened():
		cd *= PRIMAL_COOLDOWN_MULT
	if not current_form_id.is_empty():
		cd *= DeoxysFormDB.get_cooldown_scale(current_form_id)
	# Hard floor to preserve GRD / DDG telegraph readability
	return maxf(cd, MIN_MOVE_COOLDOWN_SEC)


static func get_move_reach_band(move_data: MoveVFXData) -> String:
	if move_data == null:
		return "MID"
	if is_evasion_decoy_move(move_data):
		return "SELF"
	if move_data.category == MoveVFXData.Category.STATUS:
		if (
			move_data.heal_percent > 0.0
			or move_data.grants_protect
			or move_data.creates_substitute
			or move_data.grants_focus_energy
			or move_data.cures_party_status
			or move_data.triggers_baton_pass
			or move_data.destiny_bond_duration > 0.0
			or move_data.sets_weather != GameState.Weather.NONE
			or move_data.sets_terrain != GameState.Terrain.NONE
			or not move_data.sets_screen.is_empty()
			or move_data.toggles_trick_room
			or move_data.resets_all_stat_stages
			or (not move_data.self_stat_changes.is_empty() and move_data.target_stat_changes.is_empty())
		):
			return "SELF"
		if not move_data.sets_hazard.is_empty():
			return "LONG"
		return "MID"
	if move_data.vfx_style == "beam":
		return "LONG"
	if is_spread_move(move_data):
		return "MID"
	if move_data.is_contact or move_data.vfx_style == "slash" or (move_data.category == MoveVFXData.Category.PHYSICAL and move_data.range_px <= 96.0):
		return "CLOSE"
	if move_data.range_px >= 156.0:
		return "LONG"
	return "MID"


static func is_spread_move(move_data: MoveVFXData) -> bool:
	if move_data == null:
		return false
	return PB_SPREAD_MOVE_IDS.has(move_data.move_id.strip_edges().to_lower())


static func is_evasion_decoy_move(move_data: MoveVFXData) -> bool:
	if move_data == null:
		return false
	return PB_EVASION_DECOY_MOVE_IDS.has(move_data.move_id.strip_edges().to_lower())


static func get_move_reach_meters(move_data: MoveVFXData) -> float:
	if is_spread_move(move_data):
		return 3.50
	match get_move_reach_band(move_data):
		"SELF":
			return 99.0
		"CLOSE":
			return 2.85
		"LONG":
			return 14.20
		_:
			return 8.20


static func is_move_undodgeable(move_data: MoveVFXData) -> bool:
	if move_data == null:
		return false
	if move_data.cant_be_dodged:
		return true
	if get_move_reach_band(move_data) == "SELF":
		return true
	if move_data.accuracy <= 0.0:
		return true
	return PB_UNDODGEABLE_MOVE_IDS.has(move_data.move_id.strip_edges().to_lower())


static func get_move_attack_kind(move_data: MoveVFXData) -> String:
	if move_data == null:
		return "projectile"
	if is_evasion_decoy_move(move_data):
		return "decoy"
	var band := get_move_reach_band(move_data)
	if band == "SELF":
		return "self"
	if move_data.vfx_style == "beam":
		return "beam"
	if is_spread_move(move_data):
		return "spread"
	if band == "CLOSE":
		return "lunge"
	if move_data.category == MoveVFXData.Category.STATUS:
		if move_data.is_sound_based or not move_data.sets_hazard.is_empty():
			return "self"
		return "projectile"
	return "projectile"


static func compute_pb_ranked_base_cooldown(move_data: MoveVFXData) -> float:
	if move_data == null:
		return 2.0
	if move_data.pb_cooldown_override > 0.0:
		return move_data.pb_cooldown_override
	if move_data.grants_protect:
		return PB_PROTECT_BASE_COOLDOWN_SEC
	if is_evasion_decoy_move(move_data):
		return 5.5
	if move_data.heal_percent > 0.0 or move_data.wish_delay > 0.0:
		return 5.5
	if move_data.category == MoveVFXData.Category.STATUS:
		if not move_data.self_stat_changes.is_empty():
			return 3.6
		return clampf(maxf(2.6, move_data.cooldown), 2.4, 5.5)
	# Power-scaled PB Ranked cooldown: stronger moves (including expected multi-hit total power) wait longer;
	# Speed stat never lowers cooldown.
	var pwr: float = float(maxi(20, move_data.power))
	if move_data.is_multi_hit:
		var exp_hits: float = 3.15 if (move_data.min_hits == 2 and move_data.max_hits == 5) else (float(maxi(1, move_data.min_hits) + maxi(1, move_data.max_hits)) * 0.5)
		pwr *= exp_hits
	return clampf(1.25 + pwr * 0.032, 1.50, 6.20)


static func is_heal_move(move_data: MoveVFXData) -> bool:
	return move_data != null and (move_data.heal_percent > 0.0 or move_data.wish_delay > 0.0)


static func is_stat_boost_move(move_data: MoveVFXData) -> bool:
	if move_data == null or move_data.category != MoveVFXData.Category.STATUS:
		return false
	for val in move_data.self_stat_changes.values():
		if int(val) > 0:
			return true
	return false


func reset_pb_ranked_battle_counters() -> void:
	pb_heal_uses_this_battle = 0
	pb_stat_boost_uses_this_switch = 0
	pb_protect_escalation_uses = 0
	pb_damage_multiplier = 1.0
	pb_guard_active = false
	pb_perfect_parry_active = false
	pb_whiff_counter_active = false
	_salac_haste_timer = 0.0
	_move_cooldown_max.clear()


func get_pb_ranked_move_speed_mps() -> float:
	# Speed stat governs arena movement speed (NOT move cooldowns)
	var base_mps: float = lerpf(2.20, 5.40, clampf(float(spd) / 160.0, 0.0, 1.0))
	var mult: float = get_stat_stage_multiplier("spd")
	var ab_mods := AbilityManager.get_speed_and_cooldown_modifiers(self, null)
	mult *= float(ab_mods.get("move_speed_mult", 1.0))
	if _sticky_web_debuffed:
		mult *= 0.80
	if status == StatusCondition.PARALYSIS and not has_ability("quick_feet"):
		mult *= 0.50 if pb_ranked_rules_enabled else 0.65
	if GameState.has_side_screen(get_battle_side(), "tailwind"):
		mult *= 1.35
	if GameState.is_trick_room_active():
		var tr_ratio := clampf(float(spd) / 70.0, 0.45, 2.0)
		mult *= (1.0 / tr_ratio)
	if is_pure_primal_awakened():
		mult *= PRIMAL_STAT_MULT
	if _salac_haste_timer > 0.0:
		mult *= 1.20
	mult *= DeoxysFormDB.get_move_speed_scale(current_form_id)
	return clampf(base_mps * mult, 1.40, 8.20)


func get_pb_ranked_auto_dodge_chance() -> float:
	# Level-normalized PB Ranked auto-dodge chance so Speed differentiates fast vs. slow creatures
	# from Lv.1 to Lv.100 without every late-game tank capping out at 75%!
	var eff_spd: float = float(spd) * get_stat_stage_multiplier("spd")
	if status == StatusCondition.PARALYSIS and not has_ability("quick_feet"):
		eff_spd *= 0.50
	var denom: float = maxf(260.0, 200.0 + float(maxi(1, level)) * 3.4)
	return clampf(eff_spd / denom, 0.05, 0.55)


func get_move_cooldown_max(move_id: String) -> float:
	return maxf(0.0, float(_move_cooldown_max.get(move_id, 0.0)))


func get_move_cooldown_ratio(move_id: String) -> float:
	var rem := get_move_cooldown_remaining(move_id)
	if rem <= 0.0:
		return 0.0
	var max_cd := get_move_cooldown_max(move_id)
	if max_cd <= 0.01:
		return 0.0
	return clampf(rem / max_cd, 0.0, 1.0)


func get_pb_ranked_block_reason(move_data: MoveVFXData) -> String:
	if move_data == null:
		return "INVALID"
	if pb_ranked_rules_enabled:
		if is_heal_move(move_data) and pb_heal_uses_this_battle >= PB_MAX_HEAL_USES_PER_BATTLE:
			return "HEAL CAP 2/2"
		if is_stat_boost_move(move_data) and pb_stat_boost_uses_this_switch >= PB_MAX_STAT_BOOST_USES_PER_SWITCH:
			return "BOOST CAP 2/2"
	if get_move_cooldown_remaining(move_data.move_id) > 0.0:
		return "COOLDOWN"
	return ""


func start_move_cooldown(move_data: MoveVFXData) -> float:
	if move_data == null or move_data.move_id.is_empty():
		return 0.0
	var cd: float
	if pb_ranked_rules_enabled:
		cd = compute_pb_ranked_base_cooldown(move_data)
		if move_data.grants_protect:
			cd += float(pb_protect_escalation_uses) * PB_PROTECT_ESCALATION_SEC
			pb_protect_escalation_uses += 1
		else:
			pb_protect_escalation_uses = 0
		# Apply weather-speed abilities (Swift Swim/Chlorophyll/Sand Rush/Slush Rush), Prankster, Protosynthesis Speed, etc.
		var pb_ab_mods := AbilityManager.get_speed_and_cooldown_modifiers(self, move_data)
		cd *= float(pb_ab_mods.get("cooldown_mult", 1.0))
		if is_pure_primal_awakened():
			cd *= PRIMAL_COOLDOWN_MULT
		var pb_relic_mods := RelicManager.on_cooldown_calc(self, move_data)
		cd *= float(pb_relic_mods.get("cooldown_mult", 1.0))
		if is_apex_overdrive:
			cd *= 0.80 # +20% cast speed on final boss head
		if _salac_haste_timer > 0.0:
			cd *= 0.80
		if _sticky_web_debuffed:
			cd /= 0.80 # -20% cooldown recovery speed
		if status == StatusCondition.PARALYSIS and not has_ability("quick_feet"):
			cd /= 0.65 # -35% cooldown recovery speed
		if GameState.has_side_screen(get_battle_side(), "tailwind"):
			cd /= 1.35 # +35% cooldown recovery speed
		if GameState.is_trick_room_active():
			var tr_ratio := clampf(float(spd) / 70.0, 0.45, 2.0)
			cd *= tr_ratio # Slow battlers recover faster under Trick Room
		cd *= DeoxysFormDB.get_cooldown_scale(current_form_id)
		cd = maxf(cd, MIN_MOVE_COOLDOWN_SEC)
	else:
		cd = get_effective_move_cooldown(move_data.cooldown, move_data)
		if _salac_haste_timer > 0.0:
			cd = maxf(cd * 0.80, MIN_MOVE_COOLDOWN_SEC)
	_move_cooldowns[move_data.move_id] = cd
	_move_cooldown_max[move_data.move_id] = cd
	return cd


func resolve_pb_ranked_hit(move_data: MoveVFXData, target: ArenaBattler, extra_power_mult: float = 1.0, is_followup_beam_tick: bool = false, attack_uid: int = -1) -> Dictionary:
	if move_data == null:
		return { "ok": false, "damage": 0 }
	var prev_mult := pb_damage_multiplier
	var prev_suppress := _suppress_secondary_tick_procs
	var prev_beam_uid := _active_beam_uid
	if not is_equal_approx(extra_power_mult, 1.0):
		pb_damage_multiplier *= extra_power_mult
	_suppress_secondary_tick_procs = is_followup_beam_tick
	_active_beam_uid = attack_uid
	if is_instance_valid(target) and not is_followup_beam_tick and target._beam_endured_uid != attack_uid:
		target._beam_endured_uid = -1
	var res := _execute_move_impact(move_data, target, false)
	pb_damage_multiplier = prev_mult
	_suppress_secondary_tick_procs = prev_suppress
	_active_beam_uid = prev_beam_uid
	return res


func get_primal_charge_multiplier() -> float:
	var mult := 1.0
	var relic_mult := RelicManager.get_primal_charge_mult(self)
	if not is_equal_approx(relic_mult, 1.0):
		mult *= relic_mult
	else:
		var item_id := get_held_item_id()
		if item_id == "amber_heart":
			mult *= 1.45
		elif item_id == "primal_fang":
			mult *= 1.20
	if has_ability("heart_of_the_accord"):
		mult *= 1.20
	return mult


func get_once_per_battle_abilities() -> Dictionary:
	return {
		"disguise_broken": _disguise_broken,
		"amber_stasis_used": _amber_stasis_used_this_battle,
		"pickup_used": _pickup_used_this_battle,
	}


func load_once_per_battle_abilities(saved: Dictionary) -> void:
	_disguise_broken = bool(saved.get("disguise_broken", false))
	_amber_stasis_used_this_battle = bool(saved.get("amber_stasis_used", false))
	_pickup_used_this_battle = bool(saved.get("pickup_used", false))


func _remember_party_ability_state() -> void:
	if _ability_history_party_index >= 0:
		party_ability_history[_ability_history_party_index] = get_once_per_battle_abilities()


func reset_battle_ability_state() -> void:
	## Resets once-per-battle ability flags and internal cooldowns at the start of a fresh encounter.
	load_once_per_battle_abilities({})
	party_ability_history.erase(_ability_history_party_index)
	_last_consumed_item_id = ""
	_reset_ability_cooldowns()


func _reset_ability_cooldowns() -> void:
	_ash_squall_cd_timer = 0.0
	_ash_squall_empowered = false
	_thermal_updraft_timer = 0.0
	_abyssal_chill_cd_timer = 0.0
	_primeval_renewal_timer = 0.0
	_geyser_resonance_cd_timer = 0.0
	_ossuary_echo_cd_timer = 0.0


func reduce_active_move_cooldowns(amount: float, is_ratio: bool = false) -> void:
	if _move_cooldowns.is_empty() or amount <= 0.0:
		return
	var done_ids: Array[String] = []
	for mv_id in _move_cooldowns.keys():
		var cur: float = float(_move_cooldowns[mv_id])
		var next_cd: float = cur * maxf(0.0, 1.0 - amount) if is_ratio else maxf(0.0, cur - amount)
		if next_cd <= 0.01:
			done_ids.append(str(mv_id))
		else:
			_move_cooldowns[mv_id] = next_cd
	for did in done_ids:
		_move_cooldowns.erase(did)


func add_primal_charge(base_amount: float) -> float:
	if is_primal_awakened or state == State.FAINT or hp <= 0 or base_amount <= 0.0:
		return primal_charge
	var prev := primal_charge
	primal_charge = clampf(primal_charge + base_amount * get_primal_charge_multiplier(), 0.0, PRIMAL_MAX_CHARGE)
	if not is_equal_approx(prev, primal_charge):
		primal_charge_changed.emit(primal_charge, is_primal_awakened)
	return primal_charge


func is_mega_evolved() -> bool:
	var f := current_form_id.strip_edges().to_lower()
	return f.ends_with("_mega") or f.contains("_mega_")


func is_pure_primal_awakened() -> bool:
	return is_primal_awakened and not is_mega_evolved()


func can_mega_evolve() -> bool:
	if is_primal_awakened or state == State.FAINT or hp <= 0:
		return false
	var f := LegendaryFormManager.check_prml_transform(self)
	if f.is_empty():
		return false
	var fid := str(f.get("form_id", "")).strip_edges().to_lower()
	return fid.ends_with("_mega") or fid.contains("_mega_") or fid == "necrozma_ultra"


func can_primal_awaken() -> bool:
	if is_primal_awakened or state == State.FAINT or hp <= 0:
		return false
	return primal_charge >= PRIMAL_MAX_CHARGE or can_mega_evolve()


func activate_primal_awakening() -> bool:
	if not can_primal_awaken():
		return false
	var mega_form := LegendaryFormManager.check_prml_transform(self)
	var is_mega := not mega_form.is_empty()
	is_primal_awakened = true
	primal_charge = PRIMAL_MAX_CHARGE
	primal_charge_changed.emit(primal_charge, true)
	primal_awakened.emit(self)
	if is_mega:
		var fid := str(mega_form.get("form_id", "")).strip_edges().to_lower()
		var fname := str(mega_form.get("display_name", "MEGA FORM")).to_upper()
		if fid == "necrozma_ultra":
			_emit_callout("★ ULTRA BURST!", Color(1.0, 0.90, 0.34), Vector2(0, -22))
		else:
			_emit_callout("★ MEGA EVOLUTION!", Color(0.34, 1.0, 0.66), Vector2(0, -22))
	else:
		_emit_callout("⚡ PRIMAL AWAKENING! (x1.25)", Color(1.0, 0.78, 0.24), Vector2(0, -20))
	return true


func is_swap_invulnerable() -> bool:
	if turn_based_mode:
		return false
	return _swap_invuln_timer > 0.0 and state != State.FAINT and hp > 0


func grant_swap_invulnerability(duration: float = 0.4) -> void:
	if turn_based_mode:
		_swap_invuln_timer = 0.0
		return
	_swap_invuln_timer = maxf(_swap_invuln_timer, maxf(0.0, duration))


func reset_primal_awakening() -> void:
	var changed := (primal_charge != 0.0 or is_primal_awakened or not _pre_prml_snapshot.is_empty())
	primal_charge = 0.0
	is_primal_awakened = false
	if not _pre_prml_snapshot.is_empty():
		LegendaryFormManager.revert_prml_state(self)
	if changed:
		primal_charge_changed.emit(0.0, false)


func activate_boss_shield(bars: int = 3) -> void:
	boss_shield_max_bars = maxi(1, bars)
	boss_shield_bars = boss_shield_max_bars
	boss_shield_active = true
	_emit_callout("PRIMAL SHIELD (%d BARS)!" % boss_shield_bars, Color(0.0, 0.90, 1.0), Vector2(0, -18))
	_flash_tint(Color(0.65, 1.30, 1.45, 1.0))
	boss_shield_changed.emit(boss_shield_bars, boss_shield_max_bars)


func break_boss_shield_bars(amount: int = 1) -> bool:
	if not boss_shield_active or boss_shield_bars <= 0 or amount <= 0:
		return false
	boss_shield_bars = maxi(0, boss_shield_bars - amount)
	if boss_shield_bars <= 0:
		boss_shield_active = false
		modify_stat_stage("def", -1, false)
		modify_stat_stage("sp_def", -1, false)
		_emit_callout("BOSS SHIELD SHATTERED!", Color(1.0, 0.78, 0.22), Vector2(0, -20))
		_flash_tint(Color(1.45, 1.15, 0.55, 1.0))
		boss_shield_changed.emit(0, boss_shield_max_bars)
		boss_shield_shattered.emit(self)
		return true
	_emit_callout("SHIELD CRACKED (%d LEFT)!" % boss_shield_bars, Color(0.45, 0.96, 1.0), Vector2(0, -16))
	boss_shield_changed.emit(boss_shield_bars, boss_shield_max_bars)
	return false


func reset_boss_shield() -> void:
	var was_active := boss_shield_active
	boss_shield_active = false
	boss_shield_bars = 0
	if was_active:
		boss_shield_changed.emit(0, boss_shield_max_bars)


func set_move_direction(move_dir: Vector2) -> void:
	_is_continuously_moving = move_dir.length_squared() > 0.01
	velocity = move_dir * get_effective_move_speed()


func _on_weather_changed(_new_weather: int, _duration: float) -> void:
	_check_weather_speed_callout()


func _check_weather_speed_callout() -> void:
	if state == State.FAINT or hp <= 0:
		_weather_speed_was_active = false
		return

	var active_ab := get_active_weather_speed_ability()
	var is_active := active_ab != ""
	if is_active and not _weather_speed_was_active:
		var accent := Color(0.45, 0.90, 1.0)
		var label := "SPEED UP!"
		match active_ab:
			"swift_swim":
				accent = Color(0.35, 0.78, 1.0)
				label = "SWIFT SWIM!"
			"chlorophyll":
				accent = Color(0.55, 0.95, 0.45)
				label = "CHLOROPHYLL!"
			"sand_rush":
				accent = Color(0.92, 0.78, 0.45)
				label = "SAND RUSH!"
			"slush_rush":
				accent = Color(0.72, 0.94, 1.0)
				label = "SLUSH RUSH!"

		_emit_callout(label, accent, Vector2(0, -14))

		if is_inside_tree():
			_play_modulate_pulse(accent.lightened(0.35), 0.06, 0.16)

	_weather_speed_was_active = is_active


func trigger_switch_in_terrain_ability() -> bool:
	if state == State.FAINT or hp <= 0:
		return false

	var target_terrain := GameState.Terrain.NONE
	var callout_text := ""
	var callout_color := Color.WHITE

	if has_ability("electric_surge"):
		target_terrain = GameState.Terrain.ELECTRIC
		callout_text = "ELECTRIC SURGE!"
		callout_color = Color(1.0, 0.92, 0.30)
	elif has_ability("grassy_surge"):
		target_terrain = GameState.Terrain.GRASSY
		callout_text = "GRASSY SURGE!"
		callout_color = Color(0.45, 0.95, 0.50)
	elif has_ability("psychic_surge"):
		target_terrain = GameState.Terrain.PSYCHIC
		callout_text = "PSYCHIC SURGE!"
		callout_color = Color(0.95, 0.45, 0.85)
	elif has_ability("misty_surge"):
		target_terrain = GameState.Terrain.MISTY
		callout_text = "MISTY SURGE!"
		callout_color = Color(0.98, 0.72, 0.90)
	else:
		return false

	if GameState.active_terrain == target_terrain:
		return false

	var duration := EXTENDED_TERRAIN_DURATION if get_held_item_id() == "terrain_extender" else BASE_TERRAIN_DURATION
	GameState.set_terrain(target_terrain, duration)
	_trigger_weather_ability_feedback(callout_text, callout_color)
	return true


func _tick_grassy_terrain_regen(delta: float) -> void:
	if state == State.FAINT or hp <= 0 or hp >= max_hp:
		return
	if GameState.active_terrain != GameState.Terrain.GRASSY or not is_grounded():
		_grassy_regen_timer = 0.0
		return

	_grassy_regen_timer += delta
	if _grassy_regen_timer >= 3.0:
		_grassy_regen_timer = 0.0
		var heal_amt := maxi(1, int(floor(float(max_hp) / 16.0)))
		hp = mini(max_hp, hp + heal_amt)
		_sync_hp_to_party()
		hp_changed.emit(hp, max_hp)
		_emit_callout("+%d GRASSY TERRAIN" % heal_amt, Color(0.45, 0.95, 0.50), Vector2(0, -10))


func on_switch_out() -> void:
	_remember_party_ability_state()
	_switch_generation += 1
	clear_move_trap(true)
	for opp in get_opposing_battlers():
		if is_instance_valid(opp) and opp._trapped_by_move_source == self:
			opp.clear_move_trap(true)
	AbilityManager.on_switch_out(self)
	_clear_active_ability_state()
	if is_instance_valid(_flash_tween) and _flash_tween.is_running():
		_flash_tween.kill()
	_choice_locked_move_id = ""
	_sticky_web_debuffed = false
	_grounded_by_move = false
	_magnet_rise_timer = 0.0
	_encore_timer = 0.0
	_encore_move_id = ""
	_destiny_bond_timer = 0.0
	_flinch_timer = 0.0
	_is_winding_up_attack = false
	_windup_timer = 0.0
	_untargetable_timer = 0.0
	_untargetable_move_id = ""
	_two_turn_vanished = false
	_pending_erupt_move = null
	_pending_erupt_target = null
	modulate = Color.WHITE


func get_form_types() -> Array[String]:
	if not _pre_protean_types.is_empty() and current_form_id == _protean_form_id and types.size() == 1 and has_type(_protean_move_type):
		return _pre_protean_types.duplicate()
	return types.duplicate()


func refresh_ability_after_form_change(previous_ability: String) -> void:
	_pre_protean_types.clear()
	_protean_form_id = ""
	_protean_move_type = ""
	if AbilityManager.normalize_id(ability) == AbilityManager.normalize_id(previous_ability):
		return
	_traced_original_ability = ""
	_clear_active_ability_state()
	if has_ability("protosynthesis"):
		AbilityManager.evaluate_protosynthesis(self)
	elif has_ability("quark_drive"):
		AbilityManager.evaluate_quark_drive(self)


func _clear_active_ability_state() -> void:
	if not _pre_protean_types.is_empty():
		types = get_form_types()
	_pre_protean_types.clear()
	_protean_form_id = ""
	_protean_move_type = ""
	_protean_used_this_switch = false
	if not _traced_original_ability.is_empty():
		ability = _traced_original_ability
		_traced_original_ability = ""
	_unburden_active = false
	_flash_fire_boosted = false
	_speed_boost_timer = 0.0
	_last_consumed_item_id = ""
	_cursed_body_disabled_move = ""
	_cursed_body_disabled_turns = 0
	beast_boost_stat = ""
	beast_boost_bonus = 0.0
	protosynthesis_active = false
	protosynthesis_stat = ""
	protosynthesis_source = ""
	set_protosynthesis_aura_active(false)
	MesozoicVFXManager.clear_beast_boost_aura(self)
	_reset_ability_cooldowns()



func on_switch_in(baton_payload: Dictionary = {}) -> void:
	_switch_generation += 1
	for opp in get_opposing_battlers():
		if is_instance_valid(opp) and opp._trapped_by_move_source == self:
			opp.clear_move_trap(true)
	if is_instance_valid(_flash_tween) and _flash_tween.is_running():
		_flash_tween.kill()
	modulate.a = 1.0
	_choice_locked_move_id = ""
	_weather_tick_timer = 0.0
	_grassy_regen_timer = 0.0
	_time_since_switch_in = 0.0
	_flinch_timer = 0.0
	_is_winding_up_attack = false
	_windup_timer = 0.0
	_sticky_web_debuffed = false
	_grounded_by_move = false
	_untargetable_timer = 0.0
	_untargetable_move_id = ""
	_pending_erupt_move = null
	_pending_erupt_target = null
	_last_used_move_id = ""
	_encore_move_id = ""
	_encore_timer = 0.0
	_destiny_bond_timer = 0.0
	pb_stat_boost_uses_this_switch = 0
	pb_protect_escalation_uses = 0
	pb_guard_active = false
	pb_perfect_parry_active = false
	pb_whiff_counter_active = false
	_salac_haste_timer = 0.0
	clear_move_trap(true)
	clear_perish_song(true)
	reset_protect_state()
	clear_taunt(true)
	if is_in_group("player_battlers") and party_index >= 0:
		sync_from_party(party_index)
	state = State.FAINT if hp <= 0 else State.IDLE

	if baton_payload.is_empty():
		reset_stat_stages()
		reset_focus_energy()
		clear_substitute(true)
	else:
		apply_baton_pass_payload(baton_payload)

	reset_weakness_policy()
	apply_shiny_visuals()
	if is_shiny:
		spawn_shiny_sparkle_burst()

	apply_entry_hazards_on_switch_in()
	if hp <= 0:
		return

	# Hook-driven switch-in abilities & relics
	AbilityManager.on_switch_in(self)
	RelicManager.on_switch_in(self)
	choice_lock_changed.emit("")
	_weather_speed_was_active = false
	_check_weather_speed_callout()

	try_trigger_held_berry()


# ==============================================================================
# Held Item Helpers
# ==============================================================================

func has_amulet_coin() -> bool:
	return held_item == "amulet_coin"


func check_amulet_coin_participation() -> bool:
	if not is_in_group("player_battlers") or not has_amulet_coin():
		return false
	if GameState.mark_amulet_coin_active():
		_flash_tint(Color(1.0, 0.88, 0.25, 1.0))
		_spawn_callout("AMULET COIN x2!", Color(1.0, 0.88, 0.25))
		BattleSFX.play_cue("amulet_coin", self)
		return true
	return false


func has_lucky_egg() -> bool:
	return held_item == "lucky_egg"


func get_exp_multiplier() -> float:
	return GameState.LUCKY_EGG_EXP_MULT if has_lucky_egg() else 1.0


func show_exp_gain_callout(total_exp: int, boosted_by_lucky_egg: bool = false) -> void:
	if total_exp <= 0:
		return
	if boosted_by_lucky_egg:
		_spawn_callout("+%d EXP (LUCKY EGG x1.5!)" % total_exp, Color(1.0, 0.90, 0.36))
	else:
		_spawn_callout("+%d EXP" % total_exp, Color(0.55, 0.92, 1.0))


func is_eviolite_active() -> bool:
	if held_item != "eviolite" or GameState == null:
		return false
	if is_fused and not is_triple_fused:
		if not head_species_id.is_empty() and GameState.can_species_evolve(head_species_id):
			return true
		if not body_species_id.is_empty() and GameState.can_species_evolve(body_species_id):
			return true
		return false
	if not is_triple_fused and species_id.contains("_x_"):
		var parts := species_id.split("_x_", false)
		if parts.size() == 2:
			return GameState.can_species_evolve(parts[0]) or GameState.can_species_evolve(parts[1])
	return GameState.can_species_evolve(species_id)


func has_focus_sash() -> bool:
	return held_item == "focus_sash"


func has_weakness_policy() -> bool:
	return held_item == "weakness_policy"


func is_weakness_policy_active() -> bool:
	return _weakness_policy_active


func try_trigger_weakness_policy(type_effectiveness: float) -> bool:
	if hp <= 0 or type_effectiveness <= 1.0 or not has_weakness_policy():
		return false
	consume_held_item()
	_weakness_policy_active = true
	# Authentic Pokémon Weakness Policy: +2 Atk & +2 Sp. Atk stat stages (respects Haze, Unaware & +6 cap!)
	modify_stat_stage("atk", 2, false)
	modify_stat_stage("sp_atk", 2, false)
	_flash_tint(Color(1.0, 0.44, 0.16, 1.0))
	_spawn_callout("WEAKNESS POLICY +2 ATK/SPA!", Color(1.0, 0.56, 0.20))
	battle_vfx_cue.emit("aura_up", Color(1.0, 0.56, 0.20), "fire")
	return true


func has_assault_vest() -> bool:
	return held_item == "assault_vest"


func is_move_blocked_by_assault_vest(move_data: MoveVFXData) -> bool:
	if move_data == null:
		return false
	return RelicManager.blocks_status_moves(self) and move_data.category == MoveVFXData.Category.STATUS


# ==============================================================================
# Move Eligibility, Execution & Damage Calculations
# ==============================================================================

func is_move_locked_out(move_data: MoveVFXData) -> bool:
	if move_data == null:
		return true
	if move_data.move_id == "struggle":
		return false
	if is_move_blocked_by_assault_vest(move_data):
		return true
	if is_taunted() and move_data.category == MoveVFXData.Category.STATUS:
		return true
	if is_encored() and move_data.move_id != _encore_move_id:
		return true
	if not _choice_locked_move_id.is_empty() and move_data.move_id != _choice_locked_move_id:
		return true
	return false


func has_any_unblocked_move() -> bool:
	if moves.is_empty():
		return false
	for mv in moves:
		if mv != null and not is_move_locked_out(mv):
			return true
	return false


func should_use_struggle() -> bool:
	return hp > 0 and state != State.FAINT and not has_any_unblocked_move()


func get_struggle_move() -> MoveVFXData:
	return MoveDatabase.get_move("struggle")


func can_use_move(move_data: MoveVFXData) -> bool:
	if move_data == null or hp <= 0 or state == State.FAINT:
		return false
	if is_flinched() or is_untargetable():
		return false
	if status == StatusCondition.SLEEP or status == StatusCondition.FREEZE:
		return false
	if move_data.move_id != "struggle":
		if is_move_locked_out(move_data):
			return false
	if pb_ranked_rules_enabled and not get_pb_ranked_block_reason(move_data).is_empty():
		return false
	if float(_move_cooldowns.get(move_data.move_id, 0.0)) > 0.0:
		return false
	return true


func get_move_cooldown_remaining(move_id: String) -> float:
	return maxf(0.0, float(_move_cooldowns.get(move_id, 0.0)))


func refund_active_cooldowns_pct(fraction: float = 0.25) -> int:
	## Reduces all active move cooldowns by `fraction` (e.g. 25% on Perfect Parry).
	var f := clampf(fraction, 0.0, 1.0)
	if f <= 0.0 or _move_cooldowns.is_empty():
		return 0
	var affected: int = 0
	var expired: Array[String] = []
	for mv_id in _move_cooldowns.keys():
		var rem: float = float(_move_cooldowns[mv_id])
		if rem > 0.0:
			var max_cd: float = maxf(rem, float(_move_cooldown_max.get(mv_id, rem)))
			var next_rem: float = maxf(0.0, rem - max_cd * f)
			affected += 1
			if next_rem <= 0.02:
				expired.append(str(mv_id))
			else:
				_move_cooldowns[mv_id] = next_rem
	for mv_id in expired:
		_move_cooldowns.erase(mv_id)
	return affected


func get_effective_heal_percent(move_data: MoveVFXData) -> float:
	if move_data == null or move_data.heal_percent <= 0.0:
		return 0.0
	if pb_ranked_rules_enabled:
		if move_data.move_id in ["synthesis", "moonlight", "morning_sun"] and move_data.heal_percent > 0.0:
			return move_data.heal_percent
		return PB_HEAL_PERCENT
	if move_data.move_id in ["synthesis", "moonlight", "morning_sun"]:
		match GameState.active_weather:
			GameState.Weather.SUN:
				return 0.66
			GameState.Weather.RAIN, GameState.Weather.SANDSTORM, GameState.Weather.SNOW:
				return 0.25
			_:
				return move_data.heal_percent
	return move_data.heal_percent


func _apply_self_heal(move_data: MoveVFXData) -> int:
	if state == State.FAINT or hp <= 0 or move_data == null or move_data.heal_percent <= 0.0 or move_data.wish_delay > 0.0:
		return 0
	if pb_ranked_rules_enabled:
		if pb_heal_uses_this_battle >= PB_MAX_HEAL_USES_PER_BATTLE:
			_emit_callout("HEAL CAP (2/2)!", Color(0.88, 0.45, 0.45), Vector2(0, -14))
			return 0
		pb_heal_uses_this_battle += 1
	var pct: float = get_effective_heal_percent(move_data)
	var heal_amt: int = maxi(1, int(round(float(max_hp) * pct)))
	var old_hp: int = hp
	hp = mini(max_hp, hp + heal_amt)
	var actual_heal: int = hp - old_hp
	if actual_heal > 0:
		_sync_hp_to_party()
		hp_changed.emit(hp, max_hp)
		_emit_callout("+%d HP!" % actual_heal, Color(0.45, 0.96, 0.58), Vector2(0, -14))
	return actual_heal


func _roll_move_accuracy(move_data: MoveVFXData, ignore_accuracy: bool = false, defender: ArenaBattler = null) -> bool:
	if move_data == null:
		return false
	if ignore_accuracy:
		return true
	# accuracy == 0.0 or cant_be_dodged bypasses accuracy checks (e.g., Aura Sphere, Aerial Ace, Tachyon Cutter, self-buffs)
	if move_data.accuracy <= 0.0 or move_data.cant_be_dodged or not move_data.sets_hazard.is_empty():
		return true
	var eff_acc: float = clampf(move_data.accuracy, 0.0, 1.0)
	var ab_acc_mult: float = AbilityManager.get_accuracy_multiplier(self)
	if not is_equal_approx(ab_acc_mult, 1.0):
		eff_acc = clampf(eff_acc * ab_acc_mult, 0.05, 1.0)
	if GameState.active_weather == GameState.Weather.RAIN and move_data.move_id in ["thunder", "hurricane", "bleakwind_storm", "wildbolt_storm", "sandsear_storm"]:
		return true
	if GameState.active_weather == GameState.Weather.SUN and (move_data.move_id == "thunder" or move_data.move_id == "hurricane"):
		eff_acc = clampf(0.50 * ab_acc_mult, 0.05, 1.0)
	var rain_for_caster: bool = (GameState.active_battle_overworld_weather == "tropical_rain") or RelicManager.has_damp_amber_shard(self)
	if rain_for_caster:
		var elem_l := str(get_effective_move_type(move_data)).strip_edges().to_lower()
		if move_data.move_id == "thunder" or move_data.move_id == "amber_lantern" or (elem_l == "electric" and move_data.category != MoveVFXData.Category.STATUS):
			return true
	if GameState.active_weather == GameState.Weather.SNOW and move_data.move_id == "blizzard":
		return true
	# Ash Veil: -20% enemy projectile tracking / accuracy in Volcanic Ashfall (ignored by ignores_evasion moves like Tectonic Belly Flop!)
	if not move_data.ignores_evasion and defender != null and defender.has_ability("ash_veil") and GameState.active_battle_overworld_weather == "volcanic_ashfall" and move_data.category != MoveVFXData.Category.STATUS:
		eff_acc *= float(AbilityManager.get_ability_data("ash_veil").get("enemy_proj_tracking_mult", 0.80))
	if eff_acc >= 1.0:
		return true
	return randf() <= eff_acc


func _resolve_move_status_code(move_data: MoveVFXData) -> int:
	if move_data == null:
		return StatusCondition.NONE
	if move_data.inflicts_status != StatusCondition.NONE:
		return move_data.inflicts_status
	if not move_data.status_effect.is_empty():
		return parse_status_value(move_data.status_effect)
	return StatusCondition.NONE


func _apply_move_secondary_status(move_data: MoveVFXData, target: ArenaBattler) -> bool:
	if move_data == null or not is_instance_valid(target) or target.state == State.FAINT or target.hp <= 0:
		return false
	var status_code: int = _resolve_move_status_code(move_data)
	if status_code == StatusCondition.NONE:
		return false
	# Electric-type Thunder Wave cannot paralyze Ground-types
	if move_data.move_id == "thunder_wave" and target.has_type("ground"):
		target._emit_callout("IMMUNE!", Color(0.72, 0.76, 0.85), Vector2(0, -12))
		return false
	var chance: float = clampf(move_data.status_chance, 0.0, 1.0)
	if chance <= 0.0:
		return false
	var sg_mult: float = AbilityManager.get_secondary_chance_multiplier(self)
	if sg_mult > 1.0 and move_data.category != MoveVFXData.Category.STATUS:
		chance = clampf(chance * sg_mult, 0.0, 1.0)
	if chance < 1.0 and randf() > chance:
		return false
	var applied_st := target.try_apply_status(status_code, self, move_data)
	if applied_st and sg_mult > 1.0 and move_data.category != MoveVFXData.Category.STATUS:
		AbilityManager.emit_ability_proc(self, "serene_grace", "2x EFFECT")
	return applied_st


func _get_weather_move_duration(move_data: MoveVFXData) -> float:
	var item_id := get_held_item_id()
	match move_data.sets_weather:
		GameState.Weather.SUN:
			if item_id == "heat_rock":
				return EXTENDED_WEATHER_DURATION
		GameState.Weather.RAIN:
			if item_id == "damp_rock":
				return EXTENDED_WEATHER_DURATION
		GameState.Weather.SANDSTORM:
			if item_id == "smooth_rock":
				return EXTENDED_WEATHER_DURATION
		GameState.Weather.SNOW:
			if item_id == "icy_rock":
				return EXTENDED_WEATHER_DURATION
	return move_data.weather_duration


func _move_targets_opponent(move_data: MoveVFXData) -> bool:
	if move_data == null:
		return false
	if move_data.category != MoveVFXData.Category.STATUS:
		return true
	if _resolve_move_status_code(move_data) != StatusCondition.NONE:
		return true
	if not move_data.target_stat_changes.is_empty() or not move_data.timed_target_debuff.is_empty():
		return true
	if (
		move_data.traps_target
		or move_data.applies_taunt
		or move_data.applies_encore_duration > 0.0
		or move_data.forces_target_switch
		or not move_data.sets_hazard.is_empty()
	):
		return true
	return false


func _perform_priority_dash(target: ArenaBattler, dash_sec: float) -> void:
	if dash_sec <= 0.0 or not is_instance_valid(target):
		return
	var to_target: Vector2 = target.global_position - global_position
	var dist: float = to_target.length()
	if dist <= 28.0:
		return
	var dest: Vector2 = global_position + to_target.normalized() * maxf(0.0, dist - 24.0)
	if is_inside_tree():
		var t := create_tween()
		t.tween_property(self, "global_position", dest, dash_sec).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	else:
		global_position = dest


func _tick_untargetable_phase(delta: float) -> void:
	if _untargetable_timer <= 0.0:
		return
	if is_instance_valid(_pending_erupt_target) and _pending_erupt_target.hp > 0:
		var dir: Vector2 = global_position.direction_to(_pending_erupt_target.global_position)
		if global_position.distance_to(_pending_erupt_target.global_position) > 22.0:
			global_position += dir * (get_effective_move_speed() * 1.15) * delta
	_untargetable_timer = maxf(0.0, _untargetable_timer - delta)
	if _untargetable_timer == 0.0:
		erupt_pending_move()


func erupt_pending_move() -> Dictionary:
	var mv: MoveVFXData = _pending_erupt_move
	var tgt: ArenaBattler = _pending_erupt_target
	_pending_erupt_move = null
	_pending_erupt_target = null
	_untargetable_timer = 0.0
	_untargetable_move_id = ""
	modulate.a = 1.0
	if mv == null or hp <= 0 or state == State.FAINT:
		return { "ok": false, "damage": 0 }
	_emit_callout("%s ERUPTS!" % mv.display_name.to_upper(), Color(0.88, 0.62, 1.0), Vector2(0, -16))
	return _execute_move_impact(mv, tgt, false)


func _execute_heal_bell() -> int:
	var cured_count: int = 0
	if status != StatusCondition.NONE:
		clear_status()
		cured_count += 1
	if is_inside_tree():
		var own_grp := "player_battlers" if is_in_group("player_battlers") else "enemy_battlers"
		for raw_n in get_tree().get_nodes_in_group(own_grp):
			if raw_n is ArenaBattler and raw_n != self and is_instance_valid(raw_n):
				var ally := raw_n as ArenaBattler
				if ally.state != State.FAINT and ally.hp > 0 and ally.status != StatusCondition.NONE:
					ally.clear_status()
					cured_count += 1
	if is_in_group("player_battlers"):
		for member in GameState.party:
			if bool(member.get("is_egg", false)) or int(member.get("hp", 0)) <= 0:
				continue
			if str(member.get("status", "")).strip_edges() != "":
				member["status"] = ""
				cured_count += 1
		GameState.party_changed.emit()
	_emit_callout("HEAL BELL: PARTY CURED!", Color(0.55, 0.96, 0.84), Vector2(0, -16))
	return cured_count


func use_move(move_data: MoveVFXData, target: ArenaBattler, is_reflected: bool = false) -> Dictionary:
	if move_data != null and not is_reflected:
		if not turn_based_mode:
			if is_flinched():
				_emit_callout("FLINCHED!", Color(1.0, 0.78, 0.34), Vector2(0, -14))
				return { "ok": false, "damage": 0, "blocked_by_flinch": true }
			if status == StatusCondition.SLEEP:
				_emit_callout("FAST ASLEEP!", Color(0.65, 0.82, 1.0), Vector2(0, -14))
				return { "ok": false, "damage": 0, "blocked_by_sleep": true }
		if move_data.move_id != "struggle":
			if is_taunted() and move_data.category == MoveVFXData.Category.STATUS:
				_emit_callout("TAUNTED — CAN'T USE STATUS!", Color(1.0, 0.38, 0.42), Vector2(0, -14))
				return { "ok": false, "damage": 0, "blocked_by_taunt": true }
			if is_encored() and move_data.move_id != _encore_move_id:
				_emit_callout("LOCKED BY ENCORE!", Color(0.95, 0.65, 1.0), Vector2(0, -14))
				return { "ok": false, "damage": 0, "blocked_by_encore": true }
		if not turn_based_mode and not can_use_move(move_data):
			return { "ok": false, "damage": 0 }

		# Fake Out: only usable within requires_fresh_switch_in_sec (3.0s) of switch-in (turn-based checks turn 1 separately)
		if not turn_based_mode and move_data.requires_fresh_switch_in_sec > 0.0 and _time_since_switch_in > move_data.requires_fresh_switch_in_sec:
			_emit_callout("FAKE OUT FAILED!", Color(0.88, 0.45, 0.45), Vector2(0, -14))
			return { "ok": false, "damage": 0, "failed_condition": "fake_out_expired" }

		# Sucker Punch: succeeds only if target is currently winding up an offensive attack (turn-based checks queued move separately)
		if not turn_based_mode and move_data.requires_target_winding_up:
			if not is_instance_valid(target) or not target.is_winding_up_attack():
				_emit_callout("SUCKER PUNCH FAILED!", Color(0.88, 0.45, 0.45), Vector2(0, -14))
				return { "ok": false, "damage": 0, "failed_condition": "target_not_winding_up" }

		# Aurora Veil: requires active Snowscape weather
		if move_data.sets_screen == "aurora_veil" and GameState.active_weather != GameState.Weather.SNOW:
			_emit_callout("NEEDS SNOWSCAPE!", Color(0.70, 0.86, 1.0), Vector2(0, -14))
			return { "ok": false, "damage": 0, "failed_condition": "requires_snow" }

	if move_data == null:
		return { "ok": false, "damage": 0 }

	if not is_reflected:
		AbilityManager.try_apply_protean(self, move_data)
		if not turn_based_mode and pb_ranked_rules_enabled and is_stat_boost_move(move_data):
			if pb_stat_boost_uses_this_switch >= PB_MAX_STAT_BOOST_USES_PER_SWITCH:
				_emit_callout("BOOST CAP (2/2)!", Color(0.88, 0.45, 0.45), Vector2(0, -14))
				return { "ok": false, "damage": 0, "blocked_by_boost_cap": true }
			pb_stat_boost_uses_this_switch += 1
		if not turn_based_mode and move_data.cooldown > 0.0 and not move_data.move_id.is_empty():
			start_move_cooldown(move_data)
		if move_data.move_id != "struggle":
			if RelicManager.is_choice_item(held_item) and _choice_locked_move_id.is_empty():
				_choice_locked_move_id = move_data.move_id
				choice_lock_changed.emit(_choice_locked_move_id)
			_last_used_move_id = move_data.move_id
		else:
			_emit_callout("STRUGGLE!", Color(1.0, 0.64, 0.28), Vector2(0, -14))

	if move_data.is_sound_based:
		spawn_soundwave_vfx(move_data)

	# Protection move activation vs consecutive-protect decay reset
	if move_data.grants_protect:
		var ok_prot := try_activate_protect(move_data)
		return { "ok": true, "damage": 0, "protected": ok_prot }
	elif not is_reflected:
		on_non_protect_move_used()

	# Substitute creation
	if move_data.creates_substitute:
		var created := try_create_substitute()
		return { "ok": true, "damage": 0, "substitute_created": created }

	# Magnet Rise: reduces Ground damage taken (-50%) & accelerates Guard recovery (+25%) for 12s!
	if move_data.move_id == "magnet_rise":
		_magnet_rise_timer = 12.0
		_emit_callout("MAGNET RISE!", Color(0.32, 0.92, 1.0), Vector2(0, -16))

	# Priority Dash (0.12s rapid gap-close)
	if not turn_based_mode and move_data.dash_telegraph_sec > 0.0 and is_instance_valid(target):
		_perform_priority_dash(target, move_data.dash_telegraph_sec)

	# Two-Stage Invulnerable Reposition (Dig / Fly / Dive / Phantom Force — turn-based handles 2-turn phase cleanly!)
	if not turn_based_mode and move_data.untargetable_duration > 0.0 and not is_reflected:
		if is_instance_valid(_flash_tween) and _flash_tween.is_running():
			_flash_tween.kill()
		_untargetable_timer = move_data.untargetable_duration
		_untargetable_move_id = move_data.move_id.strip_edges().to_lower()
		_pending_erupt_move = move_data
		_pending_erupt_target = target
		modulate.a = 0.28
		var vanish_lbl := "VANISHED!"
		match move_data.move_id:
			"dig":
				vanish_lbl = "DUG UNDERGROUND!"
			"fly":
				vanish_lbl = "FLEW UP HIGH!"
			"dive":
				vanish_lbl = "DOVE UNDERWATER!"
			"phantom_force":
				vanish_lbl = "PHANTOM PHASE!"
		_emit_callout(vanish_lbl, Color(0.76, 0.58, 1.0), Vector2(0, -16))
		return { "ok": true, "damage": 0, "untargetable_phase": true }

	return _execute_move_impact(move_data, target, is_reflected)


func _execute_move_impact(move_data: MoveVFXData, target: ArenaBattler, is_reflected: bool = false) -> Dictionary:
	# Field weather / terrain / screen / trick room / wish / destiny bond setters
	if move_data.sets_weather != GameState.Weather.NONE:
		GameState.set_weather(move_data.sets_weather, _get_weather_move_duration(move_data))
	if move_data.sets_terrain != GameState.Terrain.NONE:
		var t_dur := EXTENDED_TERRAIN_DURATION if get_held_item_id() == "terrain_extender" else move_data.terrain_duration
		GameState.set_terrain(move_data.sets_terrain, t_dur)
	if not move_data.sets_screen.is_empty():
		var scr_dur := move_data.screen_duration
		if get_held_item_id() == "light_clay" and move_data.sets_screen in ["reflect", "light_screen", "aurora_veil"]:
			scr_dur *= 1.4
		GameState.set_side_screen(get_battle_side(), move_data.sets_screen, scr_dur)
		_emit_callout("%s ACTIVE!" % move_data.sets_screen.replace("_", " ").to_upper(), move_data.vfx_color, Vector2(0, -16))
	if move_data.toggles_trick_room:
		var now_tr := GameState.toggle_trick_room(move_data.trick_room_duration)
		_emit_callout("TRICK ROOM ACTIVE!" if now_tr else "DIMENSIONS RESTORED!", Color(0.86, 0.44, 1.0), Vector2(0, -16))
	if move_data.wish_delay > 0.0:
		var wish_pct: float = move_data.heal_percent if move_data.heal_percent > 0.0 else 0.5
		var wish_amt: int = maxi(1, int(round(float(max_hp) * wish_pct)))
		GameState.queue_side_wish(get_battle_side(), wish_amt, move_data.wish_delay)
		_emit_callout("MADE A WISH!", Color(1.0, 0.94, 0.58), Vector2(0, -16))
	if move_data.cures_party_status:
		_execute_heal_bell()
	if move_data.destiny_bond_duration > 0.0:
		_destiny_bond_timer = move_data.destiny_bond_duration
		_emit_callout("DESTINY BOND!", Color(0.68, 0.34, 0.96), Vector2(0, -16))

	# 1. Pre-hit checks: No Guard & Protean -> Soundproof / Untargetable / Protect / Psychic Terrain / Accuracy
	var target_valid := is_instance_valid(target) and target != self
	var accuracy_defender := target if target_valid and not AbilityManager.move_ignores_defender_ability(self, move_data, target) else null
	var ignore_acc := AbilityManager.should_ignore_accuracy(self, accuracy_defender)
	if not is_reflected:
		AbilityManager.try_apply_protean(self, move_data)

	if target_valid and _move_targets_opponent(move_data):
		# Entry hazards (Stealth Rock, Spikes, Toxic Spikes, Sticky Web) target the opposing side
		# of the field—never the opposing battler—so Protect, Fly/Dig untargetable, Perfect Parry,
		# Psychic Terrain, and Prankster-Dark NEVER block them (only Magic Bounce reflects them below).
		if move_data.sets_hazard.is_empty():
			if not turn_based_mode and target.pb_perfect_parry_active:
				return { "ok": true, "damage": 0, "perfect_parry": true }
			if target.is_immune_to_move(move_data, self):
				target._emit_callout("SOUNDPROOF!", Color(0.75, 0.85, 1.0), Vector2(0, -14))
				AbilityManager.emit_ability_proc(target, "soundproof", "SOUND BLOCKED")
				return { "ok": true, "damage": 0, "immune": true, "cancelled_reason": "soundproof" }
			if target.is_untargetable() and not ignore_acc and not can_hit_untargetable_target(move_data, target):
				target._emit_callout("EVADED!", Color(0.76, 0.62, 1.0), Vector2(0, -14))
				return { "ok": true, "damage": 0, "evaded_untargetable": true }
			if target.try_block_with_protect(move_data, self):
				return { "ok": true, "damage": 0, "blocked_by_protect": true }
			var eff_prio: int = AbilityManager.get_effective_move_priority(self, move_data)
			if GameState.active_terrain == GameState.Terrain.PSYCHIC and target.is_grounded() and eff_prio > 0:
				target._emit_callout("PSYCHIC TERRAIN BLOCK!", Color(0.95, 0.45, 0.85), Vector2(0, -10))
				return { "ok": true, "damage": 0, "blocked": true }
			if (
				not is_reflected
				and move_data.category == MoveVFXData.Category.STATUS
				and int(AbilityManager.get_ability_data(ability).get("status_priority_bonus", 0)) > 0
				and target.has_type("dark")
			):
				target._emit_callout("DARK IMMUNE!", Color("#8C68B8"), Vector2(0, -14))
				return { "ok": true, "damage": 0, "immune": true, "cancelled_reason": "prankster_dark" }

	if not is_reflected and not _roll_move_accuracy(move_data, ignore_acc, target):
		_emit_callout("MISSED!", Color(0.75, 0.78, 0.86), Vector2(0, -14))
		return { "ok": true, "damage": 0, "missed": true }

	# AbilityManager on_before_hit hook (Magic Bounce, Type Absorption, Disguise, Multipliers)
	# Runs AFTER Protect / Untargetable / Accuracy so missed or blocked attacks never break Disguise or trigger Absorbs.
	var pre_eff: float = 1.0
	if target_valid and move_data.category != MoveVFXData.Category.STATUS:
		pre_eff = 1.0 if move_data.move_id == "struggle" else get_type_effectiveness(get_effective_move_type(move_data), target, move_data.move_id)
	var ab_before: Dictionary = AbilityManager.on_before_hit(
		self,
		target if target_valid else null,
		move_data,
		{ "is_reflected": is_reflected, "apply_visuals": true, "effectiveness": pre_eff }
	)
	if bool(ab_before.get("reflected", false)) and is_instance_valid(target):
		target.use_move(move_data, self, true)
		return { "ok": true, "damage": 0, "reflected_by_magic_bounce": true }
	var followup_mult := float(AbilityManager.get_ability_data(ability).get("followup_damage_mult", 0.0))
	var parental_followup := followup_mult > 0.0 and not _suppress_secondary_tick_procs and get_move_attack_kind(move_data) != "spread" and move_data.move_id != "struggle"
	var disguise_absorbed_hit1 := false
	var pre_rolled_hits: int = -1
	if bool(ab_before.get("cancelled", false)):
		var cancel_rsn := str(ab_before.get("reason", ""))
		if cancel_rsn == "disguise" and move_data.category != MoveVFXData.Category.STATUS:
			pre_rolled_hits = _roll_multi_hit_count(move_data)
			if pre_rolled_hits > 1 or parental_followup:
				disguise_absorbed_hit1 = true
			else:
				return { "ok": true, "damage": 0, "immune": true, "cancelled_reason": "disguise" }
		else:
			return { "ok": true, "damage": 0, "immune": true, "cancelled_reason": cancel_rsn }

	# Status moves
	if move_data.category == MoveVFXData.Category.STATUS:
		var healed: int = _apply_self_heal(move_data)
		_apply_move_hazard_effects(move_data)
		if move_data.grants_focus_energy:
			apply_focus_energy()
		if move_data.applies_perish_song:
			execute_perish_song()
		if move_data.resets_all_stat_stages:
			execute_haze()

		var blocked_by_sub := (
			is_instance_valid(target)
			and target != self
			and _move_targets_opponent(move_data)
			and move_data.sets_hazard.is_empty()
			and not move_data.forces_target_switch
			and target.has_substitute()
			and not target.does_move_bypass_substitute(move_data, self)
		)
		var status_trapped_target := false
		var target_stat_changed := false
		if blocked_by_sub:
			_apply_move_stat_changes(move_data, null)
			target._emit_callout("BLOCKED BY SUBSTITUTE!", Color(0.55, 0.94, 0.68), Vector2(0, -14))
		else:
			target_stat_changed = _apply_move_stat_changes(move_data, target)
			if is_instance_valid(target) and target != self:
				_apply_move_secondary_status(move_data, target)
				if move_data.traps_target:
					status_trapped_target = target.apply_move_trap(self, move_data.display_name)
				if move_data.applies_taunt:
					target.apply_taunt(move_data.taunt_duration, self, move_data)
				if move_data.applies_encore_duration > 0.0:
					target.apply_encore(move_data.applies_encore_duration)
				if move_data.forces_target_switch:
					if target.has_ability("guard_dog") and not AbilityManager.move_ignores_defender_ability(self, move_data, target):
						target._emit_callout("GUARD DOG ANCHORED!", Color("#C89668"), Vector2(0, -16))
						AbilityManager.emit_ability_proc(target, "guard_dog", "BLOCKED SWITCH")
					else:
						target._emit_callout("BLOWN AWAY!", Color(0.84, 0.92, 1.0), Vector2(0, -16))
						forced_switch_requested.emit(target, move_data.move_id)

		var did_status_pivot := false
		if move_data.triggers_baton_pass:
			execute_baton_pass()
		elif move_data.triggers_pivot_switch and state != State.FAINT and hp > 0:
			var allow_pivot := (move_data.move_id != "parting_shot") or target_stat_changed
			if allow_pivot:
				execute_pivot_switch(move_data)
				did_status_pivot = true
		return {
			"ok": true,
			"damage": 0,
			"healed": healed,
			"status": move_data.status_effect,
			"blocked_by_substitute": blocked_by_sub,
			"trapped_target": status_trapped_target,
			"baton_pass": move_data.triggers_baton_pass,
			"pivot_switch": did_status_pivot,
			"forced_switch": move_data.forces_target_switch,
		}

	if target == null:
		_apply_self_heal(move_data)
		_apply_move_hazard_effects(move_data)
		if move_data.grants_focus_energy:
			apply_focus_energy()
		_apply_move_stat_changes(move_data, null)
		if move_data.triggers_baton_pass:
			execute_baton_pass()
		elif move_data.triggers_pivot_switch and state != State.FAINT and hp > 0:
			execute_pivot_switch(move_data)
		return { "ok": true, "damage": 0 }

	var eff_move_type: String = get_effective_move_type(move_data)
	var eff: float = 1.0 if move_data.move_id == "struggle" else get_type_effectiveness(eff_move_type, target, move_data.move_id)
	if eff <= 0.0:
		target._spawn_callout("IMMUNE!", Color(0.72, 0.76, 0.85))
		return { "ok": true, "damage": 0, "effectiveness": 0.0 }

	# Screen-shattering damaging attacks (e.g. Brick Break, Mighty Cleave, Titan Breaker) destroy Reflect / Light Screen / Aurora Veil BEFORE damage calculation
	if move_data.clears_screens and is_instance_valid(target):
		if GameState.clear_side_screens(target.get_battle_side()):
			target._emit_callout("BARRIERS SHATTERED!", Color(0.98, 0.74, 0.34), Vector2(0, -20))
	if move_data.move_id == "titan_breaker" and GameState.active_terrain != GameState.Terrain.NONE:
		GameState.clear_terrain()
		_emit_callout("TERRAIN SHATTERED!", Color("#E87438"), Vector2(0, -20))

	# Spectral Thief: steals all positive stat boosts from target BEFORE dealing damage!
	if move_data.move_id == "spectral_thief" and is_instance_valid(target):
		var stole_any := false
		for sk in STAT_STAGE_KEYS:
			var t_stg := int(target.stat_stages.get(sk, 0))
			if t_stg > 0:
				target.stat_stages[sk] = 0
				modify_stat_stage(sk, t_stg, true)
				stole_any = true
		if stole_any:
			target.stat_stages_changed.emit(target.stat_stages.duplicate())
			_emit_callout("STOLE STAT BOOSTS!", Color("#A070FF"), Vector2(0, -18))

	# 2. Damage & Hit Resolution (supports 2-5 multi-hit + SubstituteDecoy absorption & bleed-through)
	var hits: int = pre_rolled_hits if pre_rolled_hits > 0 else _roll_multi_hit_count(move_data)
	parental_followup = parental_followup and hits == 1
	if parental_followup:
		hits += 1
	var total_dealt: int = 0
	var total_sub_dealt: int = 0
	var hits_landed: int = 0
	var any_crit: bool = false
	var start_hit_idx: int = 1 if disguise_absorbed_hit1 else 0
	var per_hit_defender_procs: bool = hits > 1
	for hit_idx in range(start_hit_idx, hits):
		if not is_instance_valid(target) or target.state == State.FAINT or target.hp <= 0:
			break
		if state == State.FAINT or hp <= 0:
			break
		var hit_ab_ctx: Dictionary = ab_before if hit_idx == 0 else AbilityManager.on_before_hit(self, target, move_data, { "preview_only": true, "effectiveness": eff })
		var is_crit := roll_critical_hit(move_data, target)
		var raw: int = _calculate_move_damage(move_data, target, is_crit, eff, hit_ab_ctx)
		if parental_followup and hit_idx == 1 and raw > 0:
			raw = maxi(1, int(round(float(raw) * followup_mult)))
			AbilityManager.emit_ability_proc(self, "parental_bond", "FOLLOW-UP STRIKE")
		var combat_target := get_effective_attack_target(target, move_data)
		if combat_target is SubstituteDecoy:
			var sub_decoy := combat_target as SubstituteDecoy
			var sub_hp_before := sub_decoy.hp
			sub_decoy.take_damage(raw, move_data, self)
			total_sub_dealt += mini(sub_hp_before, raw)
			hits_landed += 1
		else:
			var dealt: int = target.take_damage(raw, move_data.category, eff, self, move_data)
			total_dealt += dealt
			if dealt > 0:
				# Consume Amber Carapace & Apex Carapace immediately after Hit #1 connects so hits #2-#5 deal full damage!
				if target.hp > 0 and not AbilityManager.move_ignores_defender_ability(self, move_data, target):
					if target._amber_carapace_ready and target.has_ability("amber_carapace"):
						target._amber_carapace_ready = false
					if target._apex_carapace_ready and target.has_ability("apex_carapace"):
						target._apex_carapace_ready = false
						target.modify_stat_stage("atk", 1, true)
						AbilityManager.emit_ability_proc(target, "apex_carapace", "ATK +1")
				hits_landed += 1
				if is_crit and is_instance_valid(target):
					any_crit = true
					target._emit_callout("CRITICAL HIT!", Color(1.0, 0.35, 0.25), Vector2(0, -18))
					if is_inside_tree():
						var sfx := get_tree().get_first_node_in_group("battle_sfx") as BattleSFX
						if sfx:
							sfx.play(BattleSFX.Cue.PARRY, 0.04, 1.35)
					target.try_trigger_anger_point(true)
				if per_hit_defender_procs and not _suppress_secondary_tick_procs:
					AbilityManager.on_after_hit(self, target, move_data, dealt, { "skip_attacker_procs": true })
					RelicManager.on_after_hit(self, target, move_data, dealt, { "skip_attacker_relics": true, "direct_damage": dealt })
					if state == State.FAINT or hp <= 0:
						break

	if hits_landed > 1:
		_emit_callout("HIT %d TIMES!" % hits_landed, Color(0.96, 0.88, 0.42), Vector2(0, -18))

	# 3. Post-hit Effects (AbilityManager & RelicManager on_after_hit, Drain, Recoil, Flinch, Secondary Status, Hazards, Pivot)
	# On sustained beam follow-up ticks (#2-#3), skip repeating once-per-cast recoil/status/relic/ability procs!
	var total_hit_dmg: int = total_dealt + total_sub_dealt
	var strip_secondaries: bool = bool(ab_before.get("strip_secondaries", false))
	var is_beam_followup: bool = _suppress_secondary_tick_procs
	var suppress_once_per_cast: bool = is_beam_followup or _suppress_attacker_once_per_cast
	if total_dealt > 0 and not is_beam_followup:
		AbilityManager.on_after_hit(self, target, move_data, total_dealt, { "skip_defender_procs": per_hit_defender_procs })
	if total_hit_dmg > 0 and not is_beam_followup:
		RelicManager.on_after_hit(self, target, move_data, total_hit_dmg, {
			"strip_secondaries": strip_secondaries,
			"direct_damage": total_dealt,
			"skip_attacker_relics": suppress_once_per_cast,
			"skip_defender_relics": per_hit_defender_procs,
		})

	if total_hit_dmg > 0 and state != State.FAINT and hp > 0 and not _suppress_attacker_once_per_cast:
		var charge_gain: float = 14.0 + (12.0 if any_crit else 0.0)
		add_primal_charge(charge_gain * (0.34 if is_beam_followup else 1.0))
	var drained: int = 0
	var recoil_taken: int = 0
	var trapped_target_now: bool = false
	if total_hit_dmg > 0:
		# Canon Pokémon rule: Drain moves (Giga Drain, Drain Punch, Oblivion Wing) ONLY heal from direct HP damage, never off a Substitute!
		if total_dealt > 0 and move_data.drain_percent > 0.0 and state != State.FAINT and hp > 0 and hp < max_hp:
			var drain_amt: int = maxi(1, int(round(float(total_dealt) * (move_data.drain_percent + float(AbilityManager.get_ability_data(ability).get("spring_drain", 0.0))))))
			var old_hp: int = hp
			hp = mini(max_hp, hp + drain_amt)
			drained = hp - old_hp
			if drained > 0:
				_sync_hp_to_party()
				hp_changed.emit(hp, max_hp)
				_emit_callout("+%d DRAIN!" % drained, Color(0.45, 0.96, 0.58), Vector2(0, -14))
				battle_vfx_cue.emit("heal_rise", Color(0.45, 0.96, 0.58), "grass")

		if move_data.recoil_percent > 0.0 and state != State.FAINT and hp > 0:
			var is_struggle := move_data.move_id == "struggle"
			if not suppress_once_per_cast and (is_struggle or (not has_ability("rock_head") and not has_ability("magic_guard"))):
				var recoil_base := max_hp if is_struggle else total_hit_dmg
				recoil_taken = maxi(1, int(round(float(recoil_base) * move_data.recoil_percent)))
				hp = maxi(0, hp - recoil_taken)
				_sync_hp_to_party()
				hp_changed.emit(hp, max_hp)
				_emit_callout("RECOIL -%d!" % recoil_taken, Color(0.98, 0.48, 0.35), Vector2(0, -14))
				battle_vfx_cue.emit("recoil_hit", Color(0.98, 0.48, 0.35), "fire")
				if hp <= 0:
					_handle_faint(null)
				else:
					try_trigger_held_berry()

		if total_dealt > 0 and not strip_secondaries and not is_beam_followup:
			_apply_move_secondary_status(move_data, target)
			if not _suppress_attacker_once_per_cast or not move_data.target_stat_changes.is_empty():
				_apply_move_stat_changes(move_data, target)
			if not turn_based_mode and move_data.flinch_duration > 0.0 and is_instance_valid(target) and target.hp > 0:
				var sg_fl_mult: float = AbilityManager.get_secondary_chance_multiplier(self)
				var fl_ch := clampf(move_data.flinch_chance * sg_fl_mult, 0.0, 1.0)
				if fl_ch >= 1.0 or randf() <= fl_ch:
					if target.apply_flinch(move_data.flinch_duration, self, move_data) and sg_fl_mult > 1.0:
						AbilityManager.emit_ability_proc(self, "serene_grace", "2x FLINCH")
			# Incinerate: burns away the target's held Berry on hit!
			if move_data.move_id == "incinerate" and is_instance_valid(target) and target.hp > 0:
				var tgt_held := target.get_held_item_id()
				var is_tgt_berry := (not tgt_held.is_empty()) and (GameState.is_berry_item(tgt_held) or bool(RelicManager.get_relic_data(tgt_held).get("is_berry", false)))
				if is_tgt_berry:
					target.consume_held_item()
					target._emit_callout("BERRY INCINERATED!", Color(1.0, 0.44, 0.18), Vector2(0, -16))
			# Thousand Arrows: grounds airborne / Flying / Levitate targets until they switch out (and slams down Fly!)
			if move_data.move_id == "thousand_arrows" and is_instance_valid(target) and target.hp > 0:
				var was_fly := target.is_untargetable() and target._untargetable_move_id == "fly"
				if was_fly:
					target._untargetable_timer = 0.0
					target._untargetable_move_id = ""
					target._pending_erupt_move = null
					target._pending_erupt_target = null
					target.modulate.a = 1.0
				if was_fly or not target.is_grounded():
					target._grounded_by_move = true
					target._magnet_rise_timer = 0.0
					target._emit_callout("GROUNDED!", Color(0.84, 0.68, 0.36), Vector2(0, -16))
		elif not strip_secondaries and not is_beam_followup:
			_apply_move_stat_changes(move_data, null)

		# Recoil-class self drops remain mandatory on Sheer Force moves.
		if strip_secondaries and not suppress_once_per_cast and hp > 0:
			for stat in move_data.self_stat_changes:
				var change := int(move_data.self_stat_changes[stat])
				if change < 0:
					modify_stat_stage(str(stat), change, true)

		if not is_beam_followup:
			var is_own_spin_clear := move_data.clears_own_hazards or (move_data.clears_hazards and move_data.category != MoveVFXData.Category.STATUS)
			if (not is_own_spin_clear) or (state != State.FAINT and hp > 0):
				_apply_move_hazard_effects(move_data)
			if move_data.grants_focus_energy and hp > 0:
				apply_focus_energy()
			if state != State.FAINT and hp > 0:
				if move_data.traps_target and total_dealt > 0 and is_instance_valid(target) and target.state != State.FAINT and target.hp > 0:
					trapped_target_now = target.apply_move_trap(self, move_data.display_name)
				if move_data.forces_target_switch and total_dealt > 0 and is_instance_valid(target) and target.state != State.FAINT and target.hp > 0:
					if target.has_ability("guard_dog") and not AbilityManager.move_ignores_defender_ability(self, move_data, target):
						target._emit_callout("GUARD DOG ANCHORED!", Color("#C89668"), Vector2(0, -16))
						AbilityManager.emit_ability_proc(target, "guard_dog", "BLOCKED SWITCH")
					else:
						target._emit_callout("BLOWN AWAY!", Color(0.84, 0.92, 1.0), Vector2(0, -16))
						forced_switch_requested.emit(target, move_data.move_id)
				if move_data.triggers_baton_pass:
					execute_baton_pass()
				elif move_data.triggers_pivot_switch:
					execute_pivot_switch(move_data)

	var out_res: Dictionary = {
		"ok": true,
		"damage": total_dealt,
		"sub_damage": total_sub_dealt,
		"hits": hits_landed,
		"effectiveness": eff,
		"crit": any_crit,
		"drained": drained,
		"recoil": recoil_taken,
		"trapped_target": trapped_target_now,
		"pivot_switch": move_data.triggers_pivot_switch and total_hit_dmg > 0 and state != State.FAINT and hp > 0,
	}
	move_executed.emit(move_data, target, out_res)
	return out_res


func _apply_move_stat_changes(move_data: MoveVFXData, target: ArenaBattler = null) -> bool:
	if move_data == null:
		return false
	if move_data.self_stat_changes.is_empty() and move_data.target_stat_changes.is_empty() and move_data.timed_target_debuff.is_empty():
		return false

	var sg_stat_mult: float = AbilityManager.get_secondary_chance_multiplier(self) if move_data.category != MoveVFXData.Category.STATUS else 1.0
	var chance := clampf(move_data.stat_change_chance * sg_stat_mult, 0.0, 1.0)
	if chance < 1.0 and randf() > chance:
		return false

	# 1. Self stat changes (e.g., Swords Dance, Dragon Dance, Flame Charge, Close Combat)
	if state != State.FAINT and hp > 0:
		for raw_key in move_data.self_stat_changes.keys():
			var key := str(raw_key).strip_edges().to_lower()
			var delta := int(move_data.self_stat_changes[raw_key])
			if delta != 0:
				modify_stat_stage(key, delta, true)

	# 2. Target stat changes (timed % debuffs like Growl/Tail Whip/Leer OR standard stage changes)
	var any_target_changed := false
	if is_instance_valid(target) and target.state != State.FAINT and target.hp > 0:
		var opponent_dropped_stat := false
		if not turn_based_mode and not move_data.timed_target_debuff.is_empty():
			var d_stat := str(move_data.timed_target_debuff.get("stat", "atk")).strip_edges().to_lower()
			var d_mult := float(move_data.timed_target_debuff.get("mult", 0.85))
			var d_dur := float(move_data.timed_target_debuff.get("duration", 8.0))
			if target.apply_timed_stat_debuff(d_stat, d_mult, d_dur, true, self, move_data):
				any_target_changed = true
				if target != self:
					opponent_dropped_stat = true
		else:
			var stage_changes_dict: Dictionary = move_data.target_stat_changes
			if turn_based_mode and stage_changes_dict.is_empty() and not move_data.timed_target_debuff.is_empty():
				var tb_stat := str(move_data.timed_target_debuff.get("stat", "atk")).strip_edges().to_lower()
				stage_changes_dict = { tb_stat: -1 }
			for raw_key in stage_changes_dict.keys():
				var key := str(raw_key).strip_edges().to_lower()
				var delta := int(stage_changes_dict[raw_key])
				if delta == 0:
					continue

				if delta < 0 and target.is_immune_to_stat_drop(key, self, move_data):
					target._emit_callout("STAT DROP BLOCKED!", Color(0.75, 0.85, 1.0), Vector2(0, -14))
					continue

				var applied := target.modify_stat_stage(key, delta, true)
				if applied != 0:
					any_target_changed = true
				if applied < 0 and target != self:
					opponent_dropped_stat = true

		if opponent_dropped_stat:
			if target.has_ability("defiant"):
				target.modify_stat_stage("atk", 2, true)
			elif target.has_ability("competitive"):
				target.modify_stat_stage("sp_atk", 2, true)
	return any_target_changed


func take_damage(
	raw_damage: int,
	category: int = MoveVFXData.Category.PHYSICAL,
	type_effectiveness: float = 1.0,
	attacker: ArenaBattler = null,
	move_data: MoveVFXData = null
) -> int:
	if hp <= 0 or raw_damage <= 0:
		return 0

	if is_swap_invulnerable():
		_emit_callout("PHASE GUARD!", Color(0.32, 0.96, 1.0), Vector2(0, -14))
		return 0

	# Psychic Terrain blocks priority moves against grounded targets (including Prankster / Gale Wings)
	if GameState.active_terrain == GameState.Terrain.PSYCHIC and is_grounded():
		if move_data and AbilityManager.get_effective_move_priority(attacker, move_data) > 0:
			_emit_callout("PSYCHIC TERRAIN BLOCK!", Color(0.95, 0.45, 0.85), Vector2(0, -10))
			return 0

	var was_full_hp: bool = (hp >= max_hp)
	var ignore_ability: bool = AbilityManager.move_ignores_defender_ability(attacker, move_data, self)
	var dmg_f: float = float(raw_damage)

	# Eviolite: 2/3 incoming Physical and Special damage (ignores Mold Breaker)
	if is_eviolite_active() and (category == MoveVFXData.Category.PHYSICAL or category == MoveVFXData.Category.SPECIAL):
		dmg_f *= (2.0 / 3.0)

	# Expedition Boss Shield (55% damage reduction until shattered by Super-Effective / Primal Awakening)
	var shield_break_bars: int = 0
	if boss_shield_active and boss_shield_bars > 0:
		dmg_f *= BOSS_SHIELD_DR_MULT
		if type_effectiveness > 1.0:
			shield_break_bars += 1
		if attacker != null and attacker.is_primal_awakened:
			shield_break_bars += 1

	# Assault Vest (Basalt Plate): 1.45x Sp.Def (only apply directly here if move_data == null; otherwise applied in _calculate_move_damage via RelicManager)
	if move_data == null and has_assault_vest() and category == MoveVFXData.Category.SPECIAL:
		dmg_f /= RelicManager.ASSAULT_VEST_SPDEF_MULT
	if move_data == null:
		var def_relic := RelicManager.get_relic_data(get_held_item_id())
		var inc_m := float(def_relic.get("incoming_dmg_mult", 1.0))
		if inc_m > 0.0 and not is_equal_approx(inc_m, 1.0):
			dmg_f *= inc_m

	var damage: int = maxi(1, int(round(dmg_f)))

	# Single-cast Endure continuity across sustained multi-tick beams:
	# If Sturdy / Focus Sash / Amber Stasis / Monarch's Band saved us on tick #1 of a beam, ticks #2-#3 of that same beam cannot bypass it!
	var beam_uid_now: int = attacker._active_beam_uid if is_instance_valid(attacker) else -1
	if beam_uid_now >= 0 and _beam_endured_uid == beam_uid_now and damage >= hp and hp >= 1:
		damage = hp - 1

	# Move-based Endure runs FIRST (canon Pokémon rule: never wastes Focus Sash, Monarch's Band, or Sturdy!)
	if is_enduring() and damage >= hp and hp >= 1:
		damage = hp - 1
		if beam_uid_now >= 0:
			_beam_endured_uid = beam_uid_now
		_spawn_callout("ENDURED!", Color(1.0, 0.84, 0.36))

	# Sturdy: blocked by Mold Breaker
	if not ignore_ability and has_ability("sturdy") and was_full_hp and damage >= hp and hp > 1:
		damage = hp - 1
		if beam_uid_now >= 0:
			_beam_endured_uid = beam_uid_now
		_spawn_callout("STURDY!", Color(0.84, 0.88, 0.96))
		AbilityManager.emit_ability_proc(self, "sturdy", "ENDURED")

	# Amber Stasis (1x per battle): Ambrix freezes lethal or sub-20% heavy impact in golden resin!
	if not ignore_ability and has_ability("amber_stasis"):
		var stasis_res := AbilityManager.on_lethal_stasis_check(self, attacker, damage, was_full_hp)
		if bool(stasis_res.get("triggered", false)):
			damage = int(stasis_res["damage"])
			if beam_uid_now >= 0:
				_beam_endured_uid = beam_uid_now

	# Focus Sash (via RelicManager): after Endure, Sturdy & Amber Stasis, ignores Mold Breaker
	var sash_res := RelicManager.on_lethal_check(self, damage, was_full_hp)
	if bool(sash_res.get("triggered", false)):
		damage = int(sash_res["damage"])
		if beam_uid_now >= 0:
			_beam_endured_uid = beam_uid_now

	# High-Bond Camp Loyalty Endure (strictly disabled inside competitive Battle Tower!)
	if is_player and damage >= hp and hp > 1 and CampBondingUI.can_trigger_loyalty_endure(friendship, _loyalty_endure_used, is_battle_tower_match):
		_loyalty_endure_used = true
		damage = hp - 1
		if beam_uid_now >= 0:
			_beam_endured_uid = beam_uid_now
		_spawn_callout("%s ENDURED OUT OF LOYALTY!" % display_name.to_upper(), Color(1.0, 0.62, 0.80))

	# Professor Birch-Style Tutorial Safety Net: never let a brand-new player black out!
	if is_player and tutorial_cannot_faint and damage >= hp and max_hp > 0:
		hp = max_hp
		_sync_hp_to_party()
		hp_changed.emit(hp, max_hp)
		_spawn_callout("PROF. QUICK-POTION!", Color("#FFE28A"))
		tutorial_safety_heal_triggered.emit(self)
		return 0

	# Drain, recoil, damage readouts and MVP credit all consume this return value.
	# Cap after survival effects but before berries, faint callbacks or a slot rebind.
	# Multi-head fights route the raw hit through the head controller separately.
	if not _suppress_faint_for_triple_boss:
		damage = mini(damage, hp)
	hp = maxi(0, hp - damage)
	_sync_hp_to_party()
	hp_changed.emit(hp, max_hp)
	if hp > 0 and shield_break_bars > 0:
		break_boss_shield_bars(shield_break_bars)
	if hp > 0 and damage > 0:
		var pct_taken: float = float(damage) / float(maxi(1, max_hp))
		var def_charge: float = 10.0 + clampf(pct_taken * 24.0, 0.0, 18.0)
		if is_instance_valid(attacker) and attacker._suppress_secondary_tick_procs:
			def_charge *= 0.34
		add_primal_charge(def_charge)
		# Heavy hit (>= 25% max HP) wakes a sleeping battler early in Real-Time mode only
		# (In Classic Turn-Based Mode, authentic Sleep lasts 1-3 turns and does NOT wake on normal damage!)
		if not turn_based_mode and status == StatusCondition.SLEEP and pct_taken >= 0.25:
			clear_status()
			_emit_callout("JOLTED AWAKE!", Color(0.65, 0.94, 1.0), Vector2(0, -16))
		# Fire-type hits / Scald / Steam Eruption (or heavy impacts >= 30% in Real-Time only) immediately thaw a frozen battler
		elif status == StatusCondition.FREEZE:
			var mv_thaw_id := move_data.move_id.strip_edges().to_lower() if move_data != null else ""
			var thaw_elem := (attacker.get_effective_move_type(move_data) if is_instance_valid(attacker) else move_data.element_type).strip_edges().to_lower() if move_data != null else ""
			var is_fire_hit := move_data != null and (thaw_elem == "fire" or mv_thaw_id in ["scald", "steam_eruption", "scorching_sands"])
			if is_fire_hit or (not turn_based_mode and pct_taken >= 0.30):
				clear_status()
				_emit_callout("THAWED BY FIRE!" if is_fire_hit else "ICE SHATTERED!", Color(1.0, 0.72, 0.36) if is_fire_hit else Color(0.70, 0.96, 1.0), Vector2(0, -16))

	# Weakness Policy: triggers after subtracting damage if hp > 0 and super-effective, BEFORE Knock Off
	if hp > 0 and type_effectiveness > 1.0:
		try_trigger_weakness_policy(type_effectiveness)

	# Knock Off / Bug Bite item interaction (after Weakness Policy; Plates, Mega Stones, Primal Orbs & Sticky Hold cannot be removed; Mold Breaker bypasses Sticky Hold!)
	if hp > 0 and move_data != null and move_data.removes_held_item and not held_item.is_empty():
		var is_berry_steal_mv: bool = move_data.move_id in ["bug_bite", "pluck"]
		if is_berry_steal_mv:
			var is_held_berry := GameState.is_berry_item(held_item) or bool(RelicManager.get_relic_data(held_item).get("is_berry", false))
			if is_held_berry:
				var eaten_berry: String = consume_held_item(false)
				_spawn_callout("ATE %s!" % eaten_berry.replace("_", " ").to_upper(), Color(0.72, 0.94, 0.42))
				if is_instance_valid(attacker) and attacker.hp > 0:
					var b_rel := RelicManager.get_relic_data(eaten_berry)
					var b_heal_r := float(b_rel.get("pinch_heal_ratio", 0.25))
					if b_heal_r > 0.0 and attacker.hp < attacker.max_hp:
						var ah := maxi(1, int(round(float(attacker.max_hp) * b_heal_r)))
						attacker.hp = mini(attacker.max_hp, attacker.hp + ah)
						attacker._sync_hp_to_party()
						attacker.hp_changed.emit(attacker.hp, attacker.max_hp)
						attacker._emit_callout("+%d %s!" % [ah, eaten_berry.replace("_", " ").to_upper()], Color(0.55, 0.96, 0.52), Vector2(0, -14))
		elif not is_item_knock_off_locked():
			if not ignore_ability and has_ability("sticky_hold"):
				_emit_callout("STICKY HOLD!", Color("#7ED46C"), Vector2(0, -16))
				AbilityManager.emit_ability_proc(self, "sticky_hold", "ITEM KEPT")
			else:
				var knocked: String = consume_held_item(true)
				_spawn_callout("KNOCKED OFF %s!" % knocked.replace("_", " ").to_upper(), Color(0.96, 0.52, 0.72))

	# Berserk (Galarian Moltres): dropping below 50% HP from >= 50% HP raises Sp. Atk +1!
	if hp > 0 and max_hp > 0 and has_ability("berserk"):
		var hp_frac := float(hp) / float(max_hp)
		if _berserk_armed and hp_frac < 0.50:
			_berserk_armed = false
			modify_stat_stage("sp_atk", 1, true)
			_emit_callout("BERSERK SPA +1!", Color("#E03A52"), Vector2(0, -16))
			AbilityManager.emit_ability_proc(self, "berserk", "SPA +1")
		elif hp_frac >= 0.50:
			_berserk_armed = true

	# Held Pinch Berries (Oran-Sap <=50%, Amber-Sitrus <=50%, Swift-Salac <35% HP)
	if hp > 0:
		try_trigger_held_berry()

	if hp <= 0 and not _suppress_faint_for_triple_boss:
		_handle_faint(attacker)

	return damage


func _calculate_move_damage(
	move_data: MoveVFXData,
	target: ArenaBattler,
	is_crit_or_eff: Variant = false,
	type_effectiveness: float = -1.0,
	ab_before: Dictionary = {}
) -> int:
	if move_data == null or move_data.category == MoveVFXData.Category.STATUS or move_data.power <= 0:
		return 0

	var is_crit: bool = false
	var eff: float = type_effectiveness
	if is_crit_or_eff is bool:
		is_crit = bool(is_crit_or_eff)
	else:
		eff = float(is_crit_or_eff)

	var eff_move_type: String = get_effective_move_type(move_data)
	if move_data.move_id == "struggle":
		eff = 1.0
	elif eff < 0.0:
		eff = get_type_effectiveness(eff_move_type, target, move_data.move_id) if target != null else 1.0
	if eff <= 0.0:
		return 0

	var ab_ctx: Dictionary = ab_before
	if ab_ctx.is_empty():
		ab_ctx = AbilityManager.on_before_hit(self, target, move_data, { "preview_only": true, "effectiveness": eff })
		if bool(ab_ctx.get("cancelled", false)):
			return 0

	var is_phys := move_data.category == MoveVFXData.Category.PHYSICAL
	# Photon Geyser & Light That Burns the Sky adaptively use whichever offensive stat (Atk vs Sp. Atk) is higher!
	if move_data.move_id == "photon_geyser" or move_data.move_id == "light_that_burns_the_sky":
		var p_stage := 0 if bool(ab_ctx.get("ignore_attacker_stages", false)) else int(stat_stages.get("atk", 0))
		var s_stage := 0 if bool(ab_ctx.get("ignore_attacker_stages", false)) else int(stat_stages.get("sp_atk", 0))
		if is_crit:
			p_stage = maxi(0, p_stage)
			s_stage = maxi(0, s_stage)
		var eff_p := float(atk) * get_stage_multiplier_from_value(p_stage)
		var eff_s := float(sp_atk) * get_stage_multiplier_from_value(s_stage)
		is_phys = eff_p > eff_s
	var atk_stat_key := "atk" if is_phys else "sp_atk"
	var def_stat_key := "def" if (is_phys or move_data.move_id in ["psyshock", "psystrike", "secret_sword"]) else "sp_def"

	var atk_stage := 0 if bool(ab_ctx.get("ignore_attacker_stages", false)) else int(stat_stages.get(atk_stat_key, 0))
	var ignores_def_stages := (move_data.move_id == "sacred_sword") or bool(ab_ctx.get("ignore_defender_stages", false))
	var def_stage := 0 if (target == null or ignores_def_stages) else int(target.stat_stages.get(def_stat_key, 0))

	if is_crit:
		atk_stage = maxi(0, atk_stage) # Ignore attacker's negative offensive stages
		def_stage = mini(0, def_stage) # Ignore defender's positive defensive stages

	var relic_ctx: Dictionary = RelicManager.on_before_hit(self, target, move_data, { "effectiveness": eff })

	var effective_atk: float = float(get(atk_stat_key)) * get_stage_multiplier_from_value(atk_stage)
	if not beast_boost_stat.is_empty() and atk_stat_key == beast_boost_stat and beast_boost_bonus > 0.0:
		effective_atk *= (1.0 + clampf(beast_boost_bonus, 0.0, 0.45))
	if protosynthesis_active and protosynthesis_stat == atk_stat_key:
		effective_atk *= 1.30
	effective_atk *= float(ab_ctx.get("atk_mult", 1.0)) * float(relic_ctx.get("atk_mult", 1.0))
	if is_pure_primal_awakened():
		effective_atk *= PRIMAL_STAT_MULT
	var effective_def: float = 50.0
	if target != null:
		effective_def = maxf(1.0, float(target.get(def_stat_key)) * target.get_stage_multiplier_from_value(def_stage))
		if not target.beast_boost_stat.is_empty() and def_stat_key == target.beast_boost_stat and target.beast_boost_bonus > 0.0:
			effective_def *= (1.0 + clampf(target.beast_boost_bonus, 0.0, 0.45))
		if target.protosynthesis_active and target.protosynthesis_stat == def_stat_key:
			effective_def *= 1.30
		if def_stat_key == "sp_def":
			effective_def *= float(relic_ctx.get("sp_def_mult", 1.0))
		# Weather defensive boosts: Sandstorm (+50% Rock Sp.Def) & Snowscape (+50% Ice Def)
		if GameState.active_weather == GameState.Weather.SANDSTORM and def_stat_key == "sp_def" and target.has_type("rock"):
			effective_def *= 1.5
		if GameState.active_weather == GameState.Weather.SNOW and def_stat_key == "def" and target.has_type("ice"):
			effective_def *= 1.5
		if target.is_pure_primal_awakened():
			effective_def *= PRIMAL_STAT_MULT
		if target.is_shadow:
			effective_def *= ExclusiveAnomaliesDB.SHADOW_DEFENSE_MULT # -10% Def/SpD from Shadow Aura

	var move_power: float = float(move_data.power) * float(ab_ctx.get("power_mult", 1.0))
	if move_data.move_id in ["eruption", "water_spout", "dragon_energy"] and max_hp > 0:
		move_power = maxf(1.0, move_power * clampf(float(hp) / float(max_hp), 0.01, 1.0))
	elif move_data.move_id == "crush_grip" and is_instance_valid(target) and target.max_hp > 0:
		move_power = maxf(1.0, move_power * clampf(float(target.hp) / float(target.max_hp), 0.01, 1.0))
	if move_data.move_id == "venoshock" and is_instance_valid(target) and (target.status == StatusCondition.POISON or target.status == StatusCondition.BADLY_POISONED):
		move_power *= 2.0
	elif move_data.move_id == "sap_scythe" and is_instance_valid(target) and (target.status != StatusCondition.NONE or int(target.stat_stages.get("spd", 0)) < 0):
		move_power *= 1.5
	elif move_data.move_id == "psyblade" and GameState.active_terrain == GameState.Terrain.ELECTRIC:
		move_power *= 1.5
	var untarget_mult: float = get_untargetable_damage_mult(move_data, target)
	if untarget_mult > 1.0:
		move_power *= untarget_mult

	var base_dmg: float = (((2.0 * float(maxi(1, level)) / 5.0 + 2.0) * move_power * (effective_atk / effective_def)) / 50.0) + 2.0

	var stab: float = 1.0
	var elem_lower: String = eff_move_type.strip_edges().to_lower()
	for t in types:
		if t.to_lower() == elem_lower:
			var stab_ov: float = float(ab_ctx.get("stab_override", -1.0))
			stab = stab_ov if stab_ov > 0.0 else 1.5
			break
	if stab <= 1.0 and bool(ab_ctx.get("grant_extra_stab", false)):
		stab = 1.5

	# Compress extreme postgame non-STAB/non-Eff/non-Crit bonus stacking above 2.5x so synergistic builds feel
	# strong without turning postgame bouts into uninteractive 1-shot rocket tag!
	var stacked_bonus_mult: float = float(ab_ctx.get("damage_mult", 1.0)) * float(relic_ctx.get("damage_mult", 1.0))
	if is_shadow:
		stacked_bonus_mult *= ExclusiveAnomaliesDB.SHADOW_OUTGOING_DAMAGE_MULT # +20% outgoing damage from Shadow Aura
	stacked_bonus_mult *= FieldEffectManager.get_move_damage_multiplier(move_data.move_id, eff_move_type)
	if stacked_bonus_mult > 2.5:
		stacked_bonus_mult = 2.5 + (stacked_bonus_mult - 2.5) * 0.55
	var dmg: float = base_dmg * stab * eff * stacked_bonus_mult

	# Tinted Lens (NVE hits deal neutral damage) & Collision Course / Electro Drift (4/3x Super-Effective bonus!)
	if eff < 1.0 and has_ability("tinted_lens"):
		dmg *= 2.0
	if eff > 1.0 and move_data.move_id in ["collision_course", "electro_drift"]:
		dmg *= (4.0 / 3.0)
	var attacker_ignores_def_ab := AbilityManager.move_ignores_defender_ability(self, move_data, target)
	if eff > 1.0 and target != null and not attacker_ignores_def_ab:
		var def_se_mult: float = float(AbilityManager.get_ability_data(target.ability).get("super_effective_dmg_mult", 1.0))
		if def_se_mult > 0.0 and def_se_mult < 1.0:
			dmg *= def_se_mult

	# Burn halves Physical damage in PB Ranked and Classic Turn-Based Mode (35% reduction in legacy mode) unless negated by Dragon's Cape or Guts
	if is_phys and status == StatusCondition.BURN and not has_ability("guts") and not RelicManager.ignores_burn_atk_drop(self):
		dmg *= 0.50 if (pb_ranked_rules_enabled or turn_based_mode) else 0.65

	# Knock Off: 1.5x damage if target holds a removable item (strictly Knock Off, NOT Bug Bite / Pluck!)
	if move_data.move_id == "knock_off" and move_data.removes_held_item and is_instance_valid(target) and not target.get_held_item_id().is_empty() and not target.is_item_knock_off_locked():
		dmg *= 1.5

	# Weakness Policy now grants authentic +2 Atk / +2 Sp. Atk stat stages on trigger (Hazeable & respects Unaware).

	# Team Screens (-33% damage; bypassed by Critical Hits and Infiltrator)
	if target != null and not is_crit and not bool(ab_ctx.get("bypass_screens", false)):
		var def_side: String = target.get_battle_side()
		var has_veil: bool = GameState.has_side_screen(def_side, "aurora_veil")
		if is_phys and (has_veil or GameState.has_side_screen(def_side, "reflect")):
			dmg *= (2.0 / 3.0)
		elif not is_phys and (has_veil or GameState.has_side_screen(def_side, "light_screen")):
			dmg *= (2.0 / 3.0)

	# Weather modifiers (with Hydro Steam 1.5x boost in Harsh Sunlight / Volcanic Heat!)
	var mv_id_lower := str(move_data.move_id).strip_edges().to_lower()
	match GameState.active_weather:
		GameState.Weather.SUN:
			if mv_id_lower == "hydro_steam":
				dmg *= 1.5
			elif elem_lower == "fire":
				dmg *= 1.5
			elif elem_lower == "water":
				dmg *= 0.5
		GameState.Weather.RAIN:
			if mv_id_lower in ["solar_beam", "solar_blade"]:
				dmg *= 0.5
			elif elem_lower == "water":
				dmg *= 1.5
			elif elem_lower == "fire":
				dmg *= 0.5
		GameState.Weather.SANDSTORM, GameState.Weather.SNOW:
			if mv_id_lower in ["solar_beam", "solar_blade"]:
				dmg *= 0.5
		GameState.Weather.NONE:
			match GameState.active_battle_overworld_weather:
				"volcanic_ashfall", "volcanic_heat":
					if mv_id_lower == "hydro_steam":
						dmg *= 1.5
					elif elem_lower == "fire" or elem_lower == "rock":
						dmg *= 1.15
				"tropical_rain":
					if elem_lower == "water":
						dmg *= 1.20
					elif elem_lower == "fire":
						dmg *= 0.85
				"amber_storm":
					if elem_lower == "electric" or elem_lower == "bug" or elem_lower == "dragon":
						dmg *= 1.15
			# Damp Amber Shard extends Tropical Rain effects for its holder even outside rain!
			if GameState.active_battle_overworld_weather != "tropical_rain":
				if elem_lower == "water" and RelicManager.has_damp_amber_shard(self):
					dmg *= 1.20
				elif elem_lower == "fire" and target != null and RelicManager.has_damp_amber_shard(target):
					dmg *= 0.85

	# Thunderclap: instant-cast priority lightning strike dealing 1.4x damage if interrupting an enemy mid-telegraph!
	if mv_id_lower == "thunderclap" and is_instance_valid(target) and target.is_winding_up_attack():
		dmg *= 1.4
		target._is_winding_up_attack = false
		target._windup_timer = 0.0
		_emit_callout("THUNDERCLAP INTERRUPT! 1.4x", Color("#FFE842"), Vector2(0, -18))

	# Magnet Rise: reduces incoming Ground damage by 50% (bypassed by Thousand Arrows or when grounded)!
	if target != null and target._magnet_rise_timer > 0.0 and not target._grounded_by_move and elem_lower == "ground" and mv_id_lower != "thousand_arrows":
		dmg *= 0.50

	var damage: int = maxi(1, int(round(dmg)))

	# Terrain damage modifiers (grounded battlers only)
	if move_data.power > 0 and GameState.active_terrain != GameState.Terrain.NONE:
		var attacker_grounded := is_grounded()
		var target_grounded := is_instance_valid(target) and target.is_grounded()
		var elem := eff_move_type.strip_edges().to_lower()

		match GameState.active_terrain:
			GameState.Terrain.ELECTRIC:
				if attacker_grounded and elem == "electric":
					damage = maxi(1, int(round(float(damage) * 1.3)))
			GameState.Terrain.GRASSY:
				if attacker_grounded and elem == "grass":
					damage = maxi(1, int(round(float(damage) * 1.3)))
				if mv_id_lower in ["earthquake", "bulldoze", "magnitude"]:
					damage = maxi(1, int(round(float(damage) * 0.5)))
			GameState.Terrain.PSYCHIC:
				if attacker_grounded and elem == "psychic":
					damage = maxi(1, int(round(float(damage) * 1.3)))
			GameState.Terrain.MISTY:
				if target_grounded and elem == "dragon":
					damage = maxi(1, int(round(float(damage) * 0.5)))

	if is_crit:
		var mult := SNIPER_CRIT_MULTIPLIER if has_ability("sniper") else CRIT_MULTIPLIER
		damage = maxi(1, int(round(float(damage) * mult)))

	# The arena's damage ramp and timed defenses apply only in Real-Time.
	if turn_based_mode:
		if not is_equal_approx(classic_move_multiplier, 1.0) and damage > 0:
			damage = maxi(1, roundi(damage * classic_move_multiplier))
	else:
		if pb_damage_multiplier > 1.001 or pb_damage_multiplier < 0.999:
			damage = maxi(1, int(round(float(damage) * pb_damage_multiplier)))
		if target != null and target.pb_perfect_parry_active:
			damage = 0
		elif target != null and target.pb_whiff_counter_active:
			damage = maxi(1, int(round(float(damage) * BalanceConfig.get_active().parry_whiff_counter_mult)))
		elif target != null and target.pb_guard_active and not move_data.bypasses_protect and not (move_data.is_contact and has_ability("unseen_fist")):
			damage = maxi(1, int(round(float(damage) * PB_GUARD_DAMAGE_MULT)))

	return damage


# ==============================================================================
# Weather Sandstorm Chip
# ==============================================================================

func is_immune_to_sandstorm() -> bool:
	var immune_to_sand := (
		has_type("rock")
		or has_type("ground")
		or has_type("steel")
		or has_ability("magic_guard")
		or has_ability("sand_rush")
		or has_ability("sand_force")
		or has_ability("overcoat")
	)
	return immune_to_sand


func residual_max_hp() -> int:
	if is_instance_valid(status_heads) and status_heads.is_active():
		return int(status_heads.get_active_head().max_hp)
	return max_hp


func apply_residual_damage(amount: int) -> int:
	if is_instance_valid(status_heads) and status_heads.is_active():
		var hit := status_heads.apply_damage_to_targeted_head(amount)
		hp = status_heads.get_total_hp()
		return int(hit.damage)
	var damage := clampi(amount, 0, hp)
	hp -= damage
	return damage


func _apply_sandstorm_tick() -> void:
	if hp <= 0 or is_immune_to_sandstorm():
		return
	apply_residual_damage(maxi(1, int(residual_max_hp() / 16)))
	_sync_hp_to_party()
	hp_changed.emit(hp, max_hp)
	_spawn_callout("SANDSTORM!", Color(0.88, 0.74, 0.44))
	if hp <= 0:
		_handle_faint(null)


func is_immune_to_hail() -> bool:
	return (
		has_type("ice")
		or has_ability("magic_guard")
		or has_ability("slush_rush")
		or has_ability("ice_body")
		or has_ability("overcoat")
	)


func _apply_hail_tick() -> void:
	if hp <= 0 or is_immune_to_hail():
		return
	apply_residual_damage(maxi(1, int(residual_max_hp() / 16)))
	_sync_hp_to_party()
	hp_changed.emit(hp, max_hp)
	_spawn_callout("HAIL!", Color(0.66, 0.92, 1.0))
	if hp <= 0:
		_handle_faint(null)


# ==============================================================================
# AI Move Scoring
# ==============================================================================

func _score_move(move_data: MoveVFXData, target: ArenaBattler) -> float:
	if move_data == null:
		return -999.0
	if is_move_blocked_by_assault_vest(move_data):
		return -999.0
	if is_taunted() and move_data.category == MoveVFXData.Category.STATUS:
		return -999.0
	if not can_use_move(move_data):
		return -999.0

	if is_instance_valid(target):
		if target.is_immune_to_move(move_data):
			return -999.0

	var eff_move_type: String = get_effective_move_type(move_data)
	var type_eff: float = get_type_effectiveness(eff_move_type, target, move_data.move_id) if target != null else 1.0
	var est_raw_dmg: int = _calculate_move_damage(move_data, target, false, type_eff) if target != null else 0
	var score: float = float(est_raw_dmg) if move_data.category != MoveVFXData.Category.STATUS else 22.0

	if target != null:
		if target.has_substitute() and target.does_move_bypass_substitute(move_data, self):
			score += 22.0 # Bypass the decoy and hit the real battler directly

		if move_data.max_hits > 1 and target.has_substitute():
			score += 20.0 # Break SubstituteDecoy and bleed remaining hits onto the real battler

		# Knock Off / removes_held_item: value higher against item holders (especially Eviolite / Assault Vest)
		if move_data.removes_held_item and not target.get_held_item_id().is_empty():
			if target.is_eviolite_active():
				score += 32.0
			elif target.has_assault_vest():
				score += 28.0
			else:
				score += 18.0

		# Focus Sash at full HP: boost multi-hit and status chip
		if target.has_focus_sash() and target.hp >= target.max_hp:
			if move_data.is_multi_hit or move_data.hit_count > 1 or move_data.max_hits > 1:
				score += 28.0
			if move_data.inflicts_status != StatusCondition.NONE or not move_data.status_effect.is_empty():
				score += 18.0

		# Weakness Policy target: penalize non-lethal super-effective hits
		if target.has_weakness_policy() and type_eff > 1.0 and move_data.category != MoveVFXData.Category.STATUS:
			var est_after_def: int = _estimate_target_damage(est_raw_dmg, move_data.category, target)
			if est_after_def < target.hp:
				score -= 42.0

		# Assault Vest target: boost Physical, penalize Special
		if target.has_assault_vest():
			if move_data.category == MoveVFXData.Category.PHYSICAL:
				score += 18.0
			elif move_data.category == MoveVFXData.Category.SPECIAL:
				score -= 16.0

	# Weather & Terrain setter anti-spam checks
	if move_data.sets_weather != GameState.Weather.NONE:
		if GameState.active_weather == move_data.sets_weather:
			return -999.0
		score += 24.0

	if move_data.sets_terrain != GameState.Terrain.NONE:
		if GameState.active_terrain == move_data.sets_terrain:
			return -999.0
		score += 24.0

	# Weather scoring adjustments
	if move_data.category != MoveVFXData.Category.STATUS:
		var elem_lower: String = eff_move_type.strip_edges().to_lower()
		match GameState.active_weather:
			GameState.Weather.SUN:
				if elem_lower == "fire":
					score += 18.0
				elif elem_lower == "water":
					score -= 15.0
			GameState.Weather.RAIN:
				if elem_lower == "water":
					score += 18.0
				elif elem_lower == "fire":
					score -= 15.0

	# Terrain scoring adjustments
	var move_status: int = _resolve_move_status_code(move_data)
	if GameState.active_terrain != GameState.Terrain.NONE:
		var elem := eff_move_type.strip_edges().to_lower()
		var target_grounded := is_instance_valid(target) and target.is_grounded()

		if is_grounded() and move_data.power > 0:
			if (
				(GameState.active_terrain == GameState.Terrain.ELECTRIC and elem == "electric")
				or (GameState.active_terrain == GameState.Terrain.GRASSY and elem == "grass")
				or (GameState.active_terrain == GameState.Terrain.PSYCHIC and elem == "psychic")
			):
				score += 18.0

		if target_grounded:
			if GameState.active_terrain == GameState.Terrain.PSYCHIC and move_data.priority > 0:
				return -999.0
			if GameState.active_terrain == GameState.Terrain.MISTY:
				if move_data.power <= 0 and move_status != StatusCondition.NONE:
					return -999.0
				elif elem == "dragon" and move_data.power > 0:
					score -= 18.0
			if GameState.active_terrain == GameState.Terrain.ELECTRIC and move_status == StatusCondition.SLEEP:
				return -999.0

	# Pure status-infliction move checks (don't spam on already-statused or immune targets)
	if move_data.category == MoveVFXData.Category.STATUS and move_status != StatusCondition.NONE and is_instance_valid(target):
		if target.status != StatusCondition.NONE:
			return -999.0
		if move_data.move_id == "thunder_wave" and target.has_type("ground"):
			return -999.0
		if (move_status == StatusCondition.POISON or move_status == StatusCondition.BADLY_POISONED) and (target.has_type("poison") or target.has_type("steel")):
			return -999.0
		if move_status == StatusCondition.BURN and target.has_type("fire"):
			return -999.0
		if move_status == StatusCondition.PARALYSIS and target.has_type("electric"):
			return -999.0
		if move_status == StatusCondition.FREEZE and target.has_type("ice"):
			return -999.0
		score += 22.0

	# Entry Hazard scoring adjustments
	var own_side := get_battle_side()
	var opp_side := get_opposing_side()
	var opp_h := GameState.get_side_hazards(opp_side)

	if move_data.sets_hazard == "stealth_rock":
		score += 34.0 if not bool(opp_h["stealth_rock"]) else -999.0
	elif move_data.sets_hazard == "spikes":
		score += 24.0 if int(opp_h["spikes"]) < GameState.MAX_SPIKES_LAYERS else -999.0
	elif move_data.sets_hazard == "toxic_spikes":
		score += 22.0 if int(opp_h["toxic_spikes"]) < GameState.MAX_TOXIC_SPIKES_LAYERS else -999.0
	elif move_data.sets_hazard == "sticky_web":
		score += 28.0 if not bool(opp_h.get("sticky_web", false)) else -999.0

	# Conditional Priority (Fake Out / Sucker Punch) & Screens / Field Control AI scoring
	if move_data.requires_fresh_switch_in_sec > 0.0:
		if _time_since_switch_in > move_data.requires_fresh_switch_in_sec:
			return -999.0
		score += 26.0
	if move_data.requires_target_winding_up:
		if not is_instance_valid(target) or not target.is_winding_up_attack():
			return -999.0
		score += 32.0
	if not move_data.sets_screen.is_empty():
		if move_data.sets_screen == "aurora_veil" and GameState.active_weather != GameState.Weather.SNOW:
			return -999.0
		if GameState.has_side_screen(own_side, move_data.sets_screen):
			return -999.0
		score += 26.0
	if move_data.toggles_trick_room:
		var wants_tr := is_instance_valid(target) and spd < target.spd
		if wants_tr == GameState.is_trick_room_active():
			return -999.0
		score += 24.0
	if move_data.applies_encore_duration > 0.0:
		if not is_instance_valid(target) or target._last_used_move_id.is_empty() or target.is_encored():
			return -999.0
		score += 18.0
	if move_data.destiny_bond_duration > 0.0:
		if float(hp) / float(maxi(1, max_hp)) > 0.35 or is_destiny_bond_active():
			return -999.0
		score += 34.0
	if move_data.cures_party_status:
		if status == StatusCondition.NONE:
			return -999.0
		score += 28.0

	var clears_all: bool = move_data.clears_all_hazards or (move_data.clears_hazards and not move_data.clears_own_hazards and move_data.category == MoveVFXData.Category.STATUS)
	var clears_own: bool = move_data.clears_own_hazards or (move_data.clears_hazards and not clears_all)

	if clears_own and GameState.has_any_hazards(own_side):
		score += 30.0
	elif clears_all:
		if GameState.has_any_hazards(own_side):
			score += 26.0
		elif GameState.has_any_hazards(opp_side):
			score -= 25.0 # Don't Defog away your own hazards on the opponent's side
		elif move_data.category == MoveVFXData.Category.STATUS:
			return -999.0 # Don't waste Defog on a clean field

	# Recovery (Recover, Roost, Synthesis) & Drain scoring
	var hp_ratio: float = float(hp) / float(maxi(1, max_hp))
	if move_data.heal_percent > 0.0:
		if hp_ratio >= 0.90:
			return -999.0
		elif hp_ratio < 0.50:
			score += 60.0 * (get_effective_heal_percent(move_data) / 0.50)
		else:
			score += 8.0
	if move_data.drain_percent > 0.0 and hp_ratio < 0.70:
		score += 12.0

	# Setup / Stat Stage & Focus Energy & Baton Pass / Pivot AI scoring
	if move_data.category == MoveVFXData.Category.STATUS:
		# Self-boosting setup moves (Swords Dance, Dragon Dance, Shell Smash, etc.)
		if not move_data.self_stat_changes.is_empty():
			var useful_boosts := 0
			for raw_key in move_data.self_stat_changes.keys():
				var key := str(raw_key).strip_edges().to_lower()
				var delta := int(move_data.self_stat_changes[raw_key])
				if delta > 0 and int(stat_stages.get(key, 0)) < MAX_STAT_STAGE:
					useful_boosts += delta

			if useful_boosts <= 0:
				return -999.0 # Already maxed out

			score += (14.0 * float(useful_boosts)) if hp_ratio >= 0.55 else 4.0

		# Target-debuffing moves (Growl, Screech, Fake Tears, Parting Shot, etc.)
		if not move_data.target_stat_changes.is_empty() and is_instance_valid(target):
			var useful_drops := 0
			for raw_key in move_data.target_stat_changes.keys():
				var key := str(raw_key).strip_edges().to_lower()
				var delta := int(move_data.target_stat_changes[raw_key])
				if delta < 0 and not target.is_immune_to_stat_drop(key) and int(target.stat_stages.get(key, 0)) > MIN_STAT_STAGE:
					useful_drops += absi(delta)

			if useful_drops <= 0:
				return -999.0

			if target.has_ability("defiant") or target.has_ability("competitive"):
				return -999.0 # Never hand out free +2 boosts

			score += 10.0 * float(useful_drops)

	if move_data.grants_focus_energy:
		if _focus_energy_active:
			return -999.0
		var base_bonus := 24.0 if has_ability("sniper") else 16.0
		score += base_bonus if hp_ratio >= 0.55 else 4.0

	if move_data.grants_protect:
		if is_protected():
			return -999.0

		var chance := get_protect_success_chance()
		if chance < 0.5:
			return -999.0 # Avoid low-odds consecutive Protect spam

		var stall_value := 6.0
		if get_held_item_id() == "leftovers" or (GameState.active_terrain == GameState.Terrain.GRASSY and is_grounded()):
			stall_value += 10.0
		if is_instance_valid(target):
			if target.status in [StatusCondition.BURN, StatusCondition.POISON, StatusCondition.BADLY_POISONED]:
				stall_value += 12.0
			if target.get_perish_count() > 0:
				stall_value += 16.0

		score += stall_value * chance

	if move_data.creates_substitute:
		if not can_create_substitute():
			return -999.0
		score += 24.0 if hp_ratio >= 0.65 else 12.0
		if get_held_item_id() == "leftovers" or (GameState.active_terrain == GameState.Terrain.GRASSY and is_grounded()):
			score += 8.0

	if move_data.traps_target:
		if not is_instance_valid(target) or not target.can_manually_switch() or target.is_immune_to_trapping():
			return -999.0
		score += 18.0

	if move_data.applies_perish_song:
		if not is_instance_valid(target) or target.get_perish_count() > 0 or target.is_immune_to_perish_song():
			return -999.0
		if not can_manually_switch():
			return -999.0 # Don't trap yourself into fainting
		score += 34.0 if not target.can_manually_switch() else 12.0

	if move_data.applies_taunt:
		if not is_instance_valid(target) or target.is_taunted() or target.has_ability("oblivious"):
			return -999.0
		score += 18.0

	if move_data.resets_all_stat_stages:
		var opp_boosts := 0
		var self_boosts := 0
		for key in STAT_STAGE_KEYS:
			opp_boosts += maxi(0, int(target.stat_stages.get(key, 0))) if is_instance_valid(target) else 0
			self_boosts += maxi(0, int(stat_stages.get(key, 0)))
		if opp_boosts < 2 or self_boosts >= opp_boosts:
			return -999.0
		score += 16.0 + float(opp_boosts) * 6.0

	var is_trapped_now := not can_manually_switch()

	if move_data.triggers_baton_pass:
		var net_stages := 0
		for key in STAT_STAGE_KEYS:
			net_stages += int(stat_stages.get(key, 0))

		var has_value := net_stages >= 2 or _focus_energy_active or has_substitute() or is_trapped_now
		if not has_value:
			return -999.0

		if net_stages >= 2 or _focus_energy_active or has_substitute():
			score += 18.0 + float(maxi(0, net_stages)) * 6.0
			if _focus_energy_active:
				score += 12.0
			if has_substitute():
				score += 10.0
			if hp_ratio <= 0.45:
				score += 20.0 # Pass boosts before fainting

	if move_data.triggers_pivot_switch:
		var net_stages := 0
		for key in STAT_STAGE_KEYS:
			net_stages += int(stat_stages.get(key, 0))

		if net_stages >= 2 or _focus_energy_active:
			score -= 18.0 # Don't throw away active setup boosts
		else:
			score += 14.0 if hp_ratio <= 0.45 else 6.0

	if is_trapped_now:
		if move_data.triggers_pivot_switch:
			score += 18.0 # Escape Arena Trap / Shadow Tag while dealing damage or debuffing
		elif move_data.triggers_baton_pass:
			score += 14.0 # Escape trap even without large stat boosts

	# Epoch Council / Boss AI Profile Specializations
	match ai_profile.strip_edges().to_lower():
		"kaelen_rush_multihit":
			if move_data.max_hits > 1:
				score += 18.0
			if move_data.priority > 0:
				score += 14.0
			if move_data.crit_stage_bonus > 0 or move_data.grants_focus_energy:
				score += 10.0
		"lyra_decoy_perish":
			if move_data.creates_substitute or move_data.applies_perish_song:
				score += 22.0
			if move_data.grants_protect or move_data.traps_target:
				score += 16.0
		"vance_pivot_sound":
			if move_data.triggers_pivot_switch:
				score += 20.0
			if move_data.is_sound_based or move_data.bypasses_substitute:
				score += 18.0
		"petra_haze_baton":
			if move_data.resets_all_stat_stages:
				score += 22.0
			if move_data.triggers_baton_pass:
				score += 20.0
			if not move_data.self_stat_changes.is_empty():
				score += 12.0

	return score


func choose_best_move(target: ArenaBattler) -> MoveVFXData:
	if should_use_struggle():
		var strg := get_struggle_move()
		if strg != null and can_use_move(strg):
			return strg
	var best_move: MoveVFXData = null
	var best_score: float = -1e9
	for mv in moves:
		var s: float = _score_move(mv, target)
		if s > best_score:
			best_score = s
			best_move = mv
	if best_move == null or best_score <= -500.0:
		var strg_fallback := get_struggle_move()
		if strg_fallback != null and should_use_struggle() and can_use_move(strg_fallback):
			return strg_fallback
	return best_move


func _estimate_target_damage(raw_damage: int, category: int, target: ArenaBattler) -> int:
	if target == null or raw_damage <= 0:
		return 0
	var dmg_f: float = float(raw_damage)
	if target.is_eviolite_active() and (category == MoveVFXData.Category.PHYSICAL or category == MoveVFXData.Category.SPECIAL):
		dmg_f *= (2.0 / 3.0)
	if target.has_assault_vest() and category == MoveVFXData.Category.SPECIAL:
		dmg_f *= (2.0 / 3.0)
	var dmg: int = maxi(1, int(round(dmg_f)))
	var ignore_ability: bool = (ability.to_lower() == "mold breaker")
	if not ignore_ability and target.ability.to_lower() == "sturdy" and target.hp >= target.max_hp and dmg >= target.hp and target.hp > 1:
		dmg = target.hp - 1
	return dmg


# ==============================================================================
# Type Effectiveness & Visual Feedback Helpers
# ==============================================================================

func _load_type_chart() -> void:
	if not _type_chart.is_empty():
		return
	if FileAccess.file_exists("res://data/types.json"):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/types.json"))
		if parsed is Dictionary and parsed.get("chart") is Dictionary:
			var raw_chart: Dictionary = parsed["chart"]
			for atk_type in raw_chart.keys():
				var row_raw = raw_chart[atk_type]
				if row_raw is Dictionary:
					var lower_row: Dictionary = {}
					for def_type in row_raw.keys():
						lower_row[str(def_type).to_lower()] = float(row_raw[def_type])
					_type_chart[str(atk_type).to_lower()] = lower_row
			return
	_type_chart = DEFAULT_TYPE_CHART.duplicate(true)


func has_stab(move_type: String) -> bool:
	var elem_lower: String = move_type.strip_edges().to_lower()
	if elem_lower.is_empty():
		return false
	for t in types:
		if str(t).strip_edges().to_lower() == elem_lower:
			return true
	return false


func get_type_effectiveness(move_type: String, defender_or_types: Variant, move_id: String = "") -> float:
	if _type_chart.is_empty():
		_load_type_chart()
	var defender_types: Array = []
	var def_b: ArenaBattler = null
	if defender_or_types is ArenaBattler:
		def_b = defender_or_types as ArenaBattler
		defender_types = def_b.types
	elif defender_or_types is Array:
		defender_types = defender_or_types
	var move_key := move_type.strip_edges().to_lower()
	var mid_key := move_id.strip_edges().to_lower()
	var row: Dictionary = _type_chart.get(move_key, {})
	var mult: float = 1.0
	var seen_types: Dictionary = {}
	var scrappy_active := has_ability("scrappy") and (move_key == "normal" or move_key == "fighting")
	var corrosion_active := has_ability("corrosion") and move_key == "poison"
	var grounds_flying := move_key == "ground" and (mid_key == "thousand_arrows" or (def_b != null and def_b._grounded_by_move))
	var delta_stream_on := (
		AbilityManager.is_extreme_weather_active(self, "delta_stream")
		or (def_b != null and AbilityManager.is_extreme_weather_active(def_b, "delta_stream"))
	)
	for dt in defender_types:
		var dt_key := str(dt).strip_edges().to_lower()
		if dt_key.is_empty() or seen_types.has(dt_key):
			continue
		seen_types[dt_key] = true
		var type_m: float = float(row.get(dt_key, 1.0))
		if scrappy_active and dt_key == "ghost" and type_m == 0.0:
			type_m = 1.0
		if corrosion_active and dt_key == "steel" and type_m == 0.0:
			type_m = 1.0
		if grounds_flying and dt_key == "flying" and type_m == 0.0:
			type_m = 1.0
		if delta_stream_on and dt_key == "flying" and type_m > 1.0:
			type_m = 1.0
		mult *= type_m
	if def_b != null:
		if not def_b.anomaly_variant.is_empty():
			mult = AnomalyVariantDB.modify_type_effectiveness(def_b.anomaly_variant, move_type, mult)
	return mult


func show_callout(text: String, color: Color = Color.WHITE) -> void:
	_emit_callout(text, color)


func _emit_callout(text: String, color: Color, offset: Vector2 = Vector2(0, -12)) -> void:
	if text_fx != null and text_fx.has_method("spawn_callout"):
		callout_triggered.emit(text, color)
		text_fx.spawn_callout(global_position + offset, text, color)
		return
	_spawn_callout(text, color)


func _spawn_callout(text: String, color: Color) -> void:
	callout_triggered.emit(text, color)
	if not is_inside_tree():
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(-60, -34)
	lbl.custom_minimum_size = Vector2(120, 0)
	lbl.z_index = 40
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.07))
	lbl.add_theme_constant_override("outline_size", 2)
	if callout_font != null:
		lbl.add_theme_font_override("font", callout_font)
	add_child(lbl)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(lbl, "position:y", lbl.position.y - 22.0, 0.95)
	tween.tween_property(lbl, "modulate:a", 0.0, 0.95)
	tween.chain().tween_callback(lbl.queue_free)


func _flash_tint(flash_col: Color) -> void:
	if not is_inside_tree() or is_untargetable():
		return
	if _flash_tween != null and _flash_tween.is_running():
		_flash_tween.kill()
	modulate = flash_col
	_flash_tween = create_tween()
	_flash_tween.tween_property(self, "modulate", Color(1.06, 1.02, 0.90, 1.0) if is_shiny else Color.WHITE, 0.28)


func _play_modulate_pulse(flash_col: Color, peak_dur: float = 0.08, settle_dur: float = 0.18) -> void:
	if not is_inside_tree() or is_untargetable():
		return
	if is_instance_valid(_flash_tween) and _flash_tween.is_running():
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_property(self, "modulate", flash_col, peak_dur)
	_flash_tween.tween_property(self, "modulate", Color(1.06, 1.02, 0.90, 1.0) if is_shiny else Color.WHITE, settle_dur)


# ==============================================================================
# Inner VFX: ProtectShieldRing
# ==============================================================================

class ProtectShieldRing extends Node2D:
	var radius: float = 26.0
	var _active: bool = false
	var _pulse_time: float = 0.0
	var _flash_alpha: float = 0.0
	var _fade_tween: Tween = null

	func _ready() -> void:
		visible = false
		modulate.a = 0.0
		scale = Vector2(0.75, 0.75)

	func set_active(active: bool) -> void:
		_active = active
		if is_instance_valid(_fade_tween):
			_fade_tween.kill()

		if not is_inside_tree():
			visible = active
			modulate.a = 1.0 if active else 0.0
			scale = Vector2.ONE if active else Vector2(0.75, 0.75)
			return

		if active:
			visible = true
			_pulse_time = 0.0
			_fade_tween = create_tween().set_parallel(true)
			_fade_tween.tween_property(self, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_SINE)
			_fade_tween.tween_property(self, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			_fade_tween = create_tween().set_parallel(true)
			_fade_tween.tween_property(self, "modulate:a", 0.0, 0.18).set_trans(Tween.TRANS_SINE)
			_fade_tween.tween_property(self, "scale", Vector2(1.15, 1.15), 0.18).set_trans(Tween.TRANS_SINE)
			_fade_tween.chain().tween_callback(func() -> void:
				if not _active:
					visible = false
			)
		queue_redraw()

	func flash_block() -> void:
		_flash_alpha = 0.65
		scale = Vector2(1.14, 1.14)
		if is_inside_tree():
			var t := create_tween()
			t.tween_property(self, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_SINE)
		queue_redraw()

	func _process(delta: float) -> void:
		if not visible:
			return
		_pulse_time += delta * 6.0
		if _flash_alpha > 0.0:
			_flash_alpha = maxf(0.0, _flash_alpha - delta * 3.5)
		queue_redraw()

	func _draw() -> void:
		var pulse := 1.0 + sin(_pulse_time) * 0.04
		var r := radius * pulse

		# Translucent cyan interior
		var fill_color := Color(0.28, 0.90, 0.98, 0.18 + _flash_alpha * 0.45)
		draw_circle(Vector2.ZERO, r, fill_color)

		# Outer glowing cyan rim
		var outer_rim := Color(0.45, 0.98, 1.0, 0.85)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 36, outer_rim, 2.0, false)

		# Subtle inner highlight ring
		var inner_rim := Color(0.82, 1.0, 1.0, 0.40 + _flash_alpha * 0.5)
		draw_arc(Vector2.ZERO, r - 3.0, 0.0, TAU, 36, inner_rim, 1.0, false)


# ==============================================================================
# Inner VFX: SoundwaveRingVFX
# ==============================================================================

class SoundwaveRingVFX extends Node2D:
	const RING_COUNT: int = 3
	const RING_STAGGER: float = 0.08
	const RING_DURATION: float = 0.42
	const START_RADIUS: float = 12.0

	var _color: Color = Color(0.55, 0.88, 1.0)
	var _end_radius: float = 110.0
	var _elapsed: float = 0.0
	var _total_duration: float = 0.0

	func start(base_color: Color, max_radius: float = 110.0) -> void:
		_color = base_color
		_end_radius = max_radius
		_elapsed = 0.0
		_total_duration = RING_DURATION + float(RING_COUNT - 1) * RING_STAGGER
		queue_redraw()

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= _total_duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		for i in range(RING_COUNT):
			var local_t := (_elapsed - float(i) * RING_STAGGER) / RING_DURATION
			if local_t < 0.0 or local_t > 1.0:
				continue

			# Ease-out expansion for a snappy sonic burst
			var eased := 1.0 - pow(1.0 - local_t, 2.0)
			var radius := lerpf(START_RADIUS, _end_radius, eased)
			var alpha := (1.0 - local_t) * 0.85
			var width := lerpf(3.5, 1.0, local_t)

			# Faint translucent sonic wash on the leading ring
			if i == 0:
				var fill_col := Color(_color.r, _color.g, _color.b, alpha * 0.14)
				draw_circle(Vector2.ZERO, radius, fill_col)

			# Primary colored wave ring
			var outer_col := Color(_color.r, _color.g, _color.b, alpha)
			draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, outer_col, width, false)

			# Crisp inner white-tinted highlight
			var inner_col := Color(
				minf(1.0, _color.r + 0.35),
				minf(1.0, _color.g + 0.35),
				minf(1.0, _color.b + 0.35),
				alpha * 0.55
			)
			draw_arc(Vector2.ZERO, maxf(2.0, radius - 3.0), 0.0, TAU, 40, inner_col, 1.0, false)

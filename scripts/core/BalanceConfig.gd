class_name BalanceConfig
extends Resource

## Centralized Playtest Balance & Feel-Tuning Config (res://scripts/core/BalanceConfig.gd)
## Stored as editable resource at res://data/balance_config.tres.
## Controls XP & Level Curves, Catch-Rate & Apricorn Ball tuning, Real-Time Defensive
## Guardrails (GRD / DDG), and DialogueBox snappy cadence in one Inspector-editable asset.

const DEFAULT_PATH: String = "res://data/balance_config.tres"

# Canonical Section 2B Wild Alpha Encounter Constants
const WILD_ALPHA_BASE_CHANCE: float = 0.015
const WILD_ALPHA_POST_CREST_CHANCE: float = 0.025
const MAX_ACTIVE_WILD_ALPHAS_PER_ZONE: int = 1
const WILD_ALPHA_RESPAWN_COOLDOWN_SEC: float = 180.0
const STATIC_ALPHA_RESPAWN_DAYS: int = 2
const MIN_MOVE_COOLDOWN_SEC: float = 0.85

const ACT1_STARTER_ROUTES: PackedStringArray = [
	"fernhollow", "route_1", "cycad_trail", "basalt_haven",
	"ochrebasin", "ochre_basin", "amber_marsh",
	"starter_meadow", "amber_clearing", "amber_spine_pass",
]

const ZONE_REGIONAL_WARDEN_TRIALS: Dictionary = {
	"fernhollow": "trial_01_taro",
	"route_1": "trial_01_taro",
	"cycad_trail": "trial_01_taro",
	"basalt_haven": "trial_01_taro",
	"ochrebasin": "trial_01_taro",
	"ochre_basin": "trial_01_taro",
	"sparkcrag": "trial_02_mirei",
	"sparkcrag_city": "trial_02_mirei",
	"route_2": "trial_02_mirei",
	"ashcradle": "trial_03_garrick",
	"caldera_flats": "trial_03_garrick",
	"route_3": "trial_03_garrick",
	"bogstilt": "trial_04_soren",
	"amber_marsh": "trial_04_soren",
	"route_4": "trial_04_soren",
	"tideglass_cove": "trial_05_yara",
	"tideglass": "trial_05_yara",
	"route_5": "trial_05_yara",
	"frosthearth": "trial_06_cael",
	"route_6": "trial_06_cael",
	"cycad_spire": "trial_07_orin",
	"fernwood_canopy": "trial_07_orin",
	"route_7": "trial_07_orin",
	"drakeperch": "trial_08_draka",
	"rimwatch_camp": "trial_08_draka",
	"worldhearth": "trial_08_draka",
	"the_worldhearth": "trial_08_draka",
	"kpg_central_spire": "trial_08_draka",
	"storm_glass_lattice": "trial_08_draka",
}

static var _cached_active: BalanceConfig = null

@export_group("XP & Level Curve")
@export var base_xp_scale: float = 2.40
@export var xp_level_exponent: float = 1.71
@export var wild_xp_multiplier: float = 1.05
@export var trainer_xp_multiplier: float = 1.54
@export var warden_xp_multiplier: float = 1.75
@export var legendary_xp_multiplier: float = 1.80
@export var superboss_xp_multiplier: float = 1.85
@export_range(0.0, 1.0, 0.05) var bench_exp_share_ratio: float = 0.50
@export var level_diff_scale_exponent: float = 1.35
@export var level_diff_min_mult: float = 0.45
@export var level_diff_max_mult: float = 1.65
@export var act1_level_band: Vector2i = Vector2i(12, 25)
@export var act2_level_band: Vector2i = Vector2i(28, 48)
@export var act3_level_band: Vector2i = Vector2i(52, 72)
@export var postgame_level_band: Vector2i = Vector2i(76, 88)

@export_group("Catch-Rate & Apricorn Orbs")
@export_range(0.10, 1.0, 0.01) var catch_low_hp_base: float = 0.90
@export_range(0.05, 0.90, 0.01) var catch_full_hp_base: float = 0.30
@export_range(0.01, 0.30, 0.01) var catch_min_floor: float = 0.10
@export_range(0.01, 0.25, 0.01) var catch_beast_offtarget_floor: float = 0.08
@export_range(0.50, 0.99, 0.01) var catch_max_non_master: float = 0.99
@export var status_sleep_freeze_mult: float = 2.0
@export var status_para_burn_poison_mult: float = 1.5
@export var back_strike_catch_mult: float = 1.5
@export_range(0.10, 1.0, 0.01) var legendary_catch_factor: float = 0.30
@export_range(0.20, 1.0, 0.01) var high_bst_catch_factor: float = 0.62
@export_range(0.40, 1.0, 0.01) var mid_bst_catch_factor: float = 0.84
@export var dusk_ball_mult: float = 3.0
@export var heavy_ball_tier3_mult: float = 4.0
@export var heavy_ball_tier2_mult: float = 3.0
@export var heavy_ball_tier1_mult: float = 2.0
@export var fast_ball_mult: float = 4.0
@export var relic_anomaly_ball_mult: float = 5.0
@export var master_ball_guaranteed: bool = true

@export_group("Combat Feel & Defensive Tuning")
@export var min_move_cooldown_sec: float = MIN_MOVE_COOLDOWN_SEC
@export var perfect_parry_window_sec: float = 0.18
@export var parry_whiff_recovery_sec: float = 0.45
@export var parry_whiff_counter_mult: float = 1.15
@export var parry_cooldown_sec: float = 3.50
@export var parry_perfect_cooldown_sec: float = 1.50
@export var parry_attacker_stagger_sec: float = 0.60
@export var parry_stagger_immune_sec: float = 6.00
@export_range(0.0, 0.50, 0.05) var parry_cooldown_refund_pct: float = 0.20
@export var guard_strain_max: float = 100.0
@export var guard_strain_decay_delay_sec: float = 3.00
@export var guard_break_stagger_sec: float = 1.00
@export var dodge_iframes_sec: float = 0.22
@export var dodge_endlag_sec: float = 0.20
@export var dodge_cooldown_sec: float = 4.00
@export var dodge_max_charges: int = 2
@export var dodge_charge_recharge_sec: float = 4.50
@export var dodge_fatigue_window_sec: float = 3.00
@export var dodge_fatigue_iframe_mult: float = 0.50
@export var dodge_fatigue_dist_mult: float = 0.70
@export var battle_bag_medicine_cap: int = 3
@export var battle_bag_medicine_cooldown_sec: float = 8.00
@export var battle_bag_medicine_recovery_sec: float = 0.65

@export_group("Dialogue & Cutscene Feel")
@export var dialogue_advance_debounce_sec: float = 0.12
@export var dialogue_fast_forward_mult: float = 2.50

@export_group("Rare Wild Alpha Encounters")
@export_range(0.0, 0.25, 0.005) var wild_alpha_base_chance: float = WILD_ALPHA_BASE_CHANCE
@export_range(0.0, 0.25, 0.005) var wild_alpha_post_crest_chance: float = WILD_ALPHA_POST_CREST_CHANCE
@export_range(1, 4, 1) var max_active_wild_alphas_per_zone: int = MAX_ACTIVE_WILD_ALPHAS_PER_ZONE
@export var wild_alpha_respawn_cooldown_sec: float = WILD_ALPHA_RESPAWN_COOLDOWN_SEC
@export var static_alpha_respawn_days: int = STATIC_ALPHA_RESPAWN_DAYS
@export var alpha_level_bonus_min: int = 6
@export var alpha_level_bonus_max: int = 8
@export var alpha_sprite_scale: float = 1.35
@export var alpha_min_perfect_ivs: int = 3
@export var alpha_relic_shards_min: int = 1
@export var alpha_relic_shards_max: int = 2
@export var alpha_shiny_odds_denominator: int = 4096
@export var alpha_shiny_charm_extra_rolls: int = 2


static func get_active() -> BalanceConfig:
	if _cached_active != null:
		return _cached_active
	if ResourceLoader.exists(DEFAULT_PATH):
		var loaded := ResourceLoader.load(DEFAULT_PATH) as BalanceConfig
		if loaded != null:
			_cached_active = loaded
			return _cached_active
	_cached_active = BalanceConfig.new()
	return _cached_active


static func reload_active() -> BalanceConfig:
	_cached_active = null
	return get_active()


func get_battle_xp_multiplier(battle_kind: String) -> float:
	match battle_kind.strip_edges().to_lower():
		"superboss", "champion", "apex_superboss":
			return superboss_xp_multiplier
		"legendary", "anomaly", "shrine_legendary":
			return legendary_xp_multiplier
		"warden", "trial", "gym", "boss":
			return warden_xp_multiplier
		"trainer", "rival":
			return trainer_xp_multiplier
		_:
			return wild_xp_multiplier


func compute_battle_base_xp(enemy_level: int, battle_kind: String = "wild") -> int:
	## Quadratic-aware Gen 5-style base XP curve tuned to track:
	##   Act 1: Lv.12-25 | Act 2: Lv.28-48 | Act 3: Lv.52-72 | Post-Game: Lv.76-88
	var lv: float = float(clampi(enemy_level, 1, 100))
	var mult: float = get_battle_xp_multiplier(battle_kind)
	var raw: float = base_xp_scale * pow(lv, xp_level_exponent) * mult
	# A level costs roughly 3*lv². Keep trainer battles relevant as that
	# cost outpaces the wild curve. Apply party share and level scaling later.
	if battle_kind in ["trainer", "rival", "warden"]:
		var fraction := 0.65 if battle_kind in ["trainer", "rival"] else 0.78
		# After the first two badges, a full team normally shares the
		# eight gym opponents. Ramp smoothly into the longer badge gaps.
		fraction += 0.15 * smoothstep(22.0, 32.0, lv)
		raw = maxf(raw, 3.0 * lv * lv * fraction)
	return maxi(24, int(round(raw)))


func compute_level_scaling_multiplier(enemy_level: int, recipient_level: int) -> float:
	## Gen 5 B2W2 level-difference scaling:
	##  - Dampens XP when over-leveled (prevents early Act 1 snowballing)
	##  - Gently boosts XP for lower-level catches (eliminates mandatory grinding)
	var e_lv: float = float(clampi(enemy_level, 1, 100))
	var p_lv: float = float(clampi(recipient_level, 1, 100))
	var ratio: float = (2.0 * e_lv + 10.0) / maxf(1.0, e_lv + p_lv + 10.0)
	return clampf(pow(ratio, level_diff_scale_exponent), level_diff_min_mult, level_diff_max_mult)


func compute_scaled_recipient_xp(
	base_xp: int,
	enemy_level: int,
	recipient_level: int,
	is_bench: bool = false
) -> int:
	var clean_base: int = maxi(0, base_xp)
	if clean_base <= 0:
		return 0
	var share_mult: float = bench_exp_share_ratio if is_bench else 1.0
	# Partners trailing by several levels can catch up, but never
	# receive a larger award than the active partner at the same level.
	if is_bench and enemy_level > recipient_level and share_mult > 0.0:
		share_mult = minf(1.0, share_mult * (1.0 + 0.5 * smoothstep(1.0, 6.0, float(enemy_level - recipient_level))))
	var scale_mult: float = compute_level_scaling_multiplier(enemy_level, recipient_level) if enemy_level > 0 else 1.0
	# Full trainer rewards are sized for a team fighting at the local level.
	# Repeatedly sweeping weaker parties with one lead should not put that
	# lead beyond the next Warden. Retain some experience even on old routes.
	if enemy_level > 0 and recipient_level > enemy_level:
		scale_mult *= maxf(0.15, pow(0.35, recipient_level - enemy_level))
	return maxi(1, int(round(float(clean_base) * share_mult * scale_mult)))


func is_act1_starter_route(zone_id: String) -> bool:
	var key := zone_id.strip_edges().to_lower()
	return ACT1_STARTER_ROUTES.has(key)


func get_regional_warden_trial_for_zone(zone_id: String) -> String:
	var key := zone_id.strip_edges().to_lower()
	return str(ZONE_REGIONAL_WARDEN_TRIALS.get(key, ""))


func get_wild_alpha_spawn_chance(zone_id: String, cleared_trials: Array) -> float:
	## Returns exact random Wild Alpha spawn probability for zone_id:
	##  - 0.0% on Act 1 starter routes until the player earns their first Elemental Crest
	##  - 2.5% (wild_alpha_post_crest_chance) in zones whose regional Warden has been defeated
	##  - 1.5% (wild_alpha_base_chance) in all other eligible zones
	if is_act1_starter_route(zone_id) and cleared_trials.is_empty():
		return 0.0
	var regional_trial := get_regional_warden_trial_for_zone(zone_id)
	if not regional_trial.is_empty():
		for tr in cleared_trials:
			if str(tr).strip_edges().to_lower() == regional_trial:
				return wild_alpha_post_crest_chance
	return wild_alpha_base_chance


func roll_alpha_is_shiny(has_shiny_charm: bool = false, force_shiny: bool = false) -> bool:
	## Authentic Pokemon Shiny roll for Wild Alphas: 1/4096 base, or 3 rolls (~1/1365) with Shiny Charm.
	if force_shiny:
		return true
	var denom := maxi(1, alpha_shiny_odds_denominator)
	var rolls := 1 + (maxi(0, alpha_shiny_charm_extra_rolls) if has_shiny_charm else 0)
	for _i in range(rolls):
		if randi_range(1, denom) == 1:
			return true
	return false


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
	var cfg := get_active()
	var min_floor: float = cfg.min_move_cooldown_sec if cfg != null else MIN_MOVE_COOLDOWN_SEC
	return maxf(cd, min_floor)

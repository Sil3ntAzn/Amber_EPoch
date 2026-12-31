class_name TripleFusionBossController
extends Node

## Real-time 3-Head Boss Controller for all 10 Triple Fusion Bosses.
## Manages 3 independent heads (Left / Center / Right) with separate HP pools,
## elemental types, staggered attack rotation (>= 1.8s gap), periodic 18.0s
## Tri-Convergence ultimate (1.2s wind-up, Perfect Parry / Dodge -> 2.5s Tri-Break
## Stagger at 1.5x damage taken), Head Break (0.07s hit-stop + basalt-shatter VFX +
## disabled moveset), and Apex Overdrive (+20% attack speed + crimson-amber aura
## when 1 head remains). Total boss defeat occurs ONLY when all 3 heads hit 0 HP.

signal boss_configured(fusion_id: String, boss_name: String, heads: Array[Dictionary])
signal target_head_changed(head_index: int, head_data: Dictionary)
signal head_damaged(head_index: int, damage: int, head_data: Dictionary, was_tri_broken: bool)
signal head_broken(head_index: int, head_data: Dictionary, remaining_heads: int)
signal head_cast_requested(head_index: int, move_id: String, head_data: Dictionary)
signal tri_convergence_started(move_id: String, windup_sec: float, active_heads: Array[int])
signal tri_convergence_progress(progress_01: float, remaining_sec: float)
signal tri_convergence_fired(move_id: String, active_heads: Array[int])
signal tri_break_started(duration_sec: float, counter_kind: String)
signal tri_break_ended
signal apex_overdrive_activated(last_head_index: int, head_data: Dictionary)
signal apex_overdrive_triggered(boss_id: String, last_head_index: int, head_data: Dictionary)
signal boss_defeated(fusion_id: String, boss_meta: Dictionary)

const MIN_HEAD_CAST_GAP: float = 1.8
const TRI_CONVERGENCE_INTERVAL: float = 18.0
const TRI_CONVERGENCE_WINDUP: float = 1.2
const TRI_BREAK_STAGGER_DURATION: float = 2.5
const TRI_BREAK_DAMAGE_MULT: float = 1.5
const HEAD_BREAK_HITSTOP_SEC: float = 0.07
const APEX_OVERDRIVE_SPEED_MULT: float = 1.20
const MIN_MOVE_COOLDOWN_SEC: float = ArenaBattler.MIN_MOVE_COOLDOWN_SEC
const BALANCE_JSON_PATH: String = "res://data/triple_boss_balance.json"

static var _balance_loaded: bool = false
static var _balance_cache: Dictionary = {}
static var _balance_alias_map: Dictionary = {}

## 3-Head Boss templates for all 10 canonical Triple Fusions.
## Every move_id is verified against MoveDatabase.
const BOSS_TEMPLATES: Dictionary = {
	"zekyushiram": {
		"boss_name": "Zekyushiram",
		"tri_convergence_move": "primordial_tri_flare",
		"tri_convergence_vfx_id": "primordial_tri_flare",
		"heads": [
			{
				"head_id": "reshiram",
				"species_name": "Reshiram",
				"element_type": "Fire",
				"hp_weight": 0.34,
				"moveset": ["blue_flare", "flamethrower", "heat_wave"],
				"base_cooldown": 5.4,
				"reticle_offset_px": Vector2(-22.0, -14.0),
			},
			{
				"head_id": "kyurem",
				"species_name": "Kyurem",
				"element_type": "Ice",
				"hp_weight": 0.32,
				"moveset": ["glaciate", "ice_beam", "dragon_pulse"],
				"base_cooldown": 5.8,
				"reticle_offset_px": Vector2(0.0, -24.0),
			},
			{
				"head_id": "zekrom",
				"species_name": "Zekrom",
				"element_type": "Electric",
				"hp_weight": 0.34,
				"moveset": ["bolt_strike", "thunderbolt", "wild_charge"],
				"base_cooldown": 5.2,
				"reticle_offset_px": Vector2(22.0, -14.0),
			},
		],
	},
	"zapmolcuno": {
		"boss_name": "Zapmolcuno",
		"tri_convergence_move": "harmonic_gale",
		"tri_convergence_vfx_id": "tri_storm_convergence",
		"heads": [
			{
				"head_id": "articuno",
				"species_name": "Articuno",
				"element_type": "Ice",
				"hp_weight": 0.33,
				"moveset": ["blizzard", "ice_beam", "freeze_shock"],
				"base_cooldown": 5.5,
				"reticle_offset_px": Vector2(-22.0, -14.0),
			},
			{
				"head_id": "zapdos",
				"species_name": "Zapdos",
				"element_type": "Electric",
				"hp_weight": 0.34,
				"moveset": ["thunder", "thunderbolt", "discharge"],
				"base_cooldown": 5.0,
				"reticle_offset_px": Vector2(0.0, -24.0),
			},
			{
				"head_id": "moltres",
				"species_name": "Moltres",
				"element_type": "Fire",
				"hp_weight": 0.33,
				"moveset": ["fire_blast", "heat_wave", "air_slash"],
				"base_cooldown": 5.4,
				"reticle_offset_px": Vector2(22.0, -14.0),
			},
		],
	},
	"paldiatina": {
		"boss_name": "Paldiatina",
		"tri_convergence_move": "temporal_rift",
		"tri_convergence_vfx_id": "cataclysm_of_creation",
		"heads": [
			{
				"head_id": "dialga",
				"species_name": "Dialga",
				"element_type": "Steel",
				"hp_weight": 0.34,
				"moveset": ["roar_of_time", "flash_cannon", "dragon_pulse"],
				"base_cooldown": 5.6,
				"reticle_offset_px": Vector2(-22.0, -14.0),
			},
			{
				"head_id": "giratina",
				"species_name": "Giratina",
				"element_type": "Ghost",
				"hp_weight": 0.34,
				"moveset": ["shadow_force", "shadow_ball", "dragon_claw"],
				"base_cooldown": 5.4,
				"reticle_offset_px": Vector2(0.0, -24.0),
			},
			{
				"head_id": "palkia",
				"species_name": "Palkia",
				"element_type": "Water",
				"hp_weight": 0.32,
				"moveset": ["spacial_rend", "hydro_pump", "surf"],
				"base_cooldown": 5.2,
				"reticle_offset_px": Vector2(22.0, -14.0),
			},
		],
	},
	"kyodonquaza": {
		"boss_name": "Kyodonquaza",
		"tri_convergence_move": "caldera_collapse",
		"tri_convergence_vfx_id": "cataclysmic_convergence",
		"heads": [
			{
				"head_id": "kyogre",
				"species_name": "Kyogre",
				"element_type": "Water",
				"hp_weight": 0.33,
				"moveset": ["origin_pulse", "hydro_pump", "ice_beam"],
				"base_cooldown": 5.5,
				"reticle_offset_px": Vector2(-22.0, -14.0),
			},
			{
				"head_id": "rayquaza",
				"species_name": "Rayquaza",
				"element_type": "Dragon",
				"hp_weight": 0.34,
				"moveset": ["dragon_ascent", "draco_meteor", "extreme_speed"],
				"base_cooldown": 5.1,
				"reticle_offset_px": Vector2(0.0, -24.0),
			},
			{
				"head_id": "groudon",
				"species_name": "Groudon",
				"element_type": "Ground",
				"hp_weight": 0.33,
				"moveset": ["precipice_blades", "earthquake", "fire_blast"],
				"base_cooldown": 5.6,
				"reticle_offset_px": Vector2(22.0, -14.0),
			},
		],
	},
	"enraicune": {
		"boss_name": "Enraicune",
		"tri_convergence_move": "geyserwind_tempest",
		"tri_convergence_vfx_id": "tri_beast_stampede",
		"heads": [
			{
				"head_id": "raikou",
				"species_name": "Raikou",
				"element_type": "Electric",
				"hp_weight": 0.33,
				"moveset": ["thunder", "discharge", "volt_switch"],
				"base_cooldown": 4.9,
				"reticle_offset_px": Vector2(-22.0, -14.0),
			},
			{
				"head_id": "entei",
				"species_name": "Entei",
				"element_type": "Fire",
				"hp_weight": 0.34,
				"moveset": ["flare_blitz", "fire_blast", "stone_edge"],
				"base_cooldown": 5.4,
				"reticle_offset_px": Vector2(0.0, -24.0),
			},
			{
				"head_id": "suicune",
				"species_name": "Suicune",
				"element_type": "Water",
				"hp_weight": 0.33,
				"moveset": ["hydro_pump", "scald", "ice_beam"],
				"base_cooldown": 5.3,
				"reticle_offset_px": Vector2(22.0, -14.0),
			},
		],
	},
	"regiregi": {
		"boss_name": "Regiregi",
		"tri_convergence_move": "crucible_slam",
		"tri_convergence_vfx_id": "titan_braille_overdrive",
		"heads": [
			{
				"head_id": "regirock",
				"species_name": "Regirock",
				"element_type": "Rock",
				"hp_weight": 0.34,
				"moveset": ["stone_edge", "rock_slide", "earthquake"],
				"base_cooldown": 5.8,
				"reticle_offset_px": Vector2(-22.0, -14.0),
			},
			{
				"head_id": "registeel",
				"species_name": "Registeel",
				"element_type": "Steel",
				"hp_weight": 0.34,
				"moveset": ["flash_cannon", "iron_head", "meteor_mash"],
				"base_cooldown": 5.8,
				"reticle_offset_px": Vector2(0.0, -24.0),
			},
			{
				"head_id": "regice",
				"species_name": "Regice",
				"element_type": "Ice",
				"hp_weight": 0.32,
				"moveset": ["blizzard", "ice_beam", "frost_breath"],
				"base_cooldown": 5.5,
				"reticle_offset_px": Vector2(22.0, -14.0),
			},
		],
	},
	"mewdeosect": {
		"boss_name": "Mewdeosect",
		"tri_convergence_move": "photon_geyser",
		"tri_convergence_vfx_id": "techno_cosmic_ruin",
		"heads": [
			{
				"head_id": "mewtwo",
				"species_name": "Mewtwo",
				"element_type": "Psychic",
				"hp_weight": 0.34,
				"moveset": ["psystrike", "psychic", "aura_sphere"],
				"base_cooldown": 5.0,
				"reticle_offset_px": Vector2(-22.0, -14.0),
			},
			{
				"head_id": "deoxys",
				"species_name": "Deoxys",
				"element_type": "Psychic",
				"hp_weight": 0.32,
				"moveset": ["psycho_boost", "psyshock", "extreme_speed"],
				"base_cooldown": 4.8,
				"reticle_offset_px": Vector2(0.0, -24.0),
			},
			{
				"head_id": "genesect",
				"species_name": "Genesect",
				"element_type": "Bug",
				"hp_weight": 0.34,
				"moveset": ["bug_buzz", "x_scissor", "flash_cannon"],
				"base_cooldown": 5.2,
				"reticle_offset_px": Vector2(22.0, -14.0),
			},
		],
	},
	"mewlebichi": {
		"boss_name": "Mewlebichi",
		"tri_convergence_move": "crystal_prism_beam",
		"tri_convergence_vfx_id": "celestial_wish_bloom",
		"heads": [
			{
				"head_id": "mew",
				"species_name": "Mew",
				"element_type": "Psychic",
				"hp_weight": 0.33,
				"moveset": ["psychic", "aura_sphere", "dazzling_gleam"],
				"base_cooldown": 5.1,
				"reticle_offset_px": Vector2(-22.0, -14.0),
			},
			{
				"head_id": "celebi",
				"species_name": "Celebi",
				"element_type": "Grass",
				"hp_weight": 0.33,
				"moveset": ["seed_flare", "energy_ball", "giga_drain"],
				"base_cooldown": 5.2,
				"reticle_offset_px": Vector2(0.0, -24.0),
			},
			{
				"head_id": "jirachi",
				"species_name": "Jirachi",
				"element_type": "Steel",
				"hp_weight": 0.34,
				"moveset": ["doom_desire", "flash_cannon", "zen_headbutt"],
				"base_cooldown": 5.4,
				"reticle_offset_px": Vector2(22.0, -14.0),
			},
		],
	},
	"fossil_tricore_sovereign": {
		"boss_name": "K-Pg Apex Sovereign",
		"tri_convergence_move": "primal_covenant",
		"tri_convergence_vfx_id": "primordial_extinction",
		"heads": [
			{
				"head_id": "ignition_fossil",
				"species_name": "Ignition",
				"element_type": "Fire",
				"hp_weight": 0.33,
				"moveset": ["pyroclastic_drift", "flamethrower", "flare_blitz"],
				"base_cooldown": 5.2,
				"reticle_offset_px": Vector2(-22.0, -14.0),
			},
			{
				"head_id": "extinction_fossil",
				"species_name": "Extinction",
				"element_type": "Dragon",
				"hp_weight": 0.34,
				"moveset": ["extinction_fang", "draco_meteor", "impact_winter"],
				"base_cooldown": 5.4,
				"reticle_offset_px": Vector2(0.0, -24.0),
			},
			{
				"head_id": "conduit_fossil",
				"species_name": "Conduit",
				"element_type": "Electric",
				"hp_weight": 0.33,
				"moveset": ["voltaic_stampede", "thunderbolt", "discharge"],
				"base_cooldown": 5.0,
				"reticle_offset_px": Vector2(22.0, -14.0),
			},
		],
	},
	"tri_epoch_sovereign": {
		"boss_name": "Tri-Epoch Sovereign",
		"tri_convergence_move": "amber_requiem",
		"tri_convergence_vfx_id": "epochal_tri_pulse",
		"heads": [
			{
				"head_id": "pyrodon",
				"species_name": "Pyrodon",
				"element_type": "Fire",
				"hp_weight": 0.33,
				"moveset": ["flamethrower", "fire_fang", "flame_charge"],
				"base_cooldown": 5.0,
				"reticle_offset_px": Vector2(-22.0, -14.0),
			},
			{
				"head_id": "tidalyx",
				"species_name": "Mosurge",
				"element_type": "Water",
				"hp_weight": 0.34,
				"moveset": ["hydro_pump", "deluge_fang", "liquidation"],
				"base_cooldown": 5.2,
				"reticle_offset_px": Vector2(0.0, -24.0),
			},
			{
				"head_id": "verdalo",
				"species_name": "Frillfern",
				"element_type": "Grass",
				"hp_weight": 0.33,
				"moveset": ["cycad_bloom", "leaf_blade", "solar_beam"],
				"base_cooldown": 5.2,
				"reticle_offset_px": Vector2(22.0, -14.0),
			},
		],
	},
}

const SLOT_LABELS: Array[String] = ["LEFT", "CENTER", "RIGHT"]

var fusion_id: String = ""
var boss_name: String = ""
var boss_level: int = 80
var tri_convergence_move: String = "primordial_tri_flare"
var heads: Array[Dictionary] = []
var active_target_index: int = 1 # Start locked onto Center head
var is_active_boss: bool = false
var is_defeated: bool = false

# Staggered rotation & Tri-Convergence state
var _global_cast_gap_timer: float = 1.2
var _rotation_cursor: int = 0
var tri_convergence_cooldown: float = TRI_CONVERGENCE_INTERVAL
var is_winding_tri_convergence: bool = false
var tri_convergence_windup_remaining: float = 0.0
var is_tri_broken: bool = false
var tri_break_timer: float = 0.0
var is_apex_overdrive: bool = false
var _last_cast_time_s: float = -10.0
var _elapsed_s: float = 0.0
var _head_move_cursors: Array[int] = [0, 0, 0]


static func get_all_supported_boss_ids() -> Array[String]:
	var out: Array[String] = []
	for k in BOSS_TEMPLATES.keys():
		out.append(str(k))
	return out


static func _ensure_balance_loaded() -> void:
	if _balance_loaded and not _balance_cache.is_empty():
		return
	_balance_cache.clear()
	_balance_alias_map.clear()
	_balance_loaded = true
	if not FileAccess.file_exists(BALANCE_JSON_PATH):
		return
	var raw := FileAccess.get_file_as_string(BALANCE_JSON_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var bosses_v: Variant = (parsed as Dictionary).get("bosses", {})
	if not (bosses_v is Dictionary):
		return
	for raw_k in (bosses_v as Dictionary).keys():
		var k := str(raw_k).strip_edges().to_lower()
		var ent_v: Variant = (bosses_v as Dictionary)[raw_k]
		if not (ent_v is Dictionary):
			continue
		var entry := (ent_v as Dictionary).duplicate(true)
		entry["boss_id"] = k
		_balance_cache[k] = entry
		_balance_alias_map[k] = k
		var canonical := str(entry.get("canonical_id", k)).strip_edges().to_lower()
		if not canonical.is_empty():
			_balance_alias_map[canonical] = k
		var aliases_v: Variant = entry.get("aliases", [])
		if aliases_v is Array:
			for al in (aliases_v as Array):
				var ak := str(al).strip_edges().to_lower()
				if not ak.is_empty():
					_balance_alias_map[ak] = k


static func reload_balance_table() -> void:
	_balance_loaded = false
	_ensure_balance_loaded()


static func resolve_balance_key(raw_boss_id: String) -> String:
	_ensure_balance_loaded()
	var k := raw_boss_id.strip_edges().to_lower()
	if _balance_alias_map.has(k):
		return str(_balance_alias_map[k])
	var tc := TriCoreRegistry.resolve_triple_fusion_id(k)
	if not tc.is_empty() and _balance_alias_map.has(tc):
		return str(_balance_alias_map[tc])
	return ""


static func get_boss_balance_entry(raw_boss_id: String) -> Dictionary:
	_ensure_balance_loaded()
	var key := resolve_balance_key(raw_boss_id)
	if key.is_empty() or not _balance_cache.has(key):
		return {}
	return (_balance_cache[key] as Dictionary).duplicate(true)


static func get_boss_level(raw_boss_id: String, fallback_level: int = 80) -> int:
	var bal := get_boss_balance_entry(raw_boss_id)
	if bal.is_empty():
		return maxi(1, fallback_level)
	return maxi(1, int(bal.get("level", fallback_level)))


static func get_boss_head_max_hps(raw_boss_id: String) -> Array[int]:
	var bal := get_boss_balance_entry(raw_boss_id)
	var out: Array[int] = []
	var raw_hps: Variant = bal.get("head_max_hp", [])
	if raw_hps is Array:
		for v in (raw_hps as Array):
			out.append(maxi(1, int(v)))
	return out


static func get_boss_rewards(raw_boss_id: String, is_first_clear: bool) -> Dictionary:
	var bal := get_boss_balance_entry(raw_boss_id)
	if bal.is_empty():
		return {}
	var block_key := "first_clear_rewards" if is_first_clear else "rematch_rewards"
	var blk: Variant = bal.get(block_key, {})
	return (blk as Dictionary).duplicate(true) if blk is Dictionary else {}


static func has_template(raw_id: String) -> bool:
	var canonical := TriCoreRegistry.resolve_triple_fusion_id(raw_id)
	if canonical.is_empty():
		canonical = raw_id.strip_edges().to_lower()
	return BOSS_TEMPLATES.has(canonical)


func configure_boss(raw_fusion_id: String, level: int = 0, total_hp_override: int = 0) -> bool:
	var canonical := TriCoreRegistry.resolve_triple_fusion_id(raw_fusion_id)
	if canonical.is_empty():
		canonical = raw_fusion_id.strip_edges().to_lower()
	if not BOSS_TEMPLATES.has(canonical):
		return false

	var tmpl: Dictionary = BOSS_TEMPLATES[canonical] as Dictionary
	var bal: Dictionary = get_boss_balance_entry(canonical)
	fusion_id = canonical
	boss_name = str(tmpl.get("boss_name", canonical.capitalize()))
	var bal_level: int = int(bal.get("level", 80))
	boss_level = maxi(1, level if level > 0 else bal_level)
	tri_convergence_move = str(tmpl.get("tri_convergence_move", "primordial_tri_flare"))
	if not MoveDatabase.has_move(tri_convergence_move):
		tri_convergence_move = "draco_meteor"

	# Authoritative per-head [left, center, right] HP pools loaded directly from
	# res://data/triple_boss_balance.json (zero flat multiplier!).
	var bal_head_hps: Array[int] = get_boss_head_max_hps(canonical)
	var bal_total_hp: int = 0
	for bh in bal_head_hps:
		bal_total_hp += bh
	var fallback_pool: int = total_hp_override if total_hp_override > 0 else maxi(450, int(round(float(boss_level) * 9.5)))
	heads.clear()
	_head_move_cursors = [0, 0, 0]

	var raw_heads: Array = tmpl.get("heads", []) as Array
	for i in range(mini(3, raw_heads.size())):
		var h: Dictionary = raw_heads[i] as Dictionary
		var h_max_hp: int = 0
		if total_hp_override > 0:
			var ratio: float = (float(bal_head_hps[i]) / float(bal_total_hp)) if (i < bal_head_hps.size() and bal_total_hp > 0) else float(h.get("hp_weight", 0.333))
			h_max_hp = maxi(120, int(round(float(total_hp_override) * ratio)))
		elif i < bal_head_hps.size() and bal_head_hps[i] > 0:
			h_max_hp = bal_head_hps[i]
		else:
			var weight := float(h.get("hp_weight", 0.333))
			h_max_hp = maxi(120, int(round(float(fallback_pool) * weight)))
		var raw_moves: Array = h.get("moveset", []) as Array
		var clean_moves: Array[String] = []
		for mv in raw_moves:
			var mid := str(mv).strip_edges().to_lower()
			if MoveDatabase.has_move(mid):
				clean_moves.append(mid)
		if clean_moves.is_empty():
			clean_moves.append("hyper_voice")
		var base_cd := maxf(3.2, float(h.get("base_cooldown", 5.2)))
		# Stagger initial cooldowns so Left -> Center -> Right open cleanly >= 1.8s apart
		var initial_cd := 1.4 + float(i) * 2.0
		heads.append({
			"head_index": i,
			"slot_label": SLOT_LABELS[i],
			"head_id": str(h.get("head_id", "head_%d" % i)),
			"species_name": str(h.get("species_name", "Head %d" % (i + 1))),
			"element_type": str(h.get("element_type", "Dragon")),
			"realtime_max_hp": h_max_hp,
			"max_hp": h_max_hp,
			"current_hp": h_max_hp,
			"moveset": clean_moves,
			"cooldown_timer": initial_cd,
			"max_cooldown": base_cd,
			"is_broken": false,
			"reticle_offset_px": h.get("reticle_offset_px", Vector2(float(i - 1) * 22.0, -16.0)),
		})

	active_target_index = 1 if heads.size() > 1 else 0
	is_active_boss = true
	is_defeated = false
	_global_cast_gap_timer = 1.0
	_rotation_cursor = 0
	tri_convergence_cooldown = TRI_CONVERGENCE_INTERVAL
	is_winding_tri_convergence = false
	tri_convergence_windup_remaining = 0.0
	is_tri_broken = false
	tri_break_timer = 0.0
	is_apex_overdrive = false
	_last_cast_time_s = -10.0
	_elapsed_s = 0.0

	boss_configured.emit(fusion_id, boss_name, heads)
	target_head_changed.emit(active_target_index, get_active_head())
	return true


func is_active() -> bool:
	return is_active_boss and not is_defeated and heads.size() == 3


func get_active_head() -> Dictionary:
	if active_target_index >= 0 and active_target_index < heads.size():
		return heads[active_target_index]
	return {}


func get_active_head_element_type() -> String:
	var h := get_active_head()
	return str(h.get("element_type", "Dragon"))


func get_living_head_indices() -> Array[int]:
	var out: Array[int] = []
	for i in range(heads.size()):
		if not bool(heads[i].get("is_broken", false)) and int(heads[i].get("current_hp", 0)) > 0:
			out.append(i)
	return out


func get_living_head_count() -> int:
	return get_living_head_indices().size()


# Real-time heads absorb continuous attacks. In classic play each member
# can act only once per round. Keep the relative toughness of the three heads.
func set_turn_health(turn_based: bool, difficulty: String, trail: bool = false) -> void:
	var fraction := 0.22
	if difficulty == DifficultyManager.DIFFICULTY_STORY:
		fraction = 0.16
	elif difficulty == DifficultyManager.DIFFICULTY_HARD:
		fraction = 0.28
	# First trail encounters are endurance fights against three simultaneous
	# casts. Reserve the full time-trial pools for Hard and museum rematches.
	if not turn_based:
		fraction = 1.0
		if trail and difficulty == DifficultyManager.DIFFICULTY_STANDARD:
			fraction = 0.60
		elif trail and difficulty == DifficultyManager.DIFFICULTY_STORY:
			fraction = 0.42
	for head in heads:
		var full := int(head.realtime_max_hp)
		var goal := maxi(120, roundi(full * fraction))
		var old := int(head.max_hp)
		if old == goal:
			continue
		# A live switch must never revive a broken head or restore damage.
		var hp := int(head.current_hp)
		head.current_hp = maxi(1, roundi(float(hp) * goal / old)) if hp > 0 else 0
		head.max_hp = goal


func get_total_hp() -> int:
	var total: int = 0
	for h in heads:
		total += maxi(0, int(h.get("current_hp", 0)))
	return total


func get_total_max_hp() -> int:
	var total: int = 0
	for h in heads:
		total += maxi(1, int(h.get("max_hp", 1)))
	return total


func get_damage_taken_multiplier() -> float:
	return TRI_BREAK_DAMAGE_MULT if is_tri_broken else 1.0


func get_attack_speed_multiplier() -> float:
	return APEX_OVERDRIVE_SPEED_MULT if is_apex_overdrive else 1.0


func select_target_head(head_index: int) -> bool:
	if head_index < 0 or head_index >= heads.size():
		return false
	if bool(heads[head_index].get("is_broken", false)):
		return false
	if active_target_index == head_index:
		return true
	active_target_index = head_index
	target_head_changed.emit(active_target_index, heads[active_target_index])
	return true


func cycle_target_head(step: int = 1) -> int:
	var living := get_living_head_indices()
	if living.is_empty():
		return active_target_index
	if living.size() == 1:
		active_target_index = living[0]
		target_head_changed.emit(active_target_index, heads[active_target_index])
		return active_target_index

	var dir := 1 if step >= 0 else -1
	var candidate := active_target_index
	for _attempt in range(heads.size()):
		candidate = posmod(candidate + dir, heads.size())
		if not bool(heads[candidate].get("is_broken", false)):
			active_target_index = candidate
			target_head_changed.emit(active_target_index, heads[active_target_index])
			return active_target_index
	return active_target_index


static var _cached_type_chart: Dictionary = {}


static func _ensure_type_chart_loaded() -> void:
	if not _cached_type_chart.is_empty():
		return
	if FileAccess.file_exists("res://data/types.json"):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/types.json"))
		if parsed is Dictionary and (parsed as Dictionary).get("chart") is Dictionary:
			var raw_chart: Dictionary = (parsed as Dictionary)["chart"] as Dictionary
			for atk_t in raw_chart.keys():
				var row_raw: Variant = raw_chart[atk_t]
				if row_raw is Dictionary:
					var clean_row: Dictionary = {}
					for def_t in (row_raw as Dictionary).keys():
						clean_row[str(def_t).strip_edges().to_lower()] = float((row_raw as Dictionary)[def_t])
					_cached_type_chart[str(atk_t).strip_edges().to_lower()] = clean_row


## Compute elemental effectiveness against the currently targeted head's element_type.
func get_effectiveness_against_head(move_element_type: String, head_index: int = -1) -> float:
	var idx := active_target_index if head_index < 0 else head_index
	if idx < 0 or idx >= heads.size():
		return 1.0
	_ensure_type_chart_loaded()
	var head_type := str(heads[idx].get("element_type", "Normal")).strip_edges().to_lower()
	var atk_key := move_element_type.strip_edges().to_lower()
	var row: Dictionary = _cached_type_chart.get(atk_key, {}) as Dictionary
	return float(row.get(head_type, 1.0))


## Routes player attack damage strictly to the currently targeted head.
## Applies 1.5x multiplier during Tri-Break Stagger. Triggers Head Break at 0 HP
## (disabling that head's moveset), activates Apex Overdrive at 1 remaining head,
## and emits boss_defeated ONLY when all 3 heads reach 0 HP.
func apply_damage_to_targeted_head(raw_damage: int, _move_data: MoveVFXData = null) -> Dictionary:
	if not is_active():
		return {"ok": false, "damage": 0, "head_index": active_target_index}

	# Ensure target is alive; fallback to first living head if needed
	if bool(heads[active_target_index].get("is_broken", false)):
		var living_now := get_living_head_indices()
		if living_now.is_empty():
			return {"ok": false, "damage": 0, "head_index": active_target_index}
		active_target_index = living_now[0]

	var idx := active_target_index
	var head: Dictionary = heads[idx]
	var was_tri_broken := is_tri_broken
	var scaled_dmg: int = maxi(1, int(round(float(maxi(0, raw_damage)) * get_damage_taken_multiplier()))) if raw_damage > 0 else 0
	var prev_hp: int = int(head.get("current_hp", 0))
	var new_hp: int = maxi(0, prev_hp - scaled_dmg)
	var actual_dmg: int = prev_hp - new_hp
	head["current_hp"] = new_hp
	heads[idx] = head

	head_damaged.emit(idx, actual_dmg, head, was_tri_broken)

	var broke_now := false
	var overdrive_now := false
	var defeated_now := false

	if new_hp <= 0 and not bool(head.get("is_broken", false)):
		broke_now = true
		head["is_broken"] = true
		head["cooldown_timer"] = 999.0
		heads[idx] = head
		var remaining := get_living_head_count()
		head_broken.emit(idx, head, remaining)

		if remaining == 1 and not is_apex_overdrive:
			is_apex_overdrive = true
			overdrive_now = true
			var last_idx := get_living_head_indices()[0]
			apex_overdrive_activated.emit(last_idx, heads[last_idx])
			apex_overdrive_triggered.emit(fusion_id, last_idx, heads[last_idx])
		if remaining == 0:
			is_defeated = true
			is_winding_tri_convergence = false
			defeated_now = true
			boss_defeated.emit(fusion_id, TriCoreRegistry.get_triple_boss_meta(fusion_id))
		else:
			cycle_target_head(1)

	return {
		"ok": true,
		"head_index": idx,
		"damage": actual_dmg,
		"was_tri_broken": was_tri_broken,
		"head_broken": broke_now,
		"apex_overdrive": overdrive_now,
		"boss_defeated": defeated_now,
		"remaining_heads": get_living_head_count(),
		"total_hp": get_total_hp(),
	}


## Immediately triggers the 1.2s Tri-Convergence wind-up (callable automatically at 18s
## or directly during QA / visual verification).
func trigger_tri_convergence() -> bool:
	if not is_active() or is_tri_broken or is_winding_tri_convergence:
		return false
	var living := get_living_head_indices()
	if living.is_empty():
		return false
	is_winding_tri_convergence = true
	tri_convergence_windup_remaining = TRI_CONVERGENCE_WINDUP
	tri_convergence_cooldown = TRI_CONVERGENCE_INTERVAL
	tri_convergence_started.emit(tri_convergence_move, TRI_CONVERGENCE_WINDUP, living)
	return true


## Called by BattleArena / pb_engine when the player lands a Perfect Parry (GRD)
## or Dodge (DDG) against a Tri-Convergence ultimate!
## Triggers 2.5s Tri-Break Stagger (1.5x damage taken, all head cooldowns paused).
func notify_tri_convergence_countered(counter_kind: String = "parry") -> void:
	if not is_active():
		return
	is_winding_tri_convergence = false
	tri_convergence_windup_remaining = 0.0
	is_tri_broken = true
	tri_break_timer = TRI_BREAK_STAGGER_DURATION
	_global_cast_gap_timer = maxf(_global_cast_gap_timer, MIN_HEAD_CAST_GAP)
	tri_break_started.emit(TRI_BREAK_STAGGER_DURATION, counter_kind)


## Advances head cooldowns, staggered >= 1.8s rotation, Tri-Convergence 18.0s cycle,
## and Tri-Break Stagger timer. Call every physics/battle tick when battle is running.
func tick(delta: float, battle_paused: bool = false) -> void:
	if not is_active() or battle_paused or delta <= 0.0:
		return
	_elapsed_s += delta

	# 1. Tri-Break Stagger: pauses ALL head cooldowns and Tri-Convergence timer for 2.5s
	if is_tri_broken:
		tri_break_timer = maxf(0.0, tri_break_timer - delta)
		if tri_break_timer <= 0.0:
			is_tri_broken = false
			tri_break_ended.emit()
		return

	# 2. Active Tri-Convergence 1.2s wind-up
	if is_winding_tri_convergence:
		tri_convergence_windup_remaining = maxf(0.0, tri_convergence_windup_remaining - delta)
		var prog := clampf(1.0 - (tri_convergence_windup_remaining / TRI_CONVERGENCE_WINDUP), 0.0, 1.0)
		tri_convergence_progress.emit(prog, tri_convergence_windup_remaining)
		if tri_convergence_windup_remaining <= 0.0:
			is_winding_tri_convergence = false
			_global_cast_gap_timer = MIN_HEAD_CAST_GAP
			_last_cast_time_s = _elapsed_s
			tri_convergence_fired.emit(tri_convergence_move, get_living_head_indices())
		return

	# 3. Advance Tri-Convergence 18.0s countdown (boosted +20% during Apex Overdrive)
	var spd_mult := get_attack_speed_multiplier()
	tri_convergence_cooldown = maxf(0.0, tri_convergence_cooldown - delta * spd_mult)
	if tri_convergence_cooldown <= 0.0:
		trigger_tri_convergence()
		return

	# 4. Tick living head cooldowns & enforce >= 1.8s minimum gap between casts
	#    (Apex Overdrive's 0.80x cast cooldown is applied directly on reset via
	#     compute_effective_move_cooldown with the 0.85s hard floor — never double-scaled!)
	_global_cast_gap_timer = maxf(0.0, _global_cast_gap_timer - delta)
	for i in range(heads.size()):
		if bool(heads[i].get("is_broken", false)):
			continue
		var cd := float(heads[i].get("cooldown_timer", 0.0))
		heads[i]["cooldown_timer"] = maxf(0.0, cd - delta)

	if _global_cast_gap_timer > 0.0:
		return

	# Round-robin pick the next ready living head so all living heads rotate fairly
	for offset in range(heads.size()):
		var h_idx := posmod(_rotation_cursor + offset, heads.size())
		var h: Dictionary = heads[h_idx]
		if bool(h.get("is_broken", false)):
			continue
		if float(h.get("cooldown_timer", 1.0)) <= 0.0:
			var moveset: Array = h.get("moveset", []) as Array
			if moveset.is_empty():
				continue
			var m_cur: int = _head_move_cursors[h_idx] % moveset.size()
			var chosen_move := str(moveset[m_cur])
			_head_move_cursors[h_idx] = (m_cur + 1) % moveset.size()

			var base_head_cd := float(h.get("max_cooldown", 5.2))
			var eff_head_cd := ArenaBattler.compute_effective_move_cooldown(base_head_cd, {
				"is_apex_overdrive": is_apex_overdrive,
			})
			h["cooldown_timer"] = maxf(MIN_HEAD_CAST_GAP + 0.4, maxf(eff_head_cd, MIN_MOVE_COOLDOWN_SEC))
			heads[h_idx] = h
			_rotation_cursor = (h_idx + 1) % heads.size()
			_global_cast_gap_timer = MIN_HEAD_CAST_GAP
			_last_cast_time_s = _elapsed_s
			head_cast_requested.emit(h_idx, chosen_move, h)
			return

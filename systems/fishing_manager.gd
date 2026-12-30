class_name FishingManager
extends Node

## Pokémon-Style Fishing Mini-Game & Zone Aquatic Encounter Controller (res://systems/fishing_manager.gd).
## Supports Old, Good, and Super Paleo-Rods cast via [F] or from the Bag Key Items pocket:
##  1. Locks OverworldPlayer movement, plays cast SFX, spawns a pixel-art bobber Sprite3D + ripple rings.
##  2. Waits 1.5s–3.5s showing animated "..." dots in a sleek Gen 5 storm-glass status pill.
##  3. Bite Trigger: splash SFX, sharp bobber dip underwater, bold '!' icon above player's head.
##  4. 0.90s Hook Window ([E] / [Space]):
##       - Early press -> "Not even a nibble..."
##       - Missed window -> "It got away!"
##       - Timely press -> "Oh! A bite!" -> rolls zone + rod aquatic encounter (with occasional rare
##         Amber-Relic bonus pull!) & launches a PB Ranked battle on the "waterfront_shoreline" arena!

signal fishing_started(rod_id: String, water_world_pos: Vector2)
signal fishing_bite_triggered(water_world_pos: Vector2)
signal fishing_ended(outcome: String, payload: Dictionary)

enum State { IDLE, CASTING, WAITING, BITE_WINDOW, RESOLVING }

const NO_ROD_WATER_HINT: String = "You spot shadows darting beneath the water... Talk to the Old Angler at the Basalt Haven pier for a fishing rod."
const BITE_WAIT_MIN_SEC: float = 1.0
const BITE_WAIT_MAX_SEC: float = 2.5
const HOOK_WINDOW_SEC: float = 0.60
const WATERFRONT_ARENA_THEME: String = "waterfront_shoreline"

const BONUS_AMBER_RELIC_POOL: Array[Dictionary] = [
	{ "item_id": "storm_wing_fossil", "label": "Storm Wing Fossil" },
	{ "item_id": "amber_sitrus_berry", "label": "Amber-Sitrus Berry" },
	{ "item_id": "leftovers", "label": "Amber Siphon (Leftovers)" },
	{ "item_id": "focus_sash", "label": "Focus Sash" },
	{ "item_id": "oran_sap_berry", "label": "Oran-Sap Berry" },
]

const HELD_ITEM_POOLS: Dictionary = {
	"old_paleo_rod": ["oran_sap_berry", "cinder_pecha_berry"],
	"good_paleo_rod": ["amber_sitrus_berry", "frost_cheri_berry", "leftovers"],
	"super_paleo_rod": ["leftovers", "life_orb", "focus_sash", "swift_salac_berry", "lum_amber_berry"],
}

## Zone-specific aquatic encounter tables keyed by zone_id -> rod_id -> Array of { species_id, min_lv, max_lv, weight }
## ZERO Starters (no finnyx / tidalyx)! Mixes Triassic aquatic natives (Nautilore, Thalassor, Spinosurge) with canon Pokémon!
const ZONE_FISHING_TABLES: Dictionary = {
	"basalt_haven": {
		# Basalt Haven Pier — Old Paleo-Rod (Lv. 4-7): 40% Original Amber Epoch + 60% Canon Pokémon!
		"old_paleo_rod": [
			# Original Amber Epoch Triassic Reef Natives (40%)
			{ "species_id": "nautilore", "min_lv": 4, "max_lv": 7, "weight": 24 },
			{ "species_id": "thalassor", "min_lv": 4, "max_lv": 7, "weight": 16 },
			# Canon Pokémon (60%)
			{ "species_id": "magikarp",  "min_lv": 4, "max_lv": 6, "weight": 30 },
			{ "species_id": "poliwag",   "min_lv": 4, "max_lv": 7, "weight": 15 },
			{ "species_id": "krabby",    "min_lv": 5, "max_lv": 7, "weight": 10 },
			{ "species_id": "omanyte",   "min_lv": 5, "max_lv": 7, "weight": 3 },
			{ "species_id": "kabuto",    "min_lv": 5, "max_lv": 7, "weight": 2 },
		],
		"good_paleo_rod": [
			{ "species_id": "thalassor", "min_lv": 18, "max_lv": 22, "weight": 22 },
			{ "species_id": "nautilore", "min_lv": 18, "max_lv": 22, "weight": 18 },
			{ "species_id": "relicanth", "min_lv": 19, "max_lv": 22, "weight": 20 },
			{ "species_id": "anorith",   "min_lv": 18, "max_lv": 21, "weight": 20 },
			{ "species_id": "chinchou",  "min_lv": 18, "max_lv": 21, "weight": 20 },
		],
		"super_paleo_rod": [
			{ "species_id": "spinosurge", "min_lv": 35, "max_lv": 40, "weight": 32 },
			{ "species_id": "omastar",    "min_lv": 36, "max_lv": 40, "weight": 22 },
			{ "species_id": "kabutops",   "min_lv": 36, "max_lv": 40, "weight": 20 },
			{ "species_id": "lapras",     "min_lv": 36, "max_lv": 41, "weight": 14 },
			{ "species_id": "gyarados",   "min_lv": 37, "max_lv": 42, "weight": 12 },
		],
	},
	"route_1": {
		"old_paleo_rod": [
			{ "species_id": "nautilore", "min_lv": 4, "max_lv": 7, "weight": 22 },
			{ "species_id": "thalassor", "min_lv": 4, "max_lv": 7, "weight": 18 },
			{ "species_id": "poliwag",   "min_lv": 4, "max_lv": 7, "weight": 24 },
			{ "species_id": "corphish",  "min_lv": 5, "max_lv": 8, "weight": 20 },
			{ "species_id": "magikarp",  "min_lv": 4, "max_lv": 7, "weight": 16 },
		],
		"good_paleo_rod": [
			{ "species_id": "thalassor", "min_lv": 18, "max_lv": 22, "weight": 24 },
			{ "species_id": "nautilore", "min_lv": 18, "max_lv": 22, "weight": 16 },
			{ "species_id": "relicanth", "min_lv": 19, "max_lv": 23, "weight": 22 },
			{ "species_id": "carvanha",  "min_lv": 19, "max_lv": 22, "weight": 20 },
			{ "species_id": "staryu",    "min_lv": 18, "max_lv": 22, "weight": 18 },
		],
		"super_paleo_rod": [
			{ "species_id": "spinosurge", "min_lv": 36, "max_lv": 40, "weight": 34 },
			{ "species_id": "sharpedo",   "min_lv": 36, "max_lv": 40, "weight": 26 },
			{ "species_id": "gyarados",   "min_lv": 37, "max_lv": 42, "weight": 24 },
			{ "species_id": "feebas",     "min_lv": 34, "max_lv": 38, "weight": 16 },
		],
	},
	"fernwood_canopy": {
		"old_paleo_rod": [
			{ "species_id": "thalassor", "min_lv": 16, "max_lv": 20, "weight": 22 },
			{ "species_id": "nautilore", "min_lv": 16, "max_lv": 20, "weight": 18 },
			{ "species_id": "chinchou",  "min_lv": 16, "max_lv": 20, "weight": 24 },
			{ "species_id": "omanyte",   "min_lv": 17, "max_lv": 20, "weight": 20 },
			{ "species_id": "anorith",   "min_lv": 17, "max_lv": 20, "weight": 16 },
		],
		"good_paleo_rod": [
			{ "species_id": "spinosurge", "min_lv": 26, "max_lv": 30, "weight": 22 },
			{ "species_id": "thalassor",  "min_lv": 26, "max_lv": 30, "weight": 18 },
			{ "species_id": "lanturn",    "min_lv": 27, "max_lv": 31, "weight": 22 },
			{ "species_id": "relicanth",  "min_lv": 27, "max_lv": 31, "weight": 20 },
			{ "species_id": "lileep",     "min_lv": 26, "max_lv": 30, "weight": 18 },
		],
		"super_paleo_rod": [
			{ "species_id": "spinosurge", "min_lv": 42, "max_lv": 46, "weight": 30 },
			{ "species_id": "armaldo",    "min_lv": 42, "max_lv": 46, "weight": 24 },
			{ "species_id": "kingdra",    "min_lv": 43, "max_lv": 47, "weight": 24 },
			{ "species_id": "milotic",    "min_lv": 43, "max_lv": 47, "weight": 22 },
		],
	},
	"splice_port": {
		"old_paleo_rod": [
			{ "species_id": "nautilore", "min_lv": 48, "max_lv": 54, "weight": 22 },
			{ "species_id": "thalassor", "min_lv": 48, "max_lv": 54, "weight": 18 },
			{ "species_id": "omanyte",   "min_lv": 48, "max_lv": 54, "weight": 22 },
			{ "species_id": "kabuto",    "min_lv": 48, "max_lv": 54, "weight": 20 },
			{ "species_id": "horsea",    "min_lv": 48, "max_lv": 54, "weight": 18 },
		],
		"good_paleo_rod": [
			{ "species_id": "relicanth", "min_lv": 56, "max_lv": 62, "weight": 28 },
			{ "species_id": "seadra",    "min_lv": 56, "max_lv": 62, "weight": 26 },
			{ "species_id": "lanturn",   "min_lv": 56, "max_lv": 62, "weight": 24 },
			{ "species_id": "feebas",    "min_lv": 55, "max_lv": 60, "weight": 22 },
		],
		"super_paleo_rod": [
			{ "species_id": "spinosurge", "min_lv": 64, "max_lv": 70, "weight": 26 },
			{ "species_id": "milotic",    "min_lv": 65, "max_lv": 72, "weight": 22 },
			{ "species_id": "kingdra",    "min_lv": 65, "max_lv": 72, "weight": 20 },
			{ "species_id": "lapras",     "min_lv": 65, "max_lv": 72, "weight": 18 },
			{ "species_id": "kabutops",   "min_lv": 64, "max_lv": 70, "weight": 14 },
		],
	},
	"bogstilt": {
		"old_paleo_rod": [
			{ "species_id": "nautilore", "min_lv": 18, "max_lv": 22, "weight": 26 },
			{ "species_id": "thalassor", "min_lv": 18, "max_lv": 22, "weight": 24 },
			{ "species_id": "omanyte",   "min_lv": 19, "max_lv": 22, "weight": 25 },
			{ "species_id": "kabuto",    "min_lv": 19, "max_lv": 22, "weight": 25 },
		],
		"good_paleo_rod": [
			{ "species_id": "thalassor",  "min_lv": 26, "max_lv": 32, "weight": 24 },
			{ "species_id": "relicanth",  "min_lv": 27, "max_lv": 32, "weight": 24 },
			{ "species_id": "anorith",    "min_lv": 26, "max_lv": 31, "weight": 20 },
			{ "species_id": "lileep",     "min_lv": 26, "max_lv": 31, "weight": 18 },
			{ "species_id": "spinosurge", "min_lv": 28, "max_lv": 33, "weight": 14 },
		],
		"super_paleo_rod": [
			{ "species_id": "spinosurge", "min_lv": 42, "max_lv": 48, "weight": 30 },
			{ "species_id": "armaldo",    "min_lv": 42, "max_lv": 48, "weight": 24 },
			{ "species_id": "omastar",    "min_lv": 42, "max_lv": 48, "weight": 24 },
			{ "species_id": "kabutops",   "min_lv": 42, "max_lv": 48, "weight": 22 },
		],
	},
	"drakeperch": {
		"old_paleo_rod": [
			{ "species_id": "thalassor", "min_lv": 42, "max_lv": 48, "weight": 34 },
			{ "species_id": "nautilore", "min_lv": 42, "max_lv": 48, "weight": 30 },
			{ "species_id": "relicanth", "min_lv": 44, "max_lv": 49, "weight": 36 },
		],
		"good_paleo_rod": [
			{ "species_id": "spinosurge", "min_lv": 52, "max_lv": 58, "weight": 30 },
			{ "species_id": "omastar",    "min_lv": 52, "max_lv": 58, "weight": 25 },
			{ "species_id": "kabutops",   "min_lv": 52, "max_lv": 58, "weight": 25 },
			{ "species_id": "lanturn",    "min_lv": 52, "max_lv": 58, "weight": 20 },
		],
		"super_paleo_rod": [
			{ "species_id": "spinosurge", "min_lv": 62, "max_lv": 68, "weight": 30 },
			{ "species_id": "lapras",     "min_lv": 62, "max_lv": 68, "weight": 24 },
			{ "species_id": "milotic",    "min_lv": 63, "max_lv": 69, "weight": 24 },
			{ "species_id": "gyarados",   "min_lv": 63, "max_lv": 69, "weight": 22 },
		],
	},
}

@export var auto_launch_battle: bool = true

var state: State = State.IDLE
var active_rod_id: String = ""
var last_outcome: String = ""
var last_message: String = ""
var last_battle_context: Dictionary = {}

var _zone: Node2D = null
var _player: OverworldPlayer = null
var _water_pos: Vector2 = Vector2.ZERO
var _wait_timer: float = 0.0
var _bite_timer: float = 0.0
var _dot_timer: float = 0.0
var _dot_count: int = 1
var _ui_layer: CanvasLayer = null
var _pill_panel: PanelContainer = null
var _pill_label: Label = null
var _bobber_2d: _Bobber2DVisual = null
var _toast_timer: SceneTreeTimer = null


func is_active() -> bool:
	return state != State.IDLE


func show_water_hint(zone: Node2D, custom_text: String = NO_ROD_WATER_HINT) -> void:
	_zone = zone
	last_message = custom_text
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	_show_status_pill(custom_text, Color(0.24, 0.88, 1.0), 3.4)


func try_start_fishing(player: OverworldPlayer, zone: Node2D, requested_rod_id: String = "") -> Dictionary:
	if state != State.IDLE:
		return { "ok": false, "reason": "already_fishing" }
	if player == null or not is_instance_valid(player) or zone == null or not is_instance_valid(zone):
		return { "ok": false, "reason": "missing_actor" }
	if player.is_sitting or player.is_sleeping or player.is_grappling:
		return { "ok": false, "reason": "player_busy" }

	var water_pt: Vector2 = _find_water_target(player, zone)
	if not water_pt.is_finite():
		last_message = "Face a shoreline, pond, or pier edge to cast your Paleo-Rod."
		_show_status_pill(last_message, Color(0.76, 0.82, 0.90), 2.2)
		return { "ok": false, "reason": "no_water" }

	var rod_id := requested_rod_id.strip_edges().to_lower()
	if rod_id.is_empty() or not GameState.has_fishing_rod(rod_id):
		rod_id = GameState.get_best_fishing_rod_id()
	if rod_id.is_empty():
		show_water_hint(zone, NO_ROD_WATER_HINT)
		return { "ok": false, "reason": "no_rod", "message": NO_ROD_WATER_HINT }

	_zone = zone
	_player = player
	_water_pos = water_pt
	active_rod_id = rod_id
	last_outcome = ""
	last_battle_context = {}

	state = State.WAITING
	_wait_timer = randf_range(BITE_WAIT_MIN_SEC, BITE_WAIT_MAX_SEC)
	_bite_timer = 0.0
	_dot_timer = 0.0
	_dot_count = 1

	player.set_movement_locked(true)
	if AudioManager != null:
		AudioManager.play_sfx("ledge_hop", 0.04, -3.0)

	_spawn_bobber_visuals(_water_pos)
	var rod_name := _get_rod_display_name(active_rod_id)
	last_message = "Casting %s..." % rod_name
	_show_status_pill("Casting %s ." % rod_name, Color(0.24, 0.92, 1.0), 0.0)
	fishing_started.emit(active_rod_id, _water_pos)
	return { "ok": true, "rod_id": active_rod_id, "water_pos": _water_pos }


func _find_water_target(player: OverworldPlayer, zone: Node2D) -> Vector2:
	if zone.has_method("get_fishing_water_point"):
		var pt: Variant = zone.call("get_fishing_water_point", player)
		if pt is Vector2:
			return pt as Vector2
	return Vector2.INF


func _process(delta: float) -> void:
	if state == State.WAITING:
		_wait_timer -= delta
		_dot_timer += delta
		if _dot_timer >= 0.36:
			_dot_timer = 0.0
			_dot_count = (_dot_count % 3) + 1
			var dots := ".".repeat(_dot_count)
			if is_instance_valid(_pill_label):
				_pill_label.text = "%s  %s" % [_get_rod_display_name(active_rod_id).to_upper(), dots]
		if _wait_timer <= 0.0:
			_trigger_bite()
	elif state == State.BITE_WINDOW:
		_bite_timer -= delta
		if _bite_timer <= 0.0:
			_fail_fishing("too_late", "It got away!")


func _unhandled_input(event: InputEvent) -> void:
	if state != State.WAITING and state != State.BITE_WINDOW:
		return
	var hook_pressed := event.is_action_pressed("ui_accept")
	if not hook_pressed and InputMap.has_action("interact"):
		hook_pressed = event.is_action_pressed("interact")
	if not hook_pressed and event is InputEventKey:
		var k := event as InputEventKey
		hook_pressed = k.pressed and not k.echo and (k.keycode == KEY_E or k.keycode == KEY_SPACE or k.keycode == KEY_Z or k.keycode == KEY_F)
	if hook_pressed:
		get_viewport().set_input_as_handled()
		press_hook_input(auto_launch_battle)
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_fail_fishing("cancelled", "Reeled the line back in.")


func force_trigger_bite_for_qa() -> void:
	if state == State.WAITING:
		_trigger_bite()


func expire_bite_window_for_qa() -> void:
	if state == State.BITE_WINDOW:
		_fail_fishing("too_late", "It got away!")


func _trigger_bite() -> void:
	state = State.BITE_WINDOW
	_bite_timer = HOOK_WINDOW_SEC
	if AudioManager != null:
		AudioManager.play_sfx("exclamation_alert", 0.04, -1.0)
		AudioManager.play_sfx("water_splash", 0.05, -2.5)
	_set_bobber_biting(true)
	_show_status_pill("!  A BITE! Press [E] or [SPACE]!", Color(1.0, 0.78, 0.22), 0.0)
	fishing_bite_triggered.emit(_water_pos)


func press_hook_input(launch_battle: bool = true) -> Dictionary:
	if state == State.WAITING:
		return _fail_fishing("too_early", "Not even a nibble...")
	if state != State.BITE_WINDOW:
		return { "ok": false, "outcome": "idle" }

	state = State.RESOLVING
	_set_bobber_biting(false)
	_clear_bobber_visuals()
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.05, -1.0)

	var zone_id: String = str(_zone.get("zone_id")) if is_instance_valid(_zone) and "zone_id" in _zone else "basalt_haven"
	var roll := FishingSystem.roll_aquatic_encounter(zone_id, active_rod_id)
	var encounter: Dictionary = roll["encounter"] as Dictionary
	var bonus_relic: Dictionary = roll["bonus_relic"] as Dictionary

	var bite_msg := "Oh! A bite! Hooked a wild %s!" % str(encounter.get("display_name", "creature"))
	if not bonus_relic.is_empty():
		var b_id := str(bonus_relic.get("item_id", ""))
		var b_lbl := str(bonus_relic.get("label", b_id))
		if GameState != null and not b_id.is_empty():
			GameState.bag[b_id] = int(GameState.bag.get(b_id, 0)) + 1
		bite_msg = "Oh! A bite! Reeled in %s + bonus %s!" % [str(encounter.get("display_name", "creature")), b_lbl]

	last_outcome = "hooked"
	last_message = bite_msg
	var battle_ctx: Dictionary = {
		"mode": "wild",
		"encounter": encounter,
		"zone_id": zone_id,
		"habitat_id": "tidepool_coast",
		"arena_theme": WATERFRONT_ARENA_THEME,
		"time_phase": TimeOfDayManager.current_phase if TimeOfDayManager != null else "day",
		"from_fishing": true,
		"rod_id": active_rod_id,
		"weather": int(GameState.current_overworld_weather) if GameState != null else 0,
	}
	last_battle_context = battle_ctx
	_show_status_pill(bite_msg, Color(0.32, 0.96, 0.68), 2.2)

	var saved_player := _player
	state = State.IDLE
	fishing_ended.emit("hooked", {
		"message": bite_msg,
		"encounter": encounter,
		"bonus_relic": bonus_relic,
		"battle_context": battle_ctx,
	})

	if launch_battle and GameState != null:
		GameState.launch_battle(battle_ctx, saved_player, "res://scenes/arena_battle.tscn")
	elif is_instance_valid(saved_player):
		saved_player.set_movement_locked(false)

	return {
		"ok": true,
		"outcome": "hooked",
		"message": bite_msg,
		"encounter": encounter,
		"bonus_relic": bonus_relic,
		"battle_context": battle_ctx,
	}


func _fail_fishing(outcome: String, msg: String) -> Dictionary:
	state = State.IDLE
	last_outcome = outcome
	last_message = msg
	_set_bobber_biting(false)
	_clear_bobber_visuals()
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, -4.0)
	if is_instance_valid(_player):
		_player.set_movement_locked(false)
	_show_status_pill(msg, Color(0.96, 0.46, 0.36), 2.0)
	fishing_ended.emit(outcome, { "message": msg })
	return { "ok": false, "outcome": outcome, "message": msg }


static func get_zone_rod_table(zone_id: String, rod_id: String) -> Array:
	var clean_z := zone_id.strip_edges().to_lower()
	var clean_r := FishingSystem.normalize_rod_id(rod_id)
	if not GameState.FISHING_RODS.has(clean_r):
		clean_r = "old_paleo_rod"
	var z_tbl: Dictionary = ZONE_FISHING_TABLES.get(clean_z, ZONE_FISHING_TABLES["basalt_haven"]) as Dictionary
	if z_tbl.has(clean_r):
		return z_tbl[clean_r] as Array
	return (ZONE_FISHING_TABLES["basalt_haven"] as Dictionary)[clean_r] as Array


static func roll_aquatic_encounter(zone_id: String, rod_id: String, force_bonus_relic: bool = false, hours_override: float = -1.0) -> Dictionary:
	var clean_r := FishingSystem.normalize_rod_id(rod_id)
	if not GameState.FISHING_RODS.has(clean_r):
		clean_r = "old_paleo_rod"
	var rod_meta: Dictionary = GameState.FISHING_RODS[clean_r] as Dictionary
	var base_table: Array = get_zone_rod_table(zone_id, clean_r)
	var table: Array[Dictionary] = HabitatEncounterTables.get_effective_fishing_pool(base_table, clean_r, hours_override)
	if table.is_empty():
		for raw_e in base_table:
			if raw_e is Dictionary:
				table.append(raw_e as Dictionary)

	var total_w := 0
	for entry in table:
		total_w += maxi(1, int(entry.get("weight", 10)))
	var pick := randi_range(1, maxi(1, total_w))
	var chosen: Dictionary = table[0]
	var acc := 0
	for entry in table:
		acc += maxi(1, int(entry.get("weight", 10)))
		if pick <= acc:
			chosen = entry
			break

	var sp_id := str(chosen.get("species_id", "nautilore")).strip_edges().to_lower()
	if HabitatEncounterTables.is_starter_species(sp_id) or (GameState != null and not GameState.has_species(sp_id)):
		push_warning("[FishingManager] Invalid or starter species '%s' in zone '%s' rod '%s' — substituting 'nautilore'." % [sp_id, zone_id, clean_r])
		sp_id = "nautilore"
	var min_lv := int(chosen.get("min_lv", 4))
	var max_lv := int(chosen.get("max_lv", 7))
	var lv := randi_range(min_lv, maxi(min_lv, max_lv))

	# Authentic Pokemon shiny chance scaled by Amber Rod tier (1.0x Old / 2.0x Good / 3.5x Super) + Shiny Charm / Amber Lure
	var rod_spec: Dictionary = FishingSystem.get_rod_spec(clean_r)
	var shiny_mult: float = maxf(1.0, float(rod_spec.get("shiny_mult", 1.0)))
	var rod_shiny_odds: int = maxi(1, int(round(float(GameState.SHINY_BASE_ODDS) / shiny_mult))) if GameState != null else 4096
	var extra_fish_rolls: int = 1 if (GameState != null and GameState.is_amber_lure_active()) else 0
	var is_shiny: bool = GameState.roll_shiny_odds(extra_fish_rolls, true, rod_shiny_odds) if GameState != null else ((randi() % rod_shiny_odds) == 0)

	var mon: Dictionary = GameState.create_creature(sp_id, lv)
	mon["is_shiny"] = is_shiny
	mon["time_phase"] = HabitatEncounterTables.get_active_phase(hours_override)
	mon["is_nocturnal_roll"] = HabitatEncounterTables.is_night_time(hours_override)
	var held_chance: float = float(rod_meta.get("held_relic_chance", 0.10)) + HabitatEncounterTables.get_nocturnal_held_item_bonus(hours_override)
	if randf() < held_chance:
		var h_pool: Array = HELD_ITEM_POOLS.get(clean_r, ["oran_sap_berry"]) as Array
		if not h_pool.is_empty():
			mon["held_item"] = str(h_pool[randi() % h_pool.size()])

	var bonus_relic: Dictionary = {}
	var bonus_chance: float = float(rod_meta.get("bonus_relic_chance", 0.12))
	if force_bonus_relic or randf() < bonus_chance:
		bonus_relic = (BONUS_AMBER_RELIC_POOL[randi() % BONUS_AMBER_RELIC_POOL.size()] as Dictionary).duplicate()

	return {
		"encounter": mon,
		"bonus_relic": bonus_relic,
		"rod_id": clean_r,
		"arena_theme": WATERFRONT_ARENA_THEME,
		"time_phase": mon["time_phase"],
	}


func _get_rod_display_name(rod_id: String) -> String:
	var meta: Dictionary = GameState.FISHING_RODS.get(rod_id, {}) as Dictionary
	return str(meta.get("display_name", "Paleo-Rod"))


func _spawn_bobber_visuals(water_pos: Vector2) -> void:
	_clear_bobber_visuals()
	if is_instance_valid(_zone):
		var hd_stage: Variant = _zone.get("hd2d_stage") if "hd2d_stage" in _zone else null
		if hd_stage != null and is_instance_valid(hd_stage) and hd_stage.has_method("show_fishing_bobber"):
			hd_stage.call("show_fishing_bobber", water_pos)
			return
		# 2D fallback bobber + ripples when zone renders in pure 2D
		_bobber_2d = _Bobber2DVisual.new()
		_bobber_2d.global_position = water_pos
		_zone.add_child(_bobber_2d)


func _set_bobber_biting(biting: bool) -> void:
	if is_instance_valid(_zone):
		var hd_stage: Variant = _zone.get("hd2d_stage") if "hd2d_stage" in _zone else null
		if hd_stage != null and is_instance_valid(hd_stage) and hd_stage.has_method("set_fishing_bite_state"):
			hd_stage.call("set_fishing_bite_state", biting)
	if is_instance_valid(_bobber_2d):
		_bobber_2d.is_biting = biting


func _clear_bobber_visuals() -> void:
	if is_instance_valid(_zone):
		var hd_stage: Variant = _zone.get("hd2d_stage") if "hd2d_stage" in _zone else null
		if hd_stage != null and is_instance_valid(hd_stage) and hd_stage.has_method("hide_fishing_bobber"):
			hd_stage.call("hide_fishing_bobber")
	if is_instance_valid(_bobber_2d):
		_bobber_2d.queue_free()
		_bobber_2d = null


func _show_status_pill(msg: String, border_col: Color, auto_hide_sec: float) -> void:
	if not is_inside_tree():
		return
	if not is_instance_valid(_ui_layer):
		_ui_layer = CanvasLayer.new()
		_ui_layer.name = "FishingStatusLayer"
		_ui_layer.layer = 72
		add_child(_ui_layer)

		_pill_panel = PanelContainer.new()
		_pill_panel.position = Vector2(22.0, 188.0)
		_pill_panel.size = Vector2(340.0, 34.0)
		_pill_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pill_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_ui_layer.add_child(_pill_panel)

		_pill_label = Label.new()
		_pill_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_pill_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_pill_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_pill_label.add_theme_font_size_override("font_size", 7)
		_pill_label.add_theme_color_override("font_color", Color(0.98, 0.97, 0.92))
		_pill_panel.add_child(_pill_label)

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.14, 0.95)
	sb.border_color = border_col
	sb.anti_aliasing = false
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(5)
	_pill_panel.add_theme_stylebox_override("panel", sb)
	_pill_label.text = msg
	_ui_layer.visible = true

	if auto_hide_sec > 0.0 and get_tree() != null:
		var expected := msg
		_toast_timer = get_tree().create_timer(auto_hide_sec)
		_toast_timer.timeout.connect(func() -> void:
			if state == State.IDLE and is_instance_valid(_ui_layer) and is_instance_valid(_pill_label) and _pill_label.text == expected:
				_ui_layer.visible = false
		)
		if state == State.IDLE:
			HD2DDialogueBox.attach_dismiss_on_confirm(_ui_layer, null, func() -> void:
				if state == State.IDLE and is_instance_valid(_ui_layer):
					_ui_layer.visible = false
			)
	elif is_instance_valid(_ui_layer):
		var old_catcher := _ui_layer.get_node_or_null("_BannerDismissCatcher")
		if is_instance_valid(old_catcher):
			old_catcher.queue_free()


class _Bobber2DVisual extends Node2D:
	var is_biting: bool = false
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		z_index = 9

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var r1 := fmod(_t * 14.0, 14.0) + 3.0
		var a1 := clampf(1.0 - (r1 - 3.0) / 14.0, 0.0, 1.0)
		draw_arc(Vector2.ZERO, r1, 0.0, TAU, 20, Color(0.86, 0.96, 1.0, a1 * 0.85), 1.2)
		var y_off := 3.5 + sin(_t * 36.0) * 1.6 if is_biting else sin(_t * 4.2) * 1.2
		draw_circle(Vector2(0.0, y_off), 4.0, Color(0.95, 0.96, 0.95))
		draw_arc(Vector2(0.0, y_off), 4.0, PI, TAU, 12, Color(0.92, 0.18, 0.18), 3.0)
		draw_arc(Vector2(0.0, y_off), 4.2, 0.0, TAU, 16, Color(0.06, 0.08, 0.12), 1.0)

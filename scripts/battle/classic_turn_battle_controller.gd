class_name ClassicTurnBattleController
extends CanvasLayer

## Authentic Classic Pokémon / Pokémon Infinite Fusion Turn-Based Battle Engine & Carved-Bronze UI
## (res://scripts/battle/classic_turn_battle_controller.gd).
##
## Mounted inside ArenaBattleScene when TrainerSettings.is_turn_based_battle() is enabled
## (or toggled live mid-battle via the [TB/RT] button). Shares 100% of ArenaBattleScene's
## HD-2D 3D stage, sprites (including custom Infinite Fusion sprites & shinies), move VFX,
## signature animations, audio/cries, catching, Bag, XP/Level-Up/Evolution, and story hooks.
##
## Classic Pokémon Rules Implemented:
##  - 4-option command menu: FIGHT / BAG / POKéMON / RUN + 2x2 Move Grid with Type, Category, PP & Effectiveness
##  - Full PP tracking per party member & Struggle when all moves reach 0 PP
##  - Official Priority brackets (+6 Switch/Item/Run, +4 Protect, +3 Fake Out, +2 Extreme Speed, +1 Quick Attack/Prankster, 0 Normal, -6 Roar)
##  - Speed order with Stat Stages (-6..+6), Paralysis (0.5x), Tailwind (2x), Weather Speed Abilities (2x), Choice Scarf (1.5x), Trick Room reversal & 50/50 speed ties
##  - Turn-based Status Checks: Sleep (1-3 turns), Freeze (20% thaw / Fire move instant thaw), Paralysis (25% full para), Flinch (same-turn interrupt)
##  - Two-turn moves (Fly / Dig / Dive / Phantom Force), Fake Out (turn 1 only), Sucker Punch (foe attacking move), Protect consecutive decay
##  - End-of-Turn classic order: Weather (5/8 turns) -> Terrain (5/8 turns) -> Leftovers/Black Sludge/Speed Boost/Shed Skin -> Burn/Poison/Toxic ramp -> Perish Song -> Wish -> Primal Charge
##  - Full 1v1 Singles, 2v2 Doubles (per-slot actions + target cycling), and 1v3 Story Trio Boss support
##  - Authentic Gen 3-9 Wild Run formula (Speed + attempts + Run Away / Smoke Ball + trap checks)

signal turn_started(turn_number: int)
signal turn_completed(turn_number: int)
signal menu_state_changed(state_name: String)
signal pivot_choice_selected(party_idx: int)

enum MenuState {
	HIDDEN,
	MAIN,
	FIGHT,
	PARTY,
	EXECUTING,
}

const CLASSIC_PP_BY_ID: Dictionary = {
	"tackle": 35, "scratch": 35, "pound": 35, "quick_attack": 30, "growl": 40, "leer": 30, "tail_whip": 30,
	"ember": 25, "water_gun": 25, "vine_whip": 25, "thunder_shock": 30, "gust": 35, "bite": 25,
	"aqua_jet": 20, "bullet_punch": 30, "ice_shard": 30, "mach_punch": 30, "shadow_sneak": 30,
	"extreme_speed": 5, "fake_out": 10, "sucker_punch": 5, "protect": 10, "detect": 5,
	"spiky_shield": 10, "burning_bulwark": 10, "endure": 10, "substitute": 10,
	"swords_dance": 20, "dragon_dance": 20, "calm_mind": 20, "nasty_plot": 20, "shell_smash": 15,
	"bulk_up": 20, "iron_defense": 15, "amnesia": 20, "agility": 30, "focus_energy": 30,
	"recover": 5, "roost": 5, "synthesis": 5, "moonlight": 5, "morning_sun": 5, "soft_boiled": 5, "wish": 10,
	"will_o_wisp": 15, "thunder_wave": 20, "toxic": 10, "sleep_powder": 15, "spore": 15, "hypnosis": 20,
	"stealth_rock": 20, "spikes": 20, "toxic_spikes": 20, "sticky_web": 20, "rapid_spin": 40, "defog": 15,
	"reflect": 20, "light_screen": 30, "aurora_veil": 20, "tailwind": 15, "trick_room": 5,
	"sunny_day": 5, "rain_dance": 5, "sandstorm": 10, "snowscape": 10, "hail": 10,
	"taunt": 20, "encore": 5, "haze": 30, "perish_song": 5, "destiny_bond": 5, "heal_bell": 5,
	"u_turn": 20, "volt_switch": 20, "flip_turn": 20, "parting_shot": 20, "baton_pass": 40, "roar": 20, "whirlwind": 20,
	"flamethrower": 15, "surf": 15, "thunderbolt": 15, "ice_beam": 15, "energy_ball": 10, "psychic": 10,
	"shadow_ball": 15, "dark_pulse": 15, "flash_cannon": 10, "moonblast": 15, "sludge_bomb": 10,
	"earth_power": 10, "aura_sphere": 20, "air_slash": 15, "bug_buzz": 10, "dragon_pulse": 10,
	"earthquake": 10, "stone_edge": 5, "rock_slide": 10, "close_combat": 5, "flare_blitz": 15,
	"dragon_claw": 15, "outrage": 10, "crunch": 15, "iron_head": 15, "play_rough": 10,
	"knock_off": 20, "x_scissor": 15, "leaf_blade": 15, "waterfall": 15, "liquidation": 10,
	"fire_blast": 5, "hydro_pump": 5, "thunder": 10, "blizzard": 5, "draco_meteor": 5, "hyper_beam": 5,
	"fly": 15, "dig": 10, "dive": 10, "phantom_force": 10,
}

var arena_scene: Node = null
var active: bool = false
var menu_state: int = MenuState.HIDDEN
var _roamer_warned := false
var turn_number: int = 1
var is_executing_turn: bool = false
var instant_turn_pacing: bool = false

# Per-battle classic Pokémon trackers
var _pp_by_party_idx: Dictionary = {}        # party_idx -> { move_id: int }
var _enemy_pp_by_slot: Dictionary = {}       # enemy_slot_key -> { move_id: int }
var _battler_state: Dictionary = {}          # instance_id -> { turns_on_field, sleep_turns, flinched, protect_active, two_turn_move, two_turn_target, toxic_n, taunt_turns, encore_turns, encore_move_id, perish_count }
var _weather_turns_left: int = 0
var _terrain_turns_left: int = 0
var _tracked_weather_id: int = 0
var _tracked_terrain_id: int = 0
var _trick_room_turns_left: int = 0
var _side_screens_turns: Dictionary = { "player": {}, "enemy": {} } # screen_name -> turns_left
var _side_wish_turns: Dictionary = { "player": {}, "enemy": {} }    # { turns: int, heal: int }
var _escape_attempts: int = 0

# Doubles (2v2) action selection buffer
var _selecting_player_slot: int = 0
var _queued_player_actions: Array[Dictionary] = []
var _queued_primal_for_slot: Dictionary = {} # slot_idx -> bool
var _selected_target_enemy_slot: int = 0
var _forced_faint_switch: bool = false
var _forced_faint_slot: int = 0
var _awaiting_pivot_switch: bool = false
var _pending_pivot_request: Dictionary = {}
var force_interactive_pivot_in_tests: bool = false
var _last_forced_switch_result: String = "" # "" | "switched" | "wild_flee" | "failed"
var _enemy_replaced_this_turn: Dictionary = {}
var _player_replaced_this_turn: Dictionary = {}
var _pending_sendout_announce: Array[String] = []

# Selection cursor indices for crisp keyboard/gamepad navigation
var _main_cursor: int = 0
var _move_cursor: int = 0
var _party_cursor: int = 0
var _advance_requested: bool = false
var _blink_t: float = 0.0

# UI nodes (Carved-Bronze HD-2D 9-slice, strict TEXTURE_FILTER_NEAREST)
var _root: Control = null
var _dock_main: Control = null
var _msg_panel: PanelContainer = null
var _msg_label: Label = null
var _msg_arrow: Label = null
var _cmd_panel: PanelContainer = null
var _cmd_buttons: Array[Button] = []

var _dock_fight: Control = null
var _move_grid_panel: PanelContainer = null
var _move_buttons: Array[Button] = []
var _move_meta: Array[Dictionary] = []
var _info_panel: PanelContainer = null
var _info_type_lbl: Label = null
var _info_stats_lbl: Label = null
var _info_extra_lbl: Label = null
var _primal_toggle_btn: Button = null
var _fight_back_btn: Button = null
var _target_cycle_btn: Button = null

var _dock_exec: PanelContainer = null
var _exec_label: Label = null
var _exec_arrow: Label = null

var _party_overlay: PanelContainer = null
var _party_title_lbl: Label = null
var _party_buttons: Array[Button] = []
var _party_indices: Array[int] = []
var _party_cancel_btn: Button = null


func _ready() -> void:
	layer = 34
	process_mode = Node.PROCESS_MODE_PAUSABLE
	instant_turn_pacing = DisplayServer.get_name() == "headless"
	_build_ui()
	visible = false


func bind_scene(scene: Node) -> void:
	arena_scene = scene


func _exit_tree() -> void:
	if GameState != null:
		GameState.turn_based_field_timers_paused = false


func is_forced_faint_switch() -> bool:
	return _forced_faint_switch


func is_awaiting_pivot_switch() -> bool:
	return _awaiting_pivot_switch


func queue_interactive_pivot_switch(outgoing: ArenaBattler, move_id: String, baton_payload: Dictionary = {}) -> void:
	_pending_pivot_request = {
		"outgoing": outgoing,
		"move_id": move_id.strip_edges().to_lower(),
		"baton_payload": baton_payload.duplicate(true),
	}


func party_member_needs_pp(party_idx: int) -> bool:
	if party_idx < 0 or party_idx >= GameState.party.size():
		return false
	if not _pp_by_party_idx.has(party_idx):
		return false
	var map: Dictionary = _pp_by_party_idx[party_idx] as Dictionary
	if map.is_empty():
		return false
	var p_moves: Array = GameState.party[party_idx].get("moves", []) as Array if GameState.party[party_idx].get("moves") is Array else []
	for raw_mid in p_moves:
		var mid := str(raw_mid).strip_edges().to_lower()
		if mid.is_empty() or not map.has(mid):
			continue
		var mv := MoveDatabase.get_move(mid)
		if mv != null and int(map[mid]) < get_max_pp_for_move(mv):
			return true
	return false


func _sync_hud_field_turns() -> void:
	if is_instance_valid(arena_scene) and is_instance_valid(arena_scene.battle_hud):
		arena_scene.battle_hud.set_turn_based_field_turns(_weather_turns_left, _terrain_turns_left)


func _sync_doubles_focus_plate() -> void:
	if is_instance_valid(arena_scene) and is_instance_valid(arena_scene.pb_engine) and arena_scene.pb_engine.is_doubles():
		arena_scene.pb_engine.focused_player_slot = _selecting_player_slot
		if is_instance_valid(arena_scene._hud_plates_canvas):
			arena_scene._hud_plates_canvas.queue_redraw()


func activate(initial_message: String = "") -> void:
	_escape_attempts = 0
	if arena_scene == null or not is_instance_valid(arena_scene):
		return
	active = true
	visible = true
	is_executing_turn = false
	_forced_faint_switch = false
	_awaiting_pivot_switch = false
	_pending_pivot_request.clear()
	_queued_player_actions.clear()
	_queued_primal_for_slot.clear()
	if is_instance_valid(arena_scene.battle_controller):
		arena_scene.battle_controller.defer_player_pivot_to_classic = true
	_selecting_player_slot = _first_alive_player_slot()
	_selected_target_enemy_slot = _first_alive_enemy_slot()
	if GameState != null:
		GameState.turn_based_field_timers_paused = true
	_ensure_all_battlers_initialized()
	sync_timers_from_realtime()
	if is_instance_valid(arena_scene.battle_hud):
		arena_scene.battle_hud.set_turn_based_mode(true, turn_number)
	_sync_hud_field_turns()
	_sync_doubles_focus_plate()
	var prompt := initial_message.strip_edges()
	if prompt.is_empty():
		prompt = _default_prompt_text()
	_show_main_menu(prompt)


func deactivate() -> void:
	active = false
	visible = false
	is_executing_turn = false
	_forced_faint_switch = false
	_awaiting_pivot_switch = false
	_pending_pivot_request.clear()
	if is_instance_valid(arena_scene) and is_instance_valid(arena_scene.battle_controller):
		arena_scene.battle_controller.defer_player_pivot_to_classic = false
	# Restore any Turn-Based 99s semi-invulnerable timers (Fly/Dig/Dive/Phantom Force)
	# and per-turn Endure/Protect timers before resuming Real-Time combat!
	for b in _get_active_player_battlers() + _get_active_enemy_battlers():
		if is_instance_valid(b):
			var bs := _get_bstate(b)
			if bs.get("two_turn_move") != null or b._untargetable_timer > 5.0:
				bs["two_turn_move"] = null
				bs["two_turn_target"] = null
				b._untargetable_timer = 0.0
				b._untargetable_move_id = ""
				_set_two_turn_sprite_hidden(b, false)
			_clear_transient_turn_flags(b)
	if GameState != null:
		GameState.turn_based_field_timers_paused = false
	_set_menu_state(MenuState.HIDDEN)
	if is_instance_valid(arena_scene) and is_instance_valid(arena_scene.battle_hud):
		arena_scene.battle_hud.set_turn_based_mode(false, turn_number)


func on_battle_ended() -> void:
	is_executing_turn = false
	_forced_faint_switch = false
	for b in _get_active_player_battlers() + _get_active_enemy_battlers():
		if is_instance_valid(b):
			b._untargetable_timer = 0.0
			_set_two_turn_sprite_hidden(b, false)
			_clear_transient_turn_flags(b)
	if GameState != null:
		GameState.turn_based_field_timers_paused = false
	_set_menu_state(MenuState.HIDDEN)
	visible = false


func _clear_transient_turn_flags(b: ArenaBattler) -> void:
	if not is_instance_valid(b):
		return
	b._protect_timer = 0.0
	b._endure_timer = 0.0
	b._spiky_shield_active = false
	b._burning_bulwark_active = false
	b._flinch_timer = 0.0


func _set_two_turn_sprite_hidden(b: ArenaBattler, vanished: bool) -> void:
	if not is_instance_valid(b):
		return
	b._two_turn_vanished = vanished
	if not is_instance_valid(arena_scene):
		return
	if is_instance_valid(arena_scene.pb_engine):
		for f in arena_scene.pb_engine.get_all_fighters():
			if is_instance_valid(f) and f.battler == b and is_instance_valid(f.billboard) and is_instance_valid(f.billboard.sprite):
				f.billboard.base_modulate.a = 0.22 if vanished else 1.0
				f.billboard.sprite.modulate.a = 0.22 if vanished else 1.0
				return


func sync_timers_from_realtime() -> void:
	## Converts any live Real-Time field/screen/status timers into Classic Turn-Based turn counters
	## so toggling RT -> TB never permanently freezes Reflect, Light Screen, Tailwind, Trick Room,
	## Wish, Taunt, Encore, Perish Song, or Destiny Bond!
	if GameState != null:
		for side_k in ["player", "enemy"]:
			var scr_map: Dictionary = _side_screens_turns[side_k] as Dictionary
			for sname in ["reflect", "light_screen", "aurora_veil", "tailwind"]:
				if GameState.has_side_screen(side_k, sname) and int(scr_map.get(sname, 0)) <= 0:
					scr_map[sname] = 4 if sname == "tailwind" else 5
			if GameState.pending_wishes.has(side_k) and (_side_wish_turns[side_k] as Dictionary).is_empty():
				var sw: Dictionary = GameState.pending_wishes[side_k] as Dictionary
				if float(sw.get("time_left", 0.0)) > 0.0 and int(sw.get("heal_amount", 0)) > 0:
					_side_wish_turns[side_k] = { "turns": 1, "heal": int(sw["heal_amount"]), "slot": 0 }
					GameState.pending_wishes[side_k] = {}
		if GameState.is_trick_room_active() and _trick_room_turns_left <= 0:
			_trick_room_turns_left = 5
	for b in _get_active_player_battlers() + _get_active_enemy_battlers():
		if not is_instance_valid(b):
			continue
		var bs := _get_bstate(b)
		if b._taunt_timer > 0.0 and int(bs.get("taunt_turns", 0)) <= 0:
			bs["taunt_turns"] = maxi(1, int(ceil(b._taunt_timer / 4.0)))
		if b._encore_timer > 0.0 and not b._encore_move_id.is_empty() and int(bs.get("encore_turns", 0)) <= 0:
			bs["encore_turns"] = maxi(1, int(ceil(b._encore_timer / 4.0)))
			bs["encore_move_id"] = b._encore_move_id
		if b._perish_count > 0 and int(bs.get("perish_count", 0)) <= 0:
			bs["perish_count"] = b._perish_count
		if b._destiny_bond_timer > 0.0:
			bs["destiny_bond"] = true
			b._destiny_bond_timer = 0.0
		if b._monarch_haste_timer > 0.0 and int(bs.get("monarch_haste_turns", 0)) <= 0:
			bs["monarch_haste_turns"] = 2


func set_capture_sequence_hidden(hidden: bool) -> void:
	if not active:
		return
	visible = not hidden


func on_battler_vitals_synced(b: ArenaBattler) -> void:
	if not is_instance_valid(b):
		return
	var bs := _get_bstate(b)
	if b.status != ArenaBattler.StatusCondition.SLEEP:
		bs["sleep_turns"] = 0
	if b.status != ArenaBattler.StatusCondition.BADLY_POISONED:
		bs["toxic_n"] = 1
	if active and not is_executing_turn and menu_state == MenuState.FIGHT:
		_refresh_move_grid()


func restore_all_pp_for_party(party_idx: int) -> void:
	if party_idx < 0:
		return
	if _pp_by_party_idx.has(party_idx):
		var map: Dictionary = _pp_by_party_idx[party_idx] as Dictionary
		map.clear()
	for i in range(_get_active_player_battlers().size()):
		var pb := _get_active_player_battlers()[i]
		if is_instance_valid(pb) and pb.party_index == party_idx:
			_ensure_pp_initialized(pb, true, i)


func _is_any_extreme_weather_active() -> bool:
	for b in _get_active_player_battlers() + _get_active_enemy_battlers():
		if is_instance_valid(b) and b.hp > 0:
			var ab := b.ability.strip_edges().to_lower()
			if ab in ["desolate_land", "primordial_sea", "delta_stream"]:
				return true
	return false


func _sync_entry_field_turn_counters(b: ArenaBattler) -> void:
	if not is_instance_valid(b):
		return
	var hitem := b.get_held_item_id()
	if _is_any_extreme_weather_active():
		_weather_turns_left = 0
		_tracked_weather_id = GameState.active_weather
	elif GameState.active_weather != GameState.Weather.NONE and (_weather_turns_left <= 0 or GameState.active_weather != _tracked_weather_id):
		var ext_w := (GameState.active_weather == GameState.Weather.SUN and hitem == "heat_rock") \
			or (GameState.active_weather == GameState.Weather.RAIN and hitem == "damp_rock") \
			or (GameState.active_weather == GameState.Weather.SANDSTORM and hitem == "smooth_rock") \
			or (GameState.active_weather == GameState.Weather.SNOW and hitem == "icy_rock")
		_weather_turns_left = 8 if ext_w else 5
		_tracked_weather_id = GameState.active_weather
	elif GameState.active_weather == GameState.Weather.NONE:
		_tracked_weather_id = GameState.Weather.NONE
	if GameState.active_terrain != GameState.Terrain.NONE and (_terrain_turns_left <= 0 or GameState.active_terrain != _tracked_terrain_id):
		_terrain_turns_left = 8 if hitem == "terrain_extender" else 5
		_tracked_terrain_id = GameState.active_terrain
	elif GameState.active_terrain == GameState.Terrain.NONE:
		_tracked_terrain_id = GameState.Terrain.NONE
	_sync_hud_field_turns()


func on_battler_switched_in(b: ArenaBattler, is_player_side: bool, slot_idx: int = 0) -> void:
	if not is_instance_valid(b):
		return
	b.turn_based_mode = active
	b.pb_ranked_rules_enabled = not active
	_reset_battler_turn_state(b)
	_ensure_pp_initialized(b, is_player_side, slot_idx)
	_sync_entry_field_turn_counters(b)
	if is_executing_turn:
		if is_player_side:
			_player_replaced_this_turn[slot_idx] = true
		else:
			_enemy_replaced_this_turn[slot_idx] = true
	if active and not is_executing_turn and menu_state in [MenuState.MAIN, MenuState.FIGHT]:
		_refresh_move_grid()
		_set_main_message(_default_prompt_text())


func on_enemy_trainer_sendout_finished(sent_name: String, slot_idx: int = 0) -> void:
	if not active or not is_instance_valid(arena_scene) or arena_scene._battle_over:
		return
	_ensure_all_battlers_initialized()
	_selected_target_enemy_slot = _first_alive_enemy_slot()
	if is_executing_turn:
		_enemy_replaced_this_turn[slot_idx] = true
		var t_nm := str(arena_scene._battle_context.get("trainer_name", "Trainer")).strip_edges()
		if t_nm.is_empty():
			t_nm = "Foe"
		_pending_sendout_announce.append("%s sent out %s!" % [t_nm, sent_name.to_upper()])
	else:
		_begin_next_turn("Foe sent out %s! %s" % [sent_name.to_upper(), _default_prompt_text()])


func open_forced_faint_switch(slot_idx: int = 0) -> void:
	if not active or not is_instance_valid(arena_scene) or arena_scene._battle_over:
		return
	_forced_faint_switch = true
	_forced_faint_slot = slot_idx
	# If mid-turn narration is actively playing, defer opening the party overlay until the beat finishes
	# so faint/sendout text is never hidden and the player cannot trigger concurrent switch coroutines!
	if not is_executing_turn:
		_open_party_menu(true)


func _find_next_fainted_player_slot_needing_replacement() -> int:
	if not is_instance_valid(arena_scene) or arena_scene._battle_over:
		return -1
	var p_list := _get_active_player_battlers()
	var active_p_idxs: Array[int] = []
	for pb in p_list:
		if is_instance_valid(pb) and pb.hp > 0 and pb.party_index >= 0:
			active_p_idxs.append(pb.party_index)
	var has_bench := false
	for pi in range(GameState.party.size()):
		if active_p_idxs.has(pi):
			continue
		if bool(GameState.party[pi].get("is_egg", false)):
			continue
		if int(GameState.party[pi].get("hp", 0)) > 0:
			has_bench = true
			break
	if not has_bench:
		return -1
	for si in range(p_list.size()):
		if is_instance_valid(p_list[si]) and p_list[si].hp <= 0:
			return si
	return -1


func on_player_bag_item_used(item_id: String, party_idx: int) -> void:
	if not active or is_executing_turn or not is_instance_valid(arena_scene) or arena_scene._battle_over:
		return
	var item_label := item_id.replace("_", " ").to_upper()
	var mon_name := "your partner"
	if party_idx >= 0 and party_idx < GameState.party.size():
		mon_name = str(GameState.party[party_idx].get("display_name", "partner")).to_upper()
	var act := {
		"kind": "bag_item",
		"is_player": true,
		"slot": _selecting_player_slot,
		"item_id": item_id,
		"item_label": item_label,
		"target_name": mon_name,
		"priority": 6,
	}
	_submit_player_action(act)


func on_player_ball_broke_free(ball_name: String, wild_name: String) -> void:
	if not active or is_executing_turn or not is_instance_valid(arena_scene) or arena_scene._battle_over:
		return
	var act := {
		"kind": "ball_failed",
		"is_player": true,
		"slot": _selecting_player_slot,
		"ball_name": ball_name,
		"wild_name": wild_name,
		"priority": 6,
	}
	_submit_player_action(act)


func get_max_pp_for_move(mv: MoveVFXData) -> int:
	if mv == null:
		return 15
	var mid := mv.move_id.strip_edges().to_lower()
	if CLASSIC_PP_BY_ID.has(mid):
		return int(CLASSIC_PP_BY_ID[mid])
	if mv.category == MoveVFXData.Category.STATUS:
		return 10 if mv.heal_percent > 0.0 else 15
	if mv.power >= 110:
		return 5
	if mv.power >= 85:
		return 10
	if mv.power >= 65:
		return 15
	return 25


func get_current_pp(b: ArenaBattler, is_player_side: bool, slot_idx: int, mv: MoveVFXData) -> int:
	if mv == null:
		return 0
	if mv.move_id == "struggle":
		return 1
	var map := _get_pp_map(b, is_player_side, slot_idx)
	var mid := mv.move_id.strip_edges().to_lower()
	if not map.has(mid):
		map[mid] = get_max_pp_for_move(mv)
	return int(map[mid])


func _consume_pp(b: ArenaBattler, is_player_side: bool, slot_idx: int, mv: MoveVFXData, target: ArenaBattler = null) -> void:
	if mv == null or mv.move_id == "struggle":
		return
	var map := _get_pp_map(b, is_player_side, slot_idx)
	var mid := mv.move_id.strip_edges().to_lower()
	var cur := get_current_pp(b, is_player_side, slot_idx, mv)
	var cost := 2 if (is_instance_valid(target) and target.has_ability("pressure")) else 1
	map[mid] = maxi(0, cur - cost)


func _get_pp_map(b: ArenaBattler, is_player_side: bool, slot_idx: int) -> Dictionary:
	if is_player_side and is_instance_valid(b) and b.party_index >= 0:
		if not _pp_by_party_idx.has(b.party_index):
			_pp_by_party_idx[b.party_index] = {}
		return _pp_by_party_idx[b.party_index] as Dictionary
	var key := "%s_%d_%s" % ["p" if is_player_side else "e", slot_idx, b.species_id if is_instance_valid(b) else "x"]
	if not _enemy_pp_by_slot.has(key):
		_enemy_pp_by_slot[key] = {}
	return _enemy_pp_by_slot[key] as Dictionary


func _ensure_pp_initialized(b: ArenaBattler, is_player_side: bool, slot_idx: int) -> void:
	if not is_instance_valid(b):
		return
	var map := _get_pp_map(b, is_player_side, slot_idx)
	for mv in b.moves:
		if mv != null:
			var mid := mv.move_id.strip_edges().to_lower()
			if not map.has(mid):
				map[mid] = get_max_pp_for_move(mv)


func _get_bstate(b: ArenaBattler) -> Dictionary:
	var bid := b.get_instance_id()
	if not _battler_state.has(bid):
		_battler_state[bid] = {
			"turns_on_field": 0,
			"sleep_turns": 0,
			"flinched": false,
			"protect_active": false,
			"two_turn_move": null,
			"two_turn_target": null,
			"toxic_n": 1,
			"taunt_turns": 0,
			"encore_turns": 0,
			"encore_move_id": "",
			"perish_count": 0,
			"destiny_bond": false,
			"monarch_haste_turns": 0,
		}
	return _battler_state[bid] as Dictionary


func _reset_battler_turn_state(b: ArenaBattler) -> void:
	if not is_instance_valid(b):
		return
	var bid := b.get_instance_id()
	_battler_state[bid] = {
		"turns_on_field": 0,
		"sleep_turns": (randi_range(1, 3) if b.status == ArenaBattler.StatusCondition.SLEEP else 0),
		"flinched": false,
		"protect_active": false,
		"two_turn_move": null,
		"two_turn_target": null,
		"toxic_n": 1,
		"taunt_turns": 0,
		"encore_turns": 0,
		"encore_move_id": "",
		"perish_count": 0,
		"destiny_bond": false,
		"monarch_haste_turns": 0,
	}


func _ensure_all_battlers_initialized() -> void:
	if not is_instance_valid(arena_scene):
		return
	var p_list := _get_active_player_battlers()
	for i in range(p_list.size()):
		var b := p_list[i]
		b.turn_based_mode = true
		b.pb_ranked_rules_enabled = false
		_ensure_pp_initialized(b, true, i)
		_get_bstate(b)
		_sync_entry_field_turn_counters(b)
	var e_list := _get_active_enemy_battlers()
	for j in range(e_list.size()):
		var eb := e_list[j]
		eb.turn_based_mode = true
		eb.pb_ranked_rules_enabled = false
		_ensure_pp_initialized(eb, false, j)
		_get_bstate(eb)
		_sync_entry_field_turn_counters(eb)


func _get_active_player_battlers() -> Array[ArenaBattler]:
	var out: Array[ArenaBattler] = []
	if not is_instance_valid(arena_scene):
		return out
	if is_instance_valid(arena_scene.pb_engine) and arena_scene.pb_engine.is_doubles():
		for pf in arena_scene.pb_engine.player_fighters:
			if is_instance_valid(pf) and is_instance_valid(pf.battler):
				out.append(pf.battler)
		if not out.is_empty():
			return out
	if is_instance_valid(arena_scene.player_battler):
		out.append(arena_scene.player_battler)
	return out


func _get_active_enemy_battlers() -> Array[ArenaBattler]:
	var out: Array[ArenaBattler] = []
	if not is_instance_valid(arena_scene):
		return out
	if is_instance_valid(arena_scene.pb_engine) and arena_scene.pb_engine.is_multi_enemy_format():
		for ef in arena_scene.pb_engine.enemy_fighters:
			if is_instance_valid(ef) and is_instance_valid(ef.battler):
				out.append(ef.battler)
		if not out.is_empty():
			return out
	if is_instance_valid(arena_scene.enemy_battler):
		out.append(arena_scene.enemy_battler)
	return out


func _first_alive_player_slot() -> int:
	var list := _get_active_player_battlers()
	for i in range(list.size()):
		if is_instance_valid(list[i]) and list[i].hp > 0:
			return i
	return 0


func _first_alive_enemy_slot() -> int:
	var list := _get_active_enemy_battlers()
	for i in range(list.size()):
		if is_instance_valid(list[i]) and list[i].hp > 0:
			return i
	return 0


func _current_selecting_battler() -> ArenaBattler:
	var list := _get_active_player_battlers()
	if _selecting_player_slot >= 0 and _selecting_player_slot < list.size():
		return list[_selecting_player_slot]
	return arena_scene.player_battler if is_instance_valid(arena_scene) else null


func _current_target_enemy() -> ArenaBattler:
	var list := _get_active_enemy_battlers()
	if _selected_target_enemy_slot >= 0 and _selected_target_enemy_slot < list.size():
		var cand := list[_selected_target_enemy_slot]
		if is_instance_valid(cand) and cand.hp > 0:
			return cand
	_selected_target_enemy_slot = _first_alive_enemy_slot()
	if _selected_target_enemy_slot < list.size():
		return list[_selected_target_enemy_slot]
	return arena_scene.enemy_battler if is_instance_valid(arena_scene) else null


func _clean_mon_name(b: ArenaBattler) -> String:
	if not is_instance_valid(b):
		return "POKéMON"
	var raw := b.display_name.strip_edges()
	if raw.to_lower().begins_with("wild "):
		raw = raw.substr(5).strip_edges()
	return raw.to_upper()


func _format_battler_label(b: ArenaBattler, is_player_side: bool) -> String:
	var nm := _clean_mon_name(b)
	if is_player_side:
		return nm
	var is_wild := true
	if is_instance_valid(arena_scene):
		var mode := str(arena_scene._battle_context.get("mode", "wild")).strip_edges().to_lower()
		is_wild = (mode != "trainer") and not bool(arena_scene._battle_context.get("is_trainer_battle", false))
	return ("Wild " + nm) if is_wild else ("Foe " + nm)


func _roamer_can_leave() -> bool:
	if not is_instance_valid(arena_scene) or not arena_scene.is_roamer_battle:
		return false
	var foe: ArenaBattler = arena_scene.enemy_battler
	return is_instance_valid(foe) and foe.hp > 0 and foe.get_trapping_ability_name().is_empty() and foe.status not in [ArenaBattler.StatusCondition.SLEEP, ArenaBattler.StatusCondition.FREEZE]


func _finish_classic_round() -> void:
	turn_completed.emit(turn_number)
	if turn_number >= 4 and _roamer_can_leave() and _roamer_warned:
		_set_menu_state(MenuState.EXECUTING)
		arena_scene.execute_roamer_escape()
		return
	turn_number += 1
	_roamer_warned = turn_number >= 4 and _roamer_can_leave()
	_begin_next_turn(_default_prompt_text())


func _default_prompt_text() -> String:
	if _roamer_warned and _roamer_can_leave():
		return "It will flee after this turn! Throw a ball or trap it."
	if turn_number % 4 == 0 and is_instance_valid(arena_scene) and is_instance_valid(arena_scene.triple_boss_controller):
		var guardian: TripleFusionBossController = arena_scene.triple_boss_controller
		if guardian.is_active():
			return "Incoming! %s" % MoveDatabase.get_move(guardian.tri_convergence_move).display_name
	var pb := _current_selecting_battler()
	var nm := _clean_mon_name(pb) if is_instance_valid(pb) else "PARTNER"
	var p_list := _get_active_player_battlers()
	if p_list.size() > 1:
		return "Slot %d — What will %s do?" % [_selecting_player_slot + 1, nm]
	return "What will %s do?" % nm


# ==============================================================================
# UI CONSTRUCTION (384x240 Carved-Bronze HD-2D Classic Pokémon Battle Bar)
# ==============================================================================

func _pt_sb(asset_stem: String, pad_h: float = 5.0, pad_v: float = 3.0) -> StyleBoxTexture:
	return MesozoicUIStyle.load_paleo_tech_stylebox(asset_stem, pad_h, pad_v, pad_h, pad_v)


func _classic_panel_sb(bg: Color = Color("#15161D"), border: Color = Color("#B8894F"), pad_h: int = 8, pad_v: int = 6) -> StyleBox:
	return MesozoicUIStyle.make_chamfered_card_9slice(bg, border, pad_h, pad_v, pad_v, false)


func _classic_card_sb(bg: Color, border: Color, recessed: bool = false) -> StyleBox:
	return MesozoicUIStyle.make_chamfered_card_9slice(bg, border, 4, 2, 2, recessed)


func _attach_classic_frame_trim(panel: PanelContainer) -> void:
	## Draws subtle carved-bronze outer corner L-brackets, specular top rail, and warm amber corner rivets
	## flush on the panel's outer border (outside content margins) so it NEVER overlaps inner text or buttons!
	if not is_instance_valid(panel):
		return
	panel.draw.connect(func() -> void:
		var s := panel.size
		if s.x < 16.0 or s.y < 12.0:
			return
		panel.draw_line(Vector2(7.0, 1.5), Vector2(s.x - 7.0, 1.5), Color(1.0, 0.92, 0.68, 0.24), 0.9)
		panel.draw_line(Vector2(7.0, s.y - 1.8), Vector2(s.x - 7.0, s.y - 1.8), Color(0.02, 0.02, 0.04, 0.50), 0.9)
		var br_c := Color("#D8A656")
		var bl := 5.5
		panel.draw_line(Vector2(1.5, 1.5), Vector2(1.5 + bl, 1.5), br_c, 1.0)
		panel.draw_line(Vector2(1.5, 1.5), Vector2(1.5, 1.5 + bl), br_c, 1.0)
		panel.draw_line(Vector2(s.x - 1.5, 1.5), Vector2(s.x - 1.5 - bl, 1.5), br_c, 1.0)
		panel.draw_line(Vector2(s.x - 1.5, 1.5), Vector2(s.x - 1.5, 1.5 + bl), br_c, 1.0)
		panel.draw_line(Vector2(1.5, s.y - 1.5), Vector2(1.5 + bl, s.y - 1.5), br_c, 1.0)
		panel.draw_line(Vector2(1.5, s.y - 1.5), Vector2(1.5, s.y - 1.5 - bl), br_c, 1.0)
		panel.draw_line(Vector2(s.x - 1.5, s.y - 1.5), Vector2(s.x - 1.5 - bl, s.y - 1.5), br_c, 1.0)
		panel.draw_line(Vector2(s.x - 1.5, s.y - 1.5), Vector2(s.x - 1.5, s.y - 1.5 - bl), br_c, 1.0)
		for pt: Vector2 in [
			Vector2(1.8, 1.8),
			Vector2(s.x - 3.6, 1.8),
			Vector2(1.8, s.y - 3.6),
			Vector2(s.x - 3.6, s.y - 3.6),
		]:
			panel.draw_rect(Rect2(pt, Vector2(1.8, 1.8)), Color("#F4A236"))
			panel.draw_rect(Rect2(pt, Vector2(0.9, 0.9)), Color("#FFF4C2"))
	)


func _build_ui() -> void:
	var fnt := MesozoicUIStyle.get_pixel_font()
	var title_fnt := MesozoicUIStyle.get_title_font()
	_root = Control.new()
	_root.name = "ClassicTurnBattleRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_root)

	# --- 1. MAIN MENU DOCK (Left Message Box + Right 2x2 FIGHT/BAG/POKéMON/RUN — spacious 70px tall!) ---
	_dock_main = Control.new()
	_dock_main.name = "ClassicMainDock"
	_dock_main.position = Vector2(4.0, 166.0)
	_dock_main.size = Vector2(376.0, 70.0)
	_dock_main.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dock_main)

	_msg_panel = PanelContainer.new()
	_msg_panel.name = "ClassicMessagePanel"
	_msg_panel.position = Vector2(0.0, 0.0)
	_msg_panel.size = Vector2(226.0, 70.0)
	_msg_panel.add_theme_stylebox_override("panel", _classic_panel_sb(Color("#15171F"), Color("#B8894F"), 10, 7))
	_dock_main.add_child(_msg_panel)
	_attach_classic_frame_trim(_msg_panel)

	var msg_rel := Control.new()
	msg_rel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	msg_rel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_msg_panel.add_child(msg_rel)

	_msg_label = Label.new()
	_msg_label.name = "ClassicMainMessageLabel"
	_msg_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_msg_label.offset_right = -12.0
	_msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_msg_label.add_theme_font_override("font", fnt)
	_msg_label.add_theme_font_size_override("font_size", 8)
	_msg_label.add_theme_color_override("font_color", Color("#FAF3E0"))
	_msg_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.04, 0.68))
	_msg_label.add_theme_constant_override("shadow_offset_x", 1)
	_msg_label.add_theme_constant_override("shadow_offset_y", 1)
	msg_rel.add_child(_msg_label)

	_msg_arrow = Label.new()
	_msg_arrow.text = "▼"
	_msg_arrow.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_msg_arrow.offset_left = -10.0
	_msg_arrow.offset_top = -10.0
	_msg_arrow.add_theme_font_override("font", fnt)
	_msg_arrow.add_theme_font_size_override("font_size", 7)
	_msg_arrow.add_theme_color_override("font_color", Color("#F4A236"))
	msg_rel.add_child(_msg_arrow)

	_cmd_panel = PanelContainer.new()
	_cmd_panel.name = "ClassicCommandPanel"
	_cmd_panel.position = Vector2(230.0, 0.0)
	_cmd_panel.size = Vector2(146.0, 70.0)
	_cmd_panel.add_theme_stylebox_override("panel", _classic_panel_sb(Color("#15171F"), Color("#B8894F"), 6, 6))
	_dock_main.add_child(_cmd_panel)
	_attach_classic_frame_trim(_cmd_panel)

	var cmd_grid := GridContainer.new()
	cmd_grid.columns = 2
	cmd_grid.add_theme_constant_override("h_separation", 4)
	cmd_grid.add_theme_constant_override("v_separation", 4)
	_cmd_panel.add_child(cmd_grid)

	var cmd_specs: Array[Dictionary] = [
		{ "id": "fight",   "label": "FIGHT",   "bg": Color("#4C1B1E"), "bd": Color("#C85242"), "col": Color("#FFF5E0") },
		{ "id": "bag",     "label": "BAG",     "bg": Color("#423015"), "bd": Color("#D89B3C"), "col": Color("#FFE9A4") },
		{ "id": "pokemon", "label": "POKéMON", "bg": Color("#173628"), "bd": Color("#46B87A"), "col": Color("#86F8B4") },
		{ "id": "run",     "label": "RUN",     "bg": Color("#182B3E"), "bd": Color("#4C9ED8"), "col": Color("#8CE2FF") },
	]
	_cmd_buttons.clear()
	for ci in range(cmd_specs.size()):
		var cs := cmd_specs[ci]
		var b := Button.new()
		b.name = "ClassicCmd_" + str(cs["id"])
		b.text = str(cs["label"])
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.set_meta("cmd_bg", cs["bg"])
		b.set_meta("cmd_bd", cs["bd"])
		b.add_theme_font_override("font", title_fnt)
		b.add_theme_font_size_override("font_size", 8)
		b.add_theme_color_override("font_color", cs["col"] as Color)
		b.add_theme_color_override("font_hover_color", Color("#FFFBF0"))
		b.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.04, 0.72))
		b.add_theme_stylebox_override("normal", _classic_card_sb(cs["bg"] as Color, cs["bd"] as Color))
		b.add_theme_stylebox_override("hover", _classic_card_sb((cs["bg"] as Color).lightened(0.16), Color("#FFE28A")))
		b.add_theme_stylebox_override("pressed", _classic_card_sb((cs["bg"] as Color).lightened(0.08), Color("#F4A236"), true))
		var idx := ci
		b.mouse_entered.connect(func() -> void:
			_main_cursor = idx
			_highlight_main_cursor()
		)
		b.pressed.connect(_on_main_cmd_pressed.bind(idx))
		cmd_grid.add_child(b)
		_cmd_buttons.append(b)

	# --- 2. FIGHT MOVE DOCK (Left 2x2 Move Cards + Right Move Inspector & Primal/Back — spacious 70px tall!) ---
	_dock_fight = Control.new()
	_dock_fight.name = "ClassicFightDock"
	_dock_fight.position = Vector2(4.0, 166.0)
	_dock_fight.size = Vector2(376.0, 70.0)
	_dock_fight.visible = false
	_dock_fight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dock_fight)

	_move_grid_panel = PanelContainer.new()
	_move_grid_panel.name = "ClassicMoveGridPanel"
	_move_grid_panel.position = Vector2(0.0, 0.0)
	_move_grid_panel.size = Vector2(242.0, 70.0)
	_move_grid_panel.add_theme_stylebox_override("panel", _classic_panel_sb(Color("#15171F"), Color("#B8894F"), 5, 5))
	_dock_fight.add_child(_move_grid_panel)
	_attach_classic_frame_trim(_move_grid_panel)

	var mv_grid := GridContainer.new()
	mv_grid.columns = 2
	mv_grid.add_theme_constant_override("h_separation", 4)
	mv_grid.add_theme_constant_override("v_separation", 4)
	_move_grid_panel.add_child(mv_grid)

	_move_buttons.clear()
	_move_meta.clear()
	for mi in range(4):
		var mb := Button.new()
		mb.name = "ClassicMoveBtn_%d" % mi
		mb.focus_mode = Control.FOCUS_NONE
		mb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		mb.add_theme_stylebox_override("normal", _classic_card_sb(Color("#1B1E28"), Color("#7E5D3A")))
		mb.add_theme_stylebox_override("hover", _classic_card_sb(Color("#28241C"), Color("#FFE28A")))
		mb.add_theme_stylebox_override("pressed", _classic_card_sb(Color("#362816"), Color("#F4A236"), true))
		mb.add_theme_stylebox_override("disabled", _classic_card_sb(Color("#13151B"), Color("#42382D"), true))

		# Crisp 3px left elemental color stripe cleanly inset inside the card!
		var stripe := ColorRect.new()
		stripe.name = "MoveTypeStripe"
		stripe.color = Color("#8C6239")
		stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stripe.anchor_left = 0.0
		stripe.anchor_right = 0.0
		stripe.anchor_top = 0.0
		stripe.anchor_bottom = 1.0
		stripe.offset_left = 2.0
		stripe.offset_right = 4.6
		stripe.offset_top = 2.0
		stripe.offset_bottom = -2.0
		mb.add_child(stripe)

		var vb := VBoxContainer.new()
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.offset_left = 7.0
		vb.offset_right = -5.0
		vb.offset_top = 3.0
		vb.offset_bottom = -3.0
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override("separation", 2)
		mb.add_child(vb)

		var row_top := HBoxContainer.new()
		row_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_top.add_theme_constant_override("separation", 3)
		vb.add_child(row_top)

		var name_lbl := Label.new()
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.clip_text = true
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_lbl.add_theme_font_override("font", title_fnt)
		name_lbl.add_theme_font_size_override("font_size", 7)
		name_lbl.add_theme_color_override("font_color", Color("#FAF3E0"))
		name_lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.04, 0.68))
		name_lbl.add_theme_constant_override("shadow_offset_x", 1)
		name_lbl.add_theme_constant_override("shadow_offset_y", 1)
		row_top.add_child(name_lbl)

		var eff_pill := PanelContainer.new()
		eff_pill.visible = false
		eff_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		eff_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row_top.add_child(eff_pill)

		var eff_lbl := Label.new()
		eff_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		eff_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		eff_lbl.add_theme_font_override("font", title_fnt)
		eff_lbl.add_theme_font_size_override("font_size", 5)
		eff_lbl.add_theme_color_override("font_color", Color("#FFD84D"))
		eff_pill.add_child(eff_lbl)

		var row_bot := HBoxContainer.new()
		row_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_bot.alignment = BoxContainer.ALIGNMENT_BEGIN
		row_bot.add_theme_constant_override("separation", 3)
		vb.add_child(row_bot)

		var type_pill := PanelContainer.new()
		type_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		type_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row_bot.add_child(type_pill)

		var type_lbl := Label.new()
		type_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		type_lbl.add_theme_font_override("font", title_fnt)
		type_lbl.add_theme_font_size_override("font_size", 5)
		type_lbl.add_theme_color_override("font_color", Color("#FFFDF6"))
		type_lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.04, 0.65))
		type_lbl.add_theme_constant_override("shadow_offset_x", 1)
		type_lbl.add_theme_constant_override("shadow_offset_y", 1)
		type_pill.add_child(type_lbl)

		var cat_ico := TextureRect.new()
		cat_ico.custom_minimum_size = Vector2(7.0, 7.0)
		cat_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cat_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cat_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cat_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cat_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_bot.add_child(cat_ico)

		var bot_spacer := Control.new()
		bot_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bot_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_bot.add_child(bot_spacer)

		var pp_lbl := Label.new()
		pp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pp_lbl.add_theme_font_override("font", fnt)
		pp_lbl.add_theme_font_size_override("font_size", 6)
		pp_lbl.add_theme_color_override("font_color", Color("#E6DFC8"))
		pp_lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.04, 0.65))
		pp_lbl.add_theme_constant_override("shadow_offset_x", 1)
		pp_lbl.add_theme_constant_override("shadow_offset_y", 1)
		row_bot.add_child(pp_lbl)

		var m_idx := mi
		mb.mouse_entered.connect(func() -> void:
			_move_cursor = m_idx
			_highlight_move_cursor()
			_refresh_move_inspector(m_idx)
		)
		mb.pressed.connect(_on_move_card_pressed.bind(m_idx))
		mv_grid.add_child(mb)
		_move_buttons.append(mb)
		_move_meta.append({
			"name": name_lbl,
			"eff": eff_lbl,
			"eff_pill": eff_pill,
			"type": type_lbl,
			"type_pill": type_pill,
			"cat_ico": cat_ico,
			"stripe": stripe,
			"pp": pp_lbl,
			"move": null,
		})

	_info_panel = PanelContainer.new()
	_info_panel.name = "ClassicMoveInfoPanel"
	_info_panel.position = Vector2(246.0, 0.0)
	_info_panel.size = Vector2(130.0, 70.0)
	_info_panel.add_theme_stylebox_override("panel", _classic_panel_sb(Color("#15171F"), Color("#B8894F"), 7, 6))
	_dock_fight.add_child(_info_panel)
	_attach_classic_frame_trim(_info_panel)

	var ivb := VBoxContainer.new()
	ivb.add_theme_constant_override("separation", 3)
	_info_panel.add_child(ivb)

	_info_type_lbl = Label.new()
	_info_type_lbl.add_theme_font_override("font", title_fnt)
	_info_type_lbl.add_theme_font_size_override("font_size", 6)
	_info_type_lbl.add_theme_color_override("font_color", Color("#FFE28A"))
	_info_type_lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.04, 0.68))
	_info_type_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_info_type_lbl.add_theme_constant_override("shadow_offset_y", 1)
	ivb.add_child(_info_type_lbl)

	_info_stats_lbl = Label.new()
	_info_stats_lbl.add_theme_font_override("font", fnt)
	_info_stats_lbl.add_theme_font_size_override("font_size", 6)
	_info_stats_lbl.add_theme_color_override("font_color", Color("#F2EBD6"))
	ivb.add_child(_info_stats_lbl)

	_info_extra_lbl = Label.new()
	_info_extra_lbl.clip_text = true
	_info_extra_lbl.custom_minimum_size = Vector2(0.0, 9.0)
	_info_extra_lbl.add_theme_font_override("font", fnt)
	_info_extra_lbl.add_theme_font_size_override("font_size", 6)
	_info_extra_lbl.add_theme_color_override("font_color", Color("#9CE2FF"))
	ivb.add_child(_info_extra_lbl)

	var info_spacer := Control.new()
	info_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ivb.add_child(info_spacer)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 4)
	act_row.custom_minimum_size = Vector2(0.0, 17.0)
	ivb.add_child(act_row)

	_primal_toggle_btn = Button.new()
	_primal_toggle_btn.name = "ClassicPrimalToggleBtn"
	_primal_toggle_btn.text = "PRML"
	_primal_toggle_btn.focus_mode = Control.FOCUS_NONE
	_primal_toggle_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_primal_toggle_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_primal_toggle_btn.add_theme_font_override("font", title_fnt)
	_primal_toggle_btn.add_theme_font_size_override("font_size", 6)
	_primal_toggle_btn.add_theme_color_override("font_disabled_color", Color("#C4BCA8"))
	_primal_toggle_btn.add_theme_stylebox_override("normal", _classic_card_sb(Color("#1C1E26"), Color("#6C5840"), true))
	_primal_toggle_btn.add_theme_stylebox_override("disabled", _classic_card_sb(Color("#1A1C24"), Color("#5B4C3B"), true))
	_primal_toggle_btn.add_theme_stylebox_override("hover", _classic_card_sb(Color("#362814"), Color("#FFE28A")))
	_primal_toggle_btn.pressed.connect(_on_primal_toggle_pressed)
	act_row.add_child(_primal_toggle_btn)

	_target_cycle_btn = Button.new()
	_target_cycle_btn.name = "ClassicTargetBtn"
	_target_cycle_btn.text = "T1"
	_target_cycle_btn.visible = false
	_target_cycle_btn.custom_minimum_size = Vector2(22.0, 0.0)
	_target_cycle_btn.focus_mode = Control.FOCUS_NONE
	_target_cycle_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_target_cycle_btn.add_theme_font_override("font", title_fnt)
	_target_cycle_btn.add_theme_font_size_override("font_size", 6)
	_target_cycle_btn.add_theme_color_override("font_color", Color("#FFE28A"))
	_target_cycle_btn.add_theme_stylebox_override("normal", _classic_card_sb(Color("#202430"), Color("#8C6239")))
	_target_cycle_btn.add_theme_stylebox_override("hover", _classic_card_sb(Color("#2C281E"), Color("#FFE28A")))
	_target_cycle_btn.pressed.connect(_cycle_target_enemy)
	act_row.add_child(_target_cycle_btn)

	_fight_back_btn = Button.new()
	_fight_back_btn.name = "ClassicFightBackBtn"
	_fight_back_btn.text = "BACK"
	_fight_back_btn.custom_minimum_size = Vector2(36.0, 0.0)
	_fight_back_btn.focus_mode = Control.FOCUS_NONE
	_fight_back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_fight_back_btn.add_theme_font_override("font", title_fnt)
	_fight_back_btn.add_theme_font_size_override("font_size", 6)
	_fight_back_btn.add_theme_color_override("font_color", Color("#F2EAD4"))
	_fight_back_btn.add_theme_stylebox_override("normal", _classic_card_sb(Color("#232530"), Color("#9A7145")))
	_fight_back_btn.add_theme_stylebox_override("hover", _classic_card_sb(Color("#32291C"), Color("#FFE28A")))
	_fight_back_btn.pressed.connect(func() -> void:
		_play_ui_sfx("ui_cancel")
		_show_main_menu(_default_prompt_text())
	)
	act_row.add_child(_fight_back_btn)

	# --- 3. FULL-WIDTH EXECUTION MESSAGE BOX (Classic Pokémon Narration — spacious 70px tall!) ---
	_dock_exec = PanelContainer.new()
	_dock_exec.name = "ClassicExecutionMessageBox"
	_dock_exec.position = Vector2(4.0, 166.0)
	_dock_exec.size = Vector2(376.0, 70.0)
	_dock_exec.visible = false
	_dock_exec.add_theme_stylebox_override("panel", _classic_panel_sb(Color("#15171F"), Color("#B8894F"), 10, 7))
	_root.add_child(_dock_exec)
	_attach_classic_frame_trim(_dock_exec)

	var erel := Control.new()
	erel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	erel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dock_exec.add_child(erel)

	_exec_label = Label.new()
	_exec_label.name = "ClassicExecutionLabel"
	_exec_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_exec_label.offset_right = -12.0
	_exec_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_exec_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_exec_label.add_theme_font_override("font", fnt)
	_exec_label.add_theme_font_size_override("font_size", 8)
	_exec_label.add_theme_color_override("font_color", Color("#FAF3E0"))
	_exec_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.04, 0.68))
	_exec_label.add_theme_constant_override("shadow_offset_x", 1)
	_exec_label.add_theme_constant_override("shadow_offset_y", 1)
	erel.add_child(_exec_label)

	_exec_arrow = Label.new()
	_exec_arrow.text = "▼"
	_exec_arrow.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_exec_arrow.offset_left = -10.0
	_exec_arrow.offset_top = -10.0
	_exec_arrow.add_theme_font_override("font", fnt)
	_exec_arrow.add_theme_font_size_override("font_size", 7)
	_exec_arrow.add_theme_color_override("font_color", Color("#F4A236"))
	erel.add_child(_exec_arrow)

	# --- 4. PARTY SWITCH OVERLAY (2x3 Carved-Bronze Classic Switch Screen) ---
	_party_overlay = PanelContainer.new()
	_party_overlay.name = "ClassicPartySwitchOverlay"
	_party_overlay.position = Vector2(18.0, 62.0)
	_party_overlay.size = Vector2(348.0, 118.0)
	_party_overlay.visible = false
	_party_overlay.add_theme_stylebox_override("panel", _pt_sb("frame_bronze_outer", 10.0, 7.0))
	_root.add_child(_party_overlay)

	var pvb := VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 5)
	_party_overlay.add_child(pvb)

	var phdr := HBoxContainer.new()
	pvb.add_child(phdr)

	_party_title_lbl = Label.new()
	_party_title_lbl.text = "CHOOSE A POKéMON TO SEND OUT"
	_party_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_party_title_lbl.add_theme_font_override("font", fnt)
	_party_title_lbl.add_theme_font_size_override("font_size", 7)
	_party_title_lbl.add_theme_color_override("font_color", Color("#FFE28A"))
	phdr.add_child(_party_title_lbl)

	_party_cancel_btn = Button.new()
	_party_cancel_btn.name = "ClassicPartyCancelBtn"
	_party_cancel_btn.text = "BACK [ESC]"
	_party_cancel_btn.custom_minimum_size = Vector2(56.0, 13.0)
	_party_cancel_btn.focus_mode = Control.FOCUS_NONE
	_party_cancel_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_party_cancel_btn.add_theme_font_override("font", fnt)
	_party_cancel_btn.add_theme_font_size_override("font_size", 5)
	_party_cancel_btn.add_theme_stylebox_override("normal", _pt_sb("plaque_slate_row", 7.0, 2.5))
	_party_cancel_btn.add_theme_stylebox_override("hover", _pt_sb("plaque_slate_hover", 7.0, 2.5))
	_party_cancel_btn.pressed.connect(func() -> void:
		if not _forced_faint_switch:
			_play_ui_sfx("ui_cancel")
			_show_main_menu(_default_prompt_text())
	)
	phdr.add_child(_party_cancel_btn)

	var pgrid := GridContainer.new()
	pgrid.name = "ClassicPartyGrid"
	pgrid.columns = 2
	pgrid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pgrid.add_theme_constant_override("h_separation", 4)
	pgrid.add_theme_constant_override("v_separation", 3)
	pvb.add_child(pgrid)


func _process(delta: float) -> void:
	if not active:
		return
	_blink_t += delta
	var show_arr := sin(_blink_t * 6.5) > -0.15
	if is_instance_valid(_msg_arrow):
		_msg_arrow.visible = show_arr and menu_state == MenuState.MAIN
	if is_instance_valid(_exec_arrow):
		_exec_arrow.visible = show_arr and menu_state == MenuState.EXECUTING


func _play_ui_sfx(cue: String) -> void:
	if AudioManager != null:
		AudioManager.play_sfx(cue, 0.02, -3.5)


func _set_menu_state(st: int) -> void:
	menu_state = st
	if is_instance_valid(_dock_main):
		_dock_main.visible = (st == MenuState.MAIN)
	if is_instance_valid(_dock_fight):
		_dock_fight.visible = (st == MenuState.FIGHT)
	if is_instance_valid(_dock_exec):
		_dock_exec.visible = (st == MenuState.EXECUTING)
	if is_instance_valid(_party_overlay):
		_party_overlay.visible = (st == MenuState.PARTY)
	var st_names: Array[String] = ["HIDDEN", "MAIN", "FIGHT", "PARTY", "EXECUTING"]
	var st_name: String = st_names[clampi(st, 0, 4)]
	menu_state_changed.emit(st_name)


func _set_main_message(txt: String) -> void:
	if is_instance_valid(_msg_label):
		_msg_label.text = txt


func _show_main_menu(prompt_txt: String) -> void:
	_set_main_message(prompt_txt)
	_set_menu_state(MenuState.MAIN)
	_highlight_main_cursor()


func _highlight_main_cursor() -> void:
	for i in range(_cmd_buttons.size()):
		var b := _cmd_buttons[i]
		if not is_instance_valid(b):
			continue
		if i == 3 and is_instance_valid(arena_scene):
			b.disabled = not arena_scene.is_wild_run_available()
			b.text = "RUN" if b.disabled else arena_scene.wild_run_label()
			b.tooltip_text = "You can't run from this battle." if b.disabled else "Leave this wild encounter"
		var base_bg: Color = b.get_meta("cmd_bg", Color("#1C202B")) as Color
		var base_bd: Color = b.get_meta("cmd_bd", Color("#8C6239")) as Color
		if i == _main_cursor:
			b.add_theme_stylebox_override("normal", _classic_card_sb(base_bg.lightened(0.18), Color("#FFE28A")))
		else:
			b.add_theme_stylebox_override("normal", _classic_card_sb(base_bg, base_bd))


func _readable_type_color(type_name: String) -> Color:
	var c: Color = MoveDatabase.TYPE_COLORS.get(type_name, Color("#E8E0CC")) as Color
	# Lift dark elemental hues (Dark, Dragon, Ghost, Fighting, Rock) so they read crisply on dark obsidian plates
	var lum := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
	if lum < 0.46:
		c = c.lightened(clampf(0.48 - lum, 0.18, 0.40))
	return c


func _highlight_move_cursor() -> void:
	for i in range(_move_buttons.size()):
		var mb := _move_buttons[i]
		if not is_instance_valid(mb) or mb.disabled:
			continue
		var t_col: Color = mb.get_meta("move_type_col", Color("#8C6239")) as Color
		var base_bg := Color("#1A1D26").lerp(t_col.darkened(0.62), 0.22)
		if i == _move_cursor:
			mb.add_theme_stylebox_override("normal", _classic_card_sb(base_bg.lightened(0.16), Color("#FFE28A")))
		else:
			mb.add_theme_stylebox_override("normal", _classic_card_sb(base_bg, Color("#7E5D3A").lerp(t_col, 0.25)))


func _highlight_party_cursor() -> void:
	for i in range(_party_buttons.size()):
		var pb := _party_buttons[i]
		if not is_instance_valid(pb) or pb.disabled:
			continue
		pb.add_theme_stylebox_override("normal", _pt_sb("plaque_amber_selected" if i == _party_cursor else "plaque_slate_row", 4.0, 2.0))


func _move_party_cursor(step: int) -> void:
	var n := _party_buttons.size()
	if n <= 0:
		return
	var next_c := clampi(_party_cursor + step, 0, n - 1)
	if next_c == _party_cursor:
		# Wrap around to the next selectable slot cleanly
		var dir := 1 if step > 0 else -1
		for k in range(1, n + 1):
			var cand := (_party_cursor + dir * k + n) % n
			if not _party_buttons[cand].disabled:
				next_c = cand
				break
	if next_c != _party_cursor:
		_party_cursor = next_c
		_play_ui_sfx("ui_cursor")
		_highlight_party_cursor()


func _is_move_locked_in_classic(b: ArenaBattler, is_player_side: bool, slot_idx: int, mv: MoveVFXData) -> bool:
	if not is_instance_valid(b) or mv == null:
		return true
	if get_current_pp(b, is_player_side, slot_idx, mv) <= 0:
		return true
	if b.is_move_blocked_by_assault_vest(mv):
		return true
	var bs := _get_bstate(b)
	var choice_lock := b._choice_locked_move_id if "_choice_locked_move_id" in b else ""
	if not choice_lock.is_empty() and mv.move_id != choice_lock:
		return true
	var encore_lock := str(bs.get("encore_move_id", "")) if int(bs.get("encore_turns", 0)) > 0 else ""
	if not encore_lock.is_empty():
		var enc_mv: MoveVFXData = null
		for cand_m in b.moves:
			if cand_m != null and cand_m.move_id == encore_lock:
				enc_mv = cand_m
				break
		if enc_mv == null or get_current_pp(b, is_player_side, slot_idx, enc_mv) <= 0:
			bs["encore_turns"] = 0
			bs["encore_move_id"] = ""
			b._encore_timer = 0.0
			b._encore_move_id = ""
			encore_lock = ""
	if not encore_lock.is_empty() and mv.move_id != encore_lock:
		return true
	var taunted := int(bs.get("taunt_turns", 0)) > 0
	if taunted and mv.category == MoveVFXData.Category.STATUS:
		return true
	if b._cursed_body_disabled_turns > 0 and not b._cursed_body_disabled_move.is_empty() and mv.move_id == b._cursed_body_disabled_move:
		return true
	return false


func _open_fight_menu() -> void:
	var pb := _current_selecting_battler()
	if not is_instance_valid(pb):
		return
	# If locked in two-turn move (Fly / Dig / Dive / Phantom Force) -> auto-execute!
	var bs := _get_bstate(pb)
	if bs.get("two_turn_move") is MoveVFXData:
		var locked_mv: MoveVFXData = bs["two_turn_move"] as MoveVFXData
		_queue_player_move_action(locked_mv, true)
		return
	# Check if ANY move is usable (respecting PP, Assault Vest, Choice Lock, Taunt, Encore) -> else Struggle!
	var has_usable := false
	for mv in pb.moves:
		if mv != null and not _is_move_locked_in_classic(pb, true, _selecting_player_slot, mv):
			has_usable = true
			break
	if not has_usable:
		_queue_player_move_action(pb.get_struggle_move(), false)
		return

	_refresh_move_grid()
	_set_menu_state(MenuState.FIGHT)
	_move_cursor = 0
	for k in range(mini(4, pb.moves.size())):
		if not _move_buttons[k].disabled:
			_move_cursor = k
			break
	_highlight_move_cursor()
	_refresh_move_inspector(_move_cursor)


func _refresh_move_grid() -> void:
	var pb := _current_selecting_battler()
	var tgt := _current_target_enemy()
	if not is_instance_valid(pb):
		return

	for i in range(4):
		var mb := _move_buttons[i]
		var meta := _move_meta[i]
		var mv: MoveVFXData = pb.moves[i] if i < pb.moves.size() else null
		meta["move"] = mv
		var eff_pill := meta.get("eff_pill") as PanelContainer
		var type_pill := meta.get("type_pill") as PanelContainer
		var cat_ico := meta.get("cat_ico") as TextureRect
		var stripe := meta.get("stripe") as ColorRect
		if mv == null:
			mb.disabled = true
			mb.set_meta("move_type_col", Color("#524536"))
			(meta["name"] as Label).text = "—"
			(meta["eff"] as Label).text = ""
			if is_instance_valid(eff_pill):
				eff_pill.visible = false
			(meta["type"] as Label).text = ""
			if is_instance_valid(type_pill):
				type_pill.visible = false
			if is_instance_valid(cat_ico):
				cat_ico.visible = false
			if is_instance_valid(stripe):
				stripe.color = Color("#3A352E")
			(meta["pp"] as Label).text = ""
			continue
		var cur_pp := get_current_pp(pb, true, _selecting_player_slot, mv)
		var max_pp := get_max_pp_for_move(mv)
		var locked_out := _is_move_locked_in_classic(pb, true, _selecting_player_slot, mv)
		mb.disabled = locked_out
		var eff_type := pb.get_effective_move_type(mv)
		var raw_tcol: Color = MoveDatabase.TYPE_COLORS.get(eff_type, Color("#8C94A4")) as Color
		mb.set_meta("move_type_col", raw_tcol)
		if is_instance_valid(stripe):
			stripe.color = raw_tcol.darkened(0.45) if locked_out else raw_tcol
		var name_lbl := meta["name"] as Label
		name_lbl.text = "%d. %s" % [i + 1, mv.display_name]
		name_lbl.add_theme_color_override("font_color", Color("#727A8C") if locked_out else Color("#FAF3E0"))

		var type_lbl := meta["type"] as Label
		type_lbl.text = eff_type.to_upper()
		type_lbl.add_theme_color_override("font_color", Color("#B0B6C2") if locked_out else Color("#FFFDF6"))
		if is_instance_valid(type_pill):
			type_pill.visible = true
			var tp_sb := StyleBoxFlat.new()
			var pill_base := raw_tcol.darkened(0.45) if locked_out else raw_tcol.darkened(0.18)
			tp_sb.bg_color = pill_base
			tp_sb.border_color = raw_tcol.lightened(0.28) if not locked_out else Color("#525866")
			tp_sb.set_border_width_all(1)
			tp_sb.set_corner_radius_all(2)
			tp_sb.anti_aliasing = false
			tp_sb.content_margin_left = 3.5
			tp_sb.content_margin_right = 3.5
			tp_sb.content_margin_top = 0.6
			tp_sb.content_margin_bottom = 0.3
			type_pill.add_theme_stylebox_override("panel", tp_sb)
		if is_instance_valid(cat_ico):
			cat_ico.visible = true
			cat_ico.texture = BattleHUD.get_category_mini_icon(mv.category)
			cat_ico.modulate = Color(0.55, 0.55, 0.60, 0.75) if locked_out else Color.WHITE

		var pp_lbl := meta["pp"] as Label
		pp_lbl.text = "%d/%d" % [cur_pp, max_pp]
		pp_lbl.add_theme_color_override("font_color", Color("#FF6454") if cur_pp == 0 else (Color("#6A7080") if locked_out else (Color("#FFD24C") if cur_pp * 2 <= max_pp else Color("#E8E1CC"))))

		var eff_lbl := meta["eff"] as Label
		var eff_txt := ""
		var eff_fg := Color("#FFD84D")
		var eff_bg := Color("#2B2412")
		var eff_bd := Color("#E6B840")
		if locked_out:
			eff_txt = "0 PP" if cur_pp <= 0 else "LOCK"
			eff_fg = Color("#FF8C80")
			eff_bg = Color("#341518")
			eff_bd = Color("#C84A42")
		elif mv.category != MoveVFXData.Category.STATUS and is_instance_valid(tgt):
			var mult := pb.get_type_effectiveness(eff_type, tgt, mv.move_id)
			if mult >= 3.9:
				eff_txt = "4x!"
				eff_fg = Color("#FFF48A")
				eff_bg = Color("#3E210C")
				eff_bd = Color("#FF8630")
			elif mult >= 1.9:
				eff_txt = "2x"
				eff_fg = Color("#76FFAC")
				eff_bg = Color("#123020")
				eff_bd = Color("#46D880")
			elif mult <= 0.01:
				eff_txt = "0x"
				eff_fg = Color("#FF8280")
				eff_bg = Color("#361418")
				eff_bd = Color("#D84A48")
			elif mult < 0.95:
				eff_txt = "½x"
				eff_fg = Color("#D8CEBC")
				eff_bg = Color("#242228")
				eff_bd = Color("#7C7488")
		eff_lbl.text = eff_txt
		eff_lbl.add_theme_color_override("font_color", eff_fg)
		if is_instance_valid(eff_pill):
			eff_pill.visible = not eff_txt.is_empty()
			if eff_pill.visible:
				var ep_sb := StyleBoxFlat.new()
				ep_sb.bg_color = eff_bg
				ep_sb.border_color = eff_bd
				ep_sb.set_border_width_all(1)
				ep_sb.set_corner_radius_all(2)
				ep_sb.anti_aliasing = false
				ep_sb.content_margin_left = 3.0
				ep_sb.content_margin_right = 3.0
				ep_sb.content_margin_top = 0.5
				ep_sb.content_margin_bottom = 0.2
				eff_pill.add_theme_stylebox_override("panel", ep_sb)

	# Target button visible when 2+ live enemies (2v2 Doubles / 1v3 Trio Boss)
	var alive_enemies := 0
	for eb in _get_active_enemy_battlers():
		if is_instance_valid(eb) and eb.hp > 0:
			alive_enemies += 1
	var trio := _active_trio()
	var show_tgt_btn := alive_enemies >= 2 or (trio != null and trio.get_living_head_count() > 1)
	if is_instance_valid(_target_cycle_btn):
		_target_cycle_btn.visible = show_tgt_btn
		_target_cycle_btn.text = "H%d" % (trio.active_target_index + 1) if trio != null else "T%d" % (_selected_target_enemy_slot + 1)
		_target_cycle_btn.tooltip_text = "Tab   Change head" if trio != null else "Tab   Change target"

	# Mega Evolution / Ultra Burst / Primal Awakening toggle button (Turn-1 ready for all 45 Mega Stones & Ultranecrozium Z!)
	if is_instance_valid(_primal_toggle_btn):
		var is_mega_ready := pb.can_mega_evolve()
		var can_awaken := pb.can_primal_awaken()
		var armed := bool(_queued_primal_for_slot.get(_selecting_player_slot, false))
		var is_ultra_z := is_mega_ready and pb.get_held_item_id() in ["ultranecrozium_z", "ultranecrozium_relic"]
		_primal_toggle_btn.disabled = not can_awaken
		if pb.is_primal_awakened:
			_primal_toggle_btn.text = "MEGA★" if pb.is_mega_evolved() else ("ULTRA★" if pb.current_form_id == "necrozma_ultra" else "PRML★")
			_primal_toggle_btn.add_theme_color_override("font_color", Color("#64F8A8") if pb.is_mega_evolved() else Color("#FFD84D"))
		elif armed:
			_primal_toggle_btn.text = "ULTRA!" if is_ultra_z else ("MEGA!" if is_mega_ready else "PRML!")
			_primal_toggle_btn.add_theme_color_override("font_color", Color("#FFF6C8"))
			_primal_toggle_btn.add_theme_stylebox_override("normal", _classic_card_sb(Color("#541C1A"), Color("#FF9642")))
		elif can_awaken:
			if show_tgt_btn:
				_primal_toggle_btn.text = "ULTRA" if is_ultra_z else ("MEGA" if is_mega_ready else "PRML")
			else:
				_primal_toggle_btn.text = "[R]ULTRA" if is_ultra_z else ("[R]MEGA" if is_mega_ready else "[R]PRML")
			_primal_toggle_btn.add_theme_color_override("font_color", Color("#76FFBA") if is_mega_ready else Color("#FFE28A"))
			_primal_toggle_btn.add_theme_stylebox_override("normal", _classic_card_sb(Color("#342812"), Color("#F4B842")))
		else:
			_primal_toggle_btn.text = ("%d%%" if show_tgt_btn else "PRML %d%%") % int(round(pb.primal_charge))
			_primal_toggle_btn.add_theme_color_override("font_color", Color("#D2C8B4"))
			_primal_toggle_btn.add_theme_stylebox_override("normal", _classic_card_sb(Color("#1A1C24"), Color("#63523E"), true))


func _refresh_move_inspector(slot_idx: int) -> void:
	if slot_idx < 0 or slot_idx >= _move_meta.size():
		return
	var mv: MoveVFXData = _move_meta[slot_idx].get("move") as MoveVFXData
	var pb := _current_selecting_battler()
	if mv == null or not is_instance_valid(pb):
		_info_type_lbl.text = "—"
		_info_stats_lbl.text = ""
		_info_extra_lbl.text = ""
		return
	var eff_t := pb.get_effective_move_type(mv)
	var cat_s := "PHYSICAL" if mv.category == MoveVFXData.Category.PHYSICAL else ("SPECIAL" if mv.category == MoveVFXData.Category.SPECIAL else "STATUS")
	_info_type_lbl.text = "%s · %s" % [eff_t.to_upper(), cat_s]
	_info_type_lbl.add_theme_color_override("font_color", _readable_type_color(eff_t))
	var pwr_txt := str(mv.power) if mv.category != MoveVFXData.Category.STATUS else "—"
	var acc_txt := "∞" if mv.accuracy <= 0.0 else ("%d%%" % int(round(mv.accuracy * 100.0)))
	_info_stats_lbl.text = "PWR %s  ACC %s" % [pwr_txt, acc_txt]
	var extras: Array[String] = []
	var prio := AbilityManager.get_effective_move_priority(pb, mv)
	if prio != 0:
		extras.append("PRIO %+d" % prio)
	var tgt := _current_target_enemy()
	var alive_foes_cnt := 0
	for eb_i in _get_active_enemy_battlers():
		if is_instance_valid(eb_i) and eb_i.hp > 0:
			alive_foes_cnt += 1
	if alive_foes_cnt >= 2 and mv.category != MoveVFXData.Category.STATUS and ArenaBattler.is_spread_move(mv):
		extras.append("SPREAD · ALL FOES")
	elif is_instance_valid(tgt) and _get_active_enemy_battlers().size() > 1:
		extras.append("TGT:%s" % tgt.display_name.left(12).to_upper())
	elif mv.inflicts_status != ArenaBattler.StatusCondition.NONE:
		extras.append("%s %d%%" % [ArenaBattler.status_to_string(mv.inflicts_status).to_upper(), int(round(mv.status_chance * 100.0))])
	elif not mv.self_stat_changes.is_empty():
		extras.append("SELF BOOST")
	elif not mv.target_stat_changes.is_empty():
		extras.append("FOE DEBUFF")
	elif mv.heal_percent > 0.0:
		extras.append("HEAL %d%%" % int(round(mv.heal_percent * 100.0)))
	var bs_i := _get_bstate(pb)
	if get_current_pp(pb, true, _selecting_player_slot, mv) <= 0:
		extras.insert(0, "NO PP")
	elif pb.is_move_blocked_by_assault_vest(mv):
		extras.insert(0, "ASSAULT VEST")
	elif not pb._choice_locked_move_id.is_empty() and mv.move_id != pb._choice_locked_move_id:
		extras.insert(0, "CHOICE LOCK")
	elif int(bs_i.get("taunt_turns", 0)) > 0 and mv.category == MoveVFXData.Category.STATUS:
		extras.insert(0, "TAUNTED")
	elif int(bs_i.get("encore_turns", 0)) > 0 and not str(bs_i.get("encore_move_id", "")).is_empty() and mv.move_id != str(bs_i.get("encore_move_id", "")):
		extras.insert(0, "ENCORED")
	elif pb._cursed_body_disabled_turns > 0 and not pb._cursed_body_disabled_move.is_empty() and mv.move_id == pb._cursed_body_disabled_move:
		extras.insert(0, "DISABLED")
	if extras.is_empty() and mv.category != MoveVFXData.Category.STATUS and pb.has_type(eff_t):
		extras.append("STAB ×1.5")
	var trio := _active_trio()
	if trio != null:
		var weak := mv.category != MoveVFXData.Category.STATUS and trio.get_effectiveness_against_head(eff_t) > 1.0
		_info_extra_lbl.text = "%s H%d  %s" % [trio.get_active_head_element_type().to_upper(), trio.active_target_index + 1, "BREAK ×1.5" if weak else "[TAB]"]
	else:
		_info_extra_lbl.text = " · ".join(extras)


func _on_primal_toggle_pressed() -> void:
	var pb := _current_selecting_battler()
	if not is_instance_valid(pb) or not pb.can_primal_awaken():
		return
	var cur := bool(_queued_primal_for_slot.get(_selecting_player_slot, false))
	_queued_primal_for_slot[_selecting_player_slot] = not cur
	_play_ui_sfx("ui_confirm" if not cur else "ui_cancel")
	_refresh_move_grid()


func _active_trio() -> TripleFusionBossController:
	if not is_instance_valid(arena_scene):
		return null
	var boss: TripleFusionBossController = arena_scene.triple_boss_controller
	return boss if is_instance_valid(boss) and boss.is_active() else null


func _cycle_target_enemy() -> void:
	var boss := _active_trio()
	if boss != null:
		boss.cycle_target_head()
		_play_ui_sfx("ui_cursor")
		_refresh_move_grid()
		_refresh_move_inspector(_move_cursor)
		return
	var list := _get_active_enemy_battlers()
	if list.size() <= 1:
		return
	for step in range(1, list.size() + 1):
		var cand := (_selected_target_enemy_slot + step) % list.size()
		if is_instance_valid(list[cand]) and list[cand].hp > 0:
			select_target_enemy_slot(cand)
			return


func select_target_enemy_slot(slot_idx: int, play_sfx: bool = true) -> bool:
	var list := _get_active_enemy_battlers()
	if slot_idx < 0 or slot_idx >= list.size():
		return false
	if not is_instance_valid(list[slot_idx]) or list[slot_idx].hp <= 0:
		return false
	_selected_target_enemy_slot = slot_idx
	if is_instance_valid(arena_scene) and is_instance_valid(arena_scene.pb_engine):
		arena_scene.pb_engine.targeted_enemy_slot = slot_idx
	if play_sfx:
		_play_ui_sfx("ui_cursor")
	if menu_state == MenuState.FIGHT:
		_refresh_move_grid()
		_refresh_move_inspector(_move_cursor)
	return true


func _open_party_menu(forced: bool, custom_title: String = "") -> void:
	_forced_faint_switch = forced
	var is_mandatory := forced or _awaiting_pivot_switch
	if not is_mandatory:
		var pb := _current_selecting_battler()
		if is_instance_valid(pb):
			var trap := pb.get_trapping_ability_name()
			if not trap.is_empty():
				_play_ui_sfx("ui_cancel")
				_show_main_menu("Can't switch! %s is trapped by %s!" % [pb.display_name.to_upper(), trap.to_upper()])
				return

	var pgrid := _party_overlay.find_child("ClassicPartyGrid", true, false) as GridContainer
	if pgrid == null:
		return
	for ch in pgrid.get_children():
		ch.queue_free()
	_party_buttons.clear()
	_party_indices.clear()
	_party_cancel_btn.visible = not is_mandatory
	if not custom_title.is_empty():
		_party_title_lbl.text = custom_title
	else:
		_party_title_lbl.text = "CHOOSE NEXT POKéMON!" if forced else "SWITCH TO WHICH POKéMON?"

	var fnt := MesozoicUIStyle.get_pixel_font()
	var active_p_idxs: Array[int] = []
	for pb in _get_active_player_battlers():
		if is_instance_valid(pb) and pb.hp > 0 and pb.party_index >= 0:
			active_p_idxs.append(pb.party_index)
	# Also exclude indices already queued by earlier slot in Doubles
	for qa in _queued_player_actions:
		if str(qa.get("kind", "")) == "switch":
			active_p_idxs.append(int(qa.get("target_party_idx", -1)))

	for i in range(GameState.party.size()):
		var m: Dictionary = GameState.party[i]
		var is_egg := bool(m.get("is_egg", false))
		var cur_hp := int(m.get("hp", 0))
		var m_hp := maxi(1, int(m.get("max_hp", 1)))
		var is_act := active_p_idxs.has(i)
		var disabled := is_egg or cur_hp <= 0 or is_act
		var b := Button.new()
		b.name = "ClassicPartySlot_%d" % i
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.custom_minimum_size = Vector2(0.0, 27.0)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = disabled
		b.add_theme_stylebox_override("normal", _pt_sb("plaque_amber_selected" if is_act else "plaque_slate_row", 4.0, 2.0))
		b.add_theme_stylebox_override("hover", _pt_sb("plaque_slate_hover", 4.0, 2.0))
		b.add_theme_stylebox_override("disabled", _pt_sb("recessed_slate_pill", 4.0, 2.0))

		var hb := HBoxContainer.new()
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 6.0
		hb.offset_right = -6.0
		hb.offset_top = 2.0
		hb.offset_bottom = -2.0
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 5)
		b.add_child(hb)

		var ico_wrap := Control.new()
		ico_wrap.custom_minimum_size = Vector2(20.0, 20.0)
		ico_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ico_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(ico_wrap)

		var ico := TextureRect.new()
		ico.name = "ClassicPartyIcon"
		ico.set_anchors_preset(Control.PRESET_FULL_RECT)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var party_sp_id := str(m.get("species_id", "kindlony")).strip_edges().to_lower()
		var party_vis_id := DeoxysFormDB.resolve_effective_visual_species_id(m) if DeoxysFormDB.is_deoxys_member(m) else party_sp_id
		var party_vis_mon: Dictionary = m.duplicate()
		if party_vis_id != party_sp_id:
			party_vis_mon["species_id"] = party_vis_id
		FusionSpriteBuilder.apply_creature_icon(ico, party_vis_mon)
		if ico.texture == null:
			var fallback_tex := FusionSpriteBuilder._resolve_base_texture(party_vis_id)
			if fallback_tex == null:
				fallback_tex = BW2SpriteAtlas.get_species_texture(party_vis_id)
			ico.texture = fallback_tex
		if cur_hp <= 0:
			ico.modulate = Color(0.45, 0.45, 0.50, 0.7)
		ico_wrap.add_child(ico)

		var is_sh_party := (not is_egg) and bool(m.get("is_shiny", m.get("shiny", false)))
		if is_sh_party:
			var sh_star := TextureRect.new()
			sh_star.name = "ClassicPartyShinyStar"
			sh_star.texture = PaleodexNewEntryUI._make_gold_star_icon()
			sh_star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sh_star.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			sh_star.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sh_star.position = Vector2(0.0, 0.0)
			sh_star.custom_minimum_size = Vector2(7.0, 7.0)
			sh_star.size = Vector2(7.0, 7.0)
			ico_wrap.add_child(sh_star)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override("separation", 2)
		hb.add_child(vb)

		var top_l := Label.new()
		var parsed_st := ArenaBattler.parse_status_value(m.get("status", 0))
		var st_code := ""
		match parsed_st:
			ArenaBattler.StatusCondition.BURN: st_code = "BRN"
			ArenaBattler.StatusCondition.POISON: st_code = "PSN"
			ArenaBattler.StatusCondition.BADLY_POISONED: st_code = "TOX"
			ArenaBattler.StatusCondition.PARALYSIS: st_code = "PAR"
			ArenaBattler.StatusCondition.SLEEP: st_code = "SLP"
			ArenaBattler.StatusCondition.FREEZE: st_code = "FRZ"
		var tag := " [EGG]" if is_egg else (" [OUT]" if is_act else (" [FNT]" if cur_hp <= 0 else ((" [%s]" % st_code) if not st_code.is_empty() else "")))
		var sh_prefix := "" if is_egg else ("★" if is_sh_party else "")
		top_l.text = "FOSSIL EGG [EGG]" if is_egg else ("%s%s Lv.%d%s" % [sh_prefix, str(m.get("display_name", "?")).left(11), int(m.get("level", 1)), tag])
		top_l.clip_text = true
		top_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_l.add_theme_font_override("font", fnt)
		top_l.add_theme_font_size_override("font_size", 5)
		top_l.add_theme_color_override("font_color", Color("#E8C478") if is_egg else (Color("#FFE28A") if is_act else (Color("#E85848") if cur_hp <= 0 else Color("#FAF3E0"))))
		vb.add_child(top_l)

		var hp_row := HBoxContainer.new()
		hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hp_row.add_theme_constant_override("separation", 4)
		vb.add_child(hp_row)

		var r := clampf(float(cur_hp) / float(m_hp), 0.0, 1.0)
		var bar_col := Color("#4AE078") if r > 0.5 else (Color("#FFD24C") if r > 0.22 else Color("#FF5244"))
		var bar_bg := ColorRect.new()
		bar_bg.custom_minimum_size = Vector2(58.0, 5.0)
		bar_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar_bg.color = Color("#343C4C")
		bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar_bg.visible = not is_egg
		hp_row.add_child(bar_bg)

		var bar_track := ColorRect.new()
		bar_track.position = Vector2(1.0, 1.0)
		bar_track.size = Vector2(56.0, 3.0)
		bar_track.color = Color("#12151C")
		bar_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar_bg.add_child(bar_track)

		var bar_fill := ColorRect.new()
		bar_fill.position = Vector2(0.0, 0.0)
		bar_fill.size = Vector2(maxf(0.0, 56.0 * r), 3.0)
		bar_fill.color = bar_col
		bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar_track.add_child(bar_fill)

		var bot_l := Label.new()
		bot_l.text = "INCUBATING..." if is_egg else ("%d/%d" % [cur_hp, m_hp])
		bot_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bot_l.add_theme_font_override("font", fnt)
		bot_l.add_theme_font_size_override("font_size", 5)
		bot_l.add_theme_color_override("font_color", Color("#B8A882") if is_egg else bar_col)
		hp_row.add_child(bot_l)

		var p_idx := i
		var btn_idx := _party_buttons.size()
		b.mouse_entered.connect(func() -> void:
			if not b.disabled:
				_party_cursor = btn_idx
				_highlight_party_cursor()
		)
		b.pressed.connect(_on_party_slot_chosen.bind(p_idx))
		pgrid.add_child(b)
		_party_buttons.append(b)
		_party_indices.append(i)

	_party_cursor = 0
	for k in range(_party_buttons.size()):
		if not _party_buttons[k].disabled:
			_party_cursor = k
			break
	_highlight_party_cursor()
	_set_menu_state(MenuState.PARTY)


# ==============================================================================
# INPUT HANDLING (KEYBOARD, MOUSE & GAMEPAD)
# ==============================================================================

# Intercept target cycling before GUI focus traversal consumes Tab.
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB):
		return
	if not active or not visible or menu_state != MenuState.FIGHT:
		return
	if not is_instance_valid(arena_scene) or arena_scene._battle_over or arena_scene.is_battle_paused():
		return
	if (BugReporter != null and BugReporter.is_open()) or not is_instance_valid(_target_cycle_btn) or not _target_cycle_btn.visible:
		return
	get_viewport().set_input_as_handled()
	_cycle_target_enemy()


func _unhandled_input(event: InputEvent) -> void:
	if not active or not visible:
		return
	if BugReporter != null and BugReporter.is_open():
		return
	if not is_instance_valid(arena_scene) or arena_scene._battle_over:
		return
	if arena_scene.is_battle_paused():
		return

	# Allow clicking / pressing Confirm to speed through narration beats cleanly
	if menu_state == MenuState.MAIN and not is_executing_turn and arena_scene._run_shortcut_pressed(event):
		get_viewport().set_input_as_handled()
		_on_main_cmd_pressed(3)
		return
	if menu_state == MenuState.EXECUTING:
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			var kc := (event as InputEventKey).keycode
			if kc in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_Z]:
				_advance_requested = true
				get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_advance_requested = true
			get_viewport().set_input_as_handled()
		elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_A:
			_advance_requested = true
			get_viewport().set_input_as_handled()
		return

	if menu_state == MenuState.MAIN:
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			match (event as InputEventKey).keycode:
				KEY_1:
					_on_main_cmd_pressed(0)
					get_viewport().set_input_as_handled()
				KEY_2, KEY_B:
					_on_main_cmd_pressed(1)
					get_viewport().set_input_as_handled()
				KEY_3:
					_on_main_cmd_pressed(2)
					get_viewport().set_input_as_handled()
				KEY_4:
					_on_main_cmd_pressed(3)
					get_viewport().set_input_as_handled()
				KEY_LEFT, KEY_A:
					_main_cursor = (_main_cursor ^ 1)
					_play_ui_sfx("ui_cursor")
					_highlight_main_cursor()
					get_viewport().set_input_as_handled()
				KEY_RIGHT, KEY_D:
					_main_cursor = (_main_cursor ^ 1)
					_play_ui_sfx("ui_cursor")
					_highlight_main_cursor()
					get_viewport().set_input_as_handled()
				KEY_UP, KEY_W, KEY_DOWN, KEY_S:
					_main_cursor = (_main_cursor ^ 2)
					_play_ui_sfx("ui_cursor")
					_highlight_main_cursor()
					get_viewport().set_input_as_handled()
				KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
					_on_main_cmd_pressed(_main_cursor)
					get_viewport().set_input_as_handled()
		elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
			match (event as InputEventJoypadButton).button_index:
				JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
					_main_cursor = (_main_cursor ^ 1)
					_play_ui_sfx("ui_cursor")
					_highlight_main_cursor()
					get_viewport().set_input_as_handled()
				JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
					_main_cursor = (_main_cursor ^ 2)
					_play_ui_sfx("ui_cursor")
					_highlight_main_cursor()
					get_viewport().set_input_as_handled()
				JOY_BUTTON_A:
					_on_main_cmd_pressed(_main_cursor)
					get_viewport().set_input_as_handled()
		return

	if menu_state == MenuState.FIGHT:
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			match (event as InputEventKey).keycode:
				KEY_1:
					_on_move_card_pressed(0)
					get_viewport().set_input_as_handled()
				KEY_2:
					_on_move_card_pressed(1)
					get_viewport().set_input_as_handled()
				KEY_3:
					_on_move_card_pressed(2)
					get_viewport().set_input_as_handled()
				KEY_4:
					_on_move_card_pressed(3)
					get_viewport().set_input_as_handled()
				KEY_R:
					_on_primal_toggle_pressed()
					get_viewport().set_input_as_handled()
				KEY_ESCAPE, KEY_BACKSPACE:
					_play_ui_sfx("ui_cancel")
					_show_main_menu(_default_prompt_text())
					get_viewport().set_input_as_handled()
				KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D:
					_move_cursor = (_move_cursor ^ 1)
					_play_ui_sfx("ui_cursor")
					_highlight_move_cursor()
					_refresh_move_inspector(_move_cursor)
					get_viewport().set_input_as_handled()
				KEY_UP, KEY_W, KEY_DOWN, KEY_S:
					_move_cursor = (_move_cursor ^ 2)
					_play_ui_sfx("ui_cursor")
					_highlight_move_cursor()
					_refresh_move_inspector(_move_cursor)
					get_viewport().set_input_as_handled()
				KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
					_on_move_card_pressed(_move_cursor)
					get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
			_play_ui_sfx("ui_cancel")
			_show_main_menu(_default_prompt_text())
			get_viewport().set_input_as_handled()
		elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
			match (event as InputEventJoypadButton).button_index:
				JOY_BUTTON_B:
					_play_ui_sfx("ui_cancel")
					_show_main_menu(_default_prompt_text())
					get_viewport().set_input_as_handled()
				JOY_BUTTON_A:
					_on_move_card_pressed(_move_cursor)
					get_viewport().set_input_as_handled()
				JOY_BUTTON_Y:
					_on_primal_toggle_pressed()
					get_viewport().set_input_as_handled()
				JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
					_move_cursor = (_move_cursor ^ 1)
					_play_ui_sfx("ui_cursor")
					_highlight_move_cursor()
					_refresh_move_inspector(_move_cursor)
					get_viewport().set_input_as_handled()
				JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
					_move_cursor = (_move_cursor ^ 2)
					_play_ui_sfx("ui_cursor")
					_highlight_move_cursor()
					_refresh_move_inspector(_move_cursor)
					get_viewport().set_input_as_handled()
		return

	if menu_state == MenuState.PARTY:
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			var pkc := (event as InputEventKey).keycode
			if pkc in [KEY_ESCAPE, KEY_BACKSPACE] and not _forced_faint_switch and not _awaiting_pivot_switch:
				_play_ui_sfx("ui_cancel")
				_show_main_menu(_default_prompt_text())
				get_viewport().set_input_as_handled()
			elif pkc in [KEY_LEFT, KEY_A]:
				_move_party_cursor(-1)
				get_viewport().set_input_as_handled()
			elif pkc in [KEY_RIGHT, KEY_D]:
				_move_party_cursor(1)
				get_viewport().set_input_as_handled()
			elif pkc in [KEY_UP, KEY_W]:
				_move_party_cursor(-2)
				get_viewport().set_input_as_handled()
			elif pkc in [KEY_DOWN, KEY_S]:
				_move_party_cursor(2)
				get_viewport().set_input_as_handled()
			elif pkc in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				if _party_cursor >= 0 and _party_cursor < _party_buttons.size() and not _party_buttons[_party_cursor].disabled:
					_on_party_slot_chosen(_party_indices[_party_cursor])
				else:
					_play_ui_sfx("ui_cancel")
				get_viewport().set_input_as_handled()
			elif pkc >= KEY_1 and pkc <= KEY_6:
				var slot_hk := pkc - KEY_1
				if slot_hk >= 0 and slot_hk < _party_buttons.size() and not _party_buttons[slot_hk].disabled:
					_on_party_slot_chosen(_party_indices[slot_hk])
				else:
					_play_ui_sfx("ui_cancel")
				get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT and not _forced_faint_switch and not _awaiting_pivot_switch:
			_play_ui_sfx("ui_cancel")
			_show_main_menu(_default_prompt_text())
			get_viewport().set_input_as_handled()
		elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
			match (event as InputEventJoypadButton).button_index:
				JOY_BUTTON_B:
					if not _forced_faint_switch and not _awaiting_pivot_switch:
						_play_ui_sfx("ui_cancel")
						_show_main_menu(_default_prompt_text())
						get_viewport().set_input_as_handled()
				JOY_BUTTON_A:
					if _party_cursor >= 0 and _party_cursor < _party_buttons.size() and not _party_buttons[_party_cursor].disabled:
						_on_party_slot_chosen(_party_indices[_party_cursor])
					get_viewport().set_input_as_handled()
				JOY_BUTTON_DPAD_LEFT:
					_move_party_cursor(-1)
					get_viewport().set_input_as_handled()
				JOY_BUTTON_DPAD_RIGHT:
					_move_party_cursor(1)
					get_viewport().set_input_as_handled()
				JOY_BUTTON_DPAD_UP:
					_move_party_cursor(-2)
					get_viewport().set_input_as_handled()
				JOY_BUTTON_DPAD_DOWN:
					_move_party_cursor(2)
					get_viewport().set_input_as_handled()


# ==============================================================================
# COMMAND DISPATCHERS
# ==============================================================================

func _on_main_cmd_pressed(cmd_idx: int) -> void:
	if not active or is_executing_turn or not is_instance_valid(arena_scene) or arena_scene._battle_over:
		return
	match cmd_idx:
		0: # FIGHT
			_play_ui_sfx("ui_confirm")
			_open_fight_menu()
		1: # BAG
			_play_ui_sfx("ui_confirm")
			arena_scene.open_battle_bag()
		2: # POKéMON
			_play_ui_sfx("ui_confirm")
			_open_party_menu(false)
		3: # RUN
			_on_run_command_pressed()


func _on_move_card_pressed(slot_idx: int) -> void:
	if not active or is_executing_turn or slot_idx < 0 or slot_idx >= _move_meta.size():
		return
	if _move_buttons[slot_idx].disabled:
		_play_ui_sfx("ui_cancel")
		return
	var mv: MoveVFXData = _move_meta[slot_idx].get("move") as MoveVFXData
	if mv == null:
		return
	_play_ui_sfx("ui_confirm")
	_queue_player_move_action(mv, false)


func _queue_player_move_action(mv: MoveVFXData, is_two_turn_release: bool) -> void:
	var pb := _current_selecting_battler()
	var prio := AbilityManager.get_effective_move_priority(pb, mv) if (is_instance_valid(pb) and mv != null) else 0
	var act := {
		"kind": "move",
		"is_player": true,
		"slot": _selecting_player_slot,
		"battler": pb,
		"move": mv,
		"target_slot": _selected_target_enemy_slot,
		"priority": prio,
		"primal": bool(_queued_primal_for_slot.get(_selecting_player_slot, false)),
		"two_turn_release": is_two_turn_release,
	}
	_submit_player_action(act)


func _on_party_slot_chosen(party_idx: int) -> void:
	if not active or not is_instance_valid(arena_scene):
		return
	if party_idx < 0 or party_idx >= GameState.party.size():
		return
	if bool(GameState.party[party_idx].get("is_egg", false)) or int(GameState.party[party_idx].get("hp", 0)) <= 0:
		_play_ui_sfx("ui_cancel")
		return
	_play_ui_sfx("ui_confirm")
	if _awaiting_pivot_switch:
		pivot_choice_selected.emit(party_idx)
		return
	if _forced_faint_switch:
		_forced_faint_switch = false
		_perform_forced_switch_and_continue(party_idx)
		return
	var act := {
		"kind": "switch",
		"is_player": true,
		"slot": _selecting_player_slot,
		"target_party_idx": party_idx,
		"priority": 6,
	}
	_submit_player_action(act)


func _perform_forced_switch_and_continue(party_idx: int) -> void:
	is_executing_turn = true
	_set_menu_state(MenuState.EXECUTING)
	arena_scene._awaiting_faint_switch = false
	var target_slot := _forced_faint_slot
	arena_scene.perform_classic_party_switch(target_slot, party_idx, true)
	var p_list := _get_active_player_battlers()
	var pb: ArenaBattler = p_list[target_slot] if (target_slot >= 0 and target_slot < p_list.size()) else (arena_scene.player_battler as ArenaBattler)
	if is_instance_valid(pb):
		on_battler_switched_in(pb, true, target_slot)
		await _show_turn_message("Go! %s!" % pb.display_name.to_upper(), 0.72)
		if pb.hp <= 0:
			await _show_turn_message("%s fainted from the entry hazards!" % pb.display_name.to_upper(), 0.72)
			if is_instance_valid(arena_scene) and arena_scene._faint_transition_in_progress:
				var hw := 0.0
				while arena_scene._faint_transition_in_progress and hw < 4.5:
					await get_tree().process_frame
					hw += get_process_delta_time()
	is_executing_turn = false
	if not active or not is_instance_valid(arena_scene) or arena_scene._battle_over:
		return
	# Handle entry-hazard KO on the incoming replacement OR a second fainted 2v2 Doubles ally!
	var next_faint_slot := _forced_faint_slot if _forced_faint_switch else _find_next_fainted_player_slot_needing_replacement()
	if next_faint_slot >= 0:
		_forced_faint_switch = true
		_forced_faint_slot = next_faint_slot
		_open_party_menu(true)
		return
	_finish_classic_round()


func _on_run_command_pressed() -> void:
	if not is_instance_valid(arena_scene):
		return
	if not arena_scene.is_wild_run_available():
		_play_ui_sfx("ui_cancel")
		_show_main_menu("No! There's no running from a Trainer battle!")
		return
	var pb := _current_selecting_battler()
	if is_instance_valid(pb):
		var free_wild_escape := pb.has_ability("run_away") or pb.get_held_item_id() == "smoke_ball" or pb.has_type("ghost")
		if not free_wild_escape:
			var trap := pb.get_trapping_ability_name()
			if not trap.is_empty():
				_play_ui_sfx("ui_cancel")
				_show_main_menu("Can't escape! %s is trapped by %s!" % [pb.display_name.to_upper(), trap.to_upper()])
				return
	_play_ui_sfx("ui_confirm")
	var act := {
		"kind": "run",
		"is_player": true,
		"slot": _selecting_player_slot,
		"priority": 6,
	}
	_submit_player_action(act)


func _submit_player_action(act: Dictionary) -> void:
	_queued_player_actions.append(act)
	# In 2v2 Doubles, ask for the second alive player slot's action too (unless Running!)
	var p_list := _get_active_player_battlers()
	if str(act.get("kind", "")) != "run" and p_list.size() > 1:
		for next_slot in range(_selecting_player_slot + 1, p_list.size()):
			if is_instance_valid(p_list[next_slot]) and p_list[next_slot].hp > 0:
				_selecting_player_slot = next_slot
				_sync_doubles_focus_plate()
				_show_main_menu(_default_prompt_text())
				return
	_execute_full_turn()


# ==============================================================================
# AUTHENTIC CLASSIC POKÉMON TURN RESOLUTION ENGINE
# ==============================================================================

func _compute_effective_speed(b: ArenaBattler) -> float:
	if not is_instance_valid(b):
		return 1.0
	var s := float(b.spd)
	var stg := int(b.stat_stages.get("spd", 0))
	s *= b.get_stage_multiplier_from_value(stg)
	if b.status == ArenaBattler.StatusCondition.PARALYSIS and not b.has_ability("quick_feet"):
		s *= 0.5
	elif b.status != ArenaBattler.StatusCondition.NONE and b.has_ability("quick_feet"):
		s *= 1.5
	# Held Relics: Choice Scarf (classic 1.5x), Speed/Tempo Relics, Macho Brace, Monarch Haste, Booster Energy & Unburden!
	var hitem := b.get_held_item_id()
	if hitem == "choice_scarf":
		s *= 1.5
	elif not hitem.is_empty():
		var rdata := RelicManager.get_relic_data(hitem)
		var ms_m := float(rdata.get("move_speed_mult", 1.0))
		if not is_equal_approx(ms_m, 1.0):
			s *= ms_m
		var cd_m := float(rdata.get("cooldown_mult", 1.0))
		if cd_m > 0.0 and cd_m < 0.99:
			# Translate real-time cooldown haste relics (Chrono Capacitor, Chrono Treads, Kanto Badge Case, Grand Champion's Seal, Apex Scarf) into Speed!
			s *= (1.0 + (1.0 - cd_m) * 0.5)
	var bs := _get_bstate(b)
	if int(bs.get("monarch_haste_turns", 0)) > 0:
		s *= 1.20
	if b.protosynthesis_active and b.protosynthesis_stat == "spd":
		s *= 1.50
	if b.beast_boost_stat == "spd" and b.beast_boost_bonus > 0.0:
		s *= (1.0 + clampf(b.beast_boost_bonus, 0.0, 0.45))
	if b._unburden_active:
		s *= 2.0
	if b._sticky_web_debuffed:
		s *= 0.80
	if b.is_pure_primal_awakened():
		s *= ArenaBattler.PRIMAL_STAT_MULT
	var w := GameState.active_weather
	var rain_or_damp := (w == GameState.Weather.RAIN) or RelicManager.has_damp_amber_shard(b)
	if (w == GameState.Weather.SUN and b.has_ability("chlorophyll")) \
		or (rain_or_damp and b.has_ability("swift_swim")) \
		or (w == GameState.Weather.SANDSTORM and b.has_ability("sand_rush")) \
		or (w == GameState.Weather.SNOW and b.has_ability("slush_rush")):
		s *= 2.0
	var side := b.get_battle_side()
	if int((_side_screens_turns.get(side, {}) as Dictionary).get("tailwind", 0)) > 0:
		s *= 2.0
	if b.has_ability("thermal_updraft"):
		s *= 1.20
	if b.has_ability("run_away"):
		s *= 1.15
	if b.has_ability("conduit_overclock") and GameState.active_terrain == GameState.Terrain.ELECTRIC:
		s *= 1.15
	return maxf(1.0, s)


func _build_enemy_actions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var e_list := _get_active_enemy_battlers()
	var p_list := _get_active_player_battlers()
	var alive_p_slots: Array[int] = []
	for pi in range(p_list.size()):
		if is_instance_valid(p_list[pi]) and p_list[pi].hp > 0:
			alive_p_slots.append(pi)
	if alive_p_slots.is_empty():
		return out

	for ei in range(e_list.size()):
		var eb := e_list[ei]
		if not is_instance_valid(eb) or eb.hp <= 0:
			continue
		var t_slot: int = alive_p_slots[randi() % alive_p_slots.size()]
		var tgt_p: ArenaBattler = p_list[t_slot]
		var bs := _get_bstate(eb)
		var mv: MoveVFXData = null
		var two_turn_rel := false
		if bs.get("two_turn_move") is MoveVFXData:
			mv = bs["two_turn_move"] as MoveVFXData
			two_turn_rel = true
		else:
			mv = _choose_enemy_classic_move(eb, tgt_p, ei)
		if mv == null:
			mv = eb.get_struggle_move()
		var prio := AbilityManager.get_effective_move_priority(eb, mv)
		var wants_primal := eb.can_primal_awaken()
		out.append({
			"kind": "move",
			"is_player": false,
			"slot": ei,
			"battler": eb,
			"move": mv,
			"target_slot": t_slot,
			"priority": prio,
			"primal": wants_primal,
			"two_turn_release": two_turn_rel,
		})
	return out


# Scale only the current cast. Real-time timers, guards and damage ramps never enter this path.
func classic_move_scale(attacker: ArenaBattler, spread: bool) -> float:
	var mult := 0.75 if spread else 1.0
	if attacker.is_player or not is_instance_valid(arena_scene):
		return mult
	var ctx: Dictionary = arena_scene._battle_context
	if ctx.get("is_pvp", false):
		return mult
	var trainer := str(ctx.get("mode", "wild")) == "trainer" or bool(ctx.get("is_trainer_battle", false))
	var major: bool = trainer or attacker.is_alpha or bool(ctx.get("is_legendary", false)) or arena_scene._is_major_boss_battle()
	return mult * DifficultyManager.get_enemy_damage_multiplier(major, not major)


func _choose_enemy_classic_move(eb: ArenaBattler, target: ArenaBattler, slot_idx: int) -> MoveVFXData:
	var bs := _get_bstate(eb)
	var candidates: Array[MoveVFXData] = []
	var available := eb.moves.duplicate()
	if is_instance_valid(arena_scene) and eb == arena_scene.enemy_battler and is_instance_valid(arena_scene.triple_boss_controller):
		var guardian: TripleFusionBossController = arena_scene.triple_boss_controller
		if guardian.is_active():
			# Exactly one action per turn. Broken heads lose their moves immediately.
			if turn_number % 4 == 0:
				var convergence := MoveDatabase.get_move(guardian.tri_convergence_move)
				if not _is_move_locked_in_classic(eb, false, slot_idx, convergence):
					return convergence
			available.clear()
			for head in guardian.get_living_head_indices():
				for id in guardian.heads[head].moveset:
					available.append(MoveDatabase.get_move(id))
	for mv in available:
		if mv == null:
			continue
		if _is_move_locked_in_classic(eb, false, slot_idx, mv):
			continue
		if mv.requires_fresh_switch_in_sec > 0.0 and int(bs.get("turns_on_field", 0)) > 0:
			continue
		candidates.append(mv)
	if candidates.is_empty():
		return eb.get_struggle_move()
	# Smart classic Pokémon scoring: prefers super-effective STAB damage, heals when low HP, uses status early
	var best_mv: MoveVFXData = candidates[0]
	var best_score := -9999.0
	var hp_ratio := float(eb.hp) / float(maxi(1, eb.max_hp))
	for mv in candidates:
		var score := randf_range(0.0, 14.0)
		if mv.category == MoveVFXData.Category.STATUS:
			if mv.heal_percent > 0.0:
				score += 95.0 if hp_ratio < 0.45 else -30.0
			elif mv.inflicts_status != ArenaBattler.StatusCondition.NONE and is_instance_valid(target) and target.status == ArenaBattler.StatusCondition.NONE:
				score += 52.0
			elif not mv.self_stat_changes.is_empty() and hp_ratio > 0.60:
				var useful:=false
				for stat in mv.self_stat_changes:
					if int(mv.self_stat_changes[stat])>0 and int(eb.stat_stages.get(stat,0))<3:useful=true
				score+=54.0 if useful else -65.0
			elif mv.grants_protect:
				score += 20.0 if int(bs.get("turns_on_field", 0)) > 0 else -15.0
			else:
				score += 24.0
		else:
			var eff_t := eb.get_effective_move_type(mv)
			var mult := eb.get_type_effectiveness(eff_t, target, mv.move_id) if is_instance_valid(target) else 1.0
			var stab := 1.5 if eb.has_type(eff_t) else 1.0
			if not is_instance_valid(target):return mv
			var offense:=eb.atk if mv.category==MoveVFXData.Category.PHYSICAL else eb.sp_atk
			var defense:=target.def if mv.category==MoveVFXData.Category.PHYSICAL else target.sp_def
			var eff_pwr := float(maxi(20, mv.power)) * mult * stab * clampf(float(offense)/maxi(1,defense),0.58,1.65)
			if target.is_immune_to_move(mv,eb):
				eff_pwr=-210.0
			elif mv.priority>0 and target.hp*4<target.max_hp and mult>=1.:
				eff_pwr+=41.0
			score += eff_pwr
			if mult <= 0.01:
				score -= 200.0
		if score > best_score:
			best_score = score
			best_mv = mv
	return best_mv


func _execute_full_turn() -> void:
	if is_executing_turn or not is_instance_valid(arena_scene) or arena_scene._battle_over:
		return
	is_executing_turn = true
	_enemy_replaced_this_turn.clear()
	_player_replaced_this_turn.clear()
	_pending_sendout_announce.clear()
	_set_menu_state(MenuState.EXECUTING)
	turn_started.emit(turn_number)

	# Clear per-turn transient flags (flinch, protect, endure, spiky shield & burning bulwark reset every turn!)
	for b in _get_active_player_battlers() + _get_active_enemy_battlers():
		if is_instance_valid(b):
			var bs := _get_bstate(b)
			bs["flinched"] = false
			bs["protect_active"] = false
			_clear_transient_turn_flags(b)

	var all_actions: Array[Dictionary] = []
	for pa in _queued_player_actions:
		all_actions.append(pa)
	_queued_player_actions.clear()
	_queued_primal_for_slot.clear()

	var enemy_actions := _build_enemy_actions()
	for ea in enemy_actions:
		all_actions.append(ea)

	# Assign speed + random tie-breaker for authentic Priority -> Speed sorting (with Trick Room reversal!)
	var trick_room := _trick_room_turns_left > 0
	for a in all_actions:
		var b_ref: ArenaBattler = a.get("battler") as ArenaBattler
		if b_ref == null:
			var pl := _get_active_player_battlers()
			var sl := int(a.get("slot", 0))
			if bool(a.get("is_player", true)) and sl < pl.size():
				b_ref = pl[sl]
		a["eff_speed"] = _compute_effective_speed(b_ref)
		a["tie_roll"] = randf()

	all_actions.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa := int(a.get("priority", 0))
		var pb := int(b.get("priority", 0))
		if pa != pb:
			return pa > pb
		var sa := float(a.get("eff_speed", 1.0))
		var sb := float(b.get("eff_speed", 1.0))
		if absf(sa - sb) > 0.01:
			return (sa < sb) if trick_room else (sa > sb)
		return float(a.get("tie_roll", 0.0)) > float(b.get("tie_roll", 0.0))
	)

	# Execute Mega Evolution / Ultra Burst / Primal Awakening BEFORE turn order (Gen 7+ Mega Speed recalculates!)
	var any_transformed := false
	for a in all_actions:
		if str(a.get("kind", "")) == "move" and bool(a.get("primal", false)):
			var pb_act: ArenaBattler = a.get("battler") as ArenaBattler
			if is_instance_valid(pb_act) and pb_act.hp > 0 and pb_act.can_primal_awaken():
				var was_mega := pb_act.can_mega_evolve()
				var was_ultra := was_mega and pb_act.get_held_item_id() in ["ultranecrozium_z", "ultranecrozium_relic"]
				var ok_tr := false
				if bool(a.get("is_player", true)):
					ok_tr = bool(arena_scene.trigger_primal_awakening(pb_act))
				else:
					ok_tr = bool(arena_scene.trigger_enemy_boss_primal_awakening(pb_act))
				if ok_tr:
					any_transformed = true
					_ensure_pp_initialized(pb_act, bool(a.get("is_player", true)), int(a.get("slot", 0)))
					var tr_lbl := _format_battler_label(pb_act, bool(a.get("is_player", true)))
					if was_ultra:
						await _show_turn_message("%s triggered ULTRA BURST!" % tr_lbl, 0.78)
					elif was_mega:
						await _show_turn_message("%s MEGA EVOLVED!" % tr_lbl, 0.78)
					else:
						await _show_turn_message("%s underwent PRIMAL AWAKENING!" % tr_lbl, 0.78)
	if any_transformed:
		for a in all_actions:
			var b_ref2: ArenaBattler = a.get("battler") as ArenaBattler
			if is_instance_valid(b_ref2):
				a["eff_speed"] = _compute_effective_speed(b_ref2)
		all_actions.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var pa := int(a.get("priority", 0))
			var pb := int(b.get("priority", 0))
			if pa != pb:
				return pa > pb
			var sa := float(a.get("eff_speed", 1.0))
			var sb := float(b.get("eff_speed", 1.0))
			if absf(sa - sb) > 0.01:
				return (sa < sb) if trick_room else (sa > sb)
			return float(a.get("tie_roll", 0.0)) > float(b.get("tie_roll", 0.0))
		)

	# Execute each action sequentially in classic Pokémon turn order!
	for idx in range(all_actions.size()):
		if not active or not is_instance_valid(arena_scene) or arena_scene._battle_over:
			is_executing_turn = false
			return
		var a: Dictionary = all_actions[idx]
		var kind := str(a.get("kind", ""))

		if kind == "run":
			var escaped := await _resolve_run_attempt()
			if escaped:
				is_executing_turn = false
				return
			continue

		if kind == "bag_item":
			var b_iid := str(a.get("item_id", "")).strip_edges().to_lower()
			var b_lbl := str(a.get("item_label", "ITEM"))
			var b_tgt := str(a.get("target_name", "PARTNER"))
			var b_slot := int(a.get("slot", 0))
			if arena_scene.has_method("play_battle_item_vfx"):
				arena_scene.play_battle_item_vfx(true, b_iid, b_slot)
			if b_iid in ["revive", "max_revive"]:
				await _show_turn_message("%s was revived with %s!" % [b_tgt, b_lbl], 0.68)
			elif b_iid == "amber_elixir":
				await _show_turn_message("Used %s on %s! HP, Status & PP fully restored!" % [b_lbl, b_tgt], 0.72)
			elif GameState.is_berry_item(b_iid):
				await _show_turn_message("Fed %s to %s!" % [b_lbl, b_tgt], 0.65)
			else:
				await _show_turn_message("Used %s on %s!" % [b_lbl, b_tgt], 0.65)
			continue

		if kind == "ball_failed":
			await _show_turn_message("Oh no! The wild %s broke free!" % str(a.get("wild_name", "POKéMON")).to_upper(), 0.75)
			continue

		if kind == "switch":
			var sw_slot := int(a.get("slot", 0))
			var target_p_idx := int(a.get("target_party_idx", -1))
			var p_list_sw := _get_active_player_battlers()
			var old_b: ArenaBattler = p_list_sw[sw_slot] if (sw_slot >= 0 and sw_slot < p_list_sw.size()) else (arena_scene.player_battler as ArenaBattler)
			var old_name: String = old_b.display_name.to_upper() if is_instance_valid(old_b) else "PARTNER"
			await _show_turn_message("%s, come back!" % old_name, 0.50)
			if arena_scene.perform_classic_party_switch(sw_slot, target_p_idx, false):
				var p_list_after := _get_active_player_battlers()
				var new_b: ArenaBattler = p_list_after[sw_slot] if (sw_slot >= 0 and sw_slot < p_list_after.size()) else (arena_scene.player_battler as ArenaBattler)
				if is_instance_valid(new_b):
					on_battler_switched_in(new_b, true, sw_slot)
					await _show_turn_message("Go! %s!" % new_b.display_name.to_upper(), 0.65)
					if new_b.hp <= 0:
						await _show_turn_message("%s fainted from the entry hazards!" % new_b.display_name.to_upper(), 0.72)
						if arena_scene._faint_transition_in_progress:
							var sw_hw := 0.0
							while arena_scene._faint_transition_in_progress and sw_hw < 4.5:
								await get_tree().process_frame
								sw_hw += get_process_delta_time()
						if not active or not is_instance_valid(arena_scene) or arena_scene._battle_over:
							is_executing_turn = false
							return
						if _forced_faint_switch:
							is_executing_turn = false
							_open_party_menu(true)
							return
			continue

		if kind == "move":
			var mv_is_p := bool(a.get("is_player", true))
			var mv_slot := int(a.get("slot", 0))
			if (not mv_is_p and bool(_enemy_replaced_this_turn.get(mv_slot, false))) or (mv_is_p and bool(_player_replaced_this_turn.get(mv_slot, false))):
				continue
			await _resolve_move_action(a, all_actions, idx)
			if not active or not is_instance_valid(arena_scene) or arena_scene._battle_over:
				is_executing_turn = false
				return
			# If trainer is mid-sendout after a foe fainted, pause briefly until sendout completes
			if arena_scene._faint_transition_in_progress:
				var wait_s := 0.0
				while arena_scene._faint_transition_in_progress and wait_s < 4.5:
					await get_tree().process_frame
					wait_s += get_process_delta_time()
			while not _pending_sendout_announce.is_empty():
				var s_line: String = str(_pending_sendout_announce.pop_front())
				await _show_turn_message(s_line, 0.65)
			if not _pending_pivot_request.is_empty() and active and is_instance_valid(arena_scene) and not arena_scene._battle_over:
				var preq: Dictionary = _pending_pivot_request.duplicate(true)
				_pending_pivot_request.clear()
				var p_out: ArenaBattler = preq.get("outgoing") as ArenaBattler
				var p_mid: String = str(preq.get("move_id", ""))
				var p_bp: Dictionary = preq.get("baton_payload", {}) as Dictionary
				var is_bp_req: bool = (p_mid == "baton_pass") or (not p_bp.is_empty())
				var elig: Array[int] = arena_scene.battle_controller.get_eligible_player_switch_indices(p_out) if is_instance_valid(arena_scene.battle_controller) else []
				if is_instance_valid(p_out) and p_out.hp > 0 and not elig.is_empty():
					var chosen_pivot_idx: int = elig[0]
					if elig.size() >= 2 and (not instant_turn_pacing or force_interactive_pivot_in_tests):
						_awaiting_pivot_switch = true
						var piv_title := "PASS BATON TO WHICH POKéMON?" if is_bp_req else "CHOOSE ALLY TO PIVOT INTO!"
						_open_party_menu(false, piv_title)
						chosen_pivot_idx = await pivot_choice_selected
						_awaiting_pivot_switch = false
						_set_menu_state(MenuState.EXECUTING)
					if active and is_instance_valid(arena_scene) and not arena_scene._battle_over:
						arena_scene.battle_controller.complete_player_pivot_or_baton(p_out, chosen_pivot_idx, p_bp, is_bp_req)
						if arena_scene._faint_transition_in_progress:
							var pv_w := 0.0
							while arena_scene._faint_transition_in_progress and pv_w < 4.5:
								await get_tree().process_frame
								pv_w += get_process_delta_time()
						while not _pending_sendout_announce.is_empty():
							var ps_line: String = str(_pending_sendout_announce.pop_front())
							await _show_turn_message(ps_line, 0.65)

	# End-of-Turn Classic Pokémon Phase! Always runs for surviving battlers even if a slot fainted mid-turn!
	if active and is_instance_valid(arena_scene) and not arena_scene._battle_over:
		await _resolve_end_of_turn()

	is_executing_turn = false
	if not active or not is_instance_valid(arena_scene) or arena_scene._battle_over:
		return
	if _forced_faint_switch:
		_open_party_menu(true)
		return

	_finish_classic_round()


func _begin_next_turn(prompt_txt: String) -> void:
	_selecting_player_slot = _first_alive_player_slot()
	_selected_target_enemy_slot = _first_alive_enemy_slot()
	_queued_player_actions.clear()
	_queued_primal_for_slot.clear()
	if is_instance_valid(arena_scene) and is_instance_valid(arena_scene.battle_hud):
		arena_scene.battle_hud.set_turn_based_turn_number(turn_number)
	_sync_hud_field_turns()
	_sync_doubles_focus_plate()
	_show_main_menu(prompt_txt)


func _resolve_run_attempt() -> bool:
	_escape_attempts += 1
	var pb := _current_selecting_battler()
	var eb := _current_target_enemy()
	var guaranteed := false
	if is_instance_valid(pb):
		if pb.has_ability("run_away") or pb.get_held_item_id() == "smoke_ball" or pb.has_type("ghost"):
			guaranteed = true
	var p_spd := _compute_effective_speed(pb)
	var e_spd := _compute_effective_speed(eb)
	if not guaranteed and p_spd >= e_spd:
		guaranteed = true
	var escaped := guaranteed
	if not escaped:
		var odds := int(floor((p_spd * 128.0) / maxf(1.0, e_spd))) + 30 * _escape_attempts
		escaped = (odds >= 256) or (randi() % 256 < odds)
	if escaped:
		if AudioManager != null:
			AudioManager.play_sfx("ledge_hop", 0.02, -2.0)
		await _show_turn_message("Got away safely!", 0.72)
		arena_scene._finish_and_exit_battle("flee")
		return true
	await _show_turn_message("Can't escape!", 0.75)
	return false


func _resolve_move_action(action: Dictionary, all_actions: Array[Dictionary], action_idx: int) -> void:
	var is_p := bool(action.get("is_player", true))
	var slot_i := int(action.get("slot", 0))
	var attacker: ArenaBattler = action.get("battler") as ArenaBattler
	var mv: MoveVFXData = action.get("move") as MoveVFXData
	if not is_instance_valid(attacker) or attacker.hp <= 0 or mv == null:
		return

	# Resolve target (retarget alive foe if primary target already fainted in 2v2 / 1v3!)
	var opp_list := _get_active_enemy_battlers() if is_p else _get_active_player_battlers()
	var t_slot := int(action.get("target_slot", 0))
	var target: ArenaBattler = opp_list[t_slot] if (t_slot >= 0 and t_slot < opp_list.size()) else null
	if not is_instance_valid(target) or target.hp <= 0:
		target = null
		for cand in opp_list:
			if is_instance_valid(cand) and cand.hp > 0:
				target = cand
				break
	if not is_instance_valid(target):
		return

	var bs := _get_bstate(attacker)
	var atk_label := _format_battler_label(attacker, is_p)
	var tgt_label := _format_battler_label(target, not is_p)

	# Breaking a head interrupts the next boss action, even if the boss moved
	# first this round. Consume it once, before PP or a queued attack is spent.
	if not is_p and bs.get("head_stagger", false) and _active_trio() != null:
		bs.erase("head_stagger")
		await _show_turn_message("%s lost its footing as the head broke!" % atk_label)
		return

	# Authentic Gen 2-9 Destiny Bond: persists across end-of-turn until the user's NEXT move attempt!
	if bool(bs.get("destiny_bond", false)):
		bs["destiny_bond"] = false
		attacker._destiny_bond_timer = 0.0

	# 1. Pre-Move Classic Pokémon Status Checks: Flinch -> Sleep -> Freeze -> Paralysis!
	# Note: If interrupted during a two-turn semi-invulnerable move (Fly/Dig/Dive/Phantom Force), clear untargetable state!
	if bool(bs.get("flinched", false)):
		bs["flinched"] = false
		bs["two_turn_move"] = null
		bs["two_turn_target"] = null
		attacker._untargetable_timer = 0.0
		attacker._untargetable_move_id = ""
		attacker.on_non_protect_move_used()
		_set_two_turn_sprite_hidden(attacker, false)
		await _show_turn_message("%s flinched and couldn't move!" % atk_label, 0.75)
		if attacker.has_ability("steadfast"):
			if attacker.modify_stat_stage("spd", 1, true) > 0:
				AbilityManager.emit_ability_proc(attacker, "steadfast", "SPD +1")
				await _show_turn_message("%s's Steadfast raised its Speed!" % atk_label, 0.58)
		return

	if attacker.status == ArenaBattler.StatusCondition.SLEEP:
		var st := int(bs.get("sleep_turns", 0))
		if st <= 0:
			st = randi_range(1, 3)
		st -= 1
		bs["sleep_turns"] = st
		if st > 0:
			bs["two_turn_move"] = null
			bs["two_turn_target"] = null
			attacker._untargetable_timer = 0.0
			attacker._untargetable_move_id = ""
			attacker.on_non_protect_move_used()
			_set_two_turn_sprite_hidden(attacker, false)
			await _show_turn_message("%s is fast asleep." % atk_label, 0.72)
			return
		attacker.clear_status()
		await _show_turn_message("%s woke up!" % atk_label, 0.65)

	if attacker.status == ArenaBattler.StatusCondition.FREEZE:
		var thaw_by_fire := mv.move_id in ["flame_wheel", "sacred_fire", "sacred_fire_plus", "flare_blitz", "scald", "steam_eruption"]
		if thaw_by_fire or randf() < 0.20:
			attacker.clear_status()
			await _show_turn_message("%s thawed out!" % atk_label, 0.65)
		else:
			bs["two_turn_move"] = null
			bs["two_turn_target"] = null
			attacker._untargetable_timer = 0.0
			attacker._untargetable_move_id = ""
			attacker.on_non_protect_move_used()
			_set_two_turn_sprite_hidden(attacker, false)
			await _show_turn_message("%s is frozen solid!" % atk_label, 0.72)
			return

	if attacker.status == ArenaBattler.StatusCondition.PARALYSIS:
		if randf() < 0.25:
			bs["two_turn_move"] = null
			bs["two_turn_target"] = null
			attacker._untargetable_timer = 0.0
			attacker._untargetable_move_id = ""
			attacker.on_non_protect_move_used()
			_set_two_turn_sprite_hidden(attacker, false)
			await _show_turn_message("%s is paralyzed! It can't move!" % atk_label, 0.75)
			return

	# 2. Classic Conditional Checks (Fake Out turn-1, Sucker Punch target attacking)
	if mv.requires_fresh_switch_in_sec > 0.0 and int(bs.get("turns_on_field", 0)) > 0:
		attacker.on_non_protect_move_used()
		_consume_pp(attacker, is_p, slot_i, mv, target)
		await _show_turn_message("%s used %s! But it failed!" % [atk_label, mv.display_name.to_upper()], 0.72)
		return

	if mv.requires_target_winding_up:
		var foe_attacking_later := false
		for rem_i in range(action_idx + 1, all_actions.size()):
			var ra := all_actions[rem_i]
			if ra.get("battler") == target and str(ra.get("kind", "")) == "move":
				var rmv := ra.get("move") as MoveVFXData
				if rmv != null and rmv.category != MoveVFXData.Category.STATUS:
					foe_attacking_later = true
					break
		if not foe_attacking_later:
			attacker.on_non_protect_move_used()
			_consume_pp(attacker, is_p, slot_i, mv, target)
			await _show_turn_message("%s used %s! But it failed!" % [atk_label, mv.display_name.to_upper()], 0.72)
			return

	# 3. Two-Turn Semi-Invulnerable Moves (Fly / Dig / Dive / Phantom Force)
	if mv.untargetable_duration > 0.0 and not bool(action.get("two_turn_release", false)):
		bs["two_turn_move"] = mv
		bs["two_turn_target"] = target
		attacker._untargetable_timer = 99.0
		attacker._untargetable_move_id = mv.move_id.strip_edges().to_lower()
		_set_two_turn_sprite_hidden(attacker, true)
		var v_txt := "%s vanished!" % atk_label
		match mv.move_id:
			"fly": v_txt = "%s flew up high!" % atk_label
			"dig": v_txt = "%s burrowed its way under the ground!" % atk_label
			"dive": v_txt = "%s hid underwater!" % atk_label
			"phantom_force": v_txt = "%s vanished instantly!" % atk_label
			"shadow_force": v_txt = "%s vanished into the shadows!" % atk_label
		await _show_turn_message(v_txt, 0.72)
		return
	elif bool(action.get("two_turn_release", false)):
		bs["two_turn_move"] = null
		bs["two_turn_target"] = null
		attacker._untargetable_timer = 0.0
		attacker._untargetable_move_id = ""
		_set_two_turn_sprite_hidden(attacker, false)

	# 4. Consume PP & Announce Move!
	_consume_pp(attacker, is_p, slot_i, mv, target)
	var pre_target_hp := target.hp
	var pre_target_status := target.status
	var pre_target_was_fly := target.is_untargetable() and target._untargetable_move_id == "fly"
	# A voluntary switch earlier in the round is not a KO caused by this hit.
	var already_switched := _was_replaced_this_turn(target)
	var pre_target_species := target.species_id
	var pre_target_item := target.get_held_item_id()
	var pre_target_monarch_used := target._monarch_endure_used
	var pre_target_dbond := bool(_get_bstate(target).get("destiny_bond", false)) or target.is_destiny_bond_active()
	var pre_attacker_hp := attacker.hp
	var pre_attacker_status := attacker.status
	var pre_attacker_item := attacker.get_held_item_id()
	var pre_attacker_disabled := attacker._cursed_body_disabled_turns
	var pre_weather := GameState.active_weather
	var pre_terrain := GameState.active_terrain
	_last_forced_switch_result = ""

	# Play full HD-2D move animation + signature VFX + audio using exact fighter slot coordinates!
	var orig_xz := Vector2(-3.45, 0.35) if is_p else Vector2(3.45, -0.35)
	var dst_xz := Vector2(3.45, -0.35) if is_p else Vector2(-3.45, 0.35)
	if is_instance_valid(arena_scene.pb_engine):
		var pbe: PBRankedArenaEngine = arena_scene.pb_engine as PBRankedArenaEngine
		var src_arr: Array[BattleFighterNode] = pbe.player_fighters if is_p else pbe.enemy_fighters
		var dst_arr: Array[BattleFighterNode] = pbe.enemy_fighters if is_p else pbe.player_fighters
		if slot_i >= 0 and slot_i < src_arr.size() and is_instance_valid(src_arr[slot_i]):
			orig_xz = src_arr[slot_i].arena_pos_xz
		else:
			orig_xz = pbe.player_pos if is_p else pbe.enemy_pos
		var actual_t_slot := opp_list.find(target)
		if actual_t_slot >= 0 and actual_t_slot < dst_arr.size() and is_instance_valid(dst_arr[actual_t_slot]):
			dst_xz = dst_arr[actual_t_slot].arena_pos_xz
		else:
			dst_xz = pbe.enemy_pos if is_p else pbe.player_pos
	var dir_xz := (dst_xz - orig_xz).normalized()
	if dir_xz.length_squared() < 0.001:
		dir_xz = Vector2.RIGHT if is_p else Vector2.LEFT
	var atk_kind := ArenaBattler.get_move_attack_kind(mv)

	_set_exec_message("%s used %s!" % [atk_label, mv.display_name.to_upper()])
	if TrainerSettings == null or TrainerSettings.battle_animations_enabled:
		arena_scene._on_pb_move_launched(is_p, mv, atk_kind, orig_xz, dir_xz, dst_xz, attacker, target)
		await _wait_beat(0.36)
	else:
		await _wait_beat(0.18)

	# 5. Execute Move via ArenaBattler's full Pokémon formula!
	# In 2v2 Doubles / 1v3 Trio Bosses, authentic Spread Moves (Earthquake, Surf, Rock Slide, Blizzard, etc.)
	# strike ALL opposing active battlers at Gen 4-9 0.75x spread power!
	var alive_spread_targets: Array[ArenaBattler] = []
	if mv.category != MoveVFXData.Category.STATUS and ArenaBattler.is_spread_move(mv) and opp_list.size() > 1:
		for cand_sp in opp_list:
			if is_instance_valid(cand_sp) and cand_sp.hp > 0:
				alive_spread_targets.append(cand_sp)
	var is_multi_spread := alive_spread_targets.size() >= 2
	var thunderclap_interrupt := false
	if mv.move_id == "thunderclap":
		for rem_tc in range(action_idx + 1, all_actions.size()):
			var ra_tc := all_actions[rem_tc]
			if ra_tc.get("battler") == target and str(ra_tc.get("kind", "")) == "move":
				var rmv_tc := ra_tc.get("move") as MoveVFXData
				if rmv_tc != null and rmv_tc.category != MoveVFXData.Category.STATUS:
					thunderclap_interrupt = true
					break
	var is_triple_boss_target: bool = (
		is_p
		and not target.is_player
		and is_instance_valid(arena_scene.triple_boss_controller)
		and arena_scene.triple_boss_controller.is_active()
	)
	var prev_tb_supp := target._suppress_faint_for_triple_boss
	if is_triple_boss_target:
		target.types = [arena_scene.triple_boss_controller.get_active_head_element_type()]
		target._suppress_faint_for_triple_boss = true
	var prev_tgt_windup := target._is_winding_up_attack
	if thunderclap_interrupt:
		target._is_winding_up_attack = true
	var previous_scale := attacker.classic_move_multiplier
	var cast_scale := classic_move_scale(attacker, is_multi_spread)
	attacker.classic_move_multiplier = cast_scale
	var res: Dictionary = attacker.use_move(mv, target)
	attacker.classic_move_multiplier = previous_scale
	target._is_winding_up_attack = prev_tgt_windup
	target._suppress_faint_for_triple_boss = prev_tb_supp
	if is_triple_boss_target:
		var tbc: Variant = arena_scene.triple_boss_controller
		var raw_boss_dealt: int = int(res.get("damage", 0))
		if raw_boss_dealt > 0:
			# Classic has no timed parry. Exploiting the selected head's weakness
			# earns the same break bonus once, even after a live mode change.
			if not tbc.is_tri_broken and mv.category != MoveVFXData.Category.STATUS and tbc.get_effectiveness_against_head(attacker.get_effective_move_type(mv)) > 1.0:
				raw_boss_dealt = roundi(raw_boss_dealt * TripleFusionBossController.TRI_BREAK_DAMAGE_MULT)
			var hres: Dictionary = tbc.apply_damage_to_targeted_head(raw_boss_dealt, mv)
			res["damage"] = int(hres.get("damage", raw_boss_dealt))
			res["head_index"] = int(hres.get("head_index", tbc.active_target_index))
			res["head_broken"] = bool(hres.get("head_broken", false))
			if res["head_broken"] and tbc.is_active():
				_get_bstate(target)["head_stagger"] = true
			res["was_tri_broken"] = bool(hres.get("was_tri_broken", false))
			res["apex_overdrive"] = bool(hres.get("apex_overdrive", false))
		target.max_hp = tbc.get_total_max_hp()
		target.hp = tbc.get_total_hp()
		if target.hp > 0:
			if target.state == ArenaBattler.State.FAINT:
				target.state = ArenaBattler.State.IDLE
			target.types = [tbc.get_active_head_element_type()]
			target.hp_changed.emit(target.hp, target.max_hp)
		else:
			target.hp_changed.emit(0, target.max_hp)
			target._handle_faint(attacker)
	if mv.category == MoveVFXData.Category.STATUS and attacker.has_ability("thermal_updraft") and attacker.hp > 0:
		attacker._thermal_updraft_timer = 1.0
	var dealt := int(res.get("damage", 0))
	var eff := float(res.get("effectiveness", 1.0))
	var is_crit := bool(res.get("crit", false))
	var hits := int(res.get("hits", 1))
	var recoil := int(res.get("recoil", 0))
	var drained := int(res.get("drained", 0))

	# Resolve splash hits on every additional alive opponent for multi-target Spread Moves!
	var spread_extras: Array[Dictionary] = []
	if is_multi_spread and is_instance_valid(attacker) and attacker.hp > 0:
		for sp_tgt in alive_spread_targets:
			if sp_tgt == target or not is_instance_valid(sp_tgt) or sp_tgt.hp <= 0:
				continue
			var sp_pre_hp := sp_tgt.hp
			var sp_pre_species := sp_tgt.species_id
			var sp_lbl := _format_battler_label(sp_tgt, not is_p)
			var sp_dst_xz := dst_xz
			if is_instance_valid(arena_scene.pb_engine):
				var pbe_s: PBRankedArenaEngine = arena_scene.pb_engine as PBRankedArenaEngine
				var dst_arr_s: Array[BattleFighterNode] = pbe_s.enemy_fighters if is_p else pbe_s.player_fighters
				var sp_slot_i := opp_list.find(sp_tgt)
				if sp_slot_i >= 0 and sp_slot_i < dst_arr_s.size() and is_instance_valid(dst_arr_s[sp_slot_i]):
					sp_dst_xz = dst_arr_s[sp_slot_i].arena_pos_xz
			attacker.classic_move_multiplier = cast_scale
			var prev_once_supp := attacker._suppress_attacker_once_per_cast
			attacker._suppress_attacker_once_per_cast = true
			var sp_res: Dictionary = attacker.use_move(mv, sp_tgt)
			attacker._suppress_attacker_once_per_cast = prev_once_supp
			attacker.classic_move_multiplier = previous_scale
			var sp_dmg := int(sp_res.get("damage", 0))
			if sp_dmg > 0 or bool(sp_res.get("blocked_by_protect", false)):
				arena_scene._on_pb_attack_landed(is_p, mv, sp_res, sp_dst_xz, bool(sp_res.get("blocked_by_protect", false)), attacker, sp_tgt, orig_xz)
			if sp_dmg > 0 and mv.flinch_duration > 0.0 and is_instance_valid(sp_tgt) and sp_tgt.hp > 0:
				var sf_strips_s := AbilityManager.strips_move_secondaries(attacker, mv)
				if not sf_strips_s and not AbilityManager.is_flinch_immune(sp_tgt, attacker, mv):
					var fl_ch_s := clampf(mv.flinch_chance * AbilityManager.get_secondary_chance_multiplier(attacker), 0.0, 1.0)
					if randf() <= fl_ch_s:
						_get_bstate(sp_tgt)["flinched"] = true
			spread_extras.append({
				"battler": sp_tgt, "label": sp_lbl, "res": sp_res,
				"pre_hp": sp_pre_hp, "pre_species": sp_pre_species,
			})

	# Track field durations on classic turn counters whenever weather / terrain / screens / Trick Room changed!
	var move_reflected := bool(res.get("reflected_by_magic_bounce", false))
	var move_failed := (not bool(res.get("ok", true))) \
		or bool(res.get("missed", false)) \
		or bool(res.get("evaded_untargetable", false)) \
		or bool(res.get("blocked_by_protect", false)) \
		or bool(res.get("blocked", false)) \
		or bool(res.get("immune", false)) \
		or (mv.category != MoveVFXData.Category.STATUS and eff <= 0.01 and dealt == 0)
	var shattered_barrier := false
	if move_reflected:
		if mv.applies_taunt and is_instance_valid(attacker) and attacker.is_taunted():
			_get_bstate(attacker)["taunt_turns"] = 3
		if mv.applies_encore_duration > 0.0 and is_instance_valid(attacker) and attacker.is_encored():
			var abs_enc := _get_bstate(attacker)
			abs_enc["encore_turns"] = 3
			abs_enc["encore_move_id"] = attacker._encore_move_id
		if mv.clears_screens and is_instance_valid(attacker):
			var sm_ref: Dictionary = _side_screens_turns[attacker.get_battle_side()] as Dictionary
			for scr_k in ["reflect", "light_screen", "aurora_veil"]:
				if sm_ref.has(scr_k):
					sm_ref.erase(scr_k)
		if GameState.active_terrain == GameState.Terrain.NONE and _terrain_turns_left > 0:
			_terrain_turns_left = 0
			_sync_hud_field_turns()
	elif not move_failed:
		if mv.sets_weather != GameState.Weather.NONE and GameState.active_weather == mv.sets_weather:
			var rock_id := attacker.get_held_item_id()
			var ext := (mv.sets_weather == GameState.Weather.SUN and rock_id == "heat_rock") \
				or (mv.sets_weather == GameState.Weather.RAIN and rock_id == "damp_rock") \
				or (mv.sets_weather == GameState.Weather.SANDSTORM and rock_id == "smooth_rock") \
				or (mv.sets_weather == GameState.Weather.SNOW and rock_id == "icy_rock")
			_tracked_weather_id = GameState.active_weather
			_weather_turns_left = 8 if ext else 5
			_sync_hud_field_turns()
		if mv.sets_terrain != GameState.Terrain.NONE and GameState.active_terrain == mv.sets_terrain:
			_tracked_terrain_id = GameState.active_terrain
			_terrain_turns_left = 8 if attacker.get_held_item_id() == "terrain_extender" else 5
			_sync_hud_field_turns()
		if not mv.sets_screen.is_empty():
			var side := attacker.get_battle_side()
			if GameState.has_side_screen(side, mv.sets_screen):
				var s_turns := 4 if mv.sets_screen == "tailwind" else (8 if attacker.get_held_item_id() == "light_clay" else 5)
				(_side_screens_turns[side] as Dictionary)[mv.sets_screen] = s_turns
		if mv.clears_screens:
			# Canon Gen 6-9 Defog & screen-breakers (Brick Break, Psychic Fangs, Titan Breaker) only clear opposing screens!
			var opp_scr_side: String = target.get_battle_side() if is_instance_valid(target) else attacker.get_opposing_side()
			var sm: Dictionary = _side_screens_turns[opp_scr_side] as Dictionary
			for scr_k in ["reflect", "light_screen", "aurora_veil"]:
				if sm.has(scr_k):
					shattered_barrier = true
					sm.erase(scr_k)
		if GameState.active_terrain == GameState.Terrain.NONE and _terrain_turns_left > 0:
			_terrain_turns_left = 0
			_sync_hud_field_turns()
		if mv.toggles_trick_room:
			_trick_room_turns_left = 5 if GameState.is_trick_room_active() else 0
		if mv.wish_delay > 0.0:
			var w_pct := mv.heal_percent if mv.heal_percent > 0.0 else 0.5
			_side_wish_turns[attacker.get_battle_side()] = { "turns": 2, "heal": maxi(1, int(round(float(attacker.max_hp) * w_pct))), "slot": slot_i }
		if mv.grants_protect and bool(res.get("protected", false)):
			bs["protect_active"] = true
		if mv.applies_taunt and is_instance_valid(target) and target.is_taunted():
			_get_bstate(target)["taunt_turns"] = 3
		if mv.applies_encore_duration > 0.0 and is_instance_valid(target) and target.is_encored():
			var tbs := _get_bstate(target)
			tbs["encore_turns"] = 3
			tbs["encore_move_id"] = target._encore_move_id
		if mv.applies_perish_song:
			for pb_ps in _get_active_player_battlers() + _get_active_enemy_battlers():
				if is_instance_valid(pb_ps) and pb_ps.hp > 0 and not pb_ps.is_immune_to_perish_song():
					var ps_bs := _get_bstate(pb_ps)
					if int(ps_bs.get("perish_count", 0)) <= 0:
						ps_bs["perish_count"] = 3
		if mv.destiny_bond_duration > 0.0:
			bs["destiny_bond"] = true

	# Classic Flinch check (only interrupts targets that haven't acted yet this turn!)
	if dealt > 0 and mv.flinch_duration > 0.0 and is_instance_valid(target) and target.hp > 0:
		var sf_strips := AbilityManager.strips_move_secondaries(attacker, mv)
		if not sf_strips and not AbilityManager.is_flinch_immune(target, attacker, mv):
			var fl_ch := clampf(mv.flinch_chance * AbilityManager.get_secondary_chance_multiplier(attacker), 0.0, 1.0)
			if randf() <= fl_ch:
				_get_bstate(target)["flinched"] = true

	# Charge Primal meter steadily in Classic Turn-Based Mode (+15% on attacking, +10% on taking a hit)
	attacker.add_primal_charge(15.0)
	if dealt > 0 and is_instance_valid(target) and target.hp > 0:
		target.add_primal_charge(12.0)

	# Fire HD-2D impact bursts, camera punch, floating damage & audio!
	if dealt > 0 or bool(res.get("blocked_by_protect", false)):
		arena_scene._on_pb_attack_landed(is_p, mv, res, dst_xz, bool(res.get("blocked_by_protect", false)), attacker, target, orig_xz)

	# 6. Classic Pokémon Narration Messages!
	if not bool(res.get("ok", true)):
		var fc := str(res.get("failed_condition", "")).strip_edges().to_lower()
		if fc == "requires_snow":
			await _show_turn_message("But it failed! Aurora Veil requires Snowscape!", 0.72)
		else:
			await _show_turn_message("But it failed!", 0.65)
	elif bool(res.get("missed", false)):
		await _show_turn_message("%s's attack missed!" % atk_label, 0.70)
	elif bool(res.get("evaded_untargetable", false)):
		await _show_turn_message("%s avoided the attack!" % tgt_label, 0.70)
	elif bool(res.get("blocked_by_protect", false)):
		await _show_turn_message("%s protected itself!" % tgt_label, 0.70)
	elif bool(res.get("reflected_by_magic_bounce", false)):
		await _show_turn_message("%s bounced %s back with Magic Bounce!" % [tgt_label, mv.display_name.to_upper()], 0.72)
	elif bool(res.get("blocked", false)):
		await _show_turn_message("%s is protected by the Psychic Terrain!" % tgt_label, 0.70)
	elif bool(res.get("immune", false)) or (mv.category != MoveVFXData.Category.STATUS and eff <= 0.01 and dealt == 0):
		var c_reason := str(res.get("cancelled_reason", "")).strip_edges().to_lower()
		var imm_msg := "It doesn't affect %s..." % tgt_label
		match c_reason:
			"disguise":
				imm_msg = "%s's Disguise served as a decoy!" % tgt_label
			"desolate_land":
				imm_msg = "The Water-type attack evaporated in the harsh sunlight!"
			"primordial_sea":
				imm_msg = "The Fire-type attack fizzled out in the heavy rain!"
			"overcoat":
				imm_msg = "%s's Overcoat protected it from the powder!" % tgt_label
			"grass_powder":
				imm_msg = "It doesn't affect %s!" % tgt_label
			"soundproof":
				imm_msg = "%s's Soundproof blocked the sound move!" % tgt_label
			"levitate":
				imm_msg = "%s avoided the Ground attack with Levitate!" % tgt_label
			"water_absorb", "volt_absorb", "earth_eater":
				imm_msg = "%s absorbed the attack with %s!" % [tgt_label, c_reason.replace("_", " ").to_upper()]
			"flash_fire":
				imm_msg = "%s's Flash Fire boosted its Fire-type power!" % tgt_label
			"lightning_rod", "storm_drain":
				imm_msg = "%s's %s raised its Sp. Atk!" % [tgt_label, c_reason.replace("_", " ").to_upper()]
			"sap_sipper":
				imm_msg = "%s's Sap Sipper raised its Attack!" % tgt_label
			"prankster_dark":
				imm_msg = "%s's Dark typing blocked Prankster!" % tgt_label
		await _show_turn_message(imm_msg, 0.72)
	elif bool(res.get("blocked_by_substitute", false)):
		await _show_turn_message("%s's Substitute blocked the move!" % tgt_label, 0.70)
	elif mv.grants_protect:
		var prot_ok_msg: String = ("%s braced itself!" % atk_label) if mv.move_id.strip_edges().to_lower() == "endure" else ("%s protected itself!" % atk_label)
		await _show_turn_message(prot_ok_msg if bool(res.get("protected", false)) else "But it failed!", 0.68)
	elif mv.creates_substitute:
		await _show_turn_message("%s put in a substitute!" % atk_label if bool(res.get("substitute_created", false)) else "Not enough HP for a substitute!", 0.68)
	else:
		var lines: Array[String] = []
		var sub_dmg := int(res.get("sub_damage", 0))
		if dealt > 0:
			if shattered_barrier:
				lines.append("It shattered the barrier!")
			if is_crit:
				lines.append("A critical hit!")
			if eff >= 1.95:
				lines.append("It's super effective!")
			elif eff > 0.01 and eff < 0.95:
				lines.append("It's not very effective...")
			if hits > 1:
				lines.append("Hit %d time(s)!" % hits)
			if drained > 0:
				lines.append("%s had its energy drained!" % tgt_label)
			if recoil > 0:
				lines.append("%s was damaged by the recoil!" % atk_label)
			if bool(res.get("trapped_target", false)) and is_instance_valid(target) and target.hp > 0:
				lines.append("%s can no longer escape!" % tgt_label)
		elif sub_dmg > 0:
			lines.append("The substitute took damage for %s!" % tgt_label)
			if is_instance_valid(target) and not target.has_substitute():
				lines.append("%s's substitute faded!" % tgt_label)
			if is_crit:
				lines.append("A critical hit!")
			if eff >= 1.95:
				lines.append("It's super effective!")
			elif eff > 0.01 and eff < 0.95:
				lines.append("It's not very effective...")
			if hits > 1:
				lines.append("Hit %d time(s)!" % hits)
			if drained > 0:
				lines.append("%s had its energy drained!" % tgt_label)
			if recoil > 0:
				lines.append("%s was damaged by the recoil!" % atk_label)
		elif mv.category == MoveVFXData.Category.STATUS:
			if attacker.hp > pre_attacker_hp:
				lines.append("%s restored its HP!" % atk_label)
			elif GameState.active_weather != pre_weather:
				match GameState.active_weather:
					GameState.Weather.SUN: lines.append("The sunlight turned harsh!")
					GameState.Weather.RAIN: lines.append("It started to rain!")
					GameState.Weather.SANDSTORM: lines.append("A sandstorm kicked up!")
					GameState.Weather.SNOW: lines.append("It started to snow!")
					_: lines.append("The weather shifted across the arena!")
			elif GameState.active_terrain != pre_terrain:
				lines.append("The terrain resonated across the battlefield!")
			elif mv.toggles_trick_room:
				lines.append("%s twisted the dimensions!" % atk_label if _trick_room_turns_left > 0 else "The twisted dimensions returned to normal!")
			elif not mv.sets_screen.is_empty():
				var team_lbl := "your team" if is_p else "the opposing team"
				if mv.sets_screen == "tailwind":
					lines.append("The Tailwind blew from behind %s!" % team_lbl)
				else:
					lines.append("%s raised %s's defenses!" % [mv.sets_screen.replace("_", " ").capitalize(), team_lbl])
			elif not mv.sets_hazard.is_empty():
				var opp_lbl := "the opposing team" if is_p else "your team"
				match mv.sets_hazard:
					"stealth_rock": lines.append("Pointed stones float in the air around %s!" % opp_lbl)
					"spikes": lines.append("Spikes were scattered around %s's feet!" % opp_lbl)
					"toxic_spikes": lines.append("Poison spikes were scattered around %s's feet!" % opp_lbl)
					"sticky_web": lines.append("A sticky web spreads out beneath %s's feet!" % opp_lbl)
					_: lines.append("Hazards were set around %s!" % opp_lbl)
			elif mv.resets_all_stat_stages:
				lines.append("All stat changes were eliminated!")
			elif mv.clears_hazards or mv.clears_own_hazards or mv.clears_all_hazards:
				lines.append("The battlefield hazards were blown away!")
			elif mv.applies_taunt:
				if is_instance_valid(target) and target.is_taunted():
					lines.append("%s fell for the taunt!" % tgt_label)
				elif is_instance_valid(target) and target.has_ability("oblivious"):
					lines.append("%s's Oblivious prevented the taunt!" % tgt_label)
				else:
					lines.append("But it failed!")
			elif mv.applies_encore_duration > 0.0:
				if is_instance_valid(target) and target.is_encored():
					lines.append("%s must do an encore!" % tgt_label)
				else:
					lines.append("But it failed!")
			elif mv.traps_target:
				if bool(res.get("trapped_target", false)):
					lines.append("%s can no longer escape!" % tgt_label)
				elif is_instance_valid(target) and target.is_immune_to_trapping():
					lines.append("It doesn't affect %s..." % tgt_label)
				else:
					lines.append("But it failed!")
			elif mv.applies_perish_song:
				lines.append("All Pokémon that heard the song will faint in 3 turns!")
			elif mv.destiny_bond_duration > 0.0:
				lines.append("%s is hoping to take its attacker down with it!" % atk_label)
			elif mv.move_id == "magnet_rise":
				lines.append("%s levitated with electromagnetism!" % atk_label)
			elif mv.wish_delay > 0.0:
				lines.append("%s made a wish!" % atk_label)
			elif mv.cures_party_status:
				lines.append("A soothing chime cured your team's status!")
			elif mv.grants_focus_energy:
				lines.append("%s is getting pumped!" % atk_label)
			elif mv.triggers_baton_pass:
				lines.append("%s passed its momentum to an ally!" % atk_label)
			elif mv.forces_target_switch:
				if _last_forced_switch_result == "wild_flee":
					await _show_turn_message("%s was blown away!" % tgt_label, 0.72)
					if is_instance_valid(arena_scene) and not arena_scene._battle_over:
						arena_scene._finish_and_exit_battle("flee")
					return
				elif _last_forced_switch_result == "failed" or (_last_forced_switch_result.is_empty() and not target.has_ability("guard_dog")):
					lines.append("But it failed!")
				elif target.has_ability("guard_dog"):
					lines.append("%s's Guard Dog anchored it in place!" % tgt_label)
			elif not mv.self_stat_changes.is_empty():
				lines.append("%s's stats rose!" % atk_label)
			elif not mv.target_stat_changes.is_empty() or not mv.timed_target_debuff.is_empty():
				lines.append("%s's stats fell!" % tgt_label)
			elif (mv.inflicts_status != ArenaBattler.StatusCondition.NONE or not mv.status_effect.strip_edges().is_empty()) and is_instance_valid(target) and target.hp > 0 and target.status == pre_target_status:
				var req_st := mv.inflicts_status if mv.inflicts_status != ArenaBattler.StatusCondition.NONE else ArenaBattler.parse_status_value(mv.status_effect)
				if pre_target_status != ArenaBattler.StatusCondition.NONE:
					lines.append("%s is already afflicted!" % tgt_label)
				elif mv.move_id == "thunder_wave" and target.has_type("ground"):
					lines.append("It doesn't affect %s..." % tgt_label)
				elif req_st == ArenaBattler.StatusCondition.BURN and target.has_type("fire"):
					lines.append("It doesn't affect %s..." % tgt_label)
				elif req_st == ArenaBattler.StatusCondition.BURN and target.has_ability("water_veil"):
					lines.append("%s's Water Veil prevents burns!" % tgt_label)
				elif (req_st == ArenaBattler.StatusCondition.POISON or req_st == ArenaBattler.StatusCondition.BADLY_POISONED) and (target.has_type("poison") or target.has_type("steel")) and not attacker.has_ability("corrosion"):
					lines.append("It doesn't affect %s..." % tgt_label)
				elif req_st == ArenaBattler.StatusCondition.PARALYSIS and target.has_type("electric"):
					lines.append("It doesn't affect %s..." % tgt_label)
				elif req_st == ArenaBattler.StatusCondition.FREEZE and target.has_type("ice"):
					lines.append("It doesn't affect %s..." % tgt_label)
				elif req_st == ArenaBattler.StatusCondition.SLEEP and target.has_ability("insomnia"):
					lines.append("%s's Insomnia kept it awake!" % tgt_label)
				elif target.has_ability("leaf_guard") and GameState.active_weather == GameState.Weather.SUN:
					lines.append("%s's Leaf Guard protects it from status!" % tgt_label)
				elif target.is_grounded() and GameState.active_terrain == GameState.Terrain.MISTY:
					lines.append("Misty Terrain protected %s from status!" % tgt_label)
				elif target.is_grounded() and GameState.active_terrain == GameState.Terrain.ELECTRIC and req_st == ArenaBattler.StatusCondition.SLEEP:
					lines.append("Electric Terrain kept %s awake!" % tgt_label)
				else:
					lines.append("But it failed!")

		if pre_target_was_fly and is_instance_valid(target) and not target.is_untargetable():
			var tbs_fly := _get_bstate(target)
			tbs_fly["two_turn_move"] = null
			tbs_fly["two_turn_target"] = null
			_set_two_turn_sprite_hidden(target, false)
			lines.append("%s fell straight down!" % tgt_label)
		if is_instance_valid(target) and target.hp > 0 and pre_target_status == ArenaBattler.StatusCondition.FREEZE and target.status == ArenaBattler.StatusCondition.NONE:
			lines.append("%s thawed out!" % tgt_label)
		if is_instance_valid(target) and target.hp > 0 and target.status != pre_target_status and target.status != ArenaBattler.StatusCondition.NONE:
			var st_nm := ArenaBattler.status_to_string(target.status)
			if target.status == ArenaBattler.StatusCondition.SLEEP:
				_get_bstate(target)["sleep_turns"] = randi_range(1, 3)
				lines.append("%s fell asleep!" % tgt_label)
			elif target.status == ArenaBattler.StatusCondition.PARALYSIS:
				lines.append("%s is paralyzed! It may be unable to move!" % tgt_label)
			elif target.status == ArenaBattler.StatusCondition.BURN:
				lines.append("%s was burned!" % tgt_label)
			elif target.status == ArenaBattler.StatusCondition.FREEZE:
				lines.append("%s was frozen solid!" % tgt_label)
			else:
				lines.append("%s was afflicted with %s!" % [tgt_label, st_nm.to_upper()])
		if is_instance_valid(attacker) and attacker.hp > 0 and attacker.status != pre_attacker_status and attacker.status != ArenaBattler.StatusCondition.NONE:
			var atk_st_nm := ArenaBattler.status_to_string(attacker.status).to_upper()
			if is_instance_valid(target) and target.has_ability("synchronize") and attacker.status == target.status:
				lines.append("%s's Synchronize mirrored %s onto %s!" % [tgt_label, atk_st_nm, atk_label])
			else:
				lines.append("%s was afflicted with %s!" % [atk_label, atk_st_nm])

		# Held Item Proc Narration (Focus Sash, Monarch's Band, Weakness Policy, Pinch/Status Berries, Life Orb, Rocky Helmet!)
		if is_instance_valid(target) and target.hp > 0:
			var post_target_item := target.get_held_item_id()
			if not pre_target_item.is_empty() and post_target_item.is_empty():
				var td := RelicManager.get_relic_data(pre_target_item)
				var t_iname := str(td.get("name", pre_target_item.replace("_", " ").capitalize())).to_upper()
				if bool(td.get("survive_full_hp", false)) and target.hp == 1:
					lines.append("%s hung on using its %s!" % [tgt_label, t_iname])
				elif pre_target_item == "weakness_policy":
					lines.append("%s's WEAKNESS POLICY sharply boosted its Attack and Sp. Atk!" % tgt_label)
				elif bool(td.get("is_berry", false)) or GameState.is_berry_item(pre_target_item):
					lines.append("%s ate its %s!" % [tgt_label, t_iname])
				elif mv.removes_held_item:
					lines.append("%s knocked off %s's %s!" % [atk_label, tgt_label, t_iname])
			if not pre_target_monarch_used and target._monarch_endure_used:
				_get_bstate(target)["monarch_haste_turns"] = 3
				lines.append("%s endured the hit with its MONARCH'S BAND!" % tgt_label)
		if dealt > 0 and is_instance_valid(attacker):
			if pre_attacker_item in ["life_orb", "sovereign_heart"] and not attacker.has_ability("magic_guard") and attacker.hp < pre_attacker_hp and recoil == 0:
				var lo_nm := "LIFE ORB" if pre_attacker_item == "life_orb" else "SOVEREIGN HEART"
				lines.append("%s lost some of its HP from its %s!" % [atk_label, lo_nm])
			if mv.is_contact and pre_target_item in ["rocky_helmet", "volcanic_carapace"] and not attacker.has_ability("magic_guard"):
				var rh_nm := "ROCKY HELMET" if pre_target_item == "rocky_helmet" else "VOLCANIC CARAPACE"
				lines.append("%s was hurt by %s's %s!" % [atk_label, tgt_label, rh_nm])
			if pre_attacker_disabled <= 0 and attacker._cursed_body_disabled_turns > 0 and attacker._cursed_body_disabled_move == mv.move_id:
				lines.append("%s's %s was disabled by %s's Cursed Body!" % [atk_label, mv.display_name.to_upper(), tgt_label])

		for ln in lines:
			await _show_turn_message(ln, 0.62)

	# Damaging phazing move (Dragon Tail / Circle Throw) blowing away a regular Wild Pokémon!
	if mv.category != MoveVFXData.Category.STATUS and mv.forces_target_switch and _last_forced_switch_result == "wild_flee" and is_instance_valid(target) and target.hp > 0:
		await _show_turn_message("%s was blown away!" % tgt_label, 0.72)
		if is_instance_valid(arena_scene) and not arena_scene._battle_over:
			arena_scene._finish_and_exit_battle("flee")
		return

	# 7. Check for Faint / Destiny Bond! (Phazed targets dragged out via Roar/Dragon Tail are ALIVE — never narrate "fainted!" or trigger Destiny Bond!)
	var was_phazed_target := mv.forces_target_switch and _last_forced_switch_result == "switched"
	var target_replaced_sync := (not was_phazed_target) and (
		is_instance_valid(target) and (target.species_id != pre_target_species
			or (not already_switched and _was_replaced_this_turn(target)))
	)
	if is_instance_valid(target) and pre_target_hp > 0 and (not was_phazed_target) and (target.hp <= 0 or target_replaced_sync):
		await _show_turn_message("%s fainted!" % tgt_label, 0.78)
		if pre_target_dbond and dealt > 0 and is_instance_valid(attacker):
			if attacker.hp > 0:
				attacker.hp = 0
				attacker._sync_hp_to_party()
				attacker.hp_changed.emit(0, attacker.max_hp)
				attacker._handle_faint(target)
			await _show_turn_message("%s took its attacker down with it!" % tgt_label, 0.78)

	# Narrate additional spread-target hits & faints in 2v2 Doubles / 1v3 Bosses!
	for sp_e in spread_extras:
		var sp_b: ArenaBattler = sp_e["battler"] as ArenaBattler
		var sp_l: String = str(sp_e["label"])
		var sp_r: Dictionary = sp_e["res"] as Dictionary
		var sp_d := int(sp_r.get("damage", 0))
		var sp_eff := float(sp_r.get("effectiveness", 1.0))
		if bool(sp_r.get("blocked_by_protect", false)):
			await _show_turn_message("%s protected itself!" % sp_l, 0.55)
		elif bool(sp_r.get("immune", false)) or (sp_eff <= 0.01 and sp_d == 0):
			await _show_turn_message("It doesn't affect %s..." % sp_l, 0.55)
		elif sp_d > 0:
			if sp_eff >= 1.95:
				await _show_turn_message("It's super effective on %s!" % sp_l, 0.52)
			elif sp_eff > 0.01 and sp_eff < 0.95:
				await _show_turn_message("It's not very effective on %s..." % sp_l, 0.52)
		var sp_rep := is_instance_valid(sp_b) and sp_b.species_id != str(sp_e["pre_species"])
		if is_instance_valid(sp_b) and int(sp_e["pre_hp"]) > 0 and (sp_b.hp <= 0 or sp_rep):
			await _show_turn_message("%s fainted!" % sp_l, 0.72)

	if is_instance_valid(attacker) and pre_attacker_hp > 0 and attacker.hp <= 0:
		await _show_turn_message("%s fainted!" % atk_label, 0.78)


func _resolve_end_of_turn() -> void:
	var all_b := _get_active_player_battlers() + _get_active_enemy_battlers()
	# Snapshot initial species+party per battler node so any fresh replacement sent out mid-EoT
	# (e.g. after Sandstorm/Burn/Poison KO) NEVER takes subsequent EoT ticks on its entry turn!
	var eot_entry_sig: Dictionary = {}
	for b in all_b:
		if is_instance_valid(b) and b.hp > 0:
			eot_entry_sig[b.get_instance_id()] = b._switch_generation
			var bs := _get_bstate(b)
			bs["turns_on_field"] = int(bs.get("turns_on_field", 0)) + 1
			bs["protect_active"] = false
			_clear_transient_turn_flags(b)
			b.add_primal_charge(15.0)
			# Tick down ability internal cooldowns & re-arm Classic Tectonic Momentum each turn!
			AbilityManager.tick_internal_cooldowns(b, 3.0)
			if b.has_ability("tectonic_momentum") and not b._tectonic_empowered:
				b._tectonic_empowered = true

	var _is_same_eot_mon := func(cand: ArenaBattler) -> bool:
		if not is_instance_valid(cand) or cand.hp <= 0:
			return false
		var bid := cand.get_instance_id()
		if not eot_entry_sig.has(bid):
			return false
		return int(eot_entry_sig[bid]) == cand._switch_generation

	# 1. Weather tick & countdown (Sandstorm chip, Rain Dish & Ice Body healing!)
	if GameState.active_weather != GameState.Weather.NONE:
		if GameState.active_weather == GameState.Weather.SANDSTORM:
			for b in all_b:
				if not _is_same_eot_mon.call(b):
					continue
				if b.has_type("rock") or b.has_type("ground") or b.has_type("steel") or b.has_ability("magic_guard") or b.has_ability("sand_veil") or b.has_ability("sand_rush") or b.has_ability("sand_force") or b.has_ability("overcoat"):
					continue
				var chip := maxi(1, int(floor(float(b.max_hp) / 16.0)))
				var lbl := _format_battler_label(b, b.is_player)
				b.battle_vfx_cue.emit("status_sand", Color("#D8B86A"), "rock")
				if await _apply_eot_damage_with_faint(b, chip, "%s is buffeted by the sandstorm!" % lbl, 0.58):
					return
		elif GameState.active_weather == GameState.Weather.RAIN:
			for b in all_b:
				if not _is_same_eot_mon.call(b):
					continue
				if b.has_ability("hydration") and b.status != ArenaBattler.StatusCondition.NONE:
					b.clear_status()
					AbilityManager.emit_ability_proc(b, "hydration", "STATUS CURED")
					b.battle_vfx_cue.emit("cleanse", Color("#58DCFF"), "water")
					await _show_turn_message("%s cured its status with Hydration!" % _format_battler_label(b, b.is_player), 0.55)
				if b.has_ability("rain_dish") and b.hp < b.max_hp:
					_apply_eot_heal(b, maxi(1, int(floor(float(b.max_hp) / 16.0))))
					b.battle_vfx_cue.emit("heal_rise", Color("#52C8FF"), "water")
					await _show_turn_message("%s restored HP with Rain Dish!" % _format_battler_label(b, b.is_player), 0.52)
				if b.has_ability("storm_sail") and b.hp < b.max_hp:
					_apply_eot_heal(b, maxi(1, int(round(float(b.max_hp) * 0.08))))
					AbilityManager.emit_ability_proc(b, "storm_sail", "+8% HP")
					b.battle_vfx_cue.emit("heal_rise", Color("#52DCFF"), "water")
					await _show_turn_message("%s restored HP with Storm Sail!" % _format_battler_label(b, b.is_player), 0.52)
		elif GameState.active_weather == GameState.Weather.SUN:
			for b in all_b:
				if not _is_same_eot_mon.call(b):
					continue
				if b.has_ability("cycad_bloom") and b.hp < b.max_hp:
					_apply_eot_heal(b, maxi(1, int(floor(float(b.max_hp) / 16.0))))
					AbilityManager.emit_ability_proc(b, "cycad_bloom", "+1/16 HP")
					b.battle_vfx_cue.emit("heal_rise", Color("#5EE878"), "grass")
					await _show_turn_message("%s restored HP with Cycad Bloom!" % _format_battler_label(b, b.is_player), 0.52)
				if b.has_ability("solar_power") and not b.has_ability("magic_guard"):
					var sp_chip := maxi(1, int(floor(float(b.max_hp) / 8.0)))
					b.battle_vfx_cue.emit("status_burn", Color("#FF9436"), "fire")
					if await _apply_eot_damage_with_faint(b, sp_chip, "%s lost HP from its Solar Power!" % _format_battler_label(b, b.is_player), 0.52):
						return
		elif GameState.active_weather == GameState.Weather.SNOW:
			for b in all_b:
				if _is_same_eot_mon.call(b) and b.has_ability("ice_body") and b.hp < b.max_hp:
					_apply_eot_heal(b, maxi(1, int(floor(float(b.max_hp) / 16.0))))
					b.battle_vfx_cue.emit("heal_rise", Color("#7CE4FF"), "ice")
					await _show_turn_message("%s restored HP with Ice Body!" % _format_battler_label(b, b.is_player), 0.52)
		if _weather_turns_left > 0:
			_weather_turns_left -= 1
			_sync_hud_field_turns()
			if _weather_turns_left <= 0:
				var w_end := "The weather returned to normal."
				match GameState.active_weather:
					GameState.Weather.SUN: w_end = "The harsh sunlight faded."
					GameState.Weather.RAIN: w_end = "The rain stopped."
					GameState.Weather.SANDSTORM: w_end = "The sandstorm subsided."
					GameState.Weather.SNOW: w_end = "The snow stopped."
				GameState.clear_weather()
				_sync_hud_field_turns()
				await _show_turn_message(w_end, 0.58)

	# 2. Grassy Terrain healing & Terrain countdown
	if GameState.active_terrain != GameState.Terrain.NONE:
		if GameState.active_terrain == GameState.Terrain.GRASSY:
			for b in all_b:
				if _is_same_eot_mon.call(b) and b.hp < b.max_hp and b.is_grounded():
					var h_amt := maxi(1, int(floor(float(b.max_hp) / 16.0)))
					_apply_eot_heal(b, h_amt)
					b.battle_vfx_cue.emit("heal_rise", Color("#52E87A"), "grass")
					var lbl := _format_battler_label(b, b.is_player)
					await _show_turn_message("%s restored HP from the Grassy Terrain!" % lbl, 0.52)
		if _terrain_turns_left > 0:
			_terrain_turns_left -= 1
			_sync_hud_field_turns()
			if _terrain_turns_left <= 0:
				GameState.clear_terrain()
				_sync_hud_field_turns()
				await _show_turn_message("The terrain returned to normal.", 0.52)

	# 3. Held Regen Relics (Leftovers, Aegis Root, Tidal Shell, Black Sludge), Speed Boost, Shed Skin
	for b in all_b:
		if not _is_same_eot_mon.call(b):
			continue
		var lbl := _format_battler_label(b, b.is_player)
		var hitem := b.get_held_item_id()
		if hitem in ["leftovers", "aegis_root"] and b.hp < b.max_hp:
			_apply_eot_heal(b, maxi(1, int(floor(float(b.max_hp) / 16.0))))
			b.battle_vfx_cue.emit("heal_rise", Color("#5CE880"), "grass")
			var r_nm := "Leftovers" if hitem == "leftovers" else "Aegis Root"
			await _show_turn_message("%s restored a little HP using its %s!" % [lbl, r_nm], 0.52)
		elif hitem == "tidal_shell" and b.hp < b.max_hp:
			_apply_eot_heal(b, maxi(1, int(round(float(b.max_hp) * 0.03))))
			b.battle_vfx_cue.emit("heal_rise", Color("#48CAE4"), "water")
			await _show_turn_message("%s restored HP using its Tidal Shell!" % lbl, 0.52)
		elif hitem == "black_sludge":
			if b.has_type("poison") and b.hp < b.max_hp:
				_apply_eot_heal(b, maxi(1, int(floor(float(b.max_hp) / 16.0))))
				b.battle_vfx_cue.emit("heal_rise", Color("#9E5CE6"), "poison")
				await _show_turn_message("%s restored HP using its Black Sludge!" % lbl, 0.52)
			elif not b.has_type("poison") and not b.has_ability("magic_guard"):
				b.battle_vfx_cue.emit("status_poison", Color("#B848E8"), "poison")
				if await _apply_eot_damage_with_faint(b, maxi(1, int(floor(float(b.max_hp) / 8.0))), "%s was hurt by its Black Sludge!" % lbl, 0.55):
					return
		if not _is_same_eot_mon.call(b):
			continue
		if b.has_ability("speed_boost") and not _was_replaced_this_turn(b):
			if b.modify_stat_stage("spd", 1, true) > 0:
				AbilityManager.emit_ability_proc(b, "speed_boost", "SPD +1")
				await _show_turn_message("%s's Speed Boost raised its Speed!" % lbl, 0.52)
		if b.has_ability("shed_skin") and b.status != ArenaBattler.StatusCondition.NONE and randf() < 0.33:
			b.clear_status()
			AbilityManager.emit_ability_proc(b, "shed_skin", "STATUS CURED")
			b.battle_vfx_cue.emit("cleanse", Color("#C4D884"), "normal")
			await _show_turn_message("%s cured its status with Shed Skin!" % lbl, 0.55)
		if b.has_ability("primeval_renewal") and b.hp < b.max_hp:
			_apply_eot_heal(b, maxi(1, int(round(float(b.max_hp) * 0.07))))
			AbilityManager.emit_ability_proc(b, "primeval_renewal", "+7% HP")
			b.battle_vfx_cue.emit("heal_rise", Color("#52E87A"), "grass")
			await _show_turn_message("%s restored HP with Primeval Renewal!" % lbl, 0.52)
		if b.has_ability("cycad_bloom") and GameState.active_terrain == GameState.Terrain.GRASSY and GameState.active_weather != GameState.Weather.SUN and b.hp < b.max_hp:
			_apply_eot_heal(b, maxi(1, int(floor(float(b.max_hp) / 16.0))))
			AbilityManager.emit_ability_proc(b, "cycad_bloom", "+1/16 HP")
			b.battle_vfx_cue.emit("heal_rise", Color("#5EE878"), "grass")
			await _show_turn_message("%s restored HP with Cycad Bloom!" % lbl, 0.52)

	# 4. Classic Status Damage (Burn 1/16, Poison 1/8, Toxic N/16) + Post-Chip Berry Trigger Check!
	for b in all_b:
		if not _is_same_eot_mon.call(b) or b.has_ability("magic_guard"):
			continue
		var lbl := _format_battler_label(b, b.is_player)
		var bs := _get_bstate(b)
		if b.status == ArenaBattler.StatusCondition.BURN:
			b.battle_vfx_cue.emit("status_burn", Color("#FF5A24"), "fire")
			if await _apply_eot_damage_with_faint(b, maxi(1, int(floor(float(b.max_hp) / 16.0))), "%s was hurt by its burn!" % lbl, 0.58):
				return
		elif b.status == ArenaBattler.StatusCondition.POISON:
			b.battle_vfx_cue.emit("status_poison", Color("#B848E8"), "poison")
			if await _apply_eot_damage_with_faint(b, maxi(1, int(floor(float(b.max_hp) / 8.0))), "%s was hurt by poison!" % lbl, 0.58):
				return
		elif b.status == ArenaBattler.StatusCondition.BADLY_POISONED:
			var n := maxi(1, int(bs.get("toxic_n", 1)))
			bs["toxic_n"] = mini(15, n + 1)
			b.battle_vfx_cue.emit("status_poison", Color("#A032D8"), "poison")
			if await _apply_eot_damage_with_faint(b, maxi(1, int(floor(float(b.max_hp) * float(n) / 16.0))), "%s was badly hurt by poison!" % lbl, 0.58):
				return
	for b in all_b:
		if _is_same_eot_mon.call(b):
			var pre_b_item := b.get_held_item_id()
			if not pre_b_item.is_empty() and b.try_trigger_held_berry():
				var bd := RelicManager.get_relic_data(pre_b_item)
				var b_nm := str(bd.get("name", pre_b_item.replace("_", " ").capitalize())).to_upper()
				await _show_turn_message("%s ate its %s!" % [_format_battler_label(b, b.is_player), b_nm], 0.55)

	# 5. Perish Song, Taunt, Encore, Monarch Haste, Screens, Trick Room & Wish Countdowns
	for b in all_b:
		if not _is_same_eot_mon.call(b):
			continue
		var lbl := _format_battler_label(b, b.is_player)
		var bs := _get_bstate(b)
		if int(bs.get("monarch_haste_turns", 0)) > 0:
			bs["monarch_haste_turns"] = int(bs["monarch_haste_turns"]) - 1
			if int(bs["monarch_haste_turns"]) <= 0:
				b._monarch_haste_timer = 0.0
		var pc := int(bs.get("perish_count", 0))
		if pc > 0:
			pc -= 1
			bs["perish_count"] = pc
			b._perish_count = pc
			b.perish_count_changed.emit(pc)
			if pc <= 0:
				if await _apply_eot_damage_with_faint(b, b.hp, "%s's perish count fell to 0!" % lbl, 0.65):
					return
			else:
				await _show_turn_message("%s's perish count fell to %d!" % [lbl, pc], 0.52)
		if int(bs.get("taunt_turns", 0)) > 0:
			bs["taunt_turns"] = int(bs["taunt_turns"]) - 1
			if int(bs["taunt_turns"]) <= 0:
				b._taunt_timer = 0.0
				await _show_turn_message("%s's taunt wore off!" % lbl, 0.48)
		if int(bs.get("encore_turns", 0)) > 0:
			bs["encore_turns"] = int(bs["encore_turns"]) - 1
			if int(bs["encore_turns"]) <= 0:
				bs["encore_move_id"] = ""
				b._encore_timer = 0.0
				b._encore_move_id = ""
				await _show_turn_message("%s's encore ended!" % lbl, 0.48)
		if b._cursed_body_disabled_turns > 0:
			b._cursed_body_disabled_turns -= 1
			if b._cursed_body_disabled_turns <= 0:
				b._cursed_body_disabled_move = ""
				await _show_turn_message("%s's move is no longer disabled!" % lbl, 0.48)

	for side_k in ["player", "enemy"]:
		var scr_map: Dictionary = _side_screens_turns[side_k] as Dictionary
		var expired_scr: Array[String] = []
		for sname in scr_map.keys():
			var rem := int(scr_map[sname]) - 1
			if rem <= 0:
				expired_scr.append(str(sname))
			else:
				scr_map[sname] = rem
		for sname in expired_scr:
			scr_map.erase(sname)
			GameState.clear_side_screen(side_k, sname)
			var side_lbl := "Your team's" if side_k == "player" else "The opposing team's"
			await _show_turn_message("%s %s wore off!" % [side_lbl, sname.replace("_", " ").capitalize()], 0.48)

		var w_dict: Dictionary = _side_wish_turns[side_k] as Dictionary
		if not w_dict.is_empty():
			var wt := int(w_dict.get("turns", 0)) - 1
			if wt <= 0:
				var wheal := int(w_dict.get("heal", 0))
				var wslot := int(w_dict.get("slot", 0))
				_side_wish_turns[side_k] = {}
				if GameState != null and GameState.pending_wishes.has(side_k):
					GameState.pending_wishes[side_k] = {}
				var side_list := _get_active_player_battlers() if side_k == "player" else _get_active_enemy_battlers()
				var target_b: ArenaBattler = side_list[wslot] if (wslot >= 0 and wslot < side_list.size()) else ((arena_scene.player_battler as ArenaBattler) if side_k == "player" else (arena_scene.enemy_battler as ArenaBattler))
				if is_instance_valid(target_b) and target_b.hp > 0 and wheal > 0:
					_apply_eot_heal(target_b, wheal)
					target_b.battle_vfx_cue.emit("heal_rise", Color("#FFE87C"), "fairy")
					await _show_turn_message("A wish came true for %s!" % _format_battler_label(target_b, side_k == "player"), 0.55)
			else:
				w_dict["turns"] = wt

	if _trick_room_turns_left > 0:
		_trick_room_turns_left -= 1
		if _trick_room_turns_left <= 0:
			GameState.clear_trick_room()
			await _show_turn_message("The twisted dimensions returned to normal!", 0.55)


func _was_replaced_this_turn(b: ArenaBattler) -> bool:
	var fighters := _get_active_player_battlers() if b.is_player else _get_active_enemy_battlers()
	var replacements := _player_replaced_this_turn if b.is_player else _enemy_replaced_this_turn
	var slot := fighters.find(b)
	return slot >= 0 and bool(replacements.get(slot, false))


func _apply_eot_damage_with_faint(b: ArenaBattler, dmg: int, chip_msg: String, hold_sec: float = 0.58) -> bool:
	## Applies End-of-Turn chip, narrates fainting cleanly, awaits async Trainer sendout,
	## and returns true if the turn loop must abort (battle ended or forced player faint switch).
	if not is_instance_valid(b) or b.hp <= 0 or dmg <= 0:
		return false
	var pre_species := b.species_id
	var lbl := _format_battler_label(b, b.is_player)
	_apply_eot_damage(b, dmg)
	await _show_turn_message(chip_msg, hold_sec)
	var did_faint := (not is_instance_valid(b)) or (b.hp <= 0) or (b.species_id != pre_species)
	if did_faint:
		await _show_turn_message("%s fainted!" % lbl, 0.72)
	if not active or not is_instance_valid(arena_scene) or arena_scene._battle_over:
		return true
	if arena_scene._faint_transition_in_progress:
		var wait_s := 0.0
		while arena_scene._faint_transition_in_progress and wait_s < 4.5:
			await get_tree().process_frame
			wait_s += get_process_delta_time()
	while not _pending_sendout_announce.is_empty():
		var s_line: String = str(_pending_sendout_announce.pop_front())
		await _show_turn_message(s_line, 0.65)
	return (not active) or arena_scene._battle_over


func _apply_eot_damage(b: ArenaBattler, dmg: int) -> void:
	if not is_instance_valid(b) or b.hp <= 0 or dmg <= 0:
		return
	b.hp = maxi(0, b.hp - dmg)
	b._sync_hp_to_party()
	b.hp_changed.emit(b.hp, b.max_hp)
	if b.hp <= 0:
		b._handle_faint(null)


func _apply_eot_heal(b: ArenaBattler, amt: int) -> void:
	if not is_instance_valid(b) or b.hp <= 0 or amt <= 0:
		return
	b.hp = mini(b.max_hp, b.hp + amt)
	b._sync_hp_to_party()
	b.hp_changed.emit(b.hp, b.max_hp)


func _set_exec_message(txt: String) -> void:
	if is_instance_valid(_exec_label):
		_exec_label.text = txt
	if is_instance_valid(arena_scene):
		arena_scene._set_log(txt)


func _show_turn_message(txt: String, hold_sec: float = 0.70) -> void:
	_set_exec_message(txt)
	await _wait_beat(hold_sec)


func _wait_beat(base_sec: float) -> void:
	if not is_inside_tree():
		return
	if instant_turn_pacing:
		await get_tree().process_frame
		return
	var speed_mult := TrainerSettings.get_base_time_scale() if TrainerSettings != null else 1.0
	var text_mult := 0.55 if (TrainerSettings != null and TrainerSettings.is_instant_text_active()) else 1.0
	var dur := maxf(0.10, (base_sec * text_mult) / maxf(1.0, speed_mult))
	_advance_requested = false
	var t := 0.0
	while t < dur and not _advance_requested and is_inside_tree():
		await get_tree().process_frame
		t += get_process_delta_time()
	_advance_requested = false

class_name ArenaBattleScene
extends Node2D

signal expedition_boss_shield_activated(bars: int)
signal expedition_player_ko(party_index: int)
signal expedition_catch_completed(caught_creature: Dictionary, swapped_slot: int)
signal roamer_escape_telegraph_started(species_id: String, duration_sec: float)
signal roamer_escape_cancelled(species_id: String, reason: String)
signal roamer_escaped(species_id: String, next_route_id: String)
signal enemy_stunned_for_catch(duration: float)
signal chimera_phase_changed(phase: int, hazard_preset_id: String)

## Playable 2D BW2-styled Arena Battle scene wiring BattleController, ArenaBattler,
## BattleHUD (move disabling, weather badge, entry hazard badges), transparent Gen 5 sprites
## from BW2SpriteAtlas, tiled BW2 battleground, weather VFX, HP lag trails, and Paleodex.

const OfficialAudioLoaderScript := preload("res://scripts/audio/official_audio_loader.gd")
const ClassicTurnBattleControllerScript := preload("res://scripts/battle/classic_turn_battle_controller.gd")

const HELD_ITEM_CYCLE: Array[String] = [
	"",
	"amulet_coin",
	"lucky_egg",
	"eviolite",
	"focus_sash",
	"weakness_policy",
	"assault_vest",
	"heavy_duty_boots",
	"heat_rock",
	"damp_rock",
	"smooth_rock",
	"terrain_extender",
	"macho_brace",
	"clear_amulet",
	"scope_lens",
	"razor_claw",
	"shed_shell",
	"everstone",
	"lum_berry",
	"sitrus_berry",
]

const ENEMY_PRESETS: Array[Dictionary] = [
	{ "species_id": "finnyx", "name": "Wild Finnyx", "types": ["Water"], "held_item": "eviolite", "ability": "" },
	{ "species_id": "cycylo", "name": "Wild Cycylo", "types": ["Grass"], "held_item": "focus_sash", "ability": "" },
	{ "species_id": "kindlony", "name": "Wild Kindlony", "types": ["Fire"], "held_item": "weakness_policy", "ability": "" },
	{ "species_id": "pyrodon", "name": "Alpha Pyrodon", "types": ["Fire"], "held_item": "assault_vest", "ability": "" },
	{ "species_id": "tidalyx", "name": "Alpha Mosurge", "types": ["Water"], "held_item": "heavy_duty_boots", "ability": "" },
	{ "species_id": "verdalo", "name": "Alpha Frillfern", "types": ["Grass"], "held_item": "sitrus_berry", "ability": "" },
]

var battle_controller: BattleController
var player_battler: ArenaBattler
var enemy_battler: ArenaBattler
var battle_hud: BattleHUD
var arena_environment: ArenaEnvironment
var battle_tutorial: BattleTutorialOverlay = null
var battle_tutorial_controller: BattleTutorialController = null
var tactical_swap_wheel: TacticalSwapWheel = null
var camera_juice: BattleCameraJuice = null
var combat_juice: CombatJuice = null
var battle_camera: Camera2D = null
var _battle_dialogue_id: String = ""
var _battle_dialogue_entry: Dictionary = {}
var _battle_dialogue_fired: Dictionary = {}
var _last_mid_dialogue_time: float = -99.0
const BATTLE_DIALOGUE_MID_COOLDOWN_SEC: float = 4.5
var last_battle_dialogue_lines: Array[String] = []
var last_in_battle_defeat_line: String = ""
var last_extinction_run_over: Dictionary = {}
var _battle_dialogue_box: AmberDialogueBox = null
var _extinction_run_over_panel: PanelContainer = null
static var _battle_dialogue_db_cache: Dictionary = {}
var preserve_capture_mode: PreserveCaptureMode = null
var blackout_perform_scene_change: bool = true
var perform_exit_scene_change: bool = true
@export var enable_stun_to_catch: bool = true
@export var stun_to_catch_duration: float = 4.0
var is_enemy_stunned_for_catch: bool = false
var stun_to_catch_timer: float = 0.0
const FarShore=preload("res://scripts/expedition/journey.gd")
var _recorded_hits:Array=[]
var _final_record:=false

func _remember_hit(ours: bool, mv: MoveVFXData, dealt: int, source: ArenaBattler = null, target: ArenaBattler = null) -> void:
	if mv==null or _battle_context.get("mode","")!="trainer" or _final_record:return
	if not is_instance_valid(player_battler) or not is_instance_valid(enemy_battler):return
	# Doubles partners need their own identity even when the camera follows the lead.
	var ally := source if ours else target
	var foe := target if ours else source
	var ally_id := ally.species_id if is_instance_valid(ally) else player_battler.species_id
	var foe_id := foe.species_id if is_instance_valid(foe) else enemy_battler.species_id
	var tint: Color = MoveDatabase.TYPE_COLORS.get(mv.element_type, Color("ffdb82"))
	_recorded_hits.append([ally_id, foe_id, ours, mv.display_name, dealt, tint.to_html(false)])
	if _recorded_hits.size()>96:_recorded_hits.pop_front()

func _close_record(won:bool):
	if _final_record or _battle_context.get("mode","")!="trainer":return
	_final_record=true
	var start_lead:String=_battle_context.get("scout_lead","")
	if start_lead:FarShore.put("lead",start_lead)
	if won and _battle_context.has("far_key"):FarShore.win(_battle_context)
	if _recorded_hits.is_empty():return
	var best:=0
	for row in _recorded_hits:
		if row[2]:best=maxi(best,int(row[4]))
	var mode="Classic" if is_turn_based_mode() else "Live"
	var label=mode+" / "+str(_battle_context.get("trainer_name","Trainer"))
	var records=FarShore.value("bouts",[]).duplicate(true)
	records.push_front({"label":label,"moves":_recorded_hits.duplicate(true),"result":"Win" if won else "Loss","high":best})
	if records.size()>6:records.resize(6)
	FarShore.put("record_"+mode,maxi(best,int(FarShore.value("record_"+mode))))
	FarShore.put("bouts",records)

# Keep a trainer's last reserve as the ace. Pick a replacement that can
# resist the active partner and put pressure on it from the remaining bench.
func _counter_pick(fallback:int)->int:
	if _trainer_roster.size()<4 or not is_instance_valid(player_battler):return fallback
	if not _battle_context.has("far_key") and int(_trainer_roster[0].get("level",1))<32:return fallback
	var score:=-1000.0
	var pick:=fallback
	for i in _trainer_roster.size()-1:
		var mon:Dictionary=_trainer_roster[i]
		if int(mon.get("hp",0))<1:continue
		var types:Array=mon.get("types",[])
		var risk:=1.0
		for type in player_battler.types:
			risk=maxf(risk,player_battler.get_type_effectiveness(type,types))
		var threat:=0.0
		for type in types:
			threat=maxf(threat,enemy_battler.get_type_effectiveness(type,player_battler))
		var fit:=threat-risk+.42*float(mon.hp)/maxf(1,mon.max_hp)
		if fit>score:
			score=fit
			pick=i
	return pick

var _battle_context: Dictionary = {}
var _active_enemy_dict: Dictionary = {}
var _trainer_roster: Array[Dictionary] = []
var _trainer_roster_idx: int = 0
var _boss_phase_shifted: bool = false
var _boss_shield_triggered: bool = false
var _boss_shield_shockwave_t: float = -1.0
var chimera_phase: int = 0
var _chimera_tint_rect: ColorRect = null
var is_expedition_battle: bool = false
var _expedition_catch_panel: PanelContainer = null
var _expedition_catch_vbox: VBoxContainer = null
var _battle_exit_outcome: String = "win"
var _battle_exit_resolved: bool = false
var _exit_started: bool = false
var _catch_btn: Button = null
var _catch_divider: ColorRect = null
var _nectar_btn: Button = null
var _quick_heal_btn: Button = null
var _quick_heal_icon_rect: TextureRect = null
var _quick_heal_qty_lbl: Label = null
var _quick_heal_cd_fill: ColorRect = null
var _selected_quick_heal_id: String = ""
var _faint_transition_in_progress: bool = false
var _recalling_player := false
var _queued_enemy_sendout := -1
var _last_faint_was_player_ko: bool = false
const QUICK_HEAL_ORDER: Array[String] = [
	"potion", "jungle_herb", "fresh_water", "amber_tonic", "soda_pop",
	"super_potion", "amber_lemonade", "thermal_nectar", "sweet_strawberry",
	"hyper_potion", "max_potion", "full_restore", "amber_nectar", "amber_elixir",
	"full_heal", "antidote",
]
var animate_capture_sequence: bool = true
var force_capture_sequence_ui: bool = false
var force_guaranteed_catch: bool = false
var force_critical_capture: bool = false
var force_catch_outcome: int = 0 # 0 = normal RNG, 1 = force caught, -1 = force break-free
var last_capture_summary: Dictionary = {}
var show_level_up_ui: bool = true
var force_level_up_ui: bool = false
var active_capture_sequence: CaptureSequence = null
var active_paleodex_entry_ui: PaleodexNewEntryUI = null
var active_level_up_ui: LevelUpUI = null
var _used_tactical_swap_this_battle: bool = false
var _player_kos_this_battle: int = 0
var _simulated_vitals_snapshot: Array[Dictionary] = []
var _simulated_vitals_restored: bool = false
var _pre_battle_weather_state: int = 0
var _pre_battle_terrain_state: int = 0

var _player_ability_history: Dictionary = {}
var _enemy_ability_history: Dictionary = {}
var player_animator: BattleSpriteAnimator = null
var enemy_animator: BattleSpriteAnimator = null
var player_battlers: Array[ArenaBattler] = []
var enemy_battlers: Array[ArenaBattler] = []
var _battlers_2d_holder: Node2D = null
var _enemy_slot_dicts: Array[Dictionary] = []
var _trainer_next_reserve_idx: int = 1
var active_battle_format: int = BattleConfig.BattleFormat.SINGLES_1V1
var _trio_boss_title: String = "TRI-CORE SOVEREIGN"
var _trio_boss_role_labels: Array[String] = ["LEFT HEAD", "CENTER CORE", "RIGHT HEAD"]
var pb_engine: PBRankedArenaEngine = null
var classic_turn_controller: ClassicTurnBattleControllerScript = null
var hd2d_stage: HD2DBattleStage = null
var _battle_style_btn: Button = null
var _battle_style_dropdown_btn: Button = null
var _mode_btn: Button = null
var _swap_btn: Button = null
var _auto_atk_btn: Button = null
var _auto_grd_btn: Button = null
var _no_queue_btn: Button = null
var _start_man_btn: Button = null
var _audio_mute_btn: Button = null
var _cam_btn: Button = null
var _calm_btn: Button = null
var _focus_btn: Button = null
var _target_btn: Button = null
var _top_right_util_bar: HBoxContainer = null
var _fullscreen_btn: Button = null
var _dodge_btn: Button = null
var _dodge_cd_fill: ColorRect = null
var _dodge_radial_overlay: Control = null
var _guard_btn: Button = null
var _guard_cd_fill: ColorRect = null
var _guard_radial_overlay: Control = null
var _guard_flash_timer: float = 0.0
var _guard_flash_color: Color = Color("#FF4030")
var _dodge_flash_timer: float = 0.0
var _awaiting_faint_switch: bool = false
var _drag_active: bool = false
var _drag_origin: Vector2 = Vector2.ZERO
var _drag_move_vec: Vector2 = Vector2.ZERO
var _player_sprite: Sprite2D
var _enemy_sprite: Sprite2D
var _tex_grass: Texture2D
var _tex_stone: Texture2D
var _tex_cliff: Texture2D
var _tex_fern: Texture2D
var _tex_battle_bg: Texture2D = null
var _tools_layer: CanvasLayer
var _hud_plates_layer: CanvasLayer = null
var _hud_plates_canvas: Control = null
var _settings_btn: Button = null
var _settings_dropdown: PanelContainer = null
var _help_util_btn: Button = null
var _controls_help_overlay: PanelContainer = null
var _controls_help_body: RichTextLabel = null
var _battle_options_menu: OptionsMenu = null
var _battle_bag_popup: BagPopup = null
var _battle_summary_popup: CreatureSummaryPopup = null
var _bag_util_btn: Button = null
var _summary_util_btn: Button = null
var _selected_ball_id: String = ""
var _catch_icon_rect: TextureRect = null
var _catch_qty_lbl: Label = null
var _top_paused_badge: PanelContainer = null
var _pause_reasons: Dictionary = {} # reason_id -> true (ref-counted full tree pause)
var _switch_pause_timer: float = 0.0
var _trainer_opening := false
var _switch_pause_banner: PanelContainer = null
var _switch_pause_lbl: Label = null
var _pause_input_proxy: Node = null
const SWITCH_IN_PAUSE_SEC: float = 1.0
const EFFECTIVENESS_DEDUP_SEC: float = 0.25
const EFFECTIVENESS_STAGGER_Y_LOGICAL: float = 12.5 # >= 37.5 display px at 3x (1152x720) — zero angled-pill overlap!

var _toast_center: CenterContainer = null
var _toast_panel: PanelContainer = null
var _toast_timer: float = 0.0
var _toast_queue: Array[Dictionary] = []
var _toast_fade_tween: Tween = null
var _toast_fading_out: bool = false
var _last_toast_text: String = ""
var _last_toast_time: float = -10.0
var _superboss_ace_toast_fired: bool = false
var _superboss_ace_toast_layer: CanvasLayer = null
var _superboss_ace_toast_panel: PanelContainer = null
var _superboss_ace_toast_tween: Tween = null
const SUPERBOSS_ACE_TOAST_HOLD_SEC: float = 3.0
var triple_boss_controller: TripleFusionBossController = null
var boss_head_hud: BossHeadHUD = null
var _triple_boss_fusion_id: String = ""
var _triple_boss_unlock_modal_layer: CanvasLayer = null
var _triple_boss_vfx_caster: Node2D = null
var triple_boss_intro_cutin: TripleBossIntroCutIn = null
var boss_fight_elapsed_sec: float = 0.0
var _boss_fight_timer_running: bool = false
const BOSS_HEAD_HUD_SCENE_PATH: String = "res://ui/BossHeadHUD.tscn"
const TRIPLE_BOSS_INTRO_CUTIN_SCENE_PATH: String = "res://ui/TripleBossIntroCutIn.tscn"
const MIN_MOVE_COOLDOWN_SEC: float = ArenaBattler.MIN_MOVE_COOLDOWN_SEC

# Roaming Legendary Real-Time Escape Telegraph System
const ROAMER_ESCAPE_COOLDOWN_BASE: float = 15.0
const ROAMER_ESCAPE_CANCEL_RESET: float = 18.0
const ROAMER_ESCAPE_TELEGRAPH_SEC: float = 2.5
var is_roamer_battle: bool = false
var roamer_species_id: String = ""
var roamer_escape_cooldown: float = ROAMER_ESCAPE_COOLDOWN_BASE
var roamer_escape_telegraph_active: bool = false
var roamer_escape_telegraph_remaining: float = 0.0
var _roamer_hp_thresholds_fired: Dictionary = { 75: false, 50: false, 25: false }
var _roamer_state_persisted_this_battle: bool = false
var _roamer_escape_banner_layer: CanvasLayer = null
var _roamer_escape_banner_panel: PanelContainer = null
var _roamer_escape_banner_lbl: Label = null
var _roamer_escape_bar_fill: ColorRect = null
var _recent_eff_callouts: Dictionary = {} # text -> last _anim_time
var _bench_strip: HBoxContainer = null
var _bench_slot_widgets: Array[Dictionary] = []
var _switch_proxy_btn: Button = null
var _victory_panel: PanelContainer
var _victory_title_label: Label = null
var _victory_rewards_label: Label = null
var _victory_portrait_rect: TextureRect = null
var _victory_label: Label
var _victory_telemetry_bar: PanelContainer = null
var _victory_telemetry_label: Label = null
var _victory_mvp_label: Label = null
var _victory_continue_btn: Button = null
var match_telemetry: Dictionary = {}
var _player_hp_trail_tween: Tween = null
var _enemy_hp_trail_tween: Tween = null
var _last_player_hp_target: int = -1
var _last_enemy_hp_target: int = -1
const VICTORY_CELEBRATION_BEAT_SEC: float = 1.65
const VICTORY_CONTINUE_LOCK_SEC: float = 0.85
const CATCH_CONTINUE_LOCK_SEC: float = 0.90
var force_victory_pacing_in_headless: bool = false
var _victory_continue_lock_timer: float = 0.0
var _victory_sequence_token: int = 0
var _pending_wild_ko_exp_res: Dictionary = {}
var _pending_wild_ko_msg: String = ""
var _pending_wild_ko_header: String = "★ VICTORY! ★"
var _pending_victory_summary: Dictionary = {}
var _party_growth: Dictionary = {}
var _wild_ko_post_stun_pending: bool = false
var last_victory_music_id: String = ""
var victory_celebration_active: bool = false
var _log_label: Label
var _active_party_idx: int = 0
var _enemy_ai_timer: float = 2.4
var _anim_time: float = 0.0
var _battle_over: bool = false
var _catch_orb_throws_used: int = 0
var _battle_bag_med_uses: int = 0
var _battle_bag_med_cd: float = 0.0
var _player_lunge: float = 0.0
var _enemy_lunge: float = 0.0
var _player_hp_trail: float = 100.0
var _enemy_hp_trail: float = 100.0
var _primal_freeze_timer: float = 0.0
var _primal_shockwave_t: float = -1.0
var _move_banners: Array[Dictionary] = [{}, {}] # [0]=player side, [1]=enemy side PB Ranked angled move banners
var _trainer_callouts: Array[Dictionary] = [{}, {}] # [0]=player trainer, [1]=enemy trainer occasional flavor speech callouts
var _trainer_callout_cooldowns: Array[float] = [0.0, 0.0]
var _trainer_callout_move_counts: Array[int] = [0, 0]
const TRAINER_FLAVOR_CALLOUT_COOLDOWN_SEC: float = 7.5
const PLAYER_TRAINER_FLAVOR_CALLOUTS: PackedStringArray = [
	"Go, %s!",
	"Strike now!",
	"Keep it up!",
	"Press on!",
	"Full power!",
]
const ENEMY_TRAINER_FLAVOR_CALLOUTS: PackedStringArray = [
	"Hold the line!",
	"Show them!",
	"Now, strike!",
	"Don't let up!",
]
var _move_banner_rects: Array[Rect2] = [Rect2(), Rect2()]
var _trainer_callout_rects: Array[Rect2] = [Rect2(), Rect2()]
var _floating_popups: Array[Dictionary] = []    # Bold pixel-outlined floating damage, heal & angled effectiveness popups
var _ko_stamps: Array[Dictionary] = []          # PB Ranked dramatic comic "K.O.!" stamps
var _ball_release_particles: Array[Dictionary] = [] # Ball-matched send-out burst VFX
var _ball_release_rings: Array[Dictionary] = []
var _battle_elapsed_sec: float = 0.0
var _speedline_timer: float = 0.0               # Brief radial manga impact speedlines on crits & KOs
var _circular_portrait_cache: Dictionary = {}   # cache_key -> ImageTexture (circular masked pixel portrait)
var _last_fighter_hp_snapshot: Dictionary = {}  # fighter instance_id -> last HP int (for auto heal +HP popups!)
var _last_fighter_identity_snapshot: Dictionary = {}  # fighter instance_id -> species#party#roster (prevents fake +HP popup on switch!)
var _primal_hud_btn: Button = null
var _flee_btn: Button = null
var _auto_collapsed_state: bool = false

var _weather_layer: CanvasLayer
var _weather_tint: ColorRect
var _weather_particles: CPUParticles2D = null
var _weather_tint_tween: Tween = null
var _field_fx_tint: ColorRect = null
var _field_fx_particles: CPUParticles2D = null
var _field_fx_banner: PanelContainer = null
var _field_fx_banner_lbl: Label = null
var _field_chip_timer: float = 0.0

var _terrain_layer: CanvasLayer
var _terrain_glow: TextureRect
var _terrain_particles: CPUParticles2D = null
var _terrain_glow_tween: Tween = null


func _ready() -> void:
	# The route alert belongs to an autoload and can outlive its map.
	RoamingLegendaryManager.dismiss_overworld_cue()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	EpochMedalManager.dismiss_active_toast()
	if HUDToastManager != null:
		HUDToastManager.dismiss_all()
	_tex_grass = BW2SpriteAtlas.load_tex("res://assets/tiles/grass_bw2.png")
	_tex_stone = BW2SpriteAtlas.load_tex("res://assets/tiles/stone_ruin_bw2.png")
	_tex_cliff = BW2SpriteAtlas.load_tex("res://assets/tiles/cliff_rock_bw2.png")
	_tex_fern = BW2SpriteAtlas.load_tex("res://assets/buildings/bw2_fern_prop.png")

	if GameState.party.is_empty():
		GameState.add_caught_creature(GameState.create_creature("kindlony", 5), false)

	_active_party_idx = _find_first_alive_party_index()
	if _active_party_idx < 0:
		GameState.heal_full_party(false)
		_active_party_idx = 0

	# Mount 2D ArenaBattlers inside a hidden container so on_switch_in() never leaks 2D ghost sprites over the HD-2D 3D stage
	_battlers_2d_holder = Node2D.new()
	_battlers_2d_holder.name = "Hidden2DBattlers"
	_battlers_2d_holder.modulate.a = 0.0
	add_child(_battlers_2d_holder)

	player_battler = ArenaBattler.new()
	player_battler.party_ability_history = _player_ability_history
	player_battler.name = "PlayerBattler"
	player_battler.is_player = true
	player_battler.party_index = _active_party_idx
	player_battler.position = Vector2(104, 134)
	_battlers_2d_holder.add_child(player_battler)

	player_animator = BattleSpriteAnimator.new()
	player_animator.name = "PlayerSpriteAnimator"
	player_animator.position = Vector2(0.0, 20.0)
	player_animator.base_scale = Vector2(0.88, 0.88)
	player_animator.set_flip_h(false)
	player_battler.add_child(player_animator)
	_player_sprite = player_animator.get_sprite_2d()

	enemy_battler = ArenaBattler.new()
	enemy_battler.name = "EnemyBattler"
	enemy_battler.is_player = false
	enemy_battler.position = Vector2(266, 108)
	_battlers_2d_holder.add_child(enemy_battler)

	enemy_animator = BattleSpriteAnimator.new()
	enemy_animator.name = "EnemySpriteAnimator"
	enemy_animator.position = Vector2(0.0, 18.0)
	enemy_animator.base_scale = Vector2(0.86, 0.86)
	enemy_animator.set_flip_h(true)
	enemy_battler.add_child(enemy_animator)
	_enemy_sprite = enemy_animator.get_sprite_2d()

	# Pre-create slot 1 ArenaBattlers for 2v2 Doubles (kept dormant in 1v1 Singles)
	var p_slot1 := ArenaBattler.new()
	p_slot1.party_ability_history = _player_ability_history
	p_slot1.name = "PlayerBattlerSlot1"
	p_slot1.is_player = true
	p_slot1.party_index = -1
	p_slot1.position = Vector2(92, 148)
	_battlers_2d_holder.add_child(p_slot1)

	var e_slot1 := ArenaBattler.new()
	e_slot1.name = "EnemyBattlerSlot1"
	e_slot1.is_player = false
	e_slot1.position = Vector2(280, 122)
	_battlers_2d_holder.add_child(e_slot1)

	var e_slot2 := ArenaBattler.new()
	e_slot2.name = "EnemyBattlerSlot2"
	e_slot2.is_player = false
	e_slot2.position = Vector2(288, 136)
	_battlers_2d_holder.add_child(e_slot2)

	player_battlers = [player_battler, p_slot1]
	enemy_battlers = [enemy_battler, e_slot1, e_slot2]
	p_slot1.fainted.connect(_on_doubles_slot_fainted.bind(true, 1))
	e_slot1.fainted.connect(_on_doubles_slot_fainted.bind(false, 1))
	e_slot2.fainted.connect(_on_doubles_slot_fainted.bind(false, 2))
	player_battler.fainted.connect(_on_doubles_slot_fainted.bind(true, 0))
	enemy_battler.fainted.connect(_on_doubles_slot_fainted.bind(false, 0))

	player_battler.move_executed.connect(_on_battler_move_executed.bind(true))
	enemy_battler.move_executed.connect(_on_battler_move_executed.bind(false))
	player_battler.callout_triggered.connect(_on_battler_callout_triggered.bind(true))
	enemy_battler.callout_triggered.connect(_on_battler_callout_triggered.bind(false))
	for pi_s in range(player_battlers.size()):
		var pb_s := player_battlers[pi_s]
		pb_s.ability_proc_triggered.connect(_on_battler_ability_proc.bind(true, pi_s))
		pb_s.battle_vfx_cue.connect(_on_battler_vfx_cue.bind(true, pi_s))
	for ei_s in range(enemy_battlers.size()):
		var eb_s := enemy_battlers[ei_s]
		eb_s.ability_proc_triggered.connect(_on_battler_ability_proc.bind(false, ei_s))
		eb_s.battle_vfx_cue.connect(_on_battler_vfx_cue.bind(false, ei_s))
	player_battler.hp_changed.connect(_on_battler_hp_changed_form_check.bind(true))
	enemy_battler.hp_changed.connect(_on_battler_hp_changed_form_check.bind(false))

	# BattleSFX grouped instance for weather ability audio feedback
	var battle_sfx := BattleSFX.new()
	battle_sfx.name = "BattleSFX"
	add_child(battle_sfx)

	# ArenaEnvironment syncing GameState habitat & overworld weather
	arena_environment = ArenaEnvironment.new()
	arena_environment.name = "ArenaEnvironment"
	add_child(arena_environment)
	player_battler.hazard_clear_ring_requested.connect(arena_environment.spawn_hazard_clear_ring)
	enemy_battler.hazard_clear_ring_requested.connect(arena_environment.spawn_hazard_clear_ring)

	# BattleHUD (move disabling, weather badge, entry hazard badges, live type-effectiveness pills)
	battle_hud = BattleHUD.new()
	battle_hud.name = "BattleHUD"
	battle_hud.move_selected.connect(_on_player_move_feedback)
	battle_hud.primal_awaken_requested.connect(_on_primal_awaken_requested)
	if not battle_hud.orb_selected_for_throw.is_connected(throw_capture_orb):
		battle_hud.orb_selected_for_throw.connect(throw_capture_orb)
	battle_hud.swap_wheel_requested.connect(_open_tactical_swap_wheel)
	battle_hud.catch_chance_provider = Callable(self, "get_live_catch_chance_pct")
	battle_hud.field_rules_toggled.connect(func(is_open: bool) -> void:
		set_battle_pause_reason("field_rules", is_open)
	)
	battle_hud.ball_wheel_toggled.connect(func(is_open: bool) -> void:
		set_battle_pause_reason("ball_wheel", is_open)
	)
	battle_hud.encounter_banner_fade_requested.connect(fade_out_encounter_banner)
	add_child(battle_hud)
	if TrainerSettings != null and not TrainerSettings.controls_changed.is_connected(_on_battle_controls_preset_changed):
		TrainerSettings.controls_changed.connect(_on_battle_controls_preset_changed)

	# BattleCameraJuice + dedicated Camera2D (respects TrainerSettings.screen_shake_enabled & 2x speed)
	battle_camera = Camera2D.new()
	battle_camera.name = "BattleCamera2D"
	battle_camera.position = Vector2(192.0, 120.0)
	battle_camera.enabled = true
	add_child(battle_camera)
	battle_camera.make_current()

	camera_juice = BattleCameraJuice.new()
	camera_juice.name = "BattleCameraJuice"
	camera_juice.bind_camera(battle_camera)
	camera_juice.set_suppress_time_restore_callback(func() -> bool:
		return is_instance_valid(tactical_swap_wheel) and tactical_swap_wheel.is_open
	)
	add_child(camera_juice)
	if is_instance_valid(player_animator):
		player_animator.bind_camera_juice(camera_juice)
	if is_instance_valid(enemy_animator):
		enemy_animator.bind_camera_juice(camera_juice)

	# Unified CombatJuice (Hitstop ignoring Engine.time_scale + Trauma Shake + Single-Pass Outline/Flash/Rage Shader)
	combat_juice = CombatJuice.new()
	combat_juice.name = "CombatJuice"
	combat_juice.battle_camera = battle_camera
	combat_juice.camera_feedback = camera_juice
	add_child(combat_juice)
	if is_instance_valid(_player_sprite):
		CombatJuice.apply_2d_combat_shader(_player_sprite, 0.0, true)
	if is_instance_valid(_enemy_sprite):
		CombatJuice.apply_2d_combat_shader(_enemy_sprite, 0.0, true)

	# Tactical Paused Bench Swap Wheel ([TAB] hold, BattleHUD Swap button, or faint switch)
	tactical_swap_wheel = TacticalSwapWheel.new()
	tactical_swap_wheel.name = "TacticalSwapWheel"
	tactical_swap_wheel.swap_selected.connect(_on_tactical_swap_selected)
	tactical_swap_wheel.quick_cycle_requested.connect(_on_quick_battle_switch_cycle)
	tactical_swap_wheel.inspect_requested.connect(func(p_idx: int) -> void: open_battle_summary(p_idx))
	tactical_swap_wheel.can_open_check = Callable(self, "_can_open_battle_switch")
	tactical_swap_wheel.pause_handler = func(p: bool) -> void: set_battle_pause_reason("swap_wheel", p)
	add_child(tactical_swap_wheel)

	# First-Battle Onboarding Tutorial (Rival Rory first fight only — pauses battle while reading)
	battle_tutorial_controller = BattleTutorialController.new()
	battle_tutorial_controller.name = "BattleTutorialController"
	battle_tutorial_controller.pause_handler = func(p: bool) -> void: set_battle_pause_reason("tutorial", p)
	add_child(battle_tutorial_controller)

	# Unpausable proxy to let [F] / [ESC] close Field Rules drawer while paused & build Switch-In Pause pill
	_setup_battle_pause_helpers()

	# BattleController
	battle_controller = BattleController.new()
	battle_controller.name = "BattleController"
	battle_controller.route_moves_through_pb_engine = true
	battle_controller.fallback_scene_path = "res://scenes/overworld.tscn"
	battle_controller.battle_victory.connect(_on_battle_victory)
	battle_controller.battle_defeat.connect(_on_battle_defeat)
	battle_controller.baton_pass_completed.connect(_on_baton_pass_completed)
	battle_controller.pivot_switch_completed.connect(_on_pivot_switch_completed)
	battle_controller.manual_switch_completed.connect(_on_manual_switch_completed)
	battle_controller.forced_switch_completed.connect(_on_forced_switch_completed)
	battle_controller.enemy_forced_switch_requested.connect(_on_enemy_forced_switch_requested)
	battle_controller.enemy_pivot_or_baton_requested.connect(_on_enemy_pivot_or_baton_requested)
	battle_controller.player_pivot_choice_requested.connect(_on_classic_player_pivot_choice_requested)
	add_child(battle_controller)

	# PB Ranked Real-Time 1v1 & 2v2 Arena Engine
	pb_engine = PBRankedArenaEngine.new()
	pb_engine.name = "PBRankedArenaEngine"
	pb_engine.move_launched.connect(_on_pb_move_launched)
	pb_engine.fighter_attack_landed.connect(_on_pb_fighter_attack_landed)
	pb_engine.attack_missed.connect(_on_pb_attack_missed)
	pb_engine.decoy_intercepted.connect(_on_pb_decoy_intercepted)
	pb_engine.beam_clash_started.connect(_on_pb_beam_clash_started)
	pb_engine.beam_clash_resolved.connect(_on_pb_beam_clash_resolved)
	pb_engine.lunge_clash_triggered.connect(_on_pb_lunge_clash_triggered)
	pb_engine.dodge_triggered_ex.connect(_on_pb_dodge_triggered_ex)
	pb_engine.fighter_perfect_guard_triggered.connect(_on_pb_perfect_guard)
	pb_engine.guard_break_triggered.connect(_on_pb_guard_break)
	pb_engine.whiff_counter_hit_triggered.connect(_on_pb_whiff_counter_hit)
	pb_engine.heavy_telegraph_started.connect(_on_pb_heavy_telegraph_started)
	pb_engine.tag_in_momentum_triggered.connect(_on_pb_tag_in_momentum)
	pb_engine.ai_tactical_swap_requested.connect(_on_pb_ai_tactical_swap_requested)
	pb_engine.sudden_death_started.connect(_on_pb_sudden_death_started)
	pb_engine.sudden_death_hazard_pulse.connect(_on_pb_sudden_death_hazard_pulse)
	pb_engine.focus_slot_changed.connect(_on_pb_focus_slot_changed)
	pb_engine.target_slot_changed.connect(_on_pb_target_slot_changed)
	pb_engine.match_timeout_resolved.connect(_on_pb_match_timeout_resolved)
	pb_engine.control_mode_changed.connect(_on_pb_control_mode_changed)
	pb_engine.log_event.connect(_on_pb_engine_log_event)
	add_child(pb_engine)
	if is_instance_valid(battle_hud):
		battle_hud.bind_pb_engine(pb_engine)
		battle_hud.set_broadcast_header_active(true)

	# True 3D HD-2D Battle Arena Stage (shaded Sprite3D fighters + directional shadows + bloom + tilt-shift DoF)
	hd2d_stage = HD2DBattleStage.new()
	hd2d_stage.name = "HD2DBattleStage"
	add_child(hd2d_stage)
	hd2d_stage.setup_stage(GameState.current_habitat_id, pb_engine)
	if is_instance_valid(combat_juice) and hd2d_stage.camera is BattleCamera:
		combat_juice.battle_camera_3d = hd2d_stage.camera as BattleCamera
	player_battler.modulate.a = 0.0
	enemy_battler.modulate.a = 0.0

	_setup_terrain_overlay()
	_setup_weather_overlay()
	if not GameState.weather_changed.is_connected(_on_weather_changed):
		GameState.weather_changed.connect(_on_weather_changed)
	if not GameState.terrain_changed.is_connected(_on_terrain_changed):
		GameState.terrain_changed.connect(_on_terrain_changed)
	if TrainerSettings != null and not TrainerSettings.settings_changed.is_connected(_refresh_pb_control_buttons):
		TrainerSettings.settings_changed.connect(_refresh_pb_control_buttons)

	_build_utility_overlay()
	_start_new_encounter()
	classic_turn_controller = ClassicTurnBattleControllerScript.new()
	classic_turn_controller.name = "ClassicTurnBattleController"
	classic_turn_controller.bind_scene(self)
	add_child(classic_turn_controller)
	if TrainerSettings != null and not TrainerSettings.battle_style_changed.is_connected(_on_trainer_battle_style_changed):
		TrainerSettings.battle_style_changed.connect(_on_trainer_battle_style_changed)
	var start_turn_based := TrainerSettings != null and TrainerSettings.is_turn_based_battle() and preserve_capture_mode == null
	if start_turn_based:
		apply_battle_style_mode(true, _build_classic_opening_message())
	else:
		_refresh_battle_style_buttons()
	_configure_run_button()
	_start_opening_cries()
	_on_weather_changed(GameState.active_weather, 0.0)
	_on_terrain_changed(GameState.active_terrain, 0.0)
	var rival_tut_active := is_instance_valid(battle_tutorial_controller) and battle_tutorial_controller.is_active
	var any_tut_done := bool(GameState.get_flag("battle_tutorial_complete", false)) or bool(GameState.get_flag("battle_tutorial_completed", false))
	if not start_turn_based and not rival_tut_active and preserve_capture_mode == null and TrainerSettings.battle_tutorial_prompts and not any_tut_done:
		battle_tutorial = BattleTutorialOverlay.new()
		battle_tutorial.pause_handler = func(p: bool) -> void: set_battle_pause_reason("tutorial_overlay", p)
		add_child(battle_tutorial)
		battle_tutorial.attach_to_arena(player_battler, enemy_battler, battle_hud)


func _exit_tree() -> void:
	if TrainerSettings != null and TrainerSettings.controls_changed.is_connected(_on_battle_controls_preset_changed):
		TrainerSettings.controls_changed.disconnect(_on_battle_controls_preset_changed)
	if TrainerSettings != null and TrainerSettings.battle_style_changed.is_connected(_on_trainer_battle_style_changed):
		TrainerSettings.battle_style_changed.disconnect(_on_trainer_battle_style_changed)
	clear_all_battle_pauses()
	_clear_superboss_ace_toast()
	_restore_simulated_vitals_if_needed()
	if is_instance_valid(battle_hud):
		battle_hud.clear_side_mode_banner()
	if GameState != null:
		GameState.active_battle_overworld_weather = "clear"
		GameState.defer_post_battle_popups = false
		if GameState.is_simulated_battle(_battle_context):
			GameState.active_weather = _pre_battle_weather_state
			GameState.active_terrain = _pre_battle_terrain_state
	_clear_hit_stop()
	if is_instance_valid(tactical_swap_wheel) and tactical_swap_wheel.is_open:
		tactical_swap_wheel.close_wheel(true)
	var base_scale: float = TrainerSettings.get_base_time_scale() if TrainerSettings != null else 1.0
	if absf(Engine.time_scale - base_scale) > 0.01:
		Engine.time_scale = base_scale
	if is_instance_valid(triple_boss_intro_cutin):
		triple_boss_intro_cutin.kill_all_tweens()
		triple_boss_intro_cutin.queue_free()
		triple_boss_intro_cutin = null
	if AudioManager != null:
		AudioManager.set_low_hp_alert(false)
		AudioManager.set_battle_intensity("normal")
		AudioManager.reset_triple_boss_audio_state()
		if AudioManager.is_jingle_playing and AudioManager.active_jingle_id.begins_with("victory_"):
			AudioManager.stop_jingle()
	if GameState.weather_changed.is_connected(_on_weather_changed):
		GameState.weather_changed.disconnect(_on_weather_changed)
	if GameState.terrain_changed.is_connected(_on_terrain_changed):
		GameState.terrain_changed.disconnect(_on_terrain_changed)
	if TrainerSettings != null and TrainerSettings.settings_changed.is_connected(_refresh_pb_control_buttons):
		TrainerSettings.settings_changed.disconnect(_refresh_pb_control_buttons)


func add_camera_shake(intensity: float = 4.5, duration: float = 0.22) -> bool:
	if is_instance_valid(camera_juice):
		return camera_juice.add_shake(intensity, duration)
	return false


func trigger_hit_stop(duration: float = 0.055) -> void:
	if not _battle_over and is_instance_valid(camera_juice):
		camera_juice.trigger_hit_stop(duration)


func _clear_hit_stop() -> void:
	if is_instance_valid(camera_juice):
		camera_juice.clear_hit_stop()
		camera_juice.clear_shake()
	if is_instance_valid(combat_juice):
		combat_juice.clear_feedback()


func _setup_terrain_overlay() -> void:
	_terrain_layer = CanvasLayer.new()
	_terrain_layer.layer = 14 # Sits just below _weather_layer (15) and BattleHUD
	add_child(_terrain_layer)

	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.22)])
	grad.offsets = PackedFloat32Array([0.0, 1.0])

	var grad_tex := GradientTexture2D.new()
	grad_tex.gradient = grad
	grad_tex.fill_from = Vector2(0.5, 0.0)
	grad_tex.fill_to = Vector2(0.5, 1.0)
	grad_tex.width = 64
	grad_tex.height = 64

	_terrain_glow = TextureRect.new()
	_terrain_glow.texture = grad_tex
	_terrain_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_terrain_glow.stretch_mode = TextureRect.STRETCH_SCALE
	_terrain_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_terrain_glow.anchor_left = 0.0
	_terrain_glow.anchor_right = 1.0
	_terrain_glow.anchor_top = 0.52 # Bottom-half ground aura only
	_terrain_glow.anchor_bottom = 1.0
	_terrain_glow.modulate = Color(1, 1, 1, 0.0)
	_terrain_layer.add_child(_terrain_glow)


func _on_terrain_changed(new_terrain: int, _duration: float) -> void:
	_tween_terrain_glow(_get_terrain_glow_color(new_terrain))
	_replace_terrain_particles(new_terrain)
	for battler in _get_field_battlers():
		AbilityManager.evaluate_quark_drive(battler)


func _get_terrain_glow_color(terrain: int) -> Color:
	match terrain:
		GameState.Terrain.ELECTRIC:
			return Color(1.0, 0.90, 0.25, 0.85)
		GameState.Terrain.GRASSY:
			return Color(0.32, 0.88, 0.42, 0.85)
		GameState.Terrain.PSYCHIC:
			return Color(0.92, 0.35, 0.82, 0.85)
		GameState.Terrain.MISTY:
			return Color(0.98, 0.68, 0.88, 0.85)
		_:
			return Color(1.0, 1.0, 1.0, 0.0)


func _tween_terrain_glow(target_color: Color) -> void:
	if _terrain_glow == null:
		return
	if is_instance_valid(_terrain_glow_tween):
		_terrain_glow_tween.kill()

	_terrain_glow_tween = create_tween()
	_terrain_glow_tween.tween_property(_terrain_glow, "modulate", target_color, 0.40) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_OUT)


func _shape_motes(p: CPUParticles2D, element: String) -> void:
	# Reuse the move artist's eight-pixel masks for passive field effects.
	# Their old untextured sizes were measured in single pixels.
	var tint := p.color
	p.texture = preload("res://scripts/hd2d/pixel_battle_vfx.gd").get_spark_particle_texture(tint,element)
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.scale_amount_min *= .18
	p.scale_amount_max *= .22
	if element == "grass":
		p.angular_velocity_min = -86.
		p.angular_velocity_max = 86.
	p.color = Color(1.,1.,1.,tint.a*.78)
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.,.14,.65,1.])
	fade.colors = PackedColorArray([Color(1,1,1,0),Color.WHITE,Color(1,1,1,.85),Color(1,1,1,0)])
	p.color_ramp = fade


func _replace_terrain_particles(terrain: int) -> void:
	if is_instance_valid(_terrain_particles):
		var old_p := _terrain_particles
		_terrain_particles = null
		old_p.emitting = false
		if is_inside_tree() and get_tree() != null:
			get_tree().create_timer(old_p.lifetime + 0.1).timeout.connect(old_p.queue_free, CONNECT_ONE_SHOT)
		else:
			old_p.queue_free()

	if terrain == GameState.Terrain.NONE or _terrain_layer == null:
		return

	var vp_size := get_viewport_rect().size
	var p := CPUParticles2D.new()
	p.preprocess = 0.5
	p.position = Vector2(vp_size.x * 0.5, vp_size.y * 0.82)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(vp_size.x * 0.48, vp_size.y * 0.16)
	p.gravity = Vector2.ZERO

	match terrain:
		GameState.Terrain.ELECTRIC:
			# Snappy rising static sparks
			p.amount = 34
			p.lifetime = 0.65
			p.direction = Vector2(0.0, -1.0)
			p.spread = 35.0
			p.initial_velocity_min = 35.0
			p.initial_velocity_max = 75.0
			p.scale_amount_min = 1.5
			p.scale_amount_max = 2.8
			p.color = Color(1.0, 0.94, 0.35, 0.85)

		GameState.Terrain.GRASSY:
			# Gentle drifting leaf/pollen motes
			p.amount = 30
			p.lifetime = 2.0
			p.direction = Vector2(0.25, -1.0)
			p.spread = 40.0
			p.initial_velocity_min = 12.0
			p.initial_velocity_max = 26.0
			p.scale_amount_min = 2.0
			p.scale_amount_max = 3.5
			p.color = Color(0.45, 0.96, 0.52, 0.78)

		GameState.Terrain.PSYCHIC:
			# Floating violet-magenta orbs
			p.amount = 26
			p.lifetime = 1.8
			p.direction = Vector2(0.0, -1.0)
			p.spread = 20.0
			p.initial_velocity_min = 16.0
			p.initial_velocity_max = 34.0
			p.scale_amount_min = 2.0
			p.scale_amount_max = 4.0
			p.color = Color(0.95, 0.45, 0.88, 0.78)

		GameState.Terrain.MISTY:
			# Slow lateral drifting pink mist puffs
			p.amount = 36
			p.lifetime = 2.4
			p.direction = Vector2(1.0, -0.15)
			p.spread = 18.0
			p.initial_velocity_min = 14.0
			p.initial_velocity_max = 28.0
			p.scale_amount_min = 3.0
			p.scale_amount_max = 5.5
			p.color = Color(0.98, 0.76, 0.92, 0.45)

	_shape_motes(p, {GameState.Terrain.GRASSY:"grass",GameState.Terrain.ELECTRIC:"electric"}.get(terrain,"fairy"))
	_terrain_layer.add_child(p)
	p.emitting = true
	_terrain_particles = p


func _setup_weather_overlay() -> void:
	_weather_layer = CanvasLayer.new()
	_weather_layer.layer = 15 # Renders above the arena sprites, below BattleHUD
	add_child(_weather_layer)

	_weather_tint = ColorRect.new()
	_weather_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_weather_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weather_tint.color = Color(0.0, 0.0, 0.0, 0.0)
	_weather_layer.add_child(_weather_tint)

	_chimera_tint_rect = ColorRect.new()
	_chimera_tint_rect.name = "ChimeraPhaseTint"
	_chimera_tint_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_chimera_tint_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chimera_tint_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_weather_layer.add_child(_chimera_tint_rect)

	_field_fx_tint = ColorRect.new()
	_field_fx_tint.name = "InteractiveFieldTint"
	_field_fx_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_field_fx_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_field_fx_tint.color = Color(0.0, 0.0, 0.0, 0.0)
	_weather_layer.add_child(_field_fx_tint)

	var fb_center := CenterContainer.new()
	fb_center.set_anchors_preset(Control.PRESET_TOP_WIDE)
	fb_center.offset_top = 34
	fb_center.offset_bottom = 50
	fb_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weather_layer.add_child(fb_center)

	_field_fx_banner = PanelContainer.new()
	_field_fx_banner.name = "InteractiveFieldBanner"
	_field_fx_banner.visible = false
	_field_fx_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fb_center.add_child(_field_fx_banner)

	_field_fx_banner_lbl = Label.new()
	_field_fx_banner_lbl.text = ""
	_field_fx_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_field_fx_banner_lbl.add_theme_font_override("font", BattleHUD.get_display_font())
	_field_fx_banner_lbl.add_theme_font_size_override("font_size", 6)
	_field_fx_banner_lbl.add_theme_color_override("font_color", Color("#FFF4D2"))
	_field_fx_banner_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.02, 0.02, 0.96))
	_field_fx_banner_lbl.add_theme_constant_override("outline_size", 2)
	_field_fx_banner.add_child(_field_fx_banner_lbl)

	var init_field := FieldEffectManager.begin_battle_field(_battle_context)
	sync_interactive_field_visuals(init_field, "")


func _on_weather_changed(new_weather: int, _duration: float) -> void:
	_tween_weather_tint(_get_weather_tint_color(new_weather))
	_replace_weather_particles(new_weather)
	for battler in _get_field_battlers():
		AbilityManager.evaluate_protosynthesis(battler)


func _get_field_battlers() -> Array[ArenaBattler]:
	var battlers: Array[ArenaBattler] = []
	if is_instance_valid(pb_engine):
		for fighter in pb_engine.player_fighters + pb_engine.enemy_fighters:
			if is_instance_valid(fighter) and is_instance_valid(fighter.battler):
				battlers.append(fighter.battler)
	for battler in [player_battler, enemy_battler]:
		if is_instance_valid(battler) and not battlers.has(battler):
			battlers.append(battler)
	return battlers


func _get_weather_tint_color(weather: int) -> Color:
	# Keep 2D screen tint ultra-subtle so true 3D HD-2D volcanic/storm lighting & dark obsidian contrast stay razor-crisp!
	match weather:
		GameState.Weather.SUN:
			return Color(1.0, 0.72, 0.24, 0.035) # Subtle warm solar rim
		GameState.Weather.RAIN:
			return Color(0.18, 0.36, 0.68, 0.06) # Subtle cool storm tone
		GameState.Weather.SANDSTORM:
			return Color(0.76, 0.58, 0.28, 0.07) # Subtle dusty ochre tone
		GameState.Weather.SNOW:
			return Color(0.68, 0.88, 1.0, 0.05) # Subtle frosty tint
		_:
			return Color(0.0, 0.0, 0.0, 0.0)


func _tween_weather_tint(target_color: Color) -> void:
	if _weather_tint == null:
		return
	if is_instance_valid(_weather_tint_tween):
		_weather_tint_tween.kill()

	_weather_tint_tween = create_tween()
	_weather_tint_tween.tween_property(_weather_tint, "color", target_color, 0.45) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_OUT)


func _replace_weather_particles(weather: int) -> void:
	# Gracefully retire the previous emitter
	if is_instance_valid(_weather_particles):
		var old_p := _weather_particles
		_weather_particles = null
		old_p.emitting = false
		if is_inside_tree() and get_tree() != null:
			get_tree().create_timer(old_p.lifetime + 0.1).timeout.connect(old_p.queue_free, CONNECT_ONE_SHOT)
		else:
			old_p.queue_free()

	if weather == GameState.Weather.NONE or _weather_layer == null:
		return

	var vp_size := get_viewport_rect().size
	var p := CPUParticles2D.new()
	p.preprocess = 0.6
	p.z_index = 5

	match weather:
		GameState.Weather.SUN:
			# Floating golden heat motes drifting gently upward
			p.position = Vector2(vp_size.x * 0.5, vp_size.y * 0.55)
			p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
			p.emission_rect_extents = Vector2(vp_size.x * 0.55, vp_size.y * 0.5)
			p.amount = 28
			p.lifetime = 2.4
			p.direction = Vector2(0.15, -1.0)
			p.spread = 28.0
			p.gravity = Vector2.ZERO
			p.initial_velocity_min = 12.0
			p.initial_velocity_max = 26.0
			p.scale_amount_min = 1.5
			p.scale_amount_max = 3.5
			p.color = Color(1.0, 0.90, 0.45, 0.65)

		GameState.Weather.RAIN:
			# Fast diagonal rain droplets sweeping across the arena
			p.position = Vector2(vp_size.x * 0.6, -12.0)
			p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
			p.emission_rect_extents = Vector2(vp_size.x * 0.75, 4.0)
			p.amount = 90
			p.lifetime = 0.85
			p.direction = Vector2(-0.32, 1.0)
			p.spread = 4.0
			p.gravity = Vector2(-40.0, 320.0)
			p.initial_velocity_min = 280.0
			p.initial_velocity_max = 380.0
			p.scale_amount_min = 1.5
			p.scale_amount_max = 2.5
			p.color = Color(0.62, 0.84, 1.0, 0.75)

		GameState.Weather.SANDSTORM:
			# Wind-driven sand grit blowing right-to-left across the field
			p.position = Vector2(vp_size.x + 12.0, vp_size.y * 0.5)
			p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
			p.emission_rect_extents = Vector2(6.0, vp_size.y * 0.55)
			p.amount = 85
			p.lifetime = 1.15
			p.direction = Vector2(-1.0, 0.16)
			p.spread = 10.0
			p.gravity = Vector2(-120.0, 20.0)
			p.initial_velocity_min = 260.0
			p.initial_velocity_max = 400.0
			p.scale_amount_min = 1.5
			p.scale_amount_max = 3.5
			p.color = Color(0.90, 0.76, 0.48, 0.78)

		GameState.Weather.SNOW:
			# Crisp gently drifting pixel snow flakes
			p.position = Vector2(vp_size.x * 0.5, -10.0)
			p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
			p.emission_rect_extents = Vector2(vp_size.x * 0.65, 4.0)
			p.amount = 72
			p.lifetime = 2.8
			p.direction = Vector2(-0.22, 1.0)
			p.spread = 20.0
			p.gravity = Vector2(-10.0, 32.0)
			p.initial_velocity_min = 32.0
			p.initial_velocity_max = 68.0
			p.scale_amount_min = 1.5
			p.scale_amount_max = 3.0
			p.color = Color(0.86, 0.96, 1.0, 0.85)

	_shape_motes(p, {GameState.Weather.SNOW:"ice",GameState.Weather.RAIN:"water",GameState.Weather.SUN:"fire"}.get(weather,"ground"))
	_weather_layer.add_child(p)
	p.emitting = true
	_weather_particles = p


func _process(delta: float) -> void:
	if not _pause_reasons.is_empty() or (is_inside_tree() and get_tree() != null and get_tree().paused):
		return
	var unscaled_dt: float = delta / maxf(0.05, Engine.time_scale)
	if is_instance_valid(camera_juice) and camera_juice.is_hit_stop_active():
		queue_redraw()
		return

	if _battle_bag_med_cd > 0.0:
		_battle_bag_med_cd = maxf(0.0, _battle_bag_med_cd - unscaled_dt)
	if is_enemy_stunned_for_catch:
		stun_to_catch_timer = maxf(0.0, stun_to_catch_timer - unscaled_dt)
		if is_instance_valid(_catch_btn):
			_catch_btn.tooltip_text = "STUN-CATCH! [T] Throw Pokeball (100%% • %.1fs)" % stun_to_catch_timer
			_catch_btn.add_theme_stylebox_override("normal", _make_quick_belt_style(Color("#261B12"), Color("#F4A236"), 34, 13))
		if stun_to_catch_timer <= 0.0:
			is_enemy_stunned_for_catch = false
			if is_instance_valid(_catch_btn):
				_catch_btn.tooltip_text = "[T] Throw Pokeball • [V] Cycle Ball"
				_catch_btn.add_theme_stylebox_override("normal", _make_quick_belt_style(Color("#1A1B20"), Color("#8C6239"), 34, 13))
				_catch_btn.disabled = true
			if _wild_ko_post_stun_pending and not _capture_throw_in_progress and _battle_exit_outcome != "catch":
				_wild_ko_post_stun_pending = false
				if is_instance_valid(enemy_animator):
					enemy_animator.play_faint()
				if AudioManager != null:
					AudioManager.play_sfx("pkmn_faint", 0.0, -1.0, "SFX_BATTLE")
				_run_victory_celebration_sequence(_pending_wild_ko_exp_res, _pending_wild_ko_msg, _pending_wild_ko_header, 0.85)
	if _victory_continue_lock_timer > 0.0:
		_victory_continue_lock_timer = maxf(0.0, _victory_continue_lock_timer - unscaled_dt)
		if _victory_continue_lock_timer <= 0.0 and is_instance_valid(_victory_continue_btn) and _victory_panel != null and _victory_panel.visible:
			_victory_continue_btn.disabled = false
			_victory_continue_btn.text = "CONTINUE ▼ [E]"
			_victory_continue_btn.call_deferred("grab_focus")
	_refresh_ball_quick_throw_slot()
	_refresh_quick_heal_slot()

	_anim_time += delta
	if _aura_reader_timer > 0.0:
		_aura_reader_timer = maxf(0.0, _aura_reader_timer - delta)
	if _temporal_ripple_timer > 0.0:
		_temporal_ripple_timer = maxf(0.0, _temporal_ripple_timer - delta)
	if _primal_shockwave_t >= 0.0:
		_primal_shockwave_t += delta
		if _primal_shockwave_t >= 0.60:
			_primal_shockwave_t = -1.0
	if _boss_shield_shockwave_t >= 0.0:
		_boss_shield_shockwave_t += delta
		if _boss_shield_shockwave_t >= 0.65:
			_boss_shield_shockwave_t = -1.0

	if _primal_freeze_timer > 0.0:
		_primal_freeze_timer = maxf(0.0, _primal_freeze_timer - delta)
		queue_redraw()
		if is_instance_valid(_hud_plates_canvas):
			_hud_plates_canvas.queue_redraw()
		return

	if is_instance_valid(player_animator) and player_battler != null:
		player_animator.set_hp_ratio(float(player_battler.hp) / float(maxi(1, player_battler.max_hp)))
		player_animator.set_primal_awakened(player_battler.is_primal_awakened)
		player_animator.set_status(ArenaBattler.status_to_string(player_battler.status))
		player_animator.visible = player_battler.hp > 0 or player_animator.is_fainted
	if is_instance_valid(enemy_animator) and enemy_battler != null:
		enemy_animator.set_hp_ratio(float(enemy_battler.hp) / float(maxi(1, enemy_battler.max_hp)))
		enemy_animator.set_stunned(is_enemy_stunned_for_catch)
		enemy_animator.set_status(ArenaBattler.status_to_string(enemy_battler.status))
		enemy_animator.visible = enemy_battler.hp > 0 or is_enemy_stunned_for_catch or enemy_animator.is_fainted

	# Snappy TRANS_CUBIC eased warm-white HP lag trails (instant snap upward on heal, cubic ease-out drain on damage!)
	if player_battler != null:
		var p_hp_i := player_battler.hp
		if _last_player_hp_target != p_hp_i:
			_last_player_hp_target = p_hp_i
			if float(p_hp_i) < _player_hp_trail:
				if is_instance_valid(_player_hp_trail_tween):
					_player_hp_trail_tween.kill()
				if is_inside_tree():
					_player_hp_trail_tween = create_tween()
					_player_hp_trail_tween.tween_property(self, "_player_hp_trail", float(p_hp_i), 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			else:
				if is_instance_valid(_player_hp_trail_tween):
					_player_hp_trail_tween.kill()
				_player_hp_trail = float(p_hp_i)
		elif not is_instance_valid(_player_hp_trail_tween) or not _player_hp_trail_tween.is_running():
			_player_hp_trail = float(p_hp_i)
	if enemy_battler != null:
		var e_hp_i := enemy_battler.hp
		if _last_enemy_hp_target != e_hp_i:
			_last_enemy_hp_target = e_hp_i
			if float(e_hp_i) < _enemy_hp_trail:
				if is_instance_valid(_enemy_hp_trail_tween):
					_enemy_hp_trail_tween.kill()
				if is_inside_tree():
					_enemy_hp_trail_tween = create_tween()
					_enemy_hp_trail_tween.tween_property(self, "_enemy_hp_trail", float(e_hp_i), 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			else:
				if is_instance_valid(_enemy_hp_trail_tween):
					_enemy_hp_trail_tween.kill()
				_enemy_hp_trail = float(e_hp_i)
		elif not is_instance_valid(_enemy_hp_trail_tween) or not _enemy_hp_trail_tween.is_running():
			_enemy_hp_trail = float(e_hp_i)

	if _switch_pause_timer > 0.0 and not _trainer_opening:
		_switch_pause_timer = maxf(0.0, _switch_pause_timer - unscaled_dt)
		if _switch_pause_timer <= 0.0:
			_clear_switch_pause()

	if _guard_flash_timer > 0.0:
		_guard_flash_timer = maxf(0.0, _guard_flash_timer - delta)
		if is_instance_valid(_guard_radial_overlay):
			_guard_radial_overlay.queue_redraw()
	if _dodge_flash_timer > 0.0:
		_dodge_flash_timer = maxf(0.0, _dodge_flash_timer - delta)
		if is_instance_valid(_dodge_radial_overlay):
			_dodge_radial_overlay.queue_redraw()

	var combat_hitstop_frozen := is_instance_valid(combat_juice) and combat_juice.is_hitstop_active()
	if not _battle_over and not is_turn_based_mode() and not is_switch_pause_active() and not _faint_transition_in_progress and not _awaiting_faint_switch and not combat_hitstop_frozen and is_instance_valid(pb_engine) and pb_engine.battle_active:
		# Read WASD / Arrow Keys & Left-Click floor steering in BOTH Manual AND Auto (seamless Assist-Steer!)
		var manual_inp := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if manual_inp.length_squared() < 0.01 and _drag_active:
			manual_inp = _compute_mouse_steer_vector()
		pb_engine.step(delta, manual_inp)
		if is_instance_valid(triple_boss_controller) and triple_boss_controller.is_active():
			triple_boss_controller.tick(delta, false)
			if _boss_fight_timer_running:
				boss_fight_elapsed_sec += delta
		if is_roamer_battle:
			_tick_roamer_escape(delta)
		_refresh_pb_control_buttons()

	if is_instance_valid(boss_head_hud) and is_instance_valid(triple_boss_controller) and triple_boss_controller.is_active():
		if is_turn_based_mode() and _boss_fight_timer_running and not _battle_over:
			boss_fight_elapsed_sec += delta
		var ef_tb := pb_engine.get_targeted_enemy_fighter() if is_instance_valid(pb_engine) else null
		if is_instance_valid(ef_tb) and is_instance_valid(hd2d_stage):
			var boss_scr := hd2d_stage.project_fighter_screen_pos(ef_tb.arena_pos_xz, 1.40)
			boss_head_hud.set_boss_screen_anchor(boss_scr, not _battle_over)
			if triple_boss_controller.is_apex_overdrive and is_instance_valid(ef_tb.billboard) and is_instance_valid(ef_tb.billboard.sprite):
				var pulse_ov := 0.5 + 0.5 * sin(_anim_time * 9.0)
				ef_tb.billboard.sprite.modulate = Color(1.0, 0.72 + 0.18 * pulse_ov, 0.55 + 0.15 * pulse_ov, 1.0)
		if is_instance_valid(_top_right_util_bar):
			var selecting_party := is_turn_based_mode() and classic_turn_controller.menu_state == ClassicTurnBattleControllerScript.MenuState.PARTY
			var want_tb_top := 49 if selecting_party else (146 if is_turn_based_mode() else 148)
			if int(_top_right_util_bar.offset_top) != want_tb_top:
				_top_right_util_bar.offset_top = want_tb_top
				_top_right_util_bar.offset_bottom = want_tb_top + 14
				if is_instance_valid(_settings_dropdown):
					var dd_top := maxi(4, want_tb_top - 106)
					_settings_dropdown.offset_top = dd_top
					_settings_dropdown.offset_bottom = dd_top + 104

	# Tick PB Ranked per-side move banners, trainer callouts, pop-in combat numbers, K.O.! stamps, and speedlines
	if is_instance_valid(pb_engine):
		for f_hp in pb_engine.get_all_fighters():
			if is_instance_valid(f_hp) and is_instance_valid(f_hp.battler):
				var fid := f_hp.get_instance_id()
				var cur_h := f_hp.battler.hp
				var cur_ident := "%s#%d#%d" % [f_hp.battler.species_id, f_hp.battler.party_index, f_hp.roster_index]
				var same_mon := _last_fighter_identity_snapshot.has(fid) and str(_last_fighter_identity_snapshot[fid]) == cur_ident
				if same_mon and _last_fighter_hp_snapshot.has(fid):
					var prev_h := int(_last_fighter_hp_snapshot[fid])
					if cur_h > prev_h and prev_h > 0:
						_spawn_floating_popup(f_hp.arena_pos_xz, "+%d" % (cur_h - prev_h), Color(0.28, 0.98, 0.48), 11, 1.82, "heal")
				_last_fighter_hp_snapshot[fid] = cur_h
				_last_fighter_identity_snapshot[fid] = cur_ident
	for bi in range(2):
		if not _move_banners[bi].is_empty():
			_move_banners[bi]["life"] = float(_move_banners[bi].get("life", 0.0)) - delta
			if float(_move_banners[bi]["life"]) <= 0.0:
				_move_banners[bi] = {}
		if not _trainer_callouts[bi].is_empty():
			_trainer_callouts[bi]["life"] = float(_trainer_callouts[bi].get("life", 0.0)) - delta
			if float(_trainer_callouts[bi]["life"]) <= 0.0:
				_trainer_callouts[bi] = {}
		if _trainer_callout_cooldowns[bi] > 0.0:
			_trainer_callout_cooldowns[bi] = maxf(0.0, _trainer_callout_cooldowns[bi] - delta)
	for pi in range(_floating_popups.size() - 1, -1, -1):
		var pop := _floating_popups[pi]
		pop["life"] = float(pop["life"]) - delta
		var rise_spd: float = 16.0 if str(pop.get("style", "damage")) == "effectiveness" else 22.0
		pop["pos"] = (pop["pos"] as Vector2) + Vector2(0.0, -rise_spd * delta)
		if float(pop["life"]) <= 0.0:
			_floating_popups.remove_at(pi)
	for ki in range(_ko_stamps.size() - 1, -1, -1):
		var ks := _ko_stamps[ki]
		ks["life"] = float(ks["life"]) - delta
		if float(ks["life"]) <= 0.0:
			_ko_stamps.remove_at(ki)
	if not _stat_stage_flash_timers.is_empty():
		var expired_flashes: Array[String] = []
		for fk in _stat_stage_flash_timers.keys():
			var fl := float(_stat_stage_flash_timers[fk]) - delta
			if fl <= 0.0:
				expired_flashes.append(str(fk))
			else:
				_stat_stage_flash_timers[fk] = fl
		for fk in expired_flashes:
			_stat_stage_flash_timers.erase(fk)
	_sync_top_right_util_bar_y()
	if not _battle_over and not is_switch_pause_active() and not _faint_transition_in_progress and not _awaiting_faint_switch:
		_battle_elapsed_sec += delta
	for ri in range(_ball_release_rings.size() - 1, -1, -1):
		var rg := _ball_release_rings[ri]
		rg["life"] = float(rg["life"]) - delta
		if float(rg["life"]) <= 0.0:
			_ball_release_rings.remove_at(ri)
	for bi in range(_ball_release_particles.size() - 1, -1, -1):
		var bp := _ball_release_particles[bi]
		bp["life"] = float(bp["life"]) - delta
		if float(bp["life"]) <= 0.0:
			_ball_release_particles.remove_at(bi)
			continue
		var vel: Vector2 = bp["vel"] as Vector2
		vel.y += float(bp.get("gravity", 58.0)) * delta
		bp["pos"] = (bp["pos"] as Vector2) + vel * delta
		bp["vel"] = vel
	if _speedline_timer > 0.0:
		_speedline_timer = maxf(0.0, _speedline_timer - delta)
	if is_instance_valid(_toast_panel):
		if is_turn_based_mode():
			_toast_panel.visible = false
		elif _toast_fading_out:
			pass
		elif _aura_reader_timer > 0.0:
			_toast_panel.visible = false
		elif _toast_panel.visible:
			_toast_timer -= delta
			if _toast_timer <= 0.0:
				_pop_next_queued_toast()
			elif _toast_timer < 0.40:
				_toast_panel.modulate.a = clampf(_toast_timer / 0.40, 0.0, 1.0)
			else:
				_toast_panel.modulate.a = 1.0
		elif not _toast_queue.is_empty():
			_pop_next_queued_toast()

	if is_instance_valid(_hud_plates_canvas):
		_hud_plates_canvas.queue_redraw()
	queue_redraw()


func _on_battle_controls_preset_changed(_action_name: String = "") -> void:
	_configure_run_button()
	_rebuild_bench_switch_strip()
	_refresh_controls_help_text()
	if is_instance_valid(battle_hud):
		battle_hud.refresh_keybind_badges()


func _unhandled_input(event: InputEvent) -> void:
	if BugReporter != null and BugReporter.is_open():
		return
	if not is_instance_valid(pb_engine):
		return
	# In Classic Turn-Based Mode, let ClassicTurnBattleController cleanly own all combat inputs,
	# while keeping safe non-combat utility hotkeys ([F] Field, [H/F1] Controls, [I] Summary, [F2] Camera, [F11] Fullscreen) responsive!
	if is_turn_based_mode() and not _battle_over:
		if not is_battle_paused():
			if event is InputEventKey:
				var tk := event as InputEventKey
				if tk.pressed and not tk.echo:
					if tk.keycode == KEY_F1 or tk.keycode == KEY_H:
						toggle_battle_controls_help()
						get_viewport().set_input_as_handled()
					elif tk.keycode == KEY_I:
						open_battle_summary(_active_party_idx)
						get_viewport().set_input_as_handled()
					elif tk.keycode == KEY_F and is_instance_valid(battle_hud) and not battle_hud._active_field_id.is_empty():
						battle_hud.toggle_field_rules_drawer()
						get_viewport().set_input_as_handled()
					elif tk.keycode == KEY_F2 and TrainerSettings != null:
						TrainerSettings.toggle_battle_camera_mode(false)
						_refresh_pb_control_buttons()
						get_viewport().set_input_as_handled()
					elif tk.keycode == KEY_F11:
						_toggle_fullscreen_mode()
						get_viewport().set_input_as_handled()
			elif event is InputEventMouseButton:
				var tmb := event as InputEventMouseButton
				if tmb.button_index == MOUSE_BUTTON_LEFT and tmb.pressed and pb_engine.is_multi_enemy_format() and not classic_turn_controller.is_executing_turn:
					var tmpos := get_local_mouse_position()
					var picked_e_slot := -1
					if pb_engine.is_doubles() and tmpos.x >= 234.0 and tmpos.x <= 380.0:
						if tmpos.y >= 3.0 and tmpos.y <= 20.5:
							picked_e_slot = 0
						elif tmpos.y >= 21.0 and tmpos.y <= 40.0:
							picked_e_slot = 1
					elif pb_engine.is_story_trio_boss() and tmpos.x >= 224.0 and tmpos.x <= 380.0:
						if tmpos.y >= 11.0 and tmpos.y < 20.5:
							picked_e_slot = 0
						elif tmpos.y >= 20.5 and tmpos.y < 29.5:
							picked_e_slot = 1
						elif tmpos.y >= 29.5 and tmpos.y <= 41.0:
							picked_e_slot = 2
					elif tmpos.y >= 42.0 and tmpos.y <= 170.0 and _try_click_arena_enemy(tmpos):
						picked_e_slot = pb_engine.targeted_enemy_slot
					if picked_e_slot >= 0 and classic_turn_controller.select_target_enemy_slot(picked_e_slot):
						get_viewport().set_input_as_handled()
			elif event is InputEventJoypadButton:
				var tjb := event as InputEventJoypadButton
				if tjb.pressed:
					if tjb.button_index == JOY_BUTTON_BACK:
						open_battle_summary(_active_party_idx)
						get_viewport().set_input_as_handled()
					elif tjb.button_index == JOY_BUTTON_LEFT_STICK and is_instance_valid(battle_hud) and not battle_hud._active_field_id.is_empty():
						battle_hud.toggle_field_rules_drawer()
						get_viewport().set_input_as_handled()
		return

	# Allow Throw Ball action ([T] in Standard / [H] in RH JKLI), [N], or Gamepad [D-UP] even during Stun-Catch window!
	if not _battle_over and not is_battle_paused() and _run_shortcut_pressed(event):
		_on_flee_util_btn_pressed()
		get_viewport().set_input_as_handled()
		return
	if is_switch_pause_active():
		return
	var throw_act_hit := (InputMap.has_action("throw_ball") and event.is_action_pressed("throw_ball"))
	if throw_act_hit:
		if (not _battle_over) or (is_enemy_stunned_for_catch and stun_to_catch_timer > 0.0):
			_flash_dock_button(_catch_btn, Color("#FFE28A"))
			_on_catch_orb_pressed()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey:
		var ck := event as InputEventKey
		var t_claimed := TrainerSettings != null and TrainerSettings.is_keycode_bound_to_battle_action(ck.keycode, "throw_ball")
		if ck.pressed and not ck.echo and not ck.shift_pressed and not t_claimed and (ck.keycode == KEY_T or ck.keycode == KEY_N):
			if (not _battle_over) or (is_enemy_stunned_for_catch and stun_to_catch_timer > 0.0):
				_flash_dock_button(_catch_btn, Color("#FFE28A"))
				_on_catch_orb_pressed()
				get_viewport().set_input_as_handled()
				return
	elif event is InputEventJoypadButton:
		var cjb := event as InputEventJoypadButton
		if cjb.pressed and cjb.button_index == JOY_BUTTON_DPAD_UP:
			if (not _battle_over) or (is_enemy_stunned_for_catch and stun_to_catch_timer > 0.0):
				var can_c := CaptureSystem.can_throw_orb(_battle_context)
				if bool(can_c.get("allowed", false)):
					_on_catch_orb_pressed()
					get_viewport().set_input_as_handled()
					return

	if _battle_over:
		if event is InputEventKey:
			var vk := event as InputEventKey
			if vk.pressed and not vk.echo:
				if is_enemy_stunned_for_catch and stun_to_catch_timer > 0.0 and vk.keycode == KEY_ESCAPE:
					stun_to_catch_timer = 0.0
					get_viewport().set_input_as_handled()
					return
				if _victory_panel != null and _victory_panel.visible and not is_instance_valid(active_level_up_ui) and not is_instance_valid(active_paleodex_entry_ui):
					if vk.keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
						get_viewport().set_input_as_handled()
						if _victory_continue_lock_timer <= 0.0 and is_instance_valid(_victory_continue_btn) and not _victory_continue_btn.disabled:
							if AudioManager != null:
								AudioManager.play_dialog_advance_sfx()
							_finish_and_exit_battle(_battle_exit_outcome)
						return
		elif event.is_action_pressed("ui_accept") and _victory_panel != null and _victory_panel.visible and not is_instance_valid(active_level_up_ui) and not is_instance_valid(active_paleodex_entry_ui):
			get_viewport().set_input_as_handled()
			if _victory_continue_lock_timer <= 0.0 and is_instance_valid(_victory_continue_btn) and not _victory_continue_btn.disabled:
				if AudioManager != null:
					AudioManager.play_dialog_advance_sfx()
				_finish_and_exit_battle(_battle_exit_outcome)
			return
		return

	if _capture_throw_in_progress or _faint_transition_in_progress or _awaiting_faint_switch:
		return

	# Mouse controls:
	#   Right-Click = Balanced Guard/Parry
	#   Middle-Click / Side Mouse Button = Dodge Roll (toward cursor)
	#   Left-Click Enemy / 2v2 HP Plaques = Focus/Target Lock
	#   Hold Left-Click on Arena Floor = Smooth Walk Toward Cursor (works in Manual & Auto Assist-Steer!)
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if pb_engine.trigger_guard(true):
				_flash_dock_button(_guard_btn, Color("#F4A236"))
				get_viewport().set_input_as_handled()
				_refresh_pb_control_buttons()
				return
		elif mb.button_index in [MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2] and mb.pressed:
			var m_dodge_dir := _compute_mouse_steer_vector()
			if pb_engine.trigger_dodge(true, m_dodge_dir):
				_flash_dock_button(_dodge_btn, Color("#4CE6FF"))
				get_viewport().set_input_as_handled()
				_refresh_pb_control_buttons()
				return
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var mpos := get_local_mouse_position()
				if pb_engine.is_doubles() and _try_click_doubles_plaque(mpos):
					get_viewport().set_input_as_handled()
					return
				if pb_engine.is_story_trio_boss() and _try_click_trio_boss_triad(mpos):
					get_viewport().set_input_as_handled()
					return
				if pb_engine.is_multi_enemy_format() and _try_click_arena_enemy(mpos):
					get_viewport().set_input_as_handled()
					return
				if mpos.y >= 42.0 and mpos.y <= 197.0:
					_drag_active = true
					_drag_origin = mpos
					_drag_move_vec = _compute_mouse_steer_vector()
			else:
				_drag_active = false
				_drag_move_vec = Vector2.ZERO
	elif event is InputEventMouseMotion and _drag_active:
		_drag_move_vec = _compute_mouse_steer_vector()

	# Gamepad Battle Controls (zero collisions with Y/X/A/RT Moves 1-4):
	#   LT = Guard | B = Dodge | LB = Switch/2v2 Focus | RB = Target Lock
	#   D-UP = Quick-Throw Ball | D-LEFT/RIGHT = Cycle Ball | D-DOWN = Paused Bag
	#   BACK = Paused Creature Summary | L3 = Field Rules | START = AUTO/MAN | R3 = Primal
	if event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if jm.axis == JOY_AXIS_TRIGGER_LEFT and jm.axis_value >= 0.55:
			if pb_engine.trigger_guard(true):
				get_viewport().set_input_as_handled()
				_refresh_pb_control_buttons()
				return
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			if jb.button_index == JOY_BUTTON_BACK:
				open_battle_summary(_active_party_idx)
				get_viewport().set_input_as_handled()
				return
			elif jb.button_index == JOY_BUTTON_DPAD_DOWN:
				open_battle_bag()
				get_viewport().set_input_as_handled()
				return
			elif jb.button_index == JOY_BUTTON_DPAD_RIGHT:
				var can_cr := CaptureSystem.can_throw_orb(_battle_context)
				if bool(can_cr.get("allowed", false)):
					cycle_selected_ball(1)
					get_viewport().set_input_as_handled()
					return
			elif jb.button_index == JOY_BUTTON_DPAD_LEFT:
				var can_cl := CaptureSystem.can_throw_orb(_battle_context)
				if bool(can_cl.get("allowed", false)):
					cycle_selected_ball(-1)
					get_viewport().set_input_as_handled()
					return
			elif jb.button_index == JOY_BUTTON_LEFT_STICK:
				if is_instance_valid(battle_hud) and not battle_hud._active_field_id.is_empty():
					battle_hud.toggle_field_rules_drawer()
					get_viewport().set_input_as_handled()
					return
			elif pb_engine.is_multi_enemy_format():
				if jb.button_index == JOY_BUTTON_LEFT_SHOULDER and pb_engine.is_doubles():
					pb_engine.swap_player_focus()
					get_viewport().set_input_as_handled()
					return
				elif jb.button_index == JOY_BUTTON_RIGHT_SHOULDER:
					pb_engine.cycle_enemy_target()
					get_viewport().set_input_as_handled()
					return

	if InputMap.has_action("battle_toggle_auto") and event.is_action_pressed("battle_toggle_auto"):
		_toggle_battle_auto_manual()
		get_viewport().set_input_as_handled()
		return
	if InputMap.has_action("battle_switch") and event.is_action_pressed("battle_switch") and pb_engine.is_doubles():
		pb_engine.swap_player_focus()
		if AudioManager != null:
			AudioManager.play_sfx("ui_cursor", 0.03, -3.5)
		get_viewport().set_input_as_handled()
		return
	if InputMap.has_action("guard") and event.is_action_pressed("guard"):
		if pb_engine.trigger_guard(true):
			_flash_dock_button(_guard_btn, Color("#F4A236"))
			get_viewport().set_input_as_handled()
			_refresh_pb_control_buttons()
			return
	if InputMap.has_action("dodge") and event.is_action_pressed("dodge"):
		var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if pb_engine.trigger_dodge(true, dir):
			_flash_dock_button(_dodge_btn, Color("#4CE6FF"))
			get_viewport().set_input_as_handled()
			_refresh_pb_control_buttons()
			return
	for b_slot_i in range(3):
		var b_act := "bench_%d" % (b_slot_i + 1)
		if InputMap.has_action(b_act) and event.is_action_pressed(b_act):
			if _trigger_bench_shortcut(b_slot_i):
				get_viewport().set_input_as_handled()
				return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			var claimed_by_preset := TrainerSettings != null and TrainerSettings.is_keycode_bound_to_battle_action(k.keycode)
			if k.keycode == KEY_F1 or (k.keycode == KEY_H and not claimed_by_preset):
				toggle_battle_controls_help()
				get_viewport().set_input_as_handled()
				return
			elif k.keycode == KEY_I and not claimed_by_preset:
				open_battle_summary(_active_party_idx)
				get_viewport().set_input_as_handled()
				return
			elif k.keycode == KEY_B and not claimed_by_preset:
				open_battle_bag()
				get_viewport().set_input_as_handled()
				return
			elif k.keycode == KEY_5 or k.keycode == KEY_KP_5 or (k.keycode == KEY_U and not claimed_by_preset):
				if k.shift_pressed:
					cycle_quick_heal_item(1)
				else:
					use_quick_heal_item()
				get_viewport().set_input_as_handled()
				return
			elif k.keycode == KEY_P and not claimed_by_preset:
				open_battle_party()
				get_viewport().set_input_as_handled()
				return
			elif (k.keycode == KEY_V or k.keycode == KEY_Y) and not claimed_by_preset:
				var catch_ok_v := CaptureSystem.can_throw_orb(_battle_context)
				if bool(catch_ok_v.get("allowed", false)):
					cycle_selected_ball(1)
					get_viewport().set_input_as_handled()
					return
			if k.keycode == KEY_M and not claimed_by_preset:
				_toggle_battle_auto_manual()
				get_viewport().set_input_as_handled()
			elif k.keycode == KEY_SPACE and not claimed_by_preset:
				# PB Ranked iconic [SPACE] Dodge Roll in direction of steering!
				var sp_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
				if pb_engine.trigger_dodge(true, sp_dir):
					_flash_dock_button(_dodge_btn, Color("#4CE6FF"))
					get_viewport().set_input_as_handled()
					_refresh_pb_control_buttons()
			elif (k.keycode == KEY_SHIFT or k.keycode == KEY_G) and not claimed_by_preset:
				# PB Ranked [SHIFT / G] Guard & Perfect Parry!
				if pb_engine.trigger_guard(true):
					_flash_dock_button(_guard_btn, Color("#F4A236"))
					get_viewport().set_input_as_handled()
					_refresh_pb_control_buttons()
			elif k.keycode in [KEY_Z, KEY_X, KEY_C] and not claimed_by_preset:
				# PB Ranked instant direct Bench Switch shortcuts: Z = Bench #1, X = Bench #2, C = Bench #3!
				var b_idx := 0 if k.keycode == KEY_Z else (1 if k.keycode == KEY_X else 2)
				if _trigger_bench_shortcut(b_idx):
					get_viewport().set_input_as_handled()
			elif k.keycode == KEY_TAB and is_instance_valid(triple_boss_controller) and triple_boss_controller.is_active():
				triple_boss_controller.cycle_target_head(1)
				if AudioManager != null:
					AudioManager.play_sfx("ui_cursor", 0.03, -3.0)
				get_viewport().set_input_as_handled()
			elif k.keycode == KEY_TAB and pb_engine.is_doubles():
				pb_engine.swap_player_focus()
				if AudioManager != null:
					AudioManager.play_sfx("ui_cursor", 0.03, -3.5)
				get_viewport().set_input_as_handled()
			elif k.keycode == KEY_Q and not claimed_by_preset and pb_engine.is_multi_enemy_format():
				pb_engine.cycle_enemy_target()
				get_viewport().set_input_as_handled()
			elif k.keycode == KEY_E and not claimed_by_preset and pb_engine.is_multi_enemy_format():
				pb_engine.cycle_enemy_target()
				get_viewport().set_input_as_handled()
			elif k.keycode == KEY_Q and not claimed_by_preset and pb_engine.control_mode == PBRankedArenaEngine.ControlMode.MANUAL:
				# Ergonomic 1v1 Manual Left-Hand Dodge right beside WASD!
				var q_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
				if pb_engine.trigger_dodge(true, q_dir):
					_flash_dock_button(_dodge_btn, Color("#4CE6FF"))
					get_viewport().set_input_as_handled()
					_refresh_pb_control_buttons()
			elif k.keycode == KEY_E and not claimed_by_preset and pb_engine.control_mode == PBRankedArenaEngine.ControlMode.MANUAL:
				# Ergonomic 1v1 Manual Left-Hand Guard/Parry right beside WASD!
				if pb_engine.trigger_guard(true):
					_flash_dock_button(_guard_btn, Color("#F4A236"))
					get_viewport().set_input_as_handled()
					_refresh_pb_control_buttons()
			elif k.keycode == KEY_F2:
				if TrainerSettings != null:
					TrainerSettings.toggle_battle_camera_mode(false)
					_refresh_pb_control_buttons()
				get_viewport().set_input_as_handled()
			elif k.keycode == KEY_F11:
				_toggle_fullscreen_mode()
				get_viewport().set_input_as_handled()


func _try_click_doubles_plaque(pos: Vector2) -> bool:
	# Left stacked broadcast player HP plates: slot_0 (y=3..20), slot_1 (y=22..39)
	if pos.x >= 4.0 and pos.x <= 150.0:
		if pos.y >= 3.0 and pos.y <= 20.5:
			pb_engine.swap_player_focus(0)
			return true
		if pos.y >= 21.0 and pos.y <= 40.0:
			pb_engine.swap_player_focus(1)
			return true
	# Right stacked broadcast enemy HP plates: slot_0 (y=3..20), slot_1 (y=22..39)
	if pos.x >= 234.0 and pos.x <= 380.0:
		if pos.y >= 3.0 and pos.y <= 20.5:
			pb_engine.cycle_enemy_target(0)
			return true
		if pos.y >= 21.0 and pos.y <= 40.0:
			pb_engine.cycle_enemy_target(1)
			return true
	return false


func _try_click_trio_boss_triad(pos: Vector2) -> bool:
	# Top-right 3-segment Story Trio Boss Triad Bar: rows at y=11..20, 20..29, 29..40
	if pos.x >= 224.0 and pos.x <= 380.0:
		if pos.y >= 11.0 and pos.y < 20.5:
			pb_engine.cycle_enemy_target(0)
			return true
		if pos.y >= 20.5 and pos.y < 29.5:
			pb_engine.cycle_enemy_target(1)
			return true
		if pos.y >= 29.5 and pos.y <= 41.0:
			pb_engine.cycle_enemy_target(2)
			return true
	return false


func _try_click_arena_enemy(pos: Vector2) -> bool:
	if not is_instance_valid(hd2d_stage) or not is_instance_valid(pb_engine):
		return false
	if pos.y < 42.0 or pos.y > 212.0:
		return false
	var best_slot: int = -1
	var best_d: float = 24.0
	for si in range(pb_engine.enemy_fighters.size()):
		var ef := pb_engine.enemy_fighters[si]
		if not is_instance_valid(ef) or not ef.is_alive():
			continue
		var scr: Vector2
		if ef.is_unified_trio_part:
			var twp := ef.get_target_focus_world_pos()
			scr = hd2d_stage.project_fighter_screen_pos(Vector2(twp.x, twp.z), twp.y)
		else:
			scr = hd2d_stage.project_fighter_screen_pos(ef.arena_pos_xz, 0.95)
		var d := pos.distance_to(scr)
		if d < best_d:
			best_d = d
			best_slot = si
	if best_slot >= 0:
		pb_engine.cycle_enemy_target(best_slot)
		return true
	return false


func _on_pb_engine_log_event(msg: String) -> void:
	# Replace generic centered "<Mon> used <Move>!" toast with Trainer Callout + Angled Move Banner!
	if msg.contains(" used "):
		return
	_set_log(msg)


func _on_player_move_feedback(mv: MoveVFXData) -> void:
	if is_switch_pause_active() or _battle_over or mv == null or not is_instance_valid(pb_engine):
		return
	var res := pb_engine.request_player_move(mv)
	if not bool(res.get("ok", false)):
		var rsn := str(res.get("reason", ""))
		if rsn == "out_of_reach":
			_set_log("%s is out of %s reach!" % [mv.display_name, ArenaBattler.get_move_reach_band(mv)])
	elif bool(res.get("queued", false)):
		if str(res.get("reason", "")) == "closing_to_reach":
			_set_log("Closing in for %s!" % mv.display_name)
		else:
			_set_log("Queued %s!" % mv.display_name)
	if is_instance_valid(battle_hud):
		battle_hud.refresh_move_buttons()
	if is_instance_valid(battle_tutorial_controller) and bool(res.get("ok", false)):
		battle_tutorial_controller.notify_player_move_used()


func _compute_mouse_steer_vector() -> Vector2:
	if not is_instance_valid(pb_engine):
		return Vector2.ZERO
	var pf := pb_engine.get_focused_player_fighter()
	if not is_instance_valid(pf):
		return Vector2.ZERO
	var mpos := get_local_mouse_position()
	var origin_scr := _drag_origin
	if is_instance_valid(hd2d_stage):
		origin_scr = hd2d_stage.project_fighter_screen_pos(pf.arena_pos_xz, 0.55)
	var delta_v := mpos - origin_scr
	if delta_v.length() <= 6.0:
		return Vector2.ZERO
	return (delta_v / 32.0).limit_length(1.0)


func _on_pb_move_launched(is_player: bool, move_data: MoveVFXData, attack_kind: String, _origin_xz: Vector2, _dir_xz: Vector2, target_xz_override: Vector2 = Vector2.INF, caster_override: ArenaBattler = null, target_override: ArenaBattler = null) -> void:
	var launch_caster: ArenaBattler = caster_override if is_instance_valid(caster_override) else (player_battler if is_player else enemy_battler)
	var launch_target: ArenaBattler = target_override if is_instance_valid(target_override) else (enemy_battler if is_player else player_battler)
	var eff_elem: String = launch_caster.get_effective_move_type(move_data) if (is_instance_valid(launch_caster) and move_data != null) else (move_data.element_type if move_data != null else "Normal")
	var rim_col: Color = _hud_type_color(eff_elem) if move_data != null else (Color("#00E5FF") if is_player else Color("#FFB020"))
	# 1. PB Ranked Sleek Angled Move Banner sliding smoothly beneath that side's Top Broadcast Header!
	var side_i: int = 0 if is_player else 1
	var mv_label := move_data.display_name if move_data != null else "ATTACK"
	var cat_tag := "PHYS"
	if move_data != null:
		match move_data.category:
			MoveVFXData.Category.SPECIAL:
				cat_tag = "SPEC"
			MoveVFXData.Category.STATUS:
				cat_tag = "STAT"
			_:
				cat_tag = "PHYS"
	_move_banners[side_i] = {
		"text": mv_label.to_upper() + "!",
		"type": eff_elem.to_upper() if move_data != null else "NORMAL",
		"cat": cat_tag,
		"col": rim_col,
		"life": 1.95,
		"max_life": 1.95,
	}
	# 2. Occasional Sideline Trainer Flavor Command (NEVER repeats the move name already shown in the action banner!)
	_trainer_callout_move_counts[side_i] += 1
	var has_trainer_vis := is_player or (is_instance_valid(hd2d_stage) and is_instance_valid(hd2d_stage.enemy_trainer_bb) and hd2d_stage.enemy_trainer_bb.visible)
	var should_fire_flavor: bool = (
		has_trainer_vis
		and _trainer_callout_cooldowns[side_i] <= 0.0
		and (_trainer_callout_move_counts[side_i] % 3 == 0)
	)
	if should_fire_flavor:
		var flavor_line := _pick_trainer_flavor_callout(is_player)
		_trainer_callouts[side_i] = {
			"text": "\"%s\"" % flavor_line,
			"col": rim_col,
			"life": 1.15,
			"max_life": 1.15,
		}
		_trainer_callout_cooldowns[side_i] = TRAINER_FLAVOR_CALLOUT_COOLDOWN_SEC
	var atk_anim: BattleSpriteAnimator = player_animator if is_player else enemy_animator
	var primary_caster := player_battler if is_player else enemy_battler
	if launch_caster == primary_caster and is_instance_valid(atk_anim) and not atk_anim.is_fainted:
		if attack_kind == "lunge":
			atk_anim.play_physical_attack(atk_anim.global_position + Vector2(atk_anim.facing_sign * 42.0, 0.0))
		else:
			atk_anim.play_special_attack(rim_col)
	var atk_f: BattleFighterNode = null
	if is_instance_valid(pb_engine):
		if is_instance_valid(caster_override):
			var side_arr: Array[BattleFighterNode] = pb_engine.player_fighters if is_player else pb_engine.enemy_fighters
			for cf in side_arr:
				if is_instance_valid(cf) and cf.battler == caster_override:
					atk_f = cf
					break
		if not is_instance_valid(atk_f):
			atk_f = pb_engine.get_focused_player_fighter() if is_player else pb_engine.get_targeted_enemy_fighter()
		if is_instance_valid(atk_f):
			var is_heavy_launch := move_data != null and (move_data.power >= 85 or attack_kind in ["beam", "spread"])
			atk_f.trigger_attack_snap_tween(is_heavy_launch)
	if is_instance_valid(hd2d_stage) and move_data != null:
		# Elemental speed-afterimage trail on priority dashes & explosive melee lunges!
		if (attack_kind == "lunge" and (move_data.priority > 0 or move_data.dash_telegraph_sec > 0.0 or move_data.power >= 90)) and is_instance_valid(atk_f):
			hd2d_stage.spawn_dodge_afterimage_trail(atk_f, -_dir_xz, rim_col.lightened(0.18), 2)
		var tgt_xz := target_xz_override if target_xz_override.is_finite() else (_origin_xz + _dir_xz * 3.0)
		if not target_xz_override.is_finite() and is_instance_valid(pb_engine):
			tgt_xz = pb_engine.enemy_pos if is_player else pb_engine.player_pos
		var sig_caster_b: Node = launch_caster
		var sig_lookup_id := move_data.signature_vfx_id if not move_data.signature_vfx_id.is_empty() else move_data.move_id
		if hd2d_stage.has_cinematic_signature_vfx(move_data.move_id):
			hd2d_stage.play_cinematic_signature_vfx(move_data.move_id, _origin_xz, tgt_xz, _dir_xz, rim_col, eff_elem, is_player, sig_caster_b)
			if move_data.move_id.strip_edges().to_lower() == "sacred_fire_plus" and has_method("trigger_sacred_fire_burn_wave_check"):
				call("trigger_sacred_fire_burn_wave_check", launch_target, tgt_xz)
		elif MesozoicVFXManager.is_legendary_3stage_move(move_data.move_id):
			# Runs asynchronously via coroutine so BattleHUD inputs are NEVER blocked!
			MesozoicVFXManager.play_legendary_signature_vfx(self, hd2d_stage, launch_caster, launch_target, move_data, _origin_xz, tgt_xz, is_player)
		elif MesozoicVFXManager.has_signature_vfx_for_move(sig_lookup_id):
			var sig_entry := MesozoicVFXManager.get_signature_vfx_entry(sig_lookup_id)
			if sig_entry.has("stages"):
				MesozoicVFXManager.play_signature_move_vfx(sig_lookup_id, launch_caster, launch_target, battle_camera)
			else:
				MesozoicVFXManager.play_move_launch_vfx(hd2d_stage, move_data, _origin_xz, tgt_xz, _dir_xz, eff_elem)
		else:
			MesozoicVFXManager.play_move_launch_vfx(hd2d_stage, move_data, _origin_xz, tgt_xz, _dir_xz, eff_elem)
	if AudioManager != null and move_data != null:
		AudioManager.play_battle_move_sfx(eff_elem)
	# In-battle move-triggered Legendary/Mythical form change (Meloetta casting Relic Song: Aria <-> Pirouette)
	if move_data != null:
		if is_instance_valid(launch_caster) and launch_caster.hp > 0:
			var move_form := LegendaryFormManager.check_in_battle_move_transform(launch_caster, move_data.move_id)
			if not move_form.is_empty():
				apply_live_legendary_form_transform(launch_caster, is_player, move_form, true)


func _get_trio_lock_reticle_screen_pos() -> Vector2:
	if not is_instance_valid(pb_engine) or not pb_engine.is_story_trio_boss() or not is_instance_valid(hd2d_stage):
		return Vector2(-999.0, -999.0)
	var tgt := pb_engine.get_targeted_enemy_fighter()
	if not is_instance_valid(tgt) or not tgt.is_alive():
		return Vector2(-999.0, -999.0)
	var wp := tgt.get_target_focus_world_pos()
	return hd2d_stage.project_fighter_screen_pos(Vector2(wp.x, wp.z), wp.y)


func _spawn_floating_popup(world_xz: Vector2, text: String, col: Color, font_sz: int = 10, y_off: float = 1.85, style: String = "damage") -> void:
	var clean_txt := text.strip_edges()
	if clean_txt.is_empty():
		return
	if style == "effectiveness":
		# Deduplicate identical simultaneous effectiveness callouts within 0.25s!
		if _recent_eff_callouts.has(clean_txt) and (_anim_time - float(_recent_eff_callouts[clean_txt])) < EFFECTIVENESS_DEDUP_SEC:
			return
		_recent_eff_callouts[clean_txt] = _anim_time

	var scr := hd2d_stage.project_fighter_screen_pos(world_xz, y_off) if is_instance_valid(hd2d_stage) else Vector2(192.0, 96.0)
	var pos := scr
	var reticle_sp := _get_trio_lock_reticle_screen_pos()

	if style == "effectiveness":
		# Clamp away from Boss HP / Toast band (y >= 64) and bottom dock (y <= 174),
		# also stay clear below the top-right carved-bronze Warden / Superboss portrait card (y >= 95)!
		var min_eff_y := 95.0 if (is_superboss_ace_toast_visible() and pos.x >= 166.0) else 64.0
		pos.x = clampf(pos.x, 60.0, 322.0)
		pos.y = clampf(pos.y, min_eff_y, 166.0)
		# Keep effectiveness callouts clear of the [Q] LOCK reticle over the locked Kaiju head
		if reticle_sp.x > 0.0 and absf(pos.x - reticle_sp.x) < 42.0 and absf(pos.y - reticle_sp.y) < 16.0:
			pos.y = clampf(reticle_sp.y - 20.0, min_eff_y, 166.0)
		for _step in range(8):
			var conflict := false
			for ex in _floating_popups:
				if str(ex.get("style", "")) != "effectiveness":
					continue
				var ep: Vector2 = ex["pos"] as Vector2
				if absf(ep.x - pos.x) < 96.0 and absf(ep.y - pos.y) < (EFFECTIVENESS_STAGGER_Y_LOGICAL - 0.3):
					conflict = true
					break
			if not conflict:
				break
			pos.y += EFFECTIVENESS_STAGGER_Y_LOGICAL
			if pos.y > 170.0:
				pos.y = min_eff_y + float(_step) * EFFECTIVENESS_STAGGER_Y_LOGICAL
	else:
		# Clean deterministic spatial separation for multi-part damage numbers (clear of each other & [Q] LOCK reticle!)
		var jitter := Vector2(randf_range(-5.0, 5.0), randf_range(-2.0, 2.0))
		pos = scr + jitter
		if reticle_sp.x > 0.0 and pos.distance_to(reticle_sp) < 18.0:
			pos += Vector2(-20.0, -6.0)
		for _attempt in range(6):
			var dmg_conflict := false
			for ex in _floating_popups:
				var st := str(ex.get("style", ""))
				if st == "effectiveness":
					continue
				var ep: Vector2 = ex["pos"] as Vector2
				if absf(ep.x - pos.x) < 18.0 and absf(ep.y - pos.y) < 10.5:
					dmg_conflict = true
					break
			if not dmg_conflict:
				break
			var dir_x := -1.0 if (_attempt % 2 == 0) else 1.0
			pos += Vector2(dir_x * 16.0, 7.5 if _attempt >= 2 else -4.0)
		pos.x = clampf(pos.x, 34.0, 350.0)
		pos.y = clampf(pos.y, 62.0, 184.0)

	var dur: float = 1.15 if style == "effectiveness" else 1.02
	_floating_popups.append({
		"pos": pos,
		"text": clean_txt,
		"col": col,
		"size": font_sz,
		"style": style,
		"angle_deg": -5.0 if style == "effectiveness" else 0.0,
		"life": dur,
		"max_life": dur,
	})


func get_floating_popups_snapshot() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in _floating_popups:
		out.append(p.duplicate())
	return out


func _on_pb_attack_landed(attacker_is_player: bool, move_data: MoveVFXData, result: Dictionary, impact_xz: Vector2, was_shielded: bool, attacker_override: ArenaBattler = null, defender_override: ArenaBattler = null, origin_xz: Vector2 = Vector2.INF) -> void:
	var dealt: int = int(result.get("damage", 0))
	if not is_turn_based_mode():
		_remember_hit(attacker_is_player, move_data, dealt, attacker_override, defender_override)
	# Perfect parries already have their own shield animation and HUD callout.
	if bool(result.get("perfect_parry", false)):
		return
	if dealt <= 0 and not was_shielded:
		if bool(result.get("missed", false)):
			_spawn_floating_popup(impact_xz, "MISS", Color("#D6DEEA"), 8, 2.85)
		elif bool(result.get("immune", false)):
			_spawn_floating_popup(impact_xz, "NO EFFECT", Color("#D6DEEA"), 7, 2.85, "effectiveness")
		return
	var atk_battler_hit: ArenaBattler = attacker_override if is_instance_valid(attacker_override) else (player_battler if attacker_is_player else enemy_battler)
	var eff_elem_hit: String = atk_battler_hit.get_effective_move_type(move_data) if (is_instance_valid(atk_battler_hit) and move_data != null) else (move_data.element_type if move_data != null else "Normal")
	var col: Color = MoveDatabase.TYPE_COLORS.get(eff_elem_hit, Color("#FFB020")) as Color
	var is_crit := bool(result.get("crit", false))
	var eff := float(result.get("effectiveness", 1.0))
	var strike_dir := Vector2(1.0 if attacker_is_player else -1.0, 0.0)
	var source_xz := origin_xz if origin_xz.is_finite() else _get_slot_fighter_xz(attacker_is_player)
	if source_xz.distance_squared_to(impact_xz) > 0.01:
		strike_dir = source_xz.direction_to(impact_xz)
	var power := move_data.power if move_data != null else 0
	if is_instance_valid(hd2d_stage):
		var elem_id := eff_elem_hit if move_data != null else ""
		var is_sig_mv: bool = move_data != null and (power >= 85 or move_data.vfx_style == "beam" or MesozoicVFXManager.is_bespoke_signature_vfx(move_data.vfx_id))
		if was_shielded:
			var guard_color := Color("#67E4FF")
			hd2d_stage.spawn_status_choreography("barrier_hex", impact_xz, impact_xz, guard_color)
		else:
			hd2d_stage.spawn_impact_burst(impact_xz, col, 0.92, elem_id, strike_dir, is_crit or eff >= 2.0 or is_sig_mv)
		if dealt > 0 and not was_shielded and move_data != null:
			MesozoicVFXManager.play_move_impact_vfx(hd2d_stage, move_data, impact_xz, strike_dir, is_crit or eff >= 2.0, eff_elem_hit)
		if attacker_is_player and dealt > 0 and is_instance_valid(pb_engine) and pb_engine.is_story_trio_boss():
			hd2d_stage.trigger_trio_boss_hit_flash()
		if dealt > 0 and not was_shielded:
			# Directional hit-intensity scaled BattleCamera punch (light on Quick, crisp directional kick on Crits/Signatures!)
			var is_spread_mv: bool = (ArenaBattler.get_move_attack_kind(move_data) == "spread")
			var shake_int: float = 0.11
			var shake_dur: float = 0.10
			if is_crit or eff >= 2.0 or is_sig_mv:
				shake_int = 0.36 if is_crit else 0.28
				shake_dur = 0.14
			elif power >= 65 or is_spread_mv:
				shake_int = 0.20
				shake_dur = 0.12
			hd2d_stage.add_shake(shake_int, shake_dur, strike_dir)

			# Persistent 15s Arena Impact Scars (cracks, scorch marks, or water splashes) on Heavy / Signature / Crit / Spread!
			if move_data != null and move_data.move_id == "temporal_rift":
				# Primal Rift signature glowing amber floor-fracture VFX + tectonic audio!
				hd2d_stage.stamp_battle_scar(impact_xz, 1.52, Color(1.0, 0.56, 0.14), "scorch")
				hd2d_stage.spawn_impact_burst(impact_xz, Color(1.0, 0.62, 0.16), 1.35, "Dragon", strike_dir, true)
				if AnomalyAudioManager != null:
					AnomalyAudioManager.play_anomaly_sfx("rift_fracture", AnomalyVariantDB.VARIANT_PRIMAL_RIFT)
			elif move_data != null and move_data.move_id == "tectonic_belly_flop":
				# Chonk 2.0 999.9 kg Maximum Orb drop: seismic arena crater + heavy camera rumble!
				hd2d_stage.add_shake(0.46, 0.24, Vector2(0.0, 1.0))
				add_camera_shake(8.0, 0.26)
				hd2d_stage.stamp_battle_scar(impact_xz, 1.48, Color("#E8B84B"), HD2DBattleStage.resolve_scar_kind("Rock"))
				hd2d_stage.spawn_impact_burst(impact_xz, Color("#FFF5D6"), 1.32, "Rock", strike_dir, true)
			elif power >= 60 or is_crit or eff >= 2.0 or is_spread_mv or is_sig_mv:
				var scar_kind := HD2DBattleStage.resolve_scar_kind(elem_id)
				var scar_rad := 1.15 if (is_spread_mv or is_sig_mv) else 0.88
				hd2d_stage.stamp_battle_scar(impact_xz, scar_rad, col, scar_kind)

			# Single unified hitstop path lives in _on_pb_fighter_attack_landed -> CombatJuice (zero duplicate timers!)
			if is_crit or eff >= 2.0 or is_sig_mv:
				hd2d_stage.trigger_camera_zoom_beat(0.62 if is_crit else (0.50 if eff >= 2.0 else 0.38), 0.08 if is_crit else 0.06)
				hd2d_stage.trigger_crowd_cheer(1.18 if (is_crit and eff >= 2.0) else 0.96, "crit" if is_crit else "super_effective")
				if TrainerSettings == null or not TrainerSettings.calm_camera:
					_speedline_timer = maxf(_speedline_timer, 0.24)
	var def_battler_hit := defender_override if is_instance_valid(defender_override) else (enemy_battler if attacker_is_player else player_battler)
	var def_anom_var := AnomalyVariantDB.sanitize_variant(def_battler_hit.anomaly_variant) if is_instance_valid(def_battler_hit) else ""
	if was_shielded:
		var guard_lbl := "PROTECTED!" if bool(result.get("blocked_by_protect", false)) else ("GUARDED!" if dealt > 0 else "SHIELDED!")
		if guard_lbl != "PROTECTED!" and def_anom_var == AnomalyVariantDB.VARIANT_ARMORED:
			guard_lbl = "ARMOR GUARD!"
		_spawn_floating_popup(impact_xz, guard_lbl, Color(0.76, 0.88, 1.0) if def_anom_var == AnomalyVariantDB.VARIANT_ARMORED else Color(0.32, 0.96, 1.0), 6, 4.15, "effectiveness")
		if def_anom_var == AnomalyVariantDB.VARIANT_ARMORED and AnomalyAudioManager != null:
			AnomalyAudioManager.play_anomaly_sfx("armor_guard", AnomalyVariantDB.VARIANT_ARMORED)
		elif AudioManager != null:
			AudioManager.play_combat_sfx("guard_block")
	if dealt > 0:
		var is_crystal_water_resist := (
			def_anom_var == AnomalyVariantDB.VARIANT_CRYSTAL
			and move_data != null
			and eff_elem_hit.strip_edges().to_lower() == "water"
		)
		if is_crystal_water_resist:
			_last_crystal_water_resist = true
			if is_instance_valid(hd2d_stage):
				hd2d_stage.spawn_impact_burst(impact_xz, Color(0.54, 0.96, 1.0), 1.25, "Ice")
			if AnomalyAudioManager != null:
				AnomalyAudioManager.play_anomaly_sfx("crystal_resist", AnomalyVariantDB.VARIANT_CRYSTAL)
		# Color-coded nearest-neighbor floating damage: Gold for Crits, Amber/Red for Super-Effective, Muted Slate for Resisted, Ivory for Neutral
		var num_col := Color("#FAF6EC")
		if was_shielded:
			num_col = Color(0.42, 0.92, 1.0)
		elif is_crit:
			num_col = Color("#FFD838")
		elif eff >= 2.0:
			num_col = Color("#FF6428")
		elif eff < 0.95 and eff > 0.0:
			num_col = Color("#8E9AB0")
		var dmg_txt := "%d!" % dealt if (is_crit or eff >= 2.0) else "%d" % dealt
		# Stack cleanly above the fighter's Overhead HP Bar (y_off=2.85) with crisp clearance below Effectiveness Banner (y_off=4.15)!
		_spawn_floating_popup(impact_xz, dmg_txt, num_col, 13 if (is_crit or eff >= 2.0) else 11, 2.85, "crit_damage" if (is_crit or eff >= 2.0) else "damage")
		if not was_shielded:
			if is_crystal_water_resist:
				_spawn_floating_popup(impact_xz, "RESISTED!", Color(0.56, 0.98, 1.0), 7, 4.20, "effectiveness")
			elif is_crit:
				_spawn_floating_popup(impact_xz, "CRIT!", Color(1.0, 0.86, 0.20), 7, 4.15, "effectiveness")
				if eff >= 2.0:
					_spawn_floating_popup(impact_xz, "SUPER EFFECTIVE!", Color(1.0, 0.72, 0.18), 6, 4.80, "effectiveness")
			elif eff >= 2.0:
				_spawn_floating_popup(impact_xz, "SUPER EFFECTIVE!", Color(1.0, 0.80, 0.22), 6, 4.15, "effectiveness")
			elif eff < 0.95 and eff > 0.0:
				_spawn_floating_popup(impact_xz, "NOT VERY EFFECTIVE", Color(0.68, 0.78, 0.92), 5, 4.10, "effectiveness")
		if attacker_is_player and not was_shielded and eff >= 2.0:
			trigger_battle_dialogue_mid("on_player_super_effective")
		if attacker_is_player and is_instance_valid(enemy_battler) and enemy_battler.max_hp > 0:
			var e_ratio := float(enemy_battler.hp) / float(enemy_battler.max_hp)
			if e_ratio > 0.0 and e_ratio <= 0.35:
				trigger_battle_dialogue_mid("on_enemy_low_hp")
				if not _superboss_ace_toast_fired and _has_boss_ace_toast_eligible() and (battle_controller == null or battle_controller.enemy_roster_remaining <= 0):
					trigger_boss_ace_toast(false)
			if e_ratio > 0.0 and e_ratio <= 0.50 and (bool(_battle_context.get("enables_phase_shift", false)) or bool(_battle_context.get("is_apex_trial", false))):
				trigger_battle_dialogue_mid("on_phase_shift_50pct")
				if is_instance_valid(pb_engine):
					for ef_r in pb_engine.enemy_fighters:
						if is_instance_valid(ef_r):
							ef_r.set_boss_rage_intensity(0.85)
				CombatJuice.set_rage_intensity(_enemy_sprite, 0.85)
		if is_instance_valid(enemy_battler) and (enemy_battler.primal_charge >= 100.0 or enemy_battler.is_primal_awakened):
			trigger_battle_dialogue_mid("on_enemy_primal_ready")
		var def_anim: BattleSpriteAnimator = enemy_animator if attacker_is_player else player_animator
		var primary_defender := enemy_battler if attacker_is_player else player_battler
		if def_battler_hit == primary_defender and is_instance_valid(def_anim):
			def_anim.play_hit_reaction(is_crit, eff > 1.05)
		if AudioManager != null and not was_shielded:
			if is_crit:
				AudioManager.play_combat_sfx("hit_crit")
			elif eff > 1.05:
				AudioManager.play_combat_sfx("hit_super_effective")
			elif eff < 0.95:
				AudioManager.play_combat_sfx("hit_not_very_effective")
			else:
				AudioManager.play_combat_sfx("hit_normal")


func _on_pb_fighter_attack_landed(attacker: BattleFighterNode, defender: BattleFighterNode, move_data: MoveVFXData, result: Dictionary, impact_xz: Vector2, was_shielded: bool) -> void:
	if is_instance_valid(attacker) and is_instance_valid(defender):
		_on_pb_attack_landed(attacker.is_player(), move_data, result, impact_xz, was_shielded, attacker.battler, defender.battler, attacker.arena_pos_xz)
	var dealt_v := int(result.get("damage", 0))
	if dealt_v > 0 and is_instance_valid(defender):
		var is_crit := bool(result.get("crit", false))
		var eff := float(result.get("effectiveness", 1.0))
		var is_sig := move_data != null and (move_data.power >= 85 or move_data.vfx_style == "beam")
		if is_instance_valid(attacker) and attacker.is_player():
			_record_telemetry_damage(attacker.battler, dealt_v, eff >= 2.0, is_crit, defender.battler != null and defender.battler.hp <= 0)
		var kb_dir := (defender.arena_pos_xz - attacker.arena_pos_xz) if is_instance_valid(attacker) else Vector2(1.0 if not defender.is_player() else -1.0, 0.0)
		var norm_dir := kb_dir.normalized() if kb_dir.length_squared() > 0.001 else Vector2(1.0 if not defender.is_player() else -1.0, 0.0)
		if was_shielded:
			if is_instance_valid(defender.billboard):
				defender.billboard.trigger_flash(Color("#67E4FF"), 0.10)
		elif is_instance_valid(combat_juice):
			var juice_target: Object = defender
			if is_crit and (eff >= 2.0 or is_sig):
				combat_juice.impact(juice_target, CombatJuice.HITSTOP_EPIC, CombatJuice.TRAUMA_EPIC, norm_dir)
			elif is_crit or eff >= 2.0:
				combat_juice.impact_super_or_crit(juice_target, norm_dir)
			elif is_sig:
				combat_juice.impact_signature(juice_target, norm_dir)
			else:
				combat_juice.impact_standard(juice_target, norm_dir)
			var primary := player_battler if defender.is_player() else enemy_battler
			if defender.battler == primary:
				combat_juice.impact(_player_sprite if defender.is_player() else _enemy_sprite, 0.0, 0.0)
		elif is_instance_valid(defender.billboard):
			defender.billboard.trigger_flash(Color(2.2, 2.2, 2.2), 0.14)
		var kb_str := 0.20 if was_shielded else (0.52 if is_crit else (0.42 if is_sig else 0.34))
		defender.trigger_hit_knockback(kb_dir, kb_str)
		if defender.battler != null and defender.battler.hp <= 0 and is_instance_valid(hd2d_stage):
			hd2d_stage.trigger_camera_zoom_beat(0.76, 0.11)


func _on_pb_decoy_intercepted(is_player_decoy: bool, pos_xz: Vector2, _move_data: MoveVFXData) -> void:
	if is_instance_valid(hd2d_stage):
		hd2d_stage.spawn_impact_burst(pos_xz, Color(0.38, 0.94, 1.0) if is_player_decoy else Color(1.0, 0.76, 0.32), 0.65)
	if AudioManager != null:
		AudioManager.play_combat_sfx("dodge_dash")


func _on_pb_focus_slot_changed(slot_index: int) -> void:
	if slot_index < 0 or slot_index >= player_battlers.size():
		return
	player_battler = player_battlers[slot_index]
	if is_instance_valid(player_battler) and player_battler.party_index >= 0:
		_active_party_idx = player_battler.party_index
	if is_instance_valid(battle_controller):
		battle_controller.player_battler = player_battler
	if is_instance_valid(battle_hud):
		battle_hud.bind_battlers(player_battler, enemy_battler)
	if is_instance_valid(tactical_swap_wheel):
		tactical_swap_wheel.bind_context(player_battler, enemy_battler, _active_party_idx)
	_on_player_hp_changed_audio_check(player_battler.hp, player_battler.max_hp)
	if AudioManager != null:
		AudioManager.play_ui_sfx("cursor")
	_refresh_pb_control_buttons()
	queue_redraw()


func _on_pb_target_slot_changed(slot_index: int) -> void:
	if slot_index < 0 or slot_index >= enemy_battlers.size():
		return
	enemy_battler = enemy_battlers[slot_index]
	if is_instance_valid(battle_controller):
		battle_controller.enemy_battler = enemy_battler
	if is_instance_valid(battle_hud):
		battle_hud.bind_battlers(player_battler, enemy_battler)
		battle_hud.refresh_type_effectiveness_badges()
	if AudioManager != null:
		AudioManager.play_ui_sfx("cursor")
	_refresh_pb_control_buttons()
	_refresh_ball_quick_throw_slot()
	_refresh_quick_heal_slot()
	queue_redraw()


func _on_pb_match_timeout_resolved(player_won: bool, player_hp_pct: float, enemy_hp_pct: float) -> void:
	if _battle_over:
		return
	_set_log("⏱ TIME UP! Team HP: You %d%% vs Foe %d%%!" % [int(round(player_hp_pct * 100.0)), int(round(enemy_hp_pct * 100.0))])
	if player_won:
		battle_controller.enemy_roster_remaining = 0
		battle_controller.handle_victory()
	else:
		battle_controller.handle_defeat()


func _on_pb_attack_missed(attacker_is_player: bool, _move_data: MoveVFXData, pos_xz: Vector2, reason: String) -> void:
	if reason == "dodged" and is_instance_valid(hd2d_stage):
		if not attacker_is_player:
			_record_telemetry_dodge(player_battler)
		hd2d_stage.spawn_impact_burst(pos_xz, Color(0.55, 0.94, 1.0), 0.42)
		_spawn_floating_popup(pos_xz, "DODGE!", Color(0.45, 0.96, 1.0), 8, 1.65)
	elif reason == "missed":
		_spawn_floating_popup(pos_xz, "MISS", Color(0.84, 0.86, 0.92), 8, 1.65)


func _on_pb_beam_clash_started(clash_xz: Vector2, _p_pow: float, _e_pow: float) -> void:
	if is_instance_valid(hd2d_stage):
		hd2d_stage.add_shake(0.24)
		hd2d_stage.spawn_impact_burst(clash_xz, Color(1.0, 0.90, 0.44), 1.1)
	if AudioManager != null:
		AudioManager.play_combat_sfx("beam_clash")
	else:
		BattleSFX.play_cue("parry", self)


func _on_pb_beam_clash_resolved(_winner_is_player: bool, clash_xz: Vector2) -> void:
	if is_instance_valid(hd2d_stage):
		hd2d_stage.add_shake(0.32)
		hd2d_stage.spawn_impact_burst(clash_xz, Color(1.0, 0.72, 0.22), 1.35)


func _on_pb_lunge_clash_triggered(clash_xz: Vector2) -> void:
	if is_instance_valid(hd2d_stage):
		hd2d_stage.add_shake(0.22)
		hd2d_stage.spawn_impact_burst(clash_xz, Color(1.0, 0.96, 0.72), 0.95)
	if AudioManager != null:
		AudioManager.play_combat_sfx("parry")
	else:
		BattleSFX.play_cue("parry", self)


func _on_pb_dodge_triggered(is_player: bool, dir_xz: Vector2) -> void:
	_on_pb_dodge_triggered_ex(is_player, dir_xz, false)


func _on_pb_dodge_triggered_ex(is_player: bool, dir_xz: Vector2, is_fatigued: bool) -> void:
	if is_instance_valid(hd2d_stage):
		var pos := pb_engine.player_pos if is_player else pb_engine.enemy_pos
		var f_node := pb_engine.get_focused_player_fighter() if is_player else pb_engine.get_targeted_enemy_fighter()
		# Muted-slate afterimage tint telegraphs Dodge Fatigue (-50% i-frames, -30% distance)!
		var ghost_col: Color = Color("#7E8A9E") if is_fatigued else (Color(0.28, 0.94, 1.0) if is_player else Color(1.0, 0.68, 0.22))
		if is_instance_valid(f_node):
			hd2d_stage.spawn_dodge_afterimage_trail(f_node, dir_xz, ghost_col, 3)
		hd2d_stage.spawn_impact_burst(pos, ghost_col, 0.36 if is_fatigued else 0.48)
		if is_fatigued:
			_spawn_floating_popup(pos, "FATIGUED DDG", Color("#8E9BB0"), 6, 2.35, "damage")
	if is_player and is_fatigued:
		_dodge_flash_timer = 0.28
	if AudioManager != null:
		AudioManager.play_combat_sfx("dodge_dash")
	else:
		BattleSFX.play_cue("dodge_dash", self)
	var dodge_b := player_battler if is_player else enemy_battler
	if is_instance_valid(dodge_b):
		AbilityManager.on_dodge(dodge_b)
	if is_player and is_instance_valid(battle_tutorial_controller):
		battle_tutorial_controller.notify_player_dodged()
	_refresh_pb_control_buttons()


func _on_pb_perfect_guard(attacker: BattleFighterNode, defender: BattleFighterNode) -> void:
	if not is_instance_valid(defender):
		return
	var is_player := defender.is_player()
	var pos := defender.arena_pos_xz
	var parry_dir := Vector2(-1.0 if is_player else 1.0, 0.0)
	if is_instance_valid(attacker) and pos.distance_squared_to(attacker.arena_pos_xz) > 0.01:
		parry_dir = pos.direction_to(attacker.arena_pos_xz)
	if is_instance_valid(combat_juice):
		combat_juice.impact_parry_or_break(defender, parry_dir)
	if is_instance_valid(hd2d_stage):
		hd2d_stage.add_shake(0.24, 0.14, parry_dir)
		hd2d_stage.trigger_camera_zoom_beat(0.68, 0.10)
		hd2d_stage.spawn_parry_shield_flash(pos, Color("#FFD84D"))
		_spawn_floating_popup(pos, "PERFECT PARRY! -20% CD", Color("#FFE055"), 7, 3.65, "effectiveness")
	if AudioManager != null:
		AudioManager.play_cue("sfx_iron_clang", true, -1.0)
		AudioManager.play_combat_sfx("perfect_guard")
	else:
		BattleSFX.play_cue("parry", self)
	if is_player:
		_record_telemetry_parry(defender.battler)
		# The engine reports the defender and whether the attacker resisted stagger.
		trigger_battle_dialogue_mid("on_player_perfect_guard")
		if is_instance_valid(battle_tutorial_controller):
			battle_tutorial_controller.notify_player_guarded()
		if is_roamer_battle and roamer_escape_telegraph_active:
			cancel_roamer_escape("PERFECT PARRY")
	if is_instance_valid(defender.battler):
		AbilityManager.on_perfect_guard(defender.battler)
	_refresh_pb_control_buttons()


func _on_pb_guard_break(is_player: bool, pos_xz: Vector2) -> void:
	var dir := Vector2(-1.0 if is_player else 1.0, 0.0)
	if is_instance_valid(combat_juice):
		var g_node: Object = (pb_engine.get_focused_player_fighter() if is_player else pb_engine.get_targeted_enemy_fighter()) if is_instance_valid(pb_engine) else null
		combat_juice.impact_parry_or_break(g_node, dir)
	if is_instance_valid(hd2d_stage):
		hd2d_stage.add_shake(0.32, 0.22, dir)
		hd2d_stage.trigger_camera_zoom_beat(0.72, 0.11)
		hd2d_stage.spawn_impact_burst(pos_xz, Color("#FF4A36"), 1.05)
		_spawn_floating_popup(pos_xz, "GUARD BREAK!", Color("#FF5238"), 8, 2.75, "effectiveness")
	if is_player:
		_guard_flash_timer = 0.50
		_guard_flash_color = Color("#FF382A")
	elif is_roamer_battle and roamer_escape_telegraph_active:
		cancel_roamer_escape("GUARD BREAK")
	if AudioManager != null:
		AudioManager.play_cue("sfx_wall_collapse", true, -1.0)
		AudioManager.play_combat_sfx("hit_crit")
	else:
		BattleSFX.play_cue("hit_crit", self)
	_refresh_pb_control_buttons()


func _on_pb_whiff_counter_hit(is_player: bool, pos_xz: Vector2, _damage: int) -> void:
	if is_instance_valid(hd2d_stage):
		hd2d_stage.add_shake(0.20, 0.14)
		hd2d_stage.spawn_impact_burst(pos_xz, Color("#FF8832"), 0.85)
		_spawn_floating_popup(pos_xz, "COUNTER-HIT 1.15×!", Color("#FF9A38"), 7, 2.55, "effectiveness")
	if is_player:
		_guard_flash_timer = 0.42
		_guard_flash_color = Color("#FF8428")
	_refresh_pb_control_buttons()


func _on_pb_heavy_telegraph_started(
	fighter: BattleFighterNode,
	move_data: MoveVFXData,
	attack_kind: String,
	origin_xz: Vector2,
	aim_dir: Vector2,
	target_xz: Vector2,
	windup_sec: float,
	is_unblockable: bool
) -> void:
	if is_instance_valid(hd2d_stage):
		hd2d_stage.spawn_ground_telegraph(fighter, move_data, attack_kind, origin_xz, aim_dir, target_xz, windup_sec, is_unblockable)
	if is_unblockable and is_instance_valid(fighter) and not fighter.is_player():
		_spawn_floating_popup(origin_xz, "! PARRY / DODGE !", Color("#FF5238"), 6, 2.65, "effectiveness")
		if AudioManager != null:
			AudioManager.play_ui_sfx("cursor")


func _on_pb_tag_in_momentum(fighter: BattleFighterNode, is_advantage: bool, primal_gain: float, _cd_refund_pct: float) -> void:
	if not is_instance_valid(fighter):
		return
	if fighter.is_player():
		_record_telemetry_tag_in(fighter.battler)
	if is_instance_valid(hd2d_stage):
		hd2d_stage.spawn_tag_in_surge(fighter.arena_pos_xz, is_advantage)
		hd2d_stage.trigger_camera_zoom_beat(0.44 if is_advantage else 0.28, 0.07)
	if is_advantage:
		_spawn_floating_popup(fighter.arena_pos_xz, "TAG-IN MOMENTUM! +%d%% PRML" % int(round(primal_gain)), Color("#FFE055"), 6, 3.45, "effectiveness")
	else:
		_spawn_floating_popup(fighter.arena_pos_xz, "TAG-IN! +%d%% PRML" % int(round(primal_gain)), Color("#64ECFF"), 6, 3.25, "effectiveness")
	_refresh_pb_control_buttons()


func _reset_match_telemetry() -> void:
	match_telemetry = {
		"total_damage": 0,
		"parries_landed": 0,
		"dodges_evaded": 0,
		"tag_ins": 0,
		"super_effective_hits": 0,
		"crits_landed": 0,
		"kos_scored": 0,
		"player_kos": 0,
		"by_member": {},
	}


func _ensure_telemetry_member(b: ArenaBattler) -> Dictionary:
	if match_telemetry.is_empty():
		_reset_match_telemetry()
	var by_m: Dictionary = match_telemetry["by_member"] as Dictionary
	var key := "%d:%s" % [b.party_index, b.species_id] if is_instance_valid(b) else "0:active"
	if not by_m.has(key):
		by_m[key] = {
			"name": b.display_name if is_instance_valid(b) else "Partner",
			"species_id": b.species_id if is_instance_valid(b) else "",
			"damage": 0,
			"parries": 0,
			"dodges": 0,
			"tag_ins": 0,
			"kos": 0,
			"score": 0,
		}
	return by_m[key] as Dictionary


func _record_telemetry_damage(b: ArenaBattler, dmg: int, is_se: bool, is_crit: bool, scored_ko: bool) -> void:
	if match_telemetry.is_empty():
		_reset_match_telemetry()
	match_telemetry["total_damage"] = int(match_telemetry.get("total_damage", 0)) + maxi(0, dmg)
	if is_se:
		match_telemetry["super_effective_hits"] = int(match_telemetry.get("super_effective_hits", 0)) + 1
	if is_crit:
		match_telemetry["crits_landed"] = int(match_telemetry.get("crits_landed", 0)) + 1
	if scored_ko:
		match_telemetry["kos_scored"] = int(match_telemetry.get("kos_scored", 0)) + 1
	var m := _ensure_telemetry_member(b)
	m["damage"] = int(m.get("damage", 0)) + maxi(0, dmg)
	if scored_ko:
		m["kos"] = int(m.get("kos", 0)) + 1
	m["score"] = int(m.get("score", 0)) + maxi(0, dmg) + (25 if is_se else 0) + (30 if is_crit else 0) + (90 if scored_ko else 0)


func _record_telemetry_parry(b: ArenaBattler) -> void:
	if match_telemetry.is_empty():
		_reset_match_telemetry()
	match_telemetry["parries_landed"] = int(match_telemetry.get("parries_landed", 0)) + 1
	var m := _ensure_telemetry_member(b)
	m["parries"] = int(m.get("parries", 0)) + 1
	m["score"] = int(m.get("score", 0)) + 75


func _record_telemetry_dodge(b: ArenaBattler) -> void:
	if match_telemetry.is_empty():
		_reset_match_telemetry()
	match_telemetry["dodges_evaded"] = int(match_telemetry.get("dodges_evaded", 0)) + 1
	var m := _ensure_telemetry_member(b)
	m["dodges"] = int(m.get("dodges", 0)) + 1
	m["score"] = int(m.get("score", 0)) + 35


func _record_telemetry_tag_in(b: ArenaBattler) -> void:
	if match_telemetry.is_empty():
		_reset_match_telemetry()
	match_telemetry["tag_ins"] = int(match_telemetry.get("tag_ins", 0)) + 1
	var m := _ensure_telemetry_member(b)
	m["tag_ins"] = int(m.get("tag_ins", 0)) + 1
	m["score"] = int(m.get("score", 0)) + 30


func get_match_telemetry_summary() -> Dictionary:
	if match_telemetry.is_empty():
		_reset_match_telemetry()
	var best_name := player_battler.display_name if is_instance_valid(player_battler) else "Partner"
	var best_sp := player_battler.species_id if is_instance_valid(player_battler) else ""
	var best_score := -1
	var by_m: Dictionary = match_telemetry.get("by_member", {}) as Dictionary
	for rec in by_m.values():
		if rec is Dictionary:
			var sc := int((rec as Dictionary).get("score", 0))
			if sc > best_score:
				best_score = sc
				best_name = str((rec as Dictionary).get("name", best_name))
				best_sp = str((rec as Dictionary).get("species_id", best_sp))
	var summary := {
		"total_damage": int(match_telemetry.get("total_damage", 0)),
		"parries_landed": int(match_telemetry.get("parries_landed", 0)),
		"dodges_evaded": int(match_telemetry.get("dodges_evaded", 0)),
		"tag_ins": int(match_telemetry.get("tag_ins", 0)),
		"super_effective_hits": int(match_telemetry.get("super_effective_hits", 0)),
		"crits_landed": int(match_telemetry.get("crits_landed", 0)),
		"kos_scored": int(match_telemetry.get("kos_scored", 0)),
		"player_kos": _player_kos_this_battle,
		"mvp_name": best_name,
		"mvp_species_id": best_sp,
		"mvp_score": maxi(0, best_score),
	}
	if GameState != null:
		GameState.set_meta("last_battle_telemetry", summary.duplicate(true))
	return summary


func _withdraw_trainer_member(index: int, battler: ArenaBattler) -> void:
	# Remember spent items, damage and status after switch-out abilities.
	var history := battler.get_once_per_battle_abilities()
	battler.on_switch_out()
	battler.reset_primal_awakening()
	if index >= 0 and index < _trainer_roster.size():
		var member: Dictionary = _trainer_roster[index]
		member["_withdrawn"] = true
		member["hp"] = battler.hp
		member["status"] = ArenaBattler.status_to_string(battler.status)
		member["held_item"] = battler.held_item
		_enemy_ability_history[index] = history


func _on_pb_ai_tactical_swap_requested(target_roster_idx: int, _reason: String) -> void:
	if _battle_over or target_roster_idx < 0 or target_roster_idx >= _trainer_roster.size():
		return
	if target_roster_idx == _trainer_roster_idx:
		return
	var next_mon: Dictionary = _trainer_roster[target_roster_idx]
	if int(next_mon.get("hp", 0)) <= 0:
		return
	if _faint_transition_in_progress or not is_instance_valid(enemy_battler) or enemy_battler.hp <= 0:
		return
	if _can_stage_exchange() and not is_turn_based_mode():
		if is_switch_pause_active():
			return
		var outgoing_f := pb_engine.get_targeted_enemy_fighter()
		_recall(outgoing_f, _ball_for(outgoing_f), "COME BACK, %s!" % enemy_battler.display_name.to_upper())
		await get_tree().create_timer(BallExchange.RETURN_SEC, false, false, true).timeout
		if not is_inside_tree() or _battle_over:
			return
	_withdraw_trainer_member(_trainer_roster_idx, enemy_battler)
	_trainer_roster_idx = target_roster_idx
	_load_enemy_from_dict(next_mon, "")
	enemy_battler.load_once_per_battle_abilities(_enemy_ability_history.get(target_roster_idx, {}))
	enemy_battler.on_switch_in()
	if is_instance_valid(pb_engine):
		pb_engine.active_enemy_roster_index = _trainer_roster_idx
		var ef := pb_engine.get_targeted_enemy_fighter()
		if is_instance_valid(ef):
			ef.bind_battler(enemy_battler, -1, _trainer_roster_idx)
			pb_engine.start_slot_switch_cooldown(ef)
	if is_instance_valid(battle_hud):
		battle_hud.bind_battlers(player_battler, enemy_battler)
	_refresh_sprites()
	if _can_stage_exchange():
		_present_entry(pb_engine.get_targeted_enemy_fighter())
	var tr_nm := str(_battle_context.get("trainer_name", "Trainer"))
	if is_turn_based_mode():
		_announce_switch("%s sent out %s!" % [tr_nm, enemy_battler.display_name])
	else:
		# The synchronised entry banner already names the incoming partner.
		# Clear older callouts instead of adding a second, longer-lived name.
		enqueue_battle_toast("")


func _on_pb_sudden_death_started() -> void:
	if is_instance_valid(hd2d_stage):
		hd2d_stage.add_shake(0.28, 0.24)
	if AudioManager != null:
		AudioManager.play_combat_sfx("intensity_stinger")
	_set_log("⚡ SUDDEN DEATH — +50% DAMAGE! Arena hazards surging!")


func _on_pb_sudden_death_hazard_pulse(pos_xz: Vector2, dmg: int, element_type: String) -> void:
	if is_instance_valid(hd2d_stage):
		var hcol := Color("#FF5A24") if element_type == "Fire" else Color("#F4A236")
		hd2d_stage.spawn_primal_shockwave(pos_xz, hcol)
		hd2d_stage.add_shake(0.16, 0.14)
	_spawn_floating_popup(pos_xz, "-%d" % dmg, Color("#FF6428"), 10, 2.85, "damage")


func _toggle_fullscreen_mode() -> void:
	var cur := DisplayServer.window_get_mode()
	if cur == DisplayServer.WINDOW_MODE_FULLSCREEN or cur == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	if AudioManager != null:
		AudioManager.play_ui_sfx("cursor")


func _on_pb_control_mode_changed(_mode: int, _auto_atk: bool) -> void:
	_refresh_pb_control_buttons()


func is_auto_bar_collapsed() -> bool:
	return _auto_collapsed_state


func _refresh_pb_control_buttons() -> void:
	if not is_instance_valid(pb_engine):
		return
	var is_manual := pb_engine.control_mode == PBRankedArenaEngine.ControlMode.MANUAL
	# PB Ranked keeps all 4 Move Cards always visible in both Auto & Manual modes for live cooldown tracking & instant clicking!
	_auto_collapsed_state = false
	if is_instance_valid(battle_hud) and battle_hud.is_moves_collapsed():
		battle_hud.set_moves_collapsed(false, true)

	if is_instance_valid(battle_hud) and battle_hud.has_method("set_trio_boss_layout_mode"):
		battle_hud.set_trio_boss_layout_mode(pb_engine.is_story_trio_boss())
	if is_instance_valid(_top_right_util_bar):
		_top_right_util_bar.offset_top = 44 if pb_engine.is_story_trio_boss() else (42 if pb_engine.is_doubles() else 29)
		_top_right_util_bar.offset_bottom = _top_right_util_bar.offset_top + 12
	_position_battle_toast_host()
	if is_instance_valid(_settings_dropdown):
		_settings_dropdown.offset_top = 58 if pb_engine.is_story_trio_boss() else (56 if pb_engine.is_doubles() else 43)
		_settings_dropdown.offset_bottom = _settings_dropdown.offset_top + 120

	if is_instance_valid(_primal_hud_btn):
		_primal_hud_btn.visible = true
		var p_mega_form: Dictionary = LegendaryFormManager.check_prml_transform(player_battler) if is_instance_valid(player_battler) else {}
		var p_mega_ready := not p_mega_form.is_empty() and is_instance_valid(player_battler) and player_battler.can_mega_evolve()
		var p_ready := is_instance_valid(player_battler) and player_battler.can_primal_awaken()
		var p_active := is_instance_valid(player_battler) and player_battler.is_primal_awakened
		var p_is_mega_active := p_active and is_instance_valid(player_battler) and (player_battler.current_form_id.ends_with("_mega") or player_battler.current_form_id.contains("_mega_") or player_battler.current_form_id == "necrozma_ultra")
		var p_charge := 100.0 if (p_mega_ready or p_active) else (player_battler.primal_charge if is_instance_valid(player_battler) else 0.0)
		_primal_hud_btn.text = "MEGA" if (p_mega_ready or p_is_mega_active) else ("APEX" if p_active else "PRML")
		_primal_hud_btn.disabled = not p_ready
		_primal_hud_btn.set_meta("primal_charge_pct", p_charge)
		_primal_hud_btn.set_meta("primal_awakened", p_active)
		if p_mega_ready:
			var m_name := str(p_mega_form.get("display_name", "Mega Form"))
			_primal_hud_btn.tooltip_text = "[R] MEGA EVOLVE → %s (Immediate · Once per Battle!)" % m_name
		elif p_is_mega_active:
			_primal_hud_btn.tooltip_text = "MEGA EVOLVED: %s Active!" % player_battler.display_name
		else:
			_primal_hud_btn.tooltip_text = "[R] Primal Awakening (Fills to 100%% — Once per Battle)"
		var p_state := ("mega_active" if p_is_mega_active else "active") if p_active else ("mega_ready" if p_mega_ready else ("ready" if p_ready else "charging"))
		if str(_primal_hud_btn.get_meta("dock_style_state", "")) != p_state:
			_primal_hud_btn.set_meta("dock_style_state", p_state)
			if p_state == "mega_active":
				var st_ma := _make_tactical_dock_style(Color("#163628"), Color("#58FFA8"))
				_primal_hud_btn.add_theme_stylebox_override("normal", st_ma)
				_primal_hud_btn.add_theme_stylebox_override("disabled", st_ma)
				_primal_hud_btn.add_theme_color_override("font_color", Color("#A8FFD0"))
				_primal_hud_btn.add_theme_color_override("font_disabled_color", Color("#A8FFD0"))
			elif p_state == "mega_ready":
				var st_mr := _make_tactical_dock_style(Color("#1C3E2D"), Color("#58FFA8"))
				_primal_hud_btn.add_theme_stylebox_override("normal", st_mr)
				_primal_hud_btn.add_theme_stylebox_override("hover", _make_tactical_dock_style(Color("#25523B"), Color("#FFE87C")))
				_primal_hud_btn.add_theme_color_override("font_color", Color("#FFE87C"))
			elif p_active:
				var st_act := _make_tactical_dock_style(Color("#2D2010"), Color("#F4A236"))
				_primal_hud_btn.add_theme_stylebox_override("normal", st_act)
				_primal_hud_btn.add_theme_stylebox_override("disabled", st_act)
				_primal_hud_btn.add_theme_color_override("font_color", Color("#FFE89C"))
				_primal_hud_btn.add_theme_color_override("font_disabled_color", Color("#FFE89C"))
			elif p_ready:
				var st_rdy := _make_tactical_dock_style(Color("#322210"), Color("#FFE28A"))
				_primal_hud_btn.add_theme_stylebox_override("normal", st_rdy)
				_primal_hud_btn.add_theme_color_override("font_color", Color("#FFF0AE"))
			else:
				var st_chg := _make_tactical_dock_style(Color("#1A1B20"), Color("#8C6239"))
				_primal_hud_btn.add_theme_stylebox_override("normal", st_chg)
				_primal_hud_btn.add_theme_stylebox_override("disabled", st_chg)
				_primal_hud_btn.add_theme_color_override("font_disabled_color", Color("#D8C294"))
		var p_gauge := _primal_hud_btn.get_node_or_null("PrimalHexGauge") as Control
		if is_instance_valid(p_gauge):
			p_gauge.queue_redraw()
		var p_icon := _primal_hud_btn.get_node_or_null("PrimalFlameIcon") as TextureRect
		if is_instance_valid(p_icon):
			p_icon.modulate = Color(1.0, 1.0, 1.0, 1.0) if (p_ready or p_active) else Color(0.95, 0.86, 0.72, 0.72 + 0.28 * clampf(p_charge / 100.0, 0.0, 1.0))

	if is_instance_valid(_dodge_btn):
		var focused_f_d := pb_engine.get_focused_player_fighter()
		var d_charges: int = focused_f_d.dodge_charges if is_instance_valid(focused_f_d) else 2
		var d_timer: float = focused_f_d.dodge_charge_timer if is_instance_valid(focused_f_d) else 0.0
		var d_fatigued: bool = is_instance_valid(focused_f_d) and focused_f_d.dodge_fatigue_timer > 0.0
		var d_locked: bool = is_instance_valid(focused_f_d) and not focused_f_d.can_activate_dodge()
		var d_ratio: float = clampf(d_timer / PBRankedArenaEngine.DODGE_CHARGE_RECHARGE_SEC, 0.0, 1.0) if d_charges < PBRankedArenaEngine.DODGE_MAX_CHARGES else 0.0
		_dodge_btn.disabled = d_locked
		_dodge_btn.set_meta("dodge_charges", d_charges)
		_dodge_btn.set_meta("dodge_cd_ratio", d_ratio)
		_dodge_btn.set_meta("dodge_cd_sec", d_timer)
		_dodge_btn.set_meta("dodge_fatigued", d_fatigued)
		if is_instance_valid(_dodge_cd_fill):
			_dodge_cd_fill.visible = d_charges <= 0 and d_ratio > 0.01
			_dodge_cd_fill.anchor_right = d_ratio
		var d_state := "empty" if d_charges <= 0 else ("fatigued" if d_fatigued else ("locked" if d_locked else "ready"))
		if str(_dodge_btn.get_meta("dock_style_state", "")) != d_state:
			_dodge_btn.set_meta("dock_style_state", d_state)
			var d_border := Color("#6E7B90") if d_fatigued else (Color("#8C6239").lerp(Color("#C4924A"), 0.25) if not d_locked else Color("#52402E"))
			_dodge_btn.add_theme_stylebox_override("normal", _make_tactical_dock_style(Color("#1A1B20"), d_border))
			_dodge_btn.add_theme_stylebox_override("disabled", _make_tactical_dock_style(Color("#14151A"), d_border))
		if is_instance_valid(_dodge_radial_overlay):
			_dodge_radial_overlay.queue_redraw()

	if is_instance_valid(_guard_btn):
		var focused_f := pb_engine.get_focused_player_fighter()
		var in_hitstun := is_instance_valid(focused_f) and focused_f.hit_stun_timer > 0.0
		var in_whiff := is_instance_valid(focused_f) and focused_f.guard_whiff_recovery_timer > 0.0
		var g_strain: float = focused_f.guard_strain if is_instance_valid(focused_f) else 0.0
		var g_active := pb_engine.player_guard_timer > 0.0
		var g_cd := pb_engine.player_guard_cd
		var g_ratio := clampf(g_cd / PBRankedArenaEngine.PARRY_COOLDOWN, 0.0, 1.0)
		_guard_btn.text = "GRD!" if g_active else "GRD"
		_guard_btn.disabled = (not g_active) and (is_instance_valid(focused_f) and not focused_f.can_activate_guard())
		_guard_btn.set_meta("guard_cd_ratio", g_ratio)
		_guard_btn.set_meta("guard_cd_sec", g_cd)
		_guard_btn.set_meta("guard_strain", g_strain)
		_guard_btn.set_meta("guard_whiff", in_whiff)
		_guard_btn.set_meta("guard_active", g_active)
		if is_instance_valid(_guard_cd_fill):
			_guard_cd_fill.visible = (not g_active) and g_ratio > 0.01
			_guard_cd_fill.anchor_right = g_ratio
		var g_state := "active" if g_active else ("whiff" if in_whiff else ("disabled" if _guard_btn.disabled or in_hitstun else "ready"))
		if str(_guard_btn.get_meta("dock_style_state", "")) != g_state:
			_guard_btn.set_meta("dock_style_state", g_state)
			if g_active:
				var st_ga := _make_tactical_dock_style(Color("#2A2216"), Color("#F4A236"))
				_guard_btn.add_theme_stylebox_override("normal", st_ga)
			elif in_whiff:
				var st_wh := _make_tactical_dock_style(Color("#2A1414"), Color("#E8523A"))
				_guard_btn.add_theme_stylebox_override("normal", st_wh)
				_guard_btn.add_theme_stylebox_override("disabled", st_wh)
			else:
				var g_border := Color("#8C6239").lerp(Color("#C4924A"), 0.25) if not _guard_btn.disabled else Color("#52402E")
				_guard_btn.add_theme_stylebox_override("normal", _make_tactical_dock_style(Color("#1A1B20"), g_border))
				_guard_btn.add_theme_stylebox_override("disabled", _make_tactical_dock_style(Color("#14151A"), g_border))
		if is_instance_valid(_guard_radial_overlay):
			_guard_radial_overlay.queue_redraw()

	if is_instance_valid(_mode_btn):
		_mode_btn.text = "MAN" if is_manual else "AUTO"
		_mode_btn.custom_minimum_size = Vector2(21.0, 32.0)
		_mode_btn.set_meta("is_manual_mode", is_manual)
		var m_state := "man" if is_manual else "auto"
		if str(_mode_btn.get_meta("dock_style_state", "")) != m_state:
			_mode_btn.set_meta("dock_style_state", m_state)
			# Distinct active glow state: warm amber trim when AUTO is ON, cool aqua-bronze when MAN is ON!
			var mode_bg := Color("#1A1F26") if is_manual else Color("#241C12")
			var mode_border := Color("#4CC8F0") if is_manual else Color("#F4A236")
			_mode_btn.add_theme_stylebox_override("normal", _make_tactical_dock_style(mode_bg, mode_border))
			_mode_btn.add_theme_color_override("font_color", Color("#A4E6FF") if is_manual else Color("#FFE28A"))
		var led_ctrl := _mode_btn.get_node_or_null("AutoLedIndicator") as Control
		if is_instance_valid(led_ctrl):
			led_ctrl.queue_redraw()

	if is_instance_valid(_auto_atk_btn):
		_auto_atk_btn.text = "Auto Attacks: ON" if pb_engine.auto_attacks_enabled else "Auto Attacks: OFF"
	if is_instance_valid(_auto_grd_btn):
		_auto_grd_btn.text = "Auto Guard: ON" if pb_engine.auto_guard_enabled else "Auto Guard: OFF"
	if is_instance_valid(_no_queue_btn) and TrainerSettings != null:
		_no_queue_btn.text = "Don't Queue: ON" if TrainerSettings.dont_queue_presses else "Don't Queue: OFF"
	if is_instance_valid(_start_man_btn) and TrainerSettings != null:
		_start_man_btn.text = "Start Manual: ON" if TrainerSettings.start_in_manual else "Start Manual: OFF"
	if is_instance_valid(_calm_btn) and TrainerSettings != null:
		_calm_btn.text = "Calm Camera: ON" if TrainerSettings.calm_camera else "Calm Camera: OFF"
	if is_instance_valid(_cam_btn) and TrainerSettings != null:
		_cam_btn.text = "Camera: Behind" if TrainerSettings.battle_camera_mode == "behind" else "Camera: Side"
	if is_instance_valid(_audio_mute_btn):
		var is_muted := AudioServer.is_bus_mute(0)
		_audio_mute_btn.text = "Audio: MUTE" if is_muted else "Audio: ON"
	_refresh_battle_style_buttons()

	if is_instance_valid(_focus_btn):
		_focus_btn.visible = false
		_focus_btn.text = "Q:P%d" % (pb_engine.focused_player_slot + 1)
	if is_instance_valid(_target_btn):
		_target_btn.visible = false
		_target_btn.text = "E:F%d" % (pb_engine.targeted_enemy_slot + 1)
	_update_bench_strip_states()


func _on_battler_move_executed(move_data: MoveVFXData, _target: ArenaBattler, result: Dictionary, is_player_attacker: bool) -> void:
	if move_data == null:
		return
	if is_turn_based_mode():_remember_hit(is_player_attacker,move_data,int(result.get("damage",0)))
	var exec_caster: ArenaBattler = player_battler if is_player_attacker else enemy_battler
	var eff_elem_exec: String = exec_caster.get_effective_move_type(move_data) if is_instance_valid(exec_caster) else move_data.element_type
	var atk_anim: BattleSpriteAnimator = player_animator if is_player_attacker else enemy_animator
	var def_anim: BattleSpriteAnimator = enemy_animator if is_player_attacker else player_animator

	if is_instance_valid(atk_anim) and not atk_anim.is_fainted:
		if move_data.category == MoveVFXData.Category.PHYSICAL:
			var dst_pos: Vector2 = def_anim.global_position if is_instance_valid(def_anim) else (atk_anim.global_position + Vector2(atk_anim.facing_sign * 48.0, 0.0))
			atk_anim.play_physical_attack(dst_pos)
		else:
			var rim_col: Color = MoveDatabase.TYPE_COLORS.get(eff_elem_exec, Color("#00E5FF") if is_player_attacker else Color("#FFB020")) as Color
			atk_anim.play_special_attack(rim_col)

	var dealt: int = int(result.get("damage", 0))
	if dealt > 0 and is_instance_valid(def_anim):
		var is_crit: bool = bool(result.get("crit", false))
		var is_super: bool = float(result.get("effectiveness", 1.0)) > 1.05
		def_anim.play_hit_reaction(is_crit, is_super)

	apply_field_move_interaction(move_data.move_id, eff_elem_exec)


func apply_field_move_interaction(move_id: String, move_type: String) -> Dictionary:
	var res := FieldEffectManager.on_move_used(move_id, move_type)
	if bool(res.get("transformed", false)):
		sync_interactive_field_visuals(str(res.get("active_field", "")), str(res.get("callout", "")))
		add_camera_shake(4.5, 0.24)
	elif bool(res.get("trigger_steam_haze", false)) or bool(res.get("trigger_falling_shale", false)):
		var msg := str(res.get("callout", ""))
		if not msg.is_empty():
			_set_log(msg)
			sync_interactive_field_visuals(FieldEffectManager.active_field_id, msg)
		if bool(res.get("trigger_falling_shale", false)):
			for b in [player_battler, enemy_battler]:
				if is_instance_valid(b) and b.hp > 0:
					var sh_dmg := FieldEffectManager.compute_falling_shale_damage(b.residual_max_hp(), b.types)
					if sh_dmg > 0:
						if is_instance_valid(b.status_heads) and b.status_heads.is_active():
							b.apply_residual_damage(sh_dmg)
							b.hp_changed.emit(b.hp, b.max_hp)
							if b.hp <= 0: b._handle_faint(null)
						else:
							b.take_damage(sh_dmg, MoveVFXData.Category.PHYSICAL, 1.0, null, null)
	return res


func sync_interactive_field_visuals(field_id: String, banner_msg: String = "", show_rules: bool = false) -> void:
	var meta := FieldEffectManager.get_field_meta(field_id)
	if is_instance_valid(battle_hud) and battle_hud.has_method("set_field_effect"):
		battle_hud.call("set_field_effect", field_id, show_rules)
	if is_instance_valid(_field_fx_tint):
		var raw_tint: Color = meta.get("tint", Color(0.0, 0.0, 0.0, 0.0)) as Color
		raw_tint.a = minf(raw_tint.a, 0.04)
		_field_fx_tint.color = raw_tint
	if is_instance_valid(_field_fx_particles):
		_field_fx_particles.queue_free()
		_field_fx_particles = null
	if not meta.is_empty() and is_instance_valid(_weather_layer):
		var p := CPUParticles2D.new()
		p.name = "InteractiveFieldParticles"
		p.z_index = 2
		p.position = Vector2(192.0, 218.0 if field_id == FieldEffectManager.FIELD_BURNING else 120.0)
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		p.emission_rect_extents = Vector2(178.0, 26.0 if field_id == FieldEffectManager.FIELD_BURNING else 95.0)
		p.amount = 42 if field_id == FieldEffectManager.FIELD_BURNING else 18
		p.lifetime = 1.4 if field_id == FieldEffectManager.FIELD_BURNING else 2.2
		p.direction = Vector2(0.0, -1.0)
		p.spread = 28.0
		p.initial_velocity_min = 24.0 if field_id == FieldEffectManager.FIELD_BURNING else 8.0
		p.initial_velocity_max = 58.0 if field_id == FieldEffectManager.FIELD_BURNING else 18.0
		p.gravity = Vector2(0.0, -14.0 if field_id == FieldEffectManager.FIELD_BURNING else 4.0)
		p.scale_amount_min = 2.0
		p.scale_amount_max = 4.2 if field_id == FieldEffectManager.FIELD_BURNING else 2.8
		p.color = meta.get("particle_color", Color("#FF9430")) as Color
		_shape_motes(p, {FieldEffectManager.FIELD_GRASSY:"grass",FieldEffectManager.FIELD_WATER_SURFACE:"water",FieldEffectManager.FIELD_GLACIAL:"ice",FieldEffectManager.FIELD_GLITCH_LAB:"electric"}.get(field_id,"fire"))
		p.emitting = true
		_weather_layer.add_child(p)
		_field_fx_particles = p
	# Always route field transformation banners through the unified FIFO Battle Toast Queue
	# so InteractiveFieldBanner NEVER overlaps BattleEventToast or clips under Boss HP!
	if is_instance_valid(_field_fx_banner):
		_field_fx_banner.visible = false
	if not banner_msg.strip_edges().is_empty():
		var bg_col: Color = meta.get("bg", Color(0.18, 0.08, 0.05, 0.95)) as Color
		var bd_col: Color = meta.get("accent", Color("#F4A236")) as Color
		enqueue_battle_toast(banner_msg, bg_col, bd_col, Color("#FFF4D2"), 2.15)


func _on_primal_awaken_requested() -> void:
	if is_switch_pause_active() or _faint_transition_in_progress or _awaiting_faint_switch:
		return
	var target_b: ArenaBattler = player_battler
	if is_instance_valid(pb_engine) and pb_engine.is_doubles():
		var ff := pb_engine.get_focused_player_fighter()
		if is_instance_valid(ff) and is_instance_valid(ff.battler) and ff.battler.hp > 0:
			target_b = ff.battler
	if trigger_primal_awakening(target_b):
		_flash_dock_button(_primal_hud_btn, Color("#FFE28A"))


func trigger_enemy_boss_primal_awakening(target_battler: ArenaBattler = null) -> bool:
	var eb: ArenaBattler = target_battler if is_instance_valid(target_battler) else enemy_battler
	if _battle_over or not is_instance_valid(eb) or eb.is_primal_awakened:
		return false
	eb.primal_charge = 100.0
	if not eb.activate_primal_awakening():
		return false
	_primal_freeze_timer = 0.28
	_primal_shockwave_t = 0.0
	add_camera_shake(6.0, 0.28)
	var ef_match: BattleFighterNode = null
	if is_instance_valid(pb_engine):
		for ef_c in pb_engine.enemy_fighters:
			if is_instance_valid(ef_c) and ef_c.battler == eb:
				ef_match = ef_c
				break
		if not is_instance_valid(ef_match):
			ef_match = pb_engine.get_targeted_enemy_fighter()
	if is_instance_valid(combat_juice):
		combat_juice.impact_signature(ef_match, Vector2(-1.0, 0.0))
	if is_instance_valid(hd2d_stage):
		var e_pos := ef_match.arena_pos_xz if is_instance_valid(ef_match) else (pb_engine.enemy_pos if is_instance_valid(pb_engine) else Vector2(3.5, 0.0))
		var e_col: Color = MoveDatabase.TYPE_COLORS.get(eb.types[0], Color("#FF6A28")) as Color if not eb.types.is_empty() else Color("#FF6A28")
		hd2d_stage.spawn_primal_shockwave(e_pos, e_col)
		hd2d_stage.trigger_crowd_cheer(1.28, "primal")
	if is_instance_valid(battle_hud) and eb == enemy_battler:
		battle_hud.set_primal_awakened_badge(false, true)
	var e_prml_form := LegendaryFormManager.check_prml_transform(eb)
	var e_did_mega := false
	if not e_prml_form.is_empty():
		var e_tf := apply_live_legendary_form_transform(eb, false, e_prml_form, true)
		e_did_mega = bool(e_tf.get("ok", false)) and eb.is_mega_evolved()
	elif not LegendaryFormManager.get_prml_stat_boosts(eb.species_id).is_empty():
		LegendaryFormManager.apply_prml_flat_stat_boosts(eb, GameState)
		if is_instance_valid(battle_hud):
			battle_hud.bind_battlers(player_battler, enemy_battler)
	if AudioManager != null:
		AudioManager.play_combat_sfx("primal_awaken", 0.5)
		AudioManager.play_cry(eb.species_id, 0.90)
	if e_did_mega:
		_set_log("★ %s MEGA EVOLVED!" % eb.display_name.to_upper())
	else:
		_set_log("⚡ %s AWAKENED!" % eb.display_name.to_upper())
	if _has_boss_ace_toast_eligible() and not _superboss_ace_toast_fired:
		trigger_boss_ace_toast(false)
	queue_redraw()
	return true


func trigger_primal_awakening(target_battler: ArenaBattler = null) -> bool:
	var tb: ArenaBattler = target_battler if is_instance_valid(target_battler) else player_battler
	if _battle_over or not is_instance_valid(tb):
		return false
	if not tb.activate_primal_awakening():
		return false
	_primal_freeze_timer = 0.28
	_primal_shockwave_t = 0.0
	add_camera_shake(5.5, 0.24)
	var pf_match: BattleFighterNode = null
	if is_instance_valid(pb_engine):
		for pf_c in pb_engine.player_fighters:
			if is_instance_valid(pf_c) and pf_c.battler == tb:
				pf_match = pf_c
				break
		if not is_instance_valid(pf_match):
			pf_match = pb_engine.get_focused_player_fighter()
	if is_instance_valid(combat_juice):
		combat_juice.impact_signature(pf_match, Vector2(1.0, 0.0))
	if is_instance_valid(hd2d_stage):
		var p_pos := pf_match.arena_pos_xz if is_instance_valid(pf_match) else (pb_engine.player_pos if is_instance_valid(pb_engine) else Vector2(-3.5, 0.0))
		var p_col: Color = MoveDatabase.TYPE_COLORS.get(tb.types[0], Color("#F4A236")) as Color if not tb.types.is_empty() else Color("#F4A236")
		hd2d_stage.spawn_primal_shockwave(p_pos, p_col)
	if is_instance_valid(battle_hud):
		battle_hud.set_primal_awakened_badge(true, true)
	var p_prml_form := LegendaryFormManager.check_prml_transform(tb)
	var did_mega_transform := false
	if not p_prml_form.is_empty():
		var tf_res := apply_live_legendary_form_transform(tb, true, p_prml_form, true)
		did_mega_transform = bool(tf_res.get("ok", false))
	elif not LegendaryFormManager.get_prml_stat_boosts(tb.species_id).is_empty():
		LegendaryFormManager.apply_prml_flat_stat_boosts(tb, GameState)
		if is_instance_valid(battle_hud):
			battle_hud.bind_battlers(player_battler, enemy_battler)
	EpochMedalManager.notify_event("primal_awakening", { "species_id": tb.species_id })
	if AudioManager != null:
		AudioManager.play_combat_sfx("primal_awaken", 0.5)
		var cry_payload: Variant = GameState.party[tb.party_index] if (tb.party_index >= 0 and tb.party_index < GameState.party.size()) else tb.species_id
		AudioManager.play_cry(cry_payload, 0.92)
	if is_instance_valid(enemy_battler) and enemy_battler.boss_shield_active:
		enemy_battler.break_boss_shield_bars(1)
	if did_mega_transform:
		_set_log("★ MEGA EVOLUTION! %s ascended in a surge of emerald-gold energy!" % tb.display_name.to_upper())
	else:
		_set_log("⚡ PRIMAL AWAKENING! %s surged to 1.25x Paleo-Tech Overclock!" % tb.display_name.to_upper())
	queue_redraw()
	return true


func end_primal_awakening(battler: ArenaBattler, is_player: bool) -> bool:
	## Cleanly ends PRML Awakening mid-battle or on conclusion, reverting all flat base-stat
	## boosts and temporary Primal forms back to pre-PRML base values!
	if not is_instance_valid(battler):
		return false
	var had_prml := battler.is_primal_awakened or not battler._pre_prml_snapshot.is_empty()
	if not had_prml:
		return false
	battler.reset_primal_awakening()
	if is_instance_valid(battle_hud):
		battle_hud.set_primal_awakened_badge(is_player, false)
		battle_hud.bind_battlers(player_battler, enemy_battler)
	_refresh_sprites()
	queue_redraw()
	return true


func _revert_all_active_prml_forms() -> void:
	for pb_slot in player_battlers:
		if is_instance_valid(pb_slot) and (pb_slot.is_primal_awakened or not pb_slot._pre_prml_snapshot.is_empty()):
			pb_slot.reset_primal_awakening()
	for eb_slot in enemy_battlers:
		if is_instance_valid(eb_slot) and (eb_slot.is_primal_awakened or not eb_slot._pre_prml_snapshot.is_empty()):
			eb_slot.reset_primal_awakening()
	if is_instance_valid(battle_hud):
		battle_hud.set_primal_awakened_badge(true, false)
		battle_hud.set_primal_awakened_badge(false, false)
		battle_hud.set_shadow_aura_badge(true, is_instance_valid(player_battler) and player_battler.is_shadow)
		battle_hud.set_shadow_aura_badge(false, is_instance_valid(enemy_battler) and enemy_battler.is_shadow)
		battle_hud.bind_battlers(player_battler, enemy_battler)


func start_battle(payload: Dictionary) -> void:
	## Direct public battle entry point supporting payload["habitat"] and payload["battle_bgm"].
	if GameState != null:
		GameState.pending_battle_context = payload.duplicate(true)
	_start_new_encounter()


func _start_new_encounter() -> void:
	if GameState != null and DisplayServer.get_name() != "headless":
		GameState.defer_post_battle_popups = true
	_battle_over = false
	victory_celebration_active = false
	_victory_sequence_token += 1
	_victory_continue_lock_timer = 0.0
	_wild_ko_post_stun_pending = false
	_pending_wild_ko_exp_res.clear()
	_pending_wild_ko_msg = ""
	_pending_wild_ko_header = "★ VICTORY! ★"
	_pending_victory_summary.clear()
	last_victory_music_id = ""
	_used_tactical_swap_this_battle = false
	_player_kos_this_battle = 0
	_reset_match_telemetry()
	_last_player_hp_target = -1
	_last_enemy_hp_target = -1
	_enemy_ai_timer = 2.4
	_stat_stage_snapshot_cache.clear()
	_stat_stage_flash_timers.clear()
	if is_instance_valid(battle_hud):
		battle_hud.reset_bottom_bar()
	if _victory_panel != null:
		_victory_panel.visible = false
	if is_instance_valid(_victory_continue_btn):
		_victory_continue_btn.disabled = false
		_victory_continue_btn.text = "CONTINUE ▼ [E]"

	_active_party_idx = _find_first_alive_party_index()
	if _active_party_idx < 0:
		_active_party_idx = 0

	_player_ability_history.clear()
	_enemy_ability_history.clear()
	for battler in player_battlers:
		battler.reset_battle_ability_state()

	# Reset active slot pointers back to slot 0 for encounter init
	player_battler = player_battlers[0]
	enemy_battler = enemy_battlers[0]
	player_battler.party_index = _active_party_idx
	player_battler.sync_from_party(_active_party_idx)
	player_battler.reset_move_cooldowns()
	player_battler.reset_primal_awakening()
	enemy_battler.reset_primal_awakening()
	enemy_battler.reset_battle_ability_state()
	enemy_battler.reset_boss_shield()
	_enemy_slot_dicts = [{}, {}, {}]
	_trainer_next_reserve_idx = 1
	_primal_freeze_timer = 0.0
	_primal_shockwave_t = -1.0
	_boss_shield_triggered = false
	_boss_shield_shockwave_t = -1.0
	chimera_phase = 0
	if is_instance_valid(_chimera_tint_rect):
		_chimera_tint_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	if is_instance_valid(_expedition_catch_panel):
		_expedition_catch_panel.visible = false
	player_battler.moves = _build_moves_for_battler(player_battler)
	_player_hp_trail = float(player_battler.hp)

	# Load pending overworld wild / trainer / legendary battle context if provided, then consume it
	_battle_context = GameState.pending_battle_context.duplicate(true)
	_recorded_hits.clear()
	_final_record=false
	_battle_context.scout_lead=player_battler.species_id
	player_battler.exhibition_level=50 if _battle_context.get("level_match",false) else 0
	if player_battler.exhibition_level:player_battler.sync_from_party(_active_party_idx)
	OperationSynapseManager.register_wild_contact(_battle_context)
	GameState.pending_battle_context.clear()
	is_expedition_battle = bool(_battle_context.get("is_expedition_battle", false))
	_active_enemy_dict = {}
	_trainer_roster.clear()
	_trainer_roster_idx = 0
	_boss_phase_shifted = false
	_battle_exit_outcome = "win"
	_battle_exit_resolved = false
	_exit_started = false
	battle_controller.enemy_roster_remaining = 0

	var payload_hab := str(_battle_context.get("habitat", "")).strip_edges()
	var ctx_habitat := payload_hab if not payload_hab.is_empty() else str(_battle_context.get("habitat_id", GameState.current_habitat_id)).strip_edges()
	if ctx_habitat.is_empty():
		ctx_habitat = GameState.current_habitat_id
	var ctx_weather := int(_battle_context.get("weather", GameState.current_overworld_weather))
	var mode := str(_battle_context.get("mode", "trainer" if bool(_battle_context.get("is_trainer_battle", false)) else "wild"))
	if bool(_battle_context.get("is_trainer_battle", false)):
		mode = "trainer"
		_battle_context["mode"] = "trainer"
	# Sync interactive field badge & rules cleanly AFTER _battle_context is loaded!
	var synced_field := FieldEffectManager.begin_battle_field(_battle_context)
	sync_interactive_field_visuals(synced_field, "")

	# 4-line Preserve Capture Mode Hook: route wild Preserve encounters into Lure & Orb Mode
	if GameState.preserve_active and mode == "wild":
		_launch_preserve_capture_mode(_battle_context)
		return

	var bal_cfg: BalanceConfig = BalanceConfig.get_active()
	var is_superboss_ctx := bool(_battle_context.get("is_superboss", false)) or str(_battle_context.get("battle_type", "")).to_lower() == "superboss"
	battle_controller.roster_xp_kind = ""
	var is_warden_ctx := bool(_battle_context.get("is_apex_trial", false)) or bool(_battle_context.get("is_warden", false)) or bool(_battle_context.get("is_trial_boss", false)) or str(_battle_context.get("battle_type", "")).to_lower() == "trial"
	var is_legendary_ctx := bool(_battle_context.get("is_legendary", false)) or bool(_battle_context.get("is_legendary_encounter", false)) or bool(_battle_context.get("is_anomaly_boss", false))
	if is_legendary_ctx and (_battle_context.get("enemy_creature") is Dictionary):
		var leg_dict: Dictionary = (_battle_context["enemy_creature"] as Dictionary).duplicate(true)
		leg_dict["is_shiny"] = _resolve_encounter_shininess(leg_dict, _battle_context)
		_load_enemy_from_dict(leg_dict, "")
		battle_controller.base_exp_reward = bal_cfg.compute_battle_base_xp(enemy_battler.level, "legendary")
		battle_controller.base_prize_money = 0
	elif mode == "trainer" and (_battle_context.get("party_roster") is Array) and not (_battle_context["party_roster"] as Array).is_empty():
		for r_mon in (_battle_context["party_roster"] as Array):
			if r_mon is Dictionary:
				var opponent := (r_mon as Dictionary).duplicate(true)
				if not GameState.is_simulated_battle(_battle_context):
					GameState.tier_opponent_moves(opponent)
				_trainer_roster.append(opponent)
		battle_controller.enemy_roster_remaining = maxi(0, _trainer_roster.size() - 1)
		_load_enemy_from_dict(_trainer_roster[0], "")
		var trainer_xp_kind := "superboss" if is_superboss_ctx else ("warden" if is_warden_ctx else "trainer")
		if not GameState.is_simulated_battle(_battle_context) and not is_expedition_battle:
			battle_controller.roster_xp_kind = trainer_xp_kind
		battle_controller.base_exp_reward = bal_cfg.compute_battle_base_xp(enemy_battler.level, trainer_xp_kind)
		battle_controller.base_prize_money = maxi(200, int(_battle_context.get("prize_money", _battle_context.get("prize_currency", enemy_battler.level * 60))))
		# A chained challenger is one match. Only its last phase pays out.
		if _battle_context.get("chained_encounter") is Dictionary and not _battle_context.chained_encounter.is_empty():
			_battle_context["_final_phase_prize"] = battle_controller.base_prize_money
			battle_controller.base_prize_money = 0
	elif mode == "wild" and (_battle_context.get("encounter") is Dictionary) and not (_battle_context["encounter"] as Dictionary).is_empty():
		var enc_dict: Dictionary = (_battle_context["encounter"] as Dictionary).duplicate(true)
		enc_dict["is_shiny"] = _resolve_encounter_shininess(enc_dict, _battle_context)
		_load_enemy_from_dict(enc_dict, "Wild")
		battle_controller.base_exp_reward = bal_cfg.compute_battle_base_xp(enemy_battler.level, "legendary" if is_legendary_ctx else "wild")
		battle_controller.base_prize_money = 0
	elif mode == "wild" and (_battle_context.get("spawn_data") is Dictionary) and not (_battle_context["spawn_data"] as Dictionary).is_empty():
		var sd_dict: Dictionary = (_battle_context["spawn_data"] as Dictionary).duplicate(true)
		sd_dict["is_shiny"] = _resolve_encounter_shininess(sd_dict, _battle_context)
		var enc_from_sd: Dictionary = GameState.prepare_wild_encounter_from_spawn_data(sd_dict)
		_load_enemy_from_dict(enc_from_sd, "Wild")
		battle_controller.base_exp_reward = bal_cfg.compute_battle_base_xp(enemy_battler.level, "legendary" if is_legendary_ctx else "wild")
		battle_controller.base_prize_money = 0
	elif (mode == "wild" or mode == "trainer") and not str(_battle_context.get("species_id", "")).strip_edges().is_empty():
		var sp_override := str(_battle_context.get("species_id", "")).strip_edges().to_lower()
		var lv_override := clampi(int(_battle_context.get("level", maxi(4, player_battler.level))), 2, 95)
		var direct_sd := {
			"species_id": sp_override,
			"level": lv_override,
			"is_shiny": _resolve_encounter_shininess(_battle_context, _battle_context),
		}
		var enc_override: Dictionary = GameState.prepare_wild_encounter_from_spawn_data(direct_sd)
		var ab_override := str(_battle_context.get("ability", "")).strip_edges().to_lower()
		if not ab_override.is_empty():
			enc_override["ability"] = ab_override
		var hi_override := str(_battle_context.get("held_item", "")).strip_edges().to_lower()
		if not hi_override.is_empty():
			enc_override["held_item"] = hi_override
		var boss_form_override := str(_battle_context.get("boss_form_id", "")).strip_edges().to_lower()
		if not boss_form_override.is_empty() and LegendaryFormManager.has_form(boss_form_override):
			LegendaryFormManager.apply_form_to_member_dict(enc_override, boss_form_override, GameState, true, false)
			if boss_form_override == "necrozma_ultra":
				enc_override["moves"] = ["light_that_burns_the_sky", "photon_geyser", "dragon_pulse", "earth_power"]
		var nick_override := str(_battle_context.get("nickname", "")).strip_edges()
		if not nick_override.is_empty():
			enc_override["nickname"] = nick_override
			enc_override["display_name"] = nick_override
		if bool(_battle_context.get("is_roamer", false)):
			enc_override["is_roamer"] = true
			enc_override["is_legendary"] = true
			is_legendary_ctx = true
		if _battle_context.has("hp_ratio"):
			var hpr := clampf(float(_battle_context.get("hp_ratio", 1.0)), 0.01, 1.0)
			var mhp_o := maxi(1, int(enc_override.get("max_hp", 100)))
			enc_override["hp"] = clampi(int(roundf(float(mhp_o) * hpr)), 1, mhp_o)
		_load_enemy_from_dict(enc_override, "" if (mode == "trainer" or bool(_battle_context.get("is_ultra_necrozma_boss", false))) else "Wild")
		battle_controller.base_exp_reward = bal_cfg.compute_battle_base_xp(lv_override, "trainer" if mode == "trainer" else ("legendary" if is_legendary_ctx else "wild"))
		battle_controller.base_prize_money = maxi(200, int(_battle_context.get("prize_money", _battle_context.get("prize_currency", lv_override * 60)))) if mode == "trainer" else 0
	else:
		var preset: Dictionary = ENEMY_PRESETS[randi() % ENEMY_PRESETS.size()]
		var player_lv: int = maxi(4, player_battler.level)
		var enemy_lv: int = clampi(player_lv + randi_range(-1, 2), 3, 95)
		var enemy_mon: Dictionary = GameState.prepare_wild_encounter(str(preset["species_id"]), enemy_lv)
		enemy_mon["held_item"] = str(preset.get("held_item", ""))
		enemy_mon["ability"] = str(preset.get("ability", ""))
		enemy_mon["display_name"] = str(preset["name"])
		_load_enemy_from_dict(enemy_mon, "")
		battle_controller.base_exp_reward = bal_cfg.compute_battle_base_xp(enemy_lv, "superboss" if is_superboss_ctx else ("warden" if is_warden_ctx else "wild"))
		battle_controller.base_prize_money = 0

	# 3-line Hidden Grotto Hook: apply guaranteed Hidden Ability and bonus Egg/Tutor move
	if is_instance_valid(pb_engine):
		var ai_prof := BossAIProfile.resolve_for_context(_battle_context)
		pb_engine.set_enemy_ai_profile(ai_prof, _trainer_roster, _trainer_roster_idx)
	if is_instance_valid(battle_hud):
		battle_hud.set_primal_awakened_badge(true, false)
		battle_hud.set_primal_awakened_badge(false, false)
		battle_hud.set_shadow_aura_badge(true, is_instance_valid(player_battler) and player_battler.is_shadow)
		battle_hud.set_shadow_aura_badge(false, is_instance_valid(enemy_battler) and enemy_battler.is_shadow)
	if bool(_battle_context.get("is_hidden_grotto_encounter", false)) or bool(_battle_context.get("hidden_ability", false)):
		var wants_ha := bool(_battle_context.get("guaranteed_hidden_ability", false)) or bool(_battle_context.get("hidden_ability", false))
		enemy_battler.ability = GameState.get_species_hidden_ability(enemy_battler.species_id) if wants_ha else enemy_battler.ability
		_inject_bonus_move(enemy_battler, str(_battle_context.get("bonus_move_id", "")))

	battle_controller.is_simulated_bout = GameState.is_simulated_battle(_battle_context)
	if is_instance_valid(player_battler):
		player_battler.is_simulated_match = battle_controller.is_simulated_bout
	for pb in player_battlers:
		if is_instance_valid(pb):
			pb.is_simulated_match = battle_controller.is_simulated_bout
	_pre_battle_weather_state = GameState.active_weather if GameState != null else GameState.Weather.NONE
	_pre_battle_terrain_state = GameState.active_terrain if GameState != null else GameState.Terrain.NONE
	_simulated_vitals_snapshot.clear()
	_simulated_vitals_restored = false
	player_battler.party_vitals_restored = false
	if battle_controller.is_simulated_bout and not bool(_battle_context.get("is_battle_tower", false)) and not is_expedition_battle:
		# Non-destructive HP/status snapshot for Dojo sparring & training drills (EXP/EVs preserved!)
		for pm in GameState.party:
			_simulated_vitals_snapshot.append({
				"max_hp": int(pm.get("max_hp", 20)),
				"hp": int(pm.get("hp", pm.get("max_hp", 20))),
				"status": str(pm.get("status", "")),
			})
	battle_controller.defer_reward_save = not _simulated_vitals_snapshot.is_empty() and (bool(_battle_context.get("is_dojo_training", false)) or bool(_battle_context.get("level_match", false)))
	_apply_side_mode_hud_banner()
	enemy_battler.ai_profile = str(_battle_context.get("ai_profile", "")).strip_edges().to_lower()
	if bool(_battle_context.get("is_dojo_training", false)):
		var enc_exp_mult: float = 1.0
		if _battle_context.has("encounter") and _battle_context["encounter"] is Dictionary:
			enc_exp_mult = maxf(0.1, float((_battle_context["encounter"] as Dictionary).get("bonus_exp_multiplier", 1.0)))
		var exp_mult: float = maxf(0.1, float(_battle_context.get("bonus_exp_multiplier", enc_exp_mult)))
		battle_controller.base_exp_reward = int(round(float(battle_controller.base_exp_reward) * exp_mult))
		battle_controller.base_prize_money = 0
	elif battle_controller.is_simulated_bout and bool(_battle_context.get("is_battle_tower", false)):
		battle_controller.base_exp_reward = 0
		battle_controller.base_prize_money = 0

	# Extinction Mode: First-Encounter-Per-Zone catch eligibility tracking
	var is_wild_or_leg := (mode == "wild" or is_legendary_ctx)
	if is_wild_or_leg and not battle_controller.is_simulated_bout:
		var enc_zone := str(_battle_context.get("extinction_zone_id", _battle_context.get("zone_id", ctx_habitat))).strip_edges().to_lower()
		if enc_zone.is_empty():
			enc_zone = GameState.current_zone_id
		_battle_context["extinction_zone_id"] = enc_zone
		if GameState.is_extinction_mode:
			var is_first_enc := GameState.register_extinction_wild_encounter(enc_zone, false)
			_battle_context["extinction_catch_allowed"] = is_first_enc

	# Resolve authoritative BattleFormat via BattleConfig (strictly gating STORY_TRIO_BOSS_1V3 to scripted story bosses!)
	var second_player_idx: int = _find_next_alive_party_index([_active_party_idx])
	var alive_p_cnt: int = 2 if second_player_idx >= 0 else 1
	active_battle_format = BattleConfig.resolve_battle_format(_battle_context, alive_p_cnt, maxi(1, _trainer_roster.size()))
	var can_run_doubles: bool = (active_battle_format == BattleConfig.BattleFormat.DOUBLES_2V2)
	var is_story_trio_1v3: bool = (active_battle_format == BattleConfig.BattleFormat.STORY_TRIO_BOSS_1V3)

	if is_instance_valid(tactical_swap_wheel):
		# Tab selects a head during Tri-Core fights. Bench portraits still switch partners.
		tactical_swap_wheel.disable_tab_hotkey = can_run_doubles or is_story_trio_1v3

	battle_controller.suppress_auto_faint_end = (can_run_doubles or is_story_trio_1v3)
	if is_instance_valid(battle_hud):
		battle_hud.reset_bottom_bar()
	battle_controller.start_battle(player_battler, enemy_battler, battle_hud)

	# Apply Ultra Necrozma Boss Aura-boosted all stats AFTER start_battle() so stat_stages are never cleared!
	if is_instance_valid(enemy_battler) and (bool(_battle_context.get("is_ultra_necrozma_boss", false)) or int(_battle_context.get("aura_boost_all_stats", 0)) > 0):
		var boost_amt := maxi(1, int(_battle_context.get("aura_boost_all_stats", 1)))
		for st_k: String in ["atk", "def", "sp_atk", "sp_def", "spd"]:
			enemy_battler.stat_stages[st_k] = clampi(int(enemy_battler.stat_stages.get(st_k, 0)) + boost_amt, -6, 6)
		enemy_battler.stat_stages_changed.emit(enemy_battler.stat_stages.duplicate())
		if bool(_battle_context.get("is_ultra_necrozma_boss", false)):
			_play_ultra_burst_screen_flash()
			enqueue_battle_toast("ULTRA BURST! ULTRA NECROZMA'S AURA BOOSTED ALL STATS!", Color(0.11, 0.12, 0.16, 0.96), Color("#FFE860"), Color("#FFF8DC"), 3.6)

	var active_p_list: Array[ArenaBattler] = [player_battler]
	var active_e_list: Array[ArenaBattler] = [enemy_battler]
	if is_story_trio_1v3:
		var trio_nodes := BattleConfig.build_default_trio_boss_nodes(_battle_context)
		_trio_boss_title = str(_battle_context.get("trio_boss_title", _battle_context.get("boss_name", "TRI-CORE SOVEREIGN"))).to_upper()
		_trio_boss_role_labels = []
		active_e_list.clear()
		for ti in range(3):
			var eb := enemy_battlers[ti]
			eb.reset_primal_awakening()
			eb.reset_boss_shield()
			var hydrated_t := _load_enemy_into_battler(eb, trio_nodes[ti], "")
			if ti < _enemy_slot_dicts.size():
				_enemy_slot_dicts[ti] = hydrated_t
			_trio_boss_role_labels.append(str(trio_nodes[ti].get("trio_part_role", BattleConfig.TRIO_SLOT_ROLES[ti])))
			if not eb.is_in_group("enemy_battlers"):
				eb.add_to_group("enemy_battlers")
			battle_controller.register_extra_battler(eb)
			eb.on_switch_in()
			active_e_list.append(eb)
		enemy_battler = enemy_battlers[1]
		_active_enemy_dict = _enemy_slot_dicts[1]
		_enemy_hp_trail = float(enemy_battler.hp)
		battle_controller.enemy_battler = enemy_battler
		battle_hud.bind_battlers(player_battler, enemy_battler)
		_trainer_next_reserve_idx = 3
		battle_controller.enemy_roster_remaining = 0
	elif can_run_doubles:
		var p1 := player_battlers[1]
		p1.party_index = second_player_idx
		p1.sync_from_party(second_player_idx)
		p1.reset_move_cooldowns()
		p1.reset_primal_awakening()
		p1.moves = _build_moves_for_battler(p1)
		if not p1.is_in_group("player_battlers"):
			p1.add_to_group("player_battlers")
		battle_controller.register_extra_battler(p1)
		p1.on_switch_in()
		active_p_list.append(p1)

		var e1 := enemy_battlers[1]
		e1.reset_primal_awakening()
		e1.reset_boss_shield()
		var d1 := _load_enemy_into_battler(e1, _trainer_roster[1], "")
		_enemy_slot_dicts[1] = d1
		if not e1.is_in_group("enemy_battlers"):
			e1.add_to_group("enemy_battlers")
		battle_controller.register_extra_battler(e1)
		e1.on_switch_in()
		active_e_list.append(e1)
		_trainer_next_reserve_idx = 2
		battle_controller.enemy_roster_remaining = maxi(0, _trainer_roster.size() - 2)
	else:
		_trainer_next_reserve_idx = 1

	if is_instance_valid(pb_engine):
		var p_slots_cnt: int = 2 if can_run_doubles else 1
		var e_slots_cnt: int = 3 if is_story_trio_1v3 else (2 if can_run_doubles else 1)
		var p_rigs: Array[BattleFighterNode] = hd2d_stage.get_fighter_rigs(true, p_slots_cnt) if is_instance_valid(hd2d_stage) else []
		var e_rigs: Array[BattleFighterNode] = hd2d_stage.get_fighter_rigs(false, e_slots_cnt) if is_instance_valid(hd2d_stage) else []
		var team_sz: int = maxi(GameState.party.size(), maxi(1, _trainer_roster.size()))
		var is_wild_timer: bool = (mode == "wild" and not is_legendary_ctx and not is_story_trio_1v3)
		var match_dur: float = float(_battle_context.get("match_duration_sec", PBRankedArenaEngine.resolve_match_duration(team_sz, is_wild_timer)))
		pb_engine.setup_format_match(active_p_list, active_e_list, active_battle_format, match_dur, p_rigs, e_rigs, is_wild_timer)
		var tb_lv: int = enemy_battler.level if is_instance_valid(enemy_battler) else int(_battle_context.get("enemy_level", 80))
		_setup_triple_fusion_boss_if_applicable(tb_lv)
		_refresh_pb_control_buttons()
	if not enemy_battler.hp_changed.is_connected(_on_enemy_hp_changed_phase_check):
		enemy_battler.hp_changed.connect(_on_enemy_hp_changed_phase_check)
	if not player_battler.hp_changed.is_connected(_on_player_hp_changed_audio_check):
		player_battler.hp_changed.connect(_on_player_hp_changed_audio_check)
	if AudioManager != null:
		if not _triple_boss_fusion_id.is_empty():
			var skip_tb_intro := bool(_battle_context.get("skip_intro", false)) or bool(_battle_context.get("no_intro", false))
			if skip_tb_intro:
				AudioManager.bookmark_overworld_bgm()
				AudioManager.play_triple_boss_bgm(_triple_boss_fusion_id, 0.0)
				boss_fight_elapsed_sec = 0.0
				_boss_fight_timer_running = true
			else:
				AudioManager.prepare_triple_boss_intro_audio(_triple_boss_fusion_id)
				_launch_triple_boss_intro_cutin(_triple_boss_fusion_id)
		else:
			var req_battle_bgm := str(_battle_context.get("battle_bgm", "")).strip_edges()
			var fallback_battle_bgm := str(_battle_context.get("battle_bgm_fallback", "")).strip_edges()
			var loaded_battle_bgm: AudioStream = null
			if not req_battle_bgm.is_empty():
				loaded_battle_bgm = OfficialAudioLoaderScript.load_stream("bgm", req_battle_bgm, true)
			if loaded_battle_bgm == null and not fallback_battle_bgm.is_empty():
				loaded_battle_bgm = OfficialAudioLoaderScript.load_stream("bgm", fallback_battle_bgm, true)
			if loaded_battle_bgm != null and AudioManager.has_method("play_bgm"):
				AudioManager.stop_ambient_loop(0.35)
				AudioManager.bookmark_overworld_bgm()
				AudioManager.set_low_hp_alert(false)
				AudioManager.set_battle_intensity("normal")
				AudioManager.current_scenario = AudioManager.resolve_battle_scenario(_battle_context)
				AudioManager.play_bgm(loaded_battle_bgm, true)
			else:
				AudioManager.enter_battle_audio(_battle_context)
	_on_player_hp_changed_audio_check(player_battler.hp, player_battler.max_hp)
	if is_instance_valid(arena_environment):
		arena_environment.apply_habitat(ctx_habitat, ctx_weather, GameState.active_weather == GameState.Weather.NONE)
		if TimeOfDayManager != null:
			var ctx_phase := str(_battle_context.get("time_phase", TimeOfDayManager.current_phase))
			arena_environment.apply_time_of_day(ctx_phase)
		_activate_arena_hazards_from_context()
	if is_instance_valid(enemy_battler) and enemy_battler.is_unstable_chimera:
		_enter_chimera_phase(1)
	_tex_battle_bg = _resolve_battle_bg_texture(ctx_habitat)

	var arena_pres: Dictionary = arena_environment.configure_arena_mode(_battle_context) if is_instance_valid(arena_environment) else ArenaEnvironment.resolve_arena_presentation(_battle_context)
	var show_stadium_crowd: bool = bool(arena_pres.get("show_spectators", false))
	var resolved_arena_mode: String = str(arena_pres.get("arena_mode", "natural"))

	if is_instance_valid(hd2d_stage):
		var ctx_zone := str(_battle_context.get("zone_id", GameState.current_zone_id))
		var atmo: Dictionary = LightingManager.resolve_zone_atmosphere(ctx_zone, ctx_habitat, _battle_context)
		var explicit_arena := str(_battle_context.get("arena_environment_id", _battle_context.get("arena_theme", ""))).strip_edges().to_lower()
		var resolved_theme: String = explicit_arena if LightingManager.VALID_ARENA_THEMES.has(explicit_arena) else str(atmo.get("arena_theme", "meadow_clearing"))
		var resolved_light: String = str(_battle_context.get("lighting_preset", "")).strip_edges().to_upper()
		if resolved_light.is_empty():
			resolved_light = str(atmo.get("lighting_preset", "DAYLIGHT_MORNING"))
		var venue: Array = preload("res://scripts/hd2d/battle_venue.gd").choose(_battle_context, ctx_zone)
		hd2d_stage.location_set = "" if venue.is_empty() else str(venue[0])
		# Indoor sets can use outdoor scenery without inheriting dusk or night.
		hd2d_stage.use_outdoor_clock = not (_battle_context.has("gym_trial_id") or _battle_context.has("league_seat") or _battle_context.has("tower_venue"))
		if not venue.is_empty():
			resolved_theme = str(venue[1])
			resolved_light = str(venue[2])
		hd2d_stage.clear_battle_scars()
		hd2d_stage.set_arena_presentation(show_stadium_crowd, resolved_arena_mode)
		hd2d_stage.apply_arena_theme(resolved_theme, resolved_light)
		var sideline_role := str(_battle_context.get("trainer_role", ""))
		if sideline_role.is_empty():
			sideline_role = str(_battle_context.get("trainer_name", "rival_vex"))
		if _battle_context.has("trainer_look"):
			sideline_role = str(_battle_context.get("archetype_id", sideline_role))
		hd2d_stage.setup_trainers(mode == "trainer", sideline_role, show_stadium_crowd)
		if mode == "trainer" and is_instance_valid(hd2d_stage.enemy_trainer_bb):
			var sideline := hd2d_stage.enemy_trainer_bb
			if _battle_context.has("actor_name"):
				var guest := str(_battle_context.actor_name)
				sideline.set_character_sheet(preload("res://scripts/expedition/cast.gd").named(guest, sideline_role, "island"), 1.72)
			elif _battle_context.has("trainer_look"):
				sideline.dress_as(str(_battle_context.trainer_look))
			sideline.set_facing_dir(Vector2.LEFT)

		# Sync Dynamic Overworld WeatherManager into outdoor battles + PB Ranked hazards!
		var is_outdoor_battle := resolved_theme in ["meadow_clearing", "waterfront_shoreline", "triassic_stadium", "jurassic_canopy"]
		var raw_ow_weather := "clear"
		if _battle_context.has("overworld_weather"):
			raw_ow_weather = str(_battle_context.get("overworld_weather", "clear"))
		elif is_outdoor_battle and WeatherManager != null and not WeatherManager.is_interior_muted:
			raw_ow_weather = WeatherManager.current_weather
		var clean_ow_weather: String = WeatherManager.sanitize_weather(raw_ow_weather) if WeatherManager != null else "clear"
		GameState.active_battle_overworld_weather = clean_ow_weather
		hd2d_stage.apply_overworld_weather(clean_ow_weather)
		if is_instance_valid(battle_hud):
			battle_hud.set_overworld_weather_badge(clean_ow_weather)
		if is_instance_valid(arena_environment):
			var all_active_b: Array[ArenaBattler] = []
			all_active_b.append_array(active_p_list)
			all_active_b.append_array(active_e_list)
			arena_environment.apply_overworld_weather(clean_ow_weather, all_active_b)
		if clean_ow_weather != "clear":
			_show_battle_weather_banner(clean_ow_weather)
	else:
		GameState.active_battle_overworld_weather = "clear"
		if is_instance_valid(battle_hud):
			battle_hud.set_overworld_weather_badge("clear")

	# Bespoke 3-Stage Ultra Rift Entry VFX on Ultra Beast encounters!
	if not bool(_battle_context.get("skip_ultra_rift_entry_vfx", false)) and is_instance_valid(enemy_battler):
		if bool(_battle_context.get("is_ultra_beast", false)) or GameState.is_ultra_beast(enemy_battler.species_id):
			call_deferred("trigger_ultra_rift_entry_vfx")
	_move_banners = [{}, {}]
	_trainer_callouts = [{}, {}]
	_trainer_callout_cooldowns = [0.0, 0.0]
	_trainer_callout_move_counts = [0, 0]
	_floating_popups.clear()
	_ko_stamps.clear()
	_ball_release_particles.clear()
	_ball_release_rings.clear()
	_battle_elapsed_sec = 0.0
	_last_fighter_hp_snapshot.clear()
	_last_fighter_identity_snapshot.clear()
	_speedline_timer = 0.0
	if is_instance_valid(pb_engine):
		for f_init in pb_engine.get_all_fighters():
			if is_instance_valid(f_init) and is_instance_valid(f_init.battler):
				_last_fighter_hp_snapshot[f_init.get_instance_id()] = f_init.battler.hp
				_last_fighter_identity_snapshot[f_init.get_instance_id()] = "%s#%d#%d" % [f_init.battler.species_id, f_init.battler.party_index, f_init.roster_index]
		_auto_collapsed_state = false
		if is_instance_valid(battle_hud):
			battle_hud.set_moves_collapsed(false, true)
		_rebuild_bench_switch_strip()
		_refresh_pb_control_buttons()
	_refresh_sprites()
	_check_battle_entry_primal_reversions()
	_refresh_extinction_catch_ui()
	_load_battle_dialogue_for_context(_battle_context)
	if is_instance_valid(tactical_swap_wheel):
		tactical_swap_wheel.bind_context(player_battler, enemy_battler, _active_party_idx)
	var is_birch_tutorial_battle := bool(_battle_context.get("is_birch_rescue_tutorial", false)) or bool(_battle_context.get("tutorial_cannot_faint", false))
	if is_instance_valid(player_battler):
		player_battler.tutorial_cannot_faint = is_birch_tutorial_battle
		if is_birch_tutorial_battle and not player_battler.tutorial_safety_heal_triggered.is_connected(_on_tutorial_safety_heal):
			player_battler.tutorial_safety_heal_triggered.connect(_on_tutorial_safety_heal)
	if is_birch_tutorial_battle and GameState != null and int(GameState.bag.get("amber_orb", 0)) < 5:
		GameState.bag["amber_orb"] = 5
	if is_instance_valid(battle_tutorial_controller):
		battle_tutorial_controller.set_action_button_refs(_dodge_btn, _guard_btn, _catch_btn)
		battle_tutorial_controller.throw_orb_handler = func() -> void: _on_catch_orb_pressed()
		battle_tutorial_controller.dodge_action_handler = func() -> void:
			if is_instance_valid(pb_engine):
				if pb_engine.trigger_dodge(true, Input.get_vector("move_left", "move_right", "move_up", "move_down")):
					_flash_dock_button(_dodge_btn, Color("#4CE6FF"))
					_refresh_pb_control_buttons()
		battle_tutorial_controller.guard_action_handler = func() -> void:
			if is_instance_valid(pb_engine):
				if pb_engine.trigger_guard(true):
					_flash_dock_button(_guard_btn, Color("#F4A236"))
					_refresh_pb_control_buttons()
					if is_instance_valid(battle_tutorial_controller):
						battle_tutorial_controller.notify_player_guarded()
		battle_tutorial_controller.attach_to_battle(_battle_context, player_battler, enemy_battler, battle_hud, arena_environment)
	var shiny_tag := " ✦SHINY" if enemy_battler.is_shiny else ""
	var alpha_tag := " ⚡ALPHA" if enemy_battler.is_alpha else ""
	var intro_msg: String
	if is_story_trio_1v3:
		intro_msg = "STORY TRIO BOSS: %s (Left Head, Center Core & Right Head)!" % _trio_boss_title
	elif mode == "trainer":
		var t_name := str(_battle_context.get("trainer_name", "Trainer"))
		if can_run_doubles:
			intro_msg = "%s challenged you to a 2v2! (%s & %s)" % [t_name, enemy_battlers[0].display_name, enemy_battlers[1].display_name]
		else:
			intro_msg = "%s sent out %s (Lv.%d)!" % [t_name, enemy_battler.display_name, enemy_battler.level]
	else:
		intro_msg = "%s%s (Lv.%d) appeared!" % ["Wild" + alpha_tag + shiny_tag + " " if not enemy_battler.display_name.begins_with("Wild") else "", enemy_battler.display_name, enemy_battler.level]
	# Back-Strike Initiative: 1.5x catch rate bonus + 1.5s opening stun on the wild creature!
	var enc_ctx_dict: Dictionary = (_battle_context.get("encounter", {}) as Dictionary) if (_battle_context.get("encounter") is Dictionary) else {}
	var is_back_strike: bool = bool(_battle_context.get("is_back_strike", enc_ctx_dict.get("is_back_strike", false)))
	back_strike_catch_mult = 1.5 if is_back_strike else 1.0
	back_strike_opening_stun_applied = false
	if is_back_strike and mode != "trainer" and is_instance_valid(pb_engine) and not pb_engine.enemy_fighters.is_empty():
		var ef0 := pb_engine.enemy_fighters[0]
		if is_instance_valid(ef0):
			var stun_sec: float = maxf(1.5, float(_battle_context.get("opening_stun_sec", 1.5)))
			ef0.set_fighter_state(BattleFighterNode.FighterState.STAGGERED, stun_sec)
			ef0.hit_stun_timer = maxf(ef0.hit_stun_timer, stun_sec)
			back_strike_opening_stun_applied = true
			intro_msg = "BACK-STRIKE! %s caught off-guard (1.5s Stun • 1.5x Catch Rate)!" % enemy_battler.display_name
			if AudioManager != null:
				AudioManager.play_combat_sfx("hit_crit", 0.0)
	if is_instance_valid(enemy_battler) and enemy_battler.is_alpha:
		# Distinct low-pitched Alpha roar SFX & camera pressure pulse on encounter (stacks cleanly with Shiny star-burst!)
		if AudioManager != null:
			AudioManager.play_sfx("primal_awaken", -0.25, -4.5, "SFX_BATTLE")
		if is_instance_valid(hd2d_stage):
			hd2d_stage.add_shake(0.18, 0.24)
			hd2d_stage.add_impact_zoom(0.28)
	if is_instance_valid(enemy_battler) and AnomalyVariantDB.is_valid_variant(enemy_battler.anomaly_variant):
		_trigger_anomaly_battle_intro(enemy_battler, false)
	elif is_instance_valid(player_battler) and AnomalyVariantDB.is_valid_variant(player_battler.anomaly_variant):
		_trigger_anomaly_battle_intro(player_battler, true)
	_setup_roamer_battle_if_applicable()
	var catch_state := GameState.can_use_catch_orb_in_battle(_battle_context)
	if not str(catch_state.get("notice", "")).is_empty():
		intro_msg += "  [%s]" % str(catch_state["notice"])
	_set_log(intro_msg)


func _show_battle_weather_banner(weather_id: String) -> void:
	## Routes active weather banner into BattleHUD.TopBannerStackVBox so GRASSY ARENA [F],
	## TROPICAL RAIN banner, and encounter toast stack cleanly in one VBoxContainer with ZERO overlap!
	var old_marker := get_node_or_null("BattleWeatherBannerLayer")
	if is_instance_valid(old_marker):
		remove_child(old_marker)
		old_marker.queue_free()
	var msg: String = WeatherManager.get_weather_battle_banner(weather_id, TrainerSettings != null and TrainerSettings.is_turn_based_battle()) if WeatherManager != null else ""
	if msg.is_empty():
		if is_instance_valid(battle_hud):
			battle_hud.clear_weather_banner()
		return
	var accent: Color = WeatherManager.get_weather_banner_color(weather_id) if WeatherManager != null else Color("#F4A236")
	var w_tex := ZoneBannerRibbon.get_weather_icon_texture(weather_id)

	# Keep lightweight marker node alive while banner is active for QA check compatibility
	var marker := Node.new()
	marker.name = "BattleWeatherBannerLayer"
	add_child(marker)

	if is_instance_valid(battle_hud) and battle_hud.has_method("show_weather_banner"):
		battle_hud.show_weather_banner(weather_id, msg, accent, w_tex, 3.2, func() -> void:
			if is_instance_valid(marker):
				marker.queue_free()
		)


func _resolve_battle_bg_texture(habitat_id: String) -> Texture2D:
	var h := ("%s %s" % [habitat_id, GameState.current_zone_id]).to_lower()
	var bg_path := "res://assets/battle_bg/basalt_haven.png"
	if h.contains("citadel") or h.contains("observatory") or h.contains("council") or h.contains("sanctuary") or h.contains("spire") or h.contains("apex"):
		bg_path = "res://assets/battle_bg/epoch_citadel.png"
	elif h.contains("caldera") or h.contains("volcan") or h.contains("magma") or h.contains("lava") or h.contains("sparkcrag") or h.contains("drakeperch"):
		bg_path = "res://assets/battle_bg/caldera.png"
	elif h.contains("route") or h.contains("cycad") or h.contains("canopy") or h.contains("fern") or h.contains("verdant") or h.contains("marsh"):
		bg_path = "res://assets/battle_bg/route_1.png"
	if ResourceLoader.exists(bg_path):
		return ResourceLoader.load(bg_path) as Texture2D
	return null


func _resolve_encounter_shininess(encounter_data: Dictionary, ctx: Dictionary = {}) -> bool:
	## Resolves final enemy shininess respecting `shiny_locked`, save-file destined shiny legendary,
	## pre-rolled `is_shiny` (overworld / spawn_data / explicit override), and `bonus_shiny_rolls`.
	var shiny_locked: bool = bool(encounter_data.get("shiny_locked", ctx.get("shiny_locked", false)))
	if shiny_locked:
		return false
	var sp_id: String = str(encounter_data.get("species_id", ctx.get("species_id", ctx.get("enemy_species_id", "")))).strip_edges().to_lower()
	if not sp_id.is_empty() and GameState != null and GameState.has_method("is_destined_shiny_legendary") and GameState.is_destined_shiny_legendary(sp_id):
		return true
	if bool(encounter_data.get("is_shiny", false)) or bool(ctx.get("is_shiny", false)):
		return true
	if encounter_data.has("is_shiny"):
		return false
	if ctx.get("spawn_data") is Dictionary and (ctx["spawn_data"] as Dictionary).has("is_shiny"):
		return bool((ctx["spawn_data"] as Dictionary)["is_shiny"])
	if ctx.has("is_shiny"):
		return bool(ctx["is_shiny"])
	if sp_id == ChonkSpeciesDB.SPECIES_ID and (bool(encounter_data.get("is_static", false)) or bool(ctx.get("is_static", false))):
		return ChonkSpeciesDB.roll_static_shiny()
	var bonus_rolls: int = int(encounter_data.get("bonus_shiny_rolls", ctx.get("bonus_shiny_rolls", 0)))
	var is_leg: bool = (
		bool(encounter_data.get("is_legendary", false))
		or bool(ctx.get("is_legendary", false))
		or bool(ctx.get("is_legendary_encounter", false))
		or (not sp_id.is_empty() and GameState != null and (GameState.LEGENDARY_SHINY_POOL.has(sp_id) or GameState.is_legendary_species(sp_id)))
	)
	if is_leg and GameState != null and GameState.has_method("roll_legendary_shiny"):
		return GameState.roll_legendary_shiny(sp_id, 0)
	return GameState.roll_is_shiny(bonus_rolls, not shiny_locked)


func setup_enemy_battler(encounter_data: Dictionary) -> void:
	## Configures the active enemy_battler directly from encounter_data (`species_id`, optional
	## `level`, `is_shiny`, `shiny_locked`, `bonus_shiny_rolls`), syncs sprites/HUD/3D fighters,
	## and plays the Gen 5 shiny entry sparkle burst + crystalline chime when shiny.
	var species_id: String = str(encounter_data.get("species_id", "microrapt")).strip_edges().to_lower()
	var shiny_locked: bool = bool(encounter_data.get("shiny_locked", false))
	var bonus_rolls: int = int(encounter_data.get("bonus_shiny_rolls", 0)) # e.g., +1 for Chrono-Rift

	var is_shiny: bool = false
	if shiny_locked:
		is_shiny = false
	elif GameState != null and GameState.has_method("is_destined_shiny_legendary") and GameState.is_destined_shiny_legendary(species_id):
		is_shiny = true
	elif encounter_data.has("is_shiny"):
		is_shiny = bool(encounter_data["is_shiny"])
	elif GameState != null and GameState.has_method("roll_legendary_shiny") and (bool(encounter_data.get("is_legendary", false)) or GameState.LEGENDARY_SHINY_POOL.has(species_id) or GameState.is_legendary_species(species_id)):
		is_shiny = GameState.roll_legendary_shiny(species_id, 0)
	else:
		is_shiny = GameState.roll_is_shiny(bonus_rolls, not shiny_locked)

	var lv: int = int(encounter_data.get("level", -1))
	if lv > 0 and GameState != null and GameState.has_method("get_ng_plus_scaled_level"):
		lv = GameState.get_ng_plus_scaled_level(lv)
	var hydrated: Dictionary = enemy_battler.load_species(species_id, is_shiny, lv, encounter_data)
	hydrated["is_shiny"] = is_shiny
	_active_enemy_dict = hydrated
	if _enemy_slot_dicts.size() < 2:
		_enemy_slot_dicts = [{}, {}, {}]
	_enemy_slot_dicts[0] = hydrated
	enemy_battler.moves = _build_moves_for_battler(enemy_battler)
	_enemy_hp_trail = float(enemy_battler.hp)

	if is_instance_valid(pb_engine) and not pb_engine.enemy_fighters.is_empty() and is_instance_valid(pb_engine.enemy_fighters[0]):
		pb_engine.enemy_fighters[0].bind_battler(enemy_battler, -1, 0)
	if is_instance_valid(battle_hud):
		battle_hud.bind_battlers(player_battler, enemy_battler)
	_refresh_sprites()

	if is_shiny:
		shiny_entrances_triggered += 1
		MesozoicVFXManager.play_shiny_entry_vfx(enemy_battler, self)
		MesozoicVFXManager.play_shiny_chime_sfx(self)


func _load_enemy_from_dict(mon: Dictionary, prefix: String) -> void:
	var hydrated := _load_enemy_into_battler(enemy_battlers[0], mon, prefix)
	_active_enemy_dict = hydrated
	if _enemy_slot_dicts.size() < 2:
		_enemy_slot_dicts = [{}, {}, {}]
	_enemy_slot_dicts[0] = hydrated
	_enemy_hp_trail = float(enemy_battlers[0].hp)
	_last_enemy_hp_target = enemy_battlers[0].hp


func _load_enemy_into_battler(target_b: ArenaBattler, mon: Dictionary, prefix: String) -> Dictionary:
	var hydrated: Dictionary = mon.duplicate(true)
	var sp_id := str(hydrated.get("species_id", "cycylo")).to_lower()
	var lv := clampi(int(hydrated.get("level", 5)), 1, GameState.MAX_LEVEL)
	if GameState != null and GameState.ng_plus_cycle > 0 and GameState.ng_plus_scaled_challenge and not bool(hydrated.get("_ng_plus_scaled", false)):
		lv = GameState.get_ng_plus_scaled_level(lv)
		hydrated["level"] = lv
		hydrated["_ng_plus_scaled"] = true
		if hydrated.has("base_stats"):
			GameState._recalculate_member_stats(hydrated)
	if not hydrated.has("max_hp") or not hydrated.has("types"):
		var base_mon := GameState.create_creature(sp_id, lv)
		for k in base_mon.keys():
			if not hydrated.has(k):
				hydrated[k] = base_mon[k]
	target_b.species_id = sp_id
	var base_name := str(hydrated.get("display_name", target_b.species_id.capitalize()))
	target_b.display_name = ("%s %s" % [prefix, base_name]).strip_edges() if not prefix.is_empty() and not base_name.begins_with(prefix) else base_name
	target_b.level = lv
	target_b.max_hp = maxi(1, int(hydrated.get("max_hp", 40)))
	var restore_condition := bool(hydrated.get("is_roamer", false)) or bool(hydrated.get("_withdrawn", false))
	if restore_condition and hydrated.has("hp"):
		target_b.hp = clampi(int(hydrated.get("hp", target_b.max_hp)), 1, target_b.max_hp)
	else:
		target_b.hp = target_b.max_hp
	target_b.atk = maxi(1, int(hydrated.get("atk", 20)))
	target_b.def = maxi(1, int(hydrated.get("def", 20)))
	target_b.sp_atk = maxi(1, int(hydrated.get("sp_atk", 20)))
	target_b.sp_def = maxi(1, int(hydrated.get("sp_def", 20)))
	target_b.spd = maxi(1, int(hydrated.get("spd", 20)))
	target_b.is_shiny = bool(hydrated.get("is_shiny", false))
	target_b.is_alpha = bool(hydrated.get("is_alpha", false))
	target_b.is_shadow = bool(hydrated.get("is_shadow", false)) or ExclusiveAnomaliesDB.is_shadow_species(sp_id) or ExclusiveAnomaliesDB.is_shadow_species(str(hydrated.get("current_form_id", "")))
	target_b.set_shadow_aura_active(target_b.is_shadow)
	target_b.anomaly_variant = AnomalyVariantDB.resolve_effective_variant(hydrated)
	target_b.purified_eclipse = bool(hydrated.get("purified_eclipse", false))
	target_b.is_triple_fused = bool(hydrated.get("is_triple_fused", false))
	target_b.is_unstable_chimera = bool(hydrated.get("is_unstable_chimera", false))
	target_b.boss_hp_segments = maxi(1, int(hydrated.get("boss_hp_segments", 3 if target_b.is_unstable_chimera else 1)))
	target_b.types.clear()
	for t in hydrated.get("types", ["Normal"]):
		target_b.types.append(str(t))
	target_b.held_item = str(hydrated.get("held_item", ""))
	target_b.current_form_id = str(hydrated.get("current_form_id", ""))
	target_b.ability = str(hydrated.get("ability", ""))
	var anom_ab_e := AnomalyVariantDB.get_ability_override(target_b.anomaly_variant)
	if not anom_ab_e.is_empty():
		target_b.ability = anom_ab_e
	if restore_condition and not str(hydrated.get("status", "")).strip_edges().is_empty():
		target_b.status = ArenaBattler.parse_status_value(hydrated.get("status", ""))
	else:
		target_b.status = ArenaBattler.StatusCondition.NONE
	target_b.state = ArenaBattler.State.IDLE
	target_b._source_ivs = (hydrated["ivs"] as Dictionary).duplicate(true) if (hydrated.get("ivs") is Dictionary) else {}
	target_b._source_evs = (hydrated["evs"] as Dictionary).duplicate(true) if (hydrated.get("evs") is Dictionary) else {}
	target_b._source_nature = str(hydrated.get("nature", "hardy"))
	target_b._source_nature_override = str(hydrated.get("nature_stat_override", ""))
	target_b.reset_primal_awakening()
	target_b.reset_battle_ability_state()
	target_b.reset_move_cooldowns()
	var loaded_moves: Array[MoveVFXData] = []
	for raw_mid in hydrated.get("moves", []):
		var mv := MoveDatabase.get_move(str(raw_mid))
		if mv != null:
			loaded_moves.append(mv)
	target_b.moves = loaded_moves if not loaded_moves.is_empty() else _build_enemy_moves(target_b)
	return hydrated


func _on_doubles_slot_fainted(fainted_b: ArenaBattler, is_player_side: bool, slot_idx: int) -> void:
	# This signal is connected to every slot, including the two singles leads.
	if is_instance_valid(pb_engine) and not is_turn_based_mode():
		pb_engine.notify_slot_fainted(is_player_side, slot_idx)
	if AudioManager != null and is_instance_valid(fainted_b) and not fainted_b.species_id.is_empty():
		AudioManager.play_faint_cry({"species_id": fainted_b.species_id, "current_form_id": fainted_b.current_form_id})
	if is_instance_valid(hd2d_stage) and is_instance_valid(pb_engine):
		var flist := pb_engine.player_fighters if is_player_side else pb_engine.enemy_fighters
		var fxz := flist[slot_idx].arena_pos_xz if slot_idx < flist.size() and is_instance_valid(flist[slot_idx]) else Vector2.ZERO
		hd2d_stage.stamp_battle_scar(fxz, 1.15, Color(1.0, 0.36, 0.18))
		if pb_engine.is_doubles() and slot_idx < flist.size() and not is_turn_based_mode():
			_recall(flist[slot_idx], _ball_for(flist[slot_idx]), "%s FAINTED!" % fainted_b.display_name.to_upper())
		hd2d_stage.trigger_crowd_cheer(1.38, "ko")
		var ko_scr := hd2d_stage.project_fighter_screen_pos(fxz, 1.35)
		_ko_stamps.append({ "pos": ko_scr, "life": 1.15, "max_life": 1.15 })
		if TrainerSettings == null or not TrainerSettings.calm_camera:
			_speedline_timer = maxf(_speedline_timer, 0.32)
	if _battle_over or not is_instance_valid(pb_engine) or not pb_engine.is_multi_enemy_format():
		return

	if pb_engine.is_story_trio_boss():
		if is_player_side:
			# Standard player faint handling when facing a 1v3 Story Trio Boss
			_player_kos_this_battle += 1
			if is_instance_valid(fainted_b) and fainted_b.party_index >= 0 and fainted_b.party_index < GameState.party.size():
				GameState.party[fainted_b.party_index]["hp"] = 0
				_on_player_unit_fainted(GameState.party[fainted_b.party_index], fainted_b.party_index)
			var next_p_1v3 := _find_first_alive_party_index()
			if next_p_1v3 >= 0:
				if is_turn_based_mode() and is_instance_valid(classic_turn_controller):
					_awaiting_faint_switch = true
					classic_turn_controller.open_forced_faint_switch(0)
				else:
					_switch_to_party_member(next_p_1v3)
			else:
				battle_controller.handle_defeat()
			return
		if is_instance_valid(combat_juice):
			var brk_f: Object = pb_engine.enemy_fighters[slot_idx] if slot_idx < pb_engine.enemy_fighters.size() else null
			combat_juice.impact(brk_f, CombatJuice.HITSTOP_EPIC, CombatJuice.TRAUMA_EPIC)
		trigger_battle_dialogue_mid("on_apex_part_break")
		var alive_trio_parts := 0
		for ef in pb_engine.enemy_fighters:
			if is_instance_valid(ef) and ef.is_alive():
				alive_trio_parts += 1
		if alive_trio_parts <= 0:
			battle_controller.enemy_roster_remaining = 0
			battle_controller.handle_victory()
		else:
			var part_lbl := _trio_boss_role_labels[slot_idx] if slot_idx < _trio_boss_role_labels.size() else "BOSS PART"
			_set_log("%s shattered! (%d Trio parts remaining!)" % [part_lbl, alive_trio_parts])
			if alive_trio_parts == 1 and AudioManager != null:
				AudioManager.set_battle_intensity("final_creature")
			pb_engine.cycle_enemy_target()
		return

	if is_player_side:
		_player_kos_this_battle += 1
		if is_instance_valid(fainted_b) and fainted_b.party_index >= 0 and fainted_b.party_index < GameState.party.size():
			GameState.party[fainted_b.party_index]["hp"] = 0
			_on_player_unit_fainted(GameState.party[fainted_b.party_index], fainted_b.party_index)
		# Collect currently active alive party indices so we never send out a duplicate slot
		var exclude_idxs: Array[int] = []
		for pf in pb_engine.player_fighters:
			if is_instance_valid(pf) and pf.is_alive() and is_instance_valid(pf.battler):
				exclude_idxs.append(pf.battler.party_index)
		var next_p := _find_next_alive_party_index(exclude_idxs)
		if next_p >= 0:
			if is_turn_based_mode() and is_instance_valid(classic_turn_controller):
				_awaiting_faint_switch = true
				classic_turn_controller.open_forced_faint_switch(slot_idx)
				return
			fainted_b.reset_primal_awakening()
			fainted_b.party_index = next_p
			fainted_b.sync_from_party(next_p)
			fainted_b.reset_move_cooldowns()
			fainted_b.moves = _build_moves_for_battler(fainted_b)
			fainted_b.turn_based_mode = is_turn_based_mode()
			fainted_b.pb_ranked_rules_enabled = not is_turn_based_mode()
			fainted_b.on_switch_in()
			if slot_idx < pb_engine.player_fighters.size():
				pb_engine.player_fighters[slot_idx].bind_battler(fainted_b, next_p, slot_idx)
				pb_engine.start_slot_switch_cooldown(pb_engine.player_fighters[slot_idx])
			if is_turn_based_mode():
				classic_turn_controller.on_battler_switched_in(fainted_b, true, slot_idx)
				if classic_turn_controller.is_executing_turn:
					classic_turn_controller._pending_sendout_announce.append("Go! %s!" % fainted_b.display_name.to_upper())
			_refresh_sprites()
			if slot_idx < pb_engine.player_fighters.size():
				_present_entry(pb_engine.player_fighters[slot_idx], 0.0 if is_turn_based_mode() else BallExchange.RETURN_SEC)
			_rebuild_bench_switch_strip()
			if pb_engine.focused_player_slot == slot_idx:
				_on_pb_focus_slot_changed(slot_idx)
			_set_log("Go! %s stepped into Slot %d!" % [fainted_b.display_name, slot_idx + 1])
			return
		# Check if partner slot is still alive; if all wiped -> defeat
		var any_p_alive := false
		for pf in pb_engine.player_fighters:
			if is_instance_valid(pf) and pf.is_alive():
				any_p_alive = true
				break
		if not any_p_alive:
			battle_controller.handle_defeat()
		else:
			pb_engine.swap_player_focus()
	else:
		# Enemy slot fainted in 2v2: mark its roster slot 0 HP and send the next alive non-active reserve!
		var fainted_r_idx := _trainer_roster_idx if (slot_idx == 0) else int(pb_engine.enemy_fighters[slot_idx].get_meta("roster_idx", slot_idx)) if (slot_idx < pb_engine.enemy_fighters.size() and is_instance_valid(pb_engine.enemy_fighters[slot_idx])) else slot_idx
		if fainted_r_idx >= 0 and fainted_r_idx < _trainer_roster.size():
			_trainer_roster[fainted_r_idx]["hp"] = 0
		var active_enemy_r_idxs: Array[int] = []
		for ei_chk in range(pb_engine.enemy_fighters.size()):
			var ef_chk := pb_engine.enemy_fighters[ei_chk]
			if ei_chk != slot_idx and is_instance_valid(ef_chk) and ef_chk.is_alive():
				var r_active := _trainer_roster_idx if (ei_chk == 0) else int(ef_chk.get_meta("roster_idx", ei_chk))
				active_enemy_r_idxs.append(r_active)
		var next_r_idx := -1
		for scan_off in range(_trainer_roster.size()):
			var cand_ri := (_trainer_next_reserve_idx + scan_off) % maxi(1, _trainer_roster.size())
			if cand_ri < _trainer_roster.size() and not active_enemy_r_idxs.has(cand_ri) and int((_trainer_roster[cand_ri] as Dictionary).get("hp", 1)) > 0:
				next_r_idx = cand_ri
				break
		if next_r_idx >= 0:
			var next_mon: Dictionary = _trainer_roster[next_r_idx]
			_trainer_next_reserve_idx = mini(_trainer_roster.size(), maxi(_trainer_next_reserve_idx, next_r_idx + 1))
			if slot_idx == 0:
				_trainer_roster_idx = next_r_idx
			var alive_bench_left := 0
			for ri_b in range(_trainer_roster.size()):
				if ri_b != next_r_idx and not active_enemy_r_idxs.has(ri_b) and int((_trainer_roster[ri_b] as Dictionary).get("hp", 1)) > 0:
					alive_bench_left += 1
			battle_controller.enemy_roster_remaining = alive_bench_left
			fainted_b.reset_primal_awakening()
			var hydrated := _load_enemy_into_battler(fainted_b, next_mon, "")
			if slot_idx < _enemy_slot_dicts.size():
				_enemy_slot_dicts[slot_idx] = hydrated
			fainted_b.turn_based_mode = is_turn_based_mode()
			fainted_b.pb_ranked_rules_enabled = not is_turn_based_mode()
			fainted_b.on_switch_in()
			if slot_idx < pb_engine.enemy_fighters.size():
				pb_engine.enemy_fighters[slot_idx].set_meta("roster_idx", next_r_idx)
				pb_engine.enemy_fighters[slot_idx].bind_battler(fainted_b, -1, slot_idx)
				pb_engine.start_slot_switch_cooldown(pb_engine.enemy_fighters[slot_idx])
			if is_turn_based_mode():
				classic_turn_controller.on_battler_switched_in(fainted_b, false, slot_idx)
				classic_turn_controller.on_enemy_trainer_sendout_finished(fainted_b.display_name, slot_idx)
			_refresh_sprites()
			if slot_idx < pb_engine.enemy_fighters.size():
				_present_entry(pb_engine.enemy_fighters[slot_idx], 0.0 if is_turn_based_mode() else BallExchange.RETURN_SEC)
			if _is_major_boss_battle() and alive_bench_left <= 0:
				if AudioManager != null:
					AudioManager.set_battle_intensity("final_creature")
				var send_out_q := str(_battle_context.get("ace_send_out_quote", "")).strip_edges()
				if not send_out_q.is_empty():
					trigger_superboss_ace_toast(false, true, send_out_q, false)
				elif _has_boss_ace_toast_eligible() and not _superboss_ace_toast_fired:
					trigger_boss_ace_toast(false)
			_announce_switch("%s sent out %s!" % [str(_battle_context.get("trainer_name", "Trainer")), fainted_b.display_name])
			return
		var alive_enemies := 0
		for ef in pb_engine.enemy_fighters:
			if is_instance_valid(ef) and ef.is_alive():
				alive_enemies += 1
		if alive_enemies == 1 and _is_major_boss_battle() and AudioManager != null:
			AudioManager.set_battle_intensity("final_creature")
		if alive_enemies <= 0:
			for rm_d in _trainer_roster:
				if rm_d is Dictionary:
					(rm_d as Dictionary)["hp"] = 0
			_trainer_roster_idx = maxi(_trainer_roster_idx, _trainer_roster.size() - 1)
			battle_controller.enemy_roster_remaining = 0
			battle_controller.handle_victory()
		else:
			pb_engine.cycle_enemy_target()


func _run_enemy_ai_turn() -> void:
	var chosen: MoveVFXData = enemy_battler.choose_best_move(player_battler)
	if chosen == null:
		return
	if is_instance_valid(battle_tutorial_controller):
		battle_tutorial_controller.notify_enemy_telegraph()
	var res: Dictionary = enemy_battler.use_move(chosen, player_battler)
	if is_instance_valid(battle_tutorial):
		battle_tutorial.notify_enemy_attack()
	var dmg: int = int(res.get("damage", 0))
	if dmg > 0:
		add_camera_shake(3.0, 0.14)
		_set_log("%s used %s for %d dmg!" % [enemy_battler.display_name, chosen.display_name, dmg])
	else:
		_set_log("%s used %s!" % [enemy_battler.display_name, chosen.display_name])


# A trainer can send out multiple opponents, and the player can change leads.
# Retain each original bar position and merge rewards across the entire fight.
func _record_growth(slot: int, award: Dictionary) -> void:
	if slot < 0 or slot >= GameState.party.size() or award.is_empty():
		return
	var previous: Dictionary = _party_growth.get(slot, {})
	var entry := award.duplicate(true)
	entry.erase("shared_results")
	if not previous.is_empty():
		for key in ["old_level", "old_exp", "old_threshold"]:
			if previous.has(key):
				entry[key] = previous[key]
		for key in ["total", "levels_gained"]:
			entry[key] = int(previous.get(key, 0)) + int(award.get(key, 0))
		var gains: Dictionary = previous.get("stat_gains", {}).duplicate()
		for stat in award.get("stat_gains", {}):
			gains[stat] = int(gains.get(stat, 0)) + int(award.stat_gains[stat])
		entry["stat_gains"] = gains
		entry["learned_moves"] = previous.get("learned_moves", []) + award.get("learned_moves", [])
	_party_growth[slot] = entry


func _on_battle_victory(exp_res: Dictionary, prize_res: Dictionary) -> void:
	if int(prize_res.get("total", 0)) > 0:
		_battle_context["_prize_paid"] = true
	var recipient := int(exp_res.get("party_index", _active_party_idx))
	_record_growth(recipient, exp_res)
	var shared: Dictionary = exp_res.get("shared_results", {})
	for slot in shared:
		_record_growth(int(slot), shared[slot])
	# Award Dojo training bonus EVs on each knocked-out sparring partner
	if bool(_battle_context.get("is_dojo_training", false)):
		var bonus_evs: Variant = _battle_context.get("bonus_ev_yield", {})
		if bonus_evs is Dictionary and not (bonus_evs as Dictionary).is_empty():
			GameState.award_party_evs(_active_party_idx, bonus_evs as Dictionary, false)

	# If fighting a multi-creature 1v1 trainer, mark the fallen slot as 0 HP and send out the next alive roster member
	# (also checks wrapped slots < _trainer_roster_idx so Real-Time tactical swaps never let remaining mons be skipped!).
	var is_doubles_win := is_instance_valid(pb_engine) and pb_engine.is_doubles()
	if not is_doubles_win and not _trainer_roster.is_empty():
		if _trainer_roster_idx >= 0 and _trainer_roster_idx < _trainer_roster.size():
			_trainer_roster[_trainer_roster_idx]["hp"] = 0
		var next_alive_idx := -1
		for scan_i in range(_trainer_roster_idx + 1, _trainer_roster.size()):
			if int((_trainer_roster[scan_i] as Dictionary).get("hp", 1)) > 0:
				next_alive_idx = scan_i
				break
		if next_alive_idx < 0:
			for scan_j in range(0, mini(_trainer_roster_idx, _trainer_roster.size())):
				if int((_trainer_roster[scan_j] as Dictionary).get("hp", 1)) > 0:
					next_alive_idx = scan_j
					break
		if next_alive_idx >= 0:
			if _faint_transition_in_progress and not _recalling_player:
				return
			next_alive_idx = _counter_pick(next_alive_idx)
			_trainer_roster_idx = next_alive_idx
			var alive_rem := 0
			for r_chk in _trainer_roster:
				if int((r_chk as Dictionary).get("hp", 1)) > 0:
					alive_rem += 1
			battle_controller.enemy_roster_remaining = maxi(0, alive_rem - 1)
			battle_controller._battle_ended = false
			# Recoil, contact damage or Destiny Bond can KO both leads in
			# the same action. Finish the recall before replacing either one.
			if _recalling_player:
				_queued_enemy_sendout = next_alive_idx
			else:
				_run_enemy_trainer_next_sendout(_trainer_roster_idx)
			return

	# Chained Phase 2 Boss Encounter (e.g., Volo -> uncatchable Lv. 85 Giratina!)
	var chained_raw: Variant = _battle_context.get("chained_encounter", {})
	if chained_raw is Dictionary and not (chained_raw as Dictionary).is_empty() and not bool(_battle_context.get("_chained_encounter_triggered", false)):
		var ch_cfg: Dictionary = (chained_raw as Dictionary).duplicate(true)
		_battle_context["_chained_encounter_triggered"] = true
		_battle_context.erase("chained_encounter")
		battle_controller.base_prize_money = int(_battle_context.get("_final_phase_prize",battle_controller.base_prize_money))
		_trainer_roster.clear()
		_trainer_roster_idx = 0
		battle_controller.enemy_roster_remaining = 0
		battle_controller._battle_ended = false
		_battle_over = false
		if ch_cfg.has("uncatchable"):
			_battle_context["uncatchable"] = bool(ch_cfg["uncatchable"])
		if ch_cfg.has("allow_catch"):
			_battle_context["allow_catch"] = bool(ch_cfg["allow_catch"])
		_battle_context["is_legendary"] = bool(ch_cfg.get("is_legendary", true))
		var ch_sp := str(ch_cfg.get("species_id", "giratina")).strip_edges().to_lower()
		var ch_lv := clampi(int(ch_cfg.get("level", 85)), 1, GameState.MAX_LEVEL)
		var ch_mon: Dictionary = GameState.create_creature(ch_sp, ch_lv)
		if ch_cfg.get("moves") is Array and not (ch_cfg["moves"] as Array).is_empty():
			ch_mon["moves"] = (ch_cfg["moves"] as Array).duplicate()
		if not str(ch_cfg.get("ability", "")).is_empty():
			ch_mon["ability"] = str(ch_cfg["ability"]).strip_edges().to_lower()
		ch_mon["is_boss"] = true
		_load_enemy_from_dict(ch_mon, "")
		enemy_battler.turn_based_mode = is_turn_based_mode()
		enemy_battler.pb_ranked_rules_enabled = not is_turn_based_mode()
		enemy_battler.on_switch_in()
		if is_instance_valid(pb_engine):
			if not pb_engine.enemy_fighters.is_empty() and is_instance_valid(pb_engine.enemy_fighters[0]):
				pb_engine.enemy_fighters[0].bind_battler(enemy_battler, -1, 0)
			pb_engine.active_enemy_roster_index = 0
			pb_engine.apply_enemy_attack_grace(PBRankedArenaEngine.ENEMY_ATTACK_GRACE_SEC)
			pb_engine.battle_active = not is_turn_based_mode()
		if is_turn_based_mode():
			classic_turn_controller.on_battler_switched_in(enemy_battler, false, 0)
			classic_turn_controller.on_enemy_trainer_sendout_finished(enemy_battler.display_name, 0)
		_enemy_ai_timer = maxf(_enemy_ai_timer, 2.0)
		_set_wild_target_absorbed_hidden(false)
		battle_hud.bind_battlers(player_battler, enemy_battler)
		_refresh_sprites()
		if is_instance_valid(enemy_animator):
			enemy_animator.play_switch_in(Color("#C068FF"))
		add_camera_shake(6.5, 0.35)
		var ch_cry := OfficialAudioLoaderScript.load_stream("cries", ch_sp)
		if ch_cry != null and AudioManager != null and AudioManager.has_method("play_sfx"):
			AudioManager.play_sfx(ch_cry)
		elif AudioManager != null:
			AudioManager.play_cry(ch_sp, 0.92)
		if AudioManager != null:
			AudioManager.set_battle_intensity("final_creature")
		var ch_banner := str(ch_cfg.get("intro_banner", "A DISTORTION TEARS OPEN! %s EMERGES!" % enemy_battler.display_name.to_upper()))
		_set_log(ch_banner)
		trigger_switch_pause(ch_banner, 0.95, false, true)
		return

	_battle_over = true
	if is_instance_valid(classic_turn_controller):
		classic_turn_controller.on_battle_ended()
	victory_celebration_active = true
	_victory_sequence_token += 1
	_wild_ko_post_stun_pending = false
	_revert_all_active_prml_forms()
	clear_all_battle_pauses()
	_restore_simulated_vitals_if_needed()
	_clear_hit_stop()
	if is_instance_valid(tactical_swap_wheel) and tactical_swap_wheel.is_open:
		tactical_swap_wheel.close_wheel(true)
	_dismiss_active_battle_tutorials()
	if AnomalyAudioManager != null and AnomalyAudioManager.has_method("stop_anomaly_boss_bgm"):
		AnomalyAudioManager.stop_anomaly_boss_bgm()
	AudioManager.set_low_hp_alert(false)
	AudioManager.set_battle_intensity("normal")
	if AudioManager != null:
		if not _triple_boss_fusion_id.is_empty():
			last_victory_music_id = "victory_boss"
			AudioManager.play_triple_boss_victory_fanfare(_triple_boss_fusion_id)
		else:
			var v_jingle := "victory_boss" if _is_major_boss_battle() else ("victory_trainer" if str(_battle_context.get("mode", "wild")) == "trainer" else "victory_wild")
			last_victory_music_id = v_jingle
			AudioManager.play_jingle(v_jingle)
	var simulated := GameState.is_simulated_battle(_battle_context)
	var no_story := bool(_battle_context.get("no_story_side_effects", false))
	if not simulated and not no_story:
		var victory_flag_id := str(_battle_context.get("flag_on_victory", "")).strip_edges()
		if not victory_flag_id.is_empty():
			GameState.set_flag(victory_flag_id, true)
		var is_ultra_necrozma_boss := bool(_battle_context.get("is_ultra_necrozma_boss", false)) or bool(_battle_context.get("ultra_burst_boss", false))
		if is_ultra_necrozma_boss:
			GameState.set_flag("ultra_necrozma_defeated", true)
			GameState.set_flag("megalo_tower_necrozma_cleared", true)
			var necro_items := LegendaryFormManager.award_necrozma_prism_kit(GameState)
			if AudioManager != null:
				AudioManager.play_jingle("item_get")
			if not necro_items.is_empty():
				enqueue_battle_toast("VICTORY DROPS: N-SOLARIZER, N-LUNARIZER & ULTRANECROZIUM Z!", Color(0.11, 0.12, 0.16, 0.96), Color("#FFE860"), Color("#FFF8DC"), 4.2)
			_present_ultra_necrozma_victory_dialogue(necro_items)
		if str(_battle_context.get("expansion", "")) == "operation_synapse":
			OperationSynapseManager.finish_hive_battle(_battle_context)
			var syn_echo_id := str(_battle_context.get("echo_id", "")).strip_edges().to_lower()
			var syn_sid := str(_battle_context.get("enemy_species_id", enemy_battler.species_id if is_instance_valid(enemy_battler) else "")).strip_edges().to_lower()
			if _battle_context.has("synapse_spire_id"):
				OperationSynapseManager.resolve_guardian(str(_battle_context.synapse_spire_id), syn_sid)
			elif syn_echo_id == "rift_heart_swarmlord" or syn_sid == "swarmlord":
				OperationSynapseManager.resolve_swarmlord_encounter(false)
			elif not syn_echo_id.is_empty():
				OperationSynapseManager.mark_rift_echo_resolved(syn_echo_id, syn_sid, false)
			else:
				OperationSynapseManager.grant_rift_encounter_drops("vanguard")
	if not simulated and not no_story and str(_battle_context.get("mode", "")) == "trainer":
		var t_id := str(_battle_context.get("trainer_id", ""))
		var t_name := str(_battle_context.get("trainer_name", "")).strip_edges().to_lower()
		if not t_id.is_empty():
			GameState.mark_trainer_defeated(t_id, false)
		if t_id.to_lower().contains("rival_vex") or t_name.contains("rival vex"):
			EpochMedalManager.notify_event("rival_vex_win", { "trainer_id": t_id })
		if bool(_battle_context.get("is_apex_trial", false)) and GameState.active_trial_id.is_empty():
			var tr_id := str(_battle_context.get("trial_id", ""))
			if not tr_id.is_empty():
				GameState.complete_apex_trial(tr_id, true, int(prize_res.get("total", 0)) > 0)
	_close_record(true)
	if _used_tactical_swap_this_battle and _player_kos_this_battle == 0:
		EpochMedalManager.notify_event("perfect_pivot_win", {
			"used_tactical_swap": true,
			"player_kos": 0,
		})
	if not simulated and not no_story and bool(_battle_context.get("is_hidden_grotto_encounter", false)):
		var gid := str(_battle_context.get("grotto_id", "")).strip_edges().to_lower()
		if not gid.is_empty():
			GameState.clear_grotto(gid, true)

	if not _triple_boss_fusion_id.is_empty() and not no_story:
		_boss_fight_timer_running = false
		var party_snap := GameState.snapshot_active_party_species_ids()
		var tb_unlock := GameState.mark_triple_boss_defeated(_triple_boss_fusion_id, not simulated, not simulated, boss_fight_elapsed_sec, party_snap)
		if bool(tb_unlock.get("ok", false)) and not simulated:
			show_triple_boss_unlock_modal(tb_unlock)

	_refresh_sprites()
	if is_expedition_battle:
		_show_expedition_catch_and_swap_bar()
		return

	# Stun-to-Catch at 0 HP for catchable wild / legendary encounters (Real-Time Mode only; Classic Turn-Based faints cleanly)
	var catch_check := GameState.can_use_catch_orb_in_battle(_battle_context)
	if enable_stun_to_catch and not simulated and not is_turn_based_mode() and bool(catch_check.get("allowed", false)):
		is_enemy_stunned_for_catch = true
		stun_to_catch_timer = maxf(0.5, stun_to_catch_duration)
		if is_instance_valid(_catch_btn):
			_catch_btn.visible = true
			_catch_btn.disabled = false
			_catch_btn.text = "STUN-CATCH (%.1fs)" % stun_to_catch_timer
		if is_instance_valid(battle_tutorial_controller):
			battle_tutorial_controller.notify_enemy_stun_catch()
		enemy_stunned_for_catch.emit(stun_to_catch_timer)
	elif is_instance_valid(enemy_animator):
		enemy_animator.play_faint()

	if _party_growth.has(_active_party_idx):
		exp_res = _party_growth[_active_party_idx].duplicate(true)
		var others := _party_growth.duplicate()
		others.erase(_active_party_idx)
		exp_res["shared_results"] = others
	var exp_total: int = int(exp_res.get("total", 0))
	var prize_total: int = int(prize_res.get("total", 0))
	var is_trainer_mode := str(_battle_context.get("mode", "wild")).strip_edges().to_lower() == "trainer"
	var opp_trainer_name := str(_battle_context.get("trainer_name", "")).strip_edges()
	var defeated_sp_name := enemy_battler.display_name if is_instance_valid(enemy_battler) else str(_battle_context.get("species_id", "Opponent")).capitalize()
	if not is_trainer_mode and defeated_sp_name.to_lower().begins_with("wild "):
		defeated_sp_name = defeated_sp_name.substr(5).strip_edges()
	var v_header := ("★ YOU DEFEATED %s! ★" % opp_trainer_name.to_upper()) if (is_trainer_mode and not opp_trainer_name.is_empty()) else ("★ WILD %s FAINTED! ★" % defeated_sp_name.to_upper())
	var loot_lines: Array[String] = []
	if _battle_context.has("hive_guard_for"):
		loot_lines.append("Gate clear! Field Kit > Legendary habitats > Hive Ship")
	if _battle_context.has("hive_rescue_bonus"):
		loot_lines.append("Five nests safe! +10 Rift Biomass")
	var msg_parts: Array[String] = []
	if is_trainer_mode and not opp_trainer_name.is_empty():
		msg_parts.append("You defeated %s!" % opp_trainer_name)
	else:
		msg_parts.append("The wild %s fainted!" % defeated_sp_name)
	if prize_total > 0:
		var coin_tag := " (Amulet Coin ×2!)" if bool(prize_res.get("doubled", false)) else ""
		msg_parts.append("Got %s for winning!%s" % [GameState.format_pokedollars(prize_total), coin_tag])
	if exp_total > 0:
		var egg_tag := " (Lucky Egg!)" if bool(exp_res.get("boosted", false)) else ""
		var party_str := "Your party gained" if GameState.party.size() > 1 else ((str(GameState.party[_active_party_idx].get("display_name", "Your lead")) + " gained") if (_active_party_idx >= 0 and _active_party_idx < GameState.party.size()) else "Gained")
		var party_exp := exp_total
		for share in exp_res.get("shared_results", {}).values():
			party_exp += int(share.get("total", 0))
		msg_parts.append("%s +%d EXP!%s" % [party_str, party_exp, egg_tag])
	if is_instance_valid(enemy_battler) and enemy_battler.is_alpha:
		var enc_a: Dictionary = (_battle_context.get("encounter", {}) as Dictionary) if (_battle_context.get("encounter") is Dictionary) else {}
		var sh_n: int = maxi(1, int(enc_a.get("alpha_relic_shards", _battle_context.get("alpha_relic_shards", 1))))
		var candy_n := str(enc_a.get("alpha_exp_candy_id", _battle_context.get("alpha_exp_candy_id", "exp_candy_m"))).replace("_", " ").to_upper()
		var alpha_line := "Alpha Loot: +%d Relic Shard%s & %s!" % [sh_n, "s" if sh_n > 1 else "", candy_n]
		loot_lines.append(alpha_line)
		msg_parts.append(alpha_line)
	if is_enemy_stunned_for_catch:
		msg_parts.append("STUNNED — THROW POKEBALL [T]!")
	if GameState != null:
		var pickup_res := AbilityManager.roll_post_battle_pickup(GameState.party)
		if bool(pickup_res.get("ok", false)):
			var p_item := str(pickup_res.get("item_id", "potion"))
			var p_finder := str(pickup_res.get("finder", "Companion"))
			GameState.bag[p_item] = int(GameState.bag.get(p_item, 0)) + 1
			var pk_line := "%s picked up a %s!" % [p_finder, p_item.replace("_", " ").to_upper()]
			loot_lines.append(pk_line)
			msg_parts.append(pk_line)
			if is_instance_valid(player_battler):
				AbilityManager.emit_ability_proc(player_battler, "pickup", "+%s" % p_item.replace("_", " ").to_upper())
	if _battle_context.has("tower_venue"):
		var floor_num := int(_battle_context.tower_round)
		v_header = "★ FLOOR %d CLEARED ★" % floor_num
		msg_parts[0] = "Streak %d   •   Next stop, floor %d" % [floor_num, floor_num + 1]
	elif _battle_context.has("cup_seeds"):
		var cup_label := "Catch & Evolve" if _battle_context.is_catch_evolve else "Warden Cup"
		var stage := int(_battle_context.tournament_round)
		v_header = "★ %s  •  %s ★" % [cup_label.to_upper(), ["", "QUARTERFINAL WON", "SEMIFINAL WON", "CHAMPION"][stage]]
		var next := "Trophy earned!" if stage == 3 else "Return to the desk for the %s." % ("semifinal" if stage == 1 else "final")
		msg_parts[0] = "+%d BP    %s" % [_battle_context.bp_reward, next]
	var msg := "  ".join(msg_parts)
	_set_log(msg)
	_trigger_post_battle_dialogue(true)
	var trainer_quote := last_in_battle_defeat_line
	if trainer_quote.is_empty() and not last_battle_dialogue_lines.is_empty():
		trainer_quote = str(last_battle_dialogue_lines[0])
	_pending_victory_summary = {
		"header_title": v_header,
		"is_trainer": is_trainer_mode,
		"trainer_name": opp_trainer_name,
		"trainer_quote": _plain_battle_quote(trainer_quote),
		"defeated_species_name": defeated_sp_name,
		"prize_total": prize_total,
		"prize_doubled": bool(prize_res.get("doubled", false)),
		"exp_total": exp_total,
		"exp_boosted": bool(exp_res.get("boosted", false)),
		"loot_lines": loot_lines,
		"portrait_species_id": player_battler.species_id if is_instance_valid(player_battler) else "",
		"portrait_shiny": player_battler.is_shiny if is_instance_valid(player_battler) else false,
	}
	if _victory_label != null:
		_victory_label.text = msg

	var use_live_pacing := (DisplayServer.get_name() != "headless") or force_victory_pacing_in_headless
	if use_live_pacing:
		if is_enemy_stunned_for_catch:
			# Let the player clearly see the stunned creature & [T] Stun-Catch window before victory summary pops in!
			_pending_wild_ko_exp_res = exp_res.duplicate(true)
			_pending_wild_ko_msg = msg.replace("  STUNNED — THROW POKEBALL [T]!", "")
			_pending_wild_ko_header = v_header
			_wild_ko_post_stun_pending = true
			if _victory_panel != null:
				_victory_panel.visible = false
			enqueue_battle_toast("STUNNED! Throw a Pokeball [T] — or press [ESC] to finish!", Color("#1E1710"), Color("#F4A236"), Color("#FFF4D4"), 3.6)
		else:
			if is_instance_valid(battle_hud):
				battle_hud.hide_bottom_bar_for_catch_celebration(0.22)
			enqueue_battle_toast(v_header, Color("#1A1710"), Color("#FFE066"), Color("#FFF8DC"), 2.2)
			_run_victory_celebration_sequence(exp_res, msg, v_header, VICTORY_CELEBRATION_BEAT_SEC)
		return

	var should_show_lv_ui := ((show_level_up_ui and DisplayServer.get_name() != "headless") or force_level_up_ui) and exp_total > 0 and _active_party_idx >= 0 and _active_party_idx < GameState.party.size() and not is_enemy_stunned_for_catch
	if should_show_lv_ui:
		if is_instance_valid(battle_hud):
			battle_hud.hide_bottom_bar_for_catch_celebration(0.0)
		active_level_up_ui = LevelUpUI.new()
		active_level_up_ui.name = "LevelUpUI"
		active_level_up_ui.configure_post_battle(GameState.party, _active_party_idx, exp_res, _pending_victory_summary, force_level_up_ui and DisplayServer.get_name() == "headless", null)
		active_level_up_ui.dismissed.connect(func() -> void:
			active_level_up_ui = null
			_present_victory_panel(msg, 0.0, v_header)
		)
		add_child(active_level_up_ui)
	else:
		_present_victory_panel(msg, 0.0, v_header)


func _run_victory_celebration_sequence(exp_res: Dictionary, msg: String, header_title: String, beat_sec: float) -> void:
	## Authentic Pokémon post-KO victory pacing: hides the battle dock, lets the opponent finish fainting
	## and gives the official Pokémon Victory Theme opening fanfare room to shine before presenting the
	## unified Pokémon Party EXP, Stat-Gain & Battle Summary screen!
	var token := _victory_sequence_token
	if is_instance_valid(battle_hud):
		battle_hud.hide_bottom_bar_for_catch_celebration(0.22)
	if beat_sec > 0.0 and is_inside_tree():
		await get_tree().create_timer(beat_sec).timeout
	if not is_inside_tree() or token != _victory_sequence_token or _battle_exit_outcome == "catch":
		return
	var exp_total: int = int(exp_res.get("total", 0))
	var should_show_lv_ui := ((show_level_up_ui and DisplayServer.get_name() != "headless") or force_level_up_ui) and exp_total > 0 and _active_party_idx >= 0 and _active_party_idx < GameState.party.size()
	if should_show_lv_ui:
		active_level_up_ui = LevelUpUI.new()
		active_level_up_ui.name = "LevelUpUI"
		active_level_up_ui.configure_post_battle(GameState.party, _active_party_idx, exp_res, _pending_victory_summary, force_level_up_ui and DisplayServer.get_name() == "headless", null)
		active_level_up_ui.dismissed.connect(func() -> void:
			active_level_up_ui = null
			if token == _victory_sequence_token:
				# In live gameplay, LevelUpUI already presented the complete Pokémon victory, trainer quote,
				# prize money, loot, party EXP sweep & stat gains — exit cleanly without a redundant second modal!
				if DisplayServer.get_name() != "headless" and not force_level_up_ui:
					_finish_and_exit_battle(_battle_exit_outcome)
				else:
					_present_victory_panel(msg, VICTORY_CONTINUE_LOCK_SEC, header_title)
		)
		add_child(active_level_up_ui)
	else:
		_present_victory_panel(msg, VICTORY_CONTINUE_LOCK_SEC, header_title)


func _on_tutorial_safety_heal(battler: ArenaBattler) -> void:
	if AudioManager != null:
		AudioManager.play_sfx("heal_chime", 0.0, -2.0, "SFX_BATTLE")
	var b_name := battler.display_name if is_instance_valid(battler) else "Your partner"
	_set_log("PROF. VALENCIUS tossed a Quick Potion! %s recovered full HP—try Dodging [SPACE] or Guarding [SHIFT]!" % b_name)


func _dismiss_active_battle_tutorials() -> void:
	if is_instance_valid(battle_tutorial):
		battle_tutorial.visible = false
		battle_tutorial.queue_free()
		battle_tutorial = null
	if is_instance_valid(battle_tutorial_controller):
		battle_tutorial_controller.visible = false
		battle_tutorial_controller.queue_free()
		battle_tutorial_controller = null
	set_battle_pause_reason("tutorial", false)
	if GameState != null:
		GameState.set_flag("battle_tutorial_complete", true)


func _present_victory_panel(msg: String, continue_lock_sec: float = 0.0, header_title: String = "★ VICTORY! ★") -> void:
	_dismiss_active_battle_tutorials()
	_clear_superboss_ace_toast()
	fade_out_encounter_banner(0.0)
	# Clear lingering mid-combat floating callouts / K.O. stamps so the Victory presentation is crisp and uncluttered!
	_floating_popups.clear()
	_ko_stamps.clear()
	_move_banners = [{}, {}]
	_trainer_callouts = [{}, {}]
	var telem_sum := get_match_telemetry_summary()
	if is_instance_valid(battle_hud):
		battle_hud.hide_bottom_bar_for_catch_celebration(0.18 if DisplayServer.get_name() != "headless" else 0.0)
	if is_instance_valid(_victory_title_label):
		_victory_title_label.text = header_title
	if is_instance_valid(_victory_rewards_label):
		var chips: Array[String] = []
		var exp_t := int(_pending_victory_summary.get("exp_total", 0))
		var pr_t := int(_pending_victory_summary.get("prize_total", 0))
		if exp_t > 0:
			chips.append("+%d EXP" % exp_t)
		if pr_t > 0:
			chips.append("+%s" % GameState.format_pokedollars(pr_t))
		if _battle_context.has("tower_venue") and _battle_exit_outcome == "win":
			chips.append("+%d BP" % int(_battle_context.bp_reward))
			chips.append("+%d RELIC SHARDS" % int(_battle_context.shard_reward))
		if _battle_context.has("tower_venue") and _battle_exit_outcome in ["win", "defeat"]:
			var rating := int(GameState.tower_run.get("ranked_rating", BattleTowerManager.DEFAULT_RANKED_RATING))
			var change := BattleTowerManager.ranked_delta(rating, _battle_exit_outcome == "win", telem_sum, bool(_battle_context.is_tower_boss))
			chips.append(("%+d RP" if change != 0 else "%d RP") % change)
		_victory_rewards_label.text = "  •  ".join(chips)
	if is_instance_valid(_victory_telemetry_bar) and is_instance_valid(_victory_telemetry_label):
		var show_t := int(telem_sum.get("total_damage", 0)) > 0 or int(telem_sum.get("parries_landed", 0)) > 0 or int(telem_sum.get("tag_ins", 0)) > 0
		_victory_telemetry_bar.visible = show_t and not is_turn_based_mode()
		if show_t:
			_victory_telemetry_label.text = "DMG %d  ·  PARRIES %d  ·  DODGES %d  ·  TAG-INS %d" % [
				int(telem_sum.get("total_damage", 0)),
				int(telem_sum.get("parries_landed", 0)),
				int(telem_sum.get("dodges_evaded", 0)),
				int(telem_sum.get("tag_ins", 0)),
			]
			if is_instance_valid(_victory_mvp_label):
				var mvp_n := str(telem_sum.get("mvp_name", "")).strip_edges().to_upper()
				_victory_mvp_label.tooltip_text = mvp_n
				_victory_mvp_label.text = ("★ MVP: %s" % mvp_n) if not mvp_n.is_empty() else ""
	if is_instance_valid(_victory_portrait_rect):
		var p_sp := str(_pending_victory_summary.get("portrait_species_id", "")).strip_edges().to_lower()
		if p_sp.is_empty() and is_instance_valid(player_battler):
			p_sp = player_battler.species_id.to_lower()
		if not p_sp.is_empty():
			_victory_portrait_rect.texture = BW2SpriteAtlas.get_species_texture(p_sp)
			if bool(_pending_victory_summary.get("portrait_shiny", false)):
				ShinyVisuals.apply_to_canvas_item(_victory_portrait_rect, p_sp, true)
	if _victory_label != null:
		var t_quote := str(_pending_victory_summary.get("trainer_quote", "")).strip_edges()
		var t_name := str(_pending_victory_summary.get("trainer_name", "")).strip_edges()
		if not t_quote.is_empty() and not t_name.is_empty() and not msg.contains(t_quote):
			_victory_label.text = "%s\n%s: \"%s\"" % [msg, t_name, t_quote]
		else:
			_victory_label.text = msg
	if _victory_panel != null:
		_victory_panel.visible = true
	if AudioManager != null and (int(_pending_victory_summary.get("prize_total", 0)) > 0 or _battle_exit_outcome == "catch"):
		AudioManager.play_reward_chime()
	if is_instance_valid(_victory_continue_btn):
		var use_lock := continue_lock_sec > 0.0 and ((DisplayServer.get_name() != "headless") or force_victory_pacing_in_headless)
		if use_lock:
			_victory_continue_lock_timer = continue_lock_sec
			_victory_continue_btn.disabled = true
			_victory_continue_btn.text = "VICTORY..."
		else:
			_victory_continue_lock_timer = 0.0
			_victory_continue_btn.disabled = false
			_victory_continue_btn.text = "CONTINUE ▼ [E]"
			_victory_continue_btn.call_deferred("grab_focus")


func _on_battle_defeat(wiped: bool) -> void:
	if wiped:_close_record(false)
	_player_kos_this_battle += 1
	if is_instance_valid(player_animator):
		player_animator.play_faint()
	_clear_hit_stop()
	if wiped and is_instance_valid(tactical_swap_wheel) and tactical_swap_wheel.is_open:
		tactical_swap_wheel.close_wheel(true)
	var simulated := GameState.is_simulated_battle(_battle_context)
	if is_expedition_battle:
		expedition_player_ko.emit(_active_party_idx)
	# Extinction Mode Permadeath Hook: record fallen creature, mark is_extinct & archive to Amber Memorial Vault
	if GameState.extinction_mode_enabled and not simulated:
		if _active_party_idx >= 0 and _active_party_idx < GameState.party.size():
			_on_player_unit_fainted(GameState.party[_active_party_idx], _active_party_idx)
		else:
			var fallen_zone := str(_battle_context.get("habitat_id", GameState.current_zone_id))
			var rec := GameState.record_extinction_fallen(_active_party_idx, fallen_zone, _battle_context)
			if not rec.is_empty():
				_set_log("EXTINCTION: %s (Lv.%d) fell and will be memorialized!" % [str(rec["display_name"]), int(rec["level"])])

	if wiped:
		_battle_over = true
		_battle_exit_outcome = "defeat"
		if is_instance_valid(classic_turn_controller):
			classic_turn_controller.on_battle_ended()
		_revert_all_active_prml_forms()
		clear_all_battle_pauses()
		AudioManager.set_low_hp_alert(false)
		_trigger_post_battle_dialogue(false)
		if simulated:
			_restore_simulated_vitals_if_needed()
			var result_title := "SIMULATED BOUT ENDED"
			var result_text := "Simulated bout ended! Your party returns unharmed."
			if _battle_context.has("tower_venue"):
				var floor_num := int(_battle_context.tower_round)
				result_title = "FLOOR %d   •   %s WINS" % [floor_num, str(_battle_context.trainer_name).to_upper()]
				result_text = "Streak ended at %d. Your party returns unharmed.\nYour BP and shards are safe. Try again on floor 1." % (floor_num - 1)
			_set_log(result_text)
			_pending_victory_summary = {}
			_present_victory_panel(result_text, 0.35, result_title)
		else:
			_set_log("All party vitals critical! Initiating Emergency Conduit Recall...")
			var bo_res := GameState.handle_party_blackout(_battle_context, blackout_perform_scene_change)
			if GameState.extinction_mode_enabled and bool(bo_res.get("is_total_extinction", true)):
				_show_extinction_run_over_summary(bo_res)
		return

	var alive_bench_indices: Array[int] = []
	for bi in range(GameState.party.size()):
		if bi == _active_party_idx or bool(GameState.party[bi].get("is_egg", false)):
			continue
		if int(GameState.party[bi].get("hp", 0)) > 0:
			alive_bench_indices.append(bi)
	if not alive_bench_indices.is_empty():
		_battle_over = false
		battle_controller._battle_ended = false
		# If the opposing KO arrived first, its sendout owns the stage.
		if _recalling_player:
			return
		while _faint_transition_in_progress and not _battle_over and is_inside_tree():
			await get_tree().process_frame
		if not _battle_over:
			_run_player_faint_recall_and_next(alive_bench_indices)
		return

	var next_idx := _find_first_alive_party_index()
	if next_idx >= 0:
		_battle_over = false
		battle_controller._battle_ended = false
		_switch_to_party_member(next_idx)


func _set_player_absorbed_hidden(hidden: bool) -> void:
	## Cleanly hides/unhides the active player creature during faint Poké Ball recall & send-out!
	if is_instance_valid(player_battler):
		player_battler.visible = not hidden
	if is_instance_valid(_player_sprite):
		_player_sprite.visible = not hidden
	if is_instance_valid(hd2d_stage):
		for pf in hd2d_stage.player_fighters:
			if is_instance_valid(pf):
				pf.set_absorbed_into_ball(hidden)
	if is_instance_valid(pb_engine):
		for pf in pb_engine.player_fighters:
			if is_instance_valid(pf):
				pf.set_absorbed_into_ball(hidden)


func _get_fighter_arena_xz(is_player: bool) -> Vector2:
	if is_instance_valid(pb_engine):
		var f := pb_engine.get_focused_player_fighter() if is_player else pb_engine.get_targeted_enemy_fighter()
		if is_instance_valid(f):
			return f.arena_pos_xz
	return Vector2(-2.2, 0.4) if is_player else Vector2(2.2, -0.4)


func _run_enemy_trainer_next_sendout(next_roster_idx: int) -> void:
	var trainer_name := str(_battle_context.get("trainer_name", "Trainer"))
	var next_mon: Dictionary = _trainer_roster[next_roster_idx]
	var prev_name := enemy_battler.display_name if is_instance_valid(enemy_battler) else "Foe"
	var prev_ball := str(_active_enemy_dict.get("caught_ball_id", "amber_orb"))
	var is_headless := DisplayServer.get_name() == "headless"

	if not is_headless and is_inside_tree():
		_faint_transition_in_progress = true
		_apply_combat_freeze_state(true)
		if is_instance_valid(enemy_animator):
			enemy_animator.play_faint()
		if is_turn_based_mode():
			_announce_switch("%s fainted!" % prev_name)
		else:
			enqueue_battle_toast("")
		_recall(pb_engine.enemy_fighters[0], prev_ball, "%s FAINTED!" % prev_name.to_upper())
		await get_tree().create_timer(BallExchange.RETURN_SEC, false, false, true).timeout
		_faint_transition_in_progress = false
		if not is_inside_tree() or _battle_over:
			return

	_load_enemy_from_dict(next_mon, "")
	enemy_battler.load_once_per_battle_abilities(_enemy_ability_history.get(next_roster_idx, {}))
	enemy_battler.turn_based_mode = is_turn_based_mode()
	enemy_battler.pb_ranked_rules_enabled = not is_turn_based_mode()
	enemy_battler.on_switch_in()
	# Re-bind the 3D BattleFighterNode AFTER loading the new enemy so fighter_state resets from FAINTED -> IDLE_MOVE,
	# overhead HP bar refreshes, and pb_engine resumes simulation cleanly!
	if is_instance_valid(pb_engine):
		var target_ef: BattleFighterNode = pb_engine.enemy_fighters[0] if not pb_engine.enemy_fighters.is_empty() else pb_engine.get_targeted_enemy_fighter()
		if is_instance_valid(target_ef):
			target_ef.bind_battler(enemy_battler, -1, next_roster_idx)
		pb_engine.active_enemy_roster_index = next_roster_idx
		pb_engine.apply_enemy_attack_grace(PBRankedArenaEngine.ENEMY_ATTACK_GRACE_SEC)
		pb_engine.battle_active = not is_turn_based_mode()
	_enemy_ai_timer = maxf(_enemy_ai_timer, 2.0)
	_set_wild_target_absorbed_hidden(false)
	if is_instance_valid(battle_hud):
		battle_hud.set_primal_awakened_badge(false, false)
	battle_hud.bind_battlers(player_battler, enemy_battler)
	_refresh_sprites()
	if is_instance_valid(enemy_animator):
		enemy_animator.play_switch_in(Color("#FFB020"))
	if not is_headless:
		_present_entry(pb_engine.enemy_fighters[0])
	if _is_major_boss_battle() and next_roster_idx == _trainer_roster.size() - 1:
		AudioManager.set_battle_intensity("final_creature")
		var is_apex_ai := is_instance_valid(pb_engine) and pb_engine.enemy_ai_profile != null and pb_engine.enemy_ai_profile.tier == BossAIProfile.Tier.SUPERBOSS_APEX
		if bool(_battle_context.get("is_apex_trial", false)) or is_apex_ai:
			var charge := float(_battle_context.get("ace_entry_charge", 100.0))
			if charge >= 100.0:
				call_deferred("trigger_enemy_boss_primal_awakening")
			elif charge > 0.0:
				enemy_battler.add_primal_charge(charge)
	if enemy_battler.is_unstable_chimera:
		_enter_chimera_phase(1)
	if is_turn_based_mode() or is_headless:
		_set_log("%s sent out %s!" % [trainer_name, enemy_battler.display_name])
	if is_turn_based_mode():
		_clear_switch_pause()
		_apply_combat_freeze_state(false)
		classic_turn_controller.on_battler_switched_in(enemy_battler, false, 0)
		classic_turn_controller.on_enemy_trainer_sendout_finished(enemy_battler.display_name, 0)
	elif _has_boss_ace_toast_eligible() and next_roster_idx == _trainer_roster.size() - 1:
		trigger_boss_ace_toast(false)
	elif is_headless:
		_clear_switch_pause()
		_apply_combat_freeze_state(false)


func _run_player_faint_recall_and_next(alive_bench_indices: Array[int]) -> void:
	var is_headless := DisplayServer.get_name() == "headless"
	var prev_name := player_battler.display_name if is_instance_valid(player_battler) else "Partner"
	var prev_ball := "amber_orb"
	if GameState != null and _active_party_idx >= 0 and _active_party_idx < GameState.party.size():
		prev_ball = str(GameState.party[_active_party_idx].get("caught_ball_id", "amber_orb"))

	if not is_headless and is_inside_tree():
		_recalling_player = true
		_faint_transition_in_progress = true
		_apply_combat_freeze_state(true)
		if is_instance_valid(player_animator):
			player_animator.play_faint()
		if is_turn_based_mode():
			_announce_switch("%s fainted!" % prev_name)
		else:
			enqueue_battle_toast("")
		_recall(pb_engine.player_fighters[0], prev_ball, "%s FAINTED!" % prev_name.to_upper())
		await get_tree().create_timer(BallExchange.RETURN_SEC, false, false, true).timeout
		if not is_inside_tree() or _battle_over:
			_faint_transition_in_progress = false
			_recalling_player = false
			return
		_faint_transition_in_progress = false
		# The forced selection wheel owns the pause until the player chooses a partner.
		_switch_pause_timer = 0.0

	_recalling_player = false
	if _queued_enemy_sendout >= 0:
		var next_idx := _queued_enemy_sendout
		_queued_enemy_sendout = -1
		await _run_enemy_trainer_next_sendout(next_idx)
		if _battle_over or not is_inside_tree():
			return
	_last_faint_was_player_ko = true
	if is_turn_based_mode() and not alive_bench_indices.is_empty():
		_awaiting_faint_switch = true
		_clear_switch_pause()
		_apply_combat_freeze_state(false)
		if is_instance_valid(pb_engine):
			pb_engine.battle_active = false
		if is_instance_valid(_switch_pause_banner):
			_switch_pause_banner.visible = false
		classic_turn_controller.open_forced_faint_switch(0)
		_announce_switch("%s fainted! Choose your next Pokémon!" % prev_name)
		return
	if alive_bench_indices.size() >= 2 and not is_headless and is_instance_valid(tactical_swap_wheel):
		_awaiting_faint_switch = true
		if is_instance_valid(pb_engine):
			pb_engine.battle_active = false
		if is_instance_valid(_switch_pause_banner):
			_switch_pause_banner.visible = false
		tactical_swap_wheel.set_active_party_indices(_get_active_player_party_indices())
		# The paused wheel gives the selection prompt. Do not freeze a second
		# message and stale move cards over the stats while it is open.
		_move_banners = [{}, {}]
		_trainer_callouts = [{}, {}]
		enqueue_battle_toast("")
		tactical_swap_wheel.open_wheel(_active_party_idx, enemy_battler, true)
		return

	var next_idx: int = alive_bench_indices[0] if not alive_bench_indices.is_empty() else _find_first_alive_party_index()
	if next_idx >= 0:
		_switch_to_party_member(next_idx)


func _get_active_player_party_indices() -> Array[int]:
	var active_indices: Array[int] = []
	if is_instance_valid(pb_engine) and pb_engine.is_doubles():
		for pf in pb_engine.player_fighters:
			if is_instance_valid(pf) and is_instance_valid(pf.battler) and pf.battler.party_index >= 0 and pf.battler.hp > 0:
				if not active_indices.has(pf.battler.party_index):
					active_indices.append(pf.battler.party_index)
	if active_indices.is_empty() and _active_party_idx >= 0:
		active_indices.append(_active_party_idx)
	return active_indices


func _is_party_index_currently_active(p_idx: int) -> bool:
	if p_idx < 0:
		return false
	return _get_active_player_party_indices().has(p_idx)


func _switch_to_party_member(new_idx: int) -> void:
	if new_idx < 0 or new_idx >= GameState.party.size():
		return
	if is_instance_valid(pb_engine) and pb_engine.is_doubles():
		var focused_f := pb_engine.get_focused_player_fighter()
		for pf in pb_engine.player_fighters:
			if pf != focused_f and is_instance_valid(pf) and is_instance_valid(pf.battler) and pf.battler.party_index == new_idx and pf.battler.hp > 0:
				_set_log("%s is already fighting in the other slot!" % pf.battler.display_name)
				return
	_awaiting_faint_switch = false
	var came_from_faint := _last_faint_was_player_ko
	_last_faint_was_player_ko = false
	player_battler.on_switch_out()
	player_battler.reset_primal_awakening()
	if is_instance_valid(battle_hud):
		battle_hud.set_primal_awakened_badge(true, false)
	_active_party_idx = new_idx
	player_battler.party_index = new_idx
	player_battler.sync_from_party(new_idx)
	player_battler.reset_move_cooldowns()
	player_battler.moves = _build_moves_for_battler(player_battler)
	player_battler.turn_based_mode = is_turn_based_mode()
	player_battler.pb_ranked_rules_enabled = not is_turn_based_mode()
	player_battler.on_switch_in()
	_player_hp_trail = float(player_battler.hp)
	_last_player_hp_target = player_battler.hp
	var tag_in_momentum_res: Dictionary = {}
	if is_instance_valid(pb_engine):
		var pf: BattleFighterNode = pb_engine.player_fighters[0] if not pb_engine.player_fighters.is_empty() else pb_engine.get_focused_player_fighter()
		if is_instance_valid(pf):
			pf.bind_battler(player_battler, new_idx, 0)
			if not came_from_faint and not is_turn_based_mode():
				tag_in_momentum_res = pb_engine.trigger_tag_in_momentum(pf, pb_engine.get_targeted_enemy_fighter())
		pb_engine.battle_active = not is_turn_based_mode()
	if is_turn_based_mode():
		classic_turn_controller.on_battler_switched_in(player_battler, true, 0)
	_set_player_absorbed_hidden(false)
	battle_hud.bind_player_battler(player_battler)
	if is_instance_valid(tactical_swap_wheel):
		tactical_swap_wheel.bind_context(player_battler, enemy_battler, _active_party_idx)
		tactical_swap_wheel.set_active_party_indices(_get_active_player_party_indices())
	_on_player_hp_changed_audio_check(player_battler.hp, player_battler.max_hp)
	_refresh_sprites()
	_check_battle_entry_primal_reversions(true, false)
	_rebuild_bench_switch_strip()
	if is_instance_valid(player_animator):
		player_animator.play_switch_in(Color("#00E5FF"))
	if bool(tag_in_momentum_res.get("is_advantage", false)):
		_announce_switch("⚡ TAG-IN MOMENTUM! Go, %s! (+%d%% PRML · Guard Strain cooled!)" % [player_battler.display_name, int(round(float(tag_in_momentum_res.get("primal_gain", 18.0))))])
	else:
		if is_turn_based_mode():
			_set_log("Go! %s!" % player_battler.display_name)
		else:
			enqueue_battle_toast("")
	if _can_stage_exchange():
		_present_entry(pb_engine.player_fighters[0])


func _resolve_switched_player_slot_and_battler() -> Dictionary:
	var sw_b: ArenaBattler = battle_controller.last_switched_battler if (battle_controller != null and is_instance_valid(battle_controller.last_switched_battler)) else player_battler
	var sw_slot := 0
	if is_instance_valid(pb_engine):
		for si in range(pb_engine.player_fighters.size()):
			var pf_c := pb_engine.player_fighters[si]
			if is_instance_valid(pf_c) and pf_c.battler == sw_b:
				sw_slot = si
				break
	return { "battler": sw_b, "slot": sw_slot }


func _on_baton_pass_completed(is_player: bool, new_party_index: int) -> void:
	if not is_player:
		return
	var sw_info := _resolve_switched_player_slot_and_battler()
	var sw_b: ArenaBattler = sw_info["battler"] as ArenaBattler
	var sw_slot: int = int(sw_info["slot"])
	if sw_slot == 0:
		_active_party_idx = new_party_index
		_player_hp_trail = float(sw_b.hp)
		_last_player_hp_target = sw_b.hp
	sw_b.moves = _build_moves_for_battler(sw_b)
	sw_b.turn_based_mode = is_turn_based_mode()
	sw_b.pb_ranked_rules_enabled = not is_turn_based_mode()
	if is_instance_valid(pb_engine):
		var pf: BattleFighterNode = pb_engine.player_fighters[sw_slot] if (sw_slot < pb_engine.player_fighters.size()) else pb_engine.get_focused_player_fighter()
		if is_instance_valid(pf):
			if not is_turn_based_mode():
				_recall(pf, _ball_for(pf), "COME BACK!")
			pf.bind_battler(sw_b, new_party_index, sw_slot)
		pb_engine.battle_active = not is_turn_based_mode()
	if sw_slot == 0:
		battle_hud.bind_battlers(player_battler, enemy_battler)
		_on_player_hp_changed_audio_check(player_battler.hp, player_battler.max_hp)
	if is_instance_valid(tactical_swap_wheel):
		tactical_swap_wheel.bind_context(player_battler, enemy_battler, _active_party_idx)
		tactical_swap_wheel.set_active_party_indices(_get_active_player_party_indices())
	_refresh_sprites()
	_check_battle_entry_primal_reversions(true, false)
	_rebuild_bench_switch_strip()
	if sw_slot == 0 and is_instance_valid(player_animator):
		player_animator.play_switch_in(Color("#FFB020"))
	_set_log("Baton Pass! Go, %s!" % sw_b.display_name)
	if is_turn_based_mode():
		classic_turn_controller.on_battler_switched_in(sw_b, true, sw_slot)
		if classic_turn_controller.is_executing_turn:
			classic_turn_controller._pending_sendout_announce.append("Go! %s!" % sw_b.display_name.to_upper())
			if sw_b.hp <= 0:
				classic_turn_controller._pending_sendout_announce.append("%s fainted from the entry hazards!" % sw_b.display_name.to_upper())
	if _can_stage_exchange() and sw_slot < pb_engine.player_fighters.size():
		_present_entry(pb_engine.player_fighters[sw_slot], 0.0 if is_turn_based_mode() else BallExchange.RETURN_SEC)


func _on_pivot_switch_completed(is_player: bool, new_party_index: int) -> void:
	if not is_player:
		return
	var sw_info := _resolve_switched_player_slot_and_battler()
	var sw_b: ArenaBattler = sw_info["battler"] as ArenaBattler
	var sw_slot: int = int(sw_info["slot"])
	if sw_slot == 0:
		_active_party_idx = new_party_index
		_player_hp_trail = float(sw_b.hp)
		_last_player_hp_target = sw_b.hp
	sw_b.moves = _build_moves_for_battler(sw_b)
	sw_b.turn_based_mode = is_turn_based_mode()
	sw_b.pb_ranked_rules_enabled = not is_turn_based_mode()
	if is_instance_valid(pb_engine):
		var pf: BattleFighterNode = pb_engine.player_fighters[sw_slot] if (sw_slot < pb_engine.player_fighters.size()) else pb_engine.get_focused_player_fighter()
		if is_instance_valid(pf):
			if not is_turn_based_mode():
				_recall(pf, _ball_for(pf), "COME BACK!")
			pf.bind_battler(sw_b, new_party_index, sw_slot)
		pb_engine.battle_active = not is_turn_based_mode()
	if sw_slot == 0:
		battle_hud.bind_battlers(player_battler, enemy_battler)
		_on_player_hp_changed_audio_check(player_battler.hp, player_battler.max_hp)
	if is_instance_valid(tactical_swap_wheel):
		tactical_swap_wheel.bind_context(player_battler, enemy_battler, _active_party_idx)
		tactical_swap_wheel.set_active_party_indices(_get_active_player_party_indices())
	_refresh_sprites()
	_check_battle_entry_primal_reversions(true, false)
	_rebuild_bench_switch_strip()
	if sw_slot == 0 and is_instance_valid(player_animator):
		player_animator.play_switch_in(Color("#00E5FF"))
	_set_log("Pivot Switch! Go, %s!" % sw_b.display_name)
	if is_turn_based_mode():
		classic_turn_controller.on_battler_switched_in(sw_b, true, sw_slot)
		if classic_turn_controller.is_executing_turn:
			classic_turn_controller._pending_sendout_announce.append("Go! %s!" % sw_b.display_name.to_upper())
			if sw_b.hp <= 0:
				classic_turn_controller._pending_sendout_announce.append("%s fainted from the entry hazards!" % sw_b.display_name.to_upper())
	if _can_stage_exchange() and sw_slot < pb_engine.player_fighters.size():
		_present_entry(pb_engine.player_fighters[sw_slot], 0.0 if is_turn_based_mode() else BallExchange.RETURN_SEC)


func _on_classic_player_pivot_choice_requested(outgoing: ArenaBattler, move_id: String = "", baton_payload: Dictionary = {}) -> void:
	if _battle_over or not is_instance_valid(outgoing):
		return
	if is_turn_based_mode() and is_instance_valid(classic_turn_controller) and classic_turn_controller.is_executing_turn:
		classic_turn_controller.queue_interactive_pivot_switch(outgoing, move_id, baton_payload)
		return
	var eligible := battle_controller.get_eligible_player_switch_indices(outgoing)
	if not eligible.is_empty():
		var is_bp := (move_id == "baton_pass") or (not baton_payload.is_empty())
		battle_controller.complete_player_pivot_or_baton(outgoing, eligible[0], baton_payload, is_bp)


func _on_forced_switch_completed(is_player: bool, new_party_index: int) -> void:
	if not is_player:
		return
	var sw_info := _resolve_switched_player_slot_and_battler()
	var sw_b: ArenaBattler = sw_info["battler"] as ArenaBattler
	var sw_slot: int = int(sw_info["slot"])
	if sw_slot == 0:
		_active_party_idx = new_party_index
		_player_hp_trail = float(sw_b.hp)
		_last_player_hp_target = sw_b.hp
	sw_b.moves = _build_moves_for_battler(sw_b)
	sw_b.turn_based_mode = is_turn_based_mode()
	sw_b.pb_ranked_rules_enabled = not is_turn_based_mode()
	if is_instance_valid(pb_engine):
		var pf: BattleFighterNode = pb_engine.player_fighters[sw_slot] if (sw_slot < pb_engine.player_fighters.size()) else pb_engine.get_focused_player_fighter()
		if is_instance_valid(pf):
			if not is_turn_based_mode():
				_recall(pf, _ball_for(pf), "COME BACK!")
			pf.bind_battler(sw_b, new_party_index, sw_slot)
		pb_engine.battle_active = not is_turn_based_mode()
	if sw_slot == 0:
		battle_hud.bind_battlers(player_battler, enemy_battler)
		_on_player_hp_changed_audio_check(player_battler.hp, player_battler.max_hp)
	if is_instance_valid(tactical_swap_wheel):
		tactical_swap_wheel.bind_context(player_battler, enemy_battler, _active_party_idx)
		tactical_swap_wheel.set_active_party_indices(_get_active_player_party_indices())
	_refresh_sprites()
	_check_battle_entry_primal_reversions(true, false)
	_rebuild_bench_switch_strip()
	if sw_slot == 0 and is_instance_valid(player_animator):
		player_animator.play_switch_in(Color(0.96, 0.44, 0.42))
	_set_log("Forced switch! %s was dragged onto the field!" % sw_b.display_name)
	if is_turn_based_mode():
		classic_turn_controller._last_forced_switch_result = "switched"
		classic_turn_controller.on_battler_switched_in(sw_b, true, sw_slot)
		if classic_turn_controller.is_executing_turn:
			classic_turn_controller._pending_sendout_announce.append("%s was dragged out!" % sw_b.display_name.to_upper())
			if sw_b.hp <= 0:
				classic_turn_controller._pending_sendout_announce.append("%s fainted from the entry hazards!" % sw_b.display_name.to_upper())
	if _can_stage_exchange() and sw_slot < pb_engine.player_fighters.size():
		_present_entry(pb_engine.player_fighters[sw_slot], 0.0 if is_turn_based_mode() else BallExchange.RETURN_SEC)


func _on_enemy_forced_switch_requested(target_b: ArenaBattler, _move_id: String = "") -> void:
	## Authentic Roar / Whirlwind / Dragon Tail handler when the PLAYER forces out an ENEMY!
	if _battle_over or not is_instance_valid(target_b) or target_b.hp <= 0:
		return
	var is_trio := is_instance_valid(pb_engine) and pb_engine.is_story_trio_boss()
	var mode := str(_battle_context.get("mode", "wild")).strip_edges().to_lower()
	var is_trainer := (mode == "trainer") or (not _trainer_roster.is_empty()) or bool(_battle_context.get("is_trainer_battle", false)) or bool(_battle_context.get("is_apex_trial", false)) or bool(_battle_context.get("is_epoch_council", false)) or bool(_battle_context.get("is_champion_battle", false)) or bool(_battle_context.get("is_superboss", false))
	var is_unblowable_boss := is_trio or bool(_battle_context.get("is_legendary", false)) or bool(_battle_context.get("is_superboss", false)) or bool(_battle_context.get("is_story_boss", false)) or bool(_battle_context.get("is_apex_trial", false))

	if is_trio:
		if is_turn_based_mode() and is_instance_valid(classic_turn_controller):
			classic_turn_controller._last_forced_switch_result = "failed"
		return

	if not is_trainer:
		if is_unblowable_boss:
			if is_turn_based_mode() and is_instance_valid(classic_turn_controller):
				classic_turn_controller._last_forced_switch_result = "failed"
			_set_log("%s stood its ground!" % target_b.display_name)
			return
		# Regular wild encounter: Roar/Whirlwind blows the wild Pokémon away & ends battle cleanly!
		if is_turn_based_mode() and is_instance_valid(classic_turn_controller):
			classic_turn_controller._last_forced_switch_result = "wild_flee"
		else:
			_set_log("Wild %s was blown away!" % target_b.display_name)
			call_deferred("_finish_and_exit_battle", "flee")
		return

	# Trainer battle: pick a random alive non-active reserve Pokémon from _trainer_roster!
	var e_slot := 0
	var is_dbl := is_instance_valid(pb_engine) and pb_engine.is_doubles()
	if is_instance_valid(pb_engine):
		for ei in range(pb_engine.enemy_fighters.size()):
			if is_instance_valid(pb_engine.enemy_fighters[ei]) and pb_engine.enemy_fighters[ei].battler == target_b:
				e_slot = ei
				break

	var active_r_idxs: Array[int] = []
	if is_dbl:
		var slot0_r := _trainer_roster_idx
		if slot0_r >= 0:
			active_r_idxs.append(slot0_r)
		var slot1_r := mini(1, _trainer_roster.size() - 1)
		if is_instance_valid(pb_engine) and pb_engine.enemy_fighters.size() > 1 and is_instance_valid(pb_engine.enemy_fighters[1]):
			slot1_r = int(pb_engine.enemy_fighters[1].get_meta("roster_idx", slot1_r))
		if slot1_r >= 0 and not active_r_idxs.has(slot1_r):
			active_r_idxs.append(slot1_r)
	else:
		active_r_idxs.append(_trainer_roster_idx)

	var candidates: Array[int] = []
	for ri in range(_trainer_roster.size()):
		if active_r_idxs.has(ri):
			continue
		if int((_trainer_roster[ri] as Dictionary).get("hp", 1)) > 0:
			candidates.append(ri)

	if candidates.is_empty():
		if is_turn_based_mode() and is_instance_valid(classic_turn_controller):
			classic_turn_controller._last_forced_switch_result = "failed"
		_set_log("But it failed! No reserves left to drag out!")
		return

	var chosen_ri: int = candidates[randi() % candidates.size()]
	var cur_ri: int = _trainer_roster_idx if (e_slot == 0) else int(pb_engine.enemy_fighters[e_slot].get_meta("roster_idx", e_slot)) if (is_instance_valid(pb_engine) and e_slot < pb_engine.enemy_fighters.size()) else _trainer_roster_idx

	if _can_stage_exchange() and not is_turn_based_mode() and e_slot < pb_engine.enemy_fighters.size():
		var ef := pb_engine.enemy_fighters[e_slot]
		_recall(ef, _ball_for(ef), "COME BACK!")
	_withdraw_trainer_member(cur_ri, target_b)
	var incoming_dict: Dictionary = _trainer_roster[chosen_ri]
	if e_slot == 0:
		_trainer_roster_idx = chosen_ri
		_load_enemy_from_dict(incoming_dict, "")
		if is_instance_valid(pb_engine):
			pb_engine.active_enemy_roster_index = _trainer_roster_idx
	else:
		var hyd := _load_enemy_into_battler(target_b, incoming_dict, "")
		if e_slot < _enemy_slot_dicts.size():
			_enemy_slot_dicts[e_slot] = hyd
	target_b.load_once_per_battle_abilities(_enemy_ability_history.get(chosen_ri, {}))
	target_b.turn_based_mode = is_turn_based_mode()
	target_b.pb_ranked_rules_enabled = not is_turn_based_mode()
	target_b.on_switch_in()
	if is_instance_valid(pb_engine) and e_slot < pb_engine.enemy_fighters.size() and is_instance_valid(pb_engine.enemy_fighters[e_slot]):
		pb_engine.enemy_fighters[e_slot].set_meta("roster_idx", chosen_ri)
		pb_engine.enemy_fighters[e_slot].bind_battler(target_b, -1, e_slot)
	if e_slot == 0 and is_instance_valid(battle_hud):
		battle_hud.bind_battlers(player_battler, enemy_battler)
	_refresh_sprites()
	if _can_stage_exchange() and e_slot < pb_engine.enemy_fighters.size():
		_present_entry(pb_engine.enemy_fighters[e_slot], 0.0 if is_turn_based_mode() else BallExchange.RETURN_SEC)
	_check_battle_entry_primal_reversions(false, true)
	_set_log("%s was dragged out!" % target_b.display_name)
	if is_turn_based_mode() and is_instance_valid(classic_turn_controller):
		classic_turn_controller._last_forced_switch_result = "switched"
		classic_turn_controller.on_battler_switched_in(target_b, false, e_slot)
		if classic_turn_controller.is_executing_turn:
			classic_turn_controller._pending_sendout_announce.append("Foe %s was dragged out!" % target_b.display_name.to_upper())
			if target_b.hp <= 0:
				classic_turn_controller._pending_sendout_announce.append("Foe %s fainted from the entry hazards!" % target_b.display_name.to_upper())


func _on_enemy_pivot_or_baton_requested(outgoing: ArenaBattler, move_id: String = "", baton_payload: Dictionary = {}) -> void:
	## Authentic Enemy Trainer Pivot-Switch (U-turn / Volt Switch / Flip Turn / Parting Shot) & Baton Pass!
	if _battle_over or not is_instance_valid(outgoing) or outgoing.hp <= 0:
		return
	if _trainer_roster.is_empty():
		return
	if is_instance_valid(pb_engine) and pb_engine.is_story_trio_boss():
		return

	var e_slot := 0
	var is_dbl := is_instance_valid(pb_engine) and pb_engine.is_doubles()
	if is_instance_valid(pb_engine):
		for ei in range(pb_engine.enemy_fighters.size()):
			if is_instance_valid(pb_engine.enemy_fighters[ei]) and pb_engine.enemy_fighters[ei].battler == outgoing:
				e_slot = ei
				break

	var active_r_idxs: Array[int] = []
	if is_dbl:
		var slot0_r := _trainer_roster_idx
		if slot0_r >= 0:
			active_r_idxs.append(slot0_r)
		var slot1_r := mini(1, _trainer_roster.size() - 1)
		if is_instance_valid(pb_engine) and pb_engine.enemy_fighters.size() > 1 and is_instance_valid(pb_engine.enemy_fighters[1]):
			slot1_r = int(pb_engine.enemy_fighters[1].get_meta("roster_idx", slot1_r))
		if slot1_r >= 0 and not active_r_idxs.has(slot1_r):
			active_r_idxs.append(slot1_r)
	else:
		active_r_idxs.append(_trainer_roster_idx)

	var candidates: Array[int] = []
	for ri in range(_trainer_roster.size()):
		if active_r_idxs.has(ri):
			continue
		if int((_trainer_roster[ri] as Dictionary).get("hp", 1)) > 0:
			candidates.append(ri)
	if candidates.is_empty():
		return

	var chosen_ri: int = candidates[0]
	var cur_ri: int = _trainer_roster_idx if (e_slot == 0) else int(pb_engine.enemy_fighters[e_slot].get_meta("roster_idx", e_slot)) if (is_instance_valid(pb_engine) and e_slot < pb_engine.enemy_fighters.size()) else _trainer_roster_idx

	var out_name := outgoing.display_name
	var is_baton := (move_id == "baton_pass") or (not baton_payload.is_empty())
	if _can_stage_exchange() and not is_turn_based_mode() and e_slot < pb_engine.enemy_fighters.size():
		var ef := pb_engine.enemy_fighters[e_slot]
		_recall(ef, _ball_for(ef), "COME BACK!")
	_withdraw_trainer_member(cur_ri, outgoing)
	var incoming_dict: Dictionary = _trainer_roster[chosen_ri]
	if e_slot == 0:
		_trainer_roster_idx = chosen_ri
		_load_enemy_from_dict(incoming_dict, "")
		if is_instance_valid(pb_engine):
			pb_engine.active_enemy_roster_index = _trainer_roster_idx
	else:
		var hyd := _load_enemy_into_battler(outgoing, incoming_dict, "")
		if e_slot < _enemy_slot_dicts.size():
			_enemy_slot_dicts[e_slot] = hyd
	outgoing.load_once_per_battle_abilities(_enemy_ability_history.get(chosen_ri, {}))
	outgoing.turn_based_mode = is_turn_based_mode()
	outgoing.pb_ranked_rules_enabled = not is_turn_based_mode()
	outgoing.on_switch_in(baton_payload if is_baton else {})
	if is_instance_valid(pb_engine) and e_slot < pb_engine.enemy_fighters.size() and is_instance_valid(pb_engine.enemy_fighters[e_slot]):
		pb_engine.enemy_fighters[e_slot].set_meta("roster_idx", chosen_ri)
		pb_engine.enemy_fighters[e_slot].bind_battler(outgoing, -1, e_slot)
	if e_slot == 0 and is_instance_valid(battle_hud):
		battle_hud.bind_battlers(player_battler, enemy_battler)
	_refresh_sprites()
	if _can_stage_exchange() and e_slot < pb_engine.enemy_fighters.size():
		_present_entry(pb_engine.enemy_fighters[e_slot], 0.0 if is_turn_based_mode() else BallExchange.RETURN_SEC)
	_check_battle_entry_primal_reversions(false, true)
	var trainer_nm := str(_battle_context.get("trainer_name", "Opponent")).strip_edges()
	if trainer_nm.is_empty():
		trainer_nm = "Opponent"
	if is_baton:
		_set_log("%s passed its momentum to %s!" % [out_name, outgoing.display_name])
	else:
		_set_log("%s pivoted out! %s sent out %s!" % [out_name, trainer_nm, outgoing.display_name])
	if is_turn_based_mode() and is_instance_valid(classic_turn_controller):
		classic_turn_controller.on_battler_switched_in(outgoing, false, e_slot)
		if classic_turn_controller.is_executing_turn:
			if is_baton:
				classic_turn_controller._pending_sendout_announce.append("%s sent out %s with passed momentum!" % [trainer_nm, outgoing.display_name.to_upper()])
			else:
				classic_turn_controller._pending_sendout_announce.append("%s sent out %s!" % [trainer_nm, outgoing.display_name.to_upper()])
			if outgoing.hp <= 0:
				classic_turn_controller._pending_sendout_announce.append("Foe %s fainted from the entry hazards!" % outgoing.display_name.to_upper())


func _on_manual_switch_completed(is_player: bool, new_party_index: int) -> void:
	if not is_player:
		return
	_active_party_idx = new_party_index
	# Voluntary bench switches bypass the faint replacement / momentum path.
	if not is_turn_based_mode():
		_record_telemetry_tag_in(player_battler)
	player_battler.moves = _build_moves_for_battler(player_battler)
	player_battler.turn_based_mode = is_turn_based_mode()
	player_battler.pb_ranked_rules_enabled = not is_turn_based_mode()
	_player_hp_trail = float(player_battler.hp)
	if is_instance_valid(battle_hud):
		battle_hud.set_primal_awakened_badge(true, false)
	if is_instance_valid(pb_engine):
		var slot0_f: BattleFighterNode = pb_engine.player_fighters[0] if not pb_engine.player_fighters.is_empty() else pb_engine.get_focused_player_fighter()
		if is_instance_valid(slot0_f):
			slot0_f.bind_battler(player_battler, new_party_index, 0)
			pb_engine.start_slot_switch_cooldown(slot0_f)
	battle_hud.bind_battlers(player_battler, enemy_battler)
	if is_instance_valid(tactical_swap_wheel):
		tactical_swap_wheel.bind_context(player_battler, enemy_battler, _active_party_idx)
		tactical_swap_wheel.set_active_party_indices(_get_active_player_party_indices())
	_on_player_hp_changed_audio_check(player_battler.hp, player_battler.max_hp)
	_refresh_sprites()
	if is_instance_valid(player_animator):
		player_animator.play_switch_in(Color("#00E5FF"))
	if _can_stage_exchange():
		var pf := pb_engine.player_fighters[0]
		MesozoicVFXManager.stop_shiny_ambient_glint(pf)
		_present_entry(pf)
	_check_battle_entry_primal_reversions(true, false)
	if is_turn_based_mode():
		_set_log("Go, %s!" % player_battler.display_name)


var shiny_entrances_triggered: int = 0
var back_strike_catch_mult: float = 1.0
var back_strike_opening_stun_applied: bool = false
var last_ball_release_vfx_id: String = ""


func trigger_ball_release_vfx(is_player_side: bool, slot_idx: int = 0, ball_id: String = "poke_ball") -> void:
	## Spawns color- and motif-matched Poké Ball release particles when sending out a caught creature!
	var cid := PokeBallDatabase.normalize_ball_id(ball_id)
	last_ball_release_vfx_id = cid
	var scr := Vector2(118.0, 128.0) if is_player_side else Vector2(262.0, 124.0)
	if is_instance_valid(hd2d_stage) and is_instance_valid(pb_engine):
		var flist := pb_engine.player_fighters if is_player_side else pb_engine.enemy_fighters
		if slot_idx >= 0 and slot_idx < flist.size() and is_instance_valid(flist[slot_idx]):
			scr = hd2d_stage.project_fighter_screen_pos(flist[slot_idx].arena_pos_xz, 0.90)
	var pack := CaptureSequence.build_ball_signature_particles(scr, cid, 16)
	for p in (pack["particles"] as Array):
		_ball_release_particles.append(p)
	for r in (pack["rings"] as Array):
		_ball_release_rings.append(r)


func _trigger_shiny_entrance(is_player_side: bool, slot_idx: int = 0, hold_peak_sec: float = 0.0, on_sparkle_peak: Callable = Callable()) -> void:
	shiny_entrances_triggered += 1
	MesozoicVFXManager.play_shiny_chime_sfx(self)
	if is_instance_valid(hd2d_stage) and is_instance_valid(pb_engine):
		var flist := pb_engine.player_fighters if is_player_side else pb_engine.enemy_fighters
		var target_fighter: BattleFighterNode = null
		if slot_idx >= 0 and slot_idx < flist.size() and is_instance_valid(flist[slot_idx]):
			target_fighter = flist[slot_idx]
		if is_instance_valid(target_fighter):
			MesozoicVFXManager.play_shiny_entry_vfx(target_fighter, self, hold_peak_sec, on_sparkle_peak)
			hd2d_stage.spawn_shiny_star_burst(target_fighter.arena_pos_xz)
		else:
			var fxz := Vector2(-2.2, 0.0) if is_player_side else Vector2(2.2, 0.0)
			hd2d_stage.spawn_shiny_star_burst(fxz)


func _open_tactical_swap_wheel() -> void:
	if _battle_over or not is_instance_valid(tactical_swap_wheel):
		return
	if GameState.party.size() <= 1:
		_set_log("No other party members available to switch!")
		return
	tactical_swap_wheel.set_active_party_indices(_get_active_player_party_indices())
	tactical_swap_wheel.open_wheel(_active_party_idx, enemy_battler)


func _toggle_battle_auto_manual() -> void:
	if not is_instance_valid(pb_engine) or _battle_over:
		return
	pb_engine.toggle_control_mode()
	var is_man := pb_engine.control_mode == PBRankedArenaEngine.ControlMode.MANUAL
	_refresh_pb_control_buttons()
	_flash_dock_button(_mode_btn, Color("#4CC8F0") if is_man else Color("#F4A236"))
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.06 if is_man else -0.02, -3.5)


func _can_open_battle_switch() -> bool:
	if _battle_over or is_turn_based_mode() or is_battle_paused() or _capture_throw_in_progress or _faint_transition_in_progress:
		return false
	if _awaiting_faint_switch:
		return true
	if is_instance_valid(pb_engine):
		var focused_f := pb_engine.get_focused_player_fighter()
		if is_instance_valid(focused_f) and focused_f.switch_cd > 0.05:
			_set_log("Switch recharging (%.1fs)!" % focused_f.switch_cd)
			if AudioManager != null:
				AudioManager.play_sfx("ui_cancel", -0.05, -5.0)
			return false
	return true


func _on_quick_battle_switch_cycle() -> void:
	if is_instance_valid(triple_boss_controller) and triple_boss_controller.is_active():
		triple_boss_controller.cycle_target_head(1)
		return
	cycle_to_next_healthy_bench_creature()


func cycle_to_next_healthy_bench_creature() -> bool:
	if _battle_over or GameState.party.size() <= 1:
		return false
	if not _awaiting_faint_switch and not _can_open_battle_switch():
		return false
	var active_indices: Array[int] = [_active_party_idx]
	if is_instance_valid(pb_engine) and pb_engine.is_doubles():
		active_indices.clear()
		for pf in pb_engine.player_fighters:
			if is_instance_valid(pf) and is_instance_valid(pf.battler) and pf.battler.party_index >= 0:
				active_indices.append(pf.battler.party_index)
	for offset in range(1, GameState.party.size()):
		var candidate := (_active_party_idx + offset) % GameState.party.size()
		if active_indices.has(candidate):
			continue
		if bool(GameState.party[candidate].get("is_egg", false)):
			continue
		if int(GameState.party[candidate].get("hp", 0)) <= 0:
			continue
		if _awaiting_faint_switch:
			_switch_to_party_member(candidate)
			if AudioManager != null:
				AudioManager.play_sfx("ui_confirm", 0.03, -2.0)
			return true
		if not _request_partner_change(candidate):
			_set_log("Can't switch! %s is trapped!" % player_battler.display_name)
			if AudioManager != null:
				AudioManager.play_sfx("ui_cancel", -0.04, -4.5)
			return false
		_used_tactical_swap_this_battle = true
		if is_instance_valid(pb_engine) and is_instance_valid(pb_engine.get_focused_player_fighter()):
			pb_engine.start_slot_switch_cooldown(pb_engine.get_focused_player_fighter())
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.03, -2.0)
		_rebuild_bench_switch_strip()
		return true
	return false


func _on_tactical_swap_selected(target_idx: int) -> void:
	if _battle_over:
		return
	if _is_party_index_currently_active(target_idx):
		_set_log("That partner is already active on the field!")
		return
	if _awaiting_faint_switch:
		_switch_to_party_member(target_idx)
		return
	if not _can_open_battle_switch():
		return
	if not _request_partner_change(target_idx):
		_set_log("Can't switch! %s is trapped!" % player_battler.display_name)
	else:
		_used_tactical_swap_this_battle = true
		if is_instance_valid(pb_engine) and is_instance_valid(pb_engine.get_focused_player_fighter()):
			pb_engine.start_slot_switch_cooldown(pb_engine.get_focused_player_fighter())
		if is_instance_valid(tactical_swap_wheel):
			tactical_swap_wheel.set_active_party_indices(_get_active_player_party_indices())
		_rebuild_bench_switch_strip()


func _on_switch_pressed() -> void:
	if _battle_over or GameState.party.size() <= 1:
		_set_log("No other party members available to switch!")
		return
	if is_instance_valid(tactical_swap_wheel):
		tactical_swap_wheel.set_active_party_indices(_get_active_player_party_indices())
		tactical_swap_wheel.open_wheel(_active_party_idx, enemy_battler)
		return
	for offset in range(1, GameState.party.size()):
		var candidate := (_active_party_idx + offset) % GameState.party.size()
		if _is_party_index_currently_active(candidate):
			continue
		if bool(GameState.party[candidate].get("is_egg", false)):
			continue
		if int(GameState.party[candidate].get("hp", 0)) > 0:
			if not _request_partner_change(candidate):
				_set_log("Can't switch! %s is trapped!" % player_battler.display_name)
			return
	_set_log("No other healthy party members!")


func _on_cycle_item_pressed() -> void:
	if _battle_over or _active_party_idx < 0 or _active_party_idx >= GameState.party.size():
		return
	var cur := player_battler.held_item
	var idx := HELD_ITEM_CYCLE.find(cur)
	var next_item: String = HELD_ITEM_CYCLE[(idx + 1) % HELD_ITEM_CYCLE.size()]
	player_battler.held_item = next_item
	GameState.party[_active_party_idx]["held_item"] = next_item
	player_battler.held_item_changed.emit(next_item)
	if next_item == "amulet_coin":
		player_battler.check_amulet_coin_participation()
	battle_hud.refresh_move_buttons()
	var item_lbl := "NONE" if next_item.is_empty() else next_item.replace("_", " ").to_upper()
	_set_log("Equipped %s on %s!" % [item_lbl, player_battler.display_name])


func _on_cycle_weather_pressed() -> void:
	if _battle_over:
		return
	match GameState.active_weather:
		GameState.Weather.NONE:
			GameState.set_weather(GameState.Weather.SUN, 15.0)
			_set_log("Harsh Sunlight began!")
		GameState.Weather.SUN:
			GameState.set_weather(GameState.Weather.RAIN, 15.0)
			_set_log("Heavy Rain started to fall!")
		GameState.Weather.RAIN:
			GameState.set_weather(GameState.Weather.SANDSTORM, 18.0)
			_set_log("A Sandstorm kicked up!")
		GameState.Weather.SANDSTORM:
			GameState.set_weather(GameState.Weather.SNOW, 18.0)
			_set_log("Snowscape chilled the arena!")
		_:
			GameState.clear_weather()
			_set_log("The weather cleared.")


func _on_cycle_terrain_pressed() -> void:
	if _battle_over:
		return
	match GameState.active_terrain:
		GameState.Terrain.NONE:
			GameState.set_terrain(GameState.Terrain.ELECTRIC, 15.0)
			_set_log("An electric current ran across the battlefield!")
		GameState.Terrain.ELECTRIC:
			GameState.set_terrain(GameState.Terrain.GRASSY, 15.0)
			_set_log("Grass grew to cover the battlefield!")
		GameState.Terrain.GRASSY:
			GameState.set_terrain(GameState.Terrain.PSYCHIC, 15.0)
			_set_log("The battlefield got weird! (Psychic Terrain)")
		GameState.Terrain.PSYCHIC:
			GameState.set_terrain(GameState.Terrain.MISTY, 15.0)
			_set_log("Mist swirled around the battlefield!")
		_:
			GameState.clear_terrain()
			_set_log("The terrain returned to normal.")


func _find_first_alive_party_index() -> int:
	return _find_next_alive_party_index([])


func _find_next_alive_party_index(exclude: Array[int]) -> int:
	for i in range(GameState.party.size()):
		if exclude.has(i):
			continue
		if bool(GameState.party[i].get("is_egg", false)):
			continue
		if int(GameState.party[i].get("hp", 0)) > 0:
			return i
	return -1


func _resolve_battler_texture(b: ArenaBattler, custom_dict: Dictionary = {}) -> Texture2D:
	if not is_instance_valid(b):
		return null
	var d := custom_dict
	if d.is_empty() and b.is_player and b.party_index >= 0 and b.party_index < GameState.party.size():
		d = GameState.party[b.party_index]
	if not d.is_empty():
		if not FusionSpriteBuilder.resolve_effective_sprite_key(d).is_empty():
			var selected := d.duplicate(false)
			if not b.current_form_id.is_empty():
				selected["current_form_id"] = b.current_form_id
			selected["is_shiny"] = b.is_shiny or bool(d.get("is_shiny", false))
			var visual := FusionSpriteBuilder.apply_creature_visual(null, selected)
			if visual.get("texture") != null:
				return visual.texture
		var d_form_id := b.current_form_id if not b.current_form_id.is_empty() else str(d.get("current_form_id", ""))
		var has_dedicated_leg_form := not d_form_id.is_empty() and LegendaryFormManager.has_form(d_form_id)
		var want_shiny_d := b.is_shiny or bool(d.get("is_shiny", false))
		var sr_key := SpriteRegistry.resolve_creature_key(d)
		var sr_alt := SpriteRegistry.get_creature_alt_index(d)
		var is_single_base_d := (not bool(d.get("is_fused", false))) and (not bool(d.get("is_triple_fused", false)))
		var has_custom_standalone_d := is_single_base_d and sr_alt == 0 and (not BW2SpriteAtlas.resolve_standalone_species_path(sr_key).is_empty())
		if not has_dedicated_leg_form and not has_custom_standalone_d and not sr_key.is_empty() and SpriteRegistry.has_manifest_entry(sr_key):
			var d_var := FusionSpriteBuilder.normalize_variant(str(d.get("fusion_sprite_variant", FusionSpriteBuilder.VARIANT_BADASS)))
			if (not bool(d.get("is_fused", false))) or d_var == FusionSpriteBuilder.VARIANT_BADASS:
				var sr_tex := SpriteRegistry.get_battle_sprite(sr_key, sr_alt, want_shiny_d)
				if sr_tex != null:
					return sr_tex
		if not has_dedicated_leg_form and bool(d.get("is_triple_fused", false)):
			var t_ids: Array = d.get("triple_species_ids", []) as Array
			var vis_t := FusionSpriteBuilder.build_triple_fusion_visual(t_ids, want_shiny_d, sr_alt, bool(d.get("is_unstable_chimera", false)))
			var tex_t: Texture2D = vis_t.get("texture") as Texture2D
			if tex_t != null:
				return tex_t
		elif not has_dedicated_leg_form and bool(d.get("is_fused", false)):
			var h_id := str(d.get("head_species_id", d.get("head_id", ""))).strip_edges().to_lower()
			var b_id := str(d.get("body_species_id", d.get("body_id", ""))).strip_edges().to_lower()
			var variant := FusionSpriteBuilder.normalize_variant(str(d.get("fusion_sprite_variant", FusionSpriteBuilder.VARIANT_BADASS)))
			var vis_f := FusionSpriteBuilder.build_fusion_visual(h_id, b_id, want_shiny_d, "", variant, sr_alt)
			var tex_f: Texture2D = vis_f.get("texture") as Texture2D
			if tex_f != null:
				return tex_f
		var sp_key_d := ""
		if not b.current_form_id.is_empty() and LegendaryFormManager.has_form(b.current_form_id):
			sp_key_d = b.current_form_id.strip_edges().to_lower()
		else:
			var merged_d := d.duplicate(true)
			if not b.current_form_id.is_empty():
				merged_d["current_form_id"] = b.current_form_id
			sp_key_d = LegendaryFormManager.resolve_effective_visual_species_id(merged_d)
		if want_shiny_d:
			var ded_sh_d := ShinyVisuals.load_dedicated_shiny_texture(sp_key_d)
			if ded_sh_d != null:
				return ded_sh_d
		var sp_tex := FusionSpriteBuilder._resolve_base_texture(sp_key_d)
		if sp_tex != null:
			return sp_tex
	var b_vis_key := b.current_form_id if (not b.current_form_id.is_empty() and LegendaryFormManager.has_form(b.current_form_id)) else b.species_id
	if b.is_shiny:
		var ded_sh_b := ShinyVisuals.load_dedicated_shiny_texture(b_vis_key)
		if ded_sh_b != null:
			return ded_sh_b
	var has_custom_standalone_b := not BW2SpriteAtlas.resolve_standalone_species_path(b_vis_key).is_empty()
	if not has_custom_standalone_b and SpriteRegistry.has_manifest_entry(b_vis_key):
		var sr_b_tex := SpriteRegistry.get_battle_sprite(b_vis_key, 0, b.is_shiny)
		if sr_b_tex != null:
			return sr_b_tex
	return FusionSpriteBuilder._resolve_base_texture(b_vis_key)


func _resolve_battler_back_info(b: ArenaBattler, custom_dict: Dictionary = {}) -> Dictionary:
	## Resolves a Gen-5 back sprite for the player's fighter in Classic Turn-Based Mode.
	## Custom 2-way & 3-way Infinite Fusions intentionally return {} so they use the
	## authentic Pokémon Infinite Fusion foreground flipped front-sprite presentation!
	if not is_instance_valid(b):
		return {}
	var d := custom_dict
	if d.is_empty() and b.is_player and b.party_index >= 0 and b.party_index < GameState.party.size():
		d = GameState.party[b.party_index]
	if bool(d.get("is_fused", false)) or bool(d.get("is_triple_fused", false)) or b.is_triple_fused:
		return {}
	# A custom front has no matching back. Use the mirrored front like fusions.
	if not FusionSpriteBuilder.resolve_effective_sprite_key(d) in ["", "base:default", "if_alt:0"]:
		return {}
	var form_id := b.current_form_id if not b.current_form_id.is_empty() else str(d.get("current_form_id", ""))
	var want_shiny := b.is_shiny or bool(d.get("is_shiny", false))
	return PortedDexLoader.get_back_sprite_info(b.species_id, want_shiny, form_id)


func _refresh_sprites() -> void:
	if is_instance_valid(player_animator):
		var player_visual_dict: Dictionary = {}
		if player_battler.party_index >= 0 and player_battler.party_index < GameState.party.size():
			player_visual_dict = (GameState.party[player_battler.party_index] as Dictionary).duplicate(true)
		else:
			player_visual_dict = {
				"species_id": player_battler.species_id,
				"types": player_battler.types,
				"ability": player_battler.ability,
				"is_shiny": player_battler.is_shiny,
				"is_fused": false,
			}
		if not player_battler.current_form_id.is_empty():
			player_visual_dict["current_form_id"] = player_battler.current_form_id
		player_visual_dict["held_item"] = player_battler.held_item
		player_visual_dict["types"] = player_battler.types.duplicate()
		player_visual_dict["ability"] = player_battler.ability
		player_animator.apply_creature_visual(player_visual_dict)
		player_animator.set_hp_ratio(float(player_battler.hp) / float(maxi(1, player_battler.max_hp)))

	if is_instance_valid(enemy_animator):
		var enemy_visual_dict: Dictionary = _active_enemy_dict.duplicate(true) if not _active_enemy_dict.is_empty() else {
			"species_id": enemy_battler.species_id,
			"types": enemy_battler.types,
			"ability": enemy_battler.ability,
			"is_shiny": enemy_battler.is_shiny,
			"is_fused": false,
		}
		if not enemy_battler.current_form_id.is_empty():
			enemy_visual_dict["current_form_id"] = enemy_battler.current_form_id
		enemy_visual_dict["held_item"] = enemy_battler.held_item
		enemy_visual_dict["types"] = enemy_battler.types.duplicate()
		enemy_visual_dict["ability"] = enemy_battler.ability
		enemy_animator.apply_creature_visual(enemy_visual_dict)
		enemy_animator.set_hp_ratio(float(enemy_battler.hp) / float(maxi(1, enemy_battler.max_hp)))

	if is_instance_valid(hd2d_stage):
		var p_tex_list: Array[Texture2D] = []
		var e_tex_list: Array[Texture2D] = []
		var p_sp_list: Array[String] = []
		var e_sp_list: Array[String] = []
		var p_back_flags: Array[bool] = []
		var p_shiny_back_flags: Array[bool] = []
		var want_classic_back := is_turn_based_mode()
		var p_slots := pb_engine.player_fighters.size() if is_instance_valid(pb_engine) else 1
		var e_slots := pb_engine.enemy_fighters.size() if is_instance_valid(pb_engine) else 1
		for si in range(maxi(1, p_slots)):
			var pb_slot := player_battlers[si] if si < player_battlers.size() else player_battler
			var pt: Texture2D = null
			var used_back := false
			var used_ded_shiny_back := false
			if want_classic_back and is_instance_valid(pb_slot):
				var binfo := _resolve_battler_back_info(pb_slot)
				if not binfo.is_empty() and binfo.get("texture") is Texture2D:
					pt = binfo["texture"] as Texture2D
					used_back = true
					used_ded_shiny_back = bool(binfo.get("is_dedicated_shiny", false))
			if pt == null:
				pt = _player_sprite.texture if (si == 0 and pb_slot == player_battler and is_instance_valid(_player_sprite) and _player_sprite.texture != null) else _resolve_battler_texture(pb_slot)
			p_tex_list.append(pt)
			p_sp_list.append((pb_slot.current_form_id if not pb_slot.current_form_id.is_empty() else pb_slot.species_id) if is_instance_valid(pb_slot) else "")
			p_back_flags.append(used_back)
			p_shiny_back_flags.append(used_ded_shiny_back)
		for si in range(maxi(1, e_slots)):
			var eb_slot := enemy_battlers[si] if si < enemy_battlers.size() else enemy_battler
			var ed: Dictionary = _enemy_slot_dicts[si] if si < _enemy_slot_dicts.size() else _active_enemy_dict
			var et: Texture2D = null
			if si == 0 and not _triple_boss_fusion_id.is_empty():
				var tb_meta := TriCoreRegistry.get_triple_boss_meta(_triple_boss_fusion_id)
				var tb_sp := str(tb_meta.get("sprite_path", ""))
				if not tb_sp.is_empty() and ResourceLoader.exists(tb_sp):
					et = ResourceLoader.load(tb_sp) as Texture2D
			if et == null:
				et = _enemy_sprite.texture if (si == 0 and eb_slot == enemy_battler and is_instance_valid(_enemy_sprite) and _enemy_sprite.texture != null) else _resolve_battler_texture(eb_slot, ed)
			e_tex_list.append(et)
			e_sp_list.append((eb_slot.current_form_id if not eb_slot.current_form_id.is_empty() else eb_slot.species_id) if is_instance_valid(eb_slot) else "")
		hd2d_stage.sync_all_fighter_visuals(p_tex_list, e_tex_list, p_sp_list, e_sp_list, p_back_flags, p_shiny_back_flags)
	_apply_2d_shiny_warm_arena_contrast()
	_rebuild_bench_switch_strip()


func _apply_2d_shiny_warm_arena_contrast() -> void:
	## Ensures 2D fallback battler sprites also bypass warm ambient tinting on dark/warm arenas
	## using CanvasItemMaterial(LIGHT_MODE_UNSHADED) + subtle 1.08 brightness lift.
	var theme_id := hd2d_stage.active_arena_theme.strip_edges().to_lower() if is_instance_valid(hd2d_stage) else ""
	var is_warm_dark: bool = BattleFighterNode.WARM_OR_DARK_ARENA_THEMES.has(theme_id)
	for pair in [[_player_sprite, player_battler], [_enemy_sprite, enemy_battler]]:
		var sp := pair[0] as Sprite2D
		var b := pair[1] as ArenaBattler
		if not is_instance_valid(sp) or not is_instance_valid(b):
			continue
		if b.is_shiny and is_warm_dark:
			if sp.material == null or sp.material is CanvasItemMaterial:
				var cmat := CanvasItemMaterial.new()
				cmat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
				sp.material = cmat
			sp.modulate = BattleFighterNode.SHINY_WARM_ARENA_LIFT
		elif sp.material is CanvasItemMaterial and (sp.material as CanvasItemMaterial).light_mode == CanvasItemMaterial.LIGHT_MODE_UNSHADED:
			sp.material = null
			sp.modulate = Color.WHITE


# ==============================================================================
# UNIFIED LEGENDARY & MYTHICAL LIVE BATTLE FORM-CHANGE HOOKS
# ==============================================================================

func _check_battle_entry_primal_reversions(check_player: bool = true, check_enemy: bool = true) -> void:
	## Auto-triggers Primal Groudon (Red Orb -> Desolate Land) & Primal Kyogre
	## (Blue Orb -> Primordial Sea) on BattleArena entry or switch-in!
	if check_player and is_instance_valid(player_battler) and player_battler.hp > 0:
		var pf := LegendaryFormManager.check_battle_entry_transform(player_battler)
		if not pf.is_empty():
			apply_live_legendary_form_transform(player_battler, true, pf, true)
	if check_enemy and is_instance_valid(enemy_battler) and enemy_battler.hp > 0:
		var ef := LegendaryFormManager.check_battle_entry_transform(enemy_battler)
		if not ef.is_empty():
			apply_live_legendary_form_transform(enemy_battler, false, ef, true)


func _on_battler_hp_changed_form_check(_cur_hp: int, _max_hp: int, is_player: bool) -> void:
	if _battle_over:
		return
	var b: ArenaBattler = player_battler if is_player else enemy_battler
	if not is_instance_valid(b) or b.hp <= 0:
		return
	var hp_form := LegendaryFormManager.check_in_battle_hp_transform(b)
	if not hp_form.is_empty():
		apply_live_legendary_form_transform(b, is_player, hp_form, true)


func apply_live_legendary_form_transform(battler: ArenaBattler, is_player: bool, form_data: Dictionary, show_toast: bool = true) -> Dictionary:
	## Executes a live in-battle Legendary/Mythical form transform (Primal Reversion,
	## PRML Mega/Ultra, Meloetta Relic Song, Zygarde Power Construct) with crisp
	## TEXTURE_FILTER_NEAREST pixel VFX, weather override, 3D sprite swap & HUD sync!
	if not is_instance_valid(battler) or form_data.is_empty():
		return { "ok": false }
	var res := LegendaryFormManager.apply_live_battle_form_transform(battler, form_data, GameState)
	if not bool(res.get("ok", false)):
		return res

	var fid := str(res.get("form_id", ""))
	var dname := str(res.get("display_name", battler.display_name))
	var accent_col: Color = res.get("vfx_color", Color("#F4A236")) as Color
	var weather_id := str(res.get("weather_id", ""))

	# Determine nearest-neighbor transformation VFX archetype
	var vfx_kind := "mega_ultra"
	if fid == "groudon_primal":
		vfx_kind = "primal_volcanic"
	elif fid == "kyogre_primal":
		vfx_kind = "primal_abyssal"
	elif fid.begins_with("meloetta_"):
		vfx_kind = "meloetta_music"
	elif fid == "zygarde_complete":
		vfx_kind = "zygarde_cells"

	var fxz := Vector2(-2.5, 0.0) if is_player else Vector2(2.5, 0.0)
	if is_instance_valid(pb_engine):
		var match_f: BattleFighterNode = null
		var f_arr: Array[BattleFighterNode] = pb_engine.player_fighters if is_player else pb_engine.enemy_fighters
		for fc in f_arr:
			if is_instance_valid(fc) and fc.battler == battler:
				match_f = fc
				break
		fxz = match_f.arena_pos_xz if is_instance_valid(match_f) else (pb_engine.player_pos if is_player else pb_engine.enemy_pos)
	MesozoicVFXManager.play_form_transform_vfx(self, hd2d_stage, fxz, vfx_kind, accent_col)
	if is_instance_valid(hd2d_stage):
		hd2d_stage.spawn_primal_shockwave(fxz, accent_col)
		hd2d_stage.add_shake(0.24, 0.22)

	# Extreme Weather Hook (Desolate Land / Primordial Sea / Delta Stream)
	var showed_unified_weather_banner := false
	if weather_id == "desolate_land":
		GameState.set_weather(GameState.Weather.SUN, 99.0)
		GameState.active_battle_overworld_weather = "volcanic_ashfall"
		if is_instance_valid(hd2d_stage):
			hd2d_stage.apply_overworld_weather("volcanic_ashfall")
		if is_instance_valid(battle_hud):
			battle_hud.set_overworld_weather_badge("volcanic_ashfall")
			if battle_hud.has_method("show_weather_banner"):
				var dl_msg := "PRIMAL REVERSION: DESOLATE LAND (Fire +50% / Water 0x)" if (show_toast and fid == "groudon_primal") else "DESOLATE LAND: Harsh sun! (Fire +50% / Water 0x)"
				battle_hud.show_weather_banner("desolate_land", dl_msg, Color("#FF6A28"), ZoneBannerRibbon.get_weather_icon_texture("volcanic_ashfall"), 4.0)
				showed_unified_weather_banner = (show_toast and fid == "groudon_primal")
	elif weather_id == "primordial_sea":
		GameState.set_weather(GameState.Weather.RAIN, 99.0)
		GameState.active_battle_overworld_weather = "tropical_rain"
		if is_instance_valid(hd2d_stage):
			hd2d_stage.apply_overworld_weather("tropical_rain")
		if is_instance_valid(battle_hud):
			battle_hud.set_overworld_weather_badge("tropical_rain")
			if battle_hud.has_method("show_weather_banner"):
				var ps_msg := "PRIMAL REVERSION: PRIMORDIAL SEA (Water +50% / Fire 0x)" if (show_toast and fid == "kyogre_primal") else "PRIMORDIAL SEA: Heavy deluge! (Water +50% / Fire 0x)"
				battle_hud.show_weather_banner("primordial_sea", ps_msg, Color("#38B6FF"), ZoneBannerRibbon.get_weather_icon_texture("tropical_rain"), 4.0)
				showed_unified_weather_banner = (show_toast and fid == "kyogre_primal")
	elif weather_id == "delta_stream":
		GameState.set_weather(GameState.Weather.NONE, 0.0)
		if is_instance_valid(battle_hud) and battle_hud.has_method("show_weather_banner"):
			battle_hud.show_weather_banner("delta_stream", "DELTA STREAM · Air shields Flying-types!", Color("#3AE89C"), null, 3.6)
	elif weather_id == "sun":
		if not AbilityManager.is_extreme_weather_active(battler, "primordial_sea") and not AbilityManager.is_extreme_weather_active(battler, "delta_stream"):
			GameState.set_weather(GameState.Weather.SUN, 18.0)
			if is_turn_based_mode() and is_instance_valid(classic_turn_controller):
				classic_turn_controller._weather_turns_left = 8 if battler.get_held_item_id() == "heat_rock" else 5
				classic_turn_controller._sync_hud_field_turns()
			if is_instance_valid(battle_hud) and battle_hud.has_method("show_weather_banner"):
				battle_hud.show_weather_banner("sun", "DROUGHT · Harsh Sun (Fire +50% / Water -50%)", Color("#FF8834"), null, 3.4)
	elif weather_id == "sandstorm":
		if not AbilityManager.is_extreme_weather_active(battler, "desolate_land") and not AbilityManager.is_extreme_weather_active(battler, "primordial_sea") and not AbilityManager.is_extreme_weather_active(battler, "delta_stream"):
			GameState.set_weather(GameState.Weather.SANDSTORM, 18.0)
			if is_turn_based_mode() and is_instance_valid(classic_turn_controller):
				classic_turn_controller._weather_turns_left = 8 if battler.get_held_item_id() == "smooth_rock" else 5
				classic_turn_controller._sync_hud_field_turns()
			if is_instance_valid(battle_hud) and battle_hud.has_method("show_weather_banner"):
				battle_hud.show_weather_banner("sandstorm", "SAND STREAM · Sandstorm (Rock Sp.Def +50%)", Color("#E4BC6A"), null, 3.4)
	if weather_id in ["desolate_land", "primordial_sea", "delta_stream"] and is_turn_based_mode() and is_instance_valid(classic_turn_controller):
		classic_turn_controller._weather_turns_left = 0
		classic_turn_controller._sync_hud_field_turns()

	# Trigger entry-effect Mega abilities (Intimidate, Trace, Pressure, etc.) immediately on Mega Evolution
	var is_mega_fid := fid.ends_with("_mega") or fid.contains("_mega_")
	if is_mega_fid and battler.ability in ["intimidate", "trace", "pressure"]:
		AbilityManager.on_switch_in(battler)

	# Refresh 2D animator, 3D HD-2D billboard, and BattleHUD immediately
	_refresh_sprites()
	if is_instance_valid(battle_hud):
		battle_hud.bind_battlers(player_battler, enemy_battler)
		battle_hud.set_primal_awakened_badge(is_player, battler.is_primal_awakened)
		battle_hud.refresh_type_effectiveness_badges()
	if is_player:
		_player_hp_trail = float(player_battler.hp)
	else:
		_enemy_hp_trail = float(enemy_battler.hp)

	if AudioManager != null:
		AudioManager.play_combat_sfx("primal_awaken", 0.5)
		var form_cry_id := fid if not fid.is_empty() else battler.species_id
		AudioManager.play_cry(form_cry_id, 0.98 if fid == "necrozma_ultra" else 0.94)

	if fid == "necrozma_ultra":
		_play_ultra_burst_screen_flash()
	elif fid == "groudon_primal":
		_play_form_color_screen_flash(Color(1.0, 0.42, 0.14, 0.84), Color(1.0, 0.78, 0.24, 0.48))
	elif fid == "kyogre_primal":
		_play_form_color_screen_flash(Color(0.18, 0.66, 1.0, 0.84), Color(0.56, 0.94, 1.0, 0.48))
	elif fid == "zygarde_complete":
		_play_form_color_screen_flash(Color(0.28, 0.96, 0.56, 0.82), Color(0.74, 1.0, 0.78, 0.46))
	elif is_mega_fid:
		_play_form_color_screen_flash(Color(accent_col.r, accent_col.g, accent_col.b, 0.68), Color(0.86, 1.0, 0.92, 0.40))

	if show_toast:
		var badge_txt := ""
		if fid == "groudon_primal":
			badge_txt = "PRIMAL REVERSION! %s awakened DESOLATE LAND!" % dname.to_upper()
		elif fid == "kyogre_primal":
			badge_txt = "PRIMAL REVERSION! %s summoned PRIMORDIAL SEA!" % dname.to_upper()
		elif fid == "necrozma_ultra":
			badge_txt = "ULTRA BURST! %s blazed with blinding prismatic light!" % dname.to_upper()
		elif fid == "zygarde_complete":
			badge_txt = "POWER CONSTRUCT! %s assembled (+%d Max HP)!" % [dname.to_upper(), int(res.get("hp_gained", 0))]
		elif fid.begins_with("meloetta_"):
			badge_txt = "RELIC SONG! %s shifted into %s!" % [battler.species_id.to_upper(), dname.to_upper()]
		elif is_mega_fid:
			var ab_pretty := str(AbilityManager.get_ability_data(battler.ability).get("name", battler.ability.capitalize())).to_upper()
			badge_txt = "★ MEGA EVOLUTION! %s (%s)!" % [dname.to_upper(), ab_pretty]
		else:
			badge_txt = "FORM AWAKENED! %s surged to life!" % dname.to_upper()
		if not showed_unified_weather_banner:
			enqueue_battle_toast(badge_txt, Color("#122A22") if is_mega_fid else Color(0.11, 0.12, 0.16, 0.95), accent_col, Color("#FFE87C") if is_mega_fid else Color("#FFF4D2"), 3.0)
		if not (is_mega_fid and battler.ability in ["intimidate", "trace", "pressure"]):
			AbilityManager.emit_ability_proc(battler, battler.ability, "")
	queue_redraw()
	return res


func _play_ultra_burst_screen_flash() -> void:
	## Blinding golden-white prismatic flash overlay for Ultra Burst transformation (self-freeing).
	_play_form_color_screen_flash(Color(1.0, 0.99, 0.88, 0.92), Color(1.0, 0.92, 0.42, 0.62))


func _play_form_color_screen_flash(peak_color: Color, mid_color: Color) -> void:
	## Crisp themed full-screen flash overlay for Primal Reversion, Ultra Burst & Power Construct (self-freeing).
	if not is_inside_tree():
		return
	var flash_layer := CanvasLayer.new()
	flash_layer.name = "FormTransformFlashLayer"
	flash_layer.layer = 86
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.color = Color(peak_color.r, peak_color.g, peak_color.b, 0.0)
	flash_layer.add_child(rect)
	add_child(flash_layer)
	var tw := create_tween()
	tw.tween_property(rect, "color", peak_color, 0.10).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(rect, "color", mid_color, 0.12).set_trans(Tween.TRANS_SINE)
	tw.tween_property(rect, "color", Color(mid_color.r, mid_color.g, mid_color.b, 0.0), 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		if is_instance_valid(flash_layer):
			flash_layer.queue_free()
	)


func _build_moves_for_battler(b: ArenaBattler) -> Array[MoveVFXData]:
	var result: Array[MoveVFXData] = []
	if b.party_index >= 0 and b.party_index < GameState.party.size():
		var known: Array = GameState.party[b.party_index].get("moves", [])
		for raw_id in known:
			var mv := MoveDatabase.get_move(str(raw_id))
			if mv != null:
				result.append(mv)
	if not result.is_empty():
		return result

	var primary_type: String = b.types[0] if not b.types.is_empty() else "Normal"
	var m1: MoveVFXData
	if primary_type.to_lower() == "fire":
		m1 = MoveDatabase.get_move("flamethrower")
	elif primary_type.to_lower() == "water":
		m1 = MoveDatabase.get_move("scald")
	elif primary_type.to_lower() == "grass":
		m1 = MoveDatabase.get_move("leaf_blade")
	else:
		m1 = MoveDatabase.get_move("slash")

	return [
		m1,
		MoveDatabase.get_move("knock_off"),
		MoveDatabase.get_move("rapid_spin"),
		MoveDatabase.get_move("stealth_rock"),
	]


func _build_enemy_moves(b: ArenaBattler) -> Array[MoveVFXData]:
	var primary_type: String = b.types[0] if not b.types.is_empty() else "Normal"
	var atk_mv: MoveVFXData
	match primary_type.to_lower():
		"fire":
			atk_mv = MoveDatabase.get_move("ember")
		"water":
			atk_mv = MoveDatabase.get_move("water_gun")
		"grass":
			atk_mv = MoveDatabase.get_move("giga_drain")
		_:
			atk_mv = MoveDatabase.get_move("tackle")
	return [
		atk_mv,
		MoveDatabase.get_move("spikes"),
		MoveDatabase.get_move("toxic_spikes"),
		MoveDatabase.get_move("defog"),
	]


func _build_utility_overlay() -> void:
	# Dedicated HUD Plates & Kinetic Overlay layer (layer = 28 -> cleanly ABOVE rain/weather layer 15!)
	_hud_plates_layer = CanvasLayer.new()
	_hud_plates_layer.name = "BattleHUDPlatesLayer"
	_hud_plates_layer.layer = 28
	add_child(_hud_plates_layer)

	_hud_plates_canvas = Control.new()
	_hud_plates_canvas.name = "BattleHUDPlatesCanvas"
	_hud_plates_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_plates_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_plates_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hud_plates_canvas.draw.connect(_draw_hd2d_hud_overlay)
	_hud_plates_layer.add_child(_hud_plates_canvas)

	_tools_layer = CanvasLayer.new()
	_tools_layer.layer = 35
	add_child(_tools_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MesozoicUIStyle.apply_theme(root)
	_tools_layer.add_child(root)

	# 1. Unified FIFO Carved-Basalt Event Toast Pill — mounted directly into BattleHUD.TopBannerStackVBox!
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "BattleEventToast"
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_toast_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_card_9slice(Color("#1A1B20"), Color("#8C6239"), 8, 3, 2, false))
	if is_instance_valid(battle_hud) and battle_hud.has_method("mount_battle_toast"):
		_toast_center = battle_hud.mount_battle_toast(_toast_panel)
	else:
		var toast_center := CenterContainer.new()
		toast_center.name = "BattleToastCenter"
		toast_center.set_anchors_preset(Control.PRESET_TOP_WIDE)
		toast_center.offset_left = 54
		toast_center.offset_right = -54
		toast_center.offset_top = 46
		toast_center.offset_bottom = 59
		toast_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(toast_center)
		_toast_center = toast_center
		toast_center.add_child(_toast_panel)

	_log_label = Label.new()
	_log_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_log_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_log_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_log_label.add_theme_font_override("font", BattleHUD.get_display_font())
	_log_label.add_theme_font_size_override("font_size", 7)
	_log_label.add_theme_color_override("font_color", Color("#F6EED9"))
	_log_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.06, 0.70))
	_log_label.add_theme_constant_override("shadow_offset_x", 1)
	_log_label.add_theme_constant_override("shadow_offset_y", 1)
	_toast_panel.add_child(_log_label)

	# 2. Top-Right Utility Icons Cluster (Battle Style [TB/RT] | Controls [H] | Inspect [I] | Bag [B] | Run (wild) | Fullscreen | Settings)
	_top_right_util_bar = HBoxContainer.new()
	_top_right_util_bar.name = "TopRightUtilityBar"
	_top_right_util_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_top_right_util_bar.offset_left = -136
	_top_right_util_bar.offset_right = -4
	_top_right_util_bar.offset_top = 30
	_top_right_util_bar.offset_bottom = 44
	_top_right_util_bar.alignment = BoxContainer.ALIGNMENT_END
	_top_right_util_bar.add_theme_constant_override("separation", 2)
	root.add_child(_top_right_util_bar)

	var icon_btn_sb_info := _make_pill_btn_style(Color("#1A1B20"), Color("#8C6239"), 3)
	icon_btn_sb_info.border_width_bottom = 2
	icon_btn_sb_info.set_content_margin_all(1)
	var icon_btn_sb_hover := _make_pill_btn_style(Color("#28241C"), Color("#FFE28A"), 3)
	icon_btn_sb_hover.border_width_bottom = 2
	icon_btn_sb_hover.set_content_margin_all(1)
	var icon_btn_sb_press := _make_pill_btn_style(Color("#362814"), Color("#F4A236"), 3)
	icon_btn_sb_press.border_width_bottom = 1
	icon_btn_sb_press.set_content_margin_all(1)

	_battle_style_btn = _make_util_btn("RT", Color("#1A1B20"), Color("#8C6239"))
	_battle_style_btn.name = "BattleStyleToggleButton"
	_battle_style_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	_battle_style_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_battle_style_btn.custom_minimum_size = Vector2(22.0, 14.0)
	_battle_style_btn.tooltip_text = "Switch Battle Style: Real-Time Arena ↔ Classic Pokémon Turn-Based"
	_battle_style_btn.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	_battle_style_btn.add_theme_font_size_override("font_size", 6)
	_battle_style_btn.add_theme_color_override("font_color", Color("#76DCFF"))
	_battle_style_btn.add_theme_stylebox_override("normal", icon_btn_sb_info.duplicate())
	_battle_style_btn.add_theme_stylebox_override("hover", icon_btn_sb_hover.duplicate())
	_battle_style_btn.add_theme_stylebox_override("pressed", icon_btn_sb_press.duplicate())
	_battle_style_btn.mouse_entered.connect(func() -> void:
		if is_instance_valid(battle_hud) and not is_turn_based_mode():
			battle_hud.show_dock_inspect("BATTLE STYLE  •  CLICK TO SWITCH BETWEEN REAL-TIME ARENA & CLASSIC POKÉMON TURN-BASED", Color("#FFE28A"))
	)
	_battle_style_btn.mouse_exited.connect(func() -> void:
		if is_instance_valid(battle_hud):
			battle_hud.clear_dock_inspect()
	)
	_battle_style_btn.pressed.connect(func() -> void:
		toggle_battle_style_live(true)
	)
	_top_right_util_bar.add_child(_battle_style_btn)

	_help_util_btn = _make_util_btn("?", Color("#1A1B20"), Color("#8C6239"))
	_help_util_btn.name = "BattleControlsHelpButton"
	_help_util_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	_help_util_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_help_util_btn.custom_minimum_size = Vector2(15.0, 14.0)
	_help_util_btn.tooltip_text = "[H] Battle Controls Guide (Pauses Battle)"
	_help_util_btn.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	_help_util_btn.add_theme_font_size_override("font_size", 6)
	_help_util_btn.add_theme_color_override("font_color", Color("#8CE8FF"))
	_help_util_btn.add_theme_stylebox_override("normal", icon_btn_sb_info.duplicate())
	_help_util_btn.add_theme_stylebox_override("hover", icon_btn_sb_hover.duplicate())
	_help_util_btn.add_theme_stylebox_override("pressed", icon_btn_sb_press.duplicate())
	_help_util_btn.mouse_entered.connect(func() -> void:
		if is_instance_valid(battle_hud):
			battle_hud.show_dock_inspect("[H] BATTLE CONTROLS GUIDE  •  PB RANKED SHORTCUTS & KEYBINDS (PAUSES BATTLE)", Color("#8CE8FF"))
	)
	_help_util_btn.mouse_exited.connect(func() -> void:
		if is_instance_valid(battle_hud):
			battle_hud.clear_dock_inspect()
	)
	_help_util_btn.pressed.connect(toggle_battle_controls_help)
	_top_right_util_bar.add_child(_help_util_btn)

	_summary_util_btn = _make_util_btn("I", Color("#1A1B20"), Color("#8C6239"))
	_summary_util_btn.name = "BattleSummaryButton"
	_summary_util_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_summary_util_btn.custom_minimum_size = Vector2(15.0, 14.0)
	_summary_util_btn.tooltip_text = "[I] Inspect Creature Summary (Pauses Battle)"
	_summary_util_btn.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	_summary_util_btn.add_theme_font_size_override("font_size", 6)
	_summary_util_btn.add_theme_color_override("font_color", Color("#FFE28A"))
	_summary_util_btn.add_theme_stylebox_override("normal", icon_btn_sb_info.duplicate())
	_summary_util_btn.add_theme_stylebox_override("hover", icon_btn_sb_hover.duplicate())
	_summary_util_btn.add_theme_stylebox_override("pressed", icon_btn_sb_press.duplicate())
	_summary_util_btn.mouse_entered.connect(func() -> void:
		if is_instance_valid(battle_hud):
			battle_hud.show_dock_inspect("[I] PARTNER SUMMARY  •  STATS, ABILITY, MOVES & HELD RELIC (PAUSES BATTLE)", Color("#FFE28A"))
	)
	_summary_util_btn.mouse_exited.connect(func() -> void:
		if is_instance_valid(battle_hud):
			battle_hud.clear_dock_inspect()
	)
	_summary_util_btn.pressed.connect(func() -> void: open_battle_summary(_active_party_idx))
	_top_right_util_bar.add_child(_summary_util_btn)

	_bag_util_btn = _make_util_btn("B", Color("#1A1B20"), Color("#8C6239"))
	_bag_util_btn.name = "BattleBagButton"
	_bag_util_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_bag_util_btn.custom_minimum_size = Vector2(15.0, 14.0)
	_bag_util_btn.tooltip_text = "[B] Open Bag & Pokeballs (Pauses Battle)"
	_bag_util_btn.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	_bag_util_btn.add_theme_font_size_override("font_size", 6)
	_bag_util_btn.add_theme_color_override("font_color", Color("#F4A236"))
	_bag_util_btn.add_theme_stylebox_override("normal", icon_btn_sb_info.duplicate())
	_bag_util_btn.add_theme_stylebox_override("hover", icon_btn_sb_hover.duplicate())
	_bag_util_btn.add_theme_stylebox_override("pressed", icon_btn_sb_press.duplicate())
	_bag_util_btn.mouse_entered.connect(func() -> void:
		if is_instance_valid(battle_hud):
			battle_hud.show_dock_inspect("[B] BATTLE BAG  •  POTIONS, STATUS CURES & POKEBALLS (PAUSES BATTLE)", Color("#F4A236"))
	)
	_bag_util_btn.mouse_exited.connect(func() -> void:
		if is_instance_valid(battle_hud):
			battle_hud.clear_dock_inspect()
	)
	_bag_util_btn.pressed.connect(func() -> void: open_battle_bag())
	_top_right_util_bar.add_child(_bag_util_btn)

	var icon_btn_sb_flee := _make_pill_btn_style(Color("#1E1618"), Color("#A64A3E"), 3)
	icon_btn_sb_flee.border_width_bottom = 2
	icon_btn_sb_flee.set_content_margin_all(1)
	var icon_btn_sb_flee_hov := _make_pill_btn_style(Color("#321B1D"), Color("#FF6A58"), 3)
	icon_btn_sb_flee_hov.border_width_bottom = 2
	icon_btn_sb_flee_hov.set_content_margin_all(1)
	_flee_btn = _make_util_btn("", Color("#1E1618"), Color("#A64A3E"))
	_flee_btn.name = "RunBattleButton"
	_flee_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_flee_btn.custom_minimum_size = Vector2(15.0, 14.0)
	_flee_btn.icon = _make_flee_icon()
	_flee_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_flee_btn.expand_icon = false
	_flee_btn.tooltip_text = "Run"
	_flee_btn.add_theme_stylebox_override("normal", icon_btn_sb_flee)
	_flee_btn.add_theme_stylebox_override("hover", icon_btn_sb_flee_hov)
	_flee_btn.add_theme_stylebox_override("pressed", icon_btn_sb_press.duplicate())
	_flee_btn.mouse_entered.connect(func() -> void:
		if is_instance_valid(battle_hud):
			battle_hud.show_dock_inspect("RUN  •  LEAVE THE WILD ENCOUNTER", Color("#E8523A"))
	)
	_flee_btn.mouse_exited.connect(func() -> void:
		if is_instance_valid(battle_hud):
			battle_hud.clear_dock_inspect()
	)
	_flee_btn.pressed.connect(_on_flee_util_btn_pressed)
	_top_right_util_bar.add_child(_flee_btn)

	var icon_btn_sb_util := _make_pill_btn_style(Color("#1A1B20"), Color("#8C6239"), 3)
	icon_btn_sb_util.border_width_bottom = 2
	icon_btn_sb_util.set_content_margin_all(1)
	_fullscreen_btn = _make_util_btn("", Color("#1A1B20"), Color("#8C6239"))
	_fullscreen_btn.name = "FullscreenBattleButton"
	_fullscreen_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_fullscreen_btn.custom_minimum_size = Vector2(15.0, 14.0)
	_fullscreen_btn.icon = _make_fullscreen_icon()
	_fullscreen_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fullscreen_btn.expand_icon = false
	_fullscreen_btn.tooltip_text = "Toggle Fullscreen [F11]"
	_fullscreen_btn.add_theme_stylebox_override("normal", icon_btn_sb_util)
	_fullscreen_btn.add_theme_stylebox_override("hover", icon_btn_sb_hover.duplicate())
	_fullscreen_btn.add_theme_stylebox_override("pressed", icon_btn_sb_press.duplicate())
	_fullscreen_btn.mouse_entered.connect(func() -> void:
		if is_instance_valid(battle_hud):
			battle_hud.show_dock_inspect("[F11] FULLSCREEN  •  TOGGLE WINDOWED / EXCLUSIVE FULLSCREEN", Color("#F4A236"))
	)
	_fullscreen_btn.mouse_exited.connect(func() -> void:
		if is_instance_valid(battle_hud):
			battle_hud.clear_dock_inspect()
	)
	_fullscreen_btn.pressed.connect(_toggle_fullscreen_mode)
	_top_right_util_bar.add_child(_fullscreen_btn)

	_settings_btn = _make_util_btn("", Color("#1A1B20"), Color("#8C6239"))
	_settings_btn.name = "BattleSettingsButton"
	_settings_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	_settings_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_settings_btn.custom_minimum_size = Vector2(15.0, 14.0)
	_settings_btn.icon = _make_settings_gear_icon()
	_settings_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_settings_btn.expand_icon = false
	_settings_btn.tooltip_text = "Battle & Audio Settings (Pauses Battle)"
	_settings_btn.add_theme_stylebox_override("normal", icon_btn_sb_util.duplicate())
	_settings_btn.add_theme_stylebox_override("hover", icon_btn_sb_hover.duplicate())
	_settings_btn.add_theme_stylebox_override("pressed", icon_btn_sb_press.duplicate())
	_settings_btn.mouse_entered.connect(func() -> void:
		if is_instance_valid(battle_hud):
			battle_hud.show_dock_inspect("BATTLE & AUDIO SETTINGS  •  AUTO-GUARD, CAMERA [F2] & MUTE (PAUSES BATTLE)", Color("#F4A236"))
	)
	_settings_btn.mouse_exited.connect(func() -> void:
		if is_instance_valid(battle_hud):
			battle_hud.clear_dock_inspect()
	)
	_settings_btn.pressed.connect(func() -> void:
		if is_instance_valid(_settings_dropdown):
			if is_instance_valid(_controls_help_overlay) and _controls_help_overlay.visible:
				set_battle_controls_help_visible(false)
			_settings_dropdown.visible = not _settings_dropdown.visible
			set_battle_pause_reason("settings_dropdown", _settings_dropdown.visible)
			if AudioManager != null:
				AudioManager.play_ui_sfx("cursor")
	)
	_top_right_util_bar.add_child(_settings_btn)

	_settings_dropdown = PanelContainer.new()
	_settings_dropdown.name = "BattleSettingsDropdown"
	_settings_dropdown.process_mode = Node.PROCESS_MODE_ALWAYS
	_settings_dropdown.visible = false
	_settings_dropdown.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_settings_dropdown.offset_left = -114
	_settings_dropdown.offset_right = -4
	_settings_dropdown.offset_top = 44
	_settings_dropdown.offset_bottom = 148
	var dd_sb := StyleBoxFlat.new()
	dd_sb.bg_color = Color("#1A1B20")
	dd_sb.border_color = Color("#8C6239")
	dd_sb.border_width_left = 1
	dd_sb.border_width_right = 1
	dd_sb.border_width_top = 1
	dd_sb.border_width_bottom = 2
	dd_sb.set_corner_radius_all(3)
	dd_sb.anti_aliasing = false
	dd_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.52)
	dd_sb.shadow_size = 4
	dd_sb.set_content_margin_all(4)
	_settings_dropdown.add_theme_stylebox_override("panel", dd_sb)
	root.add_child(_settings_dropdown)

	var dd_vb := VBoxContainer.new()
	dd_vb.add_theme_constant_override("separation", 2)
	_settings_dropdown.add_child(dd_vb)

	_battle_style_dropdown_btn = _make_util_btn("Battle Style: Real-Time", Color("#221C14"), Color("#C89B4B"))
	_battle_style_dropdown_btn.name = "BattleStyleDropdownButton"
	_battle_style_dropdown_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_battle_style_dropdown_btn.add_theme_color_override("font_color", Color("#FFE28A"))
	_battle_style_dropdown_btn.pressed.connect(func() -> void:
		toggle_battle_style_live(true)
	)
	dd_vb.add_child(_battle_style_dropdown_btn)

	_auto_atk_btn = _make_util_btn("Auto Attacks: ON", Color("#14151A"), Color("#8C6239"))
	_auto_atk_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_auto_atk_btn.pressed.connect(func() -> void:
		if is_instance_valid(pb_engine):
			pb_engine.toggle_auto_attacks()
	)
	dd_vb.add_child(_auto_atk_btn)

	_auto_grd_btn = _make_util_btn("Auto Guard: ON", Color("#14151A"), Color("#8C6239"))
	_auto_grd_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_auto_grd_btn.pressed.connect(func() -> void:
		if is_instance_valid(pb_engine):
			pb_engine.toggle_auto_guard()
	)
	dd_vb.add_child(_auto_grd_btn)

	_no_queue_btn = _make_util_btn("Don't Queue: OFF", Color("#14151A"), Color("#8C6239"))
	_no_queue_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_no_queue_btn.pressed.connect(func() -> void:
		if TrainerSettings != null:
			TrainerSettings.set_dont_queue_presses(not TrainerSettings.dont_queue_presses, false)
			_refresh_pb_control_buttons()
	)
	dd_vb.add_child(_no_queue_btn)

	_start_man_btn = _make_util_btn("Start Manual: OFF", Color("#14151A"), Color("#8C6239"))
	_start_man_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_start_man_btn.pressed.connect(func() -> void:
		if TrainerSettings != null:
			TrainerSettings.set_start_in_manual(not TrainerSettings.start_in_manual, false)
			_refresh_pb_control_buttons()
	)
	dd_vb.add_child(_start_man_btn)

	_calm_btn = _make_util_btn("Calm Camera: OFF", Color("#14151A"), Color("#8C6239"))
	_calm_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_calm_btn.pressed.connect(func() -> void:
		if TrainerSettings != null:
			TrainerSettings.set_calm_camera(not TrainerSettings.calm_camera, false)
			_refresh_pb_control_buttons()
	)
	dd_vb.add_child(_calm_btn)

	_cam_btn = _make_util_btn("Camera: Side", Color("#14151A"), Color("#8C6239"))
	_cam_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_cam_btn.pressed.connect(func() -> void:
		if TrainerSettings != null:
			TrainerSettings.toggle_battle_camera_mode(false)
			_refresh_pb_control_buttons()
	)
	dd_vb.add_child(_cam_btn)

	_audio_mute_btn = _make_util_btn("Audio: ON", Color("#14151A"), Color("#8C6239"))
	_audio_mute_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_audio_mute_btn.pressed.connect(func() -> void:
		AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))
		_refresh_pb_control_buttons()
	)
	dd_vb.add_child(_audio_mute_btn)

	var full_opts_btn := _make_util_btn("Options Menu...", Color(0.20, 0.16, 0.10, 0.98), Color("#C89B4B"))
	full_opts_btn.name = "BattleOpenOptionsButton"
	full_opts_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	full_opts_btn.pressed.connect(open_battle_options_menu)
	dd_vb.add_child(full_opts_btn)

	_build_battle_controls_help_overlay(root)

	# 3. Bottom-Left Direct Bench Switch Strip — mounted directly inside BattleHUD.BottomBenchDock!
	var bench_host: Control = battle_hud.get_bench_dock() if (battle_hud != null and is_instance_valid(battle_hud.get_bench_dock())) else root
	_bench_strip = HBoxContainer.new()
	_bench_strip.name = "DirectBenchSwitchStrip"
	_bench_strip.visible = true
	_bench_strip.add_theme_constant_override("separation", 2)
	bench_host.add_child(_bench_strip)

	# Hidden switch proxy button so BattleHUD.refresh_trapped_state() locks bench slots cleanly
	_swap_btn = _make_util_btn("SWAP", Color(0.06, 0.11, 0.18, 0.88), Color(0.36, 0.76, 0.92, 0.82))
	_swap_btn.name = "PartySwapDockButton"
	_swap_btn.visible = false
	_swap_btn.pressed.connect(_open_tactical_swap_wheel)
	root.add_child(_swap_btn)
	_switch_proxy_btn = _swap_btn
	if battle_hud != null:
		battle_hud.switch_button = _swap_btn
		battle_hud.refresh_trapped_state()

	# Hidden Q/E proxy buttons (visual Q/E badges render directly on 2v2 broadcast headers!)
	_focus_btn = _make_util_btn("Q:P1", Color(0.14, 0.12, 0.08, 0.84), Color(0.84, 0.66, 0.24, 0.80))
	_focus_btn.visible = false
	_focus_btn.pressed.connect(func() -> void:
		if is_instance_valid(pb_engine):
			pb_engine.swap_player_focus()
	)
	root.add_child(_focus_btn)

	_target_btn = _make_util_btn("E:F1", Color(0.16, 0.08, 0.09, 0.84), Color(0.86, 0.34, 0.30, 0.80))
	_target_btn.visible = false
	_target_btn.pressed.connect(func() -> void:
		if is_instance_valid(pb_engine):
			pb_engine.cycle_enemy_target()
	)
	root.add_child(_target_btn)

	# 4. Bottom-Right Carved-Basalt & Bronze Icon-Backed Tactical Action Cluster (34px tall, spacious 25.5px tiles): PRML | DDG | GRD | AUTO!
	var util_host: Control = battle_hud.get_utility_dock() if (battle_hud != null and is_instance_valid(battle_hud.get_utility_dock())) else root
	var belt_host: Control = battle_hud.get_quick_belt_dock() if (battle_hud != null and battle_hud.has_method("get_quick_belt_dock") and is_instance_valid(battle_hud.get_quick_belt_dock())) else util_host

	if battle_hud != null:
		var p_btn := battle_hud.get_primal_button()
		if is_instance_valid(p_btn) and p_btn.get_parent() != null:
			p_btn.get_parent().remove_child(p_btn)
			p_btn.visible = true
			p_btn.focus_mode = Control.FOCUS_NONE
			p_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			p_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
			p_btn.custom_minimum_size = Vector2(25.5, 34.0)
			p_btn.text = "PRML"
			p_btn.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
			p_btn.add_theme_font_size_override("font_size", 6)
			p_btn.add_theme_constant_override("outline_size", 0)
			p_btn.add_theme_stylebox_override("normal", _make_tactical_dock_style(Color("#1A1B20"), Color("#8C6239")))
			p_btn.add_theme_stylebox_override("hover", _make_tactical_dock_style(Color("#2D2112"), Color("#FFE28A")))
			p_btn.add_theme_stylebox_override("pressed", _make_tactical_dock_style(Color("#3C2B14"), Color("#FFE28A"), true))
			p_btn.add_theme_stylebox_override("disabled", _make_tactical_dock_style(Color("#16171C"), Color("#684E32")))
			p_btn.tooltip_text = "[R] Primal Awakening (Fills to 100% — Once per Battle)"
			for ch in p_btn.get_children():
				if ch is ProgressBar:
					(ch as Control).visible = false
			var hex_gauge := Control.new()
			hex_gauge.name = "PrimalHexGauge"
			hex_gauge.set_anchors_preset(Control.PRESET_FULL_RECT)
			hex_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hex_gauge.draw.connect(_draw_primal_hex_gauge.bind(hex_gauge, p_btn))
			p_btn.add_child(hex_gauge)
			var p_flame := TextureRect.new()
			p_flame.name = "PrimalFlameIcon"
			p_flame.texture = _make_primal_flame_icon()
			p_flame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			p_flame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			p_flame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			p_flame.mouse_filter = Control.MOUSE_FILTER_IGNORE
			p_flame.anchor_left = 0.5
			p_flame.anchor_right = 0.5
			p_flame.anchor_top = 0.0
			p_flame.anchor_bottom = 0.0
			p_flame.offset_left = -4.2
			p_flame.offset_right = 4.2
			p_flame.offset_top = 11.2
			p_flame.offset_bottom = 19.6
			p_btn.add_child(p_flame)
			battle_hud.attach_tactical_keybind_badge(p_btn, "PrimalKeyBadge", "R")
			var p_icon := p_btn.get_node_or_null("PrimalFlameIcon") as TextureRect
			p_btn.mouse_entered.connect(func() -> void:
				if not is_instance_valid(battle_hud):
					return
				var pct := int(round(float(p_btn.get_meta("primal_charge_pct", 0.0))))
				var aw := bool(p_btn.get_meta("primal_awakened", false))
				var st := "APEX OVERCLOCK ACTIVE!" if aw else ("READY — PRESS [R]!" if pct >= 100 else "CHARGE %d%%" % pct)
				battle_hud.show_dock_inspect("[R] PRIMAL AWAKENING  •  %s  •  1.25× OVERCLOCK ONCE PER BATTLE" % st, Color("#F4A236"), p_icon.texture if is_instance_valid(p_icon) else null)
			)
			p_btn.mouse_exited.connect(func() -> void:
				if is_instance_valid(battle_hud):
					battle_hud.clear_dock_inspect()
			)
			_primal_hud_btn = p_btn
			util_host.add_child(p_btn)

	_dodge_btn = _make_tactical_action_btn("DDG", _make_dodge_dash_icon(), "DodgeIcon", Color("#1A1B20"), Color("#8C6239"), Vector2(25.5, 34.0))
	_dodge_btn.name = "DodgeActionButton"
	_dodge_btn.tooltip_text = "[Space / Q / Mid-Click] Dodge Roll — Quick evasive dash with brief invincibility (2 charges)"
	if battle_hud != null:
		battle_hud.attach_tactical_keybind_badge(_dodge_btn, "DodgeKeyBadge", "SPC")
	_dodge_btn.pressed.connect(func() -> void:
		if is_instance_valid(pb_engine):
			var d_dir := Vector2(
				(1.0 if Input.is_action_pressed("move_right") else 0.0) - (1.0 if Input.is_action_pressed("move_left") else 0.0),
				(1.0 if Input.is_action_pressed("move_down") else 0.0) - (1.0 if Input.is_action_pressed("move_up") else 0.0)
			)
			if pb_engine.trigger_dodge(true, d_dir):
				_flash_dock_button(_dodge_btn, Color("#4CE6FF"))
			_refresh_pb_control_buttons()
	)
	_dodge_btn.mouse_entered.connect(func() -> void:
		if not is_instance_valid(battle_hud):
			return
		var ch := int(_dodge_btn.get_meta("dodge_charges", 2))
		var fat := bool(_dodge_btn.get_meta("dodge_fatigued", false))
		var cd_s := float(_dodge_btn.get_meta("dodge_cd_sec", 0.0))
		var extra := ("RECHARGING %.1fs" % cd_s) if ch < PBRankedArenaEngine.DODGE_MAX_CHARGES else "READY"
		if fat:
			extra = "FATIGUED • " + extra
		battle_hud.show_dock_inspect("[SPACE / Q] DODGE ROLL  •  %d/%d CHARGES (%s)  •  INVINCIBLE DASH" % [ch, PBRankedArenaEngine.DODGE_MAX_CHARGES, extra], Color("#4CE6FF"), (_dodge_btn.get_node_or_null("DodgeIcon") as TextureRect).texture if is_instance_valid(_dodge_btn.get_node_or_null("DodgeIcon")) else null)
	)
	_dodge_btn.mouse_exited.connect(func() -> void:
		if is_instance_valid(battle_hud):
			battle_hud.clear_dock_inspect()
	)
	_dodge_cd_fill = ColorRect.new()
	_dodge_cd_fill.name = "DodgeCooldownFill"
	_dodge_cd_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dodge_cd_fill.color = Color(0.02, 0.04, 0.09, 0.56)
	_dodge_cd_fill.anchor_left = 0.0
	_dodge_cd_fill.anchor_top = 0.0
	_dodge_cd_fill.anchor_bottom = 1.0
	_dodge_cd_fill.anchor_right = 0.0
	_dodge_cd_fill.visible = false
	_dodge_btn.add_child(_dodge_cd_fill)
	_dodge_radial_overlay = Control.new()
	_dodge_radial_overlay.name = "DodgeRadialCooldownOverlay"
	_dodge_radial_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dodge_radial_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dodge_radial_overlay.z_index = 3
	_dodge_radial_overlay.draw.connect(_draw_dodge_cooldown_overlay.bind(_dodge_radial_overlay, _dodge_btn))
	_dodge_btn.add_child(_dodge_radial_overlay)
	util_host.add_child(_dodge_btn)

	_guard_btn = _make_tactical_action_btn("GRD", _make_guard_shield_icon(), "GuardIcon", Color("#1A1B20"), Color("#8C6239"), Vector2(25.5, 34.0))
	_guard_btn.name = "GuardActionButton"
	_guard_btn.tooltip_text = "[Shift / G / Right-Click / E] Guard & Parry — Block hits, or time right before impact for a Perfect Parry!"
	if battle_hud != null:
		battle_hud.attach_tactical_keybind_badge(_guard_btn, "GuardKeyBadge", "SHF")
	_guard_btn.pressed.connect(func() -> void:
		if is_instance_valid(pb_engine):
			if pb_engine.trigger_guard(true):
				_flash_dock_button(_guard_btn, Color("#F4A236"))
			_refresh_pb_control_buttons()
	)
	_guard_btn.mouse_entered.connect(func() -> void:
		if not is_instance_valid(battle_hud):
			return
		var st := floori(float(_guard_btn.get_meta("guard_strain", 0.0)) * 100.0 / PBRankedArenaEngine.GUARD_STRAIN_MAX)
		var g_cd := float(_guard_btn.get_meta("guard_cd_sec", 0.0))
		var status_s := ("CD %.1fs" % g_cd) if g_cd > 0.05 else ("STRAIN %d%%" % st)
		battle_hud.show_dock_inspect("[SHIFT / G / RMB] GUARD & PARRY  •  %s  •  BLOCK OR TIME IMPACT FOR PARRY!" % status_s, Color("#E4A846"), (_guard_btn.get_node_or_null("GuardIcon") as TextureRect).texture if is_instance_valid(_guard_btn.get_node_or_null("GuardIcon")) else null)
	)
	_guard_btn.mouse_exited.connect(func() -> void:
		if is_instance_valid(battle_hud):
			battle_hud.clear_dock_inspect()
	)
	_guard_cd_fill = ColorRect.new()
	_guard_cd_fill.name = "GuardCooldownFill"
	_guard_cd_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_guard_cd_fill.color = Color(0.02, 0.04, 0.09, 0.56)
	_guard_cd_fill.anchor_left = 0.0
	_guard_cd_fill.anchor_top = 0.0
	_guard_cd_fill.anchor_bottom = 1.0
	_guard_cd_fill.anchor_right = 0.0
	_guard_cd_fill.visible = false
	_guard_btn.add_child(_guard_cd_fill)
	_guard_radial_overlay = Control.new()
	_guard_radial_overlay.name = "GuardRadialCooldownOverlay"
	_guard_radial_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_guard_radial_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_guard_radial_overlay.z_index = 3
	_guard_radial_overlay.draw.connect(_draw_guard_cooldown_overlay.bind(_guard_radial_overlay, _guard_btn))
	_guard_btn.add_child(_guard_radial_overlay)
	util_host.add_child(_guard_btn)

	_mode_btn = _make_tactical_action_btn("AUTO", null, "", Color("#241C12"), Color("#F4A236"), Vector2(25.5, 34.0))
	_mode_btn.name = "AutoModeButton"
	_mode_btn.tooltip_text = "[M] Toggle AUTO / MANUAL — Move cards [1-4], WASD/Click-Move, Dodge [Space] & Guard [Shift/G] work in BOTH modes!"
	_mode_btn.set_meta("is_manual_mode", false)
	var led_ctrl := Control.new()
	led_ctrl.name = "AutoLedIndicator"
	led_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	led_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	led_ctrl.draw.connect(_draw_auto_led_indicator.bind(led_ctrl, _mode_btn))
	_mode_btn.add_child(led_ctrl)
	if battle_hud != null:
		battle_hud.attach_auto_mode_keybind_badge(_mode_btn)
	_mode_btn.pressed.connect(_toggle_battle_auto_manual)
	_mode_btn.mouse_entered.connect(func() -> void:
		if not is_instance_valid(battle_hud):
			return
		var is_man := bool(_mode_btn.get_meta("is_manual_mode", false))
		var cur_m := "MANUAL CONTROL" if is_man else "AUTO-COMBAT ACTIVE"
		battle_hud.show_dock_inspect("[M] %s  •  CLICK TO SWITCH  •  [1-4] MOVES WORK ANYTIME" % cur_m, Color("#4CC8F0") if is_man else Color("#F4A236"))
	)
	_mode_btn.mouse_exited.connect(func() -> void:
		if is_instance_valid(battle_hud):
			battle_hud.clear_dock_inspect()
	)
	util_host.add_child(_mode_btn)

	# Keep hidden catch divider reference for backward compatibility (Heal & Catch now sit cleanly in Upper Right Quick Belt!)
	_catch_divider = ColorRect.new()
	_catch_divider.name = "CatchZoneDivider"
	_catch_divider.visible = false
	_catch_divider.color = Color(0.0, 0.0, 0.0, 0.0)
	_catch_divider.custom_minimum_size = Vector2(2.0, 28.0)
	_catch_divider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_catch_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	util_host.add_child(_catch_divider)

	# Upper-Right Quick-Belt Pill 1: Spacious Horizontal Quick-Heal Slot (56x16 — zero icon/text collision!)
	_quick_heal_btn = Button.new()
	_quick_heal_btn.name = "QuickHealSlotButton"
	_quick_heal_btn.text = "HEAL"
	_quick_heal_btn.focus_mode = Control.FOCUS_NONE
	_quick_heal_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_quick_heal_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_quick_heal_btn.custom_minimum_size = Vector2(56.0, 16.0)
	_quick_heal_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_quick_heal_btn.tooltip_text = "[5 / U] Quick-Heal Active Partner • [Shift+5 / RMB / Scroll]: Cycle Healing Item"
	_quick_heal_btn.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	_quick_heal_btn.add_theme_font_size_override("font_size", 6)
	_quick_heal_btn.add_theme_color_override("font_color", Color("#74F4B8"))
	_quick_heal_btn.add_theme_color_override("font_hover_color", Color("#B6FFD8"))
	_quick_heal_btn.add_theme_color_override("font_disabled_color", Color("#8C8478"))
	_quick_heal_btn.add_theme_stylebox_override("normal", _make_quick_belt_style(Color("#1A1B20"), Color("#4B9E78"), 29, 12))
	_quick_heal_btn.add_theme_stylebox_override("hover", _make_quick_belt_style(Color("#22322A"), Color("#86FFC4"), 29, 12))
	_quick_heal_btn.add_theme_stylebox_override("pressed", _make_quick_belt_style(Color("#1B2D24"), Color("#FFE28A"), 29, 12, true))
	_quick_heal_btn.add_theme_stylebox_override("disabled", _make_quick_belt_style(Color("#14151A"), Color("#52402E"), 29, 12, true))
	_quick_heal_icon_rect = TextureRect.new()
	_quick_heal_icon_rect.name = "QuickHealIcon"
	_quick_heal_icon_rect.texture = _make_quick_heal_potion_icon()
	_quick_heal_icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_quick_heal_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_quick_heal_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_quick_heal_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quick_heal_icon_rect.position = Vector2(3.0, 3.0)
	_quick_heal_icon_rect.size = Vector2(10.0, 10.0)
	_quick_heal_btn.add_child(_quick_heal_icon_rect)
	_quick_heal_qty_lbl = Label.new()
	_quick_heal_qty_lbl.name = "QuickHealCountLabel"
	_quick_heal_qty_lbl.text = "x0"
	_quick_heal_qty_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quick_heal_qty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_quick_heal_qty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_quick_heal_qty_lbl.position = Vector2(14.0, 1.0)
	_quick_heal_qty_lbl.size = Vector2(15.0, 14.0)
	_quick_heal_qty_lbl.add_theme_font_override("font", BattleHUD.get_display_font())
	_quick_heal_qty_lbl.add_theme_font_size_override("font_size", 6)
	_quick_heal_qty_lbl.add_theme_color_override("font_color", Color("#F6EED9"))
	_quick_heal_qty_lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.05, 0.68))
	_quick_heal_qty_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_quick_heal_qty_lbl.add_theme_constant_override("shadow_offset_y", 1)
	_quick_heal_btn.add_child(_quick_heal_qty_lbl)
	_quick_heal_cd_fill = ColorRect.new()
	_quick_heal_cd_fill.name = "QuickHealCooldownFill"
	_quick_heal_cd_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quick_heal_cd_fill.color = Color(0.02, 0.05, 0.07, 0.58)
	_quick_heal_cd_fill.anchor_left = 0.0
	_quick_heal_cd_fill.anchor_top = 0.0
	_quick_heal_cd_fill.anchor_bottom = 1.0
	_quick_heal_cd_fill.anchor_right = 0.0
	_quick_heal_cd_fill.visible = false
	_quick_heal_btn.add_child(_quick_heal_cd_fill)
	if battle_hud != null and battle_hud.has_method("attach_tactical_keybind_badge"):
		battle_hud.attach_tactical_keybind_badge(_quick_heal_btn, "QuickHealKeyBadge", "5")
	_quick_heal_btn.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			if mb.pressed:
				if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
					cycle_quick_heal_item(-1)
					_quick_heal_btn.accept_event()
				elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or mb.button_index == MOUSE_BUTTON_RIGHT:
					cycle_quick_heal_item(1)
					_quick_heal_btn.accept_event()
	)
	_quick_heal_btn.pressed.connect(func() -> void:
		use_quick_heal_item()
	)
	_quick_heal_btn.mouse_entered.connect(func() -> void:
		if not is_instance_valid(battle_hud):
			return
		var qid := get_selected_quick_heal_id()
		var bal_c := BalanceConfig.get_active()
		var cap := maxi(1, bal_c.battle_bag_medicine_cap) if bal_c != null else 3
		var left := maxi(0, cap - _battle_bag_med_uses)
		if qid.is_empty():
			battle_hud.show_dock_inspect("[5 / U] QUICK-HEAL  •  NO HEALING ITEMS IN BAG", Color("#B8B2A4"))
		else:
			var meta: Dictionary = GameState.RECOVERY_ITEMS.get(qid, {}) as Dictionary
			var nm := str(meta.get("display_name", qid.replace("_", " ").capitalize())).to_upper()
			var qty := int(GameState.bag.get(qid, 0)) if GameState != null else 0
			var heal_v := int(meta.get("heal", 0))
			var eff := "FULL HP" if heal_v >= 9000 else (("+%d HP" % heal_v) if heal_v > 0 else "CURE STATUS")
			var cd_s := (" • CD %.1fs" % _battle_bag_med_cd) if _battle_bag_med_cd > 0.05 else ""
			battle_hud.show_dock_inspect("[5 / U] %s (x%d • %s • %d/%d LEFT%s)  •  RMB/SCROLL CYCLE" % [nm, qty, eff, left, cap, cd_s], Color("#58F2A2"), _quick_heal_icon_rect.texture if is_instance_valid(_quick_heal_icon_rect) else null)
	)
	_quick_heal_btn.mouse_exited.connect(func() -> void:
		if is_instance_valid(battle_hud):
			battle_hud.clear_dock_inspect()
	)
	belt_host.add_child(_quick_heal_btn)

	# Upper-Right Quick-Belt Pill 2: Spacious Horizontal Catch Ball Slot (66x16 — zero icon/text collision!)
	_catch_btn = Button.new()
	_catch_btn.name = "CaptureOrbButton"
	_catch_btn.text = "BALL"
	_catch_btn.focus_mode = Control.FOCUS_NONE
	_catch_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_catch_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_catch_btn.custom_minimum_size = Vector2(66.0, 16.0)
	_catch_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_catch_btn.tooltip_text = "[T] Throw Pokeball • [V] / Scroll: Cycle Ball • [O]: All Balls"
	_catch_btn.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	_catch_btn.add_theme_font_size_override("font_size", 6)
	_catch_btn.add_theme_color_override("font_color", Color("#FFE28A"))
	_catch_btn.add_theme_color_override("font_hover_color", Color("#FFF8D4"))
	_catch_btn.add_theme_color_override("font_disabled_color", Color("#8C6A6A"))
	_catch_btn.add_theme_stylebox_override("normal", _make_quick_belt_style(Color("#1A1B20"), Color("#8C6239"), 34, 13))
	_catch_btn.add_theme_stylebox_override("hover", _make_quick_belt_style(Color("#2D2418"), Color("#FFE28A"), 34, 13))
	_catch_btn.add_theme_stylebox_override("pressed", _make_quick_belt_style(Color("#382814"), Color("#F4A236"), 34, 13, true))
	_catch_btn.add_theme_stylebox_override("disabled", _make_quick_belt_style(Color("#14151A"), Color("#52402E"), 34, 13, true))
	_catch_icon_rect = TextureRect.new()
	_catch_icon_rect.name = "PokeballIcon"
	_catch_icon_rect.texture = _make_classic_pokeball_icon()
	_catch_icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_catch_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_catch_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_catch_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_catch_icon_rect.position = Vector2(3.0, 3.0)
	_catch_icon_rect.size = Vector2(10.0, 10.0)
	_catch_btn.add_child(_catch_icon_rect)
	_catch_qty_lbl = Label.new()
	_catch_qty_lbl.name = "BallCountLabel"
	_catch_qty_lbl.text = "x0"
	_catch_qty_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_catch_qty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_catch_qty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_catch_qty_lbl.position = Vector2(14.0, 1.0)
	_catch_qty_lbl.size = Vector2(19.0, 14.0)
	_catch_qty_lbl.add_theme_font_override("font", BattleHUD.get_display_font())
	_catch_qty_lbl.add_theme_font_size_override("font_size", 6)
	_catch_qty_lbl.add_theme_color_override("font_color", Color("#F6EED9"))
	_catch_qty_lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.05, 0.68))
	_catch_qty_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_catch_qty_lbl.add_theme_constant_override("shadow_offset_y", 1)
	_catch_btn.add_child(_catch_qty_lbl)
	if battle_hud != null and battle_hud.has_method("attach_orb_keybind_badge"):
		battle_hud.attach_orb_keybind_badge(_catch_btn)
	_catch_btn.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			if mb.pressed:
				if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
					cycle_selected_ball(-1)
					_catch_btn.accept_event()
				elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
					cycle_selected_ball(1)
					_catch_btn.accept_event()
				elif mb.button_index == MOUSE_BUTTON_RIGHT and is_instance_valid(battle_hud):
					battle_hud.toggle_orb_wheel()
					_catch_btn.accept_event()
	)
	_catch_btn.pressed.connect(func() -> void:
		_flash_dock_button(_catch_btn, Color("#FFE28A"))
		_on_catch_orb_pressed()
	)
	_catch_btn.mouse_entered.connect(func() -> void:
		if not is_instance_valid(battle_hud):
			return
		var b_id := get_selected_ball_id()
		var b_name := PokeBallDatabase.get_display_name(b_id).to_upper()
		var qty_s := _catch_qty_lbl.text if is_instance_valid(_catch_qty_lbl) else "x0"
		var pct_s := _catch_btn.text
		battle_hud.show_dock_inspect("[T] THROW %s (%s • %s)  •  [V]/SCROLL CYCLE  •  [O]/RMB ALL BALLS" % [b_name, qty_s, pct_s], Color("#F4A236"), _catch_icon_rect.texture if is_instance_valid(_catch_icon_rect) else null)
	)
	_catch_btn.mouse_exited.connect(func() -> void:
		if is_instance_valid(battle_hud):
			battle_hud.clear_dock_inspect()
	)
	belt_host.add_child(_catch_btn)

	_nectar_btn = _make_tactical_action_btn("NCT", _make_amber_nectar_icon(), "AmberNectarIcon", Color("#1A1B20"), Color("#8C6239"), Vector2(18.5, 32.0))
	_nectar_btn.name = "AmberNectarButton"
	_nectar_btn.tooltip_text = "Use Amber-Nectar (100% HP + Full Status Cure)"
	_nectar_btn.pressed.connect(func() -> void:
		_flash_dock_button(_nectar_btn, Color("#FFE28A"))
		use_amber_nectar_in_battle()
	)
	_nectar_btn.mouse_entered.connect(func() -> void:
		if not is_instance_valid(battle_hud):
			return
		var nq: int = int(GameState.bag.get("amber_nectar", 0)) if GameState != null else 0
		battle_hud.show_dock_inspect("AMBER-NECTAR (x%d)  •  RESTORE 100%% HP & CURE ALL STATUS" % nq, Color("#F4A236"))
	)
	_nectar_btn.mouse_exited.connect(func() -> void:
		if is_instance_valid(battle_hud):
			battle_hud.clear_dock_inspect()
	)
	# Amber-Nectar is cleanly integrated right into the Quick-Heal [5] slot so the bottom dock stays sleek and uncrowded!
	_nectar_btn.visible = false
	util_host.add_child(_nectar_btn)
	_refresh_quick_heal_slot()
	if battle_hud != null:
		battle_hud.refresh_keybind_badges()

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)

	# Authentic Pokémon Bottom-Anchored Post-Battle Narration & Victory Summary Box
	# (Carved-Basalt & Aged-Bronze HD-2D Frame — leaves the HD-2D arena & fighters cleanly visible above!)
	var victory_dock := MarginContainer.new()
	victory_dock.name = "PokemonVictoryBottomDock"
	victory_dock.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	victory_dock.offset_top = -98.0
	victory_dock.offset_bottom = 0.0
	victory_dock.add_theme_constant_override("margin_left", 10)
	victory_dock.add_theme_constant_override("margin_right", 10)
	victory_dock.add_theme_constant_override("margin_bottom", 6)
	victory_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(victory_dock)

	_victory_panel = PanelContainer.new()
	_victory_panel.name = "PokemonVictorySummaryBox"
	_victory_panel.visible = false
	_victory_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_victory_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(11, 8, true))
	victory_dock.add_child(_victory_panel)

	var v_vbox := VBoxContainer.new()
	v_vbox.add_theme_constant_override("separation", 4)
	_victory_panel.add_child(v_vbox)

	var v_top_row := HBoxContainer.new()
	v_top_row.add_theme_constant_override("separation", 6)
	v_vbox.add_child(v_top_row)

	_victory_title_label = Label.new()
	_victory_title_label.name = "VictoryTitleLabel"
	_victory_title_label.text = "★ VICTORY! ★"
	_victory_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_victory_title_label.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	_victory_title_label.add_theme_font_size_override("font_size", 8)
	_victory_title_label.add_theme_color_override("font_color", Color("#FFE47A"))
	_victory_title_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.06, 0.90))
	_victory_title_label.add_theme_constant_override("shadow_offset_x", 1)
	_victory_title_label.add_theme_constant_override("shadow_offset_y", 1)
	v_top_row.add_child(_victory_title_label)

	_victory_rewards_label = Label.new()
	_victory_rewards_label.name = "VictoryRewardsChip"
	_victory_rewards_label.text = ""
	_victory_rewards_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_victory_rewards_label.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
	_victory_rewards_label.add_theme_font_size_override("font_size", 6)
	_victory_rewards_label.add_theme_color_override("font_color", Color("#7CE8B4"))
	v_top_row.add_child(_victory_rewards_label)

	var v_sep := ColorRect.new()
	v_sep.custom_minimum_size = Vector2(0.0, 1.0)
	v_sep.color = Color("#8C6239")
	v_vbox.add_child(v_sep)

	var v_body_row := HBoxContainer.new()
	v_body_row.add_theme_constant_override("separation", 8)
	v_vbox.add_child(v_body_row)

	var v_portrait_frame := PanelContainer.new()
	v_portrait_frame.custom_minimum_size = Vector2(36.0, 36.0)
	v_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v_portrait_frame.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(2, 2, Color("#8C6239")))
	v_body_row.add_child(v_portrait_frame)

	_victory_portrait_rect = TextureRect.new()
	_victory_portrait_rect.name = "VictoryPortraitSprite"
	_victory_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_victory_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_victory_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	v_portrait_frame.add_child(_victory_portrait_rect)

	_victory_label = Label.new()
	_victory_label.name = "VictoryNarrationText"
	_victory_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_victory_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_victory_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_victory_label.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
	_victory_label.add_theme_font_size_override("font_size", 7)
	_victory_label.add_theme_color_override("font_color", Color("#FAF4E6"))
	_victory_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.06, 0.88))
	_victory_label.add_theme_constant_override("shadow_offset_x", 1)
	_victory_label.add_theme_constant_override("shadow_offset_y", 1)
	v_body_row.add_child(_victory_label)

	var v_btns := VBoxContainer.new()
	v_btns.alignment = BoxContainer.ALIGNMENT_END
	v_btns.size_flags_vertical = Control.SIZE_SHRINK_END
	v_body_row.add_child(v_btns)

	_victory_continue_btn = _make_util_btn("CONTINUE ▼ [E]", Color("#2E2314"), Color("#F4A236"))
	_victory_continue_btn.name = "VictoryContinueBtn"
	_victory_continue_btn.focus_mode = Control.FOCUS_ALL
	_victory_continue_btn.pressed.connect(func() -> void:
		if _victory_continue_lock_timer <= 0.0:
			if AudioManager != null:
				AudioManager.play_dialog_advance_sfx()
			_finish_and_exit_battle(_battle_exit_outcome)
	)
	v_btns.add_child(_victory_continue_btn)

	# PB Ranked Post-Match Telemetry Strip (Carved Recessed Slate Pill — ZERO StyleBoxFlat!)
	_victory_telemetry_bar = PanelContainer.new()
	_victory_telemetry_bar.name = "VictoryMatchTelemetryBar"
	_victory_telemetry_bar.visible = false
	_victory_telemetry_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_victory_telemetry_bar.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 2.0, 6.0, 2.0))
	v_vbox.add_child(_victory_telemetry_bar)

	var v_telem_hb := HBoxContainer.new()
	v_telem_hb.add_theme_constant_override("separation", 6)
	_victory_telemetry_bar.add_child(v_telem_hb)

	_victory_telemetry_label = Label.new()
	_victory_telemetry_label.name = "VictoryTelemetryMetrics"
	_victory_telemetry_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_victory_telemetry_label.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
	_victory_telemetry_label.add_theme_font_size_override("font_size", 5)
	_victory_telemetry_label.add_theme_color_override("font_color", Color("#D8E2F0"))
	v_telem_hb.add_child(_victory_telemetry_label)

	_victory_mvp_label = Label.new()
	_victory_mvp_label.name = "VictoryTelemetryMVP"
	_victory_mvp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_victory_mvp_label.custom_minimum_size.x = 108.0
	_victory_mvp_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_victory_mvp_label.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	_victory_mvp_label.add_theme_font_size_override("font_size", 5)
	_victory_mvp_label.add_theme_color_override("font_color", Color("#FFE28A"))
	v_telem_hb.add_child(_victory_mvp_label)

	# Guaranteed Expedition Catch & Swap Rental Bar (Deep-Core Expeditions)
	_expedition_catch_panel = PanelContainer.new()
	_expedition_catch_panel.name = "ExpeditionCatchSwapPanel"
	_expedition_catch_panel.visible = false
	_expedition_catch_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(9, 7, true))
	center.add_child(_expedition_catch_panel)

	_expedition_catch_vbox = VBoxContainer.new()
	_expedition_catch_vbox.add_theme_constant_override("separation", 5)
	_expedition_catch_panel.add_child(_expedition_catch_vbox)


func _activate_arena_hazards_from_context() -> void:
	if not is_instance_valid(arena_environment):
		return
	var battlers: Array[ArenaBattler] = [player_battler, enemy_battler]
	var alt: Variant = _battle_context.get("alternating_hazards", PackedStringArray())
	if alt is PackedStringArray and not (alt as PackedStringArray).is_empty():
		arena_environment.trigger_alternating_hazards(alt as PackedStringArray, battlers)
		return
	var preset := str(_battle_context.get("hazard_preset_id", _battle_context.get("arena_hazard_preset", "")))
	if preset.is_empty() and not _battle_context.has("tower_venue") and not GameState.active_trial_id.is_empty():
		var t_meta := GameState.get_trial_data(GameState.active_trial_id)
		preset = str(t_meta.get("hazard_preset_id", ""))
	if not preset.is_empty():
		arena_environment.trigger_trial_hazard_preset(preset, battlers)
	else:
		arena_environment.clear_trial_hazards()


func _enter_chimera_phase(new_phase: int) -> void:
	if not is_instance_valid(enemy_battler) or not enemy_battler.is_unstable_chimera:
		return
	if new_phase <= chimera_phase:
		return
	chimera_phase = new_phase
	var battlers: Array[ArenaBattler] = [player_battler, enemy_battler]
	var tri_ids := ["ignition_fossil", "conduit_fossil", "extinction_fossil"]
	match new_phase:
		1:
			# Phase 1 (100%-67% HP): Ignition Hazard (volcanic magma eruptions) + Discordant 3-Titan Cry
			if AudioManager != null:
				AudioManager.play_triple_fusion_cry(tri_ids, 0.86)
			if is_instance_valid(arena_environment):
				arena_environment.trigger_trial_hazard_preset("caldera_vents", battlers)
			if is_instance_valid(_chimera_tint_rect):
				_chimera_tint_rect.color = Color(0.70, 0.28, 0.08, 0.08)
			add_camera_shake(4.5, 0.22)
			_set_log("🔥 PHASE 1 — IGNITION CORE! Specimen Zero's volcanic magma vents erupt!")
			chimera_phase_changed.emit(1, "caldera_vents")
		2:
			# Phase 2 (66%-34% HP): Conduit Hazard (storm-glass lightning surges)
			if AudioManager != null:
				AudioManager.play_triple_fusion_cry(tri_ids, 0.95)
			if is_instance_valid(arena_environment):
				arena_environment.trigger_trial_hazard_preset("storm_conduits", battlers)
			if is_instance_valid(_chimera_tint_rect):
				_chimera_tint_rect.color = Color(0.14, 0.56, 0.84, 0.14)
			if is_instance_valid(_enemy_sprite):
				_enemy_sprite.modulate = Color(0.75, 1.18, 1.38, 1.0)
			add_camera_shake(5.5, 0.25)
			if TrainerSettings == null or not TrainerSettings.calm_camera:
				_speedline_timer = maxf(_speedline_timer, 0.35)
			_set_log("⚡ PHASE 2 — CONDUIT OVERLOAD! Storm-glass lightning surges tear across the Spire!")
			chimera_phase_changed.emit(2, "storm_conduits")
		3:
			# Phase 3 (33%-0% HP): Extinction Hazard (Primal Overclock Shield + K-Pg gravity pulse + crimson/amber tint!)
			if AudioManager != null:
				AudioManager.play_triple_fusion_cry(tri_ids, 0.76)
			if is_instance_valid(arena_environment):
				arena_environment.trigger_trial_hazard_preset("extinction_gravity", battlers)
			_boss_shield_triggered = true
			_boss_shield_shockwave_t = 0.0
			enemy_battler.activate_boss_shield(3)
			enemy_battler.modify_stat_stage("atk", 1, false)
			enemy_battler.modify_stat_stage("sp_atk", 1, false)
			if is_instance_valid(_chimera_tint_rect):
				_chimera_tint_rect.color = Color(0.78, 0.14, 0.08, 0.24)
			if is_instance_valid(_enemy_sprite):
				_enemy_sprite.modulate = Color(1.38, 0.56, 0.42, 1.0)
			add_camera_shake(7.0, 0.32)
			if TrainerSettings == null or not TrainerSettings.calm_camera:
				_speedline_timer = maxf(_speedline_timer, 0.45)
			_set_log("☄ PHASE 3 — EXTINCTION SINGULARITY! PRIMAL OVERCLOCK SHIELD + K-Pg Gravity Pulse engaged!")
			expedition_boss_shield_activated.emit(3)
			chimera_phase_changed.emit(3, "extinction_gravity")


func _on_enemy_hp_changed_phase_check(cur_hp: int, max_hp_val: int) -> void:
	if cur_hp <= 0 or max_hp_val <= 0:
		return
	var hp_ratio := float(cur_hp) / float(max_hp_val)

	# Roaming Legendary immediate Escape Telegraph on crossing 75% / 50% / 25% HP thresholds!
	if is_roamer_battle and not is_turn_based_mode() and not _battle_over and not roamer_escape_telegraph_active:
		for th: int in [75, 50, 25]:
			if not bool(_roamer_hp_thresholds_fired.get(th, false)) and hp_ratio <= float(th) / 100.0:
				_roamer_hp_thresholds_fired[th] = true
				start_roamer_escape_telegraph("hp_%d" % th)
				break

	# Superboss & Elemental Warden Final Creature <35% HP non-pausing Carved Bronze Ace Toast
	if (
		not _superboss_ace_toast_fired
		and _has_boss_ace_toast_eligible()
		and hp_ratio > 0.0
		and hp_ratio <= 0.35
		and (battle_controller == null or battle_controller.enemy_roster_remaining <= 0)
	):
		trigger_boss_ace_toast(false)

	# Act 3 Climax: 3-Phase Unstable SPECIMEN ZERO (Ignition -> Conduit -> Extinction)
	if is_instance_valid(enemy_battler) and enemy_battler.is_unstable_chimera:
		if chimera_phase < 1:
			_enter_chimera_phase(1)
		if hp_ratio <= 0.34 and chimera_phase < 3:
			if chimera_phase < 2:
				_enter_chimera_phase(2)
			_enter_chimera_phase(3)
			return
		elif hp_ratio <= 0.67 and chimera_phase < 2:
			_enter_chimera_phase(2)
			return

	# Deep-Core Expedition Floor 4 Boss Shield / Primal Overclock Phase (50% HP)
	if not _boss_shield_triggered and bool(_battle_context.get("enables_boss_shield", false)):
		var thresh: float = float(_battle_context.get("boss_shield_hp_threshold", 0.50))
		if hp_ratio <= thresh:
			_boss_shield_triggered = true
			_boss_shield_shockwave_t = 0.0
			var bars: int = maxi(1, int(_battle_context.get("boss_shield_bars", 3)))
			enemy_battler.activate_boss_shield(bars)
			enemy_battler.modify_stat_stage("atk", 1, false)
			enemy_battler.modify_stat_stage("sp_atk", 1, false)
			if is_instance_valid(_enemy_sprite):
				_enemy_sprite.modulate = Color(0.60, 1.32, 1.42, 1.0)
			if AudioManager != null:
				AudioManager.play_sfx("stat_up", 0.0, 0.72)
			_set_log("⚡ %s DEPLOYED PRIMAL OVERCLOCK SHIELD (%d BARS)! Break with Super-Effective or Primal Awakening!" % [enemy_battler.display_name.to_upper(), bars])
			expedition_boss_shield_activated.emit(bars)

	if _boss_phase_shifted:
		return
	if not bool(_battle_context.get("enables_phase_shift", false)):
		return
	if hp_ratio <= 0.50:
		_boss_phase_shifted = true
		enemy_battler.modify_stat_stage("atk", 1, false)
		enemy_battler.modify_stat_stage("sp_atk", 1, false)
		enemy_battler.modify_stat_stage("spd", 1, false)
		if is_instance_valid(_enemy_sprite):
			_enemy_sprite.modulate = Color(0.55, 1.28, 1.35, 1.0)
			CombatJuice.set_rage_intensity(_enemy_sprite, 0.85)
		if is_instance_valid(pb_engine):
			for ef_ps in pb_engine.enemy_fighters:
				if is_instance_valid(ef_ps):
					ef_ps.set_boss_rage_intensity(0.85)
		BattleSFX.play_cue("evolve", self)
		_set_log("%s shifted into OVERCLOCKED TECH FORM! (+ATK/+SPA/+SPE)" % enemy_battler.display_name)
		trigger_battle_dialogue_mid("on_phase_shift_50pct")


static func load_battle_dialogue_db() -> Dictionary:
	if not _battle_dialogue_db_cache.is_empty():
		return _battle_dialogue_db_cache
	const DLG_PATH := "res://data/battle_dialogue.json"
	if not FileAccess.file_exists(DLG_PATH):
		return {}
	var raw := FileAccess.get_file_as_string(DLG_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		_battle_dialogue_db_cache = parsed as Dictionary
	return _battle_dialogue_db_cache


static func resolve_battle_dialogue_id(ctx: Dictionary) -> String:
	var explicit := str(ctx.get("dialogue_encounter_id", "")).strip_edges().to_lower()
	if not explicit.is_empty():
		return explicit
	var tid := str(ctx.get("trainer_id", "")).strip_edges().to_lower()
	var tname := CharacterArchetypeRegistry.cast_key(str(ctx.get("trainer_name", "")))
	var trial_id := str(ctx.get("trial_id", "")).strip_edges().to_lower()
	if tid.contains("warden_taro") or trial_id == "trial_01_taro" or tname.contains("warden taro"):
		return "warden_taro_trial_01"
	if tid.contains("warden_mirei") or trial_id == "trial_02_mirei" or tname.contains("warden mirei"):
		return "warden_mirei_trial_02"
	if tid.contains("warden_garrick") or trial_id == "trial_03_garrick" or tname.contains("warden garrick"):
		return "warden_garrick_trial_03"
	if tid.contains("warden_soren") or trial_id == "trial_04_soren" or tname.contains("warden soren"):
		return "warden_soren_trial_04"
	if tid.contains("warden_yara") or trial_id == "trial_05_yara" or tname.contains("warden yara"):
		return "warden_yara_trial_05"
	if tid.contains("warden_cael") or trial_id == "trial_06_cael" or tname.contains("warden cael"):
		return "warden_cael_trial_06"
	if tid.contains("warden_orin") or trial_id == "trial_07_orin" or tname.contains("warden orin"):
		return "warden_orin_trial_07"
	if tid.contains("warden_draka") or trial_id == "trial_08_draka" or tname.contains("warden draka"):
		return "warden_draka_trial_08"
	if tid.contains("warden_sola") or trial_id == "trial_02_sola" or tname.contains("warden sola"):
		return "warden_sola_trial_02"
	if tid.contains("vespera") or tname.contains("vespera"):
		return "director_vespera_climax"
	if tid.contains("scout_twins") or tname.contains("scout twins"):
		return "scout_twins_2v2"
	if tid.contains("rival_vex") or bool(ctx.get("is_rival_battle", false)) or tname.contains("vex"):
		if tid.contains("champion") or tname.contains("champion") or bool(ctx.get("is_champion_battle", false)):
			return "rival_vex_champion_04"
		if tid.contains("sparkcrag") or tid.contains("02") or tid.contains("mid") or (GameState != null and GameState.cleared_apex_trials.size() >= 2):
			return "rival_vex_sparkcrag_02"
		return "rival_vex_basin_01"
	return ""


func _load_battle_dialogue_for_context(ctx: Dictionary) -> void:
	_battle_dialogue_id = resolve_battle_dialogue_id(ctx)
	_battle_dialogue_entry.clear()
	_battle_dialogue_fired.clear()
	_last_mid_dialogue_time = -99.0
	last_battle_dialogue_lines.clear()
	last_in_battle_defeat_line = ""
	var db := load_battle_dialogue_db()
	var encs: Dictionary = db.get("encounters", {}) as Dictionary
	if not _battle_dialogue_id.is_empty() and encs.has(_battle_dialogue_id):
		_battle_dialogue_entry = (encs[_battle_dialogue_id] as Dictionary).duplicate(true)
		if _battle_dialogue_id in ["rival_open_court", "rival_title_defence", "rimwatch_exhibition_rory"]:
			_battle_dialogue_entry.speaker = GameState.get_rival_name()
	elif bool(ctx.get("is_superboss", false)):
		# Guests have their own introduction, ace call and return conversation.
		# A generic trainer archetype would talk over those lines.
		return
	elif str(ctx.get("mode", "")).strip_edges().to_lower() == "trainer":
		var tid := str(ctx.get("trainer_id", "")).strip_edges().to_lower()
		var tname := str(ctx.get("trainer_name", "Trainer")).strip_edges()
		var arch_hint := str(ctx.get("trainer_archetype", "")).strip_edges().to_lower()
		var stage3 := DialogueDatabase.get_trainer_3stage_dialogue(tid, tname, arch_hint)
		var defeat_ov := str(ctx.get("in_battle_defeat_line", "")).strip_edges()
		# The landmark continues the Society story after the summary.
		var story_return := bool(ctx.get("is_syndicate_grunt", false)) or bool(ctx.get("is_syndicate_boss", false))
		var post_ov: Variant = ctx.get("post_battle_lines", [])
		var post_arr: Array = []
		if post_ov is Array and not (post_ov as Array).is_empty():
			post_arr = (post_ov as Array).duplicate()
		elif not story_return:
			for pl in (stage3.get("post_battle", PackedStringArray()) as PackedStringArray):
				post_arr.append(str(pl))
		var pre_arr_s3: Array = []
		# Overworld trainers already delivered their authored challenge. Only use
		# a generic opening for direct encounters without that conversation.
		if not bool(ctx.get("trainer_intro_shown", false)):
			for prl in (stage3.get("pre_battle", PackedStringArray()) as PackedStringArray):
				pre_arr_s3.append(str(prl))
		_battle_dialogue_id = tid if not tid.is_empty() else str(stage3.get("archetype", "ruin_maniac"))
		_battle_dialogue_entry = {
			"speaker": tname if not tname.is_empty() else str(stage3.get("speaker", "Trainer")),
			"archetype": str(stage3.get("archetype", "ruin_maniac")),
			"pre_battle": pre_arr_s3,
			"in_battle_defeat": defeat_ov if not defeat_ov.is_empty() else str(stage3.get("in_battle_defeat", "")),
			"post_battle_win": post_arr,
			"post_battle_loss": [] if story_return else ["Patch up at the Med-Bay and come back whenever you're ready for a rematch!"],
		}
	if _battle_dialogue_entry.is_empty():
		return
	var pre_arr: Array = _battle_dialogue_entry.get("pre_battle", []) as Array
	if not str(ctx.get("opening_line", "")).is_empty():
		pre_arr = [str(ctx.opening_line)]
	if not pre_arr.is_empty():
		for ln in pre_arr:
			last_battle_dialogue_lines.append(str(ln))
		var spk := str(_battle_dialogue_entry.get("speaker", "Trainer"))
		if bool(ctx.get("show_pre_battle_dialogue_box", false)):
			_present_battle_dialogue_box(spk, last_battle_dialogue_lines)
		else:
			enqueue_battle_toast("%s: \"%s\"" % [spk, _plain_battle_quote(str(pre_arr[0]))], Color("#1A1B20"), Color("#C8944A"), Color("#FFF2CE"), 3.4)


func trigger_battle_dialogue_mid(event_key: String) -> String:
	if _battle_dialogue_entry.is_empty():
		return ""
	var clean_key := event_key.strip_edges()
	if clean_key.is_empty() or _battle_dialogue_fired.has(clean_key):
		return ""
	var mid_dict: Dictionary = _battle_dialogue_entry.get("mid_battle", {}) as Dictionary
	if not mid_dict.has(clean_key):
		return ""
	# Smart pacing cooldown during live real-time auto-battles so rapid crits/HP thresholds never flood banners!
	var is_priority := clean_key in ["on_apex_part_break", "on_enemy_primal_ready"]
	if not is_priority and _battle_elapsed_sec > 0.15 and (_battle_elapsed_sec - _last_mid_dialogue_time) < BATTLE_DIALOGUE_MID_COOLDOWN_SEC:
		return ""
	var line := str(mid_dict[clean_key]).strip_edges()
	if line.is_empty():
		return ""
	_battle_dialogue_fired[clean_key] = true
	_last_mid_dialogue_time = _battle_elapsed_sec
	var spk := str(_battle_dialogue_entry.get("speaker", "Trainer"))
	var banner := "%s: \"%s\"" % [spk, _plain_battle_quote(line)]
	enqueue_battle_toast(banner, Color("#1A1B20"), Color("#F4A236"), Color("#FFF4D4"), 3.4)
	return line


func _plain_battle_quote(line: String) -> String:
	# Only dialogue boxes consume portrait animation cues.
	return GameState.format_story_text(str(CharacterArchetypeRegistry.parse_mood_tags(line).get("clean_text", line)))


func _trigger_post_battle_dialogue(did_win: bool) -> void:
	if _battle_dialogue_entry.is_empty():
		return
	var spk := str(_battle_dialogue_entry.get("speaker", "Trainer"))
	var key := "post_battle_win" if did_win else "post_battle_loss"
	var raw_lines: Array = _battle_dialogue_entry.get(key, []) as Array
	var defeat_quote := str(_battle_dialogue_entry.get("in_battle_defeat", "")).strip_edges() if did_win else ""
	if not defeat_quote.is_empty():
		last_in_battle_defeat_line = defeat_quote
	last_battle_dialogue_lines.clear()
	if did_win and not defeat_quote.is_empty():
		last_battle_dialogue_lines.append(defeat_quote)
	for ln in raw_lines:
		var s := str(ln).strip_edges()
		if not s.is_empty() and not last_battle_dialogue_lines.has(s):
			last_battle_dialogue_lines.append(s)
	if last_battle_dialogue_lines.is_empty():
		return
	var toast_line := defeat_quote if (did_win and not defeat_quote.is_empty()) else str(last_battle_dialogue_lines[0])
	enqueue_battle_toast("%s: \"%s\"" % [spk, _plain_battle_quote(toast_line)], Color("#1A1B20"), Color("#C8944A"), Color("#FFF2CE"), 4.2)
	if DisplayServer.get_name() != "headless" and bool(_battle_context.get("show_post_battle_dialogue_box", false)):
		_present_battle_dialogue_box(spk, last_battle_dialogue_lines)


func _present_battle_dialogue_box(speaker: String, lines: Array[String]) -> void:
	if lines.is_empty():
		return
	if not is_instance_valid(_battle_dialogue_box):
		_battle_dialogue_box = AmberDialogueBox.new()
		_battle_dialogue_box.name = "BattleDialogueBox"
		_battle_dialogue_box.dialogue_finished.connect(func() -> void:
			set_battle_pause_reason("battle_dialogue", false)
		)
		add_child(_battle_dialogue_box)
	var char_id := str(_battle_dialogue_entry.get("portrait_id", "")).strip_edges().to_lower()
	if char_id.is_empty():
		var sl := CharacterArchetypeRegistry.cast_key(speaker)
		if sl.contains("vex"):
			char_id = "rival_vex"
		elif sl.contains("vespera"):
			char_id = "vespera"
		elif sl.contains("kael"):
			char_id = "director_kael"
		elif sl.contains("warden "):
			char_id = sl.replace(" ", "_")
		else:
			char_id = "narrator"
	var payload: Array = []
	for ln in lines:
		payload.append({ "speaker": char_id, "name": speaker, "text": ln })
	if not _battle_over:
		set_battle_pause_reason("battle_dialogue", true)
	_battle_dialogue_box.open_lines(payload, true)


var _ultra_necrozma_victory_dlg: HD2DDialogueBox = null


func _present_ultra_necrozma_victory_dialogue(awarded_items: Array[String] = []) -> void:
	## Renders Ultra Necrozma's defeat & victory-drop announcement in the unified bronze-and-navy
	## HD-2D dialogue box (res://ui/dialogue_box.tscn).
	if DisplayServer.get_name() == "headless":
		return
	var dlg_ps := load(HD2DDialogueBox.SCENE_PATH) as PackedScene
	if dlg_ps == null:
		return
	if is_instance_valid(_ultra_necrozma_victory_dlg):
		_ultra_necrozma_victory_dlg.queue_free()
	_ultra_necrozma_victory_dlg = dlg_ps.instantiate() as HD2DDialogueBox
	if not is_instance_valid(_ultra_necrozma_victory_dlg):
		return
	_ultra_necrozma_victory_dlg.name = "UltraNecrozmaVictoryDialogue"
	_ultra_necrozma_victory_dlg.layer = 95
	add_child(_ultra_necrozma_victory_dlg)
	if is_instance_valid(battle_hud) and battle_hud.has_method("hide_bottom_bar_for_catch_celebration"):
		battle_hud.hide_bottom_bar_for_catch_celebration(0.08)
	var drop_line := "Victory Drops Obtained: N-SOLARIZER (Key Item), N-LUNARIZER (Key Item), and ULTRANECROZIUM Z (Held Relic)!" if not awarded_items.is_empty() else "The Megalo Tower Prism Kit (N-Solarizer, N-Lunarizer & Ultranecrozium Z) is safely stowed in your Bag!"
	var lines := PackedStringArray([
		"ULTRA NECROZMA's blinding radiance subsides! The fractured sky over Megalo Tower Summit stabilizes into calm light...",
		drop_line,
		"Base NECROZMA (#800) now rests peacefully at the Megalo Tower pedestal — return anytime to challenge and capture it!",
	])
	_ultra_necrozma_victory_dlg.open_dialogue("MEGALO TOWER SUMMIT", lines, func() -> void:
		if is_instance_valid(_ultra_necrozma_victory_dlg):
			_ultra_necrozma_victory_dlg.queue_free()
			_ultra_necrozma_victory_dlg = null
	)


func _on_player_unit_fainted(unit: Dictionary, party_idx: int = -1) -> Dictionary:
	if unit.is_empty():
		return {}
	var simulated := GameState.is_simulated_battle(_battle_context)
	if not GameState.extinction_mode_enabled or simulated:
		return {}
	unit["hp"] = 0
	unit["is_extinct"] = true
	var p_idx := party_idx
	if p_idx < 0:
		p_idx = GameState.party.find(unit)
	var fallen_zone := str(_battle_context.get("habitat_id", GameState.current_zone_id))
	var rec := GameState.record_extinction_fallen(p_idx, fallen_zone, _battle_context)
	var vault_rec := GameState.archive_unit_to_memorial_vault(unit, fallen_zone)
	var dname := str(unit.get("display_name", str(unit.get("species_id", "???")).capitalize()))
	var lv := int(unit.get("level", 1))
	_set_log("EXTINCTION: %s (Lv.%d) fell and was enshrined in the Amber Memorial Vault." % [dname, lv])
	return vault_rec if not vault_rec.is_empty() else rec


func _show_extinction_run_over_summary(blackout_res: Dictionary) -> void:
	var vault_count: int = GameState.amber_memorial_vault.size()
	last_extinction_run_over = {
		"title": "EXTINCTION RUN OVER",
		"fallen_count": vault_count,
		"cleared_trials": GameState.cleared_apex_trials.size(),
		"zone_id": str(_battle_context.get("habitat_id", GameState.current_zone_id)),
		"is_total_extinction": bool(blackout_res.get("is_total_extinction", true)),
	}
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	if is_instance_valid(_extinction_run_over_panel):
		_extinction_run_over_panel.queue_free()
	var layer_ov := CanvasLayer.new()
	layer_ov.name = "ExtinctionRunOverLayer"
	layer_ov.layer = 96
	add_child(layer_ov)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer_ov.add_child(center)
	var pnl := PanelContainer.new()
	pnl.name = "ExtinctionRunOverSummary"
	pnl.custom_minimum_size = Vector2(248.0, 128.0)
	pnl.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(10, 8, true))
	center.add_child(pnl)
	_extinction_run_over_panel = pnl
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 5)
	pnl.add_child(vb)
	var f := MesozoicUIStyle.get_pixel_font()
	var t_lbl := Label.new()
	t_lbl.text = "EXTINCTION RUN OVER"
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t_lbl.add_theme_font_override("font", f)
	t_lbl.add_theme_font_size_override("font_size", 9)
	t_lbl.add_theme_color_override("font_color", Color("#FF6E5A"))
	vb.add_child(t_lbl)
	var b_lbl := Label.new()
	b_lbl.text = "Your entire party fell in Extinction Mode.\nFallen enshrined in Amber Memorial Vault: %d\nApex Crests Earned: %d / 8" % [vault_count, GameState.cleared_apex_trials.size()]
	b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b_lbl.add_theme_font_override("font", f)
	b_lbl.add_theme_font_size_override("font_size", 6)
	b_lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_CREAM_TEXT)
	vb.add_child(b_lbl)
	var ok_btn := Button.new()
	ok_btn.text = "RETURN TO TITLE"
	MesozoicUIStyle.style_bronze_button(ok_btn, f, 6, true)
	ok_btn.pressed.connect(func() -> void:
		layer_ov.queue_free()
		if blackout_perform_scene_change and get_tree() != null:
			get_tree().change_scene_to_file("res://ui/title_screen.tscn")
	)
	vb.add_child(ok_btn)


func _show_expedition_catch_and_swap_bar() -> void:
	if not is_instance_valid(_expedition_catch_panel) or not is_instance_valid(_expedition_catch_vbox):
		return
	for ch in _expedition_catch_vbox.get_children():
		_expedition_catch_vbox.remove_child(ch)
		ch.queue_free()

	var fl: int = int(_battle_context.get("expedition_floor", 1))
	var boss_name: String = enemy_battler.display_name.to_upper()
	var is_final: bool = fl >= ExpeditionManager.TOTAL_FLOORS

	var title := Label.new()
	title.text = "★ EXPEDITION BOSS DEFEATED — 100%% GUARANTEED CATCH!" if not is_final else "★ APEX LAIR CLEARED — 100%% LEGENDARY CATCH!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 7)
	title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.24))
	_expedition_catch_vbox.add_child(title)

	var sub := Label.new()
	sub.text = "Captured %s (100%% HP)! %s" % [boss_name, "Ready for Keep-One Shiny Reveal!" if is_final else "Swap into a Rental Slot or Keep Current Squad?"]
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 6)
	sub.add_theme_color_override("font_color", Color(0.76, 0.94, 1.0))
	_expedition_catch_vbox.add_child(sub)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	_expedition_catch_vbox.add_child(row)

	var focus_btns: Array[Control] = []
	if not is_final:
		for si in range(mini(3, GameState.party.size())):
			var slot_name: String = str(GameState.party[si].get("display_name", "SLOT %d" % (si + 1))).left(8).to_upper()
			var b := _make_util_btn("SWAP [%d] %s" % [si + 1, slot_name], Color(0.08, 0.22, 0.28), Color(0.0, 0.90, 1.0))
			var csi := si
			b.pressed.connect(func() -> void: complete_expedition_catch(csi))
			row.add_child(b)
			focus_btns.append(b)

	var keep_btn := _make_util_btn("CLAIM LEGENDARY" if is_final else "KEEP SQUAD", Color(0.24, 0.16, 0.04), Color(1.0, 0.72, 0.18))
	keep_btn.pressed.connect(func() -> void: complete_expedition_catch(-1))
	row.add_child(keep_btn)
	focus_btns.append(keep_btn)

	_expedition_catch_panel.visible = true
	UIFocusHelper.ensure_focus_mode_all(focus_btns)
	UIFocusHelper.wire_horizontal_row(focus_btns, true)
	UIFocusHelper.focus_first_valid(focus_btns, 0)
	_set_log("100%% Expedition Catch ready for %s!" % boss_name)


func complete_expedition_catch(swap_into_slot: int = -1) -> Dictionary:
	var caught: Dictionary = _active_enemy_dict.duplicate(true)
	if caught.is_empty():
		caught = GameState.create_creature(enemy_battler.species_id, enemy_battler.level)
	caught["hp"] = int(caught.get("max_hp", enemy_battler.max_hp))
	caught["status"] = ""
	if swap_into_slot >= 0 and swap_into_slot < GameState.party.size():
		GameState.party[swap_into_slot] = caught.duplicate(true)
		GameState.party_changed.emit()
	if AudioManager != null:
		AudioManager.play_jingle("catch_success")
	if is_instance_valid(_expedition_catch_panel):
		_expedition_catch_panel.visible = false
	_battle_exit_outcome = "catch"
	_battle_exit_resolved = true
	expedition_catch_completed.emit(caught, swap_into_slot)
	return { "ok": true, "caught": caught, "swapped_slot": swap_into_slot }


func _refresh_extinction_catch_ui() -> void:
	var catch_state := GameState.can_use_catch_orb_in_battle(_battle_context)
	var allowed := bool(catch_state.get("allowed", false))
	var reason := str(catch_state.get("reason", ""))
	var notice := str(catch_state.get("notice", ""))

	if is_instance_valid(_catch_btn):
		var mode := str(_battle_context.get("mode", "trainer" if bool(_battle_context.get("is_trainer_battle", false)) else "wild")).strip_edges().to_lower()
		if bool(_battle_context.get("is_trainer_battle", false)):
			mode = "trainer"
		var is_leg := bool(_battle_context.get("is_legendary", false)) or bool(_battle_context.get("is_legendary_encounter", false))
		var is_trio_boss := active_battle_format == BattleConfig.BattleFormat.STORY_TRIO_BOSS_1V3 or _battle_context.has("guardian_trail")
		var show_btn := (mode == "wild" or is_leg) and (not is_trio_boss) and not GameState.is_simulated_battle(_battle_context)
		_catch_btn.visible = show_btn
		_catch_btn.disabled = not allowed
		_catch_btn.tooltip_text = notice if not notice.is_empty() else "[T] Throw Pokeball • [V] Cycle Ball"
		if is_instance_valid(_catch_divider):
			_catch_divider.visible = show_btn
		_refresh_ball_quick_throw_slot()
	_refresh_quick_heal_slot()
	if is_instance_valid(_nectar_btn):
		var nectar_qty: int = int(GameState.bag.get("amber_nectar", 0)) if GameState != null else 0
		_nectar_btn.visible = nectar_qty > 0 and not GameState.is_simulated_battle(_battle_context)
		_nectar_btn.tooltip_text = "Use Amber-Nectar x%d (100%% HP & Cure All Status)" % nectar_qty

	if is_instance_valid(battle_hud):
		battle_hud.set_extinction_catch_notice(reason == "extinction_zone_used", notice)


func use_amber_nectar_in_battle() -> Dictionary:
	## Uses blended Amber-Nectar right inside PB Ranked combat: restores 100% HP & cures all status conditions!
	if _battle_over or player_battler == null or player_battler.hp <= 0 or GameState == null:
		return { "ok": false, "reason": "not_active" }
	if GameState.is_simulated_battle(_battle_context):
		return { "ok": false, "reason": "simulated_battle" }
	var qty := int(GameState.bag.get("amber_nectar", 0))
	if qty <= 0:
		return { "ok": false, "reason": "no_item" }
	var needs_heal: bool = player_battler.hp < player_battler.max_hp
	var had_status: bool = player_battler.status != ArenaBattler.StatusCondition.NONE
	if not needs_heal and not had_status:
		return { "ok": false, "reason": "already_healthy" }

	GameState.bag["amber_nectar"] = qty - 1
	if int(GameState.bag["amber_nectar"]) <= 0:
		GameState.bag.erase("amber_nectar")

	var healed: int = player_battler.max_hp - player_battler.hp
	player_battler.hp = player_battler.max_hp
	player_battler.clear_status()
	player_battler.hp_changed.emit(player_battler.hp, player_battler.max_hp)
	if _active_party_idx >= 0 and _active_party_idx < GameState.party.size():
		GameState.party[_active_party_idx]["hp"] = player_battler.max_hp
		GameState.party[_active_party_idx]["status"] = ""
		GameState.party_changed.emit()

	if AudioManager != null:
		AudioManager.play_sfx("stat_up", 0.02, -1.5, "SFX_UI")
	_set_log("Amber-Nectar restored %s to 100%% HP & cured all status!" % player_battler.display_name)
	_refresh_extinction_catch_ui()
	_refresh_quick_heal_slot()
	return { "ok": true, "healed": healed, "cured_status": had_status }


func get_available_quick_heal_ids() -> Array[String]:
	var avail: Array[String] = []
	if GameState == null:
		return avail
	for iid in QUICK_HEAL_ORDER:
		if int(GameState.bag.get(iid, 0)) > 0:
			avail.append(iid)
	return avail


func get_selected_quick_heal_id() -> String:
	var avail := get_available_quick_heal_ids()
	if avail.is_empty():
		_selected_quick_heal_id = ""
		return ""
	if not _selected_quick_heal_id.is_empty() and avail.has(_selected_quick_heal_id):
		return _selected_quick_heal_id
	# Smart default: pick the best-fitting healing item for current missing HP (or lowest-tier heal if full HP)
	var missing_hp: int = maxi(0, player_battler.max_hp - player_battler.hp) if is_instance_valid(player_battler) else 0
	var has_status: bool = is_instance_valid(player_battler) and player_battler.status != ArenaBattler.StatusCondition.NONE
	if missing_hp == 0 and has_status:
		for st_id in ["full_heal", "antidote", "full_restore", "amber_nectar", "amber_elixir"]:
			if avail.has(st_id):
				_selected_quick_heal_id = st_id
				return st_id
	var best_id := avail[0]
	var best_overshoot := 999999
	for iid in avail:
		var meta: Dictionary = GameState.RECOVERY_ITEMS.get(iid, {}) as Dictionary
		var hval := int(meta.get("heal", 0))
		if hval <= 0:
			continue
		if missing_hp <= 0:
			best_id = iid
			break
		if hval >= missing_hp:
			var over := hval - missing_hp
			if over < best_overshoot:
				best_overshoot = over
				best_id = iid
		elif best_overshoot == 999999:
			best_id = iid
	_selected_quick_heal_id = best_id
	return _selected_quick_heal_id


func cycle_quick_heal_item(step: int = 1) -> String:
	var avail := get_available_quick_heal_ids()
	if avail.is_empty():
		_selected_quick_heal_id = ""
		_refresh_quick_heal_slot()
		return ""
	var cur := get_selected_quick_heal_id()
	var idx := avail.find(cur)
	if idx < 0:
		idx = 0
	else:
		idx = posmod(idx + (1 if step >= 0 else -1), avail.size())
	_selected_quick_heal_id = avail[idx]
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.04, -5.0)
	var meta: Dictionary = GameState.RECOVERY_ITEMS.get(_selected_quick_heal_id, {}) as Dictionary
	var nm := str(meta.get("display_name", _selected_quick_heal_id.replace("_", " ").capitalize()))
	_set_log("Quick-Heal [5] set to %s (x%d)" % [nm, int(GameState.bag.get(_selected_quick_heal_id, 0))])
	_refresh_quick_heal_slot()
	return _selected_quick_heal_id


static func _status_enum_to_filter_key(st: int) -> String:
	match st:
		ArenaBattler.StatusCondition.BURN:
			return "burn"
		ArenaBattler.StatusCondition.POISON:
			return "poison"
		ArenaBattler.StatusCondition.BADLY_POISONED:
			return "badly_poisoned"
		ArenaBattler.StatusCondition.PARALYSIS:
			return "paralysis"
		ArenaBattler.StatusCondition.SLEEP:
			return "sleep"
		ArenaBattler.StatusCondition.FREEZE:
			return "freeze"
		_:
			return ""


func use_quick_heal_item(preferred_item_id: String = "") -> Dictionary:
	if is_switch_pause_active() or _faint_transition_in_progress or _awaiting_faint_switch:
		return { "ok": false, "reason": "switching" }
	## Instant Battle Quick-Heal Hotkey ([5] / [U]): uses the selected potion/tonic/cure on the active partner!
	if is_turn_based_mode():
		return { "ok": false, "reason": "turn_based_use_bag" }
	if _battle_over or not is_instance_valid(player_battler) or player_battler.hp <= 0 or GameState == null:
		return { "ok": false, "reason": "not_active" }
	var is_competitive := bool(_battle_context.get("is_battle_tower", false)) or bool(_battle_context.get("is_dojo_training", false)) or GameState.is_simulated_battle(_battle_context)
	if is_competitive:
		_set_log("Quick-Heal items are disabled in competitive / simulated battles!")
		return { "ok": false, "reason": "competitive_restricted" }
	var bal_cfg := BalanceConfig.get_active()
	var med_cap: int = maxi(1, bal_cfg.battle_bag_medicine_cap) if bal_cfg != null else 3
	if _battle_bag_med_uses >= med_cap:
		_set_log("Medicine limit reached for this battle (%d/%d used)!" % [_battle_bag_med_uses, med_cap])
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.0, -4.0)
		return { "ok": false, "reason": "cap_reached" }
	if _battle_bag_med_cd > 0.05:
		_set_log("Quick-Heal recharging (%.1fs left)!" % _battle_bag_med_cd)
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.0, -5.0)
		return { "ok": false, "reason": "on_cooldown" }

	var item_id := preferred_item_id.strip_edges().to_lower()
	if item_id.is_empty() or int(GameState.bag.get(item_id, 0)) <= 0:
		item_id = get_selected_quick_heal_id()
	if item_id.is_empty() or int(GameState.bag.get(item_id, 0)) <= 0:
		_set_log("No healing items left in your Bag!")
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.0, -4.0)
		return { "ok": false, "reason": "no_item" }

	var meta: Dictionary = GameState.RECOVERY_ITEMS.get(item_id, {}) as Dictionary
	var heal_amt := int(meta.get("heal", 0))
	var cures_status := bool(meta.get("cure_status", false))
	var cure_filter: Array = meta.get("cure_filter", []) as Array
	var cur_st_key := _status_enum_to_filter_key(player_battler.status)
	var can_cure_cur := cures_status and (not cur_st_key.is_empty()) and (cure_filter.is_empty() or cure_filter.has(cur_st_key))
	var needs_hp := heal_amt > 0 and player_battler.hp < player_battler.max_hp
	if not needs_hp and not can_cure_cur:
		_set_log("%s is already at full health!" % player_battler.display_name)
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.0, -5.0)
		return { "ok": false, "reason": "already_healthy" }

	var new_qty := int(GameState.bag.get(item_id, 0)) - 1
	if new_qty <= 0:
		GameState.bag.erase(item_id)
	else:
		GameState.bag[item_id] = new_qty

	var old_hp := player_battler.hp
	var healed := 0
	if needs_hp:
		player_battler.hp = mini(player_battler.max_hp, player_battler.hp + heal_amt)
		healed = player_battler.hp - old_hp
		player_battler.hp_changed.emit(player_battler.hp, player_battler.max_hp)
		_player_hp_trail = float(player_battler.hp)
	if can_cure_cur:
		player_battler.clear_status()
	if _active_party_idx >= 0 and _active_party_idx < GameState.party.size():
		GameState.party[_active_party_idx]["hp"] = player_battler.hp
		if can_cure_cur:
			GameState.party[_active_party_idx]["status"] = ""
		GameState.party_changed.emit()

	_battle_bag_med_uses += 1
	_battle_bag_med_cd = bal_cfg.battle_bag_medicine_cooldown_sec if bal_cfg != null else 8.0
	var rec_sec: float = bal_cfg.battle_bag_medicine_recovery_sec if bal_cfg != null else 0.55
	if is_instance_valid(pb_engine):
		var pf := pb_engine.get_focused_player_fighter()
		if is_instance_valid(pf) and pf.is_alive():
			pf.set_fighter_state(BattleFighterNode.FighterState.RECOVERY, rec_sec)
	play_battle_item_vfx(true, item_id, 0)
	var disp := str(meta.get("display_name", item_id.replace("_", " ").capitalize()))
	if healed > 0:
		player_battler.show_callout("+%d HP!" % healed, Color("#58F2A2"))
		_set_log("Used %s! %s recovered %d HP!" % [disp, player_battler.display_name, healed])
	else:
		player_battler.show_callout("CURED!", Color("#70F0FF"))
		_set_log("Used %s! %s's status was cured!" % [disp, player_battler.display_name])
	_flash_dock_button(_quick_heal_btn, Color("#58F2A2"))
	_rebuild_bench_switch_strip()
	_refresh_quick_heal_slot()
	return { "ok": true, "item_id": item_id, "healed": healed, "cured_status": can_cure_cur }


func _refresh_quick_heal_slot() -> void:
	if not is_instance_valid(_quick_heal_btn):
		return
	var is_competitive := GameState != null and (bool(_battle_context.get("is_battle_tower", false)) or bool(_battle_context.get("is_dojo_training", false)) or GameState.is_simulated_battle(_battle_context))
	_quick_heal_btn.visible = not is_competitive
	if is_competitive:
		return
	var bal_cfg := BalanceConfig.get_active()
	var med_cap: int = maxi(1, bal_cfg.battle_bag_medicine_cap) if bal_cfg != null else 3
	var med_cd_max: float = maxf(0.1, bal_cfg.battle_bag_medicine_cooldown_sec) if bal_cfg != null else 8.0
	var qid := get_selected_quick_heal_id()
	var qty := int(GameState.bag.get(qid, 0)) if (GameState != null and not qid.is_empty()) else 0
	var uses_left := maxi(0, med_cap - _battle_bag_med_uses)
	var short_lbl := "HEAL"
	match qid:
		"potion": short_lbl = "POT"
		"super_potion": short_lbl = "SUP"
		"hyper_potion": short_lbl = "HYP"
		"max_potion": short_lbl = "MAX"
		"full_restore": short_lbl = "FULL"
		"amber_nectar": short_lbl = "NCT"
		"amber_elixir": short_lbl = "ELX"
		"full_heal": short_lbl = "CURE"
		"antidote": short_lbl = "ANTI"
		"fresh_water": short_lbl = "WTR"
		"amber_tonic": short_lbl = "TON"
		"soda_pop": short_lbl = "SODA"
		"amber_lemonade": short_lbl = "LEM"
		"jungle_herb": short_lbl = "HERB"
		"thermal_nectar": short_lbl = "THRM"
		"sweet_strawberry": short_lbl = "BRY"
	if _battle_bag_med_cd > 0.05:
		_quick_heal_btn.text = "%.0fs" % ceilf(_battle_bag_med_cd)
	else:
		_quick_heal_btn.text = short_lbl
	if is_instance_valid(_quick_heal_qty_lbl):
		_quick_heal_qty_lbl.text = "x%d" % mini(99, qty)
		_quick_heal_qty_lbl.add_theme_color_override("font_color", Color("#F6EED9") if qty > 0 else Color("#888278"))
	if is_instance_valid(_quick_heal_cd_fill):
		var cd_ratio := clampf(_battle_bag_med_cd / med_cd_max, 0.0, 1.0)
		_quick_heal_cd_fill.visible = cd_ratio > 0.01
		_quick_heal_cd_fill.anchor_right = cd_ratio
	var hp_ratio := float(player_battler.hp) / float(maxi(1, player_battler.max_hp)) if is_instance_valid(player_battler) else 1.0
	var low_hp_urgent := is_instance_valid(player_battler) and player_battler.hp > 0 and hp_ratio <= 0.40 and qty > 0 and uses_left > 0 and _battle_bag_med_cd <= 0.05
	var can_use_now := qty > 0 and uses_left > 0 and _battle_bag_med_cd <= 0.05
	_quick_heal_btn.disabled = (not can_use_now) or _battle_over
	var style_state := "urgent" if low_hp_urgent else ("ready" if can_use_now else "inactive")
	if str(_quick_heal_btn.get_meta("dock_style_state", "")) != style_state:
		_quick_heal_btn.set_meta("dock_style_state", style_state)
		if style_state == "urgent":
			_quick_heal_btn.add_theme_stylebox_override("normal", _make_quick_belt_style(Color("#153024"), Color("#58F2A2"), 29, 12))
			_quick_heal_btn.add_theme_color_override("font_color", Color("#A4FFD0"))
		elif style_state == "ready":
			_quick_heal_btn.add_theme_stylebox_override("normal", _make_quick_belt_style(Color("#1A1B20"), Color("#4B9E78"), 29, 12))
			_quick_heal_btn.add_theme_color_override("font_color", Color("#74F4B8"))
		else:
			_quick_heal_btn.add_theme_stylebox_override("normal", _make_quick_belt_style(Color("#14151A"), Color("#52402E"), 29, 12, true))
			_quick_heal_btn.add_theme_stylebox_override("disabled", _make_quick_belt_style(Color("#14151A"), Color("#52402E"), 29, 12, true))
			_quick_heal_btn.add_theme_color_override("font_disabled_color", Color("#8C8478"))
	if is_instance_valid(battle_hud) and battle_hud.has_method("set_quick_belt_visible"):
		var any_belt_vis := _quick_heal_btn.visible or (is_instance_valid(_catch_btn) and _catch_btn.visible)
		battle_hud.set_quick_belt_visible(any_belt_vis and not is_turn_based_mode())


func _set_wild_target_absorbed_hidden(hidden: bool) -> void:
	## Completely hides the wild creature (2D battler, 3D Sprite3D rig, shadow, ring & overhead HP bar)
	## once absorbed into a Poké Ball so it is NEVER standing behind the shaking/caught ball!
	if is_instance_valid(enemy_battler):
		enemy_battler.visible = not hidden
	if is_instance_valid(_enemy_sprite):
		_enemy_sprite.visible = not hidden
	if is_instance_valid(hd2d_stage):
		for ef in hd2d_stage.enemy_fighters:
			if is_instance_valid(ef):
				ef.set_absorbed_into_ball(hidden)
	if is_instance_valid(pb_engine):
		for ef in pb_engine.enemy_fighters:
			if is_instance_valid(ef):
				ef.set_absorbed_into_ball(hidden)


func throw_capture_orb(preferred_orb_id: String = "") -> void:
	_preferred_throw_orb_id = preferred_orb_id.strip_edges().to_lower()
	_on_catch_orb_pressed()
	_preferred_throw_orb_id = ""


var _preferred_throw_orb_id: String = ""
var _capture_throw_in_progress: bool = false:
	set(value):
		_capture_throw_in_progress = value
		if is_instance_valid(battle_tutorial_controller):
			battle_tutorial_controller.capture_in_progress = value
var _capture_completed_this_battle: bool = false


func _on_catch_orb_pressed() -> void:
	if is_switch_pause_active() or _faint_transition_in_progress or _awaiting_faint_switch:
		return
	if _capture_throw_in_progress or _capture_completed_this_battle or is_instance_valid(active_capture_sequence):
		return
	if is_turn_based_mode() and is_instance_valid(classic_turn_controller) and (classic_turn_controller.is_executing_turn or classic_turn_controller.is_forced_faint_switch()):
		return
	var can_stun_catch := is_enemy_stunned_for_catch and stun_to_catch_timer > 0.0 and enemy_battler != null
	if enemy_battler == null or (not can_stun_catch and (_battle_over or enemy_battler.hp <= 0)):
		return
	var catch_state := CaptureSystem.can_throw_orb(_battle_context)
	if not bool(catch_state.get("allowed", false)):
		var notice := str(catch_state.get("notice", "Cannot catch this opponent!"))
		_set_log(notice)
		BattleSFX.play_cue("cancel", self)
		return
	var choice := _preferred_throw_orb_id if not _preferred_throw_orb_id.is_empty() else get_selected_ball_id()
	var used_orb_id := CaptureSystem.consume_selected_ball(choice)
	if used_orb_id.is_empty():
		_set_log("No Pokeballs left in your Bag!")
		BattleSFX.play_cue("cancel", self)
		if is_instance_valid(_catch_btn):
			_catch_btn.disabled = false
		return
	is_enemy_stunned_for_catch = false
	stun_to_catch_timer = 0.0
	if is_instance_valid(_catch_btn):
		_catch_btn.tooltip_text = "[T] Throw Pokeball"
		_catch_btn.disabled = true
	var is_first_throw: bool = (_catch_orb_throws_used == 0)
	_capture_throw_in_progress = true
	_catch_orb_throws_used += 1
	# Immediately fade out any active upper "Wild [Species] appeared!" banner as the Poké Ball is thrown
	fade_out_encounter_banner(0.20)

	# Populate live battle context so all 23 canonical ball formulas (Quick, Timer, Dive, Level, Love, etc.) are exact!
	var roll_ctx: Dictionary = _build_live_catch_context()

	var caught_mon: Dictionary
	if not _active_enemy_dict.is_empty() and bool(_active_enemy_dict.get("is_fused", false)):
		caught_mon = _active_enemy_dict.duplicate(true)
	else:
		caught_mon = GameState.create_creature(enemy_battler.species_id, enemy_battler.level)
	caught_mon["display_name"] = enemy_battler.display_name.replace("Wild ", "")
	if _battle_context.get("encounter") is Dictionary:
		var enc_src: Dictionary = _battle_context["encounter"] as Dictionary
		if enc_src.get("ivs") is Dictionary and not (enc_src["ivs"] as Dictionary).is_empty():
			caught_mon["ivs"] = (enc_src["ivs"] as Dictionary).duplicate(true)
			GameState._recalculate_member_stats(caught_mon)
		if bool(enc_src.get("is_fused", false)):
			caught_mon["is_fused"] = true
			caught_mon["head_species_id"] = str(enc_src.get("head_species_id", caught_mon.get("head_species_id", "")))
			caught_mon["body_species_id"] = str(enc_src.get("body_species_id", caught_mon.get("body_species_id", "")))
			caught_mon["fusion_variant"] = str(enc_src.get("fusion_variant", "badass"))
			caught_mon["fusion_variant_index"] = int(enc_src.get("fusion_variant_index", 0))
			if enc_src.has("selected_sprite_key"):
				caught_mon["selected_sprite_key"] = str(enc_src["selected_sprite_key"])
			if enc_src.get("types") is Array and not (enc_src["types"] as Array).is_empty():
				caught_mon["types"] = (enc_src["types"] as Array).duplicate()
	caught_mon["hp"] = clampi(enemy_battler.hp, 1, int(caught_mon.get("max_hp", enemy_battler.max_hp)))
	caught_mon["status"] = ArenaBattler.status_to_string(enemy_battler.status)
	caught_mon["held_item"] = enemy_battler.held_item
	caught_mon["ability"] = enemy_battler._traced_original_ability if not enemy_battler._traced_original_ability.is_empty() else enemy_battler.ability
	caught_mon["is_shiny"] = enemy_battler.is_shiny
	caught_mon["is_alpha"] = enemy_battler.is_alpha
	caught_mon["is_shadow"] = enemy_battler.is_shadow
	if not enemy_battler.anomaly_variant.is_empty():
		caught_mon["anomaly_variant"] = enemy_battler.anomaly_variant
	if _battle_context.get("encounter") is Dictionary:
		var enc_meta: Dictionary = _battle_context["encounter"] as Dictionary
		if bool(enc_meta.get("has_hidden_ability", false)):
			caught_mon["has_hidden_ability"] = true
			caught_mon["hidden_ability_unlocked"] = true
		if not str(enc_meta.get("rare_egg_move", "")).is_empty():
			caught_mon["rare_egg_move"] = str(enc_meta["rare_egg_move"])
	caught_mon["origin_zone"] = str(_battle_context.get("extinction_zone_id", GameState.current_zone_id))
	var caught_moves: Array[String] = []
	for mv in enemy_battler.moves:
		if mv != null:
			caught_moves.append(mv.move_id)
	if not caught_moves.is_empty():
		caught_mon["moves"] = caught_moves
	PokeBallDatabase.apply_post_catch_ball_effects(caught_mon, used_orb_id)

	var should_animate_capture := (animate_capture_sequence and DisplayServer.get_name() != "headless") or force_capture_sequence_ui
	var played_catch_fanfare := false
	if should_animate_capture:
		var roll := CaptureSequence.compute_catch_roll(
			enemy_battler, used_orb_id, can_stun_catch, force_guaranteed_catch, roll_ctx, is_first_throw, force_critical_capture
		)
		var will_catch := bool(roll.get("caught", true))
		var is_crit_cap := bool(roll.get("is_critical_capture", false))
		if force_catch_outcome > 0 or bool(_battle_context.get("tutorial_guaranteed_catch", false)):
			will_catch = true
		elif force_catch_outcome < 0:
			will_catch = false
		var wobbles := 1 if is_crit_cap else (3 if will_catch else clampi(int(roll.get("wobbles", 2)), 1, 2))
		var was_engine_active := is_instance_valid(pb_engine) and pb_engine.battle_active
		if is_instance_valid(pb_engine):
			pb_engine.battle_active = false
		_apply_combat_freeze_state(true)
		if is_instance_valid(battle_hud):
			battle_hud.set_capture_sequence_active(true)
		if is_turn_based_mode():
			classic_turn_controller.set_capture_sequence_hidden(true)
		var impact_screen := Vector2(262.0, 126.0)
		var target_xz := Vector2(3.6, -1.2)
		if is_instance_valid(hd2d_stage) and is_instance_valid(pb_engine):
			var ef_tgt := pb_engine.get_targeted_enemy_fighter()
			if is_instance_valid(ef_tgt):
				target_xz = ef_tgt.arena_pos_xz
				impact_screen = hd2d_stage.project_fighter_screen_pos(ef_tgt.arena_pos_xz, 0.85)
		var seq := CaptureSequence.new()
		seq.name = "CaptureSequence"
		seq.configure(
			used_orb_id,
			enemy_battler.species_id,
			will_catch,
			wobbles,
			Vector2(74.0, 174.0),
			impact_screen,
			enemy_battler.is_shiny,
			force_capture_sequence_ui and DisplayServer.get_name() == "headless",
			is_crit_cap,
			str(caught_mon.get("display_name", ""))
		)
		seq.creature_absorbed.connect(_set_wild_target_absorbed_hidden.bind(true))
		seq.creature_escaped.connect(_set_wild_target_absorbed_hidden.bind(false))
		seq.capture_succeeded.connect(func() -> void:
			if is_instance_valid(battle_hud):
				battle_hud.hide_bottom_bar_for_catch_celebration(0.20)
		)
		var cap_stage := hd2d_stage
		var cap_xz := target_xz
		seq.camera_push_changed.connect(func(active: bool) -> void:
			if is_instance_valid(cap_stage):
				cap_stage.set_catch_camera_focus(active, cap_xz)
		)
		seq.capture_impact_hit.connect(func(strength: float) -> void:
			if is_instance_valid(cap_stage):
				cap_stage.add_shake(strength, 0.12)
		)
		active_capture_sequence = seq
		add_child(seq)
		await seq.sequence_finished
		if not is_inside_tree():
			return
		var wobbles_done := seq.get_wobbles_done()
		var crit_air_triggered := seq.did_trigger_critical_air_stall()
		if is_instance_valid(cap_stage):
			cap_stage.set_catch_camera_focus(false)
		if is_instance_valid(seq):
			seq.queue_free()
		active_capture_sequence = null

		last_capture_summary = {
			"ball_id": used_orb_id,
			"caught": will_catch,
			"wobbles": wobbles_done,
			"is_critical_capture": is_crit_cap,
			"crit_air_stall": crit_air_triggered,
			"species_id": enemy_battler.species_id,
		}

		if not will_catch:
			_capture_throw_in_progress = false
			_apply_combat_freeze_state(false)
			_set_wild_target_absorbed_hidden(false)
			if is_instance_valid(battle_hud):
				battle_hud.set_capture_sequence_active(false)
			if is_instance_valid(pb_engine):
				pb_engine.battle_active = was_engine_active and not is_turn_based_mode()
			if is_instance_valid(_catch_btn):
				_catch_btn.disabled = false
			var ball_disp := CaptureSequence.get_ball_display_name(used_orb_id)
			var wild_disp := str(caught_mon["display_name"])
			_set_log("%s broke free from the %s!" % [wild_disp, ball_disp])
			if is_turn_based_mode():
				classic_turn_controller.set_capture_sequence_hidden(false)
				classic_turn_controller.on_player_ball_broke_free(ball_disp, wild_disp)
			elif _wild_ko_post_stun_pending:
				_wild_ko_post_stun_pending = false
				if is_instance_valid(enemy_animator):
					enemy_animator.play_faint()
				if AudioManager != null:
					AudioManager.play_sfx("pkmn_faint", 0.0, -1.0, "SFX_BATTLE")
				_run_victory_celebration_sequence(_pending_wild_ko_exp_res, _pending_wild_ko_msg, _pending_wild_ko_header, 0.85)
			return
		played_catch_fanfare = true
		# Keep enemy & bottom command bar cleanly hidden once caught!
		_set_wild_target_absorbed_hidden(true)
		if is_instance_valid(battle_hud) and not battle_hud.is_bottom_bar_hidden_for_catch():
			battle_hud.hide_bottom_bar_for_catch_celebration(0.20)
	else:
		# Non-animated / headless path: still honor explicit force_catch_outcome < 0 break-free cleanly!
		if force_catch_outcome < 0:
			_capture_throw_in_progress = false
			if is_instance_valid(_catch_btn):
				_catch_btn.disabled = false
			var ball_disp_na := CaptureSequence.get_ball_display_name(used_orb_id)
			var wild_disp_na := str(caught_mon["display_name"])
			last_capture_summary = {
				"ball_id": used_orb_id,
				"caught": false,
				"wobbles": 2,
				"is_critical_capture": false,
				"crit_air_stall": false,
				"species_id": enemy_battler.species_id,
			}
			_set_log("%s broke free from the %s!" % [wild_disp_na, ball_disp_na])
			if is_turn_based_mode():
				classic_turn_controller.on_player_ball_broke_free(ball_disp_na, wild_disp_na)
			elif _wild_ko_post_stun_pending:
				_wild_ko_post_stun_pending = false
				_run_victory_celebration_sequence(_pending_wild_ko_exp_res, _pending_wild_ko_msg, _pending_wild_ko_header, 0.0)
			return
		if is_instance_valid(battle_hud):
			battle_hud.hide_bottom_bar_for_catch_celebration(0.20)
		if AudioManager != null:
			AudioManager.play_catch_sfx("ball_throw")

	if _capture_completed_this_battle:
		_capture_throw_in_progress = false
		return
	_capture_completed_this_battle = true
	var res := GameState.add_caught_creature(caught_mon, false)
	if is_instance_valid(enemy_battler) and not enemy_battler.anomaly_variant.is_empty():
		GameState.record_anomaly_encounter(enemy_battler.species_id, enemy_battler.anomaly_variant, true, false, enemy_battler.is_shiny)
	var capture_flag_id := str(_battle_context.get("flag_on_capture", "")).strip_edges()
	if not capture_flag_id.is_empty():
		GameState.set_flag(capture_flag_id, true)
	if is_roamer_battle and RoamingLegendaryManager != null and not roamer_species_id.is_empty():
		RoamingLegendaryManager.mark_roamer_caught(roamer_species_id, false)
		_roamer_state_persisted_this_battle = true
		_hide_roamer_escape_banner()
	if SideStoryManager != null:
		SideStoryManager.on_battle_concluded(_battle_context, "caught")
	if SyndicateStoryDirector != null:
		SyndicateStoryDirector.on_battle_concluded(_battle_context, "caught")
	if bool(_battle_context.get("is_static_apex", false)):
		var apex_sp := str(_battle_context.get("enemy_species_id", enemy_battler.species_id if is_instance_valid(enemy_battler) else "")).strip_edges().to_lower()
		if not apex_sp.is_empty():
			GameState.mark_static_apex_caught(apex_sp, false)
	var rift_drops: Dictionary = {}
	if str(_battle_context.get("expansion", "")) == "operation_synapse":
		OperationSynapseManager.finish_hive_battle(_battle_context)
		var syn_echo_id_c := str(_battle_context.get("echo_id", "")).strip_edges().to_lower()
		var syn_sid_c := str(caught_mon.get("species_id", _battle_context.get("enemy_species_id", ""))).strip_edges().to_lower()
		if _battle_context.has("synapse_spire_id"):
			OperationSynapseManager.resolve_guardian(str(_battle_context.synapse_spire_id), syn_sid_c)
		elif syn_echo_id_c == "rift_heart_swarmlord" or syn_sid_c == "swarmlord":
			OperationSynapseManager.resolve_swarmlord_encounter(true)
		elif not syn_echo_id_c.is_empty():
			rift_drops = OperationSynapseManager.mark_rift_echo_resolved(syn_echo_id_c, syn_sid_c, true).get("drops", {})
		else:
			rift_drops = OperationSynapseManager.grant_rift_encounter_drops("vanguard", false)
	if is_instance_valid(enemy_battler) and GameState.is_ancient_paradox(enemy_battler.species_id):
		var drop_res := GameState.roll_ancient_paradox_wild_drop(enemy_battler.species_id, -1.0, false)
		if bool(drop_res.get("dropped", false)):
			_set_log("Recovered a rare BOOSTER ENERGY from %s!" % enemy_battler.display_name)
	var was_new_species := bool(res.get("was_new_species", false))
	var was_new_shiny := bool(res.get("was_new_shiny", false))
	var dest_str := str(res.get("destination", "party"))
	_capture_throw_in_progress = false
	_battle_over = true
	if is_instance_valid(classic_turn_controller):
		classic_turn_controller.on_battle_ended()
	victory_celebration_active = true
	_victory_sequence_token += 1
	_wild_ko_post_stun_pending = false
	is_enemy_stunned_for_catch = false
	stun_to_catch_timer = 0.0
	_revert_all_active_prml_forms()
	_dismiss_active_battle_tutorials()
	_battle_exit_outcome = "catch"
	_battle_exit_resolved = true
	if AnomalyAudioManager != null and AnomalyAudioManager.has_method("stop_anomaly_boss_bgm"):
		AnomalyAudioManager.stop_anomaly_boss_bgm()
	AudioManager.set_low_hp_alert(false)
	AudioManager.set_battle_intensity("normal")
	var post_catch_v_id := "victory_boss" if _is_major_boss_battle() else "victory_wild"
	last_victory_music_id = post_catch_v_id
	if AudioManager != null:
		if not played_catch_fanfare:
			AudioManager.play_catch_fanfare(post_catch_v_id)
		elif not AudioManager.is_victory_music_playing():
			AudioManager._queued_post_catch_victory_id = post_catch_v_id
	battle_controller._battle_ended = true
	var dest_txt := "PARTY" if dest_str == "party" else "AMBERBOX"
	var orb_lbl := CaptureSequence.get_ball_display_name(used_orb_id).to_upper()
	var msg := "Gotcha! %s was caught in a %s and sent to %s!" % [str(caught_mon["display_name"]).to_upper(), orb_lbl, dest_txt]
	# Show the haul here instead of covering the new Dex page and sprite picker.
	var haul := ""
	if not rift_drops.is_empty():
		haul = "\n+%d Rift Biomass" % (int(rift_drops.biomass) + int(_battle_context.get("hive_rescue_bonus",0)))
		if not str(rift_drops.bonus_item).is_empty():
			haul += "  •  " + str(rift_drops.bonus_item).capitalize()
		if _battle_context.has("hive_guard_for"): haul += "  •  Hive gate open"
		elif _battle_context.has("hive_rescue_bonus"): haul += "  •  Five nests safe"
		msg += haul
	_pending_victory_summary = {
		"header_title": "★ POKÉMON CAUGHT! ★",
		"is_trainer": false,
		"trainer_name": "",
		"trainer_quote": "",
		"defeated_species_name": str(caught_mon.get("display_name", "")),
		"prize_total": 0,
		"prize_doubled": false,
		"exp_total": 0,
		"exp_boosted": false,
		"loot_lines": [],
		"portrait_species_id": str(caught_mon.get("species_id", "")),
		"portrait_shiny": bool(caught_mon.get("is_shiny", false)),
	}
	GameState.resolve_battle_exit("catch", _battle_context)
	if bool(caught_mon.get("is_alpha", false)) and not GameState.last_alpha_loot_summary.is_empty():
		var sh_c := int(GameState.last_alpha_loot_summary.get("relic_shards", 1))
		var cd_c := str(GameState.last_alpha_loot_summary.get("exp_candy_id", "exp_candy_m")).replace("_", " ").to_upper()
		msg += "  Alpha Loot: +%d Relic Shard%s & %s!" % [sh_c, "s" if sh_c > 1 else "", cd_c]
	_set_log(msg)

	if should_animate_capture or (DisplayServer.get_name() != "headless" and res.get("ok",false)):
		var dex_ui := PaleodexNewEntryUI.new()
		dex_ui.name = "PaleodexNewEntryUI"
		dex_ui.configure(res.get("member",caught_mon), dest_str, was_new_species, null, was_new_shiny)
		dex_ui.offer_sprite = bool(res.get("ok", false))
		active_paleodex_entry_ui = dex_ui
		dex_ui.flow_completed.connect(func(nick: String) -> void:
			active_paleodex_entry_ui = null
			var final_name := nick.to_upper() if not nick.is_empty() else str(caught_mon["display_name"]).to_upper()
			var final_msg := "Gotcha! %s was caught in a %s and sent to %s!" % [final_name, orb_lbl, dest_txt]
			final_msg += haul
			_set_log(final_msg)
			_present_victory_panel(final_msg, CATCH_CONTINUE_LOCK_SEC, "★ POKÉMON CAUGHT! ★")
		)
		add_child(dex_ui)
	else:
		_present_victory_panel(msg, CATCH_CONTINUE_LOCK_SEC, "★ POKÉMON CAUGHT! ★")


func _inject_bonus_move(b: ArenaBattler, bonus_move_id: String) -> void:
	var key := bonus_move_id.strip_edges().to_lower()
	if b == null or key.is_empty():
		return
	var bonus_mv := MoveDatabase.get_move(key)
	if bonus_mv == null:
		return
	for existing in b.moves:
		if existing != null and existing.move_id == bonus_mv.move_id:
			return
	if b.moves.size() < GameState.MAX_MOVES:
		b.moves.append(bonus_mv)
	else:
		b.moves[b.moves.size() - 1] = bonus_mv


func _launch_preserve_capture_mode(ctx: Dictionary) -> void:
	_battle_over = true
	if is_instance_valid(player_battler):
		player_battler.visible = false
	if is_instance_valid(enemy_battler):
		enemy_battler.visible = false
	if is_instance_valid(battle_hud):
		battle_hud.visible = false
	if is_instance_valid(_tools_layer):
		_tools_layer.visible = false
	if is_instance_valid(preserve_capture_mode):
		preserve_capture_mode.queue_free()
	preserve_capture_mode = PreserveCaptureMode.new()
	preserve_capture_mode.name = "PreserveCaptureMode"
	preserve_capture_mode.setup(ctx)
	add_child(preserve_capture_mode)


func _on_player_hp_changed_audio_check(cur_hp: int, max_hp_val: int) -> void:
	if AudioManager == null:
		return
	var is_low: bool = (not _battle_over) and (not _faint_transition_in_progress) and cur_hp > 0 and float(cur_hp) / float(maxi(1, max_hp_val)) < 0.25
	AudioManager.set_low_hp_alert(is_low)


func _is_major_boss_battle() -> bool:
	if (
		bool(_battle_context.get("is_apex_trial", false))
		or bool(_battle_context.get("is_syndicate_boss", false))
		or bool(_battle_context.get("is_epoch_councilor", false))
		or bool(_battle_context.get("is_champion_battle", false))
		or bool(_battle_context.get("is_superboss", false))
	):
		return true
	var t_name := str(_battle_context.get("trainer_name", "")).to_lower()
	var t_id := str(_battle_context.get("trainer_id", "")).to_lower()
	var combined := t_name + " " + t_id
	for kw in ["warden", "admin", "vespera", "councilor", "champion", "vex", "council_"]:
		if combined.contains(kw):
			return true
	return false


func _resolve_battle_bgm_id() -> String:
	var explicit_bgm := str(_battle_context.get("battle_bgm", "")).strip_edges().to_lower()
	if not explicit_bgm.is_empty():
		return explicit_bgm
	if AudioManager != null:
		return AudioManager.get_scenario_bgm_id(AudioManager.resolve_battle_scenario(_battle_context))
	if bool(_battle_context.get("is_champion_battle", false)) or bool(_battle_context.get("is_superboss", false)):
		return "battle_champion"
	if bool(_battle_context.get("is_legendary", false)) or bool(_battle_context.get("is_legendary_encounter", false)):
		return "battle_legendary"
	if bool(_battle_context.get("is_apex_trial", false)) or bool(_battle_context.get("is_epoch_councilor", false)):
		return "battle_apex_warden"
	if bool(_battle_context.get("is_syndicate_boss", false)):
		return "battle_syndicate"
	if str(_battle_context.get("mode", "wild")) == "trainer":
		return "battle_trainer"
	return "battle_wild"


func _has_boss_ace_toast_eligible() -> bool:
	return (
		bool(_battle_context.get("is_superboss", false))
		or bool(_battle_context.get("is_apex_trial", false))
		or not str(_battle_context.get("trial_id", "")).strip_edges().is_empty()
		or not str(_battle_context.get("dialogue_ace_toast", "")).strip_edges().is_empty()
	)


func trigger_boss_ace_toast(instant_showcase: bool = false, force_retrigger: bool = false) -> PanelContainer:
	return trigger_superboss_ace_toast(instant_showcase, force_retrigger)


func trigger_superboss_ace_toast(instant_showcase: bool = false, force_retrigger: bool = false, text_override: String = "", mark_fired: bool = true) -> PanelContainer:
	## Slides in a compact top-right carved bronze-and-basalt portrait banner
	## (frame_bronze_outer.png + portrait_bezel_bronze.png, ZERO StyleBoxFlat)
	## displaying dialogue_ace_toast (or text_override for ace_send_out / defeat quips)
	## for 3.0s WITHOUT pausing real-time combat.
	if _superboss_ace_toast_fired and not force_retrigger:
		return _superboss_ace_toast_panel

	var sb_key := str(_battle_context.get("superboss_key", "")).strip_edges().to_lower()
	var sb_data: SuperbossTrainerData = SuperbossTrainerData.load_from_json(sb_key) if not sb_key.is_empty() else null
	var is_warden := bool(_battle_context.get("is_apex_trial", false)) or not str(_battle_context.get("trial_id", "")).strip_edges().is_empty()
	var warden_prof: Dictionary = WardenIntroDirector.get_warden_profile(str(_battle_context.get("trial_id", _battle_context.get("trainer_name", "")))) if is_warden else {}

	var toast_text := text_override.strip_edges()
	if toast_text.is_empty():
		toast_text = str(_battle_context.get("dialogue_ace_toast", "")).strip_edges()
	if toast_text.is_empty() and sb_data != null:
		toast_text = sb_data.dialogue_ace_toast.strip_edges()
	if toast_text.is_empty() and not warden_prof.is_empty():
		toast_text = str(warden_prof.get("ace_toast", "")).strip_edges()
	if toast_text.is_empty():
		return null

	var speaker_name := str(_battle_context.get("trainer_name", sb_data.display_name if sb_data != null else str(warden_prof.get("warden_name", "CHAMPION")))).strip_edges()
	var portrait_tex: Texture2D = null
	var p_path := str(_battle_context.get("trainer_portrait_path", "")).strip_edges()
	if not p_path.is_empty():
		portrait_tex = SuperbossTrainerData._load_pixel_tex(p_path)
	if portrait_tex == null and sb_data != null:
		portrait_tex = sb_data.get_portrait_texture()
	if portrait_tex == null and not warden_prof.is_empty():
		portrait_tex = WardenIntroDirector.get_warden_portrait(str(_battle_context.get("trial_id", speaker_name)))

	var bleep_pitch := float(_battle_context.get("bleep_pitch_scale", sb_data.bleep_pitch_scale if sb_data != null else 1.0))
	var bleep_sfx := str(_battle_context.get("bleep_sfx_id", sb_data.bleep_sfx_id if sb_data != null else "dialogue_blip"))

	_clear_superboss_ace_toast()
	fade_out_encounter_banner(0.08)
	if mark_fired:
		_superboss_ace_toast_fired = true

	_superboss_ace_toast_layer = CanvasLayer.new()
	_superboss_ace_toast_layer.name = "SuperbossAceToastLayer"
	_superboss_ace_toast_layer.layer = 68
	add_child(_superboss_ace_toast_layer)

	var toast_root := Control.new()
	toast_root.name = "AceToastViewportRoot"
	toast_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	toast_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_superboss_ace_toast_layer.add_child(toast_root)

	var vp_w: float = get_viewport_rect().size.x
	if vp_w < 64.0:
		vp_w = 384.0
	var toast_w: float = 192.0
	var toast_h: float = 42.0
	var settled_x: float = vp_w - toast_w - 6.0
	var settled_y: float = 45.0 # Cleanly below top-right [I]/[B] icons with crisp clearance above enemy HP bar!

	var fnt := MesozoicUIStyle.get_pixel_font()
	var panel := PanelContainer.new()
	panel.name = "SuperbossAceToastPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.custom_minimum_size = Vector2(toast_w, toast_h)
	panel.size = Vector2(toast_w, toast_h)
	panel.position = Vector2(settled_x, settled_y)
	panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 9.0, 5.0, 9.0, 5.0)
	)
	toast_root.add_child(panel)
	_superboss_ace_toast_panel = panel

	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 6)
	panel.add_child(hb)

	var bezel := PanelContainer.new()
	bezel.name = "AceToastPortraitBezel"
	bezel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bezel.custom_minimum_size = Vector2(32.0, 32.0)
	bezel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bezel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bezel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_bronze", 3.0, 3.0, 3.0, 3.0)
	)
	hb.add_child(bezel)

	var p_rect := TextureRect.new()
	p_rect.name = "AceToastPortrait"
	p_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_rect.texture = portrait_tex
	p_rect.custom_minimum_size = Vector2(26.0, 26.0)
	p_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bezel.add_child(p_rect)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vb.add_theme_constant_override("separation", 2)
	hb.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_theme_constant_override("separation", 4)
	vb.add_child(hdr)

	var spk_icon := TextureRect.new()
	spk_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spk_icon.texture = MesozoicUIStyle.make_amber_spark4_icon(7)
	spk_icon.custom_minimum_size = Vector2(7.0, 7.0)
	spk_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spk_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spk_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spk_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr.add_child(spk_icon)

	var spk_lbl := Label.new()
	spk_lbl.name = "AceToastSpeakerLabel"
	spk_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spk_lbl.text = speaker_name.to_upper()
	spk_lbl.add_theme_font_override("font", fnt)
	spk_lbl.add_theme_font_size_override("font_size", 6)
	spk_lbl.add_theme_color_override("font_color", Color("#FFD872"))
	spk_lbl.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	spk_lbl.add_theme_constant_override("shadow_offset_x", 1)
	spk_lbl.add_theme_constant_override("shadow_offset_y", 1)
	hdr.add_child(spk_lbl)

	var body_lbl := Label.new()
	body_lbl.name = "AceToastBodyLabel"
	# Wrap at the final inner width before the first container layout.
	# A zero-width label can otherwise expand the panel to a line per glyph.
	body_lbl.size = Vector2(toast_w - 56.0, 23.0)
	body_lbl.max_lines_visible = 3
	body_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	body_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body_lbl.text = toast_text
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.add_theme_font_override("font", fnt)
	body_lbl.add_theme_font_size_override("font_size", 5)
	body_lbl.add_theme_color_override("font_color", Color("#F6F0E4"))
	body_lbl.add_theme_color_override("font_shadow_color", Color("#090A0E"))
	body_lbl.add_theme_constant_override("shadow_offset_x", 1)
	body_lbl.add_theme_constant_override("shadow_offset_y", 1)
	body_lbl.add_theme_constant_override("line_spacing", 1)
	vb.add_child(body_lbl)

	# Classic RPG dialogue bleep cadence cue (NO voice acting, NO battle pause)
	if AudioManager != null:
		if AudioManager.has_method("play_dialogue_bleep"):
			AudioManager.play_dialogue_bleep(bleep_pitch, bleep_sfx, -6.0)
		else:
			AudioManager.play_sfx(bleep_sfx, 0.02, -6.0, "SFX_UI")

	# Non-pausing slide-in (0.22s) -> 3.0s hold -> slide-out (0.24s) using strict sequential chaining
	var offscreen_x: float = vp_w + 14.0
	if instant_showcase:
		panel.position = Vector2(settled_x, settled_y)
		panel.modulate.a = 1.0
		if is_inside_tree():
			_superboss_ace_toast_tween = create_tween()
			_superboss_ace_toast_tween.tween_interval(SUPERBOSS_ACE_TOAST_HOLD_SEC)
			_superboss_ace_toast_tween.tween_property(panel, "position:x", offscreen_x, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			_superboss_ace_toast_tween.parallel().tween_property(panel, "modulate:a", 0.0, 0.20)
			_superboss_ace_toast_tween.tween_callback(_clear_superboss_ace_toast)
	else:
		panel.position = Vector2(offscreen_x, settled_y)
		panel.modulate.a = 0.0
		if is_inside_tree():
			_superboss_ace_toast_tween = create_tween()
			_superboss_ace_toast_tween.tween_property(panel, "position:x", settled_x, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_superboss_ace_toast_tween.parallel().tween_property(panel, "modulate:a", 1.0, 0.16)
			_superboss_ace_toast_tween.tween_interval(SUPERBOSS_ACE_TOAST_HOLD_SEC)
			_superboss_ace_toast_tween.tween_property(panel, "position:x", offscreen_x, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			_superboss_ace_toast_tween.parallel().tween_property(panel, "modulate:a", 0.0, 0.20)
			_superboss_ace_toast_tween.tween_callback(_clear_superboss_ace_toast)
	return panel


func _clear_superboss_ace_toast() -> void:
	if is_instance_valid(_superboss_ace_toast_tween):
		_superboss_ace_toast_tween.kill()
	_superboss_ace_toast_tween = null
	if is_instance_valid(_superboss_ace_toast_layer):
		_superboss_ace_toast_layer.queue_free()
	_superboss_ace_toast_layer = null
	_superboss_ace_toast_panel = null


func is_superboss_ace_toast_visible() -> bool:
	return is_instance_valid(_superboss_ace_toast_panel) and _superboss_ace_toast_panel.visible


func get_superboss_ace_toast_panel() -> PanelContainer:
	return _superboss_ace_toast_panel


func _on_battler_callout_triggered(text: String, color: Color, is_player_side: bool) -> void:
	if text.strip_edges().is_empty():
		return
	var target_xz := Vector2(-2.2, 0.0) if is_player_side else Vector2(2.2, 0.0)
	if is_instance_valid(pb_engine):
		var flist: Array[BattleFighterNode] = pb_engine.player_fighters if is_player_side else pb_engine.enemy_fighters
		if not flist.is_empty() and is_instance_valid(flist[0]):
			target_xz = flist[0].arena_pos_xz
	_spawn_floating_popup(target_xz, text, color, 7, 3.65, "relic_callout")
	_set_log(text)


func _get_slot_fighter_xz(is_player_side: bool, slot_idx: int = 0) -> Vector2:
	if is_instance_valid(pb_engine):
		var flist: Array[BattleFighterNode] = pb_engine.player_fighters if is_player_side else pb_engine.enemy_fighters
		if slot_idx >= 0 and slot_idx < flist.size() and is_instance_valid(flist[slot_idx]):
			return flist[slot_idx].arena_pos_xz
		if not flist.is_empty() and is_instance_valid(flist[0]):
			return flist[0].arena_pos_xz
	return _get_fighter_arena_xz(is_player_side)


func play_battle_item_vfx(is_player_side: bool, item_id: String, slot_idx: int = 0) -> void:
	## Accurate 3D HD-2D animation + SFX for EVERY Battle Bag item (Medicine, Revive, Status Cure, Berry, Elixir, Boosters)
	## shared uniformly by BOTH Real-Time Arena and Classic Turn-Based Mode!
	var clean := item_id.strip_edges().to_lower()
	var xz := _get_slot_fighter_xz(is_player_side, slot_idx)
	var style := "heal_rise"
	var col := Color("#5CE880")
	var elem := "grass"
	var sfx_cue := "heal"
	if clean in ["revive", "max_revive"]:
		style = "weather_call"
		col = Color("#FFE278")
		elem = "fairy"
		sfx_cue = "heal"
	elif clean in ["antidote", "burn_heal", "ice_heal", "awakening", "paralyze_heal", "full_heal", "lava_cookie", "lum_berry", "lum_amber_berry", "cinder_pecha_berry", "frost_cheri_berry"]:
		style = "aura_up"
		col = Color("#6CF4FF")
		elem = "water"
		sfx_cue = "heal"
	elif clean in ["amber_elixir", "full_restore"]:
		style = "heal_rise"
		col = Color("#72F8C8")
		elem = "fairy"
		sfx_cue = "heal"
	elif clean in ["swift_salac_berry", "x_attack", "x_defense", "x_sp_atk", "x_sp_def", "x_speed", "dire_hit", "guard_spec"]:
		style = "aura_up"
		col = Color("#FFBE44")
		elem = "electric"
		sfx_cue = "stat_up"
	elif GameState != null and GameState.is_berry_item(clean):
		style = "heal_rise"
		col = Color("#FFBE44")
		elem = "grass"
		sfx_cue = "heal"
	if is_instance_valid(hd2d_stage):
		hd2d_stage.spawn_status_choreography(style, xz, xz, col, elem)
	if AudioManager != null:
		AudioManager.play_sfx(sfx_cue, 0.02, -1.5)


func _on_battler_vfx_cue(cue_kind: String, accent_color: Color, element_type: String, is_player_side: bool, slot_idx: int = 0) -> void:
	## Accurate 3D HD-2D animation for held relics, berries, drain/recoil, and EoT status/weather ticks
	## across BOTH Real-Time Arena and Classic Turn-Based Mode!
	if not is_instance_valid(hd2d_stage):
		return
	var xz := _get_slot_fighter_xz(is_player_side, slot_idx)
	match cue_kind:
		"heal_rise":
			hd2d_stage.spawn_status_choreography("heal_rise", xz, xz, accent_color, element_type)
		"cleanse", "aura_up":
			hd2d_stage.spawn_status_choreography("aura_up", xz, xz, accent_color, element_type)
		"barrier_hex":
			hd2d_stage.spawn_status_choreography("barrier_hex", xz, xz, accent_color, element_type)
		"weather_call":
			hd2d_stage.spawn_status_choreography("weather_call", xz, xz, accent_color, element_type)
		"terrain_pulse":
			hd2d_stage.spawn_status_choreography("terrain_pulse", xz, xz, accent_color, element_type)
		"status_burn", "status_poison", "status_sand", "recoil_hit", "contact_chip":
			hd2d_stage.spawn_impact_burst(xz, accent_color, 0.66, element_type, Vector2.UP, false)
		_:
			hd2d_stage.spawn_impact_burst(xz, accent_color, 0.52, element_type, Vector2.UP, false)


func _on_battler_ability_proc(ability_name: String, accent_color: Color, detail_text: String, is_player_side: bool, slot_idx: int = 0) -> void:
	## Displays carved-bronze [ABILITY NAME] HUD toast + accurate category-matched 3D HD-2D animation on proc!
	if is_instance_valid(battle_hud):
		battle_hud.show_ability_proc_toast(is_player_side, ability_name, accent_color, detail_text)
	if _battle_over:
		return
	var battlers := player_battlers if is_player_side else enemy_battlers
	if slot_idx >= 0 and slot_idx < battlers.size() and is_instance_valid(battlers[slot_idx]):
		var source := battlers[slot_idx]
		_play_battler_ability_visual.call_deferred(source, source._switch_generation, ability_name, accent_color, is_player_side, slot_idx)


func _play_battler_ability_visual(source: ArenaBattler, generation: int, ability_name: String, accent_color: Color, is_player_side: bool, slot_idx: int) -> void:
	# Switch-in abilities emit before the reused fighter rig is rebound.
	if _battle_over or not is_instance_valid(source) or source._switch_generation != generation:
		return
	var ab_key := AbilityManager.normalize_id(ability_name.replace(" ", "_").replace("-", "_"))
	if is_instance_valid(hd2d_stage) and is_instance_valid(pb_engine):
		var fighters := pb_engine.player_fighters if is_player_side else pb_engine.enemy_fighters
		if slot_idx < fighters.size() and is_instance_valid(fighters[slot_idx]) and fighters[slot_idx].battler == source:
			hd2d_stage.play_ability_proc(fighters[slot_idx], ab_key, accent_color, _get_slot_fighter_xz(not is_player_side))
			return
	var animator := player_animator if is_player_side else enemy_animator
	if slot_idx == 0 and is_instance_valid(animator):
		animator.play_ability_proc(ab_key, accent_color)


func get_last_ability_toast_text(is_player_side: bool) -> String:
	if not is_instance_valid(battle_hud):
		return ""
	var side_key := "player" if is_player_side else "enemy"
	var panels: Variant = battle_hud.get("_ability_toast_panels")
	if panels is Dictionary and (panels as Dictionary).has(side_key):
		var pnl := (panels as Dictionary)[side_key] as Control
		if is_instance_valid(pnl):
			var lbl := pnl.get_node_or_null("ToastRow/AbilityNameLabel") as Label
			if is_instance_valid(lbl):
				return lbl.text
	return ""


func get_active_relic_combat_summary(battler: ArenaBattler) -> Dictionary:
	if battler == null:
		return {}
	var rid := battler.get_held_item_id()
	var rdef := RelicManager.get_relic_data(rid)
	var cd_mods := RelicManager.on_cooldown_calc(battler, null)
	return {
		"relic_id": rid,
		"display_name": str(rdef.get("display_name", rdef.get("name", ""))),
		"cooldown_mult": float(cd_mods.get("cooldown_mult", 1.0)),
		"move_speed_mult": float(cd_mods.get("move_speed_mult", 1.0)),
		"primal_charge_mult": battler.get_primal_charge_multiplier(),
		"monarch_endure_ready": bool(rdef.get("once_endure", false)) and not battler._monarch_endure_used,
	}


func _is_trainer_or_boss() -> bool:
	var mode := str(_battle_context.get("mode", "wild")).strip_edges().to_lower()
	return (
		mode == "trainer"
		or bool(_battle_context.get("is_battle_tower", false))
		or _battle_context.has("tower_venue")
		or (not _trainer_roster.is_empty())
		or bool(_battle_context.get("is_trainer_battle", false))
		or bool(_battle_context.get("is_apex_trial", false))
		or bool(_battle_context.get("is_epoch_council", false))
		or bool(_battle_context.get("is_champion_battle", false))
		or bool(_battle_context.get("is_superboss", false))
		or bool(_battle_context.get("is_story_boss", false))
	)


func is_wild_run_available() -> bool:
	return not _is_trainer_or_boss() and not GameState.is_simulated_battle(_battle_context) and preserve_capture_mode == null


func run_hotkey() -> Key:
	# Respect custom move bindings. Advertise exactly the key that is usable.
	for key in [KEY_0, KEY_KP_0, KEY_F9]:
		if not TrainerSettings.is_keycode_bound_to_battle_action(key):
			return key
	return KEY_NONE


func wild_run_label() -> String:
	var key := run_hotkey()
	return "RUN [%s]" % OS.get_keycode_string(key) if key != KEY_NONE else "RUN"


func _configure_run_button() -> void:
	if not is_instance_valid(_flee_btn):
		return
	_flee_btn.visible = is_wild_run_available()
	_flee_btn.disabled = not _flee_btn.visible
	if not _flee_btn.visible:
		return
	_flee_btn.icon = null
	_flee_btn.text = wild_run_label()
	_flee_btn.tooltip_text = "Leave this wild encounter"
	_flee_btn.custom_minimum_size = Vector2(40.0, 16.0)
	_flee_btn.add_theme_font_size_override("font_size", 7)
	_flee_btn.add_theme_color_override("font_color", Color("#FFE9CE"))
	_top_right_util_bar.offset_left = -164.0


func _run_shortcut_pressed(event: InputEvent) -> bool:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return false
	var k := event as InputEventKey
	if k.ctrl_pressed or k.shift_pressed or k.alt_pressed or k.meta_pressed or not is_wild_run_available():
		return false
	var shortcut := run_hotkey()
	return shortcut != KEY_NONE and (k.keycode == shortcut or (shortcut == KEY_0 and k.keycode == KEY_KP_0 and not TrainerSettings.is_keycode_bound_to_battle_action(KEY_KP_0)))


func _on_flee_util_btn_pressed() -> void:
	if is_battle_paused() or _awaiting_faint_switch or _exit_started or _battle_over or _capture_throw_in_progress or _faint_transition_in_progress:
		return
	if not is_wild_run_available():
		_set_log("You can't run from a trainer battle!")
		return
	if is_turn_based_mode() and is_instance_valid(classic_turn_controller):
		if classic_turn_controller.is_executing_turn or classic_turn_controller.is_forced_faint_switch():
			return
		classic_turn_controller._on_run_command_pressed()
		return
	if is_instance_valid(player_battler):
		var free_wild_escape := player_battler.has_ability("run_away") or player_battler.get_held_item_id() == "smoke_ball" or player_battler.has_type("ghost")
		if not free_wild_escape:
			var trap := player_battler.get_trapping_ability_name()
			if not trap.is_empty():
				_set_log("Can't escape! %s is trapped by %s!" % [player_battler.display_name.to_upper(), trap.to_upper()])
				if AudioManager != null:
					AudioManager.play_sfx("ui_cancel", -0.05, -5.0)
				return
	_finish_and_exit_battle("flee")


func _finish_and_exit_battle(outcome: String) -> void:
	# Guard the exit itself as well as both UIs, including simulated Tower trainers.
	if outcome == "flee" and _is_trainer_or_boss():
		return
	if _exit_started:
		return
	_exit_started = true
	if GameState != null:
		GameState.clear_battle_knocked_off_items()
		if GameState.has_method("apply_post_battle_natural_cure"):
			GameState.call("apply_post_battle_natural_cure")
	if is_instance_valid(classic_turn_controller):
		classic_turn_controller.on_battle_ended()
	_revert_all_active_prml_forms()
	clear_all_battle_pauses()
	if AnomalyAudioManager != null:
		AnomalyAudioManager.stop_anomaly_boss_bgm()
	if outcome == "victory" and is_instance_valid(enemy_battler) and AnomalyVariantDB.is_valid_variant(enemy_battler.anomaly_variant):
		GameState.record_anomaly_encounter(enemy_battler.species_id, enemy_battler.anomaly_variant, false, true, enemy_battler.is_shiny)
	if AudioManager != null:
		AudioManager.set_low_hp_alert(false)
		AudioManager.set_battle_intensity("normal")
		AudioManager.reset_triple_boss_audio_state()
		if AudioManager.is_jingle_playing:
			AudioManager.stop_jingle()
		if outcome != "blackout":
			AudioManager.resume_overworld_bgm()
	if is_instance_valid(arena_environment):
		arena_environment.clear_trial_hazards()
	if not _battle_exit_resolved:
		_battle_exit_resolved = true
		if is_roamer_battle and not _roamer_state_persisted_this_battle and outcome != "catch" and outcome != "victory" and RoamingLegendaryManager != null and is_instance_valid(enemy_battler) and enemy_battler.hp > 0:
			_roamer_state_persisted_this_battle = true
			RoamingLegendaryManager.save_roamer_battle_state(
				roamer_species_id,
				enemy_battler.hp,
				enemy_battler.max_hp,
				ArenaBattler.status_to_string(enemy_battler.status),
				enemy_battler.is_shiny,
				true,
				false
			)
		_hide_roamer_escape_banner()
		if SideStoryManager != null and outcome != "catch":
			SideStoryManager.on_battle_concluded(_battle_context, outcome)
		if SyndicateStoryDirector != null:
			SyndicateStoryDirector.on_battle_concluded(_battle_context, outcome)
		if outcome == "victory" and is_instance_valid(enemy_battler) and GameState.is_ancient_paradox(enemy_battler.species_id):
			GameState.roll_ancient_paradox_wild_drop(enemy_battler.species_id, -1.0, false)
		GameState.resolve_battle_exit(outcome, _battle_context)
	if perform_exit_scene_change:
		GameState.return_from_battle(outcome, "res://scenes/overworld.tscn")
	if GameState != null and GameState.defer_post_battle_popups:
		GameState.call_deferred("flush_deferred_post_battle_popups")


func _rebuild_bench_switch_strip() -> void:
	if not is_instance_valid(_bench_strip):
		return
	for ch in _bench_strip.get_children():
		_bench_strip.remove_child(ch)
		ch.queue_free()
	_bench_slot_widgets.clear()

	# Collect active party indices (1 in 1v1, 2 in 2v2) so only bench creatures show as switch targets
	var active_indices: Array[int] = [_active_party_idx]
	if is_instance_valid(pb_engine) and pb_engine.is_doubles():
		active_indices.clear()
		for pf in pb_engine.player_fighters:
			if is_instance_valid(pf) and is_instance_valid(pf.battler) and pf.battler.party_index >= 0:
				active_indices.append(pf.battler.party_index)

	var bench_indices: Array[int] = []
	for i in range(GameState.party.size()):
		if active_indices.has(i):
			continue
		if bool(GameState.party[i].get("is_egg", false)):
			continue
		bench_indices.append(i)

	if is_instance_valid(battle_hud):
		battle_hud.set_bench_dock_visible((not bench_indices.is_empty()) and (not is_turn_based_mode()))
	_bench_strip.visible = (not bench_indices.is_empty()) and (not is_turn_based_mode())
	_bench_strip.add_theme_constant_override("separation", 2)

	if is_instance_valid(battle_hud) and battle_hud.has_method("set_compact_dock_spacing"):
		battle_hud.set_compact_dock_spacing(false)
	var card_w: float = 24.0
	var bench_keys: Array[String] = [
		str(TrainerSettings.get_action_prompt_info("bench_1", "keyboard").get("label", "Z")).left(2) if TrainerSettings != null else "Z",
		str(TrainerSettings.get_action_prompt_info("bench_2", "keyboard").get("label", "X")).left(2) if TrainerSettings != null else "X",
		str(TrainerSettings.get_action_prompt_info("bench_3", "keyboard").get("label", "C")).left(2) if TrainerSettings != null else "C",
	]
	var bench_slot_pos: int = 0
	for p_idx in bench_indices:
		var m: Dictionary = GameState.party[p_idx]
		var sp_id := str(m.get("species_id", "kindlony")).to_lower()
		var hp_val := int(m.get("hp", 0))
		var max_hp_val := maxi(1, int(m.get("max_hp", 1)))
		var ratio := clampf(float(hp_val) / float(max_hp_val), 0.0, 1.0)
		var is_alive := hp_val > 0
		var disp_name := str(m.get("display_name", sp_id.capitalize()))
		var m_lv := int(m.get("level", 1))
		var key_hint: String = bench_keys[bench_slot_pos] if bench_slot_pos < bench_keys.size() else ""
		var key_tag: String = "[%s / TAB]" % key_hint if not key_hint.is_empty() else "[TAB]"

		var btn := Button.new()
		btn.name = "BenchSlot_%d" % p_idx
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.custom_minimum_size = Vector2(card_w, 16.0)
		btn.tooltip_text = "%s Switch to %s (%d/%d HP)" % [key_tag, disp_name, hp_val, max_hp_val]
		btn.disabled = not is_alive
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		btn.add_theme_stylebox_override("normal", MesozoicUIStyle.make_chamfered_card_9slice(Color("#1A1B20"), Color("#8C6239"), 2, 1, 1, false))
		btn.add_theme_stylebox_override("hover", MesozoicUIStyle.make_chamfered_card_9slice(Color("#29251C"), Color("#FFE28A"), 2, 1, 1, false))
		btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.make_chamfered_card_9slice(Color("#382A16"), Color("#FFE28A"), 2, 1, 1, true))
		btn.add_theme_stylebox_override("disabled", MesozoicUIStyle.make_chamfered_card_9slice(Color("#121318"), Color("#4A3A2A"), 2, 1, 1, true))
		var cap_idx := p_idx
		var cap_key_tag := key_tag
		btn.pressed.connect(func() -> void: _on_bench_slot_clicked(cap_idx))
		btn.mouse_entered.connect(func() -> void:
			if not is_instance_valid(battle_hud) or cap_idx < 0 or cap_idx >= GameState.party.size():
				return
			var pm: Dictionary = GameState.party[cap_idx]
			var p_hp := int(pm.get("hp", 0))
			var p_mhp := maxi(1, int(pm.get("max_hp", 1)))
			var p_nm := str(pm.get("display_name", sp_id.capitalize())).to_upper()
			var p_lv := int(pm.get("level", m_lv))
			var st_txt := "FAINTED" if p_hp <= 0 else ("HP %d/%d  •  CLICK OR PRESS KEY TO SWITCH" % [p_hp, p_mhp])
			battle_hud.show_dock_inspect("%s %s (LV.%d)  •  %s" % [cap_key_tag, p_nm, p_lv, st_txt], Color("#4CE68A") if p_hp > 0 else Color("#C94A3E"))
		)
		btn.mouse_exited.connect(func() -> void:
			if is_instance_valid(battle_hud):
				battle_hud.clear_dock_inspect()
		)

		var icon := TextureRect.new()
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.anchor_left = 0.06
		icon.anchor_right = 0.62
		icon.anchor_top = 0.06
		icon.anchor_bottom = 0.78
		var bench_vis_id := DeoxysFormDB.resolve_effective_visual_species_id(m) if DeoxysFormDB.is_deoxys_member(m) else sp_id
		var bench_visual_mon: Dictionary = m.duplicate()
		if bench_vis_id != sp_id:
			bench_visual_mon["species_id"] = bench_vis_id
		FusionSpriteBuilder.apply_creature_icon(icon, bench_visual_mon)
		if icon.texture == null:
			var sp_tex := FusionSpriteBuilder._resolve_base_texture(bench_vis_id)
			if sp_tex == null:
				sp_tex = BW2SpriteAtlas.get_species_texture(bench_vis_id)
			icon.texture = sp_tex
		icon.modulate = Color.WHITE if is_alive else Color(0.42, 0.42, 0.48, 0.65)
		btn.add_child(icon)

		# Crisp golden shiny sparkle badge in top-left of battle bench portrait so shiny party members are unmistakable!
		if bool(m.get("is_shiny", m.get("shiny", false))):
			var sh_star := TextureRect.new()
			sh_star.name = "BenchShinyStar"
			sh_star.texture = PaleodexNewEntryUI._make_gold_star_icon()
			sh_star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sh_star.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			sh_star.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sh_star.position = Vector2(1.0, 1.0)
			sh_star.custom_minimum_size = Vector2(6.0, 6.0)
			sh_star.size = Vector2(6.0, 6.0)
			btn.add_child(sh_star)

		# Subtle primary-type accent hairline along top edge + recessed portrait vignette & framed HP bar bezel!
		var bench_types: Array = m.get("types", []) as Array
		var bench_t0 := str(bench_types[0]) if not bench_types.is_empty() else "Normal"
		var bench_tcol := _hud_type_color(bench_t0)
		var b_trim := Control.new()
		b_trim.name = "BenchCardTrim"
		b_trim.set_anchors_preset(Control.PRESET_FULL_RECT)
		b_trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b_trim.show_behind_parent = false
		b_trim.draw.connect(_draw_bench_card_trim.bind(b_trim, bench_tcol, is_alive))
		btn.add_child(b_trim)
		btn.move_child(b_trim, 0)

		# PB Ranked instant bench keycap hint (Z / X / C) cleanly tucked top-right inside roomy 24x16 bench card!
		if not key_hint.is_empty():
			var bk_lbl := Label.new()
			bk_lbl.name = "BenchKeyHint"
			bk_lbl.text = key_hint
			bk_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			bk_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
			bk_lbl.anchor_left = 0.0
			bk_lbl.anchor_right = 1.0
			bk_lbl.anchor_top = 0.0
			bk_lbl.anchor_bottom = 0.0
			bk_lbl.offset_left = 1.0
			bk_lbl.offset_right = -2.5
			bk_lbl.offset_top = 2.0
			bk_lbl.offset_bottom = 11.0
			bk_lbl.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
			bk_lbl.add_theme_font_size_override("font_size", 5)
			bk_lbl.add_theme_color_override("font_color", Color("#FFE28A") if is_alive else Color(0.55, 0.52, 0.48, 0.60))
			bk_lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.04, 0.72))
			bk_lbl.add_theme_constant_override("shadow_offset_x", 1)
			bk_lbl.add_theme_constant_override("shadow_offset_y", 1)
			btn.add_child(bk_lbl)

		# Crisp 2.4px HP bar comfortably inset along the bottom of the 24x16 bench card
		var hp_bg := ColorRect.new()
		hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hp_bg.color = Color(0.08, 0.10, 0.14, 0.96)
		hp_bg.anchor_left = 0.08
		hp_bg.anchor_right = 0.92
		hp_bg.anchor_top = 1.0
		hp_bg.anchor_bottom = 1.0
		hp_bg.offset_top = -3.4
		hp_bg.offset_bottom = -1.2
		btn.add_child(hp_bg)

		var hp_fill := ColorRect.new()
		hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hp_fill.color = Color(0.20, 0.86, 0.44) if ratio > 0.5 else (Color(0.96, 0.76, 0.18) if ratio > 0.22 else Color(0.94, 0.26, 0.26))
		hp_fill.anchor_left = 0.0
		hp_fill.anchor_top = 0.0
		hp_fill.anchor_bottom = 1.0
		hp_fill.anchor_right = ratio
		hp_bg.add_child(hp_fill)

		_bench_strip.add_child(btn)
		_bench_slot_widgets.append({ "party_index": p_idx, "button": btn, "hp_fill": hp_fill, "icon": icon })
		bench_slot_pos += 1


func _update_bench_strip_states() -> void:
	var trapped := is_instance_valid(_switch_proxy_btn) and _switch_proxy_btn.disabled
	var sw_cd := pb_engine.get_focused_player_fighter().switch_cd if (is_instance_valid(pb_engine) and is_instance_valid(pb_engine.get_focused_player_fighter())) else 0.0
	for entry in _bench_slot_widgets:
		var p_idx: int = int(entry["party_index"])
		var btn: Button = entry["button"] as Button
		var hp_fill: ColorRect = entry["hp_fill"] as ColorRect
		var icon: TextureRect = entry["icon"] as TextureRect
		if not is_instance_valid(btn) or p_idx < 0 or p_idx >= GameState.party.size():
			continue
		var m: Dictionary = GameState.party[p_idx]
		var hp_val := int(m.get("hp", 0))
		var max_hp_val := maxi(1, int(m.get("max_hp", 1)))
		var ratio := clampf(float(hp_val) / float(max_hp_val), 0.0, 1.0)
		var is_alive := hp_val > 0
		btn.disabled = (not is_alive) or trapped or (sw_cd > 0.05)
		if is_instance_valid(hp_fill):
			hp_fill.anchor_right = ratio
			hp_fill.color = Color(0.20, 0.86, 0.44) if ratio > 0.5 else (Color(0.96, 0.76, 0.18) if ratio > 0.22 else Color(0.94, 0.26, 0.26))
		if is_instance_valid(icon):
			icon.modulate = Color.WHITE if is_alive else Color(0.42, 0.42, 0.48, 0.65)


func _trigger_bench_shortcut(bench_slot_index: int) -> bool:
	## PB Ranked instant bench swap via [Z] (slot 0), [X] (slot 1), [C] (slot 2).
	if is_turn_based_mode():
		return false
	if _battle_over or bench_slot_index < 0 or bench_slot_index >= _bench_slot_widgets.size():
		return false
	var entry: Dictionary = _bench_slot_widgets[bench_slot_index]
	var target_idx := int(entry.get("party_index", -1))
	var btn := entry.get("button") as Button
	if target_idx < 0 or target_idx >= GameState.party.size():
		return false
	if is_instance_valid(btn):
		_flash_dock_button(btn, Color("#4CE68A"))
	_on_bench_slot_clicked(target_idx)
	return true


func _on_bench_slot_clicked(target_idx: int) -> void:
	if is_switch_pause_active() or _faint_transition_in_progress:
		return
	if _battle_over or target_idx < 0 or target_idx >= GameState.party.size():
		return
	if _is_party_index_currently_active(target_idx):
		_set_log("That partner is already active on the field!")
		return
	if int(GameState.party[target_idx].get("hp", 0)) <= 0:
		return
	if _awaiting_faint_switch:
		if is_instance_valid(tactical_swap_wheel) and tactical_swap_wheel.is_open:
			tactical_swap_wheel.close_wheel(true)
		_switch_to_party_member(target_idx)
		return
	if is_instance_valid(pb_engine):
		var focused_f := pb_engine.get_focused_player_fighter()
		if is_instance_valid(focused_f) and focused_f.switch_cd > 0.05:
			_set_log("Switch recharging (%.1fs)!" % focused_f.switch_cd)
			return
	if not _request_partner_change(target_idx):
		_set_log("Can't switch! %s is trapped!" % player_battler.display_name)
	else:
		_used_tactical_swap_this_battle = true
		if is_instance_valid(pb_engine) and is_instance_valid(pb_engine.get_focused_player_fighter()):
			pb_engine.start_slot_switch_cooldown(pb_engine.get_focused_player_fighter())
		_rebuild_bench_switch_strip()


func _make_quick_heal_potion_icon() -> ImageTexture:
	## Crisp 9x9 pixel-art healing Potion spray flask (emerald-glass & golden nozzle) for Quick-Heal [5]!
	var img := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color("#1E242B")
	var nozzle := Color("#FFE28A")
	var neck := Color("#9A7042")
	var body_mid := Color("#2ED484")
	var body_hi := Color("#98FFD0")
	var body_dk := Color("#168452")
	for p: Vector2i in [Vector2i(4, 0), Vector2i(5, 0), Vector2i(6, 0), Vector2i(4, 1)]:
		img.set_pixel(p.x, p.y, nozzle)
	for p: Vector2i in [Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2)]:
		img.set_pixel(p.x, p.y, neck)
	for p: Vector2i in [
		Vector2i(2, 3), Vector2i(6, 3), Vector2i(1, 4), Vector2i(7, 4),
		Vector2i(1, 5), Vector2i(7, 5), Vector2i(1, 6), Vector2i(7, 6),
		Vector2i(2, 7), Vector2i(6, 7), Vector2i(3, 8), Vector2i(4, 8), Vector2i(5, 8)
	]:
		img.set_pixel(p.x, p.y, outline)
	for y in range(3, 8):
		for x in range(2, 7):
			if (y == 3 or y == 7) and (x == 2 or x == 6):
				continue
			img.set_pixel(x, y, body_dk if x >= 5 or y >= 7 else body_mid)
	for p: Vector2i in [Vector2i(3, 4), Vector2i(3, 5), Vector2i(4, 4)]:
		img.set_pixel(p.x, p.y, body_hi)
	return ImageTexture.create_from_image(img)


func _make_amber_nectar_icon() -> ImageTexture:
	## Crisp 9x9 pixel-art golden Amber-Nectar flask icon for the carved-basalt tactical dock.
	var img := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cork := Color("#8C6239")
	var rim := Color("#3E2B18")
	var gold := Color("#F4A236")
	var bright := Color("#FFE699")
	for p: Vector2i in [Vector2i(4, 0), Vector2i(3, 1), Vector2i(4, 1), Vector2i(5, 1)]:
		img.set_pixel(p.x, p.y, cork)
	for p: Vector2i in [Vector2i(3, 2), Vector2i(5, 2), Vector2i(2, 3), Vector2i(6, 3), Vector2i(1, 4), Vector2i(7, 4), Vector2i(1, 5), Vector2i(7, 5), Vector2i(1, 6), Vector2i(7, 6), Vector2i(2, 7), Vector2i(6, 7), Vector2i(3, 8), Vector2i(4, 8), Vector2i(5, 8)]:
		img.set_pixel(p.x, p.y, rim)
	for y in range(3, 8):
		for x in range(2, 7):
			if (y == 3 or y == 7) and (x == 2 or x == 6):
				continue
			img.set_pixel(x, y, gold)
	for p: Vector2i in [Vector2i(4, 2), Vector2i(3, 4), Vector2i(3, 5), Vector2i(4, 5)]:
		img.set_pixel(p.x, p.y, bright)
	return ImageTexture.create_from_image(img)


func _draw_primal_hex_gauge(hex_gauge: Control, p_btn: Button) -> void:
	## Ornate circular amber-gold Primal Awakening gauge ring with recessed basalt core,
	## smooth rising amber fill, progress arc sweep, and cardinal bronze rivets!
	if not is_instance_valid(hex_gauge) or not is_instance_valid(p_btn):
		return
	var s := hex_gauge.size
	if s.x < 8.0 or s.y < 10.0:
		return
	var charge_pct: float = float(p_btn.get_meta("primal_charge_pct", 0.0))
	var is_aw: bool = bool(p_btn.get_meta("primal_awakened", false))
	var ratio := 1.0 if is_aw else clampf(charge_pct / 100.0, 0.0, 1.0)
	var cx := s.x * 0.50
	var cy := 14.8
	var r := 5.2
	var center := Vector2(cx, cy)

	# Warm amber ready glow aura when Primal Awakening is 100% charged or active
	if ratio >= 0.99 or is_aw:
		var pulse := 0.55 + 0.45 * sin(float(Time.get_ticks_msec()) * 0.008)
		hex_gauge.draw_circle(center, r + 2.0, Color(0.957, 0.635, 0.212, 0.22 + 0.14 * pulse))
		hex_gauge.draw_rect(Rect2(1.5, 1.5, s.x - 3.0, s.y - 3.0), Color(0.957, 0.635, 0.212, 0.45 + 0.30 * pulse), false, 1.0)

	# Outer recessed dark-basalt circular bezel
	hex_gauge.draw_circle(center, r + 0.8, Color("#0C0D11"))
	hex_gauge.draw_circle(center, r, Color("#111216"))

	# Rising circular amber-gold energy fill inside the gauge disc
	if ratio > 0.01:
		var segs := 20
		var fill_top_y := lerpf(cy + r - 0.5, cy - r + 0.5, ratio)
		var fill_pts := PackedVector2Array()
		for i in range(segs):
			var ang := (float(i) / float(segs)) * TAU
			var pt := center + Vector2(cos(ang), sin(ang)) * (r - 0.5)
			if pt.y >= fill_top_y:
				fill_pts.append(pt)
		if fill_pts.size() >= 3:
			var fill_col := Color("#F4A236") if (ratio >= 0.99 or is_aw) else Color(0.86, 0.52, 0.14, 0.78)
			hex_gauge.draw_colored_polygon(fill_pts, fill_col)

	# Aged bronze base track ring + live amber-gold circular progress arc (-90 deg clockwise!)
	hex_gauge.draw_arc(center, r, 0.0, TAU, 24, Color("#8C6239"), 1.0, true)
	if ratio > 0.01:
		var arc_col := Color("#FFE28A") if (ratio >= 0.99 or is_aw) else Color("#F4A236")
		hex_gauge.draw_arc(center, r, -PI * 0.5, -PI * 0.5 + TAU * ratio, 24, arc_col, 1.3, true)

	# Four cardinal ornate bronze studs around the circular bezel
	for dir_v: Vector2 in [Vector2(0, -r), Vector2(r, 0), Vector2(0, r), Vector2(-r, 0)]:
		var sp := center + dir_v
		hex_gauge.draw_rect(Rect2(sp - Vector2(0.7, 0.7), Vector2(1.4, 1.4)), Color("#FFE28A") if ratio >= 0.99 else Color("#B8894F"))


func _draw_dodge_cooldown_overlay(ctrl: Control, btn: Button) -> void:
	## Crisp pixel-art radial recharge arc, 2 charge pips, and fatigue slate tint on [SH] DDG.
	if not is_instance_valid(ctrl) or not is_instance_valid(btn):
		return
	var s := ctrl.size
	if s.x < 10.0 or s.y < 12.0:
		return
	var charges: int = int(btn.get_meta("dodge_charges", 2))
	var cd_ratio: float = float(btn.get_meta("dodge_cd_ratio", 0.0))
	var cd_sec: float = float(btn.get_meta("dodge_cd_sec", 0.0))
	var fatigued: bool = bool(btn.get_meta("dodge_fatigued", false))

	# Radial cooldown arc around the icon when recharging a charge
	if charges < PBRankedArenaEngine.DODGE_MAX_CHARGES and cd_ratio > 0.01:
		var center := Vector2(s.x * 0.50, 14.8)
		var rad := 5.6
		var prog := 1.0 - cd_ratio
		ctrl.draw_arc(center, rad, 0.0, TAU, 18, Color(0.08, 0.10, 0.14, 0.72), 1.2, false)
		var arc_col := Color("#8B9BB2") if fatigued else Color("#4CE6FF")
		ctrl.draw_arc(center, rad, -PI * 0.5, -PI * 0.5 + TAU * prog, 18, arc_col, 1.3, false)

	# 2 tactile charge pips neatly aligned top-left (x=1.8..7.3, centered vertically with [SPC] badge at x=8.1!)
	var pip_y := 3.6
	for ci in range(PBRankedArenaEngine.DODGE_MAX_CHARGES):
		var px := 2.0 + float(ci) * 3.0
		var filled := ci < charges
		var pip_col := (Color("#7E8DA3") if fatigued else Color("#4CE6FF")) if filled else Color("#1D222B")
		ctrl.draw_rect(Rect2(px - 0.5, pip_y - 0.5, 2.8, 2.8), Color("#0B0C10"))
		ctrl.draw_rect(Rect2(px, pip_y, 1.8, 1.8), pip_col)

	# Bottom compact recharge bar when recharging
	if cd_ratio > 0.01:
		var bw := (s.x - 4.0) * (1.0 - cd_ratio)
		ctrl.draw_rect(Rect2(2.0, s.y - 2.4, s.x - 4.0, 1.4), Color("#0E1016"))
		ctrl.draw_rect(Rect2(2.0, s.y - 2.4, bw, 1.4), Color("#8B9BB2") if fatigued else Color("#4CE6FF"))

	# Countdown text when 0 charges left
	if charges <= 0 and cd_sec > 0.05:
		var fnt := MesozoicUIStyle.get_title_font()
		ctrl.draw_string(fnt, Vector2(0.0, 16.8), "%.1f" % cd_sec, HORIZONTAL_ALIGNMENT_CENTER, s.x, 5, Color("#FFE28A"))

	# Subtle fatigue slate flash when triggering a fatigued dodge
	if _dodge_flash_timer > 0.0:
		var fa := clampf(_dodge_flash_timer / 0.28, 0.0, 1.0) * 0.45
		ctrl.draw_rect(Rect2(1.0, 1.0, s.x - 2.0, s.y - 2.0), Color(0.55, 0.62, 0.74, fa))


func _draw_guard_cooldown_overlay(ctrl: Control, btn: Button) -> void:
	## Crisp pixel-art radial cooldown arc, live guard_strain bar, and Guard-Break / Counter-Hit flash on [G] GRD.
	if not is_instance_valid(ctrl) or not is_instance_valid(btn):
		return
	var s := ctrl.size
	if s.x < 10.0 or s.y < 12.0:
		return
	var cd_ratio: float = float(btn.get_meta("guard_cd_ratio", 0.0))
	var cd_sec: float = float(btn.get_meta("guard_cd_sec", 0.0))
	var strain: float = float(btn.get_meta("guard_strain", 0.0))
	var g_active: bool = bool(btn.get_meta("guard_active", false))

	# Radial cooldown progress ring around the shield icon
	if not g_active and cd_ratio > 0.01:
		var center := Vector2(s.x * 0.50, 14.8)
		var rad := 5.6
		var prog := 1.0 - cd_ratio
		ctrl.draw_arc(center, rad, 0.0, TAU, 18, Color(0.08, 0.09, 0.13, 0.76), 1.2, false)
		ctrl.draw_arc(center, rad, -PI * 0.5, -PI * 0.5 + TAU * prog, 18, Color("#F4A236"), 1.3, false)
		var fnt := MesozoicUIStyle.get_title_font()
		ctrl.draw_string(fnt, Vector2(0.0, 16.8), "%.1f" % cd_sec, HORIZONTAL_ALIGNMENT_CENTER, s.x, 5, Color("#FFE28A"))

	# Live Guard Strain bar along the bottom edge (amber -> orange -> crimson as strain climbs toward 100 Guard-Break!)
	if strain > 0.5:
		var st_ratio := clampf(strain / PBRankedArenaEngine.GUARD_STRAIN_MAX, 0.0, 1.0)
		var st_col := Color("#F4A236").lerp(Color("#FF3028"), st_ratio)
		ctrl.draw_rect(Rect2(2.0, s.y - 2.6, s.x - 4.0, 1.8), Color("#0C0D12"))
		ctrl.draw_rect(Rect2(2.0, s.y - 2.6, (s.x - 4.0) * st_ratio, 1.8), st_col)

	# Amber/Red alert flash on Guard-Break or Whiff Counter-Hit!
	if _guard_flash_timer > 0.0:
		var fa := clampf(_guard_flash_timer / 0.45, 0.0, 1.0) * 0.62
		ctrl.draw_rect(Rect2(1.0, 1.0, s.x - 2.0, s.y - 2.0), Color(_guard_flash_color.r, _guard_flash_color.g, _guard_flash_color.b, fa))
		ctrl.draw_rect(Rect2(1.0, 1.0, s.x - 2.0, s.y - 2.0), Color("#FFE28A", fa), false, 1.0)


func _draw_auto_led_indicator(led_ctrl: Control, mode_btn: Button) -> void:
	## Carved Split Rocker Toggle Switch inside [M] MAN/AUTO button with glowing blue (MAN) / amber (AUTO) active LED!
	if not is_instance_valid(led_ctrl) or not is_instance_valid(mode_btn):
		return
	var s := led_ctrl.size
	if s.x < 10.0 or s.y < 10.0:
		return
	var is_man := bool(mode_btn.get_meta("is_manual_mode", false))
	var track_w := 13.0
	var track_h := 6.0
	var tx := (s.x - track_w) * 0.5
	var ty := 11.8
	# Subtle pulsing amber outer glow ring when AUTO is active!
	if not is_man:
		var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.006)
		led_ctrl.draw_rect(Rect2(1.5, 1.5, s.x - 3.0, s.y - 3.0), Color(0.957, 0.635, 0.212, 0.36 + 0.30 * pulse), false, 1.0)
	var tr_sb := StyleBoxFlat.new()
	tr_sb.bg_color = Color("#0F1014")
	tr_sb.border_color = Color("#F4A236") if not is_man else Color("#4CC8F0")
	tr_sb.set_border_width_all(1)
	tr_sb.set_corner_radius_all(3)
	tr_sb.draw(led_ctrl.get_canvas_item(), Rect2(tx, ty, track_w, track_h))
	led_ctrl.draw_line(Vector2(tx + track_w * 0.5, ty + 1.0), Vector2(tx + track_w * 0.5, ty + track_h - 1.0), Color(0.549, 0.384, 0.224, 0.55), 0.7)
	var man_pos := Vector2(tx + 3.1, ty + track_h * 0.5)
	var auto_pos := Vector2(tx + track_w - 3.1, ty + track_h * 0.5)
	var led_c := Color("#3CC8FF") if is_man else Color("#F4A236")
	var active_pos := man_pos if is_man else auto_pos
	var dim_pos := auto_pos if is_man else man_pos
	led_ctrl.draw_circle(dim_pos, 1.2, Color(0.26, 0.27, 0.32, 0.72))
	led_ctrl.draw_circle(active_pos, 3.2, Color(led_c.r, led_c.g, led_c.b, 0.34))
	led_ctrl.draw_circle(active_pos, 1.85, led_c)
	led_ctrl.draw_circle(active_pos + Vector2(-0.4, -0.4), 0.65, Color(1.0, 0.99, 0.92, 0.96))


func _make_tactical_dock_style(bg: Color, border: Color, recessed: bool = false) -> StyleBox:
	## Consistent chamfered 9-slice carved-basalt/bronze button frame (34px tall with generous upper icon bay + crisp 6px label lane).
	return MesozoicUIStyle.battle_glass(bg, border, 1, 22, 1, recessed)


func _make_quick_belt_style(bg: Color, border: Color, left_pad: int = 29, right_pad: int = 12, recessed: bool = false) -> StyleBox:
	## Clean horizontal quick-belt pill style (16px tall) for Quick-Heal & Catch Ball in the upper-right command wing.
	var sb := MesozoicUIStyle.battle_glass(bg, border, left_pad, 1, 1, recessed)
	sb.content_margin_left = float(left_pad)
	sb.content_margin_right = float(right_pad)
	return sb


func _flash_dock_button(btn: Button, flash_col: Color = Color("#FFE28A")) -> void:
	## Crisp tactile press-punch flash directly on any tactical dock button when triggered by click or hotkey.
	if btn == _guard_btn and is_instance_valid(battle_tutorial_controller):
		battle_tutorial_controller.notify_player_guarded()
	if not is_instance_valid(btn) or not is_inside_tree():
		return
	var fx := btn.get_node_or_null("DockPressFlash") as ColorRect
	if not is_instance_valid(fx):
		fx = ColorRect.new()
		fx.name = "DockPressFlash"
		fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fx.z_index = 5
		fx.anchor_left = 0.0
		fx.anchor_right = 1.0
		fx.anchor_top = 0.0
		fx.anchor_bottom = 1.0
		fx.offset_left = 1.5
		fx.offset_right = -1.5
		fx.offset_top = 1.5
		fx.offset_bottom = -1.5
		btn.add_child(fx)
	if btn.has_meta("dock_flash_tween"):
		var old_tw: Variant = btn.get_meta("dock_flash_tween")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
	fx.color = Color(flash_col.r, flash_col.g, flash_col.b, 0.44)
	fx.visible = true
	var tw := fx.create_tween()
	tw.tween_property(fx, "color:a", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(fx.hide)
	btn.set_meta("dock_flash_tween", tw)


func _draw_bench_card_trim(ctrl: Control, type_col: Color, is_alive: bool) -> void:
	if not is_instance_valid(ctrl):
		return
	var s := ctrl.size
	if s.x < 8.0 or s.y < 12.0:
		return
	# Top primary-type accent bar + recessed portrait backdrop + metallic bezel around bottom HP bar
	var top_c := type_col if is_alive else type_col.darkened(0.55)
	ctrl.draw_rect(Rect2(1.5, 1.2, s.x - 3.0, 1.2), Color(top_c.r, top_c.g, top_c.b, 0.86))
	ctrl.draw_rect(Rect2(s.x * 0.08 - 0.5, s.y - 3.8, s.x * 0.84 + 1.0, 3.0), Color("#8C6239"), false, 0.65)


func _draw_tactical_card_socket(ctrl: Control, btn: Button, accent: Color, has_circle_socket: bool) -> void:
	## Sculpted recessed stone icon socket, subtle metallic top specular sheen, and bottom accent hairline!
	if not is_instance_valid(ctrl) or not is_instance_valid(btn):
		return
	var s := ctrl.size
	if s.x < 12.0 or s.y < 18.0:
		return
	# Subtle upper 3D keycap sheen & lower carved recess line
	ctrl.draw_line(Vector2(2.2, 1.6), Vector2(s.x - 2.2, 1.6), Color(1.0, 0.94, 0.76, 0.16), 0.7)
	ctrl.draw_line(Vector2(2.4, s.y - 1.6), Vector2(s.x - 2.4, s.y - 1.6), Color(accent.r, accent.g, accent.b, 0.36), 0.9)
	# Subtle bottom-left & bottom-right bronze corner micro-rivets
	var rv := Color(0.84, 0.66, 0.36, 0.45)
	ctrl.draw_rect(Rect2(1.8, s.y - 2.6, 1.0, 1.0), rv)
	ctrl.draw_rect(Rect2(s.x - 2.8, s.y - 2.6, 1.0, 1.0), rv)
	if has_circle_socket:
		var center := Vector2(s.x * 0.50, 15.2)
		ctrl.draw_circle(center, 5.6, Color(0.055, 0.062, 0.088, 0.84))
		ctrl.draw_arc(center, 5.6, 0.0, TAU, 24, Color(accent.r, accent.g, accent.b, 0.30).lerp(Color("#8C6239"), 0.50), 0.85, true)
		ctrl.draw_arc(center, 4.9, -PI * 0.85, -PI * 0.15, 12, Color(1.0, 0.94, 0.78, 0.22), 0.6, true)


func _make_tactical_action_btn(label_text: String, icon_tex: Texture2D, icon_name: String, bg: Color, border: Color, min_sz: Vector2) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.custom_minimum_size = min_sz
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	btn.add_theme_font_size_override("font_size", 6)
	btn.add_theme_stylebox_override("normal", _make_tactical_dock_style(bg, border))
	btn.add_theme_stylebox_override("hover", _make_tactical_dock_style(bg.lightened(0.13), Color("#FFE28A")))
	btn.add_theme_stylebox_override("pressed", _make_tactical_dock_style(bg.darkened(0.08).lerp(Color("#4A3418"), 0.34), Color("#FFE28A"), true))
	btn.add_theme_stylebox_override("disabled", _make_tactical_dock_style(Color("#14151A"), Color("#52402E")))
	btn.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.99, 0.92))
	btn.add_theme_color_override("font_pressed_color", Color("#FFE89C"))
	btn.add_theme_color_override("font_disabled_color", Color(0.62, 0.66, 0.74))
	btn.add_theme_constant_override("outline_size", 0)
	var sock_accent := Color("#4CE6FF") if label_text == "DDG" else (Color("#E4A846") if label_text == "GRD" else Color("#F4A236"))
	var has_circ := icon_tex != null and icon_name != "PokeballIcon"
	var sock_ctrl := Control.new()
	sock_ctrl.name = "TacticalSocketTrim"
	sock_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	sock_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sock_ctrl.draw.connect(_draw_tactical_card_socket.bind(sock_ctrl, btn, sock_accent, has_circ))
	btn.add_child(sock_ctrl)
	if icon_tex != null:
		var ic := TextureRect.new()
		ic.name = icon_name if not icon_name.is_empty() else "ActionIcon"
		ic.texture = icon_tex
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.anchor_left = 0.5
		ic.anchor_right = 0.5
		ic.anchor_top = 0.0
		ic.anchor_bottom = 0.0
		ic.offset_left = -4.8
		ic.offset_right = 4.8
		ic.offset_top = 10.4
		ic.offset_bottom = 20.0
		btn.add_child(ic)
	return btn


func _make_pill_btn_style(bg: Color, border: Color, radius: int = 3) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 2
	sb.set_corner_radius_all(mini(radius, 3))
	sb.anti_aliasing = false
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(0.0, 1.0)
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	return sb


func _make_util_btn(label_text: String, bg: Color, border: Color) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_override("font", BattleHUD.get_display_font())
	btn.add_theme_font_size_override("font_size", 5)
	btn.add_theme_stylebox_override("normal", _make_pill_btn_style(bg, border, 3))
	btn.add_theme_stylebox_override("hover", _make_pill_btn_style(bg.lightened(0.08), Color("#F4A236"), 3))
	btn.add_theme_stylebox_override("disabled", _make_pill_btn_style(Color("#14151A"), Color("#52402E"), 3))
	btn.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.58, 0.64, 0.74))
	btn.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06, 0.86))
	btn.add_theme_constant_override("outline_size", 1)
	return btn


func _draw_toast_rivet_trim(ctrl: Control) -> void:
	## Draws matching aged-bronze inner double-border hairline + 4 amber corner rivets on the Event Toast!
	if not is_instance_valid(ctrl):
		return
	var s := ctrl.size
	if s.x < 12.0 or s.y < 8.0:
		return
	# Subtle recessed inner bronze double-border hairline
	ctrl.draw_rect(Rect2(1.8, 1.8, s.x - 3.6, s.y - 4.0), Color(0.549, 0.384, 0.224, 0.42), false, 0.7)
	ctrl.draw_line(Vector2(3.5, 1.4), Vector2(s.x - 3.5, 1.4), Color(1.0, 0.92, 0.70, 0.22), 0.8)
	var rivet_c := Color("#F4A236")
	ctrl.draw_rect(Rect2(2.2, 2.0, 1.3, 1.3), rivet_c)
	ctrl.draw_rect(Rect2(s.x - 3.5, 2.0, 1.3, 1.3), rivet_c)
	ctrl.draw_rect(Rect2(2.2, s.y - 3.8, 1.3, 1.3), Color("#B8894F"))
	ctrl.draw_rect(Rect2(s.x - 3.5, s.y - 3.8, 1.3, 1.3), Color("#B8894F"))


func _make_toast_basalt_style(bg_col: Color, border_col: Color) -> StyleBoxFlat:
	var toast_sb := StyleBoxFlat.new()
	toast_sb.bg_color = bg_col
	toast_sb.border_color = border_col
	toast_sb.border_width_left = 1
	toast_sb.border_width_right = 1
	toast_sb.border_width_top = 1
	toast_sb.border_width_bottom = 2
	toast_sb.set_corner_radius_all(3)
	toast_sb.anti_aliasing = true
	toast_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.52)
	toast_sb.shadow_size = 3
	toast_sb.shadow_offset = Vector2(0.0, 1.0)
	toast_sb.content_margin_left = 8
	toast_sb.content_margin_right = 8
	toast_sb.content_margin_top = 2
	toast_sb.content_margin_bottom = 2
	return toast_sb


func _position_battle_toast_host() -> void:
	if not is_instance_valid(_toast_center):
		return
	var is_trio := is_instance_valid(pb_engine) and pb_engine.is_story_trio_boss()
	var is_multi := is_instance_valid(pb_engine) and pb_engine.is_multi_enemy_format()
	if is_instance_valid(battle_hud) and battle_hud.has_method("set_top_banner_offset_top"):
		battle_hud.set_top_banner_offset_top(38.0 if (is_trio or is_multi) else 35.0)


func fade_out_encounter_banner(duration_sec: float = 0.20) -> void:
	## Smoothly fades out the upper encounter/banter banner (e.g., "Wild [Species] (Lv.X) appeared!")
	## as soon as a Poké Ball is thrown so it never lingers behind the "Gotcha!" celebration.
	_toast_queue.clear()
	_toast_timer = 0.0
	if not is_instance_valid(_toast_panel):
		_toast_fading_out = false
		return
	if not _toast_panel.visible or _toast_panel.modulate.a <= 0.005:
		_toast_panel.visible = false
		_toast_panel.modulate.a = 0.0
		_toast_fading_out = false
		return
	if _toast_fading_out and _toast_fade_tween != null and _toast_fade_tween.is_valid():
		return
	if _toast_fade_tween != null and _toast_fade_tween.is_valid():
		_toast_fade_tween.kill()
	if duration_sec <= 0.001:
		_toast_panel.visible = false
		_toast_panel.modulate.a = 0.0
		_toast_fading_out = false
		return
	_toast_fading_out = true
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_trans(Tween.TRANS_QUAD)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(_toast_panel, "modulate:a", 0.0, duration_sec)
	tw.tween_callback(func() -> void:
		_toast_fading_out = false
		if is_instance_valid(_toast_panel):
			_toast_panel.visible = false
			_toast_panel.modulate.a = 0.0
	)
	_toast_fade_tween = tw


# The centered toast shrinks to the label's minimum size. Explicit line
# breaks let it measure the full height before the first visible frame.
static func _wrap_tower_notice(text: String, font: Font, width: float) -> String:
	var lines := PackedStringArray()
	for paragraph in text.split("\n"):
		var line := ""
		for word in paragraph.split(" ", false):
			var candidate := word if line.is_empty() else line + " " + word
			if not line.is_empty() and font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x > width:
				lines.append(line)
				line = word
			else:
				line = candidate
		lines.append(line)
	return "\n".join(lines)


func _show_toast_entry(entry: Dictionary) -> void:
	if not is_instance_valid(_toast_panel) or not is_instance_valid(_log_label):
		return
	# Never collide flat battle toast over the carved-bronze Warden / Superboss portrait card or Victory panel!
	if is_superboss_ace_toast_visible() or (_victory_panel != null and _victory_panel.visible):
		if _toast_queue.size() < 4 and not (_victory_panel != null and _victory_panel.visible):
			_toast_queue.append(entry)
		return
	if _toast_fade_tween != null and _toast_fade_tween.is_valid():
		_toast_fade_tween.kill()
	_toast_fade_tween = null
	_toast_fading_out = false
	_position_battle_toast_host()
	var txt := str(entry.get("text", "")).strip_edges()
	var bg_c: Color = entry.get("bg", Color(0.102, 0.106, 0.125, 0.96)) as Color
	var bd_c: Color = entry.get("border", Color("#8C6239")) as Color
	var fg_c: Color = entry.get("fg", Color("#F6EED9")) as Color
	var dur: float = maxf(0.85, float(entry.get("dur", 2.05)))
	_toast_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_card_9slice(bg_c, bd_c, 8, 3, 2, false))
	_log_label.add_theme_color_override("font_color", fg_c)
	var f := BattleHUD.get_display_font()
	# On the 384-wide arena keep Tower announcements in the gap between
	# the left defense meter and the right utility buttons, including frame padding.
	var compact := _battle_context.has("tower_venue") and not is_turn_based_mode()
	var max_lbl_w := 112.0 if compact else 340.0
	if compact and f != null:
		txt = _wrap_tower_notice(txt, f, max_lbl_w)
	var measured := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x if f != null else float(txt.length()) * 5.2
	_log_label.custom_minimum_size = Vector2(minf(ceilf(measured) + 8.0, max_lbl_w), 0.0)
	_log_label.clip_text = not compact and measured > max_lbl_w
	_log_label.text = txt
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	_toast_timer = dur


func _pop_next_queued_toast() -> void:
	if not _toast_queue.is_empty() and _aura_reader_timer <= 0.0:
		var nxt: Dictionary = _toast_queue.pop_front() as Dictionary
		_show_toast_entry(nxt)
		return
	if is_instance_valid(_toast_panel):
		_toast_panel.visible = false
		_toast_panel.modulate.a = 0.0
	_toast_timer = 0.0


func enqueue_battle_toast(
	msg: String,
	bg_col: Color = Color(0.102, 0.106, 0.125, 0.96),
	border_col: Color = Color("#8C6239"),
	fg_col: Color = Color("#F6EED9"),
	dur: float = 2.05
) -> void:
	var clean := msg.strip_edges()
	if clean.is_empty():
		_toast_queue.clear()
		_last_toast_text = ""
		if is_instance_valid(_log_label):
			_log_label.text = ""
		if is_instance_valid(_toast_panel):
			_toast_panel.visible = false
		_toast_timer = 0.0
		return
	if clean == _last_toast_text and (_anim_time - _last_toast_time) < 0.35:
		return
	_last_toast_text = clean
	_last_toast_time = _anim_time

	var entry := {
		"text": clean,
		"bg": bg_col,
		"border": border_col,
		"fg": fg_col,
		"dur": dur,
	}
	if _aura_reader_timer > 0.0:
		if is_instance_valid(_log_label):
			_log_label.text = clean
		if is_instance_valid(_toast_panel):
			_toast_panel.visible = false
		_toast_timer = 0.0
		return
	# True FIFO queue: if another toast is actively showing, queue this behind it (never overlap!)
	if is_instance_valid(_toast_panel) and _toast_panel.visible and _toast_timer > 0.12:
		if _toast_queue.size() < 6:
			_toast_queue.append(entry)
		return
	_show_toast_entry(entry)


func get_visible_battle_toast_count() -> int:
	var n: int = 0
	if is_instance_valid(_toast_panel) and _toast_panel.visible:
		n += 1
	if is_instance_valid(_field_fx_banner) and _field_fx_banner.visible:
		n += 1
	return n


func get_toast_queue_size() -> int:
	return _toast_queue.size()


func get_toast_global_rect() -> Rect2:
	return _toast_panel.get_global_rect() if (is_instance_valid(_toast_panel) and _toast_panel.visible) else Rect2()


func _announce_switch(msg: String) -> void:
	# Stale send-out and forced-choice prompts can otherwise appear several
	# opponents later during a fast real-time battle.
	if not is_turn_based_mode():
		enqueue_battle_toast("")
	_set_log(msg)


func _set_log(msg: String) -> void:
	enqueue_battle_toast(msg)


func _draw() -> void:
	# 1. BW2 Sky & Weather Gradient (synced from ArenaEnvironment habitat palette)
	var sky_top := arena_environment.sky_top_color if is_instance_valid(arena_environment) else Color(0.14, 0.36, 0.56)
	var sky_hor := arena_environment.sky_horizon_color if is_instance_valid(arena_environment) else Color(0.44, 0.68, 0.66)
	var tint := arena_environment.ground_tint if is_instance_valid(arena_environment) else Color.WHITE
	if GameState.active_weather == GameState.Weather.SUN:
		sky_top = Color(0.48, 0.22, 0.08)
		sky_hor = Color(0.88, 0.56, 0.20)
		tint = Color(1.08, 0.96, 0.84)
	elif GameState.active_weather == GameState.Weather.RAIN:
		sky_top = Color(0.08, 0.16, 0.30)
		sky_hor = Color(0.20, 0.34, 0.48)
		tint = Color(0.82, 0.88, 1.0)
	elif GameState.active_weather == GameState.Weather.SANDSTORM:
		sky_top = Color(0.38, 0.28, 0.14)
		sky_hor = Color(0.68, 0.54, 0.30)
		tint = Color(1.0, 0.92, 0.74)
	elif GameState.active_weather == GameState.Weather.SNOW:
		sky_top = Color(0.18, 0.28, 0.42)
		sky_hor = Color(0.54, 0.74, 0.90)
		tint = Color(0.88, 0.95, 1.0)

	if is_instance_valid(hd2d_stage):
		# HD-2D 3D Battle Arena renders behind the transparent viewport;
		# HUD plates, compact deck & popups draw on _hud_plates_canvas (layer 28, ABOVE rain/weather)!
		return

	if _tex_battle_bg != null:
		draw_texture_rect(_tex_battle_bg, Rect2(0, 0, 384, 174), false, tint)
	else:
		draw_rect(Rect2(0, 0, 384, 62), sky_top)
		draw_rect(Rect2(0, 62, 384, 34), sky_hor)

		# 2. Distant BW2 cliff ridge + tiled grass & stone arena floor
		for cx in range(0, 384, 64):
			if _tex_cliff != null:
				draw_texture_rect(_tex_cliff, Rect2(cx, 66, 64, 32), false, tint * Color(0.75, 0.80, 0.78))
			if _tex_grass != null:
				draw_texture_rect(_tex_grass, Rect2(cx, 94, 64, 64), false, tint)
				draw_texture_rect(_tex_grass, Rect2(cx, 158, 64, 64), false, tint * Color(0.85, 0.88, 0.85))
			else:
				draw_rect(Rect2(cx, 94, 64, 128), Color(0.18, 0.40, 0.22))

		# Stone battle arena courtyard tiles
		for sx in range(32, 352, 64):
			if _tex_stone != null:
				draw_texture_rect(_tex_stone, Rect2(sx, 108, 64, 54), false, Color(tint.r, tint.g, tint.b, 0.58))

		# BW2 Fern framing props at arena edges
		if _tex_fern != null:
			draw_texture_rect(_tex_fern, Rect2(-8, 76, 46, 42), false, tint)
			draw_texture_rect(_tex_fern, Rect2(346, 74, 46, 42), false, tint)

	# 3. Classic BW2 Battle Turf Platforms (only when procedural fallback) + Active Auras
	if player_battler != null:
		if _tex_battle_bg == null:
			_draw_battle_platform(player_battler.position + Vector2(0, 26), 44.0, 12.0)
		if player_battler.is_triple_fused and player_battler.hp > 0:
			var tr_r: float = 30.0 + sin(_anim_time * 5.0) * 2.5
			draw_arc(player_battler.position, tr_r, _anim_time * 2.2, _anim_time * 2.2 + PI * 1.6, 30, Color(1.0, 0.84, 0.24, 0.65), 1.6)
			draw_arc(player_battler.position, tr_r + 5.0, -_anim_time * 2.8, -_anim_time * 2.8 + PI * 1.5, 30, Color(0.18, 0.94, 1.0, 0.58), 1.4)
			draw_arc(player_battler.position, tr_r + 10.0, _anim_time * 1.6, _anim_time * 1.6 + PI * 1.2, 28, Color(1.0, 0.92, 0.48, 0.42), 1.1)
		if player_battler.is_primal_awakened and player_battler.hp > 0:
			var aura_r: float = 34.0 + sin(_anim_time * 7.0) * 3.0
			draw_arc(player_battler.position, aura_r, 0.0, TAU, 32, Color(1.0, 0.72, 0.16, 0.72), 2.0)
			draw_arc(player_battler.position, aura_r + 5.0, _anim_time * 3.2, _anim_time * 3.2 + PI * 1.4, 28, Color(0.20, 0.94, 1.0, 0.65), 1.5)
	if _primal_shockwave_t >= 0.0 and player_battler != null:
		var prog: float = clampf(_primal_shockwave_t / 0.60, 0.0, 1.0)
		var r1: float = lerpf(16.0, 220.0, prog)
		var r2: float = lerpf(8.0, 160.0, prog)
		var a: float = (1.0 - prog)
		draw_circle(player_battler.position, r1 * 0.45, Color(1.0, 0.78, 0.24, a * 0.24))
		draw_arc(player_battler.position, r1, 0.0, TAU, 44, Color(1.0, 0.74, 0.18, a * 0.92), 3.0)
		draw_arc(player_battler.position, r2, 0.0, TAU, 36, Color(0.20, 0.96, 1.0, a * 0.85), 2.0)
	if enemy_battler != null:
		if _tex_battle_bg == null:
			_draw_battle_platform(enemy_battler.position + Vector2(0, 24), 40.0, 11.0)
		if _boss_shield_shockwave_t >= 0.0:
			var bp: float = clampf(_boss_shield_shockwave_t / 0.65, 0.0, 1.0)
			var ba: float = 1.0 - bp
			draw_arc(enemy_battler.position, lerpf(14.0, 195.0, bp), 0.0, TAU, 40, Color(0.0, 0.92, 1.0, ba * 0.90), 3.0)
			draw_arc(enemy_battler.position, lerpf(8.0, 140.0, bp), 0.0, TAU, 32, Color(1.0, 0.72, 0.18, ba * 0.85), 2.0)
		if enemy_battler.boss_shield_active and enemy_battler.hp > 0:
			draw_arc(enemy_battler.position, 32.0 + sin(_anim_time * 6.0) * 2.5, 0.0, TAU, 28, Color(0.0, 0.90, 1.0, 0.82), 2.0)
		if enemy_battler.is_unstable_chimera and enemy_battler.hp > 0:
			# Pulsing amber/red destabilization aura for Dr. March's Act 3 Specimen Zero
			var destab_p := 0.5 + 0.5 * sin(_anim_time * 9.0)
			var c_r: float = 30.0 + sin(_anim_time * 7.5) * 3.5
			draw_circle(enemy_battler.position, c_r * 0.72, Color(1.0, 0.22, 0.16, 0.14 + 0.10 * destab_p))
			draw_arc(enemy_battler.position, c_r, 0.0, TAU, 32, Color(1.0, 0.24, 0.20, 0.82), 2.2)
			draw_arc(enemy_battler.position, c_r + 6.0, _anim_time * 4.0, _anim_time * 4.0 + PI * 1.45, 28, Color(1.0, 0.70, 0.16, 0.78), 1.6)
			draw_arc(enemy_battler.position, c_r + 11.0, -_anim_time * 3.4, -_anim_time * 3.4 + PI * 1.25, 24, Color(1.0, 0.36, 0.22, 0.55), 1.2)
		elif enemy_battler.is_triple_fused and enemy_battler.hp > 0:
			var et_r: float = 29.0 + sin(_anim_time * 5.0) * 2.5
			draw_arc(enemy_battler.position, et_r, _anim_time * 2.0, _anim_time * 2.0 + PI * 1.5, 28, Color(1.0, 0.84, 0.24, 0.65), 1.6)
			draw_arc(enemy_battler.position, et_r + 5.0, -_anim_time * 2.5, -_anim_time * 2.5 + PI * 1.5, 28, Color(0.18, 0.94, 1.0, 0.58), 1.4)
		if enemy_battler.is_shiny and enemy_battler.hp > 0:
			for si in range(4):
				var ang := _anim_time * 3.0 + float(si) * (TAU * 0.25)
				var sp := enemy_battler.position + Vector2(cos(ang) * 32.0, sin(ang) * 18.0)
				draw_circle(sp, 2.2, Color(1.0, 0.90, 0.30))

	# Bottom HUD deck separator (crisp non-overlapping 76px deck for Actions + Primal + 4 Moves)
	draw_rect(Rect2(0, 164, 384, 76), Color(0.05, 0.07, 0.11, 0.96))
	draw_line(Vector2(0, 164), Vector2(384, 164), Color(0.92, 0.68, 0.20), 1.5)

	# 4. Top BW2 Beveled Status Plaques (elevated cleanly for ample sprite headroom)
	var font := ThemeDB.fallback_font
	if player_battler != null:
		_draw_battler_bar(font, player_battler, _player_hp_trail, 6.0, 16.0)
	if enemy_battler != null:
		_draw_battler_bar(font, enemy_battler, _enemy_hp_trail, 240.0, 16.0)


func _draw_battle_platform(center: Vector2, rx: float, ry: float) -> void:
	var pts := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in range(24):
		var a := float(i) * TAU / 24.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		inner.append(center + Vector2(cos(a) * (rx * 0.84), sin(a) * (ry * 0.78)))
	draw_colored_polygon(pts, Color(0.14, 0.24, 0.16, 0.78))
	draw_colored_polygon(inner, Color(0.28, 0.46, 0.26, 0.72))
	draw_polyline(pts, Color(0.88, 0.78, 0.44, 0.55), 1.0, true)


func _draw_hd2d_hud_overlay() -> void:
	if not is_instance_valid(_hud_plates_canvas) or not is_instance_valid(hd2d_stage):
		return
	var c := _hud_plates_canvas
	var hd_font := BattleHUD.get_display_font()
	_last_drawn_stat_pills.clear()
	_player_stat_strip_bottom_y = 24.5
	_enemy_stat_strip_bottom_y = 24.5
	# FULL-BLEED BROADCAST PB RANKED HUD — Corner Broadcast Headers with Circular Portraits,
	# HP %, Type Pills, Pokéball Party Icons, PB Ranked Stat-Change Chips, Angled Move Banners,
	# Sideline Trainer Callouts, and Bold Outlined Floating Combat Text!
	if is_instance_valid(triple_boss_controller) and triple_boss_controller.is_active():
		# The classic command window covers the bottom third of the screen.
		if player_battler != null:
			var classic := is_turn_based_mode()
			_draw_battler_bar_on(c, hd_font, player_battler, _player_hp_trail, 3.0, 47.0 if classic else 153.0)
			_draw_pbranked_stat_strip_on(c, hd_font, player_battler, 16.0, 70.5 if classic else 151.6, 140.0, false, false, not classic, "player")
	elif is_instance_valid(pb_engine) and pb_engine.is_story_trio_boss():
		if player_battler != null:
			_draw_battler_bar_on(c, hd_font, player_battler, _player_hp_trail, 3.0, 2.5)
			var p_sh := _draw_pbranked_stat_strip_on(c, hd_font, player_battler, 16.0, 25.4, 140.0, false, false, false, "player")
			_player_stat_strip_bottom_y = 25.4 + p_sh if p_sh > 0.0 else 24.5
		_draw_story_trio_boss_triad_bar_on(c, hd_font, 228.0, 2.5)
		var locked_ef := pb_engine.get_targeted_enemy_fighter()
		var trio_stat_b: ArenaBattler = locked_ef.battler if (is_instance_valid(locked_ef) and is_instance_valid(locked_ef.battler)) else enemy_battler
		if is_instance_valid(trio_stat_b):
			var e_sh := _draw_pbranked_stat_strip_on(c, hd_font, trio_stat_b, 228.0, 42.0, 153.0, true, true, false, "enemy")
			_enemy_stat_strip_bottom_y = 42.0 + e_sh if e_sh > 0.0 else 41.0
		else:
			_enemy_stat_strip_bottom_y = 41.0
		_draw_trio_boss_body_lock_reticle_on(c, hd_font)
	elif is_instance_valid(pb_engine) and pb_engine.is_doubles():
		var py_cur := 2.5
		for si in range(mini(2, pb_engine.player_fighters.size())):
			var pf := pb_engine.player_fighters[si]
			if is_instance_valid(pf) and is_instance_valid(pf.battler):
				_draw_compact_doubles_bar_on(c, hd_font, pf.battler, pf.hp_trail, 3.0, py_cur, true, si == pb_engine.focused_player_slot, si)
				var sh := _draw_pbranked_stat_strip_on(c, hd_font, pf.battler, 20.0, py_cur + 17.4, 136.0, false, true, false, "doubles_player_%d" % si)
				py_cur += 18.0 + (sh + 1.2 if sh > 0.0 else 0.0)
		_player_stat_strip_bottom_y = py_cur
		var ey_cur := 2.5
		for si in range(mini(2, pb_engine.enemy_fighters.size())):
			var ef := pb_engine.enemy_fighters[si]
			if is_instance_valid(ef) and is_instance_valid(ef.battler):
				_draw_compact_doubles_bar_on(c, hd_font, ef.battler, ef.hp_trail, 228.0, ey_cur, false, si == pb_engine.targeted_enemy_slot, si)
				var esh := _draw_pbranked_stat_strip_on(c, hd_font, ef.battler, 228.0, ey_cur + 17.4, 136.0, true, true, false, "doubles_enemy_%d" % si)
				ey_cur += 18.0 + (esh + 1.2 if esh > 0.0 else 0.0)
		_enemy_stat_strip_bottom_y = ey_cur
	else:
		if player_battler != null:
			_draw_battler_bar_on(c, hd_font, player_battler, _player_hp_trail, 3.0, 2.5)
			var p_sh := _draw_pbranked_stat_strip_on(c, hd_font, player_battler, 16.0, 25.4, 140.0, false, false, false, "player")
			_player_stat_strip_bottom_y = 25.4 + p_sh if p_sh > 0.0 else 24.5
		if enemy_battler != null:
			_draw_battler_bar_on(c, hd_font, enemy_battler, _enemy_hp_trail, 228.0, 2.5)
			var e_sh := _draw_pbranked_stat_strip_on(c, hd_font, enemy_battler, 228.0, 25.4, 140.0, true, false, false, "enemy")
			_enemy_stat_strip_bottom_y = 25.4 + e_sh if e_sh > 0.0 else 24.5
	# Subtle hammered-bronze yoke rails symmetrically bridging x=156..159 and x=225..228 into Center Medallion (x=159..225)!
	if not (is_instance_valid(triple_boss_controller) and triple_boss_controller.is_active()):
		var bridge_y := 11.0
		c.draw_rect(Rect2(155.5, bridge_y - 2.0, 4.5, 5.0), Color("#1A1B20"))
		c.draw_rect(Rect2(224.0, bridge_y - 2.0, 4.5, 5.0), Color("#1A1B20"))
		c.draw_line(Vector2(155.5, bridge_y - 2.0), Vector2(160.0, bridge_y - 2.0), Color("#8C6239"), 1.0)
		c.draw_line(Vector2(155.5, bridge_y + 3.0), Vector2(160.0, bridge_y + 3.0), Color("#5A4027"), 1.0)
		c.draw_line(Vector2(224.0, bridge_y - 2.0), Vector2(228.5, bridge_y - 2.0), Color("#8C6239"), 1.0)
		c.draw_line(Vector2(224.0, bridge_y + 3.0), Vector2(228.5, bridge_y + 3.0), Color("#5A4027"), 1.0)

	# 1b. PB Ranked Player Defense Tempo Micro-Strip (Dodge Charge Pips + Live Guard Strain Gauge)
	if not _battle_over and is_instance_valid(pb_engine):
		_draw_player_defense_tempo_strip_on(c, hd_font)
	if is_instance_valid(battle_hud):
		if is_instance_valid(_switch_pause_banner) and _switch_pause_banner.visible:
			var switch_host := _switch_pause_banner.get_parent() as CenterContainer
			var desired_top := maxf(62.0, get_toast_global_rect().end.y + 1.0)
			switch_host.position.y = desired_top
		_player_stat_strip_bottom_y = battle_hud.place_hazard_badges(true, _player_stat_strip_bottom_y)
		_enemy_stat_strip_bottom_y = battle_hud.place_hazard_badges(false, _enemy_stat_strip_bottom_y)
		_player_stat_strip_bottom_y = battle_hud.place_side_mode_banner(_player_stat_strip_bottom_y)
	_sync_top_right_util_bar_y()

	# 2. Sleek Angled Move Banners sliding cleanly beneath each side's Top Broadcast Header!
	_draw_move_banners_on(c, hd_font)

	# 3. Sideline Pixel-Art Trainer Speech Callouts ("Ember!")
	_draw_trainer_callouts_on(c, hd_font)

	# 4. Bold Pixel-Outlined Floating Combat Numbers, Angled Effectiveness Callouts, K.O.! Stamps & Speedlines
	_draw_pb_kinetic_overlays_on(c, hd_font)

	# 5. Authentic Anomaly Variant Intro Overlays (Aura Reader Visor Alert for ECLIPSE, Temporal Ripple for PRIMAL_RIFT)
	_draw_anomaly_intro_overlays_on(c, hd_font)

	# 6. Roaming Legendary Pulsing Nearest-Neighbor Escape Telegraph Ring
	if is_roamer_battle and roamer_escape_telegraph_active and is_instance_valid(enemy_battler):
		_draw_roamer_escape_telegraph_ring_on(c, hd_font)


func _draw_text_shadow(canvas: CanvasItem, font: Font, pos: Vector2, text: String, align: HorizontalAlignment, width: float, size: int, color: Color) -> void:
	var snapped := pos.round()
	canvas.draw_string(font, snapped + Vector2(0.5, 0.5), text, align, width, size, Color(0.02, 0.03, 0.06, 0.65 * color.a))
	canvas.draw_string(font, snapped, text, align, width, size, color)


func _draw_player_defense_tempo_strip_on(canvas: CanvasItem, font: Font) -> void:
	## Crisp carved-basalt Defense Tempo Strip tucked cleanly under the player's top-left HP plate:
	## Displays Dodge Charge pips (DDG 1/2) & live Guard Strain bar (amber -> orange -> crimson)!
	if is_turn_based_mode():
		return
	if not is_instance_valid(pb_engine):
		return
	var pf := pb_engine.get_focused_player_fighter()
	if not is_instance_valid(pf) or not pf.is_alive():
		return
	var is_triple := is_instance_valid(triple_boss_controller) and triple_boss_controller.is_active()
	if is_triple:
		return
	var strip_x := 17.0
	var strip_y := maxf(28.5, _player_stat_strip_bottom_y + 2.5)
	var strip_w := 108.0
	var strip_h := 10.5
	# Carved dark basalt tray with subtle aged-bronze border + corner rivets
	canvas.draw_rect(Rect2(strip_x, strip_y, strip_w, strip_h), Color(0.08, 0.09, 0.12, 0.92))
	canvas.draw_rect(Rect2(strip_x, strip_y, strip_w, strip_h), Color(0.549, 0.384, 0.224, 0.88), false, 0.8)
	canvas.draw_rect(Rect2(strip_x + 1.0, strip_y + 1.0, 1.1, 1.1), Color("#F4A236"))
	canvas.draw_rect(Rect2(strip_x + strip_w - 2.1, strip_y + 1.0, 1.1, 1.1), Color("#F4A236"))

	# Left half: DDG + 2 crisp cyan/slate charge diamonds
	var fatigued := pf.dodge_fatigue_timer > 0.0
	_draw_text_shadow(canvas, font, Vector2(strip_x + 3.0, strip_y + 7.5), "DDG", HORIZONTAL_ALIGNMENT_LEFT, 18.0, 5, Color("#9EAEC4") if fatigued else Color("#7EE8FF"))
	for ci in range(PBRankedArenaEngine.DODGE_MAX_CHARGES):
		var cx := strip_x + 21.0 + float(ci) * 6.5
		var cy := strip_y + 5.2
		var filled := ci < pf.dodge_charges
		var pcol := (Color("#7E8DA3") if fatigued else Color("#4CE6FF")) if filled else Color("#202632")
		var pts := PackedVector2Array([
			Vector2(cx, cy - 2.4),
			Vector2(cx + 2.4, cy),
			Vector2(cx, cy + 2.4),
			Vector2(cx - 2.4, cy),
		])
		canvas.draw_colored_polygon(pts, pcol)
		canvas.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color("#0A0C12"), 0.7)

	# Divider
	canvas.draw_line(Vector2(strip_x + 34.5, strip_y + 1.5), Vector2(strip_x + 34.5, strip_y + strip_h - 1.5), Color(0.549, 0.384, 0.224, 0.55), 0.7)

	# Right half: GRD STRAIN meter
	var strain_ratio := clampf(pf.guard_strain / PBRankedArenaEngine.GUARD_STRAIN_MAX, 0.0, 1.0)
	var grd_col := Color("#F4A236").lerp(Color("#FF3028"), strain_ratio) if strain_ratio > 0.02 else Color("#C8B89A")
	_draw_text_shadow(canvas, font, Vector2(strip_x + 37.5, strip_y + 7.5), "GRD", HORIZONTAL_ALIGNMENT_LEFT, 18.0, 5, grd_col)
	var bar_x := strip_x + 54.0
	var bar_y := strip_y + 3.0
	var bar_w := 50.0
	var bar_h := 4.4
	canvas.draw_rect(Rect2(bar_x, bar_y, bar_w, bar_h), Color(0.04, 0.05, 0.07, 0.96))
	if strain_ratio > 0.01:
		var fill_c := Color("#F4A236").lerp(Color("#FF3428"), strain_ratio)
		canvas.draw_rect(Rect2(bar_x, bar_y, bar_w * strain_ratio, bar_h), fill_c)
		canvas.draw_rect(Rect2(bar_x, bar_y, bar_w * strain_ratio, 1.2), fill_c.lightened(0.32))
	canvas.draw_rect(Rect2(bar_x, bar_y, bar_w, bar_h), Color(0.62, 0.46, 0.28, 0.72), false, 0.7)
	# Advance stat strip bottom so angled move banner slides cleanly below the Defense Strip (zero overlap!)
	_player_stat_strip_bottom_y = strip_y + strip_h + 1.2


func _draw_beveled_plate(canvas: CanvasItem, rect: Rect2, is_left_side: bool, bg: Color, border: Color, accent_edge: Color) -> void:
	## Layered Carved-Basalt & Hammered-Bronze Beveled Plate matching the Kindle Map regional motif:
	## outer carved stone silhouette, upper/lower masonry tone split, inner recessed lip, bronze corner reliefs!
	var bev := 4.5
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y
	var pts: PackedVector2Array
	if is_left_side:
		# Left plate: chamfered outer corners + angled inner bottom-right bevel meeting center medallion
		pts = PackedVector2Array([
			Vector2(x0 + 2.0, y0),
			Vector2(x1 - 1.5, y0),
			Vector2(x1, y0 + 1.5),
			Vector2(x1, y1 - bev),
			Vector2(x1 - bev, y1),
			Vector2(x0 + 1.5, y1),
			Vector2(x0, y1 - 1.5),
			Vector2(x0, y0 + 2.0),
		])
	else:
		# Right plate: mirrored angled inner bottom-left bevel meeting center medallion
		pts = PackedVector2Array([
			Vector2(x0 + 1.5, y0),
			Vector2(x1 - 2.0, y0),
			Vector2(x1, y0 + 2.0),
			Vector2(x1, y1 - 1.5),
			Vector2(x1 - 1.5, y1),
			Vector2(x0 + bev, y1),
			Vector2(x0, y1 - bev),
			Vector2(x0, y0 + 1.5),
		])
	# Deep grounded drop shadow behind basalt stonework
	var sh_pts := PackedVector2Array()
	for p in pts:
		sh_pts.append(p + Vector2(0.0, 1.6))
	canvas.draw_colored_polygon(sh_pts, Color(0.0, 0.0, 0.0, 0.50))
	# Main carved basalt fill
	canvas.draw_colored_polygon(pts, bg)
	# Subtle upper masonry face band + diagonal carved basalt chisel grain lines
	var split_y := y0 + rect.size.y * 0.44
	canvas.draw_rect(Rect2(x0 + 2.0, y0 + 1.2, maxf(2.0, rect.size.x - 4.0), maxf(1.0, split_y - y0 - 1.2)), Color(1.0, 0.94, 0.80, 0.05))
	var grain_x := x0 + 18.0
	while grain_x < x1 - 14.0:
		canvas.draw_line(Vector2(grain_x, y0 + 2.2), Vector2(grain_x + 5.0, y1 - 2.2), Color(1.0, 0.92, 0.76, 0.028), 0.7)
		grain_x += 18.0
	# Subtle ornate corner filigree brackets on the inner chamfered shoulder
	if is_left_side:
		canvas.draw_line(Vector2(x1 - 7.5, y0 + 1.8), Vector2(x1 - 2.0, y0 + 1.8), Color(1.0, 0.88, 0.56, 0.45), 0.8)
		canvas.draw_line(Vector2(x1 - 2.0, y0 + 1.8), Vector2(x1 - 2.0, y0 + 6.5), Color(1.0, 0.88, 0.56, 0.45), 0.8)
	else:
		canvas.draw_line(Vector2(x0 + 2.0, y0 + 1.8), Vector2(x0 + 7.5, y0 + 1.8), Color(1.0, 0.88, 0.56, 0.45), 0.8)
		canvas.draw_line(Vector2(x0 + 2.0, y0 + 1.8), Vector2(x0 + 2.0, y0 + 6.5), Color(1.0, 0.88, 0.56, 0.45), 0.8)
	# Inner carved stone top bevel highlight & dark lower undercut
	canvas.draw_line(Vector2(x0 + 3.0, y0 + 1.1), Vector2(x1 - 3.0, y0 + 1.1), Color(1.0, 0.90, 0.66, 0.18), 1.0)
	canvas.draw_line(Vector2(x0 + (3.0 if is_left_side else bev + 1.0), y1 - 1.1), Vector2(x1 - (bev + 1.0 if is_left_side else 3.0), y1 - 1.1), Color(0.02, 0.02, 0.04, 0.56), 1.0)
	# Subtle vertical carved edge relief on inner shoulder toward medallion
	if is_left_side:
		canvas.draw_rect(Rect2(x0 + 1.0, y0 + 2.5, 1.8, maxf(2.0, rect.size.y - 5.0)), accent_edge)
		canvas.draw_line(Vector2(x1 - 2.0, y0 + 2.5), Vector2(x1 - 2.0, y1 - bev - 1.0), Color(border.r, border.g, border.b, 0.28), 0.8)
	else:
		canvas.draw_rect(Rect2(x1 - 2.8, y0 + 2.5, 1.8, maxf(2.0, rect.size.y - 5.0)), accent_edge)
		canvas.draw_line(Vector2(x0 + 2.0, y0 + 2.5), Vector2(x0 + 2.0, y1 - bev - 1.0), Color(border.r, border.g, border.b, 0.28), 0.8)
	# Crisp outer aged-bronze double border (outer #8C6239 rim + subtle inset inner bronze bevel!)
	var closed := PackedVector2Array(pts)
	closed.append(pts[0])
	canvas.draw_polyline(closed, border, 1.15, true)
	var inner_rect := Rect2(x0 + 1.8, y0 + 1.8, maxf(2.0, rect.size.x - 3.6), maxf(2.0, rect.size.y - 3.6))
	canvas.draw_rect(inner_rect, Color(border.r, border.g, border.b, 0.36), false, 0.7)
	# Subtle amber-bronze corner rivets on ALL beveled basalt plates (1v1, 2v2, and 1v3!)
	var rivet_col := Color("#F4A236")
	var rivet_lo := Color("#B8894F")
	if is_left_side:
		canvas.draw_line(Vector2(x1 - 5.5, y0 + 0.5), Vector2(x1 - 1.5, y0 + 0.5), rivet_col, 1.2)
		canvas.draw_rect(Rect2(x1 - 3.2, y0 + 1.8, 1.4, 1.4), rivet_col)
		canvas.draw_rect(Rect2(x1 - bev - 2.4, y1 - 3.0, 1.4, 1.4), rivet_lo)
		canvas.draw_rect(Rect2(x0 + 2.2, y0 + 1.8, 1.3, 1.3), rivet_lo)
		canvas.draw_rect(Rect2(x0 + 2.2, y1 - 3.0, 1.3, 1.3), rivet_lo)
	else:
		canvas.draw_line(Vector2(x0 + 1.5, y0 + 0.5), Vector2(x0 + 5.5, y0 + 0.5), rivet_col, 1.2)
		canvas.draw_rect(Rect2(x0 + 1.8, y0 + 1.8, 1.4, 1.4), rivet_col)
		canvas.draw_rect(Rect2(x0 + bev + 1.0, y1 - 3.0, 1.4, 1.4), rivet_lo)
		canvas.draw_rect(Rect2(x1 - 3.5, y0 + 1.8, 1.3, 1.3), rivet_lo)
		canvas.draw_rect(Rect2(x1 - 3.5, y1 - 3.0, 1.3, 1.3), rivet_lo)


func _draw_segmented_hp_bar(canvas: CanvasItem, bar_x: float, bar_y: float, bar_w: float, bar_h: float, ratio: float, trail_r: float, fill_col: Color, boss_segments: int = 1) -> void:
	# Recessed dark basalt stone trough with crisp top inset shadow
	canvas.draw_rect(Rect2(bar_x, bar_y, bar_w, bar_h), Color(0.055, 0.068, 0.098, 0.98))
	canvas.draw_line(Vector2(bar_x, bar_y + 0.5), Vector2(bar_x + bar_w, bar_y + 0.5), Color(0.0, 0.0, 0.0, 0.65), 1.0)
	# Smooth white/gold trailing damage ghost bar draining smoothly behind the active HP fill!
	if trail_r > ratio + 0.004:
		var tw := bar_w * clampf(trail_r, 0.0, 1.0)
		canvas.draw_rect(Rect2(bar_x, bar_y + 0.5, tw, maxf(1.0, bar_h - 1.0)), Color(0.98, 0.86, 0.48, 0.92))
		canvas.draw_rect(Rect2(bar_x, bar_y + 0.5, tw, maxf(1.0, bar_h * 0.34)), Color(1.0, 0.98, 0.90, 0.95))
	if ratio > 0.005:
		var fw := bar_w * ratio
		canvas.draw_rect(Rect2(bar_x, bar_y + 0.4, fw, maxf(1.0, bar_h - 0.8)), fill_col)
		# Crisp upper glass/metallic sheen highlight + subtle bottom bevel shade
		canvas.draw_rect(Rect2(bar_x, bar_y + 0.4, fw, maxf(1.0, bar_h * 0.36)), fill_col.lightened(0.34))
		canvas.draw_rect(Rect2(bar_x, bar_y + bar_h - 1.1, fw, 0.8), fill_col.darkened(0.24))
		# Subtle luminous leading edge cap at HP boundary
		if ratio < 0.992 and fw > 2.0:
			canvas.draw_line(Vector2(bar_x + fw - 0.5, bar_y + 0.5), Vector2(bar_x + fw - 0.5, bar_y + bar_h - 0.5), Color(1.0, 0.98, 0.86, 0.72), 0.8)
	# Crisp segmented tick dividers (5 major ticks + fine 10-step minor notches + low-HP crimson warning pulse!)
	if ratio > 0.005 and ratio <= 0.22:
		var lp := 0.35 + 0.65 * (0.5 + 0.5 * sin(_anim_time * 9.0))
		canvas.draw_rect(Rect2(bar_x - 0.6, bar_y - 0.6, bar_w + 1.2, bar_h + 1.2), Color(1.0, 0.24, 0.20, 0.42 * lp), false, 1.0)
	var ticks: int = boss_segments if boss_segments > 1 else 5
	var tick_col := Color(0.03, 0.04, 0.06, 0.94 if boss_segments > 1 else 0.52)
	var tick_w := 1.2 if boss_segments > 1 else 0.8
	for ti in range(1, ticks):
		var tx: float = bar_x + (bar_w * float(ti) / float(ticks))
		canvas.draw_line(Vector2(tx, bar_y), Vector2(tx, bar_y + bar_h), tick_col, tick_w)
	if boss_segments <= 1 and bar_w >= 60.0:
		for mi in range(1, 10, 2):
			var mx: float = bar_x + (bar_w * float(mi) / 10.0)
			canvas.draw_line(Vector2(mx, bar_y + bar_h - 1.6), Vector2(mx, bar_y + bar_h), Color(0.03, 0.04, 0.06, 0.34), 0.6)
	# Carved bronze micro-bezel around HP trough + corner end-caps
	canvas.draw_rect(Rect2(bar_x, bar_y, bar_w, bar_h), Color(0.74, 0.58, 0.34, 0.72), false, 0.75)
	canvas.draw_rect(Rect2(bar_x - 0.5, bar_y - 0.5, 1.3, 1.3), Color("#F4A236"))
	canvas.draw_rect(Rect2(bar_x + bar_w - 0.8, bar_y - 0.5, 1.3, 1.3), Color("#F4A236"))
	canvas.draw_line(Vector2(bar_x, bar_y + bar_h + 0.4), Vector2(bar_x + bar_w, bar_y + bar_h + 0.4), Color(0.95, 0.82, 0.52, 0.22), 0.6)


func _draw_rounded_glass_card(canvas: CanvasItem, rect: Rect2, radius: int, bg: Color, border: Color, border_w: int = 1) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.36)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(0.0, 1.0)
	sb.draw(canvas.get_canvas_item(), rect)


func _draw_battler_bar(font: Font, b: ArenaBattler, trail_hp: float, x: float, y: float) -> void:
	_draw_battler_bar_on(self, font, b, trail_hp, x, y)


func _resolve_cutscene_roar_portrait(b: ArenaBattler, eff_form_k: String) -> Dictionary:
	## Reuses curated cutscene close-up roar portraits (e.g. groudon_portrait_roar_shiny.png)
	## when available so BattleArena's circular portrait medallion matches the Boss Intro portrait!
	if b == null or b.is_triple_fused:
		return {}
	var cands: Array[String] = []
	var f_clean := eff_form_k.strip_edges().to_lower()
	var s_clean := b.species_id.strip_edges().to_lower()
	if not f_clean.is_empty():
		cands.append(f_clean)
	if not s_clean.is_empty() and not cands.has(s_clean):
		cands.append(s_clean)
	if b.is_shiny:
		for sp in cands:
			var sh_p := "res://assets/sprites/legendaries/%s_portrait_roar_shiny.png" % sp
			if ResourceLoader.exists(sh_p):
				var t := ResourceLoader.load(sh_p) as Texture2D
				if t != null:
					return { "texture": t, "needs_shiny_tint": false, "path": sh_p }
	for sp in cands:
		var base_p := "res://assets/sprites/legendaries/%s_portrait_roar.png" % sp
		if ResourceLoader.exists(base_p):
			var t := ResourceLoader.load(base_p) as Texture2D
			if t != null:
				return { "texture": t, "needs_shiny_tint": b.is_shiny, "path": base_p }
	return {}


func _get_circular_portrait_texture(b: ArenaBattler, flip_h: bool = false) -> ImageTexture:
	## Builds & caches a crisp 48x48 nearest-neighbor circular-masked pixel-art portrait for
	## the Top Broadcast Header medallions. Reuses dedicated cutscene head-crop roar portraits
	## (e.g., Groudon / Kyurem) and applies tighter centered head-crops on large bosses.
	if b == null:
		return null
	var src_dict: Dictionary = {}
	if b.is_player and b.party_index >= 0 and b.party_index < GameState.party.size():
		src_dict = GameState.party[b.party_index]
	elif not b.is_player:
		var e_slot_i := enemy_battlers.find(b)
		if e_slot_i >= 0 and e_slot_i < _enemy_slot_dicts.size() and not _enemy_slot_dicts[e_slot_i].is_empty():
			src_dict = _enemy_slot_dicts[e_slot_i]
		else:
			src_dict = _active_enemy_dict
	var eff_form_k := b.current_form_id if not b.current_form_id.is_empty() else str(src_dict.get("current_form_id", ""))
	var cache_key := "%s_%s_%s_%s_%s_%s_%s_%s_%s_%s_%s" % [
		b.species_id, eff_form_k, str(b.is_shiny),
		str(src_dict.get("is_fused", false)),
		str(src_dict.get("head_species_id", src_dict.get("head_id", ""))),
		str(src_dict.get("body_species_id", src_dict.get("body_id", ""))),
		str(src_dict.get("fusion_sprite_variant", "")),
		str(SpriteRegistry.get_creature_alt_index(src_dict)),
		str(b.is_triple_fused), "P" if b.is_player else "E", "F" if flip_h else "N"
	]
	if _circular_portrait_cache.has(cache_key):
		return _circular_portrait_cache[cache_key] as ImageTexture

	var is_fused_mon := bool(src_dict.get("is_fused", false)) or b.is_triple_fused
	var roar_info: Dictionary = {} if is_fused_mon else _resolve_cutscene_roar_portrait(b, eff_form_k)
	var using_roar_portrait := not roar_info.is_empty()
	var src_tex: Texture2D = roar_info.get("texture", null) as Texture2D if using_roar_portrait else null
	if src_tex == null:
		src_tex = _resolve_battler_texture(b, src_dict)
	var b_fallback_sp := eff_form_k if not eff_form_k.is_empty() else b.species_id
	if src_tex == null:
		src_tex = FusionSpriteBuilder._resolve_base_texture(b_fallback_sp)
	if src_tex == null:
		src_tex = BW2SpriteAtlas.get_species_texture(b_fallback_sp)
	if src_tex == null:
		return null
	var src_img := src_tex.get_image()
	if src_img == null or src_img.is_empty():
		return null
	if src_img.is_compressed():
		src_img.decompress()
	src_img.convert(Image.FORMAT_RGBA8)
	if using_roar_portrait:
		if bool(roar_info.get("needs_shiny_tint", false)):
			src_img = ShinyVisuals.apply_palette_to_image(src_img, b.species_id)
	elif b.is_shiny:
		if is_fused_mon:
			var f_sh_key := "%s_%s" % [str(src_dict.get("head_species_id", b.species_id)), str(src_dict.get("body_species_id", ""))]
			src_img = ShinyVisuals.apply_palette_to_image(src_img, f_sh_key)
		elif ShinyVisuals.load_dedicated_shiny_texture(b_fallback_sp) == null:
			src_img = ShinyVisuals.apply_palette_to_image(src_img, b_fallback_sp)

	var sw := src_img.get_width()
	var sh := src_img.get_height()
	var out_sz := 48
	var out_img := Image.create(out_sz, out_sz, false, Image.FORMAT_RGBA8)
	out_img.fill(Color(0, 0, 0, 0))
	var c_rad := float(out_sz) * 0.49
	var c_mid := float(out_sz - 1) * 0.5

	if using_roar_portrait:
		# Dedicated cutscene close-up portrait (already head-framed square): tight centered circular face mask!
		var crop_sz := minf(float(sw), float(sh)) * 0.90
		var cx := float(sw) * 0.52
		var cy := float(sh) * 0.49
		var x0 := clampf(cx - crop_sz * 0.5, 0.0, maxf(0.0, float(sw) - crop_sz))
		var y0 := clampf(cy - crop_sz * 0.5, 0.0, maxf(0.0, float(sh) - crop_sz))
		for oy in range(out_sz):
			for ox in range(out_sz):
				var dx := float(ox) - c_mid
				var dy := float(oy) - c_mid
				if dx * dx + dy * dy > c_rad * c_rad:
					continue
				var sx := clampi(int(floor(x0 + (float(ox) / float(out_sz)) * crop_sz)), 0, sw - 1)
				var sy := clampi(int(floor(y0 + (float(oy) / float(out_sz)) * crop_sz)), 0, sh - 1)
				var px_col := src_img.get_pixel(sx, sy)
				if px_col.a > 0.10:
					out_img.set_pixel(ox, oy, px_col)
	else:
		# Zoomed, circularly-masked portrait framing centered on creature's head/face (tighter for large bosses!)
		var min_x := sw
		var max_x := -1
		var min_y := sh
		var max_y := -1
		var sum_x := 0.0
		var sum_y := 0.0
		var px_cnt := 0
		for py in range(sh):
			for px in range(sw):
				if src_img.get_pixel(px, py).a > 0.25:
					if px < min_x: min_x = px
					if px > max_x: max_x = px
					if py < min_y: min_y = py
					if py > max_y: max_y = py
					sum_x += float(px)
					sum_y += float(py)
					px_cnt += 1
		if max_x >= min_x and max_y >= min_y and px_cnt > 0:
			var bw := float(max_x - min_x + 1)
			var bh := float(max_y - min_y + 1)
			var mass_cx := sum_x / float(px_cnt)
			var mass_cy := sum_y / float(px_cnt)
			var crop_sz: float
			var cx: float
			var cy: float
			var is_large_boss_crop: bool = (not b.is_player) and (b.is_alpha or b.is_triple_fused or b.level >= 65)
			if is_large_boss_crop:
				# Tight upper-body/head face crop for large bosses so their head fills the top-right medallion cleanly!
				var head_cutoff_y := min_y + int(ceil(bh * 0.50))
				var h_sum_x := 0.0
				var h_sum_y := 0.0
				var h_cnt := 0
				for py in range(min_y, mini(sh, head_cutoff_y + 1)):
					for px in range(min_x, max_x + 1):
						if src_img.get_pixel(px, py).a > 0.25:
							h_sum_x += float(px)
							h_sum_y += float(py)
							h_cnt += 1
				var head_cx := (h_sum_x / float(h_cnt)) if h_cnt > 0 else mass_cx
				var head_cy := (h_sum_y / float(h_cnt)) if h_cnt > 0 else (float(min_y) + bh * 0.28)
				crop_sz = maxf(20.0, minf(bw, bh) * 0.64)
				cx = lerpf(head_cx, mass_cx, 0.22)
				cy = lerpf(float(min_y) + bh * 0.26, head_cy, 0.55)
			else:
				# Balanced portrait zoom for regular/compact creatures (e.g. Kindlony)
				crop_sz = maxf(16.0, lerpf(minf(bw, bh), maxf(bw, bh), 0.36) * 1.02)
				cx = lerpf(float(min_x + max_x) * 0.5, mass_cx, 0.65)
				cy = lerpf(float(min_y) + bh * 0.44, mass_cy, 0.45)
			var x0 := cx - crop_sz * 0.5
			var y0 := cy - crop_sz * 0.5
			for oy in range(out_sz):
				for ox in range(out_sz):
					var dx := float(ox) - c_mid
					var dy := float(oy) - c_mid
					if dx * dx + dy * dy > c_rad * c_rad:
						continue
					var sx := int(floor(x0 + (float(ox) / float(out_sz)) * crop_sz))
					var sy := int(floor(y0 + (float(oy) / float(out_sz)) * crop_sz))
					if sx >= 0 and sx < sw and sy >= 0 and sy < sh:
						var px_col := src_img.get_pixel(sx, sy)
						if px_col.a > 0.25:
							out_img.set_pixel(ox, oy, px_col)
	if flip_h:
		out_img.flip_x()
	var out_tex := ImageTexture.create_from_image(out_img)
	_circular_portrait_cache[cache_key] = out_tex
	return out_tex


func _draw_circular_portrait_badge(canvas: CanvasItem, center: Vector2, radius: float, b: ArenaBattler, rim_col: Color, flip_h: bool = false) -> void:
	# Grounded drop shadow + outer carved basalt socket well
	canvas.draw_circle(center + Vector2(0.0, 1.3), radius + 1.1, Color(0.0, 0.0, 0.0, 0.52))
	canvas.draw_circle(center, radius + 0.8, Color("#111216"))
	# Recessed portrait tray well with warm stone-bronze inner halo
	var inner_disc_c := Color("#1A1B20")
	var sprite_mod := Color.WHITE
	if b != null and not b.anomaly_variant.is_empty():
		match b.anomaly_variant:
			AnomalyVariantDB.VARIANT_ECLIPSE:
				inner_disc_c = Color(0.16, 0.04, 0.24, 0.98)
				sprite_mod = Color(0.92, 0.44, 0.98, 1.0)
			AnomalyVariantDB.VARIANT_PRIMAL_RIFT:
				inner_disc_c = Color(0.14, 0.08, 0.10, 0.98)
				sprite_mod = Color(1.0, 0.72, 0.42, 1.0)
			AnomalyVariantDB.VARIANT_ARMORED:
				inner_disc_c = Color(0.14, 0.20, 0.28, 0.98)
				sprite_mod = Color(0.76, 0.88, 1.0, 1.0)
			AnomalyVariantDB.VARIANT_CRYSTAL:
				inner_disc_c = Color(0.08, 0.22, 0.30, 0.98)
				sprite_mod = Color(0.62, 0.96, 1.0, 1.0)
			AnomalyVariantDB.VARIANT_UNIQUE_MORPH:
				inner_disc_c = Color(0.20, 0.16, 0.08, 0.98)
				sprite_mod = Color(1.0, 0.94, 0.78, 1.0)
	canvas.draw_circle(center, radius - 1.2, inner_disc_c)
	# Soft inner amber/bronze ambient glow ring inside recessed tray
	canvas.draw_arc(center, radius - 2.0, 0.0, TAU, 28, Color(rim_col.r, rim_col.g, rim_col.b, 0.24), 1.4, true)
	var ptex := _get_circular_portrait_texture(b, flip_h)
	if ptex != null:
		var inner_r := radius - 1.0
		var dst := Rect2(center - Vector2(inner_r, inner_r), Vector2(inner_r * 2.0, inner_r * 2.0))
		canvas.draw_texture_rect(ptex, dst, false, sprite_mod)
	# Layered aged-bronze double bezel ring: dark outer socket + bronze/gold ring + top crescent sheen!
	var eff_rim := Color("#FFD652") if (b != null and b.is_shiny) else rim_col
	canvas.draw_arc(center, radius + 0.5, 0.0, TAU, 36, Color(0.04, 0.04, 0.06, 0.94), 0.9, true)
	canvas.draw_arc(center, radius - 0.1, 0.0, TAU, 36, eff_rim, 1.5, true)
	canvas.draw_arc(center, radius - 1.3, -PI * 0.85, -PI * 0.15, 16, Color(0.70, 0.97, 1.0, 0.65) if (b != null and b.is_shiny) else Color(1.0, 0.92, 0.68, 0.45), 0.8, true)
	# Subtle hammered-bronze cardinal stud rivets + diagonal compass micro-notches around portrait ring!
	var stud_r := 1.05 if radius >= 10.0 else 0.68
	var stud_c := ShinyVisuals.SHINY_CYAN_COLOR if (b != null and b.is_shiny) else (Color("#F4A236") if radius >= 10.0 else rim_col.lightened(0.28))
	for ang in [0.0, PI * 0.5, PI, PI * 1.5]:
		var sp := center + Vector2(cos(ang), sin(ang)) * (radius - 0.1)
		canvas.draw_circle(sp, stud_r + 0.35, Color("#24170B"))
		canvas.draw_circle(sp, stud_r, stud_c)
		canvas.draw_circle(sp + Vector2(-0.25, -0.25), stud_r * 0.42, Color("#FFF8D4"))
	if radius >= 10.0:
		for d_ang in [PI * 0.25, PI * 0.75, PI * 1.25, PI * 1.75]:
			var p0 := center + Vector2(cos(d_ang), sin(d_ang)) * (radius - 1.1)
			var p1 := center + Vector2(cos(d_ang), sin(d_ang)) * (radius + 0.5)
			canvas.draw_line(p0, p1, Color("#D8A656"), 0.8)


var _stat_stage_snapshot_cache: Dictionary = {}
var _stat_stage_flash_timers: Dictionary = {}
var _last_drawn_stat_pills: Dictionary = {}
var _player_stat_strip_bottom_y: float = 24.5
var _enemy_stat_strip_bottom_y: float = 24.5


func get_last_drawn_stat_pills(slot_key: String = "player") -> Array:
	return _last_drawn_stat_pills.get(slot_key, []) as Array


func _sync_top_right_util_bar_y() -> void:
	if not is_instance_valid(_top_right_util_bar):
		return
	if is_instance_valid(triple_boss_controller) and triple_boss_controller.is_active():
		return
	var is_trio := is_instance_valid(pb_engine) and pb_engine.is_story_trio_boss()
	var is_dbl := is_instance_valid(pb_engine) and pb_engine.is_doubles()
	var base_top := 44.0 if is_trio else (42.0 if is_dbl else 29.0)
	var target_top := int(round(maxf(base_top, _enemy_stat_strip_bottom_y + 2.5)))
	if int(_top_right_util_bar.offset_top) != target_top:
		_top_right_util_bar.offset_top = target_top
		_top_right_util_bar.offset_bottom = target_top + 14
		if is_instance_valid(_settings_dropdown):
			_settings_dropdown.offset_top = target_top + 16
			_settings_dropdown.offset_bottom = target_top + 136
	if is_instance_valid(battle_hud) and battle_hud.has_method("set_side_toast_clearance_y"):
		var enemy_toast_y := float(target_top + 15)
		if target_top > int(base_top) and enemy_toast_y < 63.0:
			enemy_toast_y = 63.0
		battle_hud.set_side_toast_clearance_y(maxf(30.0, _player_stat_strip_bottom_y + 3.0), enemy_toast_y)


func _draw_stat_chip_arrow(canvas: CanvasItem, cx: float, cy: float, kind: String, is_up: bool, col: Color) -> void:
	## Draws a razor-sharp pixel-art directional chevron (▲ / ▼) or diamond (◆) for PB Ranked stat chips.
	if kind == "paradox" or kind == "beast" or kind == "crit":
		var d_pts := PackedVector2Array([
			Vector2(cx, cy - 2.1),
			Vector2(cx + 2.1, cy),
			Vector2(cx, cy + 2.1),
			Vector2(cx - 2.1, cy),
		])
		canvas.draw_colored_polygon(d_pts, col)
		return
	if is_up:
		var u_pts := PackedVector2Array([
			Vector2(cx, cy - 2.0),
			Vector2(cx + 2.3, cy + 1.5),
			Vector2(cx - 2.3, cy + 1.5),
		])
		canvas.draw_colored_polygon(u_pts, col)
	else:
		var dn_pts := PackedVector2Array([
			Vector2(cx - 2.3, cy - 1.5),
			Vector2(cx + 2.3, cy - 1.5),
			Vector2(cx, cy + 2.0),
		])
		canvas.draw_colored_polygon(dn_pts, col)


func _draw_pbranked_stat_strip_on(
	canvas: CanvasItem,
	font: Font,
	b: ArenaBattler,
	x: float,
	y: float,
	max_w: float,
	align_right: bool,
	compact: bool = false,
	grow_upward: bool = false,
	record_key: String = ""
) -> float:
	## Renders PB Ranked live stat-change pills cleanly below (or above) a Pokémon's HUD plate.
	## Wraps cleanly onto a second row so ALL active boosts/debuffs remain visible with zero truncation.
	if b == null or not is_instance_valid(b):
		return 0.0
	var mods := b.get_active_hud_stat_modifiers()
	var bid := b.get_instance_id()
	var prev_map: Dictionary = _stat_stage_snapshot_cache.get(bid, {}) as Dictionary
	var cur_map: Dictionary = {}
	for m in mods:
		var mid := str(m.get("id", ""))
		var mval := str(m.get("label", ""))
		cur_map[mid] = mval
		if str(prev_map.get(mid, "")) != mval:
			_stat_stage_flash_timers["%d:%s" % [bid, mid]] = 0.65
	_stat_stage_snapshot_cache[bid] = cur_map

	if mods.is_empty():
		if not record_key.is_empty():
			_last_drawn_stat_pills[record_key] = []
		return 0.0

	var fs: int = 4 if compact else 5
	var pill_h: float = 6.2 if compact else 7.6
	var gap_x: float = 1.6 if compact else 2.0
	var gap_y: float = 1.4 if compact else 1.8
	var arrow_w: float = 4.6 if compact else 5.8
	var pad_r: float = 2.4 if compact else 3.2

	# Pre-measure and pack into wrapped rows so right-aligned rows sit flush against the plate edge!
	var rows: Array[Array] = [[]]
	var row_widths: Array[float] = [0.0]
	for m in mods:
		var txt := str(m.get("compact", "")) if compact else str(m.get("label", ""))
		var sw := ceilf(font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		var pw := clampf(arrow_w + sw + pad_r + 1.5, 20.0 if compact else 25.5, max_w)
		var cur_row_idx := rows.size() - 1
		var cur_w := row_widths[cur_row_idx]
		var add_w := pw if cur_w <= 0.0 else (gap_x + pw)
		if cur_w > 0.0 and cur_w + add_w > max_w + 0.5:
			rows.append([])
			row_widths.append(0.0)
			cur_row_idx = rows.size() - 1
			add_w = pw
		rows[cur_row_idx].append({ "mod": m, "txt": txt, "w": pw })
		row_widths[cur_row_idx] += add_w

	var total_h := float(rows.size()) * pill_h + float(maxi(0, rows.size() - 1)) * gap_y
	var start_y := (y - total_h) if grow_upward else y
	var recorded: Array[String] = []

	for ri in range(rows.size()):
		var r_items: Array = rows[ri]
		var r_w: float = row_widths[ri]
		var ry := start_y + float(ri) * (pill_h + gap_y)
		var rx := (x + max_w - r_w) if align_right else x
		for item_v in r_items:
			var item: Dictionary = item_v as Dictionary
			var m: Dictionary = item["mod"] as Dictionary
			var txt: String = str(item["txt"])
			var pw: float = float(item["w"])
			var kind: String = str(m.get("kind", "stage"))
			var is_up: bool = bool(m.get("is_positive", true))
			var stg: int = int(m.get("stage", 0))
			var mid: String = str(m.get("id", ""))
			var flash_t: float = clampf(float(_stat_stage_flash_timers.get("%d:%s" % [bid, mid], 0.0)) / 0.65, 0.0, 1.0)

			var bg_c: Color
			var bd_c: Color
			var txt_c: Color
			var arr_c: Color
			if kind == "paradox" or kind == "crit":
				bg_c = Color(0.20, 0.14, 0.05, 0.96)
				bd_c = Color(1.0, 0.78, 0.28, 0.98)
				txt_c = Color(1.0, 0.96, 0.82)
				arr_c = Color(1.0, 0.84, 0.34)
			elif kind == "beast":
				bg_c = Color(0.18, 0.07, 0.24, 0.96)
				bd_c = Color(0.88, 0.42, 1.0, 0.98)
				txt_c = Color(0.98, 0.90, 1.0)
				arr_c = Color(0.92, 0.56, 1.0)
			elif kind == "timed_debuff":
				bg_c = Color(0.24, 0.10, 0.05, 0.96)
				bd_c = Color(1.0, 0.54, 0.24, 0.98)
				txt_c = Color(1.0, 0.92, 0.84)
				arr_c = Color(1.0, 0.60, 0.28)
			elif is_up and stg >= 4:
				bg_c = Color(0.14, 0.22, 0.06, 0.96)
				bd_c = Color(1.0, 0.86, 0.30, 0.98)
				txt_c = Color(1.0, 0.98, 0.84)
				arr_c = Color(1.0, 0.88, 0.34)
			elif is_up:
				bg_c = Color(0.05, 0.21, 0.15, 0.96)
				bd_c = Color(0.26, 0.94, 0.62, 0.98)
				txt_c = Color(0.92, 1.0, 0.96)
				arr_c = Color(0.32, 0.98, 0.68)
			else:
				bg_c = Color(0.25, 0.07, 0.09, 0.96)
				bd_c = Color(1.0, 0.36, 0.32, 0.98)
				txt_c = Color(1.0, 0.92, 0.92)
				arr_c = Color(1.0, 0.42, 0.36)

			if flash_t > 0.0:
				bg_c = bg_c.lightened(0.28 * flash_t)
				bd_c = bd_c.lerp(Color.WHITE, 0.65 * flash_t)

			var pill_rect := Rect2(rx, ry, pw, pill_h)
			# Crisp dark drop shadow + carved bevel box matching PB Ranked broadcast aesthetic
			canvas.draw_rect(Rect2(rx + 0.6, ry + 0.8, pw, pill_h), Color(0.02, 0.02, 0.04, 0.62), true)
			var chip_sb := StyleBoxFlat.new()
			chip_sb.bg_color = bg_c
			chip_sb.border_color = bd_c
			chip_sb.set_border_width_all(1)
			chip_sb.set_corner_radius_all(2)
			chip_sb.draw(canvas.get_canvas_item(), pill_rect)

			_draw_stat_chip_arrow(canvas, rx + (2.9 if compact else 3.4), ry + pill_h * 0.5, kind, is_up, arr_c)
			var text_x := rx + arrow_w + 0.4
			var text_y := ry + (pill_h - 1.2 if compact else pill_h - 1.5)
			_draw_text_shadow(canvas, font, Vector2(text_x, text_y), txt, HORIZONTAL_ALIGNMENT_LEFT, pw - arrow_w, fs, txt_c)
			recorded.append(txt)
			rx += pw + gap_x

	if not record_key.is_empty():
		_last_drawn_stat_pills[record_key] = recorded
	return total_h


func _draw_header_stat_stage_badges(canvas: CanvasItem, font: Font, b: ArenaBattler, x: float, y: float, max_w: float, align_right: bool) -> void:
	_draw_pbranked_stat_strip_on(canvas, font, b, x, y, max_w, align_right, true, false)


var _last_drawn_type_pills: Dictionary = { "player": [], "enemy": [] }
var _last_drawn_header_names: Dictionary = { "player": "", "enemy": "" }
var _last_header_name_fitting: Dictionary = { "player": true, "enemy": true }
var _aura_reader_timer: float = 0.0
var _aura_reader_max: float = 4.2
var _aura_reader_text: String = ""
var _aura_reader_variant: String = ""
var _aura_reader_species: String = ""
var _temporal_ripple_timer: float = 0.0
var _last_anomaly_intro_variant: String = ""
var _last_crystal_water_resist: bool = false


func get_active_aura_reader_state() -> Dictionary:
	return {
		"active": _aura_reader_timer > 0.0,
		"timer": _aura_reader_timer,
		"text": _aura_reader_text,
		"variant": _aura_reader_variant,
		"species": _aura_reader_species,
	}


func get_last_anomaly_intro_variant() -> String:
	return _last_anomaly_intro_variant


func get_last_crystal_water_resist_triggered() -> bool:
	return _last_crystal_water_resist


func _trigger_anomaly_battle_intro(b: ArenaBattler, is_player_side: bool) -> void:
	if not is_instance_valid(b):
		return
	var vk := AnomalyVariantDB.sanitize_variant(b.anomaly_variant)
	if vk.is_empty():
		return
	_last_anomaly_intro_variant = vk
	GameState.record_anomaly_encounter(b.species_id, vk, is_player_side, false, b.is_shiny)

	# Play dedicated Anomaly cry (drop-in or authentic Godot AudioEffect DSP chain)
	if AnomalyAudioManager != null:
		if not _ordered_trainer_entry():
			AnomalyAudioManager.play_anomaly_cry(b.species_id, vk)
		if not is_player_side and (bool(_battle_context.get("is_anomaly_boss", false)) or bool(_battle_context.get("is_legendary", false))):
			AnomalyAudioManager.play_anomaly_boss_bgm(vk)

	var target_xz := Vector2(-3.4, 0.0) if is_player_side else Vector2(3.4, 0.0)
	if is_instance_valid(pb_engine):
		var flist := pb_engine.player_fighters if is_player_side else pb_engine.enemy_fighters
		if not flist.is_empty() and is_instance_valid(flist[0]):
			target_xz = flist[0].arena_pos_xz

	match vk:
		AnomalyVariantDB.VARIANT_ECLIPSE:
			_aura_reader_variant = vk
			_aura_reader_species = b.display_name.replace("Wild ", "").strip_edges()
			_aura_reader_text = AnomalyVariantDB.get_aura_reader_alert(vk)
			_aura_reader_max = 4.6
			_aura_reader_timer = _aura_reader_max
			if is_instance_valid(_toast_panel):
				_toast_panel.visible = false
				_toast_timer = 0.0
			if AnomalyAudioManager != null:
				AnomalyAudioManager.play_anomaly_sfx("aura_reader_lock", vk)
			if is_instance_valid(hd2d_stage):
				hd2d_stage.spawn_impact_burst(target_xz, Color(0.74, 0.16, 0.96), 1.35, "Dark")
		AnomalyVariantDB.VARIANT_PRIMAL_RIFT:
			_temporal_ripple_timer = 1.65
			if AnomalyAudioManager != null:
				AnomalyAudioManager.play_anomaly_sfx("temporal_ripple", vk)
			if is_instance_valid(hd2d_stage):
				hd2d_stage.spawn_impact_burst(target_xz, Color(1.0, 0.56, 0.14), 1.40, "Dragon")
				hd2d_stage.stamp_battle_scar(target_xz, 1.35, Color(1.0, 0.56, 0.14), "scorch")
			if TrainerSettings == null or not TrainerSettings.calm_camera:
				trigger_hit_stop(0.16)
		AnomalyVariantDB.VARIANT_ARMORED:
			if AnomalyAudioManager != null:
				AnomalyAudioManager.play_anomaly_sfx("armor_clank", vk)
			if is_instance_valid(hd2d_stage):
				hd2d_stage.spawn_impact_burst(target_xz, Color(0.68, 0.88, 1.0), 1.15, "Steel")
		AnomalyVariantDB.VARIANT_CRYSTAL:
			if AnomalyAudioManager != null:
				AnomalyAudioManager.play_anomaly_sfx("crystal_chime", vk)
			if is_instance_valid(hd2d_stage):
				hd2d_stage.spawn_impact_burst(target_xz, Color(0.46, 0.96, 1.0), 1.25, "Ice")
		AnomalyVariantDB.VARIANT_UNIQUE_MORPH:
			if AnomalyAudioManager != null:
				AnomalyAudioManager.play_anomaly_sfx("morph_sparkle", vk)
			if is_instance_valid(hd2d_stage):
				hd2d_stage.spawn_impact_burst(target_xz, Color(1.0, 0.84, 0.34), 1.10, "Normal")


func _draw_anomaly_intro_overlays_on(canvas: CanvasItem, font: Font) -> void:
	# 1. Primal Rift Temporal Screen-Ripple Ring & Clock-Tick Arcs
	if _temporal_ripple_timer > 0.0:
		var prog := clampf(1.0 - (_temporal_ripple_timer / 1.65), 0.0, 1.0)
		var alpha := sin(prog * PI) * 0.78
		var center := Vector2(246.0, 118.0)
		var r1 := lerpf(16.0, 165.0, prog)
		var r2 := lerpf(8.0, 118.0, prog)
		canvas.draw_arc(center, r1, 0.0, TAU, 48, Color(1.0, 0.58, 0.14, alpha), 2.2, true)
		canvas.draw_arc(center, r2, -_anim_time * 3.0, -_anim_time * 3.0 + PI * 1.4, 36, Color(1.0, 0.86, 0.34, alpha * 0.9), 1.4, true)
		var banner_r := Rect2(86.0, 35.0, 212.0, 16.0)
		_draw_rounded_glass_card(canvas, banner_r, 4, Color(0.08, 0.05, 0.09, 0.88 * alpha), Color(1.0, 0.58, 0.16, alpha), 1)
		_draw_text_shadow(canvas, font, Vector2(banner_r.position.x, banner_r.position.y + 10.8), "◈ TEMPORAL DISTORTION — PRIMAL RIFT ANOMALY!", HORIZONTAL_ALIGNMENT_CENTER, banner_r.size.x, 5, Color(1.0, 0.88, 0.44, alpha))

	# 2. XD001 Aura Reader Visor Overlay (ECLIPSE Anomaly Alert + Paleodex Badge!)
	if _aura_reader_timer > 0.0 and not _aura_reader_text.is_empty():
		var fade_in := clampf((_aura_reader_max - _aura_reader_timer) / 0.20, 0.0, 1.0)
		var fade_out := clampf(_aura_reader_timer / 0.35, 0.0, 1.0)
		var a := minf(fade_in, fade_out)
		if a <= 0.02:
			return
		var visor := Rect2(62.0, 34.0, 260.0, 26.0)
		var scan_col := Color(0.24, 0.94, 1.0, 0.92 * a)
		var eclipse_col := Color(0.84, 0.24, 0.98, 0.96 * a)
		var crimson_col := Color(1.0, 0.26, 0.36, 0.96 * a)

		# Sleek dark-obsidian visor glass backing with dual-tone shadow/scanner trim
		_draw_rounded_glass_card(canvas, visor, 4, Color(0.05, 0.03, 0.10, 0.92 * a), eclipse_col, 1)
		# Animated subtle horizontal scanline sweep inside visor
		var scan_y := visor.position.y + 3.0 + fmod(_anim_time * 18.0, visor.size.y - 6.0)
		canvas.draw_line(Vector2(visor.position.x + 4.0, scan_y), Vector2(visor.end.x - 4.0, scan_y), Color(0.24, 0.94, 1.0, 0.20 * a), 1.0)

		# Crisp cyan Aura Reader corner targeting brackets
		var bl := 7.0
		canvas.draw_line(visor.position, visor.position + Vector2(bl, 0), scan_col, 1.4)
		canvas.draw_line(visor.position, visor.position + Vector2(0, bl), scan_col, 1.4)
		canvas.draw_line(Vector2(visor.end.x, visor.position.y), Vector2(visor.end.x - bl, visor.position.y), scan_col, 1.4)
		canvas.draw_line(Vector2(visor.end.x, visor.position.y), Vector2(visor.end.x, visor.position.y + bl), scan_col, 1.4)
		canvas.draw_line(Vector2(visor.position.x, visor.end.y), Vector2(visor.position.x + bl, visor.end.y), scan_col, 1.4)
		canvas.draw_line(Vector2(visor.position.x, visor.end.y), Vector2(visor.position.x, visor.end.y - bl), scan_col, 1.4)
		canvas.draw_line(visor.end, visor.end - Vector2(bl, 0), scan_col, 1.4)
		canvas.draw_line(visor.end, visor.end - Vector2(0, bl), scan_col, 1.4)

		# Header line: AURA READER ALERT + PALEODEX ANOMALY badge pill
		_draw_text_shadow(canvas, font, Vector2(visor.position.x + 8.0, visor.position.y + 9.2), "◉ AURA READER LOCKED  •  SHADOW RESONANCE DETECTED", HORIZONTAL_ALIGNMENT_LEFT, 180.0, 5, scan_col)
		var dex_pill := Rect2(visor.end.x - 74.0, visor.position.y + 3.0, 68.0, 8.0)
		var dp_sb := StyleBoxFlat.new()
		dp_sb.bg_color = Color(0.26, 0.08, 0.38, 0.96 * a)
		dp_sb.border_color = crimson_col
		dp_sb.set_border_width_all(1)
		dp_sb.set_corner_radius_all(2)
		dp_sb.draw(canvas.get_canvas_item(), dex_pill)
		canvas.draw_string(font, Vector2(dex_pill.position.x, dex_pill.position.y + 6.4), "☾ PALEODEX ANOMALY", HORIZONTAL_ALIGNMENT_CENTER, dex_pill.size.x, 4, Color(1.0, 0.90, 0.98, a))

		# Main canonical XD001 Aura Reader message
		_draw_text_shadow(canvas, font, Vector2(visor.position.x + 8.0, visor.position.y + 20.6), _aura_reader_text, HORIZONTAL_ALIGNMENT_LEFT, visor.size.x - 16.0, 6, Color(1.0, 0.94, 0.98, a))

		# Subtle targeting reticle brackets projected onto the Eclipse fighter in 3D space!
		if is_instance_valid(hd2d_stage) and is_instance_valid(pb_engine) and not pb_engine.enemy_fighters.is_empty():
			var ef0 := pb_engine.enemy_fighters[0]
			if is_instance_valid(ef0) and ef0.is_alive() and is_instance_valid(ef0.battler) and ef0.battler.anomaly_variant == AnomalyVariantDB.VARIANT_ECLIPSE:
				var scr := hd2d_stage.project_fighter_screen_pos(ef0.arena_pos_xz, 0.95)
				var rad := 20.0 + sin(_anim_time * 7.5) * 2.0
				canvas.draw_arc(scr, rad, 0.0, TAU, 32, Color(0.84, 0.22, 0.98, 0.62 * a), 1.1, true)
				canvas.draw_arc(scr, rad + 4.5, _anim_time * 2.2, _anim_time * 2.2 + PI * 0.6, 16, scan_col, 1.1, true)
				canvas.draw_arc(scr, rad + 4.5, _anim_time * 2.2 + PI, _anim_time * 2.2 + PI * 1.6, 16, crimson_col, 1.1, true)


static func format_hud_type_pill_text(raw_type: String) -> String:
	return raw_type.strip_edges().to_upper()


static func format_hud_battler_name(raw_name: String) -> String:
	## Drops the redundant "Wild " / "WILD " prefix on top HP bars since the center banner announces wild encounters.
	var s := raw_name.strip_edges()
	if s.to_lower().begins_with("wild "):
		s = s.substr(5).strip_edges()
	return s


func _pick_trainer_flavor_callout(is_player: bool) -> String:
	var side_i: int = 0 if is_player else 1
	var idx: int = maxi(0, (_trainer_callout_move_counts[side_i] / 3) - 1)
	if is_player:
		var tmpl := PLAYER_TRAINER_FLAVOR_CALLOUTS[idx % PLAYER_TRAINER_FLAVOR_CALLOUTS.size()]
		if tmpl.contains("%s"):
			var active_name := format_hud_battler_name(player_battler.display_name) if is_instance_valid(player_battler) else "Partner"
			return tmpl % active_name
		return tmpl
	return ENEMY_TRAINER_FLAVOR_CALLOUTS[idx % ENEMY_TRAINER_FLAVOR_CALLOUTS.size()]


func get_drawn_header_name(is_player_side: bool) -> String:
	return str(_last_drawn_header_names.get("player" if is_player_side else "enemy", ""))


func is_header_name_fitting(is_player_side: bool) -> bool:
	return bool(_last_header_name_fitting.get("player" if is_player_side else "enemy", true))


func get_drawn_type_pills(is_player_side: bool) -> Array[String]:
	var key := "player" if is_player_side else "enemy"
	var res: Array[String] = []
	for item in _last_drawn_type_pills.get(key, []):
		res.append(str(item))
	return res


func get_doubles_drawn_type_pills(is_player_side: bool, slot_idx: int) -> Array[String]:
	var key := ("doubles_player_%d" if is_player_side else "doubles_enemy_%d") % slot_idx
	var res: Array[String] = []
	for item in _last_drawn_type_pills.get(key, []):
		res.append(str(item))
	return res


func _draw_battler_bar_on(canvas: CanvasItem, font: Font, b: ArenaBattler, trail_hp: float, x: float, y: float) -> void:
	# Carved-Basalt & Hammered-Bronze Combatant Plate (156x25.0px — tightened height, zero dead space!):
	# Recessed portrait medallion with glowing bronze/amber ring, Name + Full Type Pills + Lv,
	# Segmented HP Bar with white/gold trailing damage bar + %, and dedicated Recessed Lower Tray
	# housing classic Poké Ball party pips & active status/buff micro-icons!
	var is_player := (b == player_battler)
	var total_w: float = 154.0
	var h: float = 23.5
	var port_r: float = 11.8
	var primary_t := str(b.types[0]) if not b.types.is_empty() else "Normal"
	var t_col := _hud_type_color(primary_t)
	var basalt_bg := Color("#1A1B20") if is_player else Color("#1C1A1F")
	var border_col := Color("#8C6239").lerp(Color("#C8944A"), 0.25) if is_player else Color("#8C6239").lerp(Color("#B84A3A"), 0.28)
	var accent_col := Color("#F4A236") if is_player else Color(0.92, 0.40, 0.30, 0.96)

	# Carved-basalt banner body nestled beside the outer circular portrait medallion
	var banner_x := (x + 13.0) if is_player else x
	var banner_w := total_w - 13.0
	_draw_beveled_plate(canvas, Rect2(banner_x, y, banner_w, h), is_player, basalt_bg, border_col, accent_col)

	var content_l := (x + 26.5) if is_player else (x + 5.0)
	var content_r := (x + total_w - 5.0) if is_player else (x + total_w - 26.5)
	var content_w := content_r - content_l

	# Row 1: Shadowed Name + Crisp ALPHA Badge + Shiny Star + FULL-NAME Type Pills + Status Pill + Lv.X
	var clean_name := format_hud_battler_name(b.display_name)
	var title := clean_name.to_upper()
	var title_col := ShinyVisuals.SHINY_GOLD_COLOR if b.is_shiny else (ShinyVisuals.ALPHA_AMBER_COLOR if b.is_alpha else Color(0.98, 0.97, 0.93))
	var lv_txt := "Lv.%d" % b.level
	var lv_w := clampf(font.get_string_size(lv_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 6).x + 2.5, 18.0, 26.0)
	var row1_limit_x := content_r - lv_w - 1.5
	var primary_pill_reserve: float = 20.0
	if not b.types.is_empty():
		var t0_txt := str(b.types[0]).strip_edges().to_upper()
		if not t0_txt.is_empty():
			primary_pill_reserve = clampf(font.get_string_size(t0_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 5).x + 7.5, 20.0, 38.0)
	var badge_icon_w: float = 0.0
	if b.is_alpha:
		# Carved crimson-and-bronze ALPHA HUD badge pill with glowing eye pip!
		var alpha_pill_w: float = 21.5
		var alpha_rect := Rect2(content_l, y + 1.0, alpha_pill_w, 6.4)
		canvas.draw_rect(alpha_rect, Color("#4E1216"))
		canvas.draw_rect(alpha_rect, Color("#FF4638"), false, 0.8)
		canvas.draw_rect(Rect2(alpha_rect.position.x + 1.6, alpha_rect.position.y + 2.2, 2.0, 2.0), Color("#FF3B28"))
		canvas.draw_rect(Rect2(alpha_rect.position.x + 2.1, alpha_rect.position.y + 2.7, 1.0, 1.0), Color("#FFF4DE"))
		_draw_text_shadow(canvas, font, Vector2(alpha_rect.position.x + 4.4, y + 6.0), "ALPHA", HORIZONTAL_ALIGNMENT_LEFT, 18.0, 4, Color("#FFD88C"))
		badge_icon_w += alpha_pill_w + 1.5
	if b.is_shiny:
		var sx_pos := content_l + badge_icon_w
		var stex := ShinyVisuals.get_star_8pt_particle_texture()
		if stex != null:
			canvas.draw_texture_rect(stex, Rect2(sx_pos - 0.5, y + 0.6, 7.5, 7.5), false, Color(1.0, 0.98, 0.86, 1.0))
		else:
			var sc := Vector2(sx_pos + 3.0, y + 4.4)
			canvas.draw_line(sc + Vector2(-2.5, 0.0), sc + Vector2(2.5, 0.0), ShinyVisuals.SHINY_GOLD_COLOR, 1.1)
			canvas.draw_line(sc + Vector2(0.0, -2.5), sc + Vector2(0.0, 2.5), ShinyVisuals.SHINY_GOLD_COLOR, 1.1)
			canvas.draw_line(sc + Vector2(-1.5, -1.5), sc + Vector2(1.5, 1.5), ShinyVisuals.SHINY_CYAN_COLOR, 0.8)
			canvas.draw_line(sc + Vector2(-1.5, 1.5), sc + Vector2(1.5, -1.5), ShinyVisuals.SHINY_CYAN_COLOR, 0.8)
			canvas.draw_circle(sc, 1.0, Color("#FFFCE8"))
		badge_icon_w += 8.0
	var name_x := content_l + badge_icon_w
	var dual_type_reserve := primary_pill_reserve + (24.0 if b.types.size() >= 2 else 0.0)
	var max_title_budget := clampf((row1_limit_x - name_x) - primary_pill_reserve, 52.0, 82.0)
	var title_fs := 7
	var raw_title_w := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_fs).x
	if (raw_title_w > (row1_limit_x - name_x) - dual_type_reserve or raw_title_w > max_title_budget - 1.5) and title.contains(" ("):
		# Preserve crisp full readability for long parenthetical forms like "SHADOW LUGIA (XD001)"
		var compact_title := title.substr(0, title.find(" (")).strip_edges()
		if not compact_title.is_empty():
			title = compact_title
			raw_title_w = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_fs).x
	if raw_title_w > max_title_budget - 1.5:
		title_fs = 6
		raw_title_w = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_fs).x
	if raw_title_w > max_title_budget - 1.5:
		title_fs = 5
		raw_title_w = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_fs).x
	var title_w := minf(max_title_budget, ceilf(raw_title_w) + 1.5)
	_last_drawn_header_names["player" if is_player else "enemy"] = title
	_last_header_name_fitting["player" if is_player else "enemy"] = (raw_title_w <= title_w + 0.5)
	_draw_text_shadow(canvas, font, Vector2(name_x, y + 7.4), title, HORIZONTAL_ALIGNMENT_LEFT, title_w + 2.0, title_fs, title_col)

	# Full-name Type Pills (NEVER 3-letter truncation!)
	var drawn_types: Array[String] = []
	var overflow_types: Array[String] = []
	var pill_x := name_x + title_w + 1.4
	var max_types := mini(2, b.types.size())
	var has_status_1v1 := not ArenaBattler.status_to_string(b.status).is_empty()
	var status_reserve := 15.0 if has_status_1v1 else 0.0
	var pills_budget_r := row1_limit_x - status_reserve
	var use_compact_fs := false
	if max_types >= 2:
		var total_w5 := 0.0
		for ti_pre in range(max_types):
			var tn_pre := str(b.types[ti_pre]).strip_edges().to_upper()
			if not tn_pre.is_empty():
				total_w5 += maxf(15.0, ceilf(font.get_string_size(tn_pre, HORIZONTAL_ALIGNMENT_LEFT, -1, 5).x) + 3.4) + 1.4
		if pill_x + total_w5 - 1.4 > pills_budget_r:
			use_compact_fs = true

	for ti in range(max_types):
		var t_name := str(b.types[ti]).strip_edges()
		if t_name.is_empty():
			continue
		var tag_txt := t_name.to_upper()
		var tc := _hud_type_color(t_name)
		var pill_fs := 4 if use_compact_fs else 5
		var str_w := font.get_string_size(tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, pill_fs).x
		var pad_h := 2.8 if pill_fs == 4 else 3.4
		var pw := maxf(13.5 if pill_fs == 4 else 15.5, ceilf(str_w) + pad_h)
		if pill_fs == 5 and pill_x + pw > pills_budget_r:
			pill_fs = 4
			str_w = font.get_string_size(tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, pill_fs).x
			pw = maxf(13.5, ceilf(str_w) + 2.8)
		if pill_x + pw <= row1_limit_x:
			var t_sb := StyleBoxFlat.new()
			t_sb.bg_color = Color(tc.r, tc.g, tc.b, 0.94)
			t_sb.border_color = tc.lightened(0.28)
			t_sb.border_width_top = 1
			t_sb.set_corner_radius_all(2)
			t_sb.anti_aliasing = true
			t_sb.draw(canvas.get_canvas_item(), Rect2(pill_x, y + 1.5, pw, 6.2))
			var tx := roundf(pill_x + (pw - str_w) * 0.5)
			canvas.draw_string(font, Vector2(tx, roundf(y + (6.6 if pill_fs == 5 else 6.2))), tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, pill_fs, Color.WHITE)
			pill_x += pw + 1.4
			drawn_types.append(tag_txt)
		else:
			overflow_types.append(t_name)

	var st_str := ArenaBattler.status_to_string(b.status)
	if not st_str.is_empty() and pill_x + 12.6 <= row1_limit_x:
		var st_code := st_str.left(3).to_upper()
		var st_bg := Color(0.86, 0.28, 0.24, 0.95)
		match st_str:
			"burn":
				st_code = "BRN"
				st_bg = Color(0.88, 0.26, 0.18, 0.96)
			"poison":
				st_code = "PSN"
				st_bg = Color(0.62, 0.24, 0.76, 0.96)
			"badly_poisoned":
				st_code = "TOX"
				st_bg = Color(0.52, 0.14, 0.68, 0.96)
			"paralysis":
				st_code = "PAR"
				st_bg = Color(0.84, 0.66, 0.12, 0.96)
			"sleep":
				st_code = "SLP"
				st_bg = Color(0.42, 0.50, 0.64, 0.96)
			"freeze":
				st_code = "FRZ"
				st_bg = Color(0.24, 0.70, 0.88, 0.96)
		var st_fs := 3 if (pill_x + 13.8 > row1_limit_x) else 4
		var st_sw := font.get_string_size(st_code, HORIZONTAL_ALIGNMENT_LEFT, -1, st_fs).x
		var st_w := maxf(11.6, ceilf(st_sw) + 2.2)
		var s_sb := StyleBoxFlat.new()
		s_sb.bg_color = st_bg
		s_sb.set_corner_radius_all(2)
		s_sb.draw(canvas.get_canvas_item(), Rect2(pill_x, y + 1.6, st_w, 5.5))
		canvas.draw_string(font, Vector2(pill_x + (st_w - st_sw) * 0.5, y + (6.0 if st_fs == 4 else 5.6)), st_code, HORIZONTAL_ALIGNMENT_LEFT, -1, st_fs, Color.WHITE)

	# Compact Classic Poké Ball Party Indicators right ABOVE the HP bar (between Type pill & Lv.XX when room permits!)
	var balls_drawn_above_hp := false
	var row1_balls_space := row1_limit_x - (pill_x + 2.0)
	if is_player:
		var p_cnt_top: int = mini(6, GameState.party.size())
		var needed_w_top: float = float(p_cnt_top) * 5.8 + 1.0
		if p_cnt_top > 0 and row1_balls_space >= needed_w_top:
			var bx_start := row1_limit_x - needed_w_top + 2.8
			for bi_top in range(p_cnt_top):
				var m_top: Dictionary = GameState.party[bi_top]
				var alive_top: bool = int(m_top.get("hp", 0)) > 0 and not bool(m_top.get("is_egg", false))
				var m_ball_top := str(m_top.get("caught_ball_id", "poke_ball"))
				_draw_mini_pokeball(canvas, Vector2(bx_start + float(bi_top) * 5.8, y + 4.4), alive_top, m_ball_top, 5.6)
			balls_drawn_above_hp = true
	else:
		var total_e_top: int = maxi(1, _trainer_roster.size())
		var e_cnt_top: int = mini(6, total_e_top)
		var needed_ew_top: float = float(e_cnt_top) * 5.8 + 1.0
		if e_cnt_top > 0 and row1_balls_space >= needed_ew_top:
			var alive_e_top: int = 0
			if is_instance_valid(pb_engine):
				for ef_t in pb_engine.enemy_fighters:
					if is_instance_valid(ef_t) and ef_t.is_alive():
						alive_e_top += 1
			alive_e_top += maxi(0, battle_controller.enemy_roster_remaining)
			var ebx_start := row1_limit_x - needed_ew_top + 2.8
			for ej_top in range(e_cnt_top):
				_draw_mini_pokeball(canvas, Vector2(ebx_start + float(ej_top) * 5.8, y + 4.4), ej_top < alive_e_top, "poke_ball", 5.6)
			balls_drawn_above_hp = true

	_draw_text_shadow(canvas, font, Vector2(content_r - lv_w, y + 7.4), lv_txt, HORIZONTAL_ALIGNMENT_RIGHT, lv_w, 6, Color(0.98, 0.86, 0.52))

	# Row 2: Crisp Segmented HP Bar with White/Gold Trailing Damage Ghost Bar + Live % Readout
	var max_v := maxf(1.0, float(b.max_hp))
	var ratio := clampf(float(b.hp) / max_v, 0.0, 1.0)
	var trail_r := clampf(trail_hp / max_v, 0.0, 1.0)
	var hp_pct := int(round(ratio * 100.0))
	if b.hp > 0 and hp_pct < 1:
		hp_pct = 1
	var hp_col := Color(0.22, 0.88, 0.44) if ratio > 0.5 else (Color(0.98, 0.76, 0.18) if ratio > 0.22 else Color(0.95, 0.26, 0.24))
	var bar_w := content_w - 24.5
	var bar_y := y + 9.2
	var bar_h := 5.4
	var fill_c := Color(0.98, 0.30, 0.22) if b.is_unstable_chimera else hp_col
	_draw_segmented_hp_bar(canvas, content_l, bar_y, bar_w, bar_h, ratio, trail_r, fill_c, b.boss_hp_segments)

	# Armored Anomaly crisp Steel Shield icon directly beside the HP bar!
	if b.anomaly_variant == AnomalyVariantDB.VARIANT_ARMORED:
		var sh_x := (content_l - 8.5) if not is_player else (content_l + bar_w + 0.2)
		var sh_y := bar_y - 0.8
		var sh_pts := PackedVector2Array([
			Vector2(sh_x, sh_y + 1.0),
			Vector2(sh_x + 3.2, sh_y),
			Vector2(sh_x + 6.4, sh_y + 1.0),
			Vector2(sh_x + 5.8, sh_y + 4.6),
			Vector2(sh_x + 3.2, sh_y + 6.8),
			Vector2(sh_x + 0.6, sh_y + 4.6),
		])
		canvas.draw_colored_polygon(sh_pts, Color(0.74, 0.84, 0.96, 0.98))
		var sh_outline := PackedVector2Array(sh_pts)
		sh_outline.append(sh_pts[0])
		canvas.draw_polyline(sh_outline, Color(0.14, 0.22, 0.34, 0.98), 0.8, true)
		canvas.draw_line(Vector2(sh_x + 3.2, sh_y + 1.2), Vector2(sh_x + 3.2, sh_y + 5.6), Color(0.28, 0.88, 1.0, 0.96), 0.9)

	if b.boss_shield_active and b.boss_shield_max_bars > 0:
		var seg_count: int = b.boss_shield_max_bars
		var seg_gap: float = 2.0
		var seg_w: float = (bar_w - seg_gap * float(seg_count - 1)) / float(seg_count)
		for si in range(seg_count):
			var sx: float = content_l + float(si) * (seg_w + seg_gap)
			var filled := si < b.boss_shield_bars
			canvas.draw_rect(Rect2(sx, bar_y + bar_h + 0.5, seg_w, 1.3), Color(0.20, 0.90, 1.0, 0.95) if filled else Color(0.18, 0.22, 0.28, 0.65))

	_draw_text_shadow(canvas, font, Vector2(content_l + bar_w + 1.5, y + 14.2), "%d%%" % hp_pct, HORIZONTAL_ALIGNMENT_RIGHT, 23.0, 6, Color(0.98, 0.96, 0.90))

	# Dedicated Lower Badge Lane (ONLY draws recessed bronze tray when anomaly tags, overflow types, or overflow Poké Balls are active — PB Ranked stat chips now render in their dedicated docked strip cleanly beneath the plate!)
	var has_lower_content := (not balls_drawn_above_hp) or (not overflow_types.is_empty()) or (not b.anomaly_variant.is_empty())
	var tray_x := content_l - 1.0
	var tray_w := content_w - (2.5 if is_player else 0.0)
	var tray_y := y + 15.6
	var tray_h := 5.8
	if has_lower_content:
		var tray_sb := StyleBoxFlat.new()
		tray_sb.bg_color = Color("#111216")
		tray_sb.border_color = Color(0.549, 0.384, 0.224, 0.58)
		tray_sb.set_border_width_all(1)
		tray_sb.set_corner_radius_all(2)
		tray_sb.draw(canvas.get_canvas_item(), Rect2(tray_x, tray_y, tray_w, tray_h))
	else:
		# Clean carved-bronze subtle accent line below the HP trough when no lower badges are active
		canvas.draw_line(Vector2(content_l, y + 16.5), Vector2(content_r - (4.0 if is_player else 0.0), y + 16.5), Color(0.549, 0.384, 0.224, 0.28), 0.8)

	var row3_y := tray_y + tray_h * 0.5
	var badge_row_y := tray_y + 0.1
	var ball_cnt: int = 0
	if is_player:
		var balls_w := 0.0
		if not balls_drawn_above_hp:
			var p_cnt: int = mini(6, GameState.party.size())
			ball_cnt = p_cnt
			for i in range(p_cnt):
				var m: Dictionary = GameState.party[i]
				var alive: bool = int(m.get("hp", 0)) > 0 and not bool(m.get("is_egg", false))
				var m_ball := str(m.get("caught_ball_id", "poke_ball"))
				_draw_mini_pokeball(canvas, Vector2(content_l + 3.4 + float(i) * 7.2, row3_y), alive, m_ball)
			balls_w = float(ball_cnt) * 7.2 + 3.0
		var ov_x := content_l + balls_w
		for ov_t in overflow_types:
			var ov_tag := ov_t.to_upper()
			var ov_c := _hud_type_color(ov_t)
			var ov_w := maxf(16.0, font.get_string_size(ov_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 4).x + 5.0)
			if ov_x + ov_w <= content_r - 2.0:
				var ov_sb := StyleBoxFlat.new()
				ov_sb.bg_color = Color(ov_c.r, ov_c.g, ov_c.b, 0.94)
				ov_sb.set_corner_radius_all(2)
				ov_sb.draw(canvas.get_canvas_item(), Rect2(ov_x, badge_row_y, ov_w, 5.4))
				canvas.draw_string(font, Vector2(ov_x, badge_row_y + 4.4), ov_tag, HORIZONTAL_ALIGNMENT_CENTER, ov_w, 4, Color.WHITE)
				ov_x += ov_w + 2.0
				drawn_types.append(ov_tag)
	else:
		var balls_w := 0.0
		if not balls_drawn_above_hp:
			var total_e: int = maxi(1, _trainer_roster.size())
			var alive_e: int = 0
			if is_instance_valid(pb_engine):
				for ef in pb_engine.enemy_fighters:
					if is_instance_valid(ef) and ef.is_alive():
						alive_e += 1
			alive_e += maxi(0, battle_controller.enemy_roster_remaining)
			ball_cnt = mini(6, total_e)
			for j in range(ball_cnt):
				var ex := content_r - 3.6 - float(j) * 7.2
				_draw_mini_pokeball(canvas, Vector2(ex, row3_y), j < alive_e)
			balls_w = float(ball_cnt) * 7.2 + 3.0
		var ov_x := content_l + 1.0
		var ov_lim := content_r - balls_w
		for ov_t in overflow_types:
			var ov_tag := ov_t.to_upper()
			var ov_c := _hud_type_color(ov_t)
			var ov_w := maxf(16.0, font.get_string_size(ov_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 4).x + 5.0)
			if ov_x + ov_w <= ov_lim:
				var ov_sb := StyleBoxFlat.new()
				ov_sb.bg_color = Color(ov_c.r, ov_c.g, ov_c.b, 0.94)
				ov_sb.set_corner_radius_all(2)
				ov_sb.draw(canvas.get_canvas_item(), Rect2(ov_x, badge_row_y, ov_w, 5.4))
				canvas.draw_string(font, Vector2(ov_x, badge_row_y + 4.4), ov_tag, HORIZONTAL_ALIGNMENT_CENTER, ov_w, 4, Color.WHITE)
				ov_x += ov_w + 2.0
				drawn_types.append(ov_tag)
		if not b.anomaly_variant.is_empty():
			var anom_tag := AnomalyVariantDB.get_badge_text(b.anomaly_variant)
			var anom_c := AnomalyVariantDB.get_variant_color(b.anomaly_variant)
			var anom_w := maxf(30.0, font.get_string_size(anom_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 4).x + 6.0)
			if ov_x + anom_w <= ov_lim:
				var a_sb := StyleBoxFlat.new()
				a_sb.bg_color = Color(anom_c.r * 0.26, anom_c.g * 0.22, anom_c.b * 0.30, 0.96)
				a_sb.border_color = anom_c
				a_sb.set_border_width_all(1)
				a_sb.set_corner_radius_all(2)
				a_sb.draw(canvas.get_canvas_item(), Rect2(ov_x, badge_row_y - 0.2, anom_w, 5.8))
				canvas.draw_string(font, Vector2(ov_x, badge_row_y + 4.4), anom_tag, HORIZONTAL_ALIGNMENT_CENTER, anom_w, 4, Color(0.98, 0.96, 1.0))
				ov_x += anom_w + 2.0

	if is_player and not b.anomaly_variant.is_empty():
		var p_anom_tag := AnomalyVariantDB.get_badge_text(b.anomaly_variant)
		var p_anom_c := AnomalyVariantDB.get_variant_color(b.anomaly_variant)
		var p_anom_w := maxf(30.0, font.get_string_size(p_anom_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 4).x + 6.0)
		var p_ax := content_r - 3.5 - p_anom_w
		var pa_sb := StyleBoxFlat.new()
		pa_sb.bg_color = Color(p_anom_c.r * 0.26, p_anom_c.g * 0.22, p_anom_c.b * 0.30, 0.96)
		pa_sb.border_color = p_anom_c
		pa_sb.set_border_width_all(1)
		pa_sb.set_corner_radius_all(2)
		pa_sb.draw(canvas.get_canvas_item(), Rect2(p_ax, badge_row_y - 0.2, p_anom_w, 5.8))
		canvas.draw_string(font, Vector2(p_ax, badge_row_y + 4.4), p_anom_tag, HORIZONTAL_ALIGNMENT_CENTER, p_anom_w, 4, Color(0.98, 0.96, 1.0))

	_last_drawn_type_pills["player" if is_player else "enemy"] = drawn_types

	# Razor-thin cyan EXP hairline tucked cleanly along bottom edge of player header
	if is_player:
		var exp_ratio := 0.35
		if GameState != null and not GameState.party.is_empty():
			var lead_d: Dictionary = GameState.party[clampi(_active_party_idx, 0, GameState.party.size() - 1)]
			var cur_exp := float(lead_d.get("exp", 0))
			var lv := maxi(1, int(lead_d.get("level", b.level)))
			var base_e := float(lv * lv * lv)
			var next_e := float((lv + 1) * (lv + 1) * (lv + 1))
			exp_ratio = clampf((cur_exp - base_e) / maxf(1.0, next_e - base_e), 0.06, 1.0)
		canvas.draw_rect(Rect2(content_l, y + h - 1.5, content_w - 5.0, 0.9), Color(0.08, 0.11, 0.17, 0.88))
		canvas.draw_rect(Rect2(content_l, y + h - 1.5, (content_w - 5.0) * exp_ratio, 0.9), Color(0.32, 0.88, 0.98, 0.95))

	# Outer-Edge Circular Creature Portrait Medallion (drawn LAST so it nests proudly on the carved socket!)
	var port_center := Vector2(x + port_r + 0.5, y + h * 0.5) if is_player else Vector2(x + total_w - port_r - 0.5, y + h * 0.5)
	var rim_c := Color(0.92, 0.72, 0.30, 0.98) if is_player else Color(0.84, 0.44, 0.32, 0.96).lerp(t_col, 0.22)
	if not b.anomaly_variant.is_empty():
		rim_c = AnomalyVariantDB.get_variant_color(b.anomaly_variant)
	_draw_circular_portrait_badge(canvas, port_center, port_r, b, rim_c, not is_player)


func _make_flee_icon() -> ImageTexture:
	## Crisp 10x10 pixel-art exit-door + arrow icon for the subtle icon-only RUN button.
	var img := Image.create(10, 10, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var fg := Color(0.94, 0.88, 0.90, 0.95)
	var acc := Color(0.96, 0.44, 0.42, 0.98)
	# Left door frame bracket
	for y in range(2, 8):
		img.set_pixel(1, y, fg)
	for x in range(1, 5):
		img.set_pixel(x, 2, fg)
		img.set_pixel(x, 7, fg)
	# Outward right arrow
	for x in range(4, 9):
		img.set_pixel(x, 4, acc)
		img.set_pixel(x, 5, acc)
	img.set_pixel(7, 3, acc)
	img.set_pixel(7, 6, acc)
	img.set_pixel(6, 2, acc)
	img.set_pixel(6, 7, acc)
	return ImageTexture.create_from_image(img)


func _make_fullscreen_icon() -> ImageTexture:
	## Crisp 10x10 pixel-art expand-corners icon for the Top-Right Fullscreen button.
	var img := Image.create(10, 10, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var fg := Color(0.95, 0.90, 0.78, 0.96)
	# Top-left corner bracket
	for i in range(1, 4):
		img.set_pixel(i, 1, fg)
		img.set_pixel(1, i, fg)
	# Top-right corner bracket
	for i in range(6, 9):
		img.set_pixel(i, 1, fg)
	for i in range(1, 4):
		img.set_pixel(8, i, fg)
	# Bottom-left corner bracket
	for i in range(1, 4):
		img.set_pixel(i, 8, fg)
	for i in range(6, 9):
		img.set_pixel(1, i, fg)
	# Bottom-right corner bracket
	for i in range(6, 9):
		img.set_pixel(i, 8, fg)
		img.set_pixel(8, i, fg)
	return ImageTexture.create_from_image(img)


func _make_settings_gear_icon() -> ImageTexture:
	## Crisp 10x10 pixel-art brass gear icon for the Top-Right Audio & Settings button.
	var img := Image.create(10, 10, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rim := Color(0.96, 0.84, 0.52, 0.98)
	var mid := Color(0.76, 0.62, 0.34, 0.96)
	# Cardinal + diagonal teeth
	for p in [Vector2i(4, 1), Vector2i(5, 1), Vector2i(4, 8), Vector2i(5, 8), Vector2i(1, 4), Vector2i(1, 5), Vector2i(8, 4), Vector2i(8, 5), Vector2i(2, 2), Vector2i(7, 2), Vector2i(2, 7), Vector2i(7, 7)]:
		img.set_pixel(p.x, p.y, rim)
	# Gear ring
	for y in range(2, 8):
		for x in range(2, 8):
			var dx := float(x) - 4.5
			var dy := float(y) - 4.5
			var d := sqrt(dx * dx + dy * dy)
			if d >= 1.35 and d <= 2.95:
				img.set_pixel(x, y, mid if d > 2.2 else rim)
	return ImageTexture.create_from_image(img)


func _make_primal_flame_icon() -> ImageTexture:
	## Rich 12x12 multi-tone pixel-art glowing primal fossil-flame crest with dark outline & bright ember core!
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rows := PackedStringArray([
		"000001100000",
		"000012210000",
		"000123321000",
		"001234432100",
		"012345432210",
		"012455543210",
		"123456543221",
		"123456543221",
		"012345432210",
		"001234322100",
		"000122221000",
		"000011110000",
	])
	var pal := {
		"1": Color("#1A1014"),
		"2": Color("#B83A10"),
		"3": Color("#F06E18"),
		"4": Color("#F8B432"),
		"5": Color("#FFF094"),
		"6": Color("#FFFFE8"),
	}
	for y in range(12):
		for x in range(12):
			var ch := rows[y][x]
			if pal.has(ch):
				img.set_pixel(x, y, pal[ch] as Color)
	return ImageTexture.create_from_image(img)


func _make_dodge_dash_icon() -> ImageTexture:
	## Rich 12x12 multi-tone pixel-art kinetic double-chevron dash emblem with dark outline & cyan energy trail!
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rows := PackedStringArray([
		"000000110000",
		"000110131000",
		"001231143100",
		"012342144310",
		"122343134431",
		"133444145541",
		"133444145541",
		"122343134431",
		"012342144310",
		"001231143100",
		"000110131000",
		"000000110000",
	])
	var pal := {
		"1": Color("#0B1622"),
		"2": Color("#1C6494"),
		"3": Color("#38B8F0"),
		"4": Color("#8CE8FF"),
		"5": Color("#F0FDFF"),
	}
	for y in range(12):
		for x in range(12):
			var ch := rows[y][x]
			if pal.has(ch):
				img.set_pixel(x, y, pal[ch] as Color)
	return ImageTexture.create_from_image(img)


func _make_guard_shield_icon() -> ImageTexture:
	## Rich 12x12 multi-tone pixel-art hammered-bronze & brushed-steel heater shield with central amber boss!
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rows := PackedStringArray([
		"000011110000",
		"001123321100",
		"012344532210",
		"013455543210",
		"013456643210",
		"012446642210",
		"001345532100",
		"001234432100",
		"000123321000",
		"000012210000",
		"000001100000",
		"000000000000",
	])
	var pal := {
		"1": Color("#141218"),
		"2": Color("#9A6B30"),
		"3": Color("#E4B658"),
		"4": Color("#6488AE"),
		"5": Color("#B6D4EE"),
		"6": Color("#FFF4B2"),
	}
	for y in range(12):
		for x in range(12):
			var ch := rows[y][x]
			if pal.has(ch):
				img.set_pixel(x, y, pal[ch] as Color)
	return ImageTexture.create_from_image(img)


func _make_classic_pokeball_icon() -> ImageTexture:
	## Crisp 9x9 circular pixel-art classic Poké Ball icon for the capture ORB button.
	var img := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var ink := Color(0.06, 0.07, 0.10, 1.0)
	var red := Color(0.90, 0.15, 0.17, 1.0)
	var wht := Color(0.96, 0.96, 0.95, 1.0)
	for y in range(9):
		for x in range(9):
			var dx := float(x) - 4.0
			var dy := float(y) - 4.0
			var d := sqrt(dx * dx + dy * dy)
			if d <= 4.15:
				if d >= 3.20:
					img.set_pixel(x, y, ink)
				elif y == 4:
					img.set_pixel(x, y, ink)
				elif y < 4:
					img.set_pixel(x, y, red)
				else:
					img.set_pixel(x, y, wht)
	img.set_pixel(4, 4, wht)
	return ImageTexture.create_from_image(img)


func _draw_mini_pokeball(canvas: CanvasItem, center: Vector2, alive: bool, ball_id: String = "poke_ball", sz: float = 7.2) -> void:
	var tex := PokeBallDatabase.get_ball_icon(ball_id, 8, not alive)
	if tex != null:
		var half := sz * 0.5
		canvas.draw_texture_rect(tex, Rect2(center - Vector2(half, half), Vector2(sz, sz)), false, Color.WHITE)
		return
	canvas.draw_circle(center, sz * 0.44, Color(0.06, 0.07, 0.10, 0.95))
	canvas.draw_circle(center, sz * 0.30, Color(0.88, 0.14, 0.16) if alive else Color(0.28, 0.24, 0.26))


func _draw_team_orb_icons() -> void:
	_draw_team_orb_icons_on(self)


func _draw_team_orb_icons_on(canvas: CanvasItem) -> void:
	# Symmetrical Classic Poké Ball Team Pips flanking LEFT and RIGHT of the compact Countdown Clock!
	var py: float = 7.0
	var is_dbl := is_instance_valid(pb_engine) and pb_engine.is_doubles()
	var clock_half_w: float = 31.0 if is_dbl else 22.0

	var p_cnt: int = mini(6, GameState.party.size())
	var p_start_x: float = 192.0 - clock_half_w - 8.0
	for i in range(p_cnt):
		var m: Dictionary = GameState.party[i]
		var alive: bool = int(m.get("hp", 0)) > 0 and not bool(m.get("is_egg", false))
		var ox := p_start_x - float(i) * 8.0
		_draw_mini_pokeball(canvas, Vector2(ox, py), alive, str(m.get("caught_ball_id", "poke_ball")))

	var total_e: int = maxi(1, _trainer_roster.size())
	var alive_e: int = 0
	if is_instance_valid(pb_engine):
		for ef in pb_engine.enemy_fighters:
			if is_instance_valid(ef) and ef.is_alive():
				alive_e += 1
	alive_e += maxi(0, battle_controller.enemy_roster_remaining)
	var e_start_x: float = 192.0 + clock_half_w + 8.0
	for j in range(mini(6, total_e)):
		var e_alive := j < alive_e
		var ex := e_start_x + float(j) * 8.0
		_draw_mini_pokeball(canvas, Vector2(ex, py), e_alive)


func _draw_compact_doubles_bar(font: Font, b: ArenaBattler, trail_hp: float, x: float, y: float, is_player_side: bool, is_highlighted: bool) -> void:
	_draw_compact_doubles_bar_on(self, font, b, trail_hp, x, y, is_player_side, is_highlighted)


func _draw_compact_doubles_bar_on(canvas: CanvasItem, font: Font, b: ArenaBattler, trail_hp: float, x: float, y: float, is_player_side: bool, is_highlighted: bool, slot_idx: int = 0) -> void:
	# Broadcast 2v2 Doubles Corner Plate (153x16.5px) with mini circular portrait, Q/TAB badge, BOTH FULL Type pills (e.g. BUG + ROCK) & HP %!
	var total_w: float = 153.0
	var h: float = 16.5
	var port_r: float = 8.0
	var is_ko := (b.hp <= 0 or b.state == ArenaBattler.State.FAINT)
	var bg_col := Color(0.078, 0.072, 0.088, 0.84) if is_ko else Color("#1A1B20")
	var border_col: Color
	var accent_col: Color
	if is_player_side:
		border_col = Color("#F4A236") if is_highlighted else Color("#8C6239")
		accent_col = Color("#F4A236") if is_highlighted else Color("#8C6239")
	else:
		border_col = Color("#D8523A") if is_highlighted else Color("#8C6239")
		accent_col = Color("#E84A32") if is_highlighted else Color("#8C6239")
	var banner_x := (x + 10.0) if is_player_side else x
	if is_highlighted and is_player_side and not is_ko:
		# Glowing gold outer focus halo around the currently Focused Fighter in 2v2 Doubles!
		var pulse_g := 0.5 + 0.5 * sin(_anim_time * 5.2)
		var glow_sb := StyleBoxFlat.new()
		glow_sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
		glow_sb.border_color = Color(1.0, 0.84, 0.24, 0.58 + 0.34 * pulse_g)
		glow_sb.set_border_width_all(2)
		glow_sb.set_corner_radius_all(3)
		glow_sb.draw(canvas.get_canvas_item(), Rect2(banner_x - 1.5, y - 1.5, total_w - 7.0, h + 3.0))
	_draw_beveled_plate(canvas, Rect2(banner_x, y, total_w - 10.0, h), is_player_side, bg_col, border_col, accent_col)

	var lx := (x + 19.0) if is_player_side else (x + 5.0)
	var rx := (x + total_w - 5.0) if is_player_side else (x + total_w - 19.0)
	if is_highlighted:
		var key_txt := ("ACT" if is_player_side else "TGT") if is_turn_based_mode() else ("TAB" if is_player_side else "Q")
		var key_w := 13.0 if (is_player_side or is_turn_based_mode()) else 7.6
		var key_sb := StyleBoxFlat.new()
		key_sb.bg_color = Color(0.96, 0.76, 0.20, 0.98) if is_player_side else Color(0.92, 0.28, 0.24, 0.96)
		key_sb.set_corner_radius_all(2)
		key_sb.draw(canvas.get_canvas_item(), Rect2(lx, y + 1.5, key_w, 5.2))
		canvas.draw_string(font, Vector2(lx, y + 5.7), key_txt, HORIZONTAL_ALIGNMENT_CENTER, key_w, 4, Color(0.05, 0.06, 0.10))
		lx += key_w + 1.5

	var lv_txt := "Lv.%d" % b.level
	var lv_w := clampf(font.get_string_size(lv_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 4).x + 2.5, 15.0, 20.0)
	var row1_r := rx - lv_w - 1.2

	# Reserve horizontal room for BOTH primary and secondary full-name Type Pills!
	var dbl_types: Array[String] = []
	for raw_t in b.types:
		var clean_t := str(raw_t).strip_edges()
		if not clean_t.is_empty() and dbl_types.size() < 2:
			dbl_types.append(clean_t)
	if dbl_types.is_empty():
		dbl_types.append("Normal")

	var pills_min_reserve := 0.0
	for dt in dbl_types:
		pills_min_reserve += maxf(11.0, ceilf(font.get_string_size(dt.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 3).x) + 2.4) + 1.2
	var name_txt := format_hud_battler_name(b.display_name).left(14).to_upper()
	var stacked_name_budget := clampf((row1_r - lx) - pills_min_reserve - 1.5, 28.0, 56.0)
	var stacked_name_fs := 5
	var stacked_raw_w := font.get_string_size(name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, stacked_name_fs).x
	if stacked_raw_w > stacked_name_budget:
		stacked_name_fs = 4
		stacked_raw_w = font.get_string_size(name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, stacked_name_fs).x
	if stacked_raw_w > stacked_name_budget:
		stacked_name_fs = 3
		stacked_raw_w = font.get_string_size(name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, stacked_name_fs).x
	var name_w := minf(stacked_name_budget, ceilf(stacked_raw_w) + 1.4)
	_draw_text_shadow(canvas, font, Vector2(lx, y + 6.1), name_txt, HORIZONTAL_ALIGNMENT_LEFT, name_w + 1.5, stacked_name_fs, Color(1.0, 0.96, 0.76) if is_highlighted else Color(0.92, 0.95, 0.99))

	var pill_x := lx + name_w + 1.4
	var d_fs := 4
	var total_w4 := 0.0
	for dt in dbl_types:
		total_w4 += maxf(13.0, ceilf(font.get_string_size(dt.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 4).x) + 2.8) + 1.2
	if pill_x + total_w4 - 1.2 > row1_r:
		d_fs = 3

	var drawn_dbl: Array[String] = []
	for dt in dbl_types:
		var t_col := _hud_type_color(dt)
		var tag_txt := dt.to_upper()
		var sw := font.get_string_size(tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, d_fs).x
		var pill_w := maxf(11.0 if d_fs == 3 else 13.0, ceilf(sw) + (2.4 if d_fs == 3 else 2.8))
		if pill_x + pill_w > row1_r and d_fs == 4:
			d_fs = 3
			sw = font.get_string_size(tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, d_fs).x
			pill_w = maxf(11.0, ceilf(sw) + 2.4)
		if pill_x + pill_w <= row1_r + 0.5:
			var t_sb := StyleBoxFlat.new()
			t_sb.bg_color = Color(t_col.r, t_col.g, t_col.b, 0.94)
			t_sb.set_corner_radius_all(2)
			t_sb.draw(canvas.get_canvas_item(), Rect2(pill_x, y + 1.5, pill_w, 5.2))
			canvas.draw_string(font, Vector2(pill_x + (pill_w - sw) * 0.5, y + (5.7 if d_fs == 4 else 5.3)), tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, d_fs, Color.WHITE)
			pill_x += pill_w + 1.2
			drawn_dbl.append(tag_txt)
	_last_drawn_type_pills[("doubles_player_%d" if is_player_side else "doubles_enemy_%d") % slot_idx] = drawn_dbl
	if is_highlighted:
		_last_drawn_type_pills["player" if is_player_side else "enemy"] = drawn_dbl

	# Compact Classic Poké Ball party indicators right above Slot 0's HP bar in 2v2 when horizontal room permits!
	if slot_idx == 0:
		var dbl_ball_space := row1_r - (pill_x + 1.5)
		if is_player_side:
			var dp_cnt: int = mini(6, GameState.party.size())
			var dp_need := float(dp_cnt) * 5.2 + 0.8
			if dp_cnt > 0 and dbl_ball_space >= dp_need:
				var dbx := row1_r - dp_need + 2.4
				for dpi in range(dp_cnt):
					var dm: Dictionary = GameState.party[dpi]
					var dalive: bool = int(dm.get("hp", 0)) > 0 and not bool(dm.get("is_egg", false))
					_draw_mini_pokeball(canvas, Vector2(dbx + float(dpi) * 5.2, y + 4.1), dalive, str(dm.get("caught_ball_id", "poke_ball")), 4.8)
		else:
			var de_total: int = maxi(2, _trainer_roster.size())
			var de_cnt: int = mini(6, de_total)
			var de_need := float(de_cnt) * 5.2 + 0.8
			if de_cnt > 0 and dbl_ball_space >= de_need:
				var de_alive: int = 0
				if is_instance_valid(pb_engine):
					for def_f in pb_engine.enemy_fighters:
						if is_instance_valid(def_f) and def_f.is_alive():
							de_alive += 1
				de_alive += maxi(0, battle_controller.enemy_roster_remaining)
				var debx := row1_r - de_need + 2.4
				for dei in range(de_cnt):
					_draw_mini_pokeball(canvas, Vector2(debx + float(dei) * 5.2, y + 4.1), dei < de_alive, "poke_ball", 4.8)

	_draw_text_shadow(canvas, font, Vector2(rx - lv_w, y + 6.1), lv_txt, HORIZONTAL_ALIGNMENT_RIGHT, lv_w, 4, Color(0.96, 0.84, 0.48))

	var max_v := maxf(1.0, float(b.max_hp))
	var ratio := clampf(float(b.hp) / max_v, 0.0, 1.0)
	var trail_r := clampf(trail_hp / max_v, 0.0, 1.0)
	var hp_pct := int(round(ratio * 100.0))
	if b.hp > 0 and hp_pct < 1:
		hp_pct = 1
	var hp_col := Color(0.20, 0.88, 0.44) if ratio > 0.5 else (Color(0.98, 0.76, 0.18) if ratio > 0.22 else Color(0.95, 0.26, 0.24))
	var bar_x := (x + 19.0) if is_player_side else (x + 5.0)
	var bar_w := (rx - bar_x) - 21.0
	_draw_segmented_hp_bar(canvas, bar_x, y + 9.2, bar_w, 4.0, ratio, trail_r, hp_col, 1)
	_draw_text_shadow(canvas, font, Vector2(bar_x + bar_w + 1.5, y + 13.0), "%d%%" % hp_pct, HORIZONTAL_ALIGNMENT_RIGHT, 19.5, 4, Color(0.92, 0.95, 1.0))

	var port_c := Vector2(x + port_r + 0.5, y + h * 0.5) if is_player_side else Vector2(x + total_w - port_r - 0.5, y + h * 0.5)
	_draw_circular_portrait_badge(canvas, port_c, port_r, b, border_col, not is_player_side)


func _draw_story_trio_boss_triad_bar_on(canvas: CanvasItem, font: Font, x: float, y: float) -> void:
	## Story-Only 1v3 Trio Fusion Boss Carved-Basalt & Aged-Bronze Triad Plate (153x38.5px):
	## Displays 3 separate independent HP bars (Left Head, Center Core, Right Head)
	## with active [Q] target highlight and shattered KO states.
	if not is_instance_valid(pb_engine):
		return
	var total_w: float = 153.0
	var total_h: float = 38.5
	_draw_beveled_plate(
		canvas,
		Rect2(x, y, total_w, total_h),
		false,
		Color(0.102, 0.106, 0.125, 0.96), # Carved Basalt (#1A1B20)
		Color("#8C6239"),                 # Aged Bronze Border
		Color("#E0522C")                  # Volcanic Crimson-Amber Edge Relief
	)
	# Subtle amber-gold corner rivets matching Carved-Basalt Kindle Map motif
	var rivet_col := Color("#F4A236")
	canvas.draw_rect(Rect2(x + 2.5, y + 2.2, 1.5, 1.5), rivet_col)
	canvas.draw_rect(Rect2(x + total_w - 5.2, y + 2.2, 1.5, 1.5), rivet_col)
	canvas.draw_rect(Rect2(x + total_w - 5.2, y + total_h - 3.6, 1.5, 1.5), rivet_col)

	# Triad Title Header Strip + Carved [Q] LOCK Pill
	_draw_text_shadow(canvas, font, Vector2(x + 6.5, y + 6.9), _trio_boss_title.left(20), HORIZONTAL_ALIGNMENT_LEFT, 106.0, 5, Color("#F4C462"))
	var q_pill := Rect2(x + total_w - 41.0, y + 1.6, 35.0, 6.4)
	canvas.draw_rect(q_pill, Color(0.068, 0.072, 0.092, 0.92), true)
	canvas.draw_rect(q_pill, Color("#8C6239"), false, 0.8)
	_draw_text_shadow(canvas, font, Vector2(q_pill.position.x, y + 6.5), "[TAB] TGT" if is_turn_based_mode() else "[Q] LOCK", HORIZONTAL_ALIGNMENT_CENTER, q_pill.size.x, 4, Color("#F4D484"))
	canvas.draw_line(Vector2(x + 5.0, y + 8.9), Vector2(x + total_w - 5.0, y + 8.9), Color(0.549, 0.384, 0.224, 0.78), 0.9)

	# 3 Separate Independent Boss Part HP Bars (Left Head, Center Core, Right Head)
	var row_start_y := y + 10.8
	var row_step := 8.9
	for si in range(mini(3, pb_engine.enemy_fighters.size())):
		var ef := pb_engine.enemy_fighters[si]
		if not is_instance_valid(ef) or not is_instance_valid(ef.battler):
			continue
		var b := ef.battler
		var ry := row_start_y + float(si) * row_step
		var is_ko := (b.hp <= 0 or b.state == ArenaBattler.State.FAINT)
		var is_tgt := (si == pb_engine.targeted_enemy_slot and not is_ko)
		var primary_t := str(b.types[0]) if not b.types.is_empty() else "Dragon"
		var tc := _hud_type_color(primary_t)

		# Active target row highlight ribbon (Carved Amber-Gold focus frame)
		if is_tgt:
			canvas.draw_rect(Rect2(x + 4.5, ry - 0.8, total_w - 9.0, 7.6), Color(0.957, 0.635, 0.212, 0.16), true)
			canvas.draw_rect(Rect2(x + 4.5, ry - 0.8, total_w - 9.0, 7.6), Color("#F4A236"), false, 0.8)

		# Mini type-color marker bar on left of row
		canvas.draw_rect(Rect2(x + 6.0, ry + 0.5, 2.5, 5.0), Color(0.28, 0.26, 0.30, 0.75) if is_ko else tc)

		var role_txt := _trio_boss_role_labels[si] if si < _trio_boss_role_labels.size() else ("PART %d" % (si + 1))
		var lbl_col := Color(0.52, 0.48, 0.54) if is_ko else (Color("#FFE9A8") if is_tgt else Color("#EDE4CF"))
		_draw_text_shadow(canvas, font, Vector2(x + 10.5, ry + 5.1), role_txt.left(11), HORIZONTAL_ALIGNMENT_LEFT, 48.0, 4, lbl_col)

		var bar_x := x + 58.0
		var bar_w := 69.0
		var max_v := maxf(1.0, float(b.max_hp))
		var ratio := clampf(float(b.hp) / max_v, 0.0, 1.0)
		var trail_r := clampf(ef.hp_trail / max_v, 0.0, 1.0)
		var hp_pct := int(round(ratio * 100.0))
		if b.hp > 0 and hp_pct < 1:
			hp_pct = 1
		var hp_col := Color(0.96, 0.52, 0.20) if si == 1 else (Color(0.24, 0.88, 0.46) if ratio > 0.5 else (Color(0.98, 0.76, 0.18) if ratio > 0.22 else Color(0.95, 0.26, 0.24)))
		_draw_segmented_hp_bar(canvas, bar_x, ry + 0.9, bar_w, 4.2, ratio, trail_r, hp_col, 4)

		var pct_txt := "KO" if is_ko else ("%d%%" % hp_pct)
		var pct_col := Color(0.84, 0.34, 0.32) if is_ko else Color("#F6EED9")
		_draw_text_shadow(canvas, font, Vector2(bar_x + bar_w + 1.5, ry + 5.1), pct_txt, HORIZONTAL_ALIGNMENT_RIGHT, 19.5, 4, pct_col)


func _draw_trio_boss_body_lock_reticle_on(canvas: CanvasItem, font: Font) -> void:
	## Projects a crisp pulsing [Q] LOCK targeting reticle directly over the locked head
	## (LEFT HEAD, CENTER CORE, or RIGHT HEAD) on the 3-headed Apex Fossil Triad Kaiju!
	if not is_instance_valid(pb_engine) or not is_instance_valid(hd2d_stage):
		return
	var tgt := pb_engine.get_targeted_enemy_fighter()
	if not is_instance_valid(tgt) or not tgt.is_alive():
		return
	var wp := tgt.get_target_focus_world_pos()
	var sp := hd2d_stage.project_fighter_screen_pos(Vector2(wp.x, wp.z), wp.y)
	var pulse := sin(_anim_time * 7.5) * 1.1
	var rad := 10.2 + pulse
	var arm := 4.4
	var col_outer := Color("#F4B83A")
	var col_inner := Color("#FF4C2B")
	var shadow_c := Color(0.04, 0.03, 0.06, 0.82)

	# 4 Crisp Carved-Gold Targeting Corner Brackets anchored directly around the locked Kaiju head!
	for corner in [
		[Vector2(-rad, -rad), Vector2(arm, 0.0), Vector2(0.0, arm)],
		[Vector2(rad, -rad), Vector2(-arm, 0.0), Vector2(0.0, arm)],
		[Vector2(-rad, rad), Vector2(arm, 0.0), Vector2(0.0, -arm)],
		[Vector2(rad, rad), Vector2(-arm, 0.0), Vector2(0.0, -arm)],
	]:
		var p0: Vector2 = sp + (corner[0] as Vector2)
		var p1: Vector2 = p0 + (corner[1] as Vector2)
		var p2: Vector2 = p0 + (corner[2] as Vector2)
		canvas.draw_line(p0 + Vector2(0.7, 0.7), p1 + Vector2(0.7, 0.7), shadow_c, 1.5)
		canvas.draw_line(p0 + Vector2(0.7, 0.7), p2 + Vector2(0.7, 0.7), shadow_c, 1.5)
		canvas.draw_line(p0, p1, col_outer, 1.25)
		canvas.draw_line(p0, p2, col_outer, 1.25)

	# Subtle diamond center lock-on crosshair
	var d_r := 2.8
	var d_pts := PackedVector2Array([
		sp + Vector2(0.0, -d_r),
		sp + Vector2(d_r, 0.0),
		sp + Vector2(0.0, d_r),
		sp + Vector2(-d_r, 0.0),
		sp + Vector2(0.0, -d_r),
	])
	canvas.draw_polyline(d_pts, col_inner, 0.9, true)

	# Compact carved-basalt "[Q] <HEAD>" micro-tag tucked cleanly beneath the reticle
	var slot_i: int = tgt.slot_index
	var part_lbl := _trio_boss_role_labels[slot_i] if (slot_i >= 0 and slot_i < _trio_boss_role_labels.size()) else "LOCKED"
	var tag := ("[TAB] %s" if is_turn_based_mode() else "[Q] %s") % part_lbl
	var tag_w := maxf(30.0, ceilf(font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 3).x) + 6.0)
	var tag_rect := Rect2(sp.x - tag_w * 0.5, sp.y + rad + 2.0, tag_w, 6.4)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.102, 0.106, 0.125, 0.94)
	sb.border_color = Color("#8C6239")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.draw(canvas.get_canvas_item(), tag_rect)
	var t_sw := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 3).x
	canvas.draw_string(font, Vector2(tag_rect.position.x + (tag_w - t_sw) * 0.5, tag_rect.position.y + 5.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 3, Color("#FFE8A0"))


func _draw_move_banners_on(canvas: CanvasItem, font: Font) -> void:
	## Sleek Angled Move Banners sliding cleanly beneath each side's Top Broadcast Header & Stat Strip ("EMBER!").
	var is_multi := is_instance_valid(pb_engine) and pb_engine.is_multi_enemy_format()
	var default_base_y := 56.0 if is_multi else 36.0
	if is_instance_valid(triple_boss_controller) and triple_boss_controller.is_active() and not is_turn_based_mode():
		default_base_y = 61.0
	for side_i in range(2):
		_move_banner_rects[side_i] = Rect2()
		var mb: Dictionary = _move_banners[side_i]
		if mb.is_empty():
			continue
		var side_strip_y := (_player_stat_strip_bottom_y + 2.5) if side_i == 0 else (_enemy_stat_strip_bottom_y + 16.5)
		var base_y := maxf(default_base_y, side_strip_y)
		if is_instance_valid(battle_hud) and battle_hud.has_active_form_badge(side_i == 0):
			base_y = maxf(base_y, 56.0 if side_i == 0 else 66.0)
		# Keep Move Banner cleanly clear beneath any visible carved-bronze Ability Proc Toast on the same side!
		if is_instance_valid(battle_hud):
			var toast_rect := battle_hud.get_visible_ability_toast_rect(side_i == 0)
			if toast_rect.has_area():
				base_y = maxf(base_y, toast_rect.end.y + 2.0)
		var life: float = float(mb.get("life", 0.0))
		var max_life: float = maxf(0.01, float(mb.get("max_life", 1.45)))
		var elapsed := max_life - life
		var slide_in := clampf(elapsed / 0.12, 0.0, 1.0)
		var ease_in := 1.0 - pow(1.0 - slide_in, 3.0)
		var fade_out := clampf(life / 0.26, 0.0, 1.0)
		var alpha := minf(lerpf(0.35, 1.0, ease_in), fade_out)
		if alpha <= 0.02:
			continue

		var txt: String = str(mb.get("text", "ATTACK!"))
		var mv_type: String = str(mb.get("type", "NORMAL"))
		var mv_cat: String = str(mb.get("cat", "PHYS")).left(4)
		var col: Color = mb.get("col", Color(0.96, 0.68, 0.20)) as Color
		var is_left := (side_i == 0)
		var pill_w := maxf(24.0, ceilf(font.get_string_size(mv_type, HORIZONTAL_ALIGNMENT_LEFT, -1, 5).x) + 6.0)
		var category_w := maxf(19.0, ceilf(font.get_string_size(mv_cat, HORIZONTAL_ALIGNMENT_LEFT, -1, 5).x) + 4.0)
		var name_size := 7
		var name_w := ceilf(font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x)
		var bw := clampf(pill_w + name_w + category_w + 25.0, 86.0, 172.0)
		var text_avail := bw - pill_w - category_w - 25.0
		if name_w > text_avail:
			name_size = 6
		var bh := 15.0
		var slide_off := (1.0 - ease_in) * 20.0
		if TrainerSettings != null and TrainerSettings.calm_camera:
			slide_off = 0.0
		var rest_x := 16.0 if is_left else (368.0 - bw)
		var bx := rest_x - slide_off if is_left else rest_x + slide_off
		if is_instance_valid(battle_hud):
			base_y = battle_hud.get_center_banner_clearance(Rect2(rest_x, base_y, bw, bh))
		_move_banner_rects[side_i] = Rect2(bx, base_y, bw, bh)
		var skew := 5.0

		# Angled parallelogram dark-obsidian ribbon + vibrant Type-colored badge & leading slash!
		var pts := PackedVector2Array([
			Vector2(bx + (0.0 if is_left else skew), base_y),
			Vector2(bx + bw, base_y),
			Vector2(bx + bw - (skew if is_left else 0.0), base_y + bh),
			Vector2(bx, base_y + bh),
		])
		var sh_pts := PackedVector2Array()
		for p in pts:
			sh_pts.append(p + Vector2(0.0, 1.2))
		canvas.draw_colored_polygon(sh_pts, Color(0.0, 0.0, 0.0, 0.48 * alpha))
		canvas.draw_colored_polygon(pts, Color(0.05, 0.07, 0.13, 0.94 * alpha))

		# Vibrant Type-color leading accent slash
		var acc_pts := PackedVector2Array([
			Vector2(bx, base_y),
			Vector2(bx + 4.5, base_y),
			Vector2(bx + 3.0, base_y + bh),
			Vector2(bx, base_y + bh),
		]) if is_left else PackedVector2Array([
			Vector2(bx + bw - 4.5, base_y),
			Vector2(bx + bw, base_y),
			Vector2(bx + bw, base_y + bh),
			Vector2(bx + bw - 3.0, base_y + bh),
		])
		canvas.draw_colored_polygon(acc_pts, Color(col.r, col.g, col.b, 0.98 * alpha))

		var closed := PackedVector2Array(pts)
		closed.append(pts[0])
		canvas.draw_polyline(closed, Color(col.r, col.g, col.b, 0.88 * alpha), 1.0, true)

		# Crisp elemental type micro-pill + category badge + bold move name
		var pill_x := (bx + 7.0) if is_left else (bx + bw - pill_w - 7.0)
		var pill_rect := Rect2(pill_x, base_y + 2.5, pill_w, 9.0)
		canvas.draw_rect(pill_rect, Color(col.r, col.g, col.b, 0.92 * alpha))
		canvas.draw_rect(pill_rect, Color(1.0, 0.98, 0.90, 0.55 * alpha), false, 0.8)
		var type_ink := Color("#171923") if col.get_luminance() >= 0.38 else Color("#FFF9EF")
		type_ink.a = alpha
		canvas.draw_string(font, Vector2(pill_x, base_y + 9.5).round(), mv_type, HORIZONTAL_ALIGNMENT_CENTER, pill_w, 5, type_ink)

		var cat_col := Color("#FF9458") if mv_cat == "PHYS" else (Color("#68D8FF") if mv_cat == "SPEC" else Color("#C8D4E6"))
		var cat_x := (bx + bw - category_w - 8.0) if is_left else (bx + 8.0)
		var tx := (pill_x + pill_w + 5.0) if is_left else (cat_x + category_w + 5.0)
		var align := HORIZONTAL_ALIGNMENT_LEFT if is_left else HORIZONTAL_ALIGNMENT_RIGHT
		_draw_text_shadow(canvas, font, Vector2(tx, base_y + 11.0), txt, align, text_avail, name_size, Color(1.0, 0.98, 0.94, alpha))
		_draw_text_shadow(canvas, font, Vector2(cat_x, base_y + 10.0), mv_cat, HORIZONTAL_ALIGNMENT_CENTER, category_w, 5, Color(cat_col.r, cat_col.g, cat_col.b, alpha))


func _clear_banner_space(bounds: Rect2, occupied: Array[Rect2]) -> Rect2:
	for step in range(occupied.size() + 1):
		var next_y := bounds.position.y
		if is_instance_valid(battle_hud):
			next_y = battle_hud.get_center_banner_clearance(bounds)
		for taken in occupied:
			if taken.has_area() and taken.grow(2.0).intersects(bounds):
				next_y = maxf(next_y, taken.end.y + 2.0)
		if is_equal_approx(next_y, bounds.position.y):
			break
		bounds.position.y = next_y
	return bounds


# Keep each popup close to the hit. Prefer the original column, then try either
# shoulder if a stack would put it behind the move buttons.
func _place_hit_notice(rect: Rect2, occupied: Array[Rect2], bottom: float) -> Rect2:
	var origin := rect.position
	var side_step := rect.size.x * 0.5 + 24.0
	for dx in [0.0, -side_step, side_step]:
		rect.position.x = clampf(origin.x + float(dx), 4.0, 380.0 - rect.size.x)
		rect.position.y = clampf(origin.y, 58.0, bottom - rect.size.y)
		var candidate := _clear_banner_space(rect, occupied)
		if candidate.end.y <= bottom:
			return candidate
	rect.position = Vector2(clampf(origin.x, 4.0, 380.0 - rect.size.x), 58.0)
	var above := _clear_banner_space(rect, occupied)
	return above if above.end.y <= bottom else Rect2()


func _draw_trainer_callouts_on(canvas: CanvasItem, font: Font) -> void:
	_trainer_callout_rects.fill(Rect2())
	## Crisp pixel-art Trainer Speech Callout Bubbles floating next to the sideline trainers ("Ember!")!
	if not is_instance_valid(hd2d_stage):
		return
	var occupied := _move_banner_rects.duplicate()
	if is_instance_valid(battle_hud):
		occupied.append(battle_hud.get_visible_ability_toast_rect(true))
		occupied.append(battle_hud.get_visible_ability_toast_rect(false))
	for side_i in range(2):
		var tc: Dictionary = _trainer_callouts[side_i]
		if tc.is_empty():
			continue
		var life: float = float(tc.get("life", 0.0))
		var max_life: float = maxf(0.01, float(tc.get("max_life", 1.20)))
		var elapsed := max_life - life
		var pop_in := clampf(elapsed / 0.10, 0.0, 1.0)
		var fade_out := clampf(life / 0.25, 0.0, 1.0)
		var a := minf(lerpf(0.35, 1.0, pop_in), fade_out)
		if a <= 0.02:
			continue

		var is_player := (side_i == 0)
		var anchor := hd2d_stage.project_trainer_screen_pos(is_player)
		var txt: String = str(tc.get("text", "\"Go!\""))
		var col: Color = tc.get("col", Color(0.98, 0.78, 0.28)) as Color
		var bw := clampf(font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 5).x + 12.0, 34.0, 82.0)
		var bh := 11.5
		var bob_y := -sin(pop_in * PI * 0.5) * 3.0
		var bx := clampf(anchor.x + (8.0 if is_player else -bw - 8.0), 8.0, 376.0 - bw)
		var by := clampf(anchor.y - 16.0 + bob_y, 59.0, 146.0)
		# Include the speech pointer and shadow. Omit flavor if it would reach the controls.
		var bounds := _clear_banner_space(Rect2(bx - 3.0, by - 2.0, bw + 6.0, bh + 6.0), occupied)
		if bounds.end.y > 164.0:
			continue
		by = bounds.position.y + 2.0
		_trainer_callout_rects[side_i] = bounds
		occupied.append(bounds)

		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.07, 0.09, 0.15, 0.92 * a)
		sb.border_color = Color(col.r, col.g, col.b, 0.92 * a)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(4)
		sb.anti_aliasing = true
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42 * a)
		sb.shadow_size = 2
		sb.draw(canvas.get_canvas_item(), Rect2(bx, by, bw, bh))

		# Tiny speech pointer tail directed cleanly toward the sideline trainer
		var tail_x := (bx + 5.0) if is_player else (bx + bw - 5.0)
		var tip_x := (bx - 2.5) if is_player else (bx + bw + 2.5)
		var tail_pts := PackedVector2Array([
			Vector2(tail_x, by + bh - 0.5),
			Vector2(tail_x + (5.0 if is_player else -5.0), by + bh - 0.5),
			Vector2(tip_x, by + bh + 3.5),
		])
		canvas.draw_colored_polygon(tail_pts, Color(0.07, 0.09, 0.15, 0.92 * a))
		canvas.draw_line(tail_pts[0], tail_pts[2], Color(col.r, col.g, col.b, 0.90 * a), 1.0)
		canvas.draw_line(tail_pts[1], tail_pts[2], Color(col.r, col.g, col.b, 0.90 * a), 1.0)
		_draw_text_shadow(canvas, font, Vector2(bx, by + 8.3), txt, HORIZONTAL_ALIGNMENT_CENTER, bw, 5, Color(1.0, 0.97, 0.88, a))


func _draw_pb_kinetic_overlays(font: Font) -> void:
	_draw_pb_kinetic_overlays_on(self, font)


func _draw_pb_kinetic_overlays_on(canvas: CanvasItem, font: Font) -> void:
	# 1. Subtle Manga Radial Impact Speedlines on Super-Effective Crits & K.O.s
	if _speedline_timer > 0.0:
		var a := clampf(_speedline_timer / 0.28, 0.0, 1.0) * 0.20
		var c := Vector2(192.0, 110.0)
		for si in range(24):
			var ang := float(si) * (TAU / 24.0) + _anim_time * 1.4
			var r_in := 76.0 + float(si % 3) * 14.0
			var r_out := 230.0
			canvas.draw_line(c + Vector2(cos(ang), sin(ang)) * r_in, c + Vector2(cos(ang), sin(ang)) * r_out, Color(1.0, 0.95, 0.78, a), 1.2)

	# 2. Bold 8-Direction Pixel-Outlined Floating Combat Numbers, Green Heals & Angled Effectiveness Callouts!
	var outline_dirs: Array[Vector2] = [
		Vector2(-1.2, 0.0), Vector2(1.2, 0.0), Vector2(0.0, -1.2), Vector2(0.0, 1.2),
		Vector2(-0.9, -0.9), Vector2(0.9, -0.9), Vector2(-0.9, 0.9), Vector2(0.9, 0.9),
	]
	var occupied := _move_banner_rects.duplicate()
	occupied.append_array(_trainer_callout_rects)
	var tri_arena := is_instance_valid(triple_boss_controller) and triple_boss_controller.is_active() and not is_turn_based_mode()
	if tri_arena:
		occupied.append(Rect2(0, 0, 384, 58))
	if is_instance_valid(battle_hud):
		occupied.append(battle_hud.get_visible_ability_toast_rect(true))
		occupied.append(battle_hud.get_visible_ability_toast_rect(false))
	# Reserve the knockout first so the last damage number cannot obscure it.
	var bottom := 143.0 if tri_arena else 179.0
	var stamps: Array[Rect2] = []
	for ks in _ko_stamps:
		var anchor: Vector2 = ks["pos"]
		var stamp := _place_hit_notice(Rect2(anchor - Vector2(28, 18), Vector2(56, 23)), occupied, bottom)
		stamps.append(stamp)
		occupied.append(stamp)
	for pop in _floating_popups:
		var p: Vector2 = pop["pos"] as Vector2
		var txt: String = str(pop["text"])
		var col: Color = pop["col"] as Color
		var sz: int = int(pop["size"])
		var style: String = str(pop.get("style", "damage"))
		var max_l: float = maxf(0.01, float(pop["max_life"]))
		var life: float = float(pop["life"])
		var elapsed := max_l - life
		var pop_sc := lerpf(1.36, 1.0, clampf(elapsed / 0.12, 0.0, 1.0))
		var a := clampf((life / max_l) * 2.2, 0.0, 1.0)
		var out_c := Color(0.03, 0.04, 0.08, a)

		var rot_rad := deg_to_rad(float(pop.get("angle_deg", 0.0)))
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x + 10.0
		var th := float(sz) + 3.5
		# Reserve peak scale throughout the animation, including numeric hits.
		var w := (tw + (6.0 if style == "effectiveness" else 0.0)) * 1.36
		var h := (th + absf(sin(rot_rad)) * tw + 4.0) * 1.36
		var bounds := _place_hit_notice(Rect2(p.x - w * 0.5, p.y - h * 0.7, w, h), occupied, bottom)
		if not bounds.has_area():
			continue
		p = bounds.position + Vector2(w * 0.5, h * 0.7)
		occupied.append(bounds)
		canvas.draw_set_transform(p, rot_rad, Vector2(pop_sc, pop_sc))
		if style == "effectiveness":
			var pill_pts := PackedVector2Array([
				Vector2(-tw * 0.5 + 2.5, -th * 0.72),
				Vector2(tw * 0.5 + 2.5, -th * 0.72),
				Vector2(tw * 0.5 - 2.5, th * 0.28),
				Vector2(-tw * 0.5 - 2.5, th * 0.28),
			])
			canvas.draw_colored_polygon(pill_pts, Color(0.04, 0.05, 0.10, 0.86 * a))
			var cl := PackedVector2Array(pill_pts)
			cl.append(pill_pts[0])
			canvas.draw_polyline(cl, Color(col.r, col.g, col.b, 0.92 * a), 1.0, true)
		for off in outline_dirs:
			canvas.draw_string(font, off - Vector2(56.0, 0.0), txt, HORIZONTAL_ALIGNMENT_CENTER, 112, sz, out_c)
		canvas.draw_string(font, Vector2(-56.0, 0.0), txt, HORIZONTAL_ALIGNMENT_CENTER, 112, sz, Color(col.r, col.g, col.b, a))
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 2b. Ball-Specific Send-Out Release Burst VFX
	for br in _ball_release_rings:
		CaptureSequence.draw_ball_fx_ring(canvas, br)
	for bp in _ball_release_particles:
		CaptureSequence.draw_ball_fx_particle(canvas, bp)

	# 3. PB Ranked Dramatic Comic "K.O.!" Stamp over Fainted Fighters
	for index in stamps.size():
		if not stamps[index].has_area():
			continue
		var ks := _ko_stamps[index]
		var p := stamps[index].position + Vector2(28, 18)
		var a := clampf(float(ks["life"]) / maxf(0.01, float(ks["max_life"])) * 2.2, 0.0, 1.0)
		for off in [Vector2(-1.5, -1.5), Vector2(1.5, -1.5), Vector2(-1.5, 1.5), Vector2(1.5, 1.5)]:
			canvas.draw_string(font, p + off - Vector2(36.0, 0.0), "K.O.!", HORIZONTAL_ALIGNMENT_CENTER, 72, 16, Color(0.04, 0.04, 0.08, a))
		canvas.draw_string(font, p - Vector2(36.0, 0.0), "K.O.!", HORIZONTAL_ALIGNMENT_CENTER, 72, 16, Color(1.0, 0.26, 0.18, a))


func _hud_type_color(type_name: String) -> Color:
	match type_name.strip_edges().to_lower():
		"fire": return Color(0.92, 0.34, 0.16)
		"water": return Color(0.18, 0.58, 0.94)
		"grass": return Color(0.22, 0.72, 0.30)
		"electric": return Color(0.90, 0.72, 0.12)
		"rock": return Color(0.64, 0.52, 0.30)
		"ground": return Color(0.76, 0.58, 0.28)
		"dragon": return Color(0.44, 0.28, 0.88)
		"steel": return Color(0.48, 0.56, 0.66)
		"dark": return Color(0.28, 0.24, 0.34)
		"ice": return Color(0.26, 0.78, 0.88)
		"flying": return Color(0.46, 0.62, 0.90)
		"fighting": return Color(0.78, 0.24, 0.22)
		"poison": return Color(0.62, 0.26, 0.74)
		"psychic": return Color(0.90, 0.32, 0.56)
		_: return Color(0.44, 0.48, 0.56)


func open_battle_options_menu() -> OptionsMenu:
	if is_instance_valid(_settings_dropdown):
		_settings_dropdown.visible = false
		set_battle_pause_reason("settings_dropdown", false)
	if is_instance_valid(_battle_options_menu):
		return _battle_options_menu
	var opt_ps := ResourceLoader.load("res://ui/options_menu.tscn") as PackedScene
	_battle_options_menu = (opt_ps.instantiate() as OptionsMenu) if opt_ps != null else OptionsMenu.new()
	_battle_options_menu.open_on_tab(OptionsMenu.Tab.BATTLE)
	set_battle_pause_reason("battle_options", true)
	_battle_options_menu.closed.connect(func() -> void:
		_battle_options_menu = null
		set_battle_pause_reason("battle_options", false)
		_refresh_pb_control_buttons()
	)
	add_child(_battle_options_menu)
	return _battle_options_menu


# ==============================================================================
# Centralized Ref-Counted Battle Pause & Switch-In Combat Freeze
# ==============================================================================

const BallExchange := preload("res://scripts/hd2d/ball_exchange.gd")


func _can_stage_exchange() -> bool:
	return is_inside_tree() and DisplayServer.get_name() != "headless" and is_instance_valid(hd2d_stage) and is_instance_valid(pb_engine)


func _ball_for(f: BattleFighterNode) -> String:
	if f.is_player() and f.party_index >= 0 and f.party_index < GameState.party.size():
		return str(GameState.party[f.party_index].get("caught_ball_id", "poke_ball"))
	if not f.is_player():
		var idx := _trainer_roster_idx if f.slot_index == 0 else int(f.get_meta("roster_idx", f.slot_index))
		if idx >= 0 and idx < _trainer_roster.size():
			return str(_trainer_roster[idx].get("caught_ball_id", "poke_ball"))
	return "poke_ball"


func _voice_for(f: BattleFighterNode) -> Dictionary:
	var b := f.battler
	var data: Dictionary = {}
	if f.is_player() and b.party_index >= 0 and b.party_index < GameState.party.size():
		data = GameState.party[b.party_index].duplicate()
	elif not f.is_player():
		if f.slot_index == 0:
			data = _active_enemy_dict.duplicate()
		elif f.slot_index < _enemy_slot_dicts.size():
			data = _enemy_slot_dicts[f.slot_index].duplicate()
	data["species_id"] = b.species_id
	data["current_form_id"] = b.current_form_id
	return data


func _ordered_trainer_entry() -> bool:
	return _can_stage_exchange() and preserve_capture_mode == null and not pb_engine.is_story_trio_boss() and (
		str(_battle_context.get("mode", "")) == "trainer" or not _trainer_roster.is_empty())


func _start_opening_cries() -> void:
	if not _can_stage_exchange() or preserve_capture_mode != null:
		return
	if _ordered_trainer_entry():
		# Hide both leads before the first rendered frame, including in doubles.
		# A switch timer alone can expire midway through a long cry.
		_trainer_opening = true
		var leads: Array[BattleFighterNode] = []
		for side in [pb_engine.enemy_fighters, pb_engine.player_fighters]:
			for fighter: BattleFighterNode in side:
				if is_instance_valid(fighter) and fighter.is_alive():
					fighter.set_absorbed_into_ball(true)
					leads.append(fighter)
		if is_turn_based_mode():
			classic_turn_controller.hide()
		for lead in leads:
			if not is_inside_tree() or _battle_over:
				break
			await _present_entry(lead, 0.0, true, true)
		_trainer_opening = false
		if is_inside_tree() and not _battle_over and is_turn_based_mode():
			classic_turn_controller.show()
		return
	var delay := 0.0
	for f in pb_engine.get_all_fighters():
		if not is_instance_valid(f) or not f.is_alive():
			continue
		if not f.is_player() and (is_instance_valid(triple_boss_intro_cutin) or pb_engine.is_story_trio_boss()):
			continue
		# A wild encounter is already in the field. Only trainers throw a ball.
		var throw_ball := f.is_player() or not _trainer_roster.is_empty()
		_present_entry(f, delay, throw_ball, true)
		delay += 0.42


func _recall(f: BattleFighterNode, ball_id: String, caption: String) -> void:
	if not _can_stage_exchange() or not is_instance_valid(f):
		return
	trigger_switch_pause(caption, BallExchange.RETURN_SEC + 0.12, false, true)
	if TrainerSettings.battle_animations_enabled:
		BallExchange.new().start(hd2d_stage, f, f.is_player(), ball_id, true)
	f.set_absorbed_into_ball(true)
	AudioManager.play_sfx("ui_cancel", 0.05, -4.5)


func _present_entry(f: BattleFighterNode, delay := 0.0, throw_ball := true, opening := false) -> void:
	if not _can_stage_exchange() or not is_instance_valid(f) or not f.is_alive():
		return
	var gen := f.field_generation
	var caption := "GO, %s!" % f.battler.display_name.to_upper() if f.is_player() else "HERE COMES %s!" % f.battler.display_name.to_upper()
	var ordered := opening and _trainer_opening
	if opening and not ordered:
		caption = "GET READY!"
	var animate := throw_ball and TrainerSettings.battle_animations_enabled and (ordered or not is_turn_based_mode())
	if animate:
		f.set_absorbed_into_ball(true)
	# Extend the gate again on the actual cry frame, even on a slow machine.
	trigger_switch_pause(caption, SWITCH_IN_PAUSE_SEC if ordered else delay + (BallExchange.THROW_SEC if animate else 0.0) + SWITCH_IN_PAUSE_SEC, false, true)
	if opening and animate:
		# Start the throw on a rendered battle frame, outside the scene loading tick.
		await get_tree().process_frame
		if not is_inside_tree() or _battle_over or not is_instance_valid(f) or f.field_generation != gen:
			return
	if delay > 0.0:
		await get_tree().create_timer(delay, false, false, true).timeout
		if not is_inside_tree() or _battle_over or not is_instance_valid(f) or f.field_generation != gen:
			return
	if animate:
		BallExchange.new().start(hd2d_stage, f, f.is_player(), _ball_for(f), false)
		AudioManager.play_sfx("orb_throw", 0.02, -3.0, "SFX_BATTLE")
		await get_tree().create_timer(BallExchange.THROW_SEC, false, false, true).timeout
		if not is_inside_tree() or _battle_over or not is_instance_valid(f) or f.field_generation != gen:
			return
		f.set_absorbed_into_ball(false)
		trigger_ball_release_vfx(f.is_player(), f.slot_index, _ball_for(f))
	elif ordered:
		f.set_absorbed_into_ball(false)
	if not f.is_alive():
		return
	if f.battler.is_shiny and throw_ball:
		_trigger_shiny_entrance(f.is_player(), f.slot_index)
	var voice: AudioStreamPlayer
	if opening and AnomalyVariantDB.is_valid_variant(f.battler.anomaly_variant):
		if ordered:
			voice = AnomalyAudioManager.play_anomaly_cry(f.battler.species_id, f.battler.anomaly_variant)
	else:
		voice = AudioManager.play_cry(_voice_for(f), 0.72 if f.battler.is_alpha else 1.0)
	trigger_switch_pause(caption, SWITCH_IN_PAUSE_SEC, false, true)
	if ordered and not f.is_player():
		# Follow actual playback, including pitch changes. The SFX pool can
		# reuse a voice or stop a stream without emitting finished.
		var stream := voice.stream if is_instance_valid(voice) else null
		var remaining := clampf(stream.get_length() / maxf(0.1, voice.pitch_scale) + 0.25, 0.5, 6.0) if stream else 0.5
		await get_tree().create_timer(0.32, false, false, true).timeout
		while is_inside_tree() and not _battle_over and remaining > 0.32 and is_instance_valid(voice) and voice.stream == stream and voice.playing:
			await get_tree().create_timer(0.04, false, false, true).timeout
			remaining -= 0.04
		if is_inside_tree() and not _battle_over:
			await get_tree().create_timer(0.14, false, false, true).timeout


func _request_partner_change(idx: int) -> bool:
	if not _can_stage_exchange() or is_turn_based_mode():
		return battle_controller.request_manual_switch(true, idx)
	if is_battle_paused() or _faint_transition_in_progress or not battle_controller.can_manual_switch(true, idx):
		return false
	_recall_then_switch(idx)
	return true


func _recall_then_switch(idx: int) -> void:
	var f := pb_engine.player_fighters[0]
	_recall(f, _ball_for(f), "COME BACK, %s!" % player_battler.display_name.to_upper())
	await get_tree().create_timer(BallExchange.RETURN_SEC, false, false, true).timeout
	if not is_inside_tree() or _battle_over:
		return
	if not battle_controller.request_manual_switch(true, idx):
		f.set_absorbed_into_ball(false)
		_clear_switch_pause()
		return
	_rebuild_bench_switch_strip()



func _setup_battle_pause_helpers() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if not is_instance_valid(_pause_input_proxy):
		var proxy := _BattlePauseInputProxy.new()
		proxy.name = "BattlePauseInputProxy"
		proxy.owner_arena = self
		add_child(proxy)
		_pause_input_proxy = proxy

	if not is_instance_valid(_switch_pause_banner):
		var layer_nd := CanvasLayer.new()
		layer_nd.name = "SwitchPauseBannerLayer"
		layer_nd.layer = 78
		layer_nd.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(layer_nd)

		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_TOP_WIDE)
		center.offset_top = 62.0
		center.offset_bottom = 80.0
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer_nd.add_child(center)

		_switch_pause_banner = PanelContainer.new()
		_switch_pause_banner.name = "SwitchPauseBanner"
		_switch_pause_banner.visible = false
		_switch_pause_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_switch_pause_banner.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#1A1B20")
		sb.border_color = Color("#F4A236")
		sb.set_border_width_all(1)
		sb.border_width_bottom = 2
		sb.set_corner_radius_all(3)
		sb.anti_aliasing = false
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		_switch_pause_banner.add_theme_stylebox_override("panel", sb)
		center.add_child(_switch_pause_banner)

		_switch_pause_lbl = Label.new()
		_switch_pause_lbl.name = "SwitchPauseLabel"
		_switch_pause_lbl.text = "PAUSED  •  SWITCHING..."
		var pf := MesozoicUIStyle.get_pixel_font()
		if pf != null:
			_switch_pause_lbl.add_theme_font_override("font", pf)
		_switch_pause_lbl.add_theme_font_size_override("font_size", 6)
		_switch_pause_lbl.add_theme_color_override("font_color", Color("#FFE28A"))
		_switch_pause_banner.add_child(_switch_pause_lbl)

	if not is_instance_valid(_top_paused_badge):
		var top_p_layer := CanvasLayer.new()
		top_p_layer.name = "BattleTopPausedBadgeLayer"
		top_p_layer.layer = 86
		top_p_layer.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(top_p_layer)

		var top_c := CenterContainer.new()
		top_c.set_anchors_preset(Control.PRESET_TOP_WIDE)
		top_c.offset_top = 2.0
		top_c.offset_bottom = 14.0
		top_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_p_layer.add_child(top_c)

		_top_paused_badge = PanelContainer.new()
		_top_paused_badge.name = "BattleTopPausedBadge"
		_top_paused_badge.visible = false
		_top_paused_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_top_paused_badge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var psb := StyleBoxFlat.new()
		psb.bg_color = Color("#1A1B20")
		psb.border_color = Color("#F4A236")
		psb.set_border_width_all(1)
		psb.set_corner_radius_all(2)
		psb.anti_aliasing = false
		psb.content_margin_left = 6
		psb.content_margin_right = 6
		psb.content_margin_top = 1
		psb.content_margin_bottom = 1
		_top_paused_badge.add_theme_stylebox_override("panel", psb)
		top_c.add_child(_top_paused_badge)

		var plbl := Label.new()
		plbl.name = "BattleTopPausedLabel"
		plbl.text = "PAUSED"
		var pf2 := MesozoicUIStyle.get_pixel_font()
		if pf2 != null:
			plbl.add_theme_font_override("font", pf2)
		plbl.add_theme_font_size_override("font_size", 5)
		plbl.add_theme_color_override("font_color", Color("#FFE28A"))
		_top_paused_badge.add_child(plbl)


func set_battle_pause_reason(reason: String, paused: bool) -> void:
	if reason.is_empty():
		return
	if paused:
		_pause_reasons[reason] = true
	else:
		_pause_reasons.erase(reason)
	var any_paused: bool = not _pause_reasons.is_empty()
	if is_inside_tree() and get_tree() != null:
		get_tree().paused = any_paused
	var inline_paused_only: bool = (
		_pause_reasons.size() == 1
		and (_pause_reasons.has("tutorial") or _pause_reasons.has("swap_wheel") or _pause_reasons.has("triple_boss_intro") or _pause_reasons.has("controls_help"))
	)
	if is_instance_valid(_top_paused_badge):
		_top_paused_badge.visible = any_paused and not inline_paused_only


func _build_live_catch_context() -> Dictionary:
	var roll_ctx: Dictionary = _battle_context.duplicate(true)
	roll_ctx["elapsed_sec"] = _battle_elapsed_sec
	roll_ctx["battle_elapsed_sec"] = _battle_elapsed_sec
	if is_turn_based_mode():
		roll_ctx["is_turn_based"] = true
		roll_ctx["turn_based_turn"] = classic_turn_controller.turn_number
		roll_ctx["turns_elapsed"] = maxi(0, classic_turn_controller.turn_number - 1)
	var w_str := "clear"
	if GameState != null:
		match GameState.active_weather:
			GameState.Weather.SUN: w_str = "sun"
			GameState.Weather.RAIN: w_str = "rain"
			GameState.Weather.SANDSTORM: w_str = "sandstorm"
			GameState.Weather.SNOW: w_str = "snow"
			_:
				w_str = str(GameState.current_weather) if not str(GameState.current_weather).is_empty() else "clear"
	roll_ctx["weather"] = w_str
	roll_ctx["habitat_id"] = str(_battle_context.get("habitat_id", GameState.current_habitat_id if GameState != null else ""))
	if is_instance_valid(player_battler):
		roll_ctx["player_level"] = player_battler.level
		roll_ctx["active_player_level"] = player_battler.level
		roll_ctx["player_species_id"] = player_battler.species_id
		roll_ctx["active_player_species_id"] = player_battler.species_id
		if _active_party_idx >= 0 and _active_party_idx < GameState.party.size():
			var g_str := str(GameState.party[_active_party_idx].get("gender", "M"))
			roll_ctx["player_gender"] = g_str
			roll_ctx["active_player_gender"] = g_str
	if back_strike_catch_mult > 1.01:
		roll_ctx["is_back_strike"] = true
	return roll_ctx


func get_selected_ball_id() -> String:
	var owned := CaptureSystem.get_available_orbs()
	if owned.is_empty():
		_selected_ball_id = "poke_ball"
		return _selected_ball_id
	var cur_norm := PokeBallDatabase.normalize_ball_id(_selected_ball_id) if not _selected_ball_id.is_empty() else ""
	for od in owned:
		if str(od["canonical_id"]) == cur_norm or str(od["orb_id"]) == _selected_ball_id:
			_selected_ball_id = str(od["orb_id"])
			return _selected_ball_id
	_selected_ball_id = str(owned[0]["orb_id"])
	return _selected_ball_id


func get_live_catch_chance_info(ball_id: String = "") -> Dictionary:
	var use_id := ball_id if not ball_id.is_empty() else get_selected_ball_id()
	var can_stun := is_enemy_stunned_for_catch and stun_to_catch_timer > 0.0
	if not is_instance_valid(enemy_battler):
		return { "chance": 0.0, "pct": 0, "color": CaptureSystem.get_catch_chance_color(0), "ball_id": PokeBallDatabase.normalize_ball_id(use_id) }
	return CaptureSystem.estimate_catch_chance(
		enemy_battler.hp,
		enemy_battler.max_hp,
		enemy_battler.status,
		enemy_battler.species_id,
		enemy_battler.level,
		use_id,
		_build_live_catch_context(),
		_catch_orb_throws_used == 0,
		can_stun,
		force_guaranteed_catch or bool(_battle_context.get("tutorial_guaranteed_catch", false))
	)


func get_live_catch_chance_pct(ball_id: String = "") -> int:
	return int(get_live_catch_chance_info(ball_id).get("pct", 0))


func cycle_selected_ball(step: int = 1) -> Dictionary:
	var owned := CaptureSystem.get_available_orbs()
	if owned.is_empty():
		_set_log("No Pokeballs left in your Bag!")
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", -0.04, -4.5)
		return {}
	var cur_id := get_selected_ball_id()
	var cur_idx := 0
	for i in range(owned.size()):
		if str(owned[i]["orb_id"]) == cur_id or str(owned[i]["canonical_id"]) == PokeBallDatabase.normalize_ball_id(cur_id):
			cur_idx = i
			break
	var next_idx := posmod(cur_idx + step, owned.size())
	var chosen: Dictionary = owned[next_idx]
	_selected_ball_id = str(chosen["orb_id"])
	_refresh_ball_quick_throw_slot()
	_refresh_quick_heal_slot()
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.04, -3.5)
	var pct := get_live_catch_chance_pct(_selected_ball_id)
	_set_log("Ball: %s (x%d)  •  CATCH: %d%%" % [str(chosen["name"]), int(chosen["count"]), pct])
	return chosen


func _refresh_ball_quick_throw_slot() -> void:
	if not is_instance_valid(_catch_btn) or not _catch_btn.visible:
		return
	var owned := CaptureSystem.get_available_orbs()
	var active_id := get_selected_ball_id()
	var active_cnt: int = 0
	var active_name: String = PokeBallDatabase.get_display_name(active_id)
	for od in owned:
		if str(od["orb_id"]) == active_id or str(od["canonical_id"]) == PokeBallDatabase.normalize_ball_id(active_id):
			active_cnt = int(od["count"])
			active_name = str(od["name"])
			break
	var info := get_live_catch_chance_info(active_id)
	var pct: int = int(info.get("pct", 0))
	var rate_col: Color = info.get("color", Color("#F4A236")) as Color
	if is_instance_valid(_catch_icon_rect):
		var b_ico := PokeBallDatabase.get_ball_icon(active_id, 10, false)
		if b_ico != null:
			_catch_icon_rect.texture = b_ico
	if is_instance_valid(_catch_qty_lbl):
		_catch_qty_lbl.text = "x%d" % active_cnt
		_catch_qty_lbl.add_theme_color_override("font_color", Color("#F6EED9") if active_cnt > 0 else Color("#A06060"))
	_catch_btn.text = "%d%%" % pct if active_cnt > 0 else "0%"
	_catch_btn.add_theme_color_override("font_color", rate_col if active_cnt > 0 else Color("#8C6A6A"))
	var catch_state := CaptureSystem.can_throw_orb(_battle_context)
	var allowed := bool(catch_state.get("allowed", false))
	_catch_btn.disabled = (not allowed) or (active_cnt <= 0)
	if allowed:
		_catch_btn.tooltip_text = "[T] Throw %s (x%d • CATCH: %d%%) | [V] / Scroll: Cycle Ball | [O]: All Balls" % [active_name, active_cnt, pct]


func open_battle_summary(party_idx: int = -1) -> CreatureSummaryPopup:
	if _battle_over or GameState == null or GameState.party.is_empty():
		return null
	if is_instance_valid(_battle_summary_popup):
		return _battle_summary_popup
	if is_instance_valid(_settings_dropdown):
		_settings_dropdown.visible = false
		set_battle_pause_reason("settings_dropdown", false)
	var idx := party_idx if (party_idx >= 0 and party_idx < GameState.party.size()) else clampi(_active_party_idx, 0, GameState.party.size() - 1)
	set_battle_pause_reason("battle_summary", true)
	_battle_summary_popup = CreatureSummaryPopup.new()
	_battle_summary_popup.name = "BattleCreatureSummaryPopup"
	_battle_summary_popup.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	_battle_summary_popup.setup(idx, null, false, true)
	_battle_summary_popup.closed.connect(func() -> void:
		_battle_summary_popup = null
		set_battle_pause_reason("battle_summary", false)
	)
	add_child(_battle_summary_popup)
	if AudioManager != null:
		AudioManager.play_sfx("menu_open", 0.0, -3.0)
	return _battle_summary_popup


func open_battle_bag(initial_pocket: int = -1) -> BagPopup:
	if _battle_over or GameState == null:
		return null
	if is_turn_based_mode() and is_instance_valid(classic_turn_controller) and (classic_turn_controller.is_executing_turn or classic_turn_controller.is_forced_faint_switch()):
		return null
	if is_instance_valid(_battle_bag_popup):
		return _battle_bag_popup
	if is_instance_valid(_settings_dropdown):
		_settings_dropdown.visible = false
		set_battle_pause_reason("settings_dropdown", false)
	var catch_ok := bool(CaptureSystem.can_throw_orb(_battle_context).get("allowed", false))
	var is_simulated_comp := GameState.is_simulated_battle(_battle_context)
	var is_competitive_battle := bool(_battle_context.get("is_battle_tower", false)) or bool(_battle_context.get("is_dojo_training", false)) or is_simulated_comp
	var bal_cfg := BalanceConfig.get_active()
	var med_cap: int = maxi(1, bal_cfg.battle_bag_medicine_cap) if bal_cfg != null else 3
	set_battle_pause_reason("battle_bag", true)
	_battle_bag_popup = BagPopup.new()
	_battle_bag_popup.name = "BattleBagPopup"
	_battle_bag_popup.in_battle_mode = true
	_battle_bag_popup.battle_can_catch = catch_ok
	_battle_bag_popup.battle_medicine_allowed = not is_competitive_battle
	_battle_bag_popup.battle_medicine_cap = med_cap
	_battle_bag_popup.battle_medicine_uses_left = 0 if is_competitive_battle else (-1 if is_turn_based_mode() else maxi(0, med_cap - _battle_bag_med_uses))
	_battle_bag_popup.battle_medicine_cooldown_left = 0.0 if is_turn_based_mode() else _battle_bag_med_cd
	var block_txt := ""
	if bool(_battle_context.get("is_battle_tower", false)):
		block_txt = "NO BAG ITEMS IN BATTLE TOWER"
	elif bool(_battle_context.get("is_dojo_training", false)):
		block_txt = "NO BAG ITEMS IN RANKED DOJO"
	elif bool(_battle_context.get("is_battle_factory", false)):
		block_txt = "NO BAG ITEMS IN BATTLE FACTORY"
	elif bool(_battle_context.get("is_warden_tournament", false)) or bool(_battle_context.get("is_catch_evolve", false)):
		block_txt = "NO BAG ITEMS IN TOURNAMENT"
	elif is_simulated_comp:
		block_txt = "NO BAG ITEMS IN SIMULATED BOUT"
	_battle_bag_popup.battle_medicine_block_reason = block_txt
	_battle_bag_popup.battle_catch_chance_provider = Callable(self, "get_live_catch_chance_pct")
	_battle_bag_popup.battle_catch_info_provider = Callable(self, "get_live_catch_chance_info")
	if is_turn_based_mode() and is_instance_valid(classic_turn_controller):
		_battle_bag_popup.battle_pp_restore_check = Callable(classic_turn_controller, "party_member_needs_pp")
	if is_instance_valid(enemy_battler):
		_battle_bag_popup.battle_target_info = {
			"name": enemy_battler.display_name,
			"species_id": enemy_battler.species_id,
			"level": enemy_battler.level,
			"hp": enemy_battler.hp,
			"max_hp": maxi(1, enemy_battler.max_hp),
			"hp_ratio": clampf(float(enemy_battler.hp) / float(maxi(1, enemy_battler.max_hp)), 0.0, 1.0),
			"status": enemy_battler.status,
			"is_first_throw": (classic_turn_controller.turn_number <= 1) if is_turn_based_mode() else (_catch_orb_throws_used == 0),
			"is_stun_catch": is_enemy_stunned_for_catch and stun_to_catch_timer > 0.0,
		}
	_battle_bag_popup.active_pocket = initial_pocket if initial_pocket >= 0 else (1 if catch_ok else 0)
	_battle_bag_popup.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	_battle_bag_popup.item_used.connect(func(iid: String, p_idx: int) -> void:
		var clean_iid := iid.strip_edges().to_lower()
		var used_non_orb := p_idx >= 0 and not GameState.is_orb_item(clean_iid)
		if used_non_orb:
			_battle_bag_med_uses += 1
			if not is_turn_based_mode():
				var b_cfg := BalanceConfig.get_active()
				_battle_bag_med_cd = b_cfg.battle_bag_medicine_cooldown_sec if b_cfg != null else 8.0
				var rec_sec: float = b_cfg.battle_bag_medicine_recovery_sec if b_cfg != null else 0.65
				if is_instance_valid(pb_engine):
					var pf := pb_engine.get_focused_player_fighter()
					if is_instance_valid(pf) and pf.is_alive():
						pf.set_fighter_state(BattleFighterNode.FighterState.RECOVERY, rec_sec)
		# Sync ALL active player battlers whose party_index matches p_idx (1v1 AND 2v2 Doubles!)
		var synced_battlers: Array[ArenaBattler] = []
		if p_idx == _active_party_idx and is_instance_valid(player_battler) and _active_party_idx >= 0 and _active_party_idx < GameState.party.size():
			player_battler.sync_from_party(_active_party_idx)
			_player_hp_trail = float(player_battler.hp)
			_on_player_hp_changed_audio_check(player_battler.hp, player_battler.max_hp)
			synced_battlers.append(player_battler)
		if is_instance_valid(pb_engine):
			for pf_s in pb_engine.player_fighters:
				if is_instance_valid(pf_s) and is_instance_valid(pf_s.battler) and pf_s.battler.party_index == p_idx and not synced_battlers.has(pf_s.battler):
					pf_s.battler.sync_from_party(p_idx)
					synced_battlers.append(pf_s.battler)
		if is_turn_based_mode():
			for sb in synced_battlers:
				classic_turn_controller.on_battler_vitals_synced(sb)
			var used_med_spec: Dictionary = GameState.RECOVERY_ITEMS.get(clean_iid, {}) as Dictionary
			if (clean_iid == "amber_elixir" or bool(used_med_spec.get("restores_pp", false))) and p_idx >= 0:
				classic_turn_controller.restore_all_pp_for_party(p_idx)
		_rebuild_bench_switch_strip()
		_refresh_ball_quick_throw_slot()
		_refresh_quick_heal_slot()
		if is_instance_valid(_battle_bag_popup):
			_battle_bag_popup.close_popup()
		if used_non_orb and is_turn_based_mode():
			classic_turn_controller.call_deferred("on_player_bag_item_used", clean_iid, p_idx)
		elif used_non_orb:
			play_battle_item_vfx(true, clean_iid, 0)
	)
	_battle_bag_popup.ball_throw_requested.connect(func(ball_id: String) -> void:
		_battle_bag_popup = null
		set_battle_pause_reason("battle_bag", false)
		_selected_ball_id = ball_id
		_refresh_ball_quick_throw_slot()
		_refresh_quick_heal_slot()
		call_deferred("throw_capture_orb", ball_id)
	)
	_battle_bag_popup.closed.connect(func() -> void:
		_battle_bag_popup = null
		set_battle_pause_reason("battle_bag", false)
		_refresh_ball_quick_throw_slot()
		_refresh_quick_heal_slot()
	)
	add_child(_battle_bag_popup)
	if AudioManager != null:
		AudioManager.play_sfx("menu_open", 0.0, -3.0)
	return _battle_bag_popup


func open_battle_party() -> void:
	if _battle_over:
		return
	if is_turn_based_mode() and is_instance_valid(classic_turn_controller):
		if not classic_turn_controller.is_executing_turn:
			classic_turn_controller._open_party_menu(classic_turn_controller.is_forced_faint_switch())
		return
	if is_instance_valid(tactical_swap_wheel):
		tactical_swap_wheel.open_wheel(_active_party_idx, enemy_battler, _awaiting_faint_switch)


func is_battle_paused() -> bool:
	return _trainer_opening or (not _pause_reasons.is_empty()) or (_switch_pause_timer > 0.0)


func is_switch_pause_active() -> bool:
	return _trainer_opening or _switch_pause_timer > 0.0


func clear_all_battle_pauses() -> void:
	_pause_reasons.clear()
	_clear_switch_pause()
	# Results and dialogue still need input, but a real-time partner must
	# not keep taking burn, poison or field damage while the player reads.
	if _battle_over:
		if is_instance_valid(pb_engine):
			pb_engine.battle_active = false
		_apply_combat_freeze_state(true)
	if is_instance_valid(_top_paused_badge):
		_top_paused_badge.visible = false
	if is_instance_valid(_battle_bag_popup):
		_battle_bag_popup.queue_free()
		_battle_bag_popup = null
	if is_instance_valid(_battle_summary_popup):
		_battle_summary_popup.queue_free()
		_battle_summary_popup = null
	if is_inside_tree() and get_tree() != null:
		get_tree().paused = false


func _apply_combat_freeze_state(frozen: bool) -> void:
	frozen = frozen or _battle_over
	if is_instance_valid(player_battler):
		player_battler.combat_paused = frozen
	if is_instance_valid(enemy_battler):
		enemy_battler.combat_paused = frozen
	if is_instance_valid(pb_engine):
		pb_engine.exchange_locked = frozen
		for f in pb_engine.get_all_fighters():
			if is_instance_valid(f) and is_instance_valid(f.battler):
				f.battler.combat_paused = frozen
	if is_instance_valid(arena_environment):
		arena_environment.combat_paused = frozen
	if is_instance_valid(battle_hud):
		battle_hud.combat_paused = frozen


func trigger_switch_pause(label_or_name: String = "", duration_sec: float = SWITCH_IN_PAUSE_SEC, force_in_headless: bool = false, is_full_text: bool = false) -> void:
	if _battle_over or duration_sec <= 0.0 or is_turn_based_mode():
		return
	if not force_in_headless and DisplayServer.get_name() == "headless":
		return
	_switch_pause_timer = maxf(_switch_pause_timer, duration_sec)
	_apply_combat_freeze_state(true)
	if is_instance_valid(_switch_pause_banner) and is_instance_valid(_switch_pause_lbl):
		if is_full_text and not label_or_name.is_empty():
			_switch_pause_lbl.text = label_or_name
		elif not label_or_name.is_empty():
			_switch_pause_lbl.text = "GO, %s!" % label_or_name.to_upper()
		else:
			_switch_pause_lbl.text = "SWITCHING..."
		_switch_pause_banner.visible = true


func _clear_switch_pause() -> void:
	_switch_pause_timer = 0.0
	_apply_combat_freeze_state(false)
	if is_instance_valid(_switch_pause_banner):
		_switch_pause_banner.visible = false


class _BattlePauseInputProxy extends Node:
	var owner_arena: ArenaBattleScene = null

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _unhandled_input(event: InputEvent) -> void:
		if not is_instance_valid(owner_arena):
			return
		# Allow closing Controls Help, Field Rules drawer, or Settings Dropdown via [H]/[F]/[ESC] even while paused!
		if owner_arena._pause_reasons.has("controls_help"):
			var close_h := event.is_action_pressed("ui_cancel")
			if not close_h and event is InputEventKey:
				var hk := event as InputEventKey
				if hk.pressed and not hk.echo and hk.keycode in [KEY_H, KEY_ESCAPE]:
					close_h = true
			elif not close_h and event is InputEventJoypadButton:
				var hjb := event as InputEventJoypadButton
				if hjb.pressed and hjb.button_index == JOY_BUTTON_B:
					close_h = true
			if close_h:
				owner_arena.set_battle_controls_help_visible(false)
				get_viewport().set_input_as_handled()
				return
		if owner_arena._pause_reasons.has("settings_dropdown") and event.is_action_pressed("ui_cancel"):
			if is_instance_valid(owner_arena._settings_dropdown):
				owner_arena._settings_dropdown.visible = false
			owner_arena.set_battle_pause_reason("settings_dropdown", false)
			get_viewport().set_input_as_handled()
			return
		if owner_arena._pause_reasons.has("battle_summary"):
			var close_sum := false
			if event is InputEventKey:
				var sk := event as InputEventKey
				close_sum = sk.pressed and not sk.echo and sk.keycode == KEY_I
			elif event is InputEventJoypadButton:
				var sjb := event as InputEventJoypadButton
				close_sum = sjb.pressed and sjb.button_index == JOY_BUTTON_BACK
			if close_sum and is_instance_valid(owner_arena._battle_summary_popup):
				var vp_sum := get_viewport()
				if vp_sum != null:
					vp_sum.set_input_as_handled()
				owner_arena._battle_summary_popup.close_popup()
				return
		if owner_arena._pause_reasons.has("battle_bag"):
			var close_bag := false
			if event is InputEventKey:
				var bagk := event as InputEventKey
				close_bag = bagk.pressed and not bagk.echo and bagk.keycode == KEY_B
			if close_bag and is_instance_valid(owner_arena._battle_bag_popup):
				var vp_bag := get_viewport()
				if vp_bag != null:
					vp_bag.set_input_as_handled()
				owner_arena._battle_bag_popup.close_popup()
				return
		if owner_arena._pause_reasons.has("ball_wheel"):
			var close_bw := event.is_action_pressed("ui_cancel")
			if not close_bw and event is InputEventKey:
				var bk := event as InputEventKey
				if bk.pressed and not bk.echo and bk.keycode in [KEY_O, KEY_ESCAPE]:
					close_bw = true
			if close_bw:
				if is_instance_valid(owner_arena.battle_hud):
					owner_arena.battle_hud.toggle_orb_wheel(0)
				else:
					owner_arena.set_battle_pause_reason("ball_wheel", false)
				get_viewport().set_input_as_handled()
				return
		if owner_arena._pause_reasons.has("field_rules"):
			var close_hit := event.is_action_pressed("ui_cancel")
			if not close_hit and event is InputEventKey:
				var k := event as InputEventKey
				if k.pressed and not k.echo and k.keycode in [KEY_F, KEY_ESCAPE]:
					close_hit = true
			elif not close_hit and event is InputEventJoypadButton:
				var fjb := event as InputEventJoypadButton
				if fjb.pressed and fjb.button_index in [JOY_BUTTON_LEFT_STICK, JOY_BUTTON_B]:
					close_hit = true
			if close_hit:
				if is_instance_valid(owner_arena.battle_hud):
					owner_arena.battle_hud.toggle_field_rules_drawer(0)
				else:
					owner_arena.set_battle_pause_reason("field_rules", false)
				get_viewport().set_input_as_handled()


func _build_battle_controls_help_overlay(parent_root: Control) -> void:
	if not is_instance_valid(parent_root):
		return
	_controls_help_overlay = PanelContainer.new()
	_controls_help_overlay.name = "BattleControlsHelpOverlay"
	_controls_help_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	_controls_help_overlay.visible = false
	_controls_help_overlay.z_index = 40
	_controls_help_overlay.set_anchors_preset(Control.PRESET_CENTER)
	_controls_help_overlay.offset_left = -132.0
	_controls_help_overlay.offset_right = 132.0
	_controls_help_overlay.offset_top = -54.0
	_controls_help_overlay.offset_bottom = 44.0
	_controls_help_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_controls_help_overlay.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_basalt_9slice(6, 5, false))
	parent_root.add_child(_controls_help_overlay)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	_controls_help_overlay.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 4)
	vb.add_child(hdr)

	var title_lbl := Label.new()
	title_lbl.text = "BATTLE CONTROLS GUIDE  (PAUSED)"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	title_lbl.add_theme_font_size_override("font_size", 6)
	title_lbl.add_theme_color_override("font_color", Color("#FFE28A"))
	title_lbl.add_theme_color_override("font_outline_color", Color("#0E0C12"))
	title_lbl.add_theme_constant_override("outline_size", 1)
	hdr.add_child(title_lbl)

	var preset_btn := _make_util_btn("PRESET: STANDARD", Color("#1D2330"), Color("#4CE6FF"))
	preset_btn.name = "BattleControlsPresetCycleBtn"
	preset_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	preset_btn.custom_minimum_size = Vector2(74.0, 11.0)
	preset_btn.add_theme_font_size_override("font_size", 4)
	preset_btn.pressed.connect(func() -> void:
		if TrainerSettings != null:
			TrainerSettings.cycle_control_preset(true)
			preset_btn.text = "PRESET: %s" % TrainerSettings.get_control_preset_label()
			_refresh_controls_help_text()
	)
	hdr.add_child(preset_btn)

	var close_btn := _make_util_btn("CLOSE [ESC]", Color("#241914"), Color("#F4A236"))
	close_btn.name = "BattleControlsHelpCloseBtn"
	close_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	close_btn.custom_minimum_size = Vector2(46.0, 11.0)
	close_btn.add_theme_font_size_override("font_size", 4)
	close_btn.pressed.connect(func() -> void: set_battle_controls_help_visible(false))
	hdr.add_child(close_btn)

	var div := ColorRect.new()
	div.color = Color("#8C6239")
	div.custom_minimum_size = Vector2(0.0, 1.0)
	vb.add_child(div)

	_controls_help_body = RichTextLabel.new()
	_controls_help_body.name = "BattleControlsHelpBody"
	_controls_help_body.bbcode_enabled = true
	_controls_help_body.fit_content = false
	_controls_help_body.scroll_active = false
	_controls_help_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_controls_help_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_controls_help_body.add_theme_font_override("normal_font", BattleHUD.get_display_font())
	_controls_help_body.add_theme_font_override("bold_font", MesozoicUIStyle.get_title_font())
	_controls_help_body.add_theme_font_size_override("normal_font_size", 5)
	_controls_help_body.add_theme_font_size_override("bold_font_size", 5)
	_controls_help_body.add_theme_color_override("default_color", Color("#F4EBD6"))
	vb.add_child(_controls_help_body)
	_refresh_controls_help_text()


func _refresh_controls_help_text() -> void:
	if not is_instance_valid(_controls_help_body):
		return
	if is_instance_valid(_controls_help_overlay):
		var pbtn_tb := _controls_help_overlay.find_child("BattleControlsPresetCycleBtn", true, false) as Button
		if is_instance_valid(pbtn_tb):
			pbtn_tb.visible = not is_turn_based_mode()
	if is_turn_based_mode():
		_controls_help_body.text = (
			"[color=#FFE28A]CLASSIC POKéMON TURN-BASED CONTROLS[/color]\n"
			+ "  [color=#8CE8FF]WASD / Arrows / D-Pad[/color]  Move cursor (Command, Move Grid, Party)\n"
			+ "  [color=#8CE8FF]E / Enter / Space / A[/color]  Confirm selection or advance narration\n"
			+ "  [color=#8CE8FF]1 / 2 / 3 / 4[/color]  Quick-pick Command or Move (1-6 in Party)\n"
			+ "  [color=#8CE8FF]ESC / Backspace / RMB / B[/color]  Back to previous menu\n\n"
			+ "[color=#FFE28A]MEGA, DOUBLES & BATTLE UTILITIES[/color]\n"
			+ "  [color=#8CE8FF]R / Gamepad Y[/color]  Arm Mega Evolution / Ultra Burst / Primal (in Fight)\n"
			+ "  [color=#8CE8FF]Tab[/color]  Cycle Target in 2v2 Doubles / 1v3 Boss   [color=#8CE8FF]B[/color]  Open Bag\n"
			+ "  [color=#8CE8FF]I / BACK[/color]  Summary   [color=#8CE8FF]F / L3[/color]  Field Rules   [color=#8CE8FF]TB[/color]  Live RT Toggle\n"
			+ "[color=#C8B894]Press [H], [F1], or [ESC] to close. Switch TB/RT anytime from top-right![/color]"
		)
		return
	var is_pad := TrainerSettings != null and TrainerSettings.active_input_device == "gamepad"
	if is_pad:
		_controls_help_body.text = (
			"[color=#FFE28A]MOVES & COMBAT[/color]\n"
			+ "  [color=#8CE8FF]Y / X / A / RT[/color]  Use Moves 1-4 (auto-approaches if out of reach)\n"
			+ "  [color=#8CE8FF]Left Stick[/color]  Steer anytime (even in AUTO mode!)   [color=#8CE8FF]R3[/color]  Primal\n"
			+ "  [color=#8CE8FF]B[/color]  Dodge Roll (2 charges)   [color=#8CE8FF]LT[/color]  Guard / Perfect Parry\n\n"
			+ "[color=#FFE28A]SWITCH, CATCH & MENUS[/color]\n"
			+ "  [color=#8CE8FF]LB[/color]  Switch Partner / 2v2 Focus   [color=#8CE8FF]RB[/color]  Cycle Target\n"
			+ "  [color=#8CE8FF]D-Up[/color]  Throw Ball   [color=#8CE8FF]D-Left/Right[/color]  Switch Ball   [color=#8CE8FF]D-Down[/color]  Bag\n"
			+ "  [color=#8CE8FF]START[/color]  Toggle AUTO/MANUAL   [color=#8CE8FF]BACK[/color]  Summary   [color=#8CE8FF]L3[/color]  Field\n"
			+ "[color=#C8B894]Tip: Moves auto-approach if out of reach — zero dead clicks![/color]"
		)
	else:
		var preset_id := TrainerSettings.control_preset if TrainerSettings != null else "standard"
		var preset_lbl := TrainerSettings.get_control_preset_label() if TrainerSettings != null else "STANDARD"
		if is_instance_valid(_controls_help_overlay):
			var pbtn := _controls_help_overlay.find_child("BattleControlsPresetCycleBtn", true, false) as Button
			if is_instance_valid(pbtn):
				pbtn.text = "PRESET: %s" % preset_lbl
		if preset_id == TrainerSettings.PRESET_RH_ARROWS:
			_controls_help_body.text = (
				"[color=#FFE28A]RIGHT-HAND ARROWS PRESET  (ARROWS + LEFT-HAND SKILLS)[/color]\n"
				+ "  [color=#8CE8FF]Arrow Keys / Hold Left-Click[/color]  Steer with Right Hand\n"
				+ "  [color=#8CE8FF]Q / W / E / R (or 1-4 / Click)[/color]  Call Moves 1-4 (auto-approaches!)\n"
				+ "  [color=#8CE8FF]Space / Mid-Click[/color]  Dodge Roll   [color=#8CE8FF]A / Shift / RMB[/color]  Guard & Parry\n\n"
				+ "[color=#FFE28A]BENCH SWITCH, CATCH & MENUS[/color]\n"
				+ "  [color=#8CE8FF]Z / X / C[/color]  Instant Switch Bench 1-3   [color=#8CE8FF]Tab[/color]  Swap Wheel   [color=#8CE8FF]F[/color]  Primal\n"
				+ "  [color=#8CE8FF]T[/color]  Throw Ball   [color=#8CE8FF]V / M[/color]  AUTO/MANUAL   [color=#8CE8FF]O[/color]  All Balls   [color=#8CE8FF]B / P / I[/color]  Bag/Party/Info\n"
				+ "[color=#C8B894]Click [PRESET] above anytime to switch! [F9] Bug Reporter · [H/F1/ESC] Close.[/color]"
			)
		elif preset_id == TrainerSettings.PRESET_RH_TWOHAND:
			_controls_help_body.text = (
				"[color=#FFE28A]RIGHT-HAND TWO-HAND PRESET  (WASD + J/K/L/I HOME ROW)[/color]\n"
				+ "  [color=#8CE8FF]WASD / Arrows[/color]  Steer with Left Hand\n"
				+ "  [color=#8CE8FF]J / K / L / I (or 1-4 / Click)[/color]  Call Moves 1-4 with Right Hand!\n"
				+ "  [color=#8CE8FF]U / Space / Mid-Click[/color]  Dodge Roll   [color=#8CE8FF]O / Shift / RMB[/color]  Guard & Parry\n\n"
				+ "[color=#FFE28A]BENCH SWITCH, CATCH & MENUS[/color]\n"
				+ "  [color=#8CE8FF]7 / 8 / 9[/color]  Instant Switch Bench 1-3   [color=#8CE8FF]Tab[/color]  Swap Wheel   [color=#8CE8FF]P[/color]  Primal\n"
				+ "  [color=#8CE8FF]H[/color]  Throw Ball   [color=#8CE8FF]Y / Scroll[/color]  Cycle Ball   [color=#8CE8FF]M[/color]  AUTO/MANUAL   [color=#8CE8FF]B[/color]  Bag\n"
				+ "[color=#C8B894]Click [PRESET] above anytime to switch! [F9] Bug Reporter · [F1/ESC] Close.[/color]"
			)
		else:
			_controls_help_body.text = (
				"[color=#FFE28A]PB RANKED COMBAT & MOVEMENT  (STANDARD PRESET)[/color]\n"
				+ "  [color=#8CE8FF]1 / 2 / 3 / 4 or Click Card[/color]  Call Move (auto-approaches if out of reach!)\n"
				+ "  [color=#8CE8FF]WASD / Arrows / Hold Left-Click[/color]  Steer anytime (works in AUTO & MANUAL!)\n"
				+ "  [color=#8CE8FF]Space / Q / Mid-Click[/color]  Dodge Roll   [color=#8CE8FF]Shift / G / RMB / E[/color]  Guard & Parry\n\n"
				+ "[color=#FFE28A]BENCH SWITCH, HEAL, CATCH & MENUS[/color]\n"
				+ "  [color=#8CE8FF]5 / U[/color]  Quick-Heal Partner ([color=#8CE8FF]Shift+5 / RMB[/color] Cycle Item)\n"
				+ "  [color=#8CE8FF]Z / X / C[/color]  Instant Switch Bench 1-3   [color=#8CE8FF]Tab[/color]  Swap Wheel / 2v2 Focus   [color=#8CE8FF]R[/color]  Primal\n"
				+ "  [color=#8CE8FF]T[/color]  Throw Ball   [color=#8CE8FF]V / Scroll[/color]  Cycle Ball   [color=#8CE8FF]O[/color]  All Balls   [color=#8CE8FF]M[/color]  AUTO/MANUAL\n"
				+ "  [color=#8CE8FF]B[/color]  Bag   [color=#8CE8FF]P[/color]  Party   [color=#8CE8FF]I[/color]  Summary   [color=#8CE8FF]F[/color]  Field   [color=#8CE8FF]H/F1[/color]  Controls   [color=#8CE8FF]F9[/color]  Bug Chat\n"
				+ "[color=#C8B894]Click [PRESET] above for Right-Handed layouts! Press [H] or [ESC] to resume.[/color]"
			)


func toggle_battle_controls_help() -> void:
	if not is_instance_valid(_controls_help_overlay):
		return
	set_battle_controls_help_visible(not _controls_help_overlay.visible)


func set_battle_controls_help_visible(show_help: bool) -> void:
	if not is_instance_valid(_controls_help_overlay):
		return
	if show_help:
		if is_instance_valid(_settings_dropdown) and _settings_dropdown.visible:
			_settings_dropdown.visible = false
			set_battle_pause_reason("settings_dropdown", false)
		_refresh_controls_help_text()
	_controls_help_overlay.visible = show_help
	set_battle_pause_reason("controls_help", show_help)
	if AudioManager != null:
		AudioManager.play_ui_sfx("cursor" if show_help else "cancel")


func _restore_simulated_vitals_if_needed() -> void:
	if _simulated_vitals_restored or _simulated_vitals_snapshot.is_empty() or GameState == null:
		return
	_simulated_vitals_restored = true
	if is_instance_valid(player_battler) and player_battler.exhibition_level > 0:
		player_battler.party_vitals_restored = true
	var n := mini(_simulated_vitals_snapshot.size(), GameState.party.size())
	for i in range(n):
		var snap: Dictionary = _simulated_vitals_snapshot[i]
		var max_hp := maxi(1, int(GameState.party[i].get("max_hp", 20)))
		# Level-ups and earned HP EVs persist. Keep the same amount of
		# pre-drill damage without reviving a fainted party member.
		var before := int(snap.get("hp", max_hp))
		var growth := max_hp - int(snap.get("max_hp", max_hp))
		GameState.party[i]["hp"] = clampi(before + growth, 1, max_hp) if before > 0 else 0
		GameState.party[i]["status"] = str(snap.get("status", ""))
	GameState.party_changed.emit()
	if is_instance_valid(battle_controller) and battle_controller.defer_reward_save:
		GameState.save_game()


func _apply_side_mode_hud_banner() -> void:
	if not is_instance_valid(battle_hud):
		return
	if bool(_battle_context.get("is_catch_evolve", false)):
		var rname := str(_battle_context.get("tournament_round_name", "QUARTERFINALS")).to_upper()
		var rem := int(_battle_context.get("tournament_remaining", 8))
		battle_hud.set_side_mode_banner("CATCH & EVOLVE · %s · %d LEFT" % [rname, rem], Color("#F4A236"))
	elif bool(_battle_context.get("is_warden_tournament", false)):
		var rname := str(_battle_context.get("tournament_round_name", "QUARTERFINALS")).to_upper()
		var rem := int(_battle_context.get("tournament_remaining", 8))
		battle_hud.set_side_mode_banner("WARDEN CUP · %s · %d LEFT" % [rname, rem], Color("#F4A236"))
	elif bool(_battle_context.get("is_battle_factory", false)):
		var fr := int(_battle_context.get("factory_round", 1))
		var stk := maxi(0, fr - 1)
		battle_hud.set_side_mode_banner("DRAFT RENTAL · FLOOR %d · STREAK %d" % [fr, stk], Color("#58C4E8"))
	elif bool(_battle_context.get("is_battle_tower", false)):
		var tr := int(_battle_context.get("tower_round", 1))
		var stk := maxi(0, tr - 1)
		var tmode := str(_battle_context.get("tower_mode", "standard")).to_lower()
		if tmode == "sudden_death":
			battle_hud.set_side_mode_banner("SUDDEN DEATH · FLOOR %d · STREAK %d · NO HEAL" % [tr, stk], Color("#E05A48"))
		else:
			battle_hud.set_side_mode_banner("BATTLE TOWER · FLOOR %d · STREAK %d" % [tr, stk], Color("#F4A236"))
	elif bool(_battle_context.get("is_dojo_training", false)):
		var tname := str(_battle_context.get("trainer_name", "TRAINING DRILL")).to_upper()
		battle_hud.set_side_mode_banner("BATTLE DOJO · %s" % tname, Color("#52C878"))
	elif bool(_battle_context.get("is_dojo_rematch", false)):
		var lv := int(_battle_context.get("scaled_level", GameState.get_current_level_cap()))
		battle_hud.set_side_mode_banner("BATTLE DOJO · REMATCH · LV.%d" % lv, Color("#F4A236"))
	elif is_expedition_battle:
		var fl := int(_battle_context.get("expedition_floor", 1))
		battle_hud.set_side_mode_banner("DEEP-CORE EXPEDITION · FLOOR %d / 4" % fl, Color("#4CC4D8"))
	else:
		battle_hud.clear_side_mode_banner()


# ==============================================================================
# 3-HEAD TRIPLE FUSION BOSS SYSTEM (ALL 10 TRIPLE FUSIONS)
# ==============================================================================

func _cleanup_triple_fusion_boss() -> void:
	_triple_boss_fusion_id = ""
	if is_instance_valid(pb_engine):
		pb_engine.triple_boss_controller = null
	if is_instance_valid(triple_boss_controller):
		triple_boss_controller.queue_free()
		triple_boss_controller = null
	if is_instance_valid(boss_head_hud):
		boss_head_hud.queue_free()
		boss_head_hud = null
	if is_instance_valid(_triple_boss_unlock_modal_layer):
		_triple_boss_unlock_modal_layer.queue_free()
		_triple_boss_unlock_modal_layer = null
	if is_instance_valid(_triple_boss_vfx_caster):
		_triple_boss_vfx_caster.queue_free()
		_triple_boss_vfx_caster = null
	if is_instance_valid(triple_boss_intro_cutin):
		triple_boss_intro_cutin.kill_all_tweens()
		triple_boss_intro_cutin.queue_free()
		triple_boss_intro_cutin = null
	set_battle_pause_reason("triple_boss_intro", false)
	if is_instance_valid(battle_hud) and battle_hud.has_method("set_triple_boss_hud_mode"):
		battle_hud.set_triple_boss_hud_mode(false)
	if is_instance_valid(_top_right_util_bar):
		_top_right_util_bar.offset_top = 32
		_top_right_util_bar.offset_bottom = 44


func _resolve_triple_boss_fusion_id_from_context() -> String:
	var explicit := str(_battle_context.get("triple_boss_fusion_id", "")).strip_edges().to_lower()
	if not explicit.is_empty() and TripleFusionBossController.has_template(explicit):
		return TriCoreRegistry.resolve_triple_fusion_id(explicit)
	if bool(_battle_context.get("is_triple_fusion_boss", false)):
		var cand := str(_battle_context.get("enemy_species_id", enemy_battler.species_id if is_instance_valid(enemy_battler) else "")).strip_edges().to_lower()
		var resolved := TriCoreRegistry.resolve_triple_fusion_id(cand)
		if not resolved.is_empty() and TripleFusionBossController.has_template(resolved):
			return resolved
	var is_boss_enc := bool(_battle_context.get("is_boss", false)) or bool(_battle_context.get("is_legendary", false))
	if is_boss_enc and is_instance_valid(enemy_battler):
		var resolved_e := TriCoreRegistry.resolve_triple_fusion_id(enemy_battler.species_id)
		if not resolved_e.is_empty() and TripleFusionBossController.has_template(resolved_e):
			return resolved_e
	return ""


func _setup_triple_fusion_boss_if_applicable(enemy_lv: int) -> void:
	_cleanup_triple_fusion_boss()
	var fid := _resolve_triple_boss_fusion_id_from_context()
	if fid.is_empty():
		return

	_triple_boss_fusion_id = fid
	# Unified guardians can use a single battler, even outside a 1v3 formation.
	if is_instance_valid(tactical_swap_wheel):
		tactical_swap_wheel.disable_tab_hotkey = true
	triple_boss_controller = TripleFusionBossController.new()
	triple_boss_controller.name = "TripleFusionBossController"
	add_child(triple_boss_controller)
	var hp_override := int(_battle_context.get("triple_boss_total_hp", 0))
	var explicit_lv := int(_battle_context.get("triple_boss_level_override", 0))
	var resolved_lv := explicit_lv if explicit_lv > 0 else TripleFusionBossController.get_boss_level(fid, enemy_lv)
	triple_boss_controller.configure_boss(fid, resolved_lv, hp_override)
	if hp_override <= 0 and _battle_context.has("guardian_trail"):
		triple_boss_controller.set_turn_health(is_turn_based_mode(), DifficultyManager.get_difficulty_mode(), true)

	if is_instance_valid(pb_engine):
		pb_engine.triple_boss_controller = triple_boss_controller
	if is_instance_valid(enemy_battler):
		enemy_battler.status_heads = triple_boss_controller
		enemy_battler.display_name = triple_boss_controller.boss_name
		enemy_battler.level = triple_boss_controller.boss_level
		enemy_battler.max_hp = triple_boss_controller.get_total_max_hp()
		enemy_battler.hp = triple_boss_controller.get_total_hp()
		enemy_battler.types = [triple_boss_controller.get_active_head_element_type()]
		enemy_battler.hp_changed.emit(enemy_battler.hp, enemy_battler.max_hp)
		_enemy_hp_trail = float(enemy_battler.hp)

	# Connect real-time 3-Head Boss signals
	triple_boss_controller.target_head_changed.connect(_on_triple_boss_target_changed)
	triple_boss_controller.head_cast_requested.connect(_on_triple_boss_head_cast)
	triple_boss_controller.tri_convergence_started.connect(_on_triple_boss_tri_convergence_started)
	triple_boss_controller.tri_convergence_fired.connect(_on_triple_boss_tri_convergence_fired)
	triple_boss_controller.tri_break_started.connect(_on_triple_boss_tri_break_started)
	triple_boss_controller.head_broken.connect(_on_triple_boss_head_broken)
	triple_boss_controller.apex_overdrive_activated.connect(_on_triple_boss_apex_overdrive)
	if AudioManager != null and not triple_boss_controller.apex_overdrive_triggered.is_connected(AudioManager.on_triple_boss_apex_overdrive):
		triple_boss_controller.apex_overdrive_triggered.connect(AudioManager.on_triple_boss_apex_overdrive)
	triple_boss_controller.boss_defeated.connect(_on_triple_boss_all_heads_defeated)

	# Instantiate BossHeadHUD.tscn at top-center
	if ResourceLoader.exists(BOSS_HEAD_HUD_SCENE_PATH):
		var packed := ResourceLoader.load(BOSS_HEAD_HUD_SCENE_PATH) as PackedScene
		if packed != null:
			boss_head_hud = packed.instantiate() as BossHeadHUD
	if boss_head_hud == null:
		boss_head_hud = BossHeadHUD.new()
	boss_head_hud.name = "BossHeadHUD"
	add_child(boss_head_hud)
	boss_head_hud.bind_controller(triple_boss_controller)

	if is_instance_valid(battle_hud):
		if battle_hud.has_method("set_triple_boss_hud_mode"):
			battle_hud.set_triple_boss_hud_mode(true)
		battle_hud.refresh_type_effectiveness_badges()
	if is_instance_valid(_top_right_util_bar):
		var tb_top := 146 if is_turn_based_mode() else 192
		_top_right_util_bar.offset_top = tb_top
		_top_right_util_bar.offset_bottom = tb_top + 12
	# Immediately refresh fighter sprites so the Triple Fusion Boss displays its bespoke sprite at 2.92m boss scale!
	call_deferred("_refresh_sprites")


func _launch_triple_boss_intro_cutin(boss_id: String) -> void:
	## Plays the dramatic 3-Beat Carved-Bronze Boss Intro Cut-In on BattleArena entry,
	## pausing real-time combat and dropping BossHeadHUD in from the top on completion.
	if is_instance_valid(triple_boss_intro_cutin):
		triple_boss_intro_cutin.kill_all_tweens()
		triple_boss_intro_cutin.queue_free()
		triple_boss_intro_cutin = null

	if ResourceLoader.exists(TRIPLE_BOSS_INTRO_CUTIN_SCENE_PATH):
		var packed := ResourceLoader.load(TRIPLE_BOSS_INTRO_CUTIN_SCENE_PATH) as PackedScene
		if packed != null:
			triple_boss_intro_cutin = packed.instantiate() as TripleBossIntroCutIn
	if triple_boss_intro_cutin == null:
		triple_boss_intro_cutin = TripleBossIntroCutIn.new()
	triple_boss_intro_cutin.name = "TripleBossIntroCutIn"
	add_child(triple_boss_intro_cutin)

	set_battle_pause_reason("triple_boss_intro", true)
	if is_instance_valid(boss_head_hud):
		boss_head_hud.visible = false

	_run_triple_boss_intro_cutin_async(boss_id)


func _run_triple_boss_intro_cutin_async(boss_id: String) -> void:
	var cutin := triple_boss_intro_cutin
	if not is_instance_valid(cutin):
		set_battle_pause_reason("triple_boss_intro", false)
		if is_instance_valid(boss_head_hud):
			boss_head_hud.play_drop_in_animation()
		return
	# Drain initial BattleArena 3D scene-load frame spike so Beat 1 animates at smooth 60 FPS!
	if is_inside_tree() and get_tree() != null:
		await get_tree().process_frame
		await get_tree().process_frame
	if not is_instance_valid(cutin):
		set_battle_pause_reason("triple_boss_intro", false)
		return
	await cutin.play_intro(boss_id)
	set_battle_pause_reason("triple_boss_intro", false)
	boss_fight_elapsed_sec = 0.0
	_boss_fight_timer_running = true
	if is_instance_valid(boss_head_hud) and is_instance_valid(triple_boss_controller) and triple_boss_controller.is_active():
		boss_head_hud.play_drop_in_animation()
	if is_instance_valid(cutin):
		cutin.queue_free()
	if triple_boss_intro_cutin == cutin:
		triple_boss_intro_cutin = null


func _on_triple_boss_target_changed(_head_idx: int, head_data: Dictionary) -> void:
	var elem := str(head_data.get("element_type", "Dragon"))
	if is_instance_valid(enemy_battler):
		enemy_battler.types = [elem]
	if is_instance_valid(battle_hud):
		battle_hud.refresh_type_effectiveness_badges()


func _on_triple_boss_head_cast(_head_idx: int, move_id: String, head_data: Dictionary) -> void:
	if _battle_over or not is_instance_valid(pb_engine):
		return
	var mv := MoveDatabase.get_move(move_id)
	if mv != null:
		pb_engine.fire_triple_boss_move(mv, false, str(head_data.get("species_name", "Head")))


func _on_triple_boss_tri_convergence_started(_move_id: String, windup_sec: float, active_heads: Array[int]) -> void:
	if _battle_over or not is_instance_valid(triple_boss_controller):
		return
	var living_heads: Array[String] = []
	for hi in active_heads:
		if hi >= 0 and hi < triple_boss_controller.heads.size():
			var h: Dictionary = triple_boss_controller.heads[hi]
			living_heads.append(str(h.get("head_id", "")).strip_edges().to_lower())
	var b_xz := pb_engine.enemy_pos if is_instance_valid(pb_engine) else Vector2(3.4, 0.0)
	var p_xz := pb_engine.player_pos if is_instance_valid(pb_engine) else Vector2(-3.4, 0.0)
	var boss_scr := hd2d_stage.project_fighter_screen_pos(b_xz, 1.35) if is_instance_valid(hd2d_stage) else Vector2(270.0, 112.0)
	var tgt_scr := hd2d_stage.project_fighter_screen_pos(p_xz, 1.05) if is_instance_valid(hd2d_stage) else Vector2(118.0, 126.0)
	var vfx_layer := MesozoicVFXManager.ensure_vfx_layer(self)
	if not is_instance_valid(_triple_boss_vfx_caster) and is_instance_valid(vfx_layer):
		_triple_boss_vfx_caster = Node2D.new()
		_triple_boss_vfx_caster.name = "TripleBossVFXCasterProxy"
		vfx_layer.add_child(_triple_boss_vfx_caster)
	if is_instance_valid(_triple_boss_vfx_caster):
		_triple_boss_vfx_caster.global_position = boss_scr
	var _unused_w := windup_sec
	# Fire-and-forget asynchronous 3-stage coroutine (never stalls GRD/DDG inputs!)
	MesozoicVFXManager.play_tri_convergence_vfx(triple_boss_controller.fusion_id, _triple_boss_vfx_caster, tgt_scr, living_heads, self)
	_set_log("⚠ TRI-CONVERGENCE CHARGING! PERFECT PARRY [GRD] OR DODGE [DDG]!")
	if AudioManager != null:
		AudioManager.play_sfx("ui_alert", 0.04, -2.0)


func _on_triple_boss_tri_convergence_fired(move_id: String, _active_heads: Array[int]) -> void:
	if _battle_over or not is_instance_valid(pb_engine):
		return
	var mv := MoveDatabase.get_move(move_id)
	if mv != null:
		pb_engine.fire_triple_boss_move(mv, true, triple_boss_controller.boss_name if is_instance_valid(triple_boss_controller) else "Boss")


func _on_triple_boss_tri_break_started(duration_sec: float, counter_kind: String) -> void:
	trigger_hit_stop(0.07)
	var b_xz := pb_engine.enemy_pos if is_instance_valid(pb_engine) else Vector2(3.4, 0.0)
	var boss_scr := hd2d_stage.project_fighter_screen_pos(b_xz, 1.35) if is_instance_valid(hd2d_stage) else Vector2(270.0, 112.0)
	# Immediately cancel Stage 3 Tri-Convergence hazards & erupt golden shatter-burst shockwave!
	MesozoicVFXManager.cancel_tri_convergence_for_tri_break(self, boss_scr)
	_spawn_floating_popup(b_xz, "TRI-BREAK! 1.5× DMG", Color("#7BFFB0"), 9, 1.8, "effectiveness")
	_set_log("✦ %s COUNTER! Boss STAGGERED %.1fs (1.5× DMG)!" % [counter_kind.to_upper(), duration_sec])
	if is_instance_valid(hd2d_stage):
		hd2d_stage.add_shake(0.32, 0.25)


func _on_triple_boss_head_broken(_head_idx: int, head_data: Dictionary, remaining_heads: int) -> void:
	trigger_hit_stop(TripleFusionBossController.HEAD_BREAK_HITSTOP_SEC)
	var b_xz := pb_engine.enemy_pos if is_instance_valid(pb_engine) else Vector2(3.4, 0.0)
	var el := str(head_data.get("element_type", "Fire"))
	var col: Color = MoveDatabase.TYPE_COLORS.get(el, Color("#F4A236")) as Color
	var off: Vector2 = head_data.get("reticle_offset_px", Vector2.ZERO) as Vector2
	MesozoicVFXManager.spawn_basalt_shatter_vfx(self, hd2d_stage, b_xz, off, col)
	if is_instance_valid(hd2d_stage):
		hd2d_stage.add_shake(0.40, 0.28)
		hd2d_stage.spawn_impact_burst(b_xz, col, 1.35, el, Vector2.RIGHT, true)
	if AudioManager != null:
		AudioManager.play_sfx("hit_super", 0.05, 0.0)
	var sp_name := str(head_data.get("species_name", "Head")).to_upper()
	_spawn_floating_popup(b_xz, "%s BROKEN!" % sp_name, Color("#FFE27A"), 9, 1.6, "effectiveness")
	_set_log("💥 HEAD BREAK! %s SHATTERED (%d HEAD%s LEFT)!" % [sp_name, remaining_heads, "" if remaining_heads == 1 else "S"])
	if is_instance_valid(player_battler) and player_battler.has_ability("beast_boost"):
		AbilityManager.trigger_beast_boost(player_battler, "head_break")


signal ultra_rift_entry_finished


func trigger_ultra_rift_entry_vfx() -> void:
	## Runs the asynchronous 3-stage Ultra Rift Entry pixel VFX choreography on the enemy Ultra Beast!
	var b_xz := pb_engine.enemy_pos if is_instance_valid(pb_engine) else Vector2(3.4, 0.0)
	var spawn_scr := hd2d_stage.project_fighter_screen_pos(b_xz, 0.90) if is_instance_valid(hd2d_stage) else (enemy_battler.global_position if is_instance_valid(enemy_battler) else Vector2(266.0, 108.0))
	var companion_bb: Node3D = null
	if is_instance_valid(pb_engine):
		companion_bb = pb_engine.get_targeted_enemy_fighter()
	if not is_instance_valid(companion_bb) and is_instance_valid(hd2d_stage) and not hd2d_stage.enemy_fighters.is_empty():
		companion_bb = hd2d_stage.enemy_fighters[0]
	if not is_instance_valid(companion_bb) and is_instance_valid(hd2d_stage):
		companion_bb = hd2d_stage.enemy_billboard
	await MesozoicVFXManager.play_ultra_rift_entry(_enemy_sprite, spawn_scr, self, companion_bb)
	ultra_rift_entry_finished.emit()


func trigger_beast_boost_surge_vfx(is_player_side: bool, boosted_stat: String, stack_count: int) -> void:
	## Runs the asynchronous 3-stage Beast Boost Stat Surge pixel VFX on the specified side's battler!
	var b := player_battler if is_player_side else enemy_battler
	if not is_instance_valid(b):
		return
	var xz := (pb_engine.player_pos if is_player_side else pb_engine.enemy_pos) if is_instance_valid(pb_engine) else (Vector2(-3.4, 0.0) if is_player_side else Vector2(3.4, 0.0))
	var scr := hd2d_stage.project_fighter_screen_pos(xz, 0.85) if is_instance_valid(hd2d_stage) else b.global_position
	MesozoicVFXManager.play_beast_boost_surge(b, boosted_stat, stack_count, self, scr)


func compute_effective_move_cooldown(base_cooldown: float, battler: Dictionary) -> float:
	return ArenaBattler.compute_effective_move_cooldown(base_cooldown, battler)


func _on_triple_boss_apex_overdrive(_last_head_idx: int, head_data: Dictionary) -> void:
	if is_instance_valid(enemy_battler):
		enemy_battler.is_apex_overdrive = true
	var b_xz := pb_engine.enemy_pos if is_instance_valid(pb_engine) else Vector2(3.4, 0.0)
	var sp_name := str(head_data.get("species_name", "Final Head")).to_upper()
	_spawn_floating_popup(b_xz, "APEX OVERDRIVE! +20% SPD", Color("#FF6A3A"), 9, 1.9, "effectiveness")
	_set_log("🔥 APEX OVERDRIVE! %s surges with crimson-amber fury (+20%% SPD)!" % sp_name)
	if is_instance_valid(enemy_animator):
		enemy_animator.set_overdrive_intensity(true)
	if is_instance_valid(hd2d_stage):
		if not hd2d_stage.enemy_fighters.is_empty() and is_instance_valid(hd2d_stage.enemy_fighters[0]):
			hd2d_stage.enemy_fighters[0].set_overdrive_intensity(true)
		hd2d_stage.add_shake(0.35, 0.30)
		hd2d_stage.spawn_impact_burst(b_xz, Color("#FF522E"), 1.5, "Fire", Vector2.LEFT, true)


func _on_triple_boss_all_heads_defeated(_fusion_id: String, _boss_meta: Dictionary) -> void:
	_boss_fight_timer_running = false
	if is_instance_valid(enemy_battler):
		enemy_battler.hp = 0
		enemy_battler.hp_changed.emit(0, enemy_battler.max_hp)
	if not _battle_over and is_instance_valid(battle_controller):
		battle_controller.handle_victory()


## Displays the Carved-Bronze SuperbossRewardModal upon defeating a 3-Head Triple Fusion Boss:
## - First Clear: Carved-Bronze "ACCORD SEAL UNLOCKED" banner + Fuse Crucible Recipe +
##   Trophy Room Plaque + Relic Shards + BP + Bonus Items.
## - Rematch: Compact farming payout summary with Relic Shards + BP + Bonus Items.
## Strictly enforces TEXTURE_FILTER_NEAREST and 0 StyleBoxFlat.
func show_triple_boss_unlock_modal(unlock_payload: Dictionary) -> PanelContainer:
	if is_instance_valid(_triple_boss_unlock_modal_layer):
		_triple_boss_unlock_modal_layer.queue_free()
		_triple_boss_unlock_modal_layer = null
	if is_instance_valid(_triple_boss_vfx_caster):
		_triple_boss_vfx_caster.queue_free()
		_triple_boss_vfx_caster = null
	if is_instance_valid(triple_boss_intro_cutin):
		triple_boss_intro_cutin.kill_all_tweens()
		triple_boss_intro_cutin.queue_free()
		triple_boss_intro_cutin = null
	set_battle_pause_reason("triple_boss_intro", false)

	var modal: SuperbossRewardModal = null
	if ResourceLoader.exists("res://ui/SuperbossRewardModal.tscn"):
		var packed := ResourceLoader.load("res://ui/SuperbossRewardModal.tscn") as PackedScene
		if packed != null:
			modal = packed.instantiate() as SuperbossRewardModal
	if modal == null:
		modal = SuperbossRewardModal.new()
	modal.name = "TripleBossRewardModal"
	modal.auto_play_fanfare = false # BattleArena already triggered play_triple_boss_victory_fanfare()
	_triple_boss_unlock_modal_layer = modal
	add_child(modal)
	modal.closed.connect(func() -> void:
		if _triple_boss_unlock_modal_layer == modal:
			_triple_boss_unlock_modal_layer = null
	)
	modal.show_triple_boss_reward(unlock_payload)
	return modal.get_reward_panel()


# ==============================================================================
# Roaming Legendary Real-Time Escape Telegraph & Counterplay System
# ==============================================================================

func _setup_roamer_battle_if_applicable() -> void:
	is_roamer_battle = false
	roamer_species_id = ""
	roamer_escape_cooldown = ROAMER_ESCAPE_COOLDOWN_BASE
	roamer_escape_telegraph_active = false
	roamer_escape_telegraph_remaining = 0.0
	_roamer_state_persisted_this_battle = false
	_roamer_hp_thresholds_fired = { 75: false, 50: false, 25: false }
	_hide_roamer_escape_banner()

	var enc_d: Dictionary = (_battle_context.get("encounter", {}) as Dictionary) if (_battle_context.get("encounter") is Dictionary) else {}
	var flag := (
		bool(_battle_context.get("is_roamer", false))
		or bool(enc_d.get("is_roamer", false))
		or bool(_active_enemy_dict.get("is_roamer", false))
	)
	if not flag or not is_instance_valid(enemy_battler):
		return

	is_roamer_battle = true
	roamer_species_id = enemy_battler.species_id.strip_edges().to_lower()
	_enemy_hp_trail = float(enemy_battler.hp)

	# Pre-mark thresholds already passed in earlier encounters so re-entry doesn't insta-flee
	var start_ratio := float(enemy_battler.hp) / float(maxi(1, enemy_battler.max_hp))
	for th: int in [75, 50, 25]:
		if start_ratio <= float(th) / 100.0:
			_roamer_hp_thresholds_fired[th] = true

	if RoamingLegendaryManager != null:
		RoamingLegendaryManager.mark_roamer_seen(roamer_species_id)
	if not enemy_battler.trapped_state_changed.is_connected(_on_roamer_trapped_state_changed):
		enemy_battler.trapped_state_changed.connect(_on_roamer_trapped_state_changed)


func _on_roamer_trapped_state_changed() -> void:
	if not is_roamer_battle or not roamer_escape_telegraph_active or not is_instance_valid(enemy_battler):
		return
	var trap_name := enemy_battler.get_trapping_ability_name()
	if not trap_name.is_empty():
		cancel_roamer_escape(trap_name)


func _tick_roamer_escape(delta: float) -> void:
	if not is_roamer_battle or _battle_over or not is_instance_valid(enemy_battler) or enemy_battler.hp <= 0:
		return

	# Trapping moves/abilities (Mean Look, Block, Spider Web, Shadow Tag, Arena Trap) block fleeing!
	var trap_name := enemy_battler.get_trapping_ability_name()
	if not trap_name.is_empty():
		if roamer_escape_telegraph_active:
			cancel_roamer_escape(trap_name)
		return

	# Sleep or Freeze pauses escape charging
	if enemy_battler.status == ArenaBattler.StatusCondition.SLEEP or enemy_battler.status == ArenaBattler.StatusCondition.FREEZE:
		if roamer_escape_telegraph_active:
			cancel_roamer_escape("STATUS")
		return

	if roamer_escape_telegraph_active:
		# Staggering the enemy fighter during the 2.5s window immediately cancels escape!
		if is_instance_valid(pb_engine) and not pb_engine.enemy_fighters.is_empty():
			var ef0 := pb_engine.enemy_fighters[0]
			if is_instance_valid(ef0) and ef0.fighter_state == BattleFighterNode.FighterState.STAGGERED:
				cancel_roamer_escape("STAGGER")
				return

		roamer_escape_telegraph_remaining = maxf(0.0, roamer_escape_telegraph_remaining - delta)
		_update_roamer_escape_banner()
		if is_instance_valid(_hud_plates_canvas):
			_hud_plates_canvas.queue_redraw()
		if roamer_escape_telegraph_remaining <= 0.0:
			execute_roamer_escape(false)
	else:
		roamer_escape_cooldown = maxf(0.0, roamer_escape_cooldown - delta)
		if roamer_escape_cooldown <= 0.0:
			start_roamer_escape_telegraph("cooldown")


func start_roamer_escape_telegraph(_trigger_reason: String = "cooldown") -> bool:
	if is_turn_based_mode() or not is_roamer_battle or _battle_over or roamer_escape_telegraph_active or not is_instance_valid(enemy_battler):
		return false
	if not enemy_battler.get_trapping_ability_name().is_empty():
		return false
	roamer_escape_telegraph_active = true
	roamer_escape_telegraph_remaining = ROAMER_ESCAPE_TELEGRAPH_SEC
	_show_roamer_escape_banner()
	if AudioManager != null:
		AudioManager.play_sfx("sfx_radar_alert", 0.05, -2.5)
	_set_log("⚠ %s IS PREPARING TO FLEE! Interrupt with [GRD] Parry, Guard-Break, or Trap!" % enemy_battler.display_name.to_upper())
	roamer_escape_telegraph_started.emit(roamer_species_id, ROAMER_ESCAPE_TELEGRAPH_SEC)
	if is_instance_valid(_hud_plates_canvas):
		_hud_plates_canvas.queue_redraw()
	return true


func cancel_roamer_escape(reason: String = "PARRY") -> bool:
	if not is_roamer_battle or not roamer_escape_telegraph_active:
		return false
	roamer_escape_telegraph_active = false
	roamer_escape_telegraph_remaining = 0.0
	roamer_escape_cooldown = ROAMER_ESCAPE_CANCEL_RESET
	_hide_roamer_escape_banner()
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.04, -1.5)
	if is_instance_valid(hd2d_stage) and is_instance_valid(pb_engine):
		_spawn_floating_popup(pb_engine.enemy_pos, "ESCAPE CANCELLED! (%s)" % reason.to_upper(), Color("#FFE478"), 7, 3.6, "effectiveness")
	_set_log("✦ ESCAPE INTERRUPTED (%s)! %s staggered — next escape window reset to 18s!" % [reason.to_upper(), enemy_battler.display_name if is_instance_valid(enemy_battler) else roamer_species_id.capitalize()])
	roamer_escape_cancelled.emit(roamer_species_id, reason)
	if is_instance_valid(_hud_plates_canvas):
		_hud_plates_canvas.queue_redraw()
	return true


func execute_roamer_escape(skip_scene_exit: bool = false) -> Dictionary:
	if not is_roamer_battle or _battle_over:
		return { "ok": false, "reason": "not_active" }
	roamer_escape_telegraph_active = false
	roamer_escape_telegraph_remaining = 0.0
	_battle_over = true
	_hide_roamer_escape_banner()
	if is_instance_valid(battle_controller):
		battle_controller._battle_ended = true
	if is_instance_valid(pb_engine):
		pb_engine.battle_active = false

	var cur_hp := enemy_battler.hp if is_instance_valid(enemy_battler) else 1
	var m_hp := enemy_battler.max_hp if is_instance_valid(enemy_battler) else 1
	var st_str := ArenaBattler.status_to_string(enemy_battler.status) if is_instance_valid(enemy_battler) else ""
	var is_sh := enemy_battler.is_shiny if is_instance_valid(enemy_battler) else false

	var saved: Dictionary = {}
	if RoamingLegendaryManager != null:
		saved = RoamingLegendaryManager.save_roamer_battle_state(
			roamer_species_id, cur_hp, m_hp, st_str, is_sh, true, false
		)
	_roamer_state_persisted_this_battle = true

	# Swift nearest-neighbor dash/teleport afterimage VFX
	if is_instance_valid(hd2d_stage) and is_instance_valid(pb_engine):
		var ef := pb_engine.get_targeted_enemy_fighter()
		if is_instance_valid(ef):
			hd2d_stage.spawn_dodge_afterimage_trail(ef, Vector2(1.0, -0.4).normalized(), Color("#FFE892"), 4)
		hd2d_stage.spawn_impact_burst(pb_engine.enemy_pos, Color("#FFF4C2"), 1.05)
	_set_wild_target_absorbed_hidden(true)
	if AudioManager != null:
		AudioManager.play_combat_sfx("dodge_dash")

	var next_r := str(saved.get("current_route_id", ""))
	var dname := enemy_battler.display_name.to_upper() if is_instance_valid(enemy_battler) else roamer_species_id.to_upper()
	_set_log("%s FLED IN A FLASH! Its HP & status remain — track it on the World Map Radar!" % dname)
	roamer_escaped.emit(roamer_species_id, next_r)

	if not skip_scene_exit and is_inside_tree():
		var tw := create_tween()
		tw.tween_interval(1.1)
		tw.tween_callback(func() -> void: _finish_and_exit_battle("fled"))
	return { "ok": true, "species_id": roamer_species_id, "next_route_id": next_r, "saved": saved }


func _show_roamer_escape_banner() -> void:
	if not is_instance_valid(_roamer_escape_banner_layer):
		_roamer_escape_banner_layer = CanvasLayer.new()
		_roamer_escape_banner_layer.name = "RoamerEscapeBannerLayer"
		_roamer_escape_banner_layer.layer = 42
		add_child(_roamer_escape_banner_layer)

		var root := Control.new()
		root.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_roamer_escape_banner_layer.add_child(root)

		_roamer_escape_banner_panel = PanelContainer.new()
		_roamer_escape_banner_panel.name = "RoamerEscapeBannerCard"
		_roamer_escape_banner_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_roamer_escape_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_roamer_escape_banner_panel.anchor_left = 0.5
		_roamer_escape_banner_panel.anchor_right = 0.5
		_roamer_escape_banner_panel.anchor_top = 0.0
		_roamer_escape_banner_panel.anchor_bottom = 0.0
		_roamer_escape_banner_panel.offset_left = -126.0
		_roamer_escape_banner_panel.offset_right = 126.0
		_roamer_escape_banner_panel.offset_top = 32.0
		_roamer_escape_banner_panel.offset_bottom = 58.0
		_roamer_escape_banner_panel.add_theme_stylebox_override(
			"panel",
			MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 8.0, 4.0, 8.0, 4.0)
		)
		root.add_child(_roamer_escape_banner_panel)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 2)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_roamer_escape_banner_panel.add_child(vb)

		_roamer_escape_banner_lbl = Label.new()
		_roamer_escape_banner_lbl.name = "RoamerEscapeBannerLabel"
		_roamer_escape_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_roamer_escape_banner_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_roamer_escape_banner_lbl.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
		_roamer_escape_banner_lbl.add_theme_font_size_override("font_size", 6)
		_roamer_escape_banner_lbl.add_theme_color_override("font_color", Color("#FFF0A6"))
		vb.add_child(_roamer_escape_banner_lbl)

		var bar_bg := ColorRect.new()
		bar_bg.custom_minimum_size = Vector2(228.0, 4.0)
		bar_bg.color = Color("#121318")
		bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(bar_bg)

		_roamer_escape_bar_fill = ColorRect.new()
		_roamer_escape_bar_fill.color = Color("#FFAE34")
		_roamer_escape_bar_fill.position = Vector2(1.0, 1.0)
		_roamer_escape_bar_fill.size = Vector2(226.0, 2.0)
		_roamer_escape_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar_bg.add_child(_roamer_escape_bar_fill)

	_roamer_escape_banner_layer.visible = true
	_update_roamer_escape_banner()


func _update_roamer_escape_banner() -> void:
	if not is_instance_valid(_roamer_escape_banner_lbl) or not is_instance_valid(enemy_battler):
		return
	var dname := enemy_battler.display_name.to_upper()
	_roamer_escape_banner_lbl.text = "⚠ %s IS PREPARING TO FLEE!  %.1fs  [GRD / TRAP]" % [dname, roamer_escape_telegraph_remaining]
	if is_instance_valid(_roamer_escape_bar_fill):
		var ratio := clampf(roamer_escape_telegraph_remaining / ROAMER_ESCAPE_TELEGRAPH_SEC, 0.0, 1.0)
		_roamer_escape_bar_fill.size.x = roundf(226.0 * ratio)
		var flash := 0.5 + 0.5 * sin(_anim_time * 18.0)
		_roamer_escape_bar_fill.color = Color("#FFE882").lerp(Color("#FFFFFF"), flash * 0.55)


func _hide_roamer_escape_banner() -> void:
	if is_instance_valid(_roamer_escape_banner_layer):
		_roamer_escape_banner_layer.visible = false


func _draw_roamer_escape_telegraph_ring_on(canvas: CanvasItem, _font: Font) -> void:
	if not is_instance_valid(hd2d_stage) or not is_instance_valid(pb_engine):
		return
	var ef := pb_engine.get_targeted_enemy_fighter()
	var pos_xz := ef.arena_pos_xz if is_instance_valid(ef) else pb_engine.enemy_pos
	var center := hd2d_stage.project_fighter_screen_pos(pos_xz, 0.85).round()
	var pulse := 0.5 + 0.5 * sin(_anim_time * 16.0)
	var ratio := clampf(roamer_escape_telegraph_remaining / ROAMER_ESCAPE_TELEGRAPH_SEC, 0.0, 1.0)
	var base_r := roundf(18.0 + pulse * 4.0)
	var ring_col := Color(1.0, 0.84, 0.36, 0.92).lerp(Color(1.0, 1.0, 0.94, 0.98), pulse * 0.65)

	# Pixel-snapped pulsing outer amber-white ring + inner radial countdown arc
	canvas.draw_arc(center, base_r + 1.0, 0.0, TAU, 24, Color(0.08, 0.06, 0.04, 0.82), 3.0, false)
	canvas.draw_arc(center, base_r, 0.0, TAU, 24, ring_col, 1.5, false)
	canvas.draw_arc(center, maxf(10.0, base_r - 4.0), -PI * 0.5, -PI * 0.5 + TAU * ratio, 24, Color("#FFF8DC"), 2.0, false)
	# Cardinal pixel ticks for crisp Paleo-Tech reticle feel
	for a_i in range(4):
		var ang := float(a_i) * (PI * 0.5)
		var p1 := (center + Vector2(cos(ang), sin(ang)) * (base_r - 2.0)).round()
		var p2 := (center + Vector2(cos(ang), sin(ang)) * (base_r + 4.0)).round()
		canvas.draw_line(p1, p2, Color("#FFF4C4"), 1.0, false)


func trigger_sacred_fire_burn_wave_check(target_b: Node, origin_xz: Vector2) -> void:
	## Synced with Sacred Fire+ Stage 2 64px burn-wave shockwave: stamps scorch & checks 50% burn hitbox
	## without blocking GRD / DDG inputs!
	if is_instance_valid(hd2d_stage):
		hd2d_stage.stamp_battle_scar(origin_xz, 1.55, Color("#E63946"), "scorch")
	if not is_instance_valid(target_b) or not (target_b is ArenaBattler):
		return
	var tb := target_b as ArenaBattler
	if tb.hp <= 0 or tb.state == ArenaBattler.State.FAINT or tb.is_protected():
		return
	# Verify target is inside the 64px burn-wave arena footprint (~2.8 world units) and not currently in DDG i-frames
	var tgt_xz := origin_xz
	if is_instance_valid(pb_engine):
		tgt_xz = pb_engine.player_pos if tb.is_player else pb_engine.enemy_pos
		var f_list := pb_engine.player_fighters if tb.is_player else pb_engine.enemy_fighters
		if not f_list.is_empty() and is_instance_valid(f_list[0]):
			if f_list[0].fighter_state == BattleFighterNode.FighterState.DODGING or f_list[0].fighter_state == BattleFighterNode.FighterState.GUARDING:
				return
	if tgt_xz.distance_to(origin_xz) <= 2.85 and tb.status == ArenaBattler.StatusCondition.NONE and not tb.has_type("fire"):
		if randf() < 0.50:
			tb.try_apply_status(ArenaBattler.StatusCondition.BURN)


func play_shadow_blast_vfx_for_side(caster_is_player: bool, hold_stage2_sec: float = 0.0) -> void:
	var c_xz := (pb_engine.player_pos if caster_is_player else pb_engine.enemy_pos) if is_instance_valid(pb_engine) else (Vector2(-3.2, 0.0) if caster_is_player else Vector2(3.2, 0.0))
	var t_xz := (pb_engine.enemy_pos if caster_is_player else pb_engine.player_pos) if is_instance_valid(pb_engine) else (Vector2(3.2, 0.0) if caster_is_player else Vector2(-3.2, 0.0))
	var c_scr := hd2d_stage.project_fighter_screen_pos(c_xz, 1.05) if is_instance_valid(hd2d_stage) else Vector2(280.0, 118.0)
	var t_scr := hd2d_stage.project_fighter_screen_pos(t_xz, 1.05) if is_instance_valid(hd2d_stage) else Vector2(106.0, 126.0)
	await MesozoicVFXManager.play_shadow_blast_vfx(c_scr, t_scr, self, hold_stage2_sec)


func play_sacred_fire_plus_vfx_for_side(caster_is_player: bool, hold_stage2_sec: float = 0.0) -> void:
	var c_xz := (pb_engine.player_pos if caster_is_player else pb_engine.enemy_pos) if is_instance_valid(pb_engine) else (Vector2(-3.2, 0.0) if caster_is_player else Vector2(3.2, 0.0))
	var t_xz := (pb_engine.enemy_pos if caster_is_player else pb_engine.player_pos) if is_instance_valid(pb_engine) else (Vector2(3.2, 0.0) if caster_is_player else Vector2(-3.2, 0.0))
	var c_scr := hd2d_stage.project_fighter_screen_pos(c_xz, 1.05) if is_instance_valid(hd2d_stage) else Vector2(280.0, 118.0)
	var t_gnd := hd2d_stage.project_fighter_screen_pos(t_xz, 0.18) if is_instance_valid(hd2d_stage) else Vector2(106.0, 144.0)
	var tgt_b: Node = enemy_battler if caster_is_player else player_battler
	var burn_cb := Callable(self, "trigger_sacred_fire_burn_wave_check").bind(tgt_b, t_xz)
	await MesozoicVFXManager.play_sacred_fire_plus_vfx(c_scr, t_gnd, self, hold_stage2_sec, burn_cb)


# ==============================================================================
# DEBUG SHOWCASE MODE HOOKS (BattleArenaShowcase.tscn)
# ==============================================================================

var _debug_showcase_mode: bool = false


func set_debug_showcase_mode(enabled: bool) -> void:
	_debug_showcase_mode = enabled
	if is_instance_valid(pb_engine):
		pb_engine.battle_active = not enabled
	if is_instance_valid(player_battler):
		player_battler.combat_paused = enabled
	if is_instance_valid(enemy_battler):
		enemy_battler.combat_paused = enabled
	if enabled:
		MesozoicVFXManager.clear_all_active_vfx(self)
		# Hide tutorial overlay, encounter toast, and bottom combat bar so showcase toolbar & sprites stay unobstructed
		if is_instance_valid(_toast_panel):
			_toast_panel.visible = false
		if is_instance_valid(battle_hud):
			if battle_hud.has_method("fade_out_encounter_banner"):
				battle_hud.fade_out_encounter_banner(0.01)
			if battle_hud.has_method("hide_bottom_bar_for_catch_celebration"):
				battle_hud.hide_bottom_bar_for_catch_celebration(0.01)
			if battle_hud.has_method("get_bottom_command_dock"):
				var bdock: Control = battle_hud.get_bottom_command_dock()
				if is_instance_valid(bdock):
					bdock.visible = false
			if battle_hud.has_method("get_utility_dock"):
				var udock: Control = battle_hud.get_utility_dock()
				if is_instance_valid(udock):
					udock.visible = false
	elif is_instance_valid(battle_hud):
		if battle_hud.has_method("reset_bottom_bar"):
			battle_hud.reset_bottom_bar()
		if battle_hud.has_method("get_bottom_command_dock"):
			var bdock2: Control = battle_hud.get_bottom_command_dock()
			if is_instance_valid(bdock2):
				bdock2.visible = true
		if battle_hud.has_method("get_utility_dock"):
			var udock2: Control = battle_hud.get_utility_dock()
			if is_instance_valid(udock2):
				udock2.visible = true


var _showcase_base_tex: Texture2D = null
var _showcase_height_m: float = 1.88


func _get_showcase_enemy_fighter() -> BattleFighterNode:
	if is_instance_valid(pb_engine) and not pb_engine.enemy_fighters.is_empty() and is_instance_valid(pb_engine.enemy_fighters[0]):
		return pb_engine.enemy_fighters[0]
	if is_instance_valid(hd2d_stage) and not hd2d_stage.enemy_fighters.is_empty() and is_instance_valid(hd2d_stage.enemy_fighters[0]):
		return hd2d_stage.enemy_fighters[0]
	return null


func clear_showcase_transient_auras() -> void:
	if is_instance_valid(enemy_battler):
		MesozoicVFXManager.clear_beast_boost_aura(enemy_battler)
		enemy_battler.protosynthesis_active = false
		enemy_battler.protosynthesis_stat = ""
		enemy_battler.set_protosynthesis_aura_active(false)
		enemy_battler.is_shadow = false
		enemy_battler.set_shadow_aura_active(false)
		enemy_battler.is_primal_awakened = false
	var target_fighter := _get_showcase_enemy_fighter()
	if is_instance_valid(target_fighter):
		target_fighter.set_overdrive_intensity(false)
		target_fighter.set_shadow_aura_visual(false)
		target_fighter.set_protosynthesis_aura_visual(false)
		if is_instance_valid(target_fighter.primal_ring):
			target_fighter.primal_ring.visible = false
	if is_instance_valid(battle_hud):
		battle_hud.set_shadow_aura_badge(false, false)
		battle_hud.set_primal_awakened_badge(false, false)
		if battle_hud.has_method("clear_ability_proc_toasts"):
			battle_hud.clear_ability_proc_toasts()


func load_showcase_enemy(
	species_id: String,
	is_boss: bool = false,
	is_shiny: bool = false,
	idle_mode: int = 0,
	custom_hue_shift: float = -1.0
) -> Dictionary:
	return apply_showcase_enemy(species_id, is_shiny, idle_mode, false, is_boss, custom_hue_shift)


func set_showcase_shader_state(is_shiny: bool, idle_mode: int, custom_hue_shift: float = -1.0) -> void:
	if not is_instance_valid(enemy_battler):
		return
	var prev_shiny := enemy_battler.is_shiny
	enemy_battler.is_shiny = is_shiny
	_active_enemy_dict["is_shiny"] = is_shiny
	_circular_portrait_cache.clear()
	var target_fighter := _get_showcase_enemy_fighter()
	if is_instance_valid(target_fighter):
		if _showcase_base_tex != null and prev_shiny != is_shiny:
			var keep_ov := enemy_battler.is_primal_awakened
			var form_hint := enemy_battler.current_form_id if not enemy_battler.current_form_id.is_empty() else enemy_battler.species_id
			var next_tex := _showcase_base_tex
			if is_shiny:
				var bat_sh_p := "res://assets/sprites/battlers/shiny/%s.png" % form_hint
				if ResourceLoader.exists(bat_sh_p):
					next_tex = ResourceLoader.load(bat_sh_p) as Texture2D
				else:
					var ded_sh_t := ShinyVisuals.load_dedicated_shiny_texture(form_hint)
					if ded_sh_t != null:
						next_tex = ded_sh_t
			else:
				var bat_norm_p := "res://assets/sprites/battlers/%s.png" % form_hint
				if ResourceLoader.exists(bat_norm_p):
					next_tex = ResourceLoader.load(bat_norm_p) as Texture2D
			target_fighter.set_sprite_texture(next_tex, _showcase_height_m)
			target_fighter.set_overdrive_intensity(keep_ov)
			if is_instance_valid(target_fighter.primal_ring):
				target_fighter.primal_ring.visible = keep_ov
		target_fighter.set_idle_motion_mode(idle_mode)
		if is_shiny and custom_hue_shift >= 0.0:
			target_fighter.set_custom_shiny_hue_shift(custom_hue_shift)
		if is_shiny and not prev_shiny:
			MesozoicVFXManager.play_shiny_chime_sfx(0.0, self)
			MesozoicVFXManager.play_shiny_entry_vfx(target_fighter, self)
		elif not is_shiny:
			MesozoicVFXManager.stop_shiny_ambient_glint(target_fighter)
	if is_instance_valid(_hud_plates_canvas):
		_hud_plates_canvas.queue_redraw()
	queue_redraw()


func set_boss_overdrive_visual(active: bool) -> void:
	if not is_instance_valid(enemy_battler):
		return
	enemy_battler.is_primal_awakened = active
	var target_fighter := _get_showcase_enemy_fighter()
	if is_instance_valid(target_fighter):
		target_fighter.set_overdrive_intensity(active)
		if is_instance_valid(target_fighter.primal_ring):
			target_fighter.primal_ring.visible = active
	if is_instance_valid(battle_hud):
		battle_hud.set_primal_awakened_badge(false, active)
	if active and AudioManager != null:
		AudioManager.play_sfx("primal_awaken", 0.0, -3.5)


func set_showcase_beast_boost(stacks: int, stat_name: String = "atk") -> void:
	if not is_instance_valid(enemy_battler):
		return
	if stacks <= 0:
		MesozoicVFXManager.clear_beast_boost_aura(enemy_battler)
		return
	var xz := pb_engine.enemy_pos if is_instance_valid(pb_engine) else Vector2(3.4, 0.0)
	var scr := hd2d_stage.project_fighter_screen_pos(xz, 0.85) if is_instance_valid(hd2d_stage) else Vector2(276.0, 120.0)
	MesozoicVFXManager.play_beast_boost_surge(enemy_battler, stat_name, clampi(stacks, 1, 3), self, scr)


func play_showcase_ultra_rift_entry() -> void:
	await trigger_ultra_rift_entry_vfx()


func set_showcase_protosynthesis(active: bool, stat_name: String = "atk") -> void:
	if not is_instance_valid(enemy_battler):
		return
	var norm_stat := stat_name.strip_edges().to_lower()
	if norm_stat == "spa":
		norm_stat = "sp_atk"
	elif norm_stat == "spd":
		norm_stat = "sp_def"
	elif norm_stat == "spe":
		norm_stat = "spd"
	enemy_battler.protosynthesis_active = active
	enemy_battler.protosynthesis_stat = norm_stat if active else ""
	enemy_battler.protosynthesis_source = "booster_energy" if active else ""
	enemy_battler.set_protosynthesis_aura_active(active)
	var target_fighter := _get_showcase_enemy_fighter()
	if is_instance_valid(target_fighter):
		target_fighter.set_protosynthesis_aura_visual(active)
	if active:
		var pct := 50 if stat_name.strip_edges().to_lower() == "spe" else 30
		if is_instance_valid(battle_hud) and battle_hud.has_method("show_ability_proc_toast"):
			battle_hud.show_ability_proc_toast(false, "PROTOSYNTHESIS — %s +%d%%" % [stat_name.to_upper(), pct], Color("#FFB838"), "")
		if AudioManager != null:
			AudioManager.play_sfx("stat_up", 0.06, -3.0)


func set_showcase_shadow_aura(active: bool) -> void:
	if not is_instance_valid(enemy_battler):
		return
	enemy_battler.is_shadow = active
	_active_enemy_dict["is_shadow"] = active
	enemy_battler.set_shadow_aura_active(active)
	var target_fighter := _get_showcase_enemy_fighter()
	if is_instance_valid(target_fighter):
		target_fighter.set_shadow_aura_visual(active)
	if is_instance_valid(battle_hud):
		battle_hud.set_shadow_aura_badge(false, active)
	if is_instance_valid(_hud_plates_canvas):
		_hud_plates_canvas.queue_redraw()


func apply_showcase_enemy(
	species_id: String,
	is_shiny: bool = false,
	idle_mode: int = 0,
	boss_overdrive: bool = false,
	is_boss: bool = false,
	custom_hue_shift: float = -1.0
) -> Dictionary:
	var sid := species_id.strip_edges().to_lower()
	if sid.is_empty() or not is_instance_valid(enemy_battler):
		return {}
	MesozoicVFXManager.clear_all_active_vfx(self)
	clear_showcase_transient_auras()

	var disp_name := sid.capitalize()
	var sp_types: Array[String] = ["Dragon"]
	var lv := 76
	var is_triple := is_boss
	var is_shadow := ExclusiveAnomaliesDB.is_shadow_species(sid)
	var tex: Texture2D = null
	var triple_meta: Dictionary = {}
	var resolved_base_sp := sid
	var resolved_form_id := ""
	var resolved_ability := ""

	if not is_boss and LegendaryFormManager.has_form(sid):
		var fd := LegendaryFormManager.get_form_data(sid)
		if not fd.is_empty():
			resolved_base_sp = str(fd.get("base_species_id", sid)).strip_edges().to_lower()
			resolved_form_id = sid
			disp_name = str(fd.get("display_name", disp_name))
			resolved_ability = str(fd.get("ability_id", "")).strip_edges().to_lower()
			lv = 80
			var fd_types: Array = fd.get("types", []) as Array
			if not fd_types.is_empty():
				sp_types.clear()
				for ft in fd_types:
					sp_types.append(str(ft))
			var sp_p := str(fd.get("sprite_path", ""))
			if is_shiny:
				var sh_p := "res://assets/sprites/battlers/shiny/%s.png" % sid
				if ResourceLoader.exists(sh_p):
					tex = ResourceLoader.load(sh_p) as Texture2D
			if tex == null:
				var bat_p := "res://assets/sprites/battlers/%s.png" % sid
				if ResourceLoader.exists(bat_p):
					tex = ResourceLoader.load(bat_p) as Texture2D
				elif not sp_p.is_empty() and ResourceLoader.exists(sp_p):
					tex = ResourceLoader.load(sp_p) as Texture2D
				elif not sp_p.is_empty():
					var abs_fp := ProjectSettings.globalize_path(sp_p)
					if FileAccess.file_exists(abs_fp):
						var im := Image.new()
						if im.load(abs_fp) == OK:
							tex = ImageTexture.create_from_image(im)

	if is_boss:
		var canon_tid := TriCoreRegistry.resolve_triple_fusion_id(sid)
		if not canon_tid.is_empty():
			triple_meta = TriCoreRegistry.get_triple_boss_meta(canon_tid)
			disp_name = str(triple_meta.get("boss_name", sid.capitalize()))
			lv = int(triple_meta.get("level", 80))
			var sp_path := str(triple_meta.get("sprite_path", ""))
			if not sp_path.is_empty() and ResourceLoader.exists(sp_path):
				tex = ResourceLoader.load(sp_path) as Texture2D
			if tex == null:
				tex = SpriteRegistry.get_battle_sprite(canon_tid, 0, is_shiny)
			var parents: Array = triple_meta.get("parents", []) as Array
			if not parents.is_empty():
				var t_set: Array[String] = []
				for p_sp in parents:
					var p_data: Dictionary = GameState.get_species_data(str(p_sp))
					for pt in (p_data.get("types", []) as Array):
						var pts := str(pt)
						if not pts.is_empty() and not t_set.has(pts) and t_set.size() < 2:
							t_set.append(pts)
				if not t_set.is_empty():
					sp_types = t_set
	if tex == null:
		var sp_data: Dictionary = GameState.get_species_data(sid)
		if not sp_data.is_empty():
			disp_name = str(sp_data.get("display_name", disp_name))
			lv = int(sp_data.get("boss_level", sp_data.get("level", 75)))
			var raw_ts: Array = sp_data.get("types", []) as Array
			if not raw_ts.is_empty():
				sp_types.clear()
				for t_it in raw_ts:
					sp_types.append(str(t_it))
		var orig_ent := OriginalLegendariesDB.get_entry(sid)
		if not orig_ent.is_empty():
			disp_name = str(orig_ent.get("display_name", disp_name))
			lv = int(orig_ent.get("boss_level", lv))
			var sp_p := str(orig_ent.get("primal_sprite_path", "") if boss_overdrive else orig_ent.get("sprite_path", ""))
			if not sp_p.is_empty() and ResourceLoader.exists(sp_p):
				tex = ResourceLoader.load(sp_p) as Texture2D
		if tex == null:
			tex = SpriteRegistry.get_battle_sprite(sid, 0, is_shiny)
		if tex == null:
			tex = BW2SpriteAtlas.get_species_texture(sid)

	enemy_battler.species_id = resolved_base_sp
	enemy_battler.display_name = disp_name
	enemy_battler.level = lv
	enemy_battler.types.assign(sp_types)
	enemy_battler.is_shiny = is_shiny
	enemy_battler.is_shadow = is_shadow
	enemy_battler.is_triple_fused = is_triple
	enemy_battler.is_primal_awakened = boss_overdrive
	enemy_battler.current_form_id = resolved_form_id
	if not resolved_ability.is_empty():
		enemy_battler.ability = resolved_ability
	enemy_battler.anomaly_variant = ""
	enemy_battler.max_hp = 500
	enemy_battler.hp = 500
	enemy_battler.set_shadow_aura_active(is_shadow)
	_active_enemy_dict = {
		"species_id": resolved_base_sp,
		"current_form_id": resolved_form_id,
		"display_name": disp_name,
		"level": lv,
		"types": sp_types.duplicate(),
		"is_shiny": is_shiny,
		"is_shadow": is_shadow,
		"is_triple_fused": is_triple,
	}
	_enemy_slot_dicts = [_active_enemy_dict]
	_circular_portrait_cache.clear()

	# Apply live texture, shiny shader + sparkles, idle motion_mode, and overdrive aura on the 3D BattleFighterNode
	var height_m := 2.38 if is_triple else 1.88
	_showcase_base_tex = tex
	_showcase_height_m = height_m
	var target_fighter := _get_showcase_enemy_fighter()
	if is_instance_valid(target_fighter):
		target_fighter.bind_battler(enemy_battler, -1, 0)
		target_fighter.set_sprite_texture(tex, height_m)
		target_fighter.set_idle_motion_mode(idle_mode)
		target_fighter.set_overdrive_intensity(boss_overdrive)
		if is_shiny and custom_hue_shift >= 0.0:
			target_fighter.set_custom_shiny_hue_shift(custom_hue_shift)
		if is_instance_valid(target_fighter.primal_ring):
			target_fighter.primal_ring.visible = boss_overdrive
		_last_fighter_hp_snapshot[target_fighter.get_instance_id()] = enemy_battler.hp
	_floating_popups.clear()

	if is_instance_valid(battle_hud):
		battle_hud.set_shadow_aura_badge(false, is_shadow)
		battle_hud.set_primal_awakened_badge(false, boss_overdrive)
	if is_shiny and AudioManager != null:
		AudioManager.play_sfx("shiny_chime", 0.0, -3.5)
	elif AudioManager != null and not resolved_form_id.is_empty():
		AudioManager.play_cry(resolved_form_id, 1.0)
	if is_instance_valid(_hud_plates_canvas):
		_hud_plates_canvas.queue_redraw()
	queue_redraw()

	return {
		"species_id": sid,
		"display_name": disp_name,
		"level": lv,
		"types": sp_types,
		"has_texture": tex != null,
		"is_boss": is_triple,
	}


func set_showcase_ultra_burst(active: bool, fallback_form_id: String, is_shiny: bool, idle_mode: int) -> Dictionary:
	## Triggers live Ultra Burst transformation (golden-white flash + cry_800_ultra.ogg + Ultra Necrozma)
	## or reverts back to the selected Dusk Mane / Dawn Wings / Base Necrozma form in BattleArenaShowcase!
	var target_id := "necrozma_ultra" if active else fallback_form_id
	var res := apply_showcase_enemy(target_id, is_shiny, 2 if active else idle_mode, active, false, -1.0)
	if active:
		_play_ultra_burst_screen_flash()
		if is_instance_valid(hd2d_stage):
			var exz := pb_engine.enemy_pos if is_instance_valid(pb_engine) else Vector2(3.2, 0.0)
			hd2d_stage.spawn_primal_shockwave(exz, Color("#FFE860"))
			hd2d_stage.add_shake(0.28, 0.24)
		if AudioManager != null:
			AudioManager.play_combat_sfx("primal_awaken", 0.5)
			AudioManager.play_cry("necrozma_ultra", 1.0)
	return res


func set_showcase_habitat(habitat_id: String) -> String:
	## Switches the live HD-2D 3D Battle Stage diorama + lighting + ArenaEnvironment to match
	## any of the 8 BattleArenaShowcase HABITAT_IDS (or direct LightingManager arena themes).
	var key := habitat_id.strip_edges().to_lower()
	var theme_id := "meadow_clearing"
	var light_id := ""
	match key:
		"triassic_basin":
			theme_id = "meadow_clearing"
			light_id = "DAY_CLEAR"
		"volcanic_caldera":
			theme_id = "volcanic_cavern"
			light_id = "CAVERN_VOLCANIC"
		"amber_canopy":
			theme_id = "jurassic_canopy"
			light_id = "CANOPY_DAPPLED"
		"coastal_lagoon":
			theme_id = "waterfront_shoreline"
			light_id = "DAY_CLEAR"
		"obsidian_badlands":
			theme_id = "kpg_crater"
			light_id = "DUSK_TWILIGHT"
		"glacial_ridge":
			theme_id = "storm_glass_deck"
			light_id = "STORM_GLASS_ELECTRIC"
		"sunken_reef":
			theme_id = "triassic_stadium"
			light_id = "AFTERNOON_GOLDEN"
		"chrono_ossuary":
			theme_id = "epoch_observatory"
			light_id = "CITADEL_EPIC"
		_:
			if LightingManager.VALID_ARENA_THEMES.has(key):
				theme_id = key
	if is_instance_valid(arena_environment):
		arena_environment.set_habitat(key)
	if is_instance_valid(hd2d_stage):
		hd2d_stage.apply_arena_theme(theme_id, light_id)
	return theme_id


func play_showcase_vfx(vfx_id: String, is_boss: bool = false, boss_id: String = "", hold_stage2_sec: float = 0.0) -> void:
	var c_xz := pb_engine.enemy_pos if is_instance_valid(pb_engine) else Vector2(3.2, 0.0)
	var t_xz := pb_engine.player_pos if is_instance_valid(pb_engine) else Vector2(-3.2, 0.0)
	var c_scr := hd2d_stage.project_fighter_screen_pos(c_xz, 1.05) if is_instance_valid(hd2d_stage) else Vector2(280.0, 120.0)
	var t_scr := hd2d_stage.project_fighter_screen_pos(t_xz, 1.05) if is_instance_valid(hd2d_stage) else Vector2(106.0, 126.0)
	var t_gnd := hd2d_stage.project_fighter_screen_pos(t_xz, 0.18) if is_instance_valid(hd2d_stage) else Vector2(106.0, 144.0)
	var key := vfx_id.strip_edges().to_lower()

	if is_boss and key == "tri_convergence":
		var canon := TriCoreRegistry.resolve_triple_fusion_id(boss_id)
		if not canon.is_empty():
			var dummy_caster := Node2D.new()
			dummy_caster.position = c_scr
			add_child(dummy_caster)
			await MesozoicVFXManager.play_tri_convergence_vfx(canon, dummy_caster, t_scr, ["left", "center", "right"], self, hold_stage2_sec)
			if is_instance_valid(dummy_caster):
				dummy_caster.queue_free()
			return

	const ARCH_IDS := ["cosmic_beam", "meteor_dash", "blade_cleave", "aura_pillar", "prism_starburst"]
	if ARCH_IDS.has(key):
		var sp_sig := MesozoicVFXManager.get_species_signature_vfx_entry(boss_id if not boss_id.is_empty() else (enemy_battler.species_id if is_instance_valid(enemy_battler) else ""))
		var pal := MesozoicVFXManager.resolve_signature_palette(sp_sig.get("palette", ["#FFFFFF", "#68F4FF", "#D458FF"]) as Array)
		var eff_t := t_gnd if key == "aura_pillar" else t_scr
		await MesozoicVFXManager.play_archetype_vfx(key, pal, c_scr, eff_t, self, hold_stage2_sec, true)
		return

	var mv := MoveDatabase.get_move(key)
	if mv != null and MesozoicVFXManager.is_legendary_3stage_move(key):
		await MesozoicVFXManager.play_legendary_signature_vfx(self, hd2d_stage, enemy_battler, player_battler, mv, c_xz, t_xz, false, hold_stage2_sec)
		return

	var reg := MesozoicVFXManager.get_signature_vfx_entry(key)
	if not reg.is_empty() and reg.has("stages"):
		await MesozoicVFXManager.play_signature_move_vfx(key, enemy_battler, player_battler, battle_camera)
		return
	if not reg.is_empty() and str(reg.get("kind", "")) == "archetype":
		var arch_id := str(reg.get("archetype", reg.get("archetype_id", "prism_starburst")))
		var pal := MesozoicVFXManager.resolve_signature_palette(reg.get("palette", []) as Array)
		var eff_t := t_gnd if arch_id == "aura_pillar" else t_scr
		await MesozoicVFXManager.play_archetype_vfx(arch_id, pal, c_scr, eff_t, self, hold_stage2_sec, true)
		return

	await MesozoicVFXManager.play_archetype_vfx("prism_starburst", [Color("#FFFFFF"), Color("#68F4FF"), Color("#D458FF")], c_scr, t_scr, self, hold_stage2_sec, true)


# ==============================================================================
# CLASSIC POKÉMON TURN-BASED MODE INTEGRATION & LIVE TOGGLE
# ==============================================================================

func is_turn_based_mode() -> bool:
	return is_instance_valid(classic_turn_controller) and classic_turn_controller.active


func toggle_battle_style_live(persist_to_settings: bool = true) -> void:
	if is_switch_pause_active() or _faint_transition_in_progress or _awaiting_faint_switch:
		return
	if _battle_over or _capture_throw_in_progress or preserve_capture_mode != null:
		return
	if is_instance_valid(classic_turn_controller) and (classic_turn_controller.is_executing_turn or classic_turn_controller.is_forced_faint_switch()):
		return
	var next_tb := not is_turn_based_mode()
	if TrainerSettings != null:
		TrainerSettings.set_battle_style("turn_based" if next_tb else "realtime", persist_to_settings)
	else:
		apply_battle_style_mode(next_tb)


func _on_trainer_battle_style_changed(new_style: String) -> void:
	if is_switch_pause_active() or _faint_transition_in_progress or _awaiting_faint_switch:
		return
	if _battle_over or _capture_throw_in_progress or preserve_capture_mode != null:
		_refresh_battle_style_buttons()
		return
	var want_tb := new_style.strip_edges().to_lower() == "turn_based"
	if want_tb == is_turn_based_mode():
		_refresh_battle_style_buttons()
		return
	if is_instance_valid(classic_turn_controller) and (classic_turn_controller.is_executing_turn or classic_turn_controller.is_forced_faint_switch()):
		_refresh_battle_style_buttons()
		return
	apply_battle_style_mode(want_tb)


func apply_battle_style_mode(use_turn_based: bool, initial_message: String = "") -> void:
	if not is_instance_valid(classic_turn_controller):
		return
	if preserve_capture_mode != null and use_turn_based:
		return
	if is_instance_valid(arena_environment):
		arena_environment.set_turn_based_mode(use_turn_based)
	if is_instance_valid(triple_boss_controller) and is_instance_valid(enemy_battler):
		if int(_battle_context.get("triple_boss_total_hp", 0)) <= 0:
			triple_boss_controller.set_turn_health(use_turn_based, DifficultyManager.get_difficulty_mode(), _battle_context.has("guardian_trail"))
			enemy_battler.max_hp = triple_boss_controller.get_total_max_hp()
			enemy_battler.hp = triple_boss_controller.get_total_hp()
			enemy_battler.hp_changed.emit(enemy_battler.hp, enemy_battler.max_hp)
			_enemy_hp_trail = float(enemy_battler.hp)
		if is_instance_valid(boss_head_hud):
			boss_head_hud.set_classic_layout(use_turn_based)
	# Apply turn-based flags to every active battler (1v1, 2v2, 1v3)
	var all_b: Array[ArenaBattler] = []
	if is_instance_valid(player_battler):
		all_b.append(player_battler)
	if is_instance_valid(enemy_battler):
		all_b.append(enemy_battler)
	for b in player_battlers:
		if is_instance_valid(b) and not all_b.has(b):
			all_b.append(b)
	for b in enemy_battlers:
		if is_instance_valid(b) and not all_b.has(b):
			all_b.append(b)
	if is_instance_valid(pb_engine):
		for f in pb_engine.get_all_fighters():
			if is_instance_valid(f) and is_instance_valid(f.battler) and not all_b.has(f.battler):
				all_b.append(f.battler)
	for b in all_b:
		b.turn_based_mode = use_turn_based
		b.pb_ranked_rules_enabled = not use_turn_based
		if use_turn_based:
			# Clear ONLY real-time move cooldown / guard / invuln / windup timers — NEVER call reset_move_cooldowns(),
			# which resets stat_stages, Boss Auras (Ultra Necrozma +1), Intimidate/Protosynthesis,
			# Focus Energy, Choice lock, and Substitutes!
			b._move_cooldowns.clear()
			b._is_winding_up_attack = false
			b._windup_timer = 0.0
			b.pb_guard_active = false
			b.pb_perfect_parry_active = false
			b.pb_whiff_counter_active = false
			b._swap_invuln_timer = 0.0
			b._untargetable_timer = 0.0
			b._untargetable_move_id = ""
			b._pending_erupt_move = null
			b._pending_erupt_target = null
			b.modulate.a = 1.0

	if use_turn_based:
		if roamer_escape_telegraph_active:
			roamer_escape_telegraph_active = false
			roamer_escape_telegraph_remaining = 0.0
			roamer_escape_cooldown = ROAMER_ESCAPE_COOLDOWN_BASE
			_hide_roamer_escape_banner()
		_clear_switch_pause()
		_apply_combat_freeze_state(false)
		_drag_active = false
		_drag_move_vec = Vector2.ZERO
		if is_instance_valid(tactical_swap_wheel) and tactical_swap_wheel.is_open:
			tactical_swap_wheel.close_wheel(true)
		_dismiss_active_battle_tutorials()
		if is_instance_valid(pb_engine):
			pb_engine.battle_active = false
			pb_engine.active_attacks.clear()
			pb_engine.active_beam_clash.clear()
			pb_engine.active_decoys.clear()
			for f_clr in pb_engine.get_all_fighters():
				if is_instance_valid(f_clr):
					f_clr.guard_timer = 0.0
					f_clr.guard_elapsed = 0.0
					f_clr.guard_caught_hit = false
					f_clr.dodge_iframe = 0.0
					f_clr.windup_move = null
					f_clr.queued_move = null
					if f_clr.is_alive():
						f_clr.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE)
		_snap_fighters_to_classic_stance()
		var open_msg := initial_message.strip_edges()
		if open_msg.is_empty():
			var p_nm := player_battler.display_name.to_upper() if is_instance_valid(player_battler) else "PARTNER"
			open_msg = "Classic Turn-Based Mode ON! What will %s do?" % p_nm
		classic_turn_controller.activate(open_msg)
		if is_instance_valid(hd2d_stage):
			hd2d_stage.set_classic_turn_based_staging(true)
		_refresh_sprites()
	else:
		classic_turn_controller.deactivate()
		if is_instance_valid(hd2d_stage):
			hd2d_stage.set_classic_turn_based_staging(false)
		_snap_fighters_to_realtime_stance()
		_refresh_sprites()
		if is_instance_valid(pb_engine) and not _battle_over:
			pb_engine.battle_active = true
			pb_engine.apply_enemy_attack_grace(0.9)
		_set_log("Real-Time Arena Mode ON!")

	_rebuild_bench_switch_strip()
	_refresh_battle_style_buttons()
	_refresh_controls_help_text()
	if is_instance_valid(_hud_plates_canvas):
		_hud_plates_canvas.queue_redraw()


func _build_classic_opening_message() -> String:
	var p_nm := player_battler.display_name.strip_edges().to_upper() if is_instance_valid(player_battler) else "PARTNER"
	if is_instance_valid(pb_engine) and pb_engine.is_story_trio_boss():
		var boss_t := _trio_boss_title.strip_edges() if not _trio_boss_title.strip_edges().is_empty() else "TRI-CORE SOVEREIGN"
		return "%s looms before you! What will %s do?" % [boss_t, p_nm]
	var e_raw := enemy_battler.display_name.strip_edges() if is_instance_valid(enemy_battler) else "FOE"
	if e_raw.to_lower().begins_with("wild "):
		e_raw = e_raw.substr(5).strip_edges()
	var e_nm := e_raw.to_upper()
	var mode := str(_battle_context.get("mode", "wild")).strip_edges().to_lower()
	var t_nm := str(_battle_context.get("trainer_name", "")).strip_edges()
	if mode == "trainer" and not t_nm.is_empty():
		return "%s sent out %s! What will %s do?" % [t_nm, e_nm, p_nm]
	return "A wild %s appeared! What will %s do?" % [e_nm, p_nm]


func _snap_fighters_to_classic_stance() -> void:
	if not is_instance_valid(pb_engine):
		return
	var near_mark := Vector2(-2.85, 1.55) if pb_engine.is_story_trio_boss() else HD2DBattleStage.NEAR_MARK
	var diag_p_to_e := (HD2DBattleStage.FAR_MARK - near_mark).normalized()
	if pb_engine.is_doubles():
		# Authentic Gen-5 BW2 diagonal staggered 2v2 Doubles platforms!
		var p_spots := HD2DBattleStage.NEAR_PAIR
		var e_spots := HD2DBattleStage.FAR_PAIR
		for i in range(mini(p_spots.size(), pb_engine.player_fighters.size())):
			var pf := pb_engine.player_fighters[i]
			if is_instance_valid(pf):
				pf.sync_pos_from_xz(p_spots[i])
				pf.facing_xz = diag_p_to_e
		for j in range(mini(e_spots.size(), pb_engine.enemy_fighters.size())):
			var ef := pb_engine.enemy_fighters[j]
			if is_instance_valid(ef):
				ef.sync_pos_from_xz(e_spots[j])
				ef.facing_xz = -diag_p_to_e
	else:
		# Classic Pokémon Diagonal Over-the-Shoulder 1v1 Stance:
		# Player in bottom-left foreground (feet & full pad cleanly above Classic Command Dock!), Enemy in top-right background!
		if not pb_engine.player_fighters.is_empty() and is_instance_valid(pb_engine.player_fighters[0]):
			pb_engine.player_fighters[0].sync_pos_from_xz(near_mark)
			pb_engine.player_fighters[0].facing_xz = diag_p_to_e
		if not pb_engine.is_story_trio_boss() and not pb_engine.enemy_fighters.is_empty() and is_instance_valid(pb_engine.enemy_fighters[0]):
			pb_engine.enemy_fighters[0].sync_pos_from_xz(HD2DBattleStage.FAR_MARK)
			pb_engine.enemy_fighters[0].facing_xz = -diag_p_to_e


func _snap_fighters_to_realtime_stance() -> void:
	if not is_instance_valid(pb_engine):
		return
	if pb_engine.is_doubles():
		var p_spots: Array[Vector2] = [Vector2(-3.65, -0.55), Vector2(-2.65, 1.15)]
		var e_spots: Array[Vector2] = [Vector2(3.65, 0.55), Vector2(2.65, -1.15)]
		for i in range(mini(p_spots.size(), pb_engine.player_fighters.size())):
			var pf := pb_engine.player_fighters[i]
			if is_instance_valid(pf):
				pf.sync_pos_from_xz(p_spots[i])
				pf.facing_xz = Vector2.RIGHT
		for j in range(mini(e_spots.size(), pb_engine.enemy_fighters.size())):
			var ef := pb_engine.enemy_fighters[j]
			if is_instance_valid(ef):
				ef.sync_pos_from_xz(e_spots[j])
				ef.facing_xz = Vector2.LEFT
	else:
		if not pb_engine.player_fighters.is_empty() and is_instance_valid(pb_engine.player_fighters[0]):
			pb_engine.player_fighters[0].sync_pos_from_xz(Vector2(-3.45, 0.35))
			pb_engine.player_fighters[0].facing_xz = Vector2.RIGHT
		if not pb_engine.is_story_trio_boss() and not pb_engine.enemy_fighters.is_empty() and is_instance_valid(pb_engine.enemy_fighters[0]):
			pb_engine.enemy_fighters[0].sync_pos_from_xz(Vector2(3.45, -0.35))
			pb_engine.enemy_fighters[0].facing_xz = Vector2.LEFT


func _refresh_battle_style_buttons() -> void:
	var tb := is_turn_based_mode()
	if is_instance_valid(_battle_style_btn):
		_battle_style_btn.text = "TB" if tb else "RT"
		_battle_style_btn.tooltip_text = "Battle Style: Classic Turn-Based (Click for Real-Time)" if tb else "Battle Style: Real-Time Arena (Click for Classic Turn-Based)"
		_battle_style_btn.add_theme_color_override("font_color", Color("#FFE28A") if tb else Color("#76DCFF"))
		var sb := _make_pill_btn_style(Color("#2D2212") if tb else Color("#1A1B20"), Color("#F4A236") if tb else Color("#8C6239"), 3)
		sb.border_width_bottom = 2
		sb.set_content_margin_all(1)
		_battle_style_btn.add_theme_stylebox_override("normal", sb)
	if is_instance_valid(_battle_style_dropdown_btn):
		_battle_style_dropdown_btn.text = "Battle Style: Turn-Based" if tb else "Battle Style: Real-Time"
		_battle_style_dropdown_btn.add_theme_color_override("font_color", Color("#FFE28A") if tb else Color("#8CE8FF"))


func perform_classic_party_switch(slot_idx: int, target_party_idx: int, is_faint_replacement: bool = false) -> bool:
	if target_party_idx < 0 or target_party_idx >= GameState.party.size():
		return false
	if bool(GameState.party[target_party_idx].get("is_egg", false)):
		return false
	if int(GameState.party[target_party_idx].get("hp", 0)) <= 0:
		return false

	# 2v2 Doubles non-lead slot (slot 1) switch
	if slot_idx > 0 and is_instance_valid(pb_engine) and pb_engine.is_doubles() and slot_idx < pb_engine.player_fighters.size():
		var pf := pb_engine.player_fighters[slot_idx]
		if not is_instance_valid(pf) or not is_instance_valid(pf.battler):
			return false
		var target_b := pf.battler
		if target_b.party_index == target_party_idx:
			return false
		if not is_faint_replacement and target_b.hp > 0:
			target_b.on_switch_out()
		target_b.party_index = target_party_idx
		target_b.sync_from_party(target_party_idx)
		target_b.reset_move_cooldowns()
		target_b.moves = _build_moves_for_battler(target_b)
		target_b.turn_based_mode = is_turn_based_mode()
		target_b.pb_ranked_rules_enabled = not is_turn_based_mode()
		target_b.on_switch_in()
		pf.classic_turn_mode = is_turn_based_mode()
		pf.bind_battler(target_b, target_party_idx, slot_idx)
		pf.set_absorbed_into_ball(false)
		_used_tactical_swap_this_battle = true
		_refresh_sprites()
		_check_battle_entry_primal_reversions(true, false)
		_rebuild_bench_switch_strip()
		if is_instance_valid(tactical_swap_wheel):
			tactical_swap_wheel.set_active_party_indices(_get_active_player_party_indices())
		if DisplayServer.get_name() != "headless":
			var p_ball_s1 := str(GameState.party[target_party_idx].get("caught_ball_id", "amber_orb"))
			if is_instance_valid(hd2d_stage):
				hd2d_stage.play_pokeball_sendout_vfx(pf.arena_pos_xz, true, p_ball_s1)
			if AudioManager != null and not target_b.species_id.is_empty():
				AudioManager.play_cry(target_b.species_id, 1.0)
		return true

	# Standard Lead / 1v1 switch (voluntary OR faint replacement)
	if is_faint_replacement or (is_instance_valid(player_battler) and player_battler.hp <= 0):
		_switch_to_party_member(target_party_idx)
		return true

	if battle_controller.request_manual_switch(true, target_party_idx):
		_used_tactical_swap_this_battle = true
		if is_instance_valid(pb_engine):
			pb_engine.battle_active = not is_turn_based_mode()
		_rebuild_bench_switch_strip()
		return true
	return false





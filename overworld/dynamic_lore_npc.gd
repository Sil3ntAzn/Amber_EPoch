class_name DynamicLoreNPC
extends StaticBody2D

## Gen 5 Paleo-Tech Act-Reactive Town NPC & Lore Signpost (res://overworld/dynamic_lore_npc.gd).
## Automatically selects the highest-priority dialogue tier on OverworldPlayer interaction:
##  1. Matching entries in flag_override_dialogue (checking flag_priority_order first, then remaining keys,
##     including built-in GameState properties like is_prime_sovereign and has_shiny_charm)
##  2. Act-reactive dialogue_by_act keyed by current Story Act (1 = Triassic, 2 = Jurassic, 3 = Cretaceous, 4 = Post-Game)
## Displays a crisp Gen 5 storm-glass typewriter dialogue box respecting TrainerSettings.get_typewriter_cps().

signal dialogue_started(source_key: String, lines: PackedStringArray)
signal dialogue_finished
signal rival_battle_requested(battle_id: String, context: Dictionary)

@export_group("NPC Identity & Visuals")
@export var npc_id: String = ""
@export var dialogue_id: String = ""
@export var npc_name: String = "Basin Researcher"
@export_enum("npc", "signpost", "holo_kiosk", "lore_tablet") var prop_style: String = "npc"
@export var speaker_subtitle: String = ""
@export var lore_tablet_era: String = "triassic"
@export var enable_ambient_bark: bool = true
@export var archetype_id: String = ""
@export var character_role_hint: String = ""
@export var accent_color: Color = Color(0.784, 0.608, 0.294)
@export var coat_color: Color = Color(0.84, 0.88, 0.94)
@export var sprite_texture: Texture2D
@export var pixel_font: Font
@export_group("Pokémon Idle Movement")
@export_enum("auto", "stationary", "look_around", "stroll") var idle_movement_mode: String = "auto"
@export var stroll_distance_px: float = 16.0
@export var stroll_speed_px: float = 20.0

@export_group("Act-Reactive & Flag-Override Dialogue")
@export var dialogue_by_act: Dictionary = {
	1: ["Welcome to the Triassic Basin! Professor von Valencius is tracking conduit ripples near Galvona."],
	2: ["Did you hear? The Preservation Society locked down the Jurassic Canopy Hub—watch your footing out there!"],
	3: ["Storm-glass alarms are blaring toward the K-Pg Crater. All Eight Warden Trials have led to this moment!"],
	4: ["The skies are clear again! Trainers from across the Basin are testing their teams at the Epoch Citadel."],
}
@export var flag_to_set_on_read: String = ""
@export var story_visibility_rule: String = ""
@export var flag_override_dialogue: Dictionary = {
	"tricore_splicer_unlocked": ["Incredible—Professor von Valencius stabilized the Tri-Core Protocol! Now you can splice 3-part Sovereigns at any Fuse Crucible."],
	"is_prime_sovereign": ["Epoch Champion! Everyone in town saw your Hall of Epochs victory broadcast across the holo-grid!"],
	"project_kpg_stopped": ["You actually stopped Project K-Pg and shattered March's Specimen Zero! The amber conduits are humming peacefully again."],
	"act2_tricore_log_found": ["Wait—you decrypted those Preservation Society logs? March isn't just awakening the 3 Legendary Fossils... she's forcing a forbidden Tri-Core Splice!"],
}
@export var flag_priority_order: PackedStringArray = PackedStringArray([
	"tricore_splicer_unlocked",
	"is_prime_sovereign",
	"project_kpg_stopped",
	"act3_chimera_defeated",
	"act3_spire_breached",
	"act2_vespera_reveal_seen",
	"act2_tricore_log_found",
	"act1_ignition_fossil_resolved",
	"cleared_trial_01_taro",
])

const ADVANCE_DEBOUNCE_SEC: float = 0.12
const INPUT_LOCKOUT_SEC: float = ADVANCE_DEBOUNCE_SEC
const MAJOR_OR_FIXED_NPC_SUBSTRINGS: Array = [
	"valencius", "professor", "aurelius", "vespera", "warden", "champion",
	"councilor", "inspector", "herald", "cynthia", "syndicate", "stranger",
	"archivist", "workshop", "director", "superboss", "admin",
]
const MAJOR_OR_FIXED_NPC_TOKENS: Array = [
	"vex", "rival", "sera", "korr", "taro", "mirei", "garrick", "soren",
	"yara", "cael", "orin", "draka", "guard", "nurse", "clerk", "mart",
	"guide", "clyde", "mom", "itzel", "red", "blue", "steven", "lance",
	"volo", "alder", "ash", "prof",
]

var is_talking: bool = false
var is_walking: bool = false
var current_facing: Vector2 = Vector2.DOWN
var _resolved_idle_mode: String = "stationary"
var _idle_home_pos: Vector2 = Vector2.ZERO
var _idle_axis: Vector2 = Vector2.RIGHT
var _idle_dir_sign: float = 1.0
var _idle_timer: float = 1.8
var _idle_rng := RandomNumberGenerator.new()
var _idle_owner_zone: OverworldZone2D = null
var _active_player: OverworldPlayer = null
var _active_lines: PackedStringArray = PackedStringArray()
var _active_speaker_override: String = ""
var _active_role_override: String = ""
var _pending_battle_id: String = ""
var _line_index: int = 0
var _visible_chars: float = 0.0
var _line_complete: bool = false
var _input_lockout: float = 0.0
var _chevron_bob_t: float = 0.0
var _active_archetype_id: String = ""
var _active_voice_pitch: float = 1.0
var _active_mood: String = "neutral"
var _active_parsed_line: Dictionary = {}
var _last_blip_char: int = -1
var _opened_at_msec: int = 0

var _sprite: Sprite2D = null
var _char_sprite: BW2CharacterSprite = null
var _dlg_layer: CanvasLayer = null
var _name_tab: PanelContainer = null
var _speaker_lbl: Label = null
var _role_pill_lbl: Label = null
var _portrait_frame: PanelContainer = null
var _portrait_rect: TextureRect = null
var _text_lbl: Label = null
var _page_lbl: Label = null
var _prompt_lbl: Control = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Duplicate exported collections per instance so two NPCs/signs NEVER share mutable state.
	dialogue_by_act = dialogue_by_act.duplicate(true)
	flag_override_dialogue = flag_override_dialogue.duplicate(true)
	flag_priority_order = flag_priority_order.duplicate()
	# Static signs & holo-kiosks NEVER spawn floating ambient bark bubbles (only [E] interact prompt).
	if prop_style != "npc":
		enable_ambient_bark = false
	# Layer 3 (bit 4): NPCs & Signposts
	collision_layer = 4
	collision_mask = 0
	if not is_in_group("interactables"):
		add_to_group("interactables")
	_ensure_collider_and_visual()
	_init_ambient_pokemon_movement()
	if GameState != null:
		if GameState.has_signal("story_flag_changed") and not GameState.story_flag_changed.is_connected(_on_story_state_changed):
			GameState.story_flag_changed.connect(_on_story_state_changed)
		if GameState.has_signal("apex_trial_cleared") and not GameState.apex_trial_cleared.is_connected(_on_story_state_changed):
			GameState.apex_trial_cleared.connect(_on_story_state_changed)
	refresh_story_visibility()


func _on_story_state_changed(_a: Variant = null, _b: Variant = null, _c: Variant = null) -> void:
	refresh_story_visibility()


func is_story_actor_visible() -> bool:
	var rule := story_visibility_rule.strip_edges().to_lower()
	if rule.is_empty():
		return true
	if GameState == null:
		return false
	match rule:
		"route1_vex_warning":
			# Show Rival Rory's Route 1 Society warning ONLY after his Route 1 exit clash is cleared,
			# before clearing Trial 1 / Act 2, and before the player has already heard it—so ZERO double Vexes!
			var has_st := bool(GameState.get_flag(StoryFlags.HAS_STARTER, false))
			var cleared_r1 := bool(GameState.get_flag(StoryFlags.ACT1_VEX_ROUTE1_EXIT, false)) or GameState.is_trainer_defeated("rival_vex_route1_exit")
			var already_read := (not flag_to_set_on_read.strip_edges().is_empty()) and bool(GameState.get_flag(flag_to_set_on_read.strip_edges(), false))
			var moved_on := GameState.cleared_apex_trials.size() >= 1 \
				or bool(GameState.get_flag(StoryFlags.ACT1_IGNITION_FOSSIL_RESOLVED, false)) \
				or bool(GameState.get_flag(StoryFlags.ACT1_VEX_SPARKCRAG_REMATCH_DONE, false)) \
				or already_read
			return has_st and cleared_r1 and (not moved_on)
		"stormcrest_vex_act3":
			# Show Rival Rory at Stormcrest ONLY during Act 3 (after March's Canopy reveal and before Project K-Pg ends)
			var act3_ready := bool(GameState.get_flag(StoryFlags.ACT2_VESPERA_REVEAL_SEEN, false)) \
				or (GameState.has_method("get_current_story_act") and GameState.get_current_story_act() == 3)
			var finished_kpg := bool(GameState.get_flag(StoryFlags.PROJECT_KPG_STOPPED, false)) or GameState.is_prime_sovereign
			return act3_ready and (not finished_kpg)
	return true


func refresh_story_visibility() -> bool:
	var show := is_talking or is_story_actor_visible()
	visible = show
	collision_layer = 4 if show else 0
	return show


func get_effective_dialogue_id() -> String:
	var did := dialogue_id.strip_edges().to_lower()
	if not did.is_empty():
		return did
	return npc_id.strip_edges().to_lower()


func allows_ambient_bark() -> bool:
	if not visible or not is_story_actor_visible():
		return false
	if prop_style != "npc" or not enable_ambient_bark:
		return false
	var eff_id := get_effective_dialogue_id()
	if eff_id.is_empty():
		return false
	return DialogueDatabase.allows_ambient_bark(eff_id)


func get_ambient_bark_text() -> String:
	if not allows_ambient_bark():
		return ""
	return DialogueDatabase.get_bark(get_effective_dialogue_id())


func build_rival_vex_r1_battle_context() -> Dictionary:
	var roster: Array[Dictionary] = GameState.get_rival_vex_roster(1) if GameState != null else []
	return {
		"mode": "trainer",
		"trainer_id": "rival_vex_r1",
		"trainer_name": "Rival Rory",
		"party_roster": roster,
		"prize_money": 350,
		"is_apex_trial": false,
		"trial_id": "",
		"is_doubles": false,
		"battle_format": "singles_1v1",
		"event_flag_to_set": GameState.StoryFlags.DEFEATED_VEX_R1 if GameState != null else "rival_vex_r1_defeated",
		"habitat_id": GameState.current_habitat_id if GameState != null else "cycad_trail",
		"weather": GameState.current_overworld_weather if GameState != null else "clear",
	}


func _exit_tree() -> void:
	if GameState != null:
		if GameState.has_signal("story_flag_changed") and GameState.story_flag_changed.is_connected(_on_story_state_changed):
			GameState.story_flag_changed.disconnect(_on_story_state_changed)
		if GameState.has_signal("apex_trial_cleared") and GameState.apex_trial_cleared.is_connected(_on_story_state_changed):
			GameState.apex_trial_cleared.disconnect(_on_story_state_changed)
	_close_dialogue(false)


func get_resolved_archetype_id() -> String:
	if not archetype_id.strip_edges().is_empty():
		return CharacterArchetypeRegistry.resolve_archetype_id(archetype_id, "", npc_name)
	return CharacterArchetypeRegistry.resolve_archetype_id(character_role_hint, "", npc_name)


func get_current_portrait_mood() -> String:
	return _active_mood


func get_active_voice_pitch() -> float:
	return _active_voice_pitch


func _ensure_collider_and_visual() -> void:
	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var shape := RectangleShape2D.new()
		if prop_style == "npc":
			shape.size = Vector2(12.0, 10.0)
		elif prop_style == "signpost":
			shape.size = Vector2(10.0, 8.0)
		else:
			shape.size = Vector2(14.0, 10.0)
		col.shape = shape
		add_child(col)

	if sprite_texture != null:
		_sprite = Sprite2D.new()
		_sprite.name = "PropSprite"
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.texture = sprite_texture
		var sc := clampf(26.0 / maxf(1.0, sprite_texture.get_size().y), 0.18, 1.0)
		_sprite.scale = Vector2(sc, sc)
		_sprite.position = Vector2(0.0, -6.0)
		add_child(_sprite)
	elif prop_style == "npc":
		_char_sprite = BW2CharacterSprite.new()
		_char_sprite.name = "NPCCharacterSprite"
		_char_sprite.target_height_px = 28.0
		add_child(_char_sprite)
		var hint_key := character_role_hint.strip_edges().to_lower()
		var eff_arch := get_resolved_archetype_id()
		if not hint_key.is_empty() and BW2CharacterSprite.SHEET_BY_ROLE.has(hint_key):
			_char_sprite.set_character_role(hint_key)
		else:
			_char_sprite.set_character_role(eff_arch if not eff_arch.is_empty() else (character_role_hint if not character_role_hint.is_empty() else npc_name))
	queue_redraw()


func _is_flag_active(flag_key: String) -> bool:
	var key := flag_key.strip_edges()
	if key.is_empty():
		return false
	if key == "is_prime_sovereign":
		return GameState.is_prime_sovereign
	if key == "has_shiny_charm":
		return GameState.has_shiny_charm()
	return bool(GameState.get_flag(key, false))


func _normalize_lines(raw_val: Variant) -> PackedStringArray:
	var out := PackedStringArray()
	if raw_val is PackedStringArray:
		for s in (raw_val as PackedStringArray):
			if not str(s).strip_edges().is_empty():
				out.append(str(s))
	elif raw_val is Array:
		for item in (raw_val as Array):
			var s := str(item).strip_edges()
			if not s.is_empty():
				out.append(s)
	elif raw_val is String:
		var s := (raw_val as String).strip_edges()
		if not s.is_empty():
			out.append(s)
	return out


func resolve_active_dialogue() -> Dictionary:
	# 0. Central Story-Flag-Aware DialogueDatabase lookup by unique dialogue_id / npc_id
	var eff_id := get_effective_dialogue_id()
	if not eff_id.is_empty() and DialogueDatabase.has_entry(eff_id):
		var db_entry := DialogueDatabase.get_dialogue(eff_id)
		var db_lines := _normalize_lines(db_entry.get("lines", PackedStringArray()))
		if not db_lines.is_empty():
			return {
				"source": "db:%s:%s" % [eff_id, str(db_entry.get("stage", "default"))],
				"dialogue_id": eff_id,
				"speaker": str(db_entry.get("speaker", npc_name)),
				"role_hint": str(db_entry.get("role_hint", character_role_hint)),
				"stage": str(db_entry.get("stage", "default")),
				"triggers_battle": bool(db_entry.get("triggers_battle", false)),
				"battle_id": str(db_entry.get("battle_id", "")),
				"lines": db_lines,
				"act": GameState.get_current_story_act() if GameState != null else 1,
			}

	# 0b. Phase 4 Badge-Milestone & Character-Specific Dynamic Commentary (richer than generic villager fallbacks!)
	var dynamic_react := _resolve_phase4_badge_and_quest_dialogue(eff_id)
	if not dynamic_react.is_empty():
		return dynamic_react

	# 1. Flag override priority check
	for prio_key in flag_priority_order:
		var fk := str(prio_key).strip_edges()
		if flag_override_dialogue.has(fk) and _is_flag_active(fk):
			var lines := _normalize_lines(flag_override_dialogue[fk])
			if not lines.is_empty():
				return { "source": "flag:" + fk, "lines": lines, "act": GameState.get_current_story_act() }

	for raw_fk in flag_override_dialogue.keys():
		var fk := str(raw_fk).strip_edges()
		if _is_flag_active(fk):
			var lines := _normalize_lines(flag_override_dialogue[raw_fk])
			if not lines.is_empty():
				return { "source": "flag:" + fk, "lines": lines, "act": GameState.get_current_story_act() }

	# 2. Act-reactive fallback (current act downward to 1)
	var cur_act: int = 4 if GameState.is_prime_sovereign else clampi(GameState.get_current_story_act(), 1, 4)
	for try_act in range(cur_act, 0, -1):
		var raw_entry: Variant = null
		if dialogue_by_act.has(try_act):
			raw_entry = dialogue_by_act[try_act]
		elif dialogue_by_act.has(str(try_act)):
			raw_entry = dialogue_by_act[str(try_act)]
		if raw_entry != null:
			var lines := _normalize_lines(raw_entry)
			if not lines.is_empty():
				return _apply_pre_starter_npc_guard({ "source": "act:%d" % try_act, "lines": lines, "act": try_act })

	return {
		"source": "default",
		"lines": PackedStringArray(["The amber conduits hum softly across the Triassic Basin."]),
		"act": cur_act,
	}


func _apply_pre_starter_npc_guard(res: Dictionary) -> Dictionary:
	## Ensures town & cottage NPCs never talk as if the player already owns a companion while party is empty!
	if prop_style != "npc" or GameState == null:
		return res
	if not GameState.party.is_empty() or bool(GameState.get_flag(StoryFlags.HAS_STARTER, false)):
		return res
	var low_id := ("%s %s" % [npc_id, npc_name]).to_lower()
	for exempt in ["valencius", "professor", "prof", "mom", "clara", "vex", "kaia", "rival"]:
		if low_id.contains(exempt):
			return res
	var raw_lines := res.get("lines", PackedStringArray()) as PackedStringArray
	var joined := " ".join(raw_lines).to_lower()
	var assumes_party := false
	for pat in ["your partner", "your team", "your squad", "your party", "your creature", "your dino", "your starter", "heals your", "jog a partner", "wears your squad", "like your team", "poké ball", "poke ball"]:
		if joined.contains(pat):
			assumes_party = true
			break
	if not assumes_party:
		return res
	var met_prof := bool(GameState.get_flag(StoryFlags.ACT1_PROF_ROUTE1_HELP_REQUESTED, false))
	var safe_lines := PackedStringArray([
		"Heading to Professor von Valencius's Lab to pick your very first partner? Come back and visit once you've bonded with your new companion!" if met_prof else "I heard Professor von Valencius hurried north toward Route 1 just now! Once he trusts you with your first companion, stop back by anytime!",
	])
	var patched := res.duplicate(true)
	patched["source"] = "pre_starter_guard"
	patched["lines"] = safe_lines
	return patched


func interact(player_node: OverworldPlayer = null) -> Dictionary:
	if not refresh_story_visibility():
		return {}
	if is_talking:
		handle_confirm_input()
		return {}

	var resolved := resolve_active_dialogue()
	var local_pages := preload("res://scripts/quests/last_train.gd").talk(get_effective_dialogue_id())
	if not local_pages.is_empty():
		resolved.lines = local_pages
	if not flag_to_set_on_read.strip_edges().is_empty():
		GameState.set_flag(flag_to_set_on_read.strip_edges(), true, false)
	if prop_style == "lore_tablet" and GameState != null:
		var tid := get_effective_dialogue_id()
		if not tid.is_empty():
			var scan := record_tablet_scan(tid)
			if not scan.is_empty():
				var pages := (resolved.lines as PackedStringArray).duplicate()
				pages.append_array(scan)
				resolved.lines = pages
	_active_lines = resolved["lines"] as PackedStringArray
	if _active_lines.is_empty():
		return resolved

	_active_speaker_override = str(resolved.get("speaker", npc_name))
	_active_role_override = str(resolved.get("role_hint", character_role_hint))
	_pending_battle_id = str(resolved.get("battle_id", "")) if bool(resolved.get("triggers_battle", false)) else ""

	is_talking = true
	_active_player = player_node
	if _active_player == null and is_inside_tree() and get_tree() != null:
		var raw_p := get_tree().get_first_node_in_group("player")
		if raw_p is OverworldPlayer:
			_active_player = raw_p as OverworldPlayer
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)
	var vp := get_viewport()
	if vp != null:
		vp.gui_release_focus()

	_line_index = 0
	_opened_at_msec = Time.get_ticks_msec()
	is_walking = false
	if is_instance_valid(_active_player):
		var to_p := _active_player.global_position - global_position
		if to_p.length_squared() > 1.0:
			current_facing = Vector2.RIGHT if absf(to_p.x) >= absf(to_p.y) and to_p.x >= 0.0 else (Vector2.LEFT if absf(to_p.x) >= absf(to_p.y) else (Vector2.DOWN if to_p.y >= 0.0 else Vector2.UP))
			if is_instance_valid(_char_sprite):
				_char_sprite.set_facing_dir(current_facing)
				_char_sprite.update_locomotion(current_facing, false, false, 0.0)
	_open_dialogue_box()
	_show_current_line()
	if AudioManager != null:
		if prop_style == "lore_tablet":
			BattleSFX.play_cue("sfx_relic_pedestal", self)
		else:
			AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
	dialogue_started.emit(str(resolved["source"]), _active_lines)
	return resolved


func _resolve_phase4_badge_and_quest_dialogue(eff_id: String) -> Dictionary:
	## Authentic Pokémon Badge-Milestone & Character-Specific Story Reactions + Field Gifts!
	if GameState == null or prop_style != "npc":
		return {}
	var badges: int = GameState.cleared_apex_trials.size()
	var kpg_stopped: bool = bool(GameState.get_flag("project_kpg_stopped", false))
	var logs_found: bool = bool(GameState.get_flag("syndicate_act2_ashcradle_cleared", false)) or bool(GameState.get_flag(StoryFlags.ACT2_VESPERA_REVEAL_SEEN, false))
	if eff_id == "ochrebasin_quarry_guide":
		if GameState.is_prime_sovereign:
			return {
				"source": "badge_react:dax_sovereign",
				"lines": PackedStringArray([
					"[mood=happy]Epoch Champion! Every quarry crew from Basalt Haven to Pteros Peak raised a mug when you beat the Apex Observatory!",
					"[mood=neutral]Warden Monty still cracks a grin whenever your name comes up. Drop by the quarry anytime—this town will always have your back."
				]),
				"act": 4,
			}
		if kpg_stopped or badges >= 8:
			return {
				"source": "badge_react:dax_8badges",
				"lines": PackedStringArray([
					"[mood=surprised]All %d Apex Emblems AND you tore down the Society's Grand Synchronizer?! You've come a long way since that quiet kid from Basalt Haven." % badges,
					"[mood=happy]Steamworks and the Epoch Council are waiting at the summit. Go claim the Accord!"
				]),
				"act": 3,
			}
		if badges >= 4:
			var bonus_lines := PackedStringArray([
				"[mood=surprised]Whoa—%d Apex Emblems already?! Back when March and Prof. von Valencius surveyed this quarry together, nobody dreamed a rookie would climb this fast." % badges,
			])
			if logs_found:
				bonus_lines.append("[mood=angry]If March's really forcing a Tri-Core Splice from those old stasis logs, she's forgotten why the Accord was forged in the first place.")
			if not bool(GameState.get_flag("dax_midgame_gift_claimed", false)):
				GameState.set_flag("dax_midgame_gift_claimed", true, false)
				GameState.add_item("ultra_ball", 2)
				GameState.relic_shards += 1
				bonus_lines.append("[mood=happy]Here—take 2 Ultra Balls and a spare Relic Shard our dig team struck this morning. Show the Society what real Basin steel looks like!")
			return { "source": "badge_react:dax_4badges", "lines": bonus_lines, "act": 2 }
	elif eff_id == "ochrebasin_trial_scout":
		if badges >= 4 and not kpg_stopped:
			return {
				"source": "badge_react:lena_midgame",
				"lines": PackedStringArray([
					"[mood=happy]%d Apex Emblems on your case! From Monty's quarry ring all the way across the Basin—you're practically a walking legend already." % badges,
					"[mood=neutral]Rumor says Rory tore through Whitecap Village looking for answers about March's stasis vaults. Watch his flank if you catch up!"
				]),
				"act": 2,
			}
	return {}


const TRACK_QUEST := "side_fourth_footprint"
# Same order as the journal objectives. Reading a later slab first is valid.
const TABLET_TRACES := {
	"tablet_01_accord_genesis": "Under the inscription, three deep toe marks. A fourth, no bigger than your thumbnail, sits inside one of them.",
	"tablet_02_quarry_oath": "A quarry rubbing shows two sets of tracks. Someone traced over the smaller set in red and wrote SENSOR NOISE.",
	"tablet_03_panthalassa_tide": "Salt crystals mark the old waterline. The small tracks stop at the edge. The big ones turn back.",
	"tablet_04_worldhearth_forge": "A heat scan finds a second trail under the ash. Whatever laid those huge prints crossed the lava twice.",
	"tablet_05_stasis_lament": "A frozen imprint of feathers covers the little tracks. One creature spread a wing over the other.",
	"tablet_06_solar_plume_oath": "On the last strip of amber, the small tracks are out in front. The big ones follow.",
}


static func record_tablet_scan(tid: String) -> PackedStringArray:
	var pages := PackedStringArray()
	if not TABLET_TRACES.has(tid) or QuestManager.is_quest_completed(TRACK_QUEST):
		return pages
	var flag := "lore_tablet_read_" + tid
	var fresh := not bool(GameState.get_flag(flag, false))
	if fresh:
		GameState.set_flag(flag, true, false)
		pages.append(TABLET_TRACES[tid])
	var found := _count_discovered_lore_tablets()
	if found == TABLET_TRACES.size():
		pages.append("Your Gear lines up the six rubbings. The Grid counted one animal with a limp. The fossil shows a parent teaching its young to cross.")
		pages.append("Curator Buckland sent a field kit from Kindle Museum! Two DNA Splicers, a DNA Reverser and ₽3,500. His note reads, ‘Keep both sets of tracks.’")
		QuestManager.complete_quest(TRACK_QUEST, false)
		AudioManager.play_jingle("item_get")
	else:
		var ids := TABLET_TRACES.keys()
		for index in ids.size():
			if not bool(GameState.get_flag("lore_tablet_read_" + ids[index], false)):
				var state := QuestManager.set_quest_progress(TRACK_QUEST, found, index, false)
				pages.append("Field notes  •  %d/6   %s" % [found, state.get("objective", "")])
				break
	return pages


static func _count_discovered_lore_tablets() -> int:
	var count := 0
	for tid in TABLET_TRACES:
		if bool(GameState.get_flag("lore_tablet_read_" + tid, false)):
			count += 1
	return count


func _resolve_role_subtitle(shown_speaker: String) -> Dictionary:
	if not speaker_subtitle.strip_edges().is_empty():
		var col := Color("#FFD274") if prop_style == "lore_tablet" else Color("#8CEEFF")
		var sub_txt := speaker_subtitle.strip_edges().to_upper()
		if prop_style == "lore_tablet":
			var found_n := maxi(1, _count_discovered_lore_tablets())
			sub_txt = "%s · ✦ %d/6" % [sub_txt, found_n]
		return { "text": sub_txt, "col": col }
	if prop_style == "lore_tablet":
		var era_tag := lore_tablet_era.strip_edges().to_upper()
		if era_tag.is_empty():
			era_tag = "ANCIENT"
		var found_n := maxi(1, _count_discovered_lore_tablets())
		return { "text": "%s ERA · ✦ %d/6" % [era_tag, found_n], "col": Color("#FFD274") }
	if prop_style == "signpost":
		return { "text": "FIELD SIGNPOST", "col": Color("#A8CEE6") }
	var low := ("%s %s %s" % [shown_speaker, npc_id, character_role_hint]).to_lower()
	if low.contains("foreman") or low.contains("dax"):
		return { "text": "OCHRE TOWN QUARRY GUILD", "col": Color("#F4BE68") }
	if low.contains("trial_scout") or low.contains("lena"):
		return { "text": "OCHRE TOWN SCOUT", "col": Color("#8CEEFF") }
	if low.contains("warden"):
		return { "text": "WARDEN", "col": Color("#FF9E58") }
	if low.contains("vex") or low.contains("rival"):
		return { "text": "BASIN CHALLENGER", "col": Color("#FFB858") }
	if low.contains("valencius") or low.contains("prof"):
		return { "text": "PALEO-RESEARCHER", "col": Color("#8CEEFF") }
	if low.contains("syndicate") or low.contains("vespera") or low.contains("korr"):
		return { "text": "PRESERVATION SOCIETY", "col": Color("#E07CFF") }
	return {}


func is_dialogue_open() -> bool:
	return is_talking


func get_current_line_index() -> int:
	return _line_index


func is_dialogue_typing() -> bool:
	return is_talking and not _line_complete


func is_chevron_visible() -> bool:
	return is_instance_valid(_prompt_lbl) and _prompt_lbl.visible


func get_lockout_remaining() -> float:
	return _input_lockout


func handle_confirm_input() -> String:
	## Classic Pokémon snappy confirm handler: instant-reveals while typing + 0.12s advance debounce!
	if not is_talking:
		return "inactive"
	if not _line_complete:
		_finish_current_line_instantly()
		return "completed_line"
	if _input_lockout > 0.0:
		return "ignored_lockout"
	advance_or_close()
	return "advanced" if is_talking else "closed"


func advance_or_close() -> void:
	if not is_talking:
		return
	if not _line_complete:
		_finish_current_line_instantly()
		return
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.0, -4.0, "SFX_UI")
	_line_index += 1
	if _line_index >= _active_lines.size():
		_close_dialogue(false)
		return
	_show_current_line()


func _open_dialogue_box() -> void:
	if is_instance_valid(_dlg_layer):
		return
	var vp := get_viewport()
	if vp != null:
		vp.gui_release_focus()
	_dlg_layer = CanvasLayer.new()
	_dlg_layer.name = "DynamicLoreDialogueLayer"
	_dlg_layer.layer = 68
	_dlg_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_dlg_layer)
	MesozoicUIStyle.register_active_dialogue(_dlg_layer)

	# Unified Bronze-and-Navy HD-2D Speaker Nameplate (1:1 aligned with res://ui/dialogue_box.tscn!)
	_name_tab = PanelContainer.new()
	_name_tab.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_name_tab.position = Vector2(16.0, 154.0)
	_name_tab.z_index = 2
	_name_tab.add_theme_stylebox_override(
		"panel",
		HD2DDialogueBox._make_9patch(HD2DDialogueBox.NAMEPLATE_TEX_PATH, 7, 10, 10, 4, 4, Color("#101828"), Color("#FFE282"))
	)
	_dlg_layer.add_child(_name_tab)

	var hdr_hbox := HBoxContainer.new()
	hdr_hbox.add_theme_constant_override("separation", 5)
	hdr_hbox.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_name_tab.add_child(hdr_hbox)

	_speaker_lbl = Label.new()
	var shown_speaker := _active_speaker_override if not _active_speaker_override.is_empty() else npc_name
	_speaker_lbl.text = shown_speaker.to_upper()
	_speaker_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_speaker_lbl, 7, Color("#FFE58A"))
	hdr_hbox.add_child(_speaker_lbl)

	_role_pill_lbl = Label.new()
	var rmeta := _resolve_role_subtitle(shown_speaker)
	var rtxt := str(rmeta.get("text", ""))
	_role_pill_lbl.text = "· " + rtxt if not rtxt.is_empty() else ""
	_role_pill_lbl.visible = not rtxt.is_empty()
	_role_pill_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_role_pill_lbl, 6, rmeta.get("col", Color("#8CEEFF")) as Color)
	hdr_hbox.add_child(_role_pill_lbl)

	var panel := PanelContainer.new()
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.position = Vector2(10.0, 170.0)
	panel.custom_minimum_size = Vector2(364.0, 64.0)
	panel.size = Vector2(364.0, 64.0)
	panel.clip_contents = true
	panel.add_theme_stylebox_override(
		"panel",
		HD2DDialogueBox._make_9patch(HD2DDialogueBox.MAIN_FRAME_TEX_PATH, 12, 11, 11, 9, 7, Color("#101828"), Color("#D8A44A"))
	)
	_dlg_layer.add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	panel.add_child(hbox)

	_portrait_frame = PanelContainer.new()
	_portrait_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait_frame.custom_minimum_size = Vector2(46.0, 46.0)
	_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_portrait_frame.add_theme_stylebox_override(
		"panel",
		HD2DDialogueBox._make_9patch(HD2DDialogueBox.PORTRAIT_FRAME_TEX_PATH, 5, 3, 3, 3, 2, Color("#0C1322"), Color("#D8A44A"))
	)
	hbox.add_child(_portrait_frame)

	_portrait_rect = TextureRect.new()
	_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait_rect.custom_minimum_size = Vector2(40.0, 40.0)
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_frame.add_child(_portrait_rect)

	var default_portrait := _resolve_story_or_archetype_portrait(shown_speaker, "neutral") if prop_style == "npc" else null
	_portrait_rect.texture = default_portrait
	_portrait_frame.visible = default_portrait != null

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 2)
	hbox.add_child(vbox)

	_text_lbl = Label.new()
	_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_lbl.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_text_lbl.clip_text = true
	_text_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_label(_text_lbl, 8, Color("#FBF5E6"))
	_text_lbl.add_theme_constant_override("line_spacing", 3)
	vbox.add_child(_text_lbl)

	_page_lbl = Label.new()
	_page_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_page_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(_page_lbl, 6, Color("#FFE282"))
	vbox.add_child(_page_lbl)

	_prompt_lbl = _page_lbl
	_prompt_lbl.visible = true
	_prompt_lbl.modulate.a = 0.0


func _resolve_story_or_archetype_portrait(speaker_label: String, mood: String = "neutral") -> Texture2D:
	if prop_style != "npc":
		return null
	var sp_low := speaker_label.strip_edges().to_lower()
	if not sp_low.is_empty():
		var direct_path := str(HD2DDialogueBox.SPEAKER_PORTRAIT_ALIASES.get(sp_low, ""))
		if not direct_path.is_empty() and ResourceLoader.exists(direct_path):
			return ResourceLoader.load(direct_path) as Texture2D
		var sp_key := sp_low.replace(" ", "_")
		if BW2CharacterSprite.PORTRAIT_BY_ROLE.has(sp_key):
			var bp := BW2CharacterSprite.load_portrait(sp_key, mood)
			if bp != null:
				return bp
	var role_key := (_active_role_override if not _active_role_override.is_empty() else character_role_hint).strip_edges().to_lower()
	if not role_key.is_empty():
		var rp := BW2CharacterSprite.load_portrait(role_key, mood)
		if rp != null:
			return rp
	var arch_id := _active_archetype_id if not _active_archetype_id.is_empty() else get_resolved_archetype_id()
	if not arch_id.is_empty():
		return CharacterArchetypeRegistry.load_portrait(arch_id, mood)
	return null


func _apply_portrait_mood(mood: String, pop_anim: bool = false) -> void:
	var m := mood.strip_edges().to_lower()
	if not CharacterArchetypeRegistry.VALID_MOODS.has(m):
		m = "neutral"
	var changed := m != _active_mood
	_active_mood = m
	if prop_style != "npc" or not is_instance_valid(_portrait_frame) or not is_instance_valid(_portrait_rect):
		return
	var shown_spk := _active_speaker_override if not _active_speaker_override.is_empty() else npc_name
	var p_tex := _resolve_story_or_archetype_portrait(shown_spk, m)
	_portrait_rect.texture = p_tex
	_portrait_frame.visible = p_tex != null
	if pop_anim and changed and is_inside_tree() and _portrait_frame.visible:
		_portrait_rect.position.y = -2.0
		var tw := create_tween()
		tw.tween_property(_portrait_rect, "position:y", 0.0, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _show_current_line() -> void:
	if not is_instance_valid(_text_lbl) or _line_index < 0 or _line_index >= _active_lines.size():
		return
	var line_txt: String = _active_lines[_line_index]
	var line_speaker := _active_speaker_override if not _active_speaker_override.is_empty() else npc_name
	var portrait_hint := _active_role_override if not _active_role_override.is_empty() else get_resolved_archetype_id()
	# Optional inline multi-speaker beat prefix: "[SPEAKER:role_id|Display Name] Actual text"
	if line_txt.begins_with("[SPEAKER:") and line_txt.contains("] "):
		var close_idx := line_txt.find("] ")
		var meta := line_txt.substr(9, close_idx - 9)
		line_txt = line_txt.substr(close_idx + 2)
		var parts := meta.split("|", false, 1)
		if parts.size() >= 2:
			portrait_hint = parts[0].strip_edges()
			line_speaker = parts[1].strip_edges()
		elif parts.size() == 1:
			portrait_hint = parts[0].strip_edges()
			line_speaker = portrait_hint.capitalize()

	_active_archetype_id = CharacterArchetypeRegistry.resolve_archetype_id(portrait_hint, "", line_speaker)
	_active_voice_pitch = CharacterArchetypeRegistry.get_voice_blip_pitch(_active_archetype_id)
	_active_parsed_line = CharacterArchetypeRegistry.parse_mood_tags(line_txt)
	var clean_txt := str(_active_parsed_line.get("clean_text", line_txt))
	if GameState != null:
		line_speaker = GameState.format_story_text(line_speaker)
		clean_txt = GameState.format_story_text(clean_txt)
	_last_blip_char = -1

	if is_instance_valid(_speaker_lbl):
		_speaker_lbl.text = line_speaker.to_upper()
	if is_instance_valid(_role_pill_lbl):
		var rmeta := _resolve_role_subtitle(line_speaker)
		var rtxt := str(rmeta.get("text", ""))
		_role_pill_lbl.text = "· " + rtxt if not rtxt.is_empty() else ""
		_role_pill_lbl.visible = not rtxt.is_empty()
		if not rtxt.is_empty():
			_role_pill_lbl.add_theme_color_override("font_color", rmeta.get("col", Color("#8CEEFF")) as Color)
	if is_instance_valid(_name_tab):
		_name_tab.reset_size()
	if is_instance_valid(_page_lbl):
		if _active_lines.size() > 1:
			_page_lbl.text = "[%d/%d]  ▼ [ENTER / E]" % [_line_index + 1, _active_lines.size()]
		else:
			_page_lbl.text = "▼ [ENTER / E]"
	_text_lbl.text = clean_txt
	_chevron_bob_t = 0.0
	var instant: bool = TrainerSettings != null and TrainerSettings.is_instant_text_active()
	var cps: float = TrainerSettings.get_typewriter_cps() if TrainerSettings != null else 38.0
	if instant or cps <= 0.0 or cps >= 500.0 or clean_txt.is_empty():
		_visible_chars = float(clean_txt.length())
		_text_lbl.visible_characters = -1
		_line_complete = true
		_input_lockout = ADVANCE_DEBOUNCE_SEC
		_apply_portrait_mood(CharacterArchetypeRegistry.get_mood_for_char_count(_active_parsed_line, -1), false)
		if is_instance_valid(_prompt_lbl):
			_prompt_lbl.visible = true
			_prompt_lbl.modulate.a = 1.0
	else:
		_visible_chars = 0.0
		_text_lbl.visible_characters = 0
		_line_complete = false
		_input_lockout = 0.0
		_apply_portrait_mood(str(_active_parsed_line.get("initial_mood", "neutral")), false)
		if is_instance_valid(_prompt_lbl):
			_prompt_lbl.visible = true
			_prompt_lbl.modulate.a = 0.0


func _finish_current_line_instantly() -> void:
	if is_instance_valid(_text_lbl):
		_text_lbl.visible_characters = -1
	_line_complete = true
	_input_lockout = ADVANCE_DEBOUNCE_SEC
	if AudioManager != null and AudioManager.has_method("stop_dialogue_bleeps"):
		AudioManager.stop_dialogue_bleeps()
	_apply_portrait_mood(CharacterArchetypeRegistry.get_mood_for_char_count(_active_parsed_line, -1), true)
	if is_instance_valid(_prompt_lbl):
		_prompt_lbl.visible = true
		_prompt_lbl.modulate.a = 1.0


func _close_dialogue(trigger_pending_battle: bool = true) -> void:
	if not is_talking and not is_instance_valid(_dlg_layer):
		return
	var battle_to_launch := _pending_battle_id if trigger_pending_battle else ""
	var battle_player := _active_player
	_pending_battle_id = ""
	_active_speaker_override = ""
	_active_role_override = ""
	is_talking = false
	if is_instance_valid(_dlg_layer):
		MesozoicUIStyle.unregister_active_dialogue(_dlg_layer)
		_dlg_layer.queue_free()
		_dlg_layer = null
	if battle_to_launch == "rival_vex_r1" and GameState != null and is_inside_tree():
		var ctx := build_rival_vex_r1_battle_context()
		rival_battle_requested.emit(battle_to_launch, ctx)
		dialogue_finished.emit()
		_active_player = null
		if is_instance_valid(battle_player):
			GameState.launch_battle(ctx, battle_player, "res://scenes/arena_battle.tscn")
		return
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)
		_active_player = null
	refresh_story_visibility()
	dialogue_finished.emit()


static func _extract_alnum_tokens(raw_text: String) -> PackedStringArray:
	var tokens := PackedStringArray()
	var buf := ""
	var low := raw_text.to_lower()
	for i in range(low.length()):
		var ch := low.unicode_at(i)
		var is_alnum := (ch >= 97 and ch <= 122) or (ch >= 48 and ch <= 57)
		if is_alnum:
			buf += char(ch)
		elif not buf.is_empty():
			tokens.append(buf)
			buf = ""
	if not buf.is_empty():
		tokens.append(buf)
	return tokens


func _uses_custom_walker_patrol() -> bool:
	return false


func _is_major_or_fixed_npc() -> bool:
	if prop_style != "npc" or _uses_custom_walker_patrol():
		return true
	var req := idle_movement_mode.strip_edges().to_lower()
	if req == "stationary":
		return true
	if req == "stroll" or req == "look_around":
		return false
	# Lobby visitors inside elemental gyms carry the gym's trial_id (which embeds the Warden's name)
	# in npc_id, e.g. "trial_02_mirei_lobby_visitor" — they are ambient fans, not the Warden!
	var id_low := npc_id.strip_edges().to_lower()
	var name_low := name.strip_edges().to_lower()
	if id_low.ends_with("_lobby_visitor") or name_low.contains("lobbyvisitor"):
		return false
	var low := ("%s %s %s %s" % [name, npc_id, npc_name, character_role_hint]).to_lower()
	for kw in MAJOR_OR_FIXED_NPC_SUBSTRINGS:
		if low.contains(kw):
			return true
	var toks := _extract_alnum_tokens(low)
	for kw in MAJOR_OR_FIXED_NPC_TOKENS:
		if toks.has(kw):
			return true
	return false


func has_idle_movement_active() -> bool:
	return _resolved_idle_mode != "stationary"


func _init_ambient_pokemon_movement() -> void:
	_idle_home_pos = position
	var base_f: Variant = get_meta("base_facing", Vector2.DOWN)
	current_facing = (base_f as Vector2) if (base_f is Vector2 and (base_f as Vector2).length_squared() > 0.01) else Vector2.DOWN
	_idle_rng.seed = absi((npc_id + npc_name + name + str(int(position.x))).hash()) + 3571
	var cur := get_parent()
	while cur != null:
		if cur is OverworldZone2D:
			_idle_owner_zone = cur as OverworldZone2D
			break
		cur = cur.get_parent()

	if _is_major_or_fixed_npc():
		_resolved_idle_mode = "stationary"
		return

	var req := idle_movement_mode.strip_edges().to_lower()
	if req == "auto":
		# Classic Pokémon ambient life: ~55% gentle 1-tile strolls, ~45% calm look-arounds!
		_resolved_idle_mode = "stroll" if (_idle_rng.randi() % 100) < 55 else "look_around"
	else:
		_resolved_idle_mode = req
	# Stroll perpendicular to base_facing in interiors (e.g., beside arcade cabinets / gym alcoves) or chosen axis outdoors
	if absf(current_facing.x) > 0.5:
		_idle_axis = Vector2.DOWN
	else:
		_idle_axis = Vector2.RIGHT if (_idle_rng.randi() % 2) == 0 else Vector2.DOWN
	_idle_timer = _idle_rng.randf_range(1.2, 3.2)


func _can_stroll_to(next_pos: Vector2, p_node: OverworldPlayer) -> bool:
	var par := get_parent()
	var next_global: Vector2 = (par as Node2D).to_global(next_pos) if par is Node2D else next_pos
	if is_instance_valid(p_node) and next_global.distance_to(p_node.global_position) < 30.0:
		return false
	if is_instance_valid(_idle_owner_zone) and _idle_owner_zone.is_point_blocked_for_creature_spawn(next_global, self, 4.0):
		return false
	var w2d := get_world_2d()
	if w2d != null and w2d.direct_space_state != null:
		var q := PhysicsRayQueryParameters2D.create(global_position, next_global, 1 | 2 | 4)
		q.exclude = [get_rid()]
		q.collide_with_bodies = true
		q.collide_with_areas = false
		if not w2d.direct_space_state.intersect_ray(q).is_empty():
			return false
	return true


func _tick_ambient_pokemon_movement(delta: float) -> void:
	if _resolved_idle_mode == "stationary" or not visible or _uses_custom_walker_patrol():
		is_walking = false
		return
	var ui_paused: bool = (
		is_talking
		or (GameState != null and GameState.is_pause_menu_open)
		or (MesozoicUIStyle != null and MesozoicUIStyle.is_any_dialogue_open())
	)
	if ui_paused:
		is_walking = false
		if is_instance_valid(_char_sprite):
			_char_sprite.update_locomotion(current_facing, false, false, delta)
		return

	var p_node: OverworldPlayer = null
	if is_inside_tree() and get_tree() != null:
		var raw_p := get_tree().get_first_node_in_group("player")
		if raw_p is OverworldPlayer:
			p_node = raw_p as OverworldPlayer
	if is_instance_valid(p_node) and global_position.distance_to(p_node.global_position) <= 34.0:
		is_walking = false
		var dp := p_node.global_position - global_position
		if dp.length_squared() > 1.0:
			current_facing = Vector2.RIGHT if absf(dp.x) >= absf(dp.y) and dp.x >= 0.0 else (Vector2.LEFT if absf(dp.x) >= absf(dp.y) else (Vector2.DOWN if dp.y >= 0.0 else Vector2.UP))
			if is_instance_valid(_char_sprite):
				_char_sprite.update_locomotion(current_facing, false, false, delta)
		return

	if _resolved_idle_mode == "look_around":
		is_walking = false
		_idle_timer -= delta
		if _idle_timer <= 0.0:
			_idle_timer = _idle_rng.randf_range(2.2, 4.4)
			var dirs: Array[Vector2] = [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2.UP]
			current_facing = dirs[_idle_rng.randi() % dirs.size()]
		if is_instance_valid(_char_sprite):
			_char_sprite.update_locomotion(current_facing, false, false, delta)
		return

	if _resolved_idle_mode == "stroll":
		if _idle_timer > 0.0:
			_idle_timer -= delta
			is_walking = false
			if is_instance_valid(_char_sprite):
				_char_sprite.update_locomotion(current_facing, false, false, delta)
			return
		var target := _idle_home_pos + _idle_axis * (_idle_dir_sign * stroll_distance_px)
		var diff := target - position
		var dist := diff.length()
		if dist <= 2.0:
			position = target
			_idle_dir_sign = -_idle_dir_sign
			is_walking = false
			var base_f: Variant = get_meta("base_facing", Vector2.DOWN)
			current_facing = (base_f as Vector2) if (base_f is Vector2 and (base_f as Vector2).length_squared() > 0.01) else Vector2.DOWN
			_idle_timer = _idle_rng.randf_range(2.0, 4.2)
			if is_instance_valid(_char_sprite):
				_char_sprite.update_locomotion(current_facing, false, false, delta)
			return
		var step_dir := diff / maxf(0.001, dist)
		var next_pos := position + step_dir * minf(dist, stroll_speed_px * delta)
		if not _can_stroll_to(next_pos, p_node):
			_idle_dir_sign = -_idle_dir_sign
			is_walking = false
			_idle_timer = _idle_rng.randf_range(1.4, 2.8)
			if is_instance_valid(_char_sprite):
				_char_sprite.update_locomotion(current_facing, false, false, delta)
			return
		position = next_pos
		is_walking = true
		current_facing = Vector2.RIGHT if absf(step_dir.x) >= absf(step_dir.y) and step_dir.x >= 0.0 else (Vector2.LEFT if absf(step_dir.x) >= absf(step_dir.y) else (Vector2.DOWN if step_dir.y >= 0.0 else Vector2.UP))
		if is_instance_valid(_char_sprite):
			_char_sprite.update_locomotion(current_facing, true, false, delta)


func _process(delta: float) -> void:
	if not is_talking:
		_tick_ambient_pokemon_movement(delta)
		return
	if _input_lockout > 0.0:
		_input_lockout = maxf(0.0, _input_lockout - delta)
	if not _line_complete and is_instance_valid(_text_lbl):
		var ff_mult: float = TrainerSettings.get_dialogue_fast_forward_mult() if TrainerSettings != null else 1.0
		var cps: float = (TrainerSettings.get_typewriter_cps() if TrainerSettings != null else 38.0) * ff_mult
		_visible_chars += cps * delta
		var total_len: int = _text_lbl.text.length()
		var cur_i: int = int(_visible_chars)
		if cur_i >= total_len:
			_finish_current_line_instantly()
		else:
			_text_lbl.visible_characters = cur_i
			var target_mood := CharacterArchetypeRegistry.get_mood_for_char_count(_active_parsed_line, cur_i)
			if target_mood != _active_mood:
				_apply_portrait_mood(target_mood, true)
			if cur_i > _last_blip_char and (cur_i % 3 == 0) and AudioManager != null:
				_last_blip_char = cur_i
				var ch_s := _text_lbl.text.substr(maxi(0, cur_i - 1), 1)
				if not ch_s.strip_edges().is_empty():
					AudioManager.play_dialogue_bleep(_active_voice_pitch, "dialogue_blip", -8.0)
	elif _line_complete and is_instance_valid(_prompt_lbl) and _prompt_lbl.visible:
		_chevron_bob_t += delta
		_prompt_lbl.modulate.a = 0.72 + 0.28 * sin(_chevron_bob_t * 5.2)


func _input(event: InputEvent) -> void:
	if not is_talking:
		return
	# Never abort multi-line NPC dialogue on Cancel/Esc — holding Esc/X fast-forwards typing only!
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return
	var is_ack: bool = event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
	if not is_ack and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_Z]:
			is_ack = true
	if not is_ack and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			is_ack = true
	if is_ack:
		get_viewport().set_input_as_handled()
		if Time.get_ticks_msec() - _opened_at_msec < 140:
			return
		handle_confirm_input()


func _style_label(lbl: Label, size: int, color: Color) -> void:
	var fnt: Font = pixel_font
	if fnt == null:
		var base_f: Font = HD2DMenuIcons.get_display_font()
		if base_f != null:
			var fv := FontVariation.new()
			fv.base_font = base_f
			fv.variation_embolden = 0.0
			fv.spacing_space = 2
			fnt = fv
	if fnt != null:
		lbl.add_theme_font_override("font", fnt)
	var snapped_size: int = 8 if size <= 8 else (16 if size <= 16 else size)
	lbl.add_theme_font_size_override("font_size", snapped_size)
	lbl.add_theme_color_override("font_color", color)


func _draw() -> void:
	if (is_instance_valid(_sprite) and _sprite.visible) or (is_instance_valid(_char_sprite) and _char_sprite.has_valid_sheet()):
		return
	draw_circle(Vector2(0.0, 5.0), 6.5, Color(0.0, 0.0, 0.0, 0.34))
	match prop_style:
		"signpost":
			# Crisp carved-basalt (#1A1B20), aged-bronze (#8C6239) & amber-riveted (#F4A236) building signpost
			var sh_pts := PackedVector2Array()
			for i in range(14):
				var a := float(i) * TAU / 14.0
				sh_pts.append(Vector2(cos(a) * 9.0, 4.0 + sin(a) * 3.0))
			draw_colored_polygon(sh_pts, Color(0.02, 0.03, 0.06, 0.38))
			# Carved basalt stone pillar with bronze collar
			draw_rect(Rect2(-2.0, -5.0, 4.0, 9.0), Color("#2A2C34"))
			draw_rect(Rect2(-2.0, -5.0, 1.0, 9.0), Color("#14151A"))
			draw_rect(Rect2(-3.0, -6.0, 6.0, 2.0), Color("#8C6239"))
			# Beveled bronze double frame around dark basalt plaque
			draw_rect(Rect2(-12.0, -18.0, 24.0, 13.0), Color("#4E351F"))
			draw_rect(Rect2(-11.0, -17.0, 22.0, 11.0), Color("#8C6239"))
			draw_rect(Rect2(-10.0, -16.0, 20.0, 9.0), Color("#1A1B20"))
			# Amber-gold corner rivets & legible warm ivory lettering lines
			for rv in [Vector2(-10.0, -16.0), Vector2(9.0, -16.0), Vector2(-10.0, -8.0), Vector2(9.0, -8.0)]:
				draw_rect(Rect2(rv, Vector2(1.0, 1.0)), Color("#F4A236"))
			draw_rect(Rect2(-8.0, -14.0, 16.0, 1.0), Color("#F4A236"))
			draw_line(Vector2(-8.0, -11.5), Vector2(7.0, -11.5), Color("#F6E9CE"), 1.0)
			draw_line(Vector2(-8.0, -9.0), Vector2(4.0, -9.0), Color("#D4B483"), 1.0)
		"lore_tablet":
			# Ancient Carved Basalt-and-Amber Lore Stele (2D fallback visual)
			draw_rect(Rect2(-9.0, -2.0, 18.0, 7.0), Color("#2A2E38"))
			draw_rect(Rect2(-7.0, -22.0, 14.0, 21.0), Color("#363A48"))
			draw_rect(Rect2(-7.0, -22.0, 14.0, 21.0), Color("#B8843C"), false, 1.0)
			draw_line(Vector2(-4.0, -17.0), Vector2(4.0, -17.0), Color("#FFB840"), 1.5)
			draw_line(Vector2(-4.0, -12.5), Vector2(4.0, -12.5), Color("#FFD278"), 1.0)
			draw_line(Vector2(-3.0, -8.5), Vector2(3.0, -8.5), Color("#FFB840"), 1.0)
		"holo_kiosk":
			draw_rect(Rect2(-10.0, -8.0, 20.0, 12.0), Color("#1A1B20"))
			draw_rect(Rect2(-10.0, -8.0, 20.0, 12.0), Color("#8C6239"), false, 1.0)
			draw_rect(Rect2(-8.0, -20.0, 16.0, 12.0), Color(0.957, 0.635, 0.212, 0.28))
			draw_rect(Rect2(-8.0, -20.0, 16.0, 12.0), Color("#F4A236"), false, 1.5)
		_:
			draw_rect(Rect2(-6.0, -9.0, 12.0, 13.0), coat_color)
			draw_rect(Rect2(-5.0, -3.0, 10.0, 2.0), accent_color)
			draw_rect(Rect2(-4.5, -16.0, 9.0, 7.5), Color(0.94, 0.78, 0.64))
			draw_rect(Rect2(-5.0, -18.0, 10.0, 3.0), coat_color.darkened(0.35))

class_name DialogueDatabase
extends RefCounted

## Central Story-Flag-Aware Overworld Dialogue & Ambient Bark Database (res://systems/dialogue_database.gd).
## Eliminates shared mutable fallback text across NPCs and signs by resolving every entry
## strictly by unique dialogue_id / npc_id and returning freshly allocated copies.
## Static signs and props have allow_bark = false so they NEVER spawn floating speech bubbles.

const NARRATIVE_EXPANSION_PATH: String = "res://data/town_narrative_expansion.json"
const BATTLE_DIALOGUE_PATH: String = "res://data/battle_dialogue.json"

static var _narrative_db_cache: Dictionary = {}
static var _battle_dlg_db_cache: Dictionary = {}

const SIGN_AND_PROP_IDS: Array[String] = [
	"north_arch_route1_sign",
	"basalt_lab_plaque",
	"basalt_greenhouse_sign",
	"basalt_medbay_sign",
	"basalt_directory_sign",
	"route1_trail_sign",
]


static func _has_starter() -> bool:
	if GameState == null:
		return false
	if bool(GameState.get_flag(GameState.StoryFlags.HAS_STARTER, false)):
		return true
	return not GameState.party.is_empty()


static func _player_display_name() -> String:
	if GameState == null:
		return "Aurora"
	var raw := GameState.trainer_name.strip_edges()
	if raw.is_empty() or raw.to_upper() == "SCOUT" or raw.to_upper() == "AURORA":
		return "Aurora"
	return raw.to_lower().capitalize()


static func _defeated_vex_r1() -> bool:
	if GameState == null:
		return false
	if bool(GameState.get_flag(GameState.StoryFlags.DEFEATED_VEX_R1, false)):
		return true
	if GameState.is_trainer_defeated("rival_vex_lab_first"):
		return true
	if GameState.is_trainer_defeated("rival_vex_r1"):
		return true
	return GameState.is_trainer_defeated("rival_vex_stage_1")


static func _apex_trials_cleared() -> int:
	if GameState == null:
		return 0
	return GameState.cleared_apex_trials.size()


static func has_entry(dialogue_id: String) -> bool:
	var key := dialogue_id.strip_edges().to_lower()
	return key in [
		"rival_vex",
		"north_arch_route1_sign",
		"basalt_town_scout",
		"basalt_botanist",
		"basalt_old_angler",
		"basalt_youngster",
		"basalt_lab_plaque",
		"basalt_greenhouse_sign",
		"basalt_medbay_sign",
		"basalt_directory_sign",
		"route1_trail_sign",
		"route1_syndicate_grunt",
		"route1_vex_warning",
		"medbay_nurse",
		"medbay_mart_clerk",
		"medbay_amberbox_pc",
		"medbay_waiting_npc",
	]


static func allows_ambient_bark(dialogue_id: String) -> bool:
	var key := dialogue_id.strip_edges().to_lower()
	if key.is_empty() or SIGN_AND_PROP_IDS.has(key):
		return false
	return not get_bark(key).is_empty()


static func get_bark(dialogue_id: String) -> String:
	var key := dialogue_id.strip_edges().to_lower()
	if key.is_empty() or SIGN_AND_PROP_IDS.has(key):
		return ""

	match key:
		"rival_vex":
			if not _has_starter():
				return "Still haven't claimed a partner, %s? Don't fossilize in the square." % _player_display_name()
			if not _defeated_vex_r1():
				return "Step up by the north arch—let's see if your pick survives natural selection."
			return "Enjoy your fluke—next era belongs to me."
		"basalt_town_scout":
			if not _has_starter():
				return "Saw Prof. Von Valencius hurry north toward Route 1!"
			return "Mom heals your team at home—Ochrebasin north has the first Med-Bay!"
		"basalt_botanist":
			return "Fresh Oran-Sap Berries and Sweet Amber-Honey!"
		"basalt_old_angler":
			if not _has_starter():
				return "Come back once you have a partner, kid!"
			return "Something big is biting near the pier..."
		"basalt_youngster":
			if not _has_starter():
				return "Waiting to get your very first dinosaur partner?"
			return "Did you see the glowing conduits on the Lab?"
		"route1_syndicate_grunt":
			if GameState != null and bool(GameState.get_flag(GameState.StoryFlags.PROJECT_KPG_STOPPED, false)):
				return "The siphon rigs are shut down for good..."
			return "Move along, kid—Obsidian Syndicate extraction in progress."
		"route1_vex_warning":
			if not _defeated_vex_r1():
				return "Scavengers in Syndicate coats—beneath real Apex trainers."
			return "Keep digging—I'll beat you to Ochrebasin's Trial!"
		_:
			return ""


static func get_dialogue(dialogue_id: String) -> Dictionary:
	## Always returns a fresh Dictionary + fresh PackedStringArray (never shared mutable state).
	var key := dialogue_id.strip_edges().to_lower()
	match key:
		"rival_vex":
			if not _has_starter():
				var met_prof := GameState != null and bool(GameState.get_flag(StoryFlags.ACT1_PROF_ROUTE1_HELP_REQUESTED, false))
				var vex_pre_line := "Professor Von Valencius sent you back to the Lab, huh? Hurry up and claim your starter—I'll take the apex counter." if met_prof else "Heard Professor Von Valencius rushed north onto Route 1. Go see what he needs before I beat you to the Lab."
				return {
					"id": key,
					"speaker": "Rival Vex",
					"role_hint": "rival",
					"stage": "pre_starter",
					"allow_bark": true,
					"bark": get_bark(key),
					"triggers_battle": false,
					"battle_id": "",
					"lines": PackedStringArray([vex_pre_line]),
				}
			if not _defeated_vex_r1():
				return {
					"id": key,
					"speaker": "Rival Vex",
					"role_hint": "rival",
					"stage": "challenge_r1",
					"allow_bark": true,
					"bark": get_bark(key),
					"triggers_battle": true,
					"battle_id": "rival_vex_r1",
					"lines": PackedStringArray([
						"Predictable pick—don't expect neighborly mercy. Let's see if that rookie survives natural selection in our first PB Ranked match!",
					]),
				}
			var trials_done := _apex_trials_cleared()
			var post_lines := PackedStringArray([
				"Tch—lucky tremor, %s. Enjoy it while it lasts; I'm heading deeper into the Kindle Isles to claim the first Apex Emblem ahead of you." % _player_display_name(),
			])
			if trials_done >= 1:
				post_lines.append("Already cleared %d Apex Trial%s? Good—crushing a worthy rival feels far better than swatting fossil-bait." % [trials_done, "" if trials_done == 1 else "s"])
			return {
				"id": key,
				"speaker": "Rival Vex",
				"role_hint": "rival",
				"stage": "post_r1_battle",
				"allow_bark": true,
				"bark": get_bark(key),
				"triggers_battle": false,
				"battle_id": "",
				"lines": post_lines,
			}

		"north_arch_route1_sign":
			return {
				"id": key,
				"speaker": "ROUTE 1 ARCH SIGN",
				"role_hint": "",
				"stage": "sign",
				"allow_bark": false,
				"bark": "",
				"triggers_battle": false,
				"battle_id": "",
				"lines": PackedStringArray([
					"North: Route 1 (Triassic Trail) — Watch for wild creatures in the tall grass!",
				]),
			}

		"basalt_town_scout":
			var elena_lines := PackedStringArray([
				"If your partner gets tired on Route 1, Mom always heals your whole team for free at home! Once you reach Ochrebasin up north, you'll find the first Med-Bay, Berry Stall, and Apricorn Smithy.",
			])
			if not _has_starter():
				var met_p := GameState != null and bool(GameState.get_flag(StoryFlags.ACT1_PROF_ROUTE1_HELP_REQUESTED, false))
				elena_lines = PackedStringArray([
					"Professor Von Valencius asked you to grab a partner at the Lab? Hurry right in—the wild creatures on Route 1 won't wait!" if met_p else "Looking for Professor Von Valencius? I saw him rushing up the northwest arch toward Route 1—stay clear of the tall grass until you have a partner of your own!",
				])
			return {
				"id": key,
				"speaker": "Neighbor Elena",
				"role_hint": "scout_female",
				"stage": "pre_starter" if not _has_starter() else "town",
				"allow_bark": true,
				"bark": get_bark(key),
				"triggers_battle": false,
				"battle_id": "",
				"lines": elena_lines,
			}

		"basalt_botanist":
			var tala_lines := PackedStringArray([
				"Fresh Oran-Sap Berries, Rich Volcanic Mulch, and Sweet Amber-Honey straight from the Triassic ridges!",
			])
			if not _has_starter():
				tala_lines = PackedStringArray([
					"Morning, %s! Once Professor Von Valencius trusts you with your very first companion, stop back by—I'll show you how Oran-Sap Berries keep a partner healthy!" % _player_display_name(),
				])
			return {
				"id": key,
				"speaker": "Botanist Tala",
				"role_hint": "mom",
				"stage": "pre_starter" if not _has_starter() else "stall",
				"allow_bark": true,
				"bark": get_bark(key),
				"triggers_battle": false,
				"battle_id": "",
				"lines": tala_lines,
			}

		"basalt_old_angler":
			var bram_lines := PackedStringArray([
				"Cast an Old Paleo-Rod off this wooden pier and you might haul up a Triassic reef swimmer!",
			])
			if not _has_starter():
				bram_lines = PackedStringArray([
					"Easy there, kid! The reef swimmers under this pier pack a real bite—go find Professor Von Valencius and get your first dinosaur partner before you try fishing!",
				])
			return {
				"id": key,
				"speaker": "Old Angler Bram",
				"role_hint": "warden_taro",
				"stage": "pre_starter" if not _has_starter() else "pier",
				"allow_bark": true,
				"bark": get_bark(key),
				"triggers_battle": false,
				"battle_id": "",
				"lines": bram_lines,
			}

		"basalt_youngster":
			var leo_lines := PackedStringArray([
				"Press [ESC] to check your Party, or open your creature's Summary to swap moves anytime!",
			])
			if not _has_starter():
				var met_p2 := GameState != null and bool(GameState.get_flag(StoryFlags.ACT1_PROF_ROUTE1_HELP_REQUESTED, false))
				leo_lines = PackedStringArray([
					"Whoa, you're about to pick your first dinosaur partner at the Lab?! Come show me which one you choose!" if met_p2 else "You haven't gotten your first partner yet, right? I saw Professor Von Valencius heading north toward Route 1—go check what he needs!",
				])
			return {
				"id": key,
				"speaker": "Youngster Leo",
				"role_hint": "scout_male",
				"stage": "pre_starter" if not _has_starter() else "town",
				"allow_bark": true,
				"bark": get_bark(key),
				"triggers_battle": false,
				"battle_id": "",
				"lines": leo_lines,
			}

		"basalt_lab_plaque":
			return {
				"id": key,
				"speaker": "VON VALENCIUS LAB PLAQUE",
				"role_hint": "",
				"stage": "sign",
				"allow_bark": false,
				"bark": "",
				"triggers_battle": false,
				"battle_id": "",
				"lines": PackedStringArray([
					"Von Valencius Paleo-Research Lab — Fossil Revival & Amber-Grid Studies.",
				]),
			}

		"basalt_greenhouse_sign":
			return {
				"id": key,
				"speaker": "MESOZOIC CONSERVATORY",
				"role_hint": "",
				"stage": "sign",
				"allow_bark": false,
				"bark": "",
				"triggers_battle": false,
				"battle_id": "",
				"lines": PackedStringArray([
					"Warm steam fogs the glass—rare Triassic ferns and amber saplings are thriving inside.",
				]),
			}

		"basalt_medbay_sign":
			return {
				"id": key,
				"speaker": "AMBER-CORE MED-BAY SIGN",
				"role_hint": "",
				"stage": "sign",
				"allow_bark": false,
				"bark": "",
				"triggers_battle": false,
				"battle_id": "",
				"lines": PackedStringArray([
					"Amber-Core Med-Bay — Free Partner Restoration (1F) & Kindle Guild Lounge (2F).",
				]),
			}

		"basalt_directory_sign":
			var act := GameState.get_current_story_act() if GameState != null else 1
			var dir_lines := PackedStringArray([
				"BASALT HAVEN — A Peaceful Starter Village Where Ancient Sparks Awaken.",
				"North: Von Valencius Lab | NW: Route 1 Arch | NE: Coastal Fishing Pier | South: Player's & Vex's Homes.",
			])
			if act == 2:
				dir_lines = PackedStringArray([
					"BASALT HAVEN — Bring newly excavated fossils back to Von Valencius's Revival Matrix anytime!",
				])
			elif act >= 3:
				dir_lines = PackedStringArray([
					"BASALT HAVEN — Look north from the Scenic Overlook: the Epoch Citadel awaits your challenge!",
				])
			return {
				"id": key,
				"speaker": "BASALT HAVEN SIGN",
				"role_hint": "",
				"stage": "sign",
				"allow_bark": false,
				"bark": "",
				"triggers_battle": false,
				"battle_id": "",
				"lines": dir_lines,
			}

		"route1_trail_sign":
			return {
				"id": key,
				"speaker": "ROUTE 1 TRAIL SIGN",
				"role_hint": "",
				"stage": "sign",
				"allow_bark": false,
				"bark": "",
				"triggers_battle": false,
				"battle_id": "",
				"lines": PackedStringArray([
					"ROUTE 1 — Triassic Trail: South to Basalt Haven | North to Sparkcrag City.",
					"Trainer Tip: Press [E] near Berry Trees or Soil Plots to harvest and plant berries!",
				]),
			}

		"route1_syndicate_grunt":
			var stopped := GameState != null and bool(GameState.get_flag(GameState.StoryFlags.PROJECT_KPG_STOPPED, false))
			var act_g := GameState.get_current_story_act() if GameState != null else 1
			var g_lines := PackedStringArray([
				"Back off, kid! Admin Sera flagged these Route 1 amber seams for priority extraction.",
				"Director Vespera says every crystal we pull saves this basin from another collapse. Move or get cleared!",
			])
			if stopped:
				g_lines = PackedStringArray([
					"The siphon rigs are dead. Guess Vespera's 'mercy' ended up hurting more than it saved...",
				])
			elif act_g >= 2:
				g_lines = PackedStringArray([
					"Tch... our Triassic taps are dry anyway. Everything worth taking is already routed to the Jurassic Canopy.",
				])
			return {
				"id": key,
				"speaker": "Syndicate Siphoner",
				"role_hint": "grunt",
				"stage": "postgame" if stopped else "active",
				"allow_bark": true,
				"bark": get_bark(key),
				"triggers_battle": false,
				"battle_id": "",
				"lines": g_lines,
			}

		"route1_vex_warning":
			var act_v := GameState.get_current_story_act() if GameState != null else 1
			var v_lines := PackedStringArray([
				"Tch... those Syndicate Siphoners are stripping Triassic amber veins like scavengers—totally beneath real trainers.",
				"I'm already heading north to claim Warden Taro's Trial in Ochrebasin. Don't get buried in the dust before Sparkcrag!",
			])
			if act_v >= 2:
				v_lines = PackedStringArray([
					"Every relay they touch goes sideways. Keep your squad sharp—I refuse to let scavengers steal my spotlight.",
				])
			return {
				"id": key,
				"speaker": "Rival Vex",
				"role_hint": "vex",
				"stage": "act_%d" % act_v,
				"allow_bark": true,
				"bark": get_bark(key),
				"triggers_battle": false,
				"battle_id": "",
				"lines": v_lines,
			}

		"medbay_nurse":
			return {
				"id": key,
				"speaker": "Med-Bay Nurse",
				"role_hint": "lab_assistant_f",
				"stage": "always",
				"allow_bark": false,
				"bark": "",
				"triggers_battle": false,
				"battle_id": "",
				"greeting": "Welcome to the Basalt Haven Med-Bay! We'll get your partners back to full strength in no time. Would you like me to heal your team?",
				"during_heal": "I'll take your partners for just a moment...",
				"after_heal": "Thank you for waiting! Your team is fighting fit and ready to go. We hope to see you again!",
				"declined": "No problem! Come back anytime your partners need a rest.",
				"lines": PackedStringArray([
					"Welcome to the Basalt Haven Med-Bay! We'll get your partners back to full strength in no time. Would you like me to heal your team?",
					"I'll take your partners for just a moment...",
					"Thank you for waiting! Your team is fighting fit and ready to go. We hope to see you again!",
				]),
			}

		"medbay_mart_clerk":
			return {
				"id": key,
				"speaker": "Tech-Mart Clerk",
				"role_hint": "lab_assistant_m",
				"stage": "always",
				"allow_bark": false,
				"bark": "",
				"triggers_battle": false,
				"battle_id": "",
				"lines": PackedStringArray([
					"Welcome! Stocking up on Capture Orbs or Medicine before heading out to Route 1?",
				]),
			}

		"medbay_amberbox_pc":
			return {
				"id": key,
				"speaker": "AmberBox PC",
				"role_hint": "",
				"stage": "always",
				"allow_bark": false,
				"bark": "",
				"triggers_battle": false,
				"battle_id": "",
				"lines": PackedStringArray([
					"Booted up the AmberBox Storage System! Access your stored creatures and party?",
				]),
			}

		"medbay_waiting_npc":
			return {
				"id": key,
				"speaker": "Resting Scout",
				"role_hint": "youngster",
				"stage": "always",
				"allow_bark": false,
				"bark": "",
				"triggers_battle": false,
				"battle_id": "",
				"lines": PackedStringArray([
					"There's nothing better than hearing that healing chime after a rough stretch on Route 1. Have you checked out the Guild Desk upstairs yet?",
				]),
			}

		_:
			return {}


static func load_narrative_expansion_db(force_reload: bool = false) -> Dictionary:
	if not force_reload and not _narrative_db_cache.is_empty():
		return _narrative_db_cache
	if not FileAccess.file_exists(NARRATIVE_EXPANSION_PATH):
		return {}
	var raw := FileAccess.get_file_as_string(NARRATIVE_EXPANSION_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		_narrative_db_cache = parsed as Dictionary
	return _narrative_db_cache


static func load_battle_dialogue_db(force_reload: bool = false) -> Dictionary:
	if not force_reload and not _battle_dlg_db_cache.is_empty():
		return _battle_dlg_db_cache
	if not FileAccess.file_exists(BATTLE_DIALOGUE_PATH):
		return {}
	var raw := FileAccess.get_file_as_string(BATTLE_DIALOGUE_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		_battle_dlg_db_cache = parsed as Dictionary
	return _battle_dlg_db_cache


static func get_all_town_micro_quests() -> Dictionary:
	var db := load_narrative_expansion_db()
	var mqs: Variant = db.get("micro_quests", {})
	return (mqs as Dictionary).duplicate(true) if mqs is Dictionary else {}


static func get_town_micro_quest(zone_id: String) -> Dictionary:
	var key := zone_id.strip_edges().to_lower()
	if key.is_empty():
		return {}
	var mqs := get_all_town_micro_quests()
	if mqs.has(key) and mqs[key] is Dictionary:
		return (mqs[key] as Dictionary).duplicate(true)
	return {}


static func get_era_lore_entry(lore_id: String) -> Dictionary:
	var key := lore_id.strip_edges().to_lower()
	if key.is_empty():
		return {}
	var db := load_narrative_expansion_db()
	var lore_map: Variant = db.get("era_accord_lore", {})
	if lore_map is Dictionary and (lore_map as Dictionary).has(key):
		return ((lore_map as Dictionary)[key] as Dictionary).duplicate(true)
	return {}


static func infer_trainer_archetype(trainer_id: String, display_name: String = "", archetype_hint: String = "") -> String:
	var hint := archetype_hint.strip_edges().to_lower()
	if hint in ["ruin_maniac", "storm_chaser", "reef_diver", "veteran_tamer", "team_talon_grunt"]:
		return hint
	var probe := ("%s %s" % [trainer_id, display_name]).to_lower()
	if probe.contains("talon") or probe.contains("syndicate") or probe.contains("grunt") or probe.contains("siphoner"):
		return "team_talon_grunt"
	if probe.contains("reef") or probe.contains("diver") or probe.contains("coral") or probe.contains("tide") or probe.contains("angler") or probe.contains("swimmer"):
		return "reef_diver"
	if probe.contains("storm") or probe.contains("chaser") or probe.contains("spark") or probe.contains("conduit") or probe.contains("wind") or probe.contains("volt"):
		return "storm_chaser"
	if probe.contains("veteran") or probe.contains("tamer") or probe.contains("ace") or probe.contains("elite") or probe.contains("drake") or probe.contains("apex") or probe.contains("valkyrie"):
		return "veteran_tamer"
	return "ruin_maniac"


static func get_trainer_3stage_dialogue(trainer_id: String, display_name: String = "", archetype_hint: String = "") -> Dictionary:
	var db := load_battle_dialogue_db()
	var tid := trainer_id.strip_edges().to_lower()
	var named_map: Dictionary = db.get("named_trainers", {}) as Dictionary
	var arch_map: Dictionary = db.get("trainer_archetypes", {}) as Dictionary

	var entry: Dictionary = {}
	var arch_id: String = ""
	if not tid.is_empty() and named_map.has(tid) and named_map[tid] is Dictionary:
		entry = named_map[tid] as Dictionary
		arch_id = str(entry.get("archetype", infer_trainer_archetype(tid, display_name, archetype_hint)))
	else:
		arch_id = infer_trainer_archetype(tid, display_name, archetype_hint)
		if arch_map.has(arch_id) and arch_map[arch_id] is Dictionary:
			entry = arch_map[arch_id] as Dictionary

	var pre := PackedStringArray()
	var raw_pre: Variant = entry.get("pre_battle", [])
	if raw_pre is Array:
		for ln in (raw_pre as Array):
			var s := str(ln).strip_edges()
			if not s.is_empty():
				pre.append(s)
	var defeat_line := str(entry.get("in_battle_defeat", "")).strip_edges()
	var post := PackedStringArray()
	var raw_post: Variant = entry.get("post_battle", [])
	if raw_post is Array:
		for ln in (raw_post as Array):
			var s := str(ln).strip_edges()
			if not s.is_empty():
				post.append(s)

	if pre.is_empty():
		pre.append("Our eyes met on the Kindle Isles trail—let's battle!")
	if defeat_line.is_empty():
		defeat_line = "Whoa—what a decisive finish!"
	if post.is_empty():
		post.append("That match sharpened both our teams. Safe travels across the Volcanic Ring!")

	return {
		"trainer_id": tid,
		"archetype": arch_id,
		"speaker": str(entry.get("speaker", display_name if not display_name.is_empty() else "Trainer")),
		"pre_battle": pre,
		"in_battle_defeat": defeat_line,
		"post_battle": post,
	}


static func _format_narrative_template(tmpl: String, tokens: Dictionary) -> String:
	var out := tmpl
	for k in tokens.keys():
		out = out.replace("{%s}" % str(k), str(tokens[k]))
	return out


static func _sorted_type_pair_key(types: Array) -> String:
	if types.size() < 2:
		return ""
	var t0 := str(types[0]).strip_edges().to_lower()
	var t1 := str(types[1]).strip_edges().to_lower()
	if t0.is_empty() or t1.is_empty() or t0 == t1:
		return ""
	return "%s+%s" % ([t0, t1] if t0 < t1 else [t1, t0])


static func build_fusion_reaction_lines(persona: String, follower_info: Dictionary, town_label: String = "Kindle Isles") -> PackedStringArray:
	var db := load_narrative_expansion_db()
	var fr: Dictionary = db.get("fusion_reactions", {}) as Dictionary
	var personas: Dictionary = fr.get("personas", {}) as Dictionary
	var combos: Dictionary = fr.get("double_fusion_combos", {}) as Dictionary

	var p_key := persona.strip_edges().to_lower()
	if not personas.has(p_key):
		p_key = "general"
	var p_entry: Dictionary = personas.get(p_key, {}) as Dictionary

	var is_fused: bool = bool(follower_info.get("is_fused", false))
	var is_triple: bool = bool(follower_info.get("is_triple_fused", false))
	var raw_types: Array = follower_info.get("types", []) as Array
	var type_labels: PackedStringArray = PackedStringArray()
	for t in raw_types:
		var ts := str(t).strip_edges().capitalize()
		if not ts.is_empty() and not type_labels.has(ts):
			type_labels.append(ts)
	var types_str := "/".join(type_labels) if not type_labels.is_empty() else str(follower_info.get("type", "Mesozoic")).capitalize()

	var tokens: Dictionary = {
		"name": str(follower_info.get("name", "partner")),
		"head": str(follower_info.get("head_name", follower_info.get("name", "Head"))).capitalize(),
		"body": str(follower_info.get("body_name", "Body")).capitalize(),
		"third": str(follower_info.get("third_name", "Core")).capitalize(),
		"types": types_str,
		"town": town_label if not town_label.strip_edges().is_empty() else "Kindle Isles",
	}

	var out := PackedStringArray()
	var chosen: Array = []

	if is_triple:
		chosen = p_entry.get("triple", (personas.get("general", {}) as Dictionary).get("triple", [])) as Array
	elif is_fused:
		var pair_key := _sorted_type_pair_key(raw_types)
		var combo_match: Array = []
		if not pair_key.is_empty():
			if combos.has(pair_key):
				combo_match = combos[pair_key] as Array
			else:
				var parts := pair_key.split("+")
				if parts.size() == 2:
					var rev := "%s+%s" % [parts[1], parts[0]]
					if combos.has(rev):
						combo_match = combos[rev] as Array
		var persona_dbl: Array = p_entry.get("double", (personas.get("general", {}) as Dictionary).get("double", [])) as Array
		if not combo_match.is_empty() and p_key in ["general", "splicer_researcher"]:
			# Pair the persona opener with the witty elemental-combo punchline!
			if not persona_dbl.is_empty():
				chosen = [persona_dbl[0], combo_match[0]]
			else:
				chosen = combo_match
		elif not combo_match.is_empty():
			chosen = combo_match
		else:
			chosen = persona_dbl
	else:
		chosen = p_entry.get("non_fused", []) as Array

	for raw_ln in chosen:
		var fmt := _format_narrative_template(str(raw_ln), tokens).strip_edges()
		if not fmt.is_empty():
			out.append(fmt)
	return out


static func build_follower_interaction(
	follower_info: Dictionary,
	zone_id: String,
	weather_id: String = "clear",
	is_dusk_night: bool = false,
	near_campfire: bool = false
) -> Dictionary:
	var db := load_narrative_expansion_db()
	var fi: Dictionary = db.get("follower_interactions", {}) as Dictionary

	var nm := str(follower_info.get("name", "Partner"))
	var hp := int(follower_info.get("hp", 20))
	var max_hp := maxi(1, int(follower_info.get("max_hp", 20)))
	var hp_ratio := float(hp) / float(max_hp)
	var status := str(follower_info.get("status", "")).strip_edges().to_lower()
	var is_shiny := bool(follower_info.get("is_shiny", false))
	var is_fused := bool(follower_info.get("is_fused", false))
	var is_triple := bool(follower_info.get("is_triple_fused", false))
	var raw_types: Array = follower_info.get("types", []) as Array
	var type_labels: PackedStringArray = PackedStringArray()
	for t in raw_types:
		var ts := str(t).strip_edges().capitalize()
		if not ts.is_empty() and not type_labels.has(ts):
			type_labels.append(ts)
	var types_str := "/".join(type_labels) if not type_labels.is_empty() else str(follower_info.get("type", "Mesozoic")).capitalize()
	var ptype_lo := str(raw_types[0]).strip_edges().to_lower() if not raw_types.is_empty() else ""

	var tokens: Dictionary = {
		"name": nm,
		"head": str(follower_info.get("head_name", nm)).capitalize(),
		"body": str(follower_info.get("body_name", "partner")).capitalize(),
		"third": str(follower_info.get("third_name", "core")).capitalize(),
		"types": types_str,
	}

	var zid := zone_id.strip_edges().to_lower()
	if zid.begins_with("route_rest"):
		zid = "route_rest"
	elif zid == "sparkcrag_city":
		zid = "sparkcrag"
	var w_key := weather_id.strip_edges().to_lower()
	if w_key.contains("rain"):
		w_key = "rain"
	elif w_key.contains("storm") or w_key.contains("thunder"):
		w_key = "storm"
	elif w_key.contains("ash"):
		w_key = "ashfall"
	elif w_key.contains("snow") or w_key.contains("hail") or w_key.contains("blizzard"):
		w_key = "snow"

	var mood := "happy"
	var mood_label := "CHEERFUL"
	var mood_color := Color("#F4A236")
	var pool: Array = []
	var context_tag := "default"

	var w_map: Dictionary = fi.get("weather", {}) as Dictionary
	var b_map: Dictionary = fi.get("biome", {}) as Dictionary
	var e_map: Dictionary = fi.get("element", {}) as Dictionary

	if hp_ratio <= 0.35:
		mood = "tired"
		mood_label = "TIRED"
		mood_color = Color("#E87A5A")
		pool = fi.get("low_hp", []) as Array
		context_tag = "low_hp"
	elif not status.is_empty():
		mood = "uneasy"
		mood_label = status.to_upper()
		mood_color = Color("#C48CE8")
		pool = fi.get("status", []) as Array
		context_tag = "status"
	elif near_campfire:
		mood = "cozy"
		mood_label = "COZY"
		mood_color = Color("#FF9E38")
		pool = fi.get("campfire_near", []) as Array
		context_tag = "campfire"
	elif w_key != "" and w_key != "clear" and w_map.has(w_key):
		mood = "curious"
		mood_label = w_key.to_upper()
		mood_color = Color("#6EC8F5")
		pool = w_map[w_key] as Array
		context_tag = "weather:" + w_key
	elif b_map.has(zid):
		mood = "excited"
		mood_label = "EXPLORING"
		mood_color = Color("#7EE081")
		pool = b_map[zid] as Array
		context_tag = "biome:" + zid
	elif is_triple:
		mood = "resonant"
		mood_label = "TRI-CORE"
		mood_color = Color("#FFD95E")
		pool = fi.get("fusion_triple", []) as Array
		context_tag = "fusion_triple"
	elif is_fused:
		mood = "bonded"
		mood_label = "FUSED BOND"
		mood_color = Color("#F4A236")
		pool = fi.get("fusion_double", []) as Array
		context_tag = "fusion_double"
	elif is_dusk_night and w_map.has("dusk_night"):
		mood = "calm"
		mood_label = "TWILIGHT"
		mood_color = Color("#9AB6FF")
		pool = w_map["dusk_night"] as Array
		context_tag = "weather:dusk_night"
	elif is_shiny:
		mood = "proud"
		mood_label = "RADIANT"
		mood_color = Color("#FFE678")
		pool = fi.get("shiny", []) as Array
		context_tag = "shiny"
	elif not ptype_lo.is_empty() and e_map.has(ptype_lo):
		mood = "energetic"
		mood_label = ptype_lo.to_upper()
		mood_color = Color("#F4A236")
		pool = e_map[ptype_lo] as Array
		context_tag = "element:" + ptype_lo

	if pool.is_empty():
		pool = fi.get("default", ["{name} beams up at you happily!"]) as Array

	var idx: int = absi((nm + zid + w_key + str(Time.get_ticks_msec() / 4000)).hash()) % maxi(1, pool.size())
	var main_line := _format_narrative_template(str(pool[idx]), tokens)

	var lines := PackedStringArray([main_line])
	# If the follower is fused AND we picked a biome/weather/campfire line, add a brief second fusion harmony beat!
	if (is_fused or is_triple) and not context_tag.begins_with("fusion") and hp_ratio > 0.35:
		var f_pool: Array = (fi.get("fusion_triple", []) if is_triple else fi.get("fusion_double", [])) as Array
		if not f_pool.is_empty():
			lines.append(_format_narrative_template(str(f_pool[0]), tokens))
			mood_label = "TRI-CORE" if is_triple else "FUSED BOND"

	return {
		"species_id": str(follower_info.get("species_id", "")),
		"name": nm,
		"mood": mood,
		"mood_label": mood_label,
		"mood_color": mood_color,
		"context_tag": context_tag,
		"zone_id": zid,
		"weather_id": w_key,
		"is_fused": is_fused,
		"is_triple_fused": is_triple,
		"lines": lines,
		"text": main_line,
	}

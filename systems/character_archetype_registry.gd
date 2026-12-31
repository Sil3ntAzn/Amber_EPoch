class_name CharacterArchetypeRegistry
extends RefCounted

## Unified Single-Source-of-Truth Registry (res://systems/character_archetype_registry.gd)
## backed by res://data/character_archetypes.json.
## Binds every NPC / trainer archetype_id to:
##   - overworld_sprite_frames (4x4 BW2 HD-2D walk sheet)
##   - dialogue_portraits      (neutral / happy / surprised / angry)
##   - battle_sprite           (trainer battle visual)
##   - voice_blip_pitch        (typewriter tick pitch multiplier)
##   - dialogue_bank_id        (matching dialogue bank)
## Also provides inline [mood=happy|surprised|angry|neutral] tag parsing for dynamic
## mid-conversation portrait expression swaps in DynamicLoreNPC, AmberDialogueBox & OverworldTrainer.

const REGISTRY_PATH: String = "res://data/character_archetypes.json"
const VALID_MOODS: Array[String] = ["neutral", "happy", "surprised", "angry"]

static var _db_cache: Dictionary = {}
static var _alias_map: Dictionary = {}
static var _portrait_tex_cache: Dictionary = {}
static var _mood_regex: RegEx = null


static func ensure_loaded(force_reload: bool = false) -> Dictionary:
	if not force_reload and not _db_cache.is_empty():
		return _db_cache
	_db_cache.clear()
	_alias_map.clear()
	if not FileAccess.file_exists(REGISTRY_PATH):
		return {}
	var raw := FileAccess.get_file_as_string(REGISTRY_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return {}
	_db_cache = parsed as Dictionary
	var archs: Dictionary = _db_cache.get("archetypes", {}) as Dictionary
	for raw_id in archs.keys():
		var aid := str(raw_id).strip_edges().to_lower()
		_alias_map[aid] = aid
		var entry: Dictionary = archs[raw_id] as Dictionary
		var aliases: Variant = entry.get("aliases", [])
		if aliases is Array:
			for a in (aliases as Array):
				var ak := str(a).strip_edges().to_lower()
				if not ak.is_empty():
					_alias_map[ak] = aid
	return _db_cache


static func get_all_archetype_ids() -> Array[String]:
	ensure_loaded()
	var out: Array[String] = []
	var archs: Dictionary = _db_cache.get("archetypes", {}) as Dictionary
	for k in archs.keys():
		out.append(str(k).strip_edges().to_lower())
	return out


static func get_archetype(archetype_id: String) -> Dictionary:
	ensure_loaded()
	var archs: Dictionary = _db_cache.get("archetypes", {}) as Dictionary
	var key := resolve_archetype_id(archetype_id)
	if archs.has(key) and archs[key] is Dictionary:
		return (archs[key] as Dictionary).duplicate(true)
	return {}


# Cast IDs continue to identify existing portraits, voice profiles and saves.
const CAST_LOOKUP := {
	"rory": "vex", "rival rory": "rival vex", "champion rory": "champion vex",
	"professor arthur von valencius": "professor von valencius",
	"dr. florence march": "director vespera", "dr. march": "director vespera", "march": "vespera",
	"chief engineer briggs": "director kael", "chief engineer wallace briggs": "director kael", "briggs": "kael",
	"engineer watts": "admin voss", "engineer reggie watts": "admin voss", "watts": "voss",
	"excavator dot": "admin petra", "dot": "petra",
	"dr. bonnie webb": "admin sera", "dr. webb": "admin sera", "webb": "sera",
	"foreman angus": "admin korr", "angus": "korr",
	"grand warden ernest": "grand warden aurelius", "ernest": "aurelius",
	"prof. buckland": "prof. ginkgo", "professor buckland": "professor ginkgo", "buckland": "ginkgo",
	"warden monty": "warden taro", "warden winnie": "warden mirei",
	"warden hector": "warden garrick", "warden agatha": "warden soren",
	"warden marina": "warden yara", "warden ingrid": "warden cael",
	"warden basil": "warden orin", "warden ramona": "warden draka",
	"archivist basil": "archivist orin", "councilor magnus booker": "councilor kaelen",
	"councilor pearl okafor": "councilor lyra", "councilor dolores": "councilor petra",
	"councilor hugo bellamy": "councilor vance", "society grunt": "syndicate grunt",
}


static func cast_key(label: String) -> String:
	var key := label.strip_edges().to_lower()
	return str(CAST_LOOKUP.get(key, key))


static func resolve_archetype_id(hint_or_id: String, persona_hint: String = "", name_hint: String = "") -> String:
	ensure_loaded()
	var archs: Dictionary = _db_cache.get("archetypes", {}) as Dictionary
	if archs.is_empty():
		return ""

	# 1. Exact ID / exact alias match on hint_or_id
	var k := cast_key(hint_or_id)
	if not k.is_empty() and _alias_map.has(k):
		return str(_alias_map[k])

	# 2. Persona-driven exact mapping (Infinite Fusion / Lore Keepers)
	var p := persona_hint.strip_edges().to_lower()
	match p:
		"splicer_researcher":
			if archs.has("splicer_geek"):
				return "splicer_geek"
		"curious_kid":
			if archs.has("youngster"):
				return "youngster"
		"skeptical_elder", "lore_keeper":
			if archs.has("campfire_lorekeeper"):
				return "campfire_lorekeeper"

	# 3. Keyword heuristic across combined hint + speaker name (never returns unknown!)
	var probe := ("%s %s %s" % [k, persona_hint, cast_key(name_hint)]).strip_edges().to_lower()
	if probe.is_empty():
		return "paleo_tech_guy" if archs.has("paleo_tech_guy") else str(archs.keys()[0])

	if probe.contains("vespera") or probe.contains("obsidian stranger") or probe.contains("stranger_obsidian"):
		return "director_vespera"
	if probe.contains("korr"):
		return "admin_korr"
	if probe.contains("sera"):
		return "admin_sera"
	if probe.contains("aurelius") or probe.contains("grand warden"):
		return "grand_warden_aurelius"
	if probe.contains("taro"):
		return "warden_taro"
	if probe.contains("prof") or probe.contains("valenc") or probe.contains("ginkgo"):
		return "professor"
	if probe.contains("vex") or probe.contains("rival"):
		return "rival_vex"
	if probe.contains("master_cog") or probe.contains("master cog") or probe.contains("wheelwright") or probe.contains("wheelworks"):
		return "master_cog"
	if probe.contains("mom") or probe.contains("guardian"):
		return "mom"
	if probe.contains("nurse") or probe.contains("medbay_nurse") or probe.contains("healer"):
		return "nurse"
	if probe.contains("nursery") or probe.contains("vera"):
		return "nursery_caretaker"
	if probe.contains("mart_clerk") or probe.contains("shop_clerk") or probe.contains("tech_mart"):
		return "mart_clerk"
	if probe.contains("guild_clerk") or probe.contains("skyrail clerk"):
		return "guild_clerk"
	if probe.contains("kenji") or probe.contains("dojo_master") or probe.contains("sensei"):
		return "dojo_master"
	if probe.contains("tea_master") or probe.contains("tea_host") or probe.contains("bathkeeper"):
		return "tea_master"
	if probe.contains("kurtis") or probe.contains("artisan") or probe.contains("baker") or probe.contains("bramble") or probe.contains("craftsman"):
		return "apricorn_artisan"
	if probe.contains("botanist") or probe.contains("herbalist") or probe.contains("gardener") or probe.contains("tala"):
		return "villager_botanist"
	if probe.contains("arcade") or probe.contains("concierge"):
		return "arcade_host"
	if probe.contains("curator") or probe.contains("appraiser") or probe.contains("name_rater"):
		return "relic_appraiser"
	if probe.contains("kaia") or probe.contains("lass") or probe.contains("shopper") or probe.contains("clara"):
		return "villager_lass"
	if probe.contains("halka") or probe.contains("elder_f") or probe.contains("grandma"):
		return "villager_elder_f"
	if probe.contains("orla") or probe.contains("selva") or probe.contains("oracle") or probe.contains("sanctum"):
		return "lys"
	if probe.contains("aurora") or probe.contains("cartographer") or probe.contains("herald"):
		return "aurora"
	if probe.contains("marla") or probe.contains("receptionist") or probe.contains("tactician"):
		return "marla"
	if probe.contains("flint") or probe.contains("sparring") or probe.contains("forge"):
		return "flint"
	if probe.contains("rowan") or probe.contains("vance") or probe.contains("selene"):
		return "rowan"
	if probe.contains("odessa") or probe.contains("mireia") or probe.contains("rhea"):
		return "odessa"
	if probe.contains("talon") or probe.contains("grunt") or probe.contains("syndicate") or probe.contains("siphoner"):
		return "team_talon_grunt"
	if probe.contains("splicer") or probe.contains("crucible") or probe.contains("coralie") or probe.contains("kiki") or probe.contains("vane") or probe.contains("mylo"):
		return "splicer_geek"
	if probe.contains("lab_assistant_f") or probe.contains("biologist") or probe.contains("liora"):
		return "lab_assistant_f"
	if probe.contains("lab_assistant_m") or probe.contains("scientist") or probe.contains("soren"):
		return "lab_assistant_m"
	if probe.contains("amberbox") or probe.contains("paleo_tech") or probe.contains("paleo-tech") or probe.contains("tinker") or probe.contains("engineer") or probe.contains("envoy"):
		return "paleo_tech_guy"
	if probe.contains("trial_guide") or probe.contains("trial guide") or probe.contains("arena scout") or probe.contains("guide"):
		return "trial_guide"
	if probe.contains("youngster") or probe.contains("kid") or probe.contains("milo") or probe.contains("pip") or probe.contains("toby") or probe.contains("jun") or probe.contains("sprout"):
		return "youngster"
	if probe.contains("ruin") or probe.contains("maniac") or probe.contains("digger") or probe.contains("fossil") or probe.contains("hiker") or probe.contains("climber") or probe.contains("smith") or probe.contains("kian") or probe.contains("cole"):
		return "ruin_maniac"
	if probe.contains("reef") or probe.contains("diver") or probe.contains("swimmer") or probe.contains("angler") or probe.contains("dock") or probe.contains("tide") or probe.contains("coral") or probe.contains("mara"):
		return "reef_diver"
	if probe.contains("lore") or probe.contains("chronicler") or probe.contains("sage") or probe.contains("elder") or probe.contains("archivist") or probe.contains("keeper") or probe.contains("captain pike") or probe.contains("oakhart") or probe.contains("marlo") or probe.contains("toren") or probe.contains("dren"):
		return "campfire_lorekeeper"
	if probe.contains("scout_male") or probe.contains("courier") or probe.contains("voyager"):
		return "field_scout"
	if probe.contains("storm") or probe.contains("chaser") or probe.contains("mira") or probe.contains("corvus") or probe.contains("bram"):
		return "storm_chaser"
	if probe.contains("veteran") or probe.contains("tamer") or probe.contains("duelist") or probe.contains("elite") or probe.contains("valkyrie") or probe.contains("nova") or probe.contains("darius") or probe.contains("ranger") or probe.contains("ace"):
		return "veteran_tamer"
	if probe.contains("scholar") or probe.contains("wren") or probe.contains("maya"):
		return "aurora"

	return "paleo_tech_guy"


static func get_overworld_sheet_path(hint_or_id: String, persona_hint: String = "", name_hint: String = "") -> String:
	var aid := resolve_archetype_id(hint_or_id, persona_hint, name_hint)
	var arch := get_archetype(aid)
	return str(arch.get("overworld_sprite_frames", ""))


static func get_portrait_path(hint_or_id: String, mood: String = "neutral", persona_hint: String = "", name_hint: String = "") -> String:
	var aid := resolve_archetype_id(hint_or_id, persona_hint, name_hint)
	var arch := get_archetype(aid)
	var pmap: Dictionary = arch.get("dialogue_portraits", {}) as Dictionary
	var m := mood.strip_edges().to_lower()
	if not VALID_MOODS.has(m):
		m = "neutral"
	var p := str(pmap.get(m, "")).strip_edges()
	if p.is_empty():
		p = str(pmap.get("neutral", "")).strip_edges()
	return p


static func load_portrait(hint_or_id: String, mood: String = "neutral", persona_hint: String = "", name_hint: String = "") -> Texture2D:
	var path := get_portrait_path(hint_or_id, mood, persona_hint, name_hint)
	if path.is_empty():
		return null
	if _portrait_tex_cache.has(path):
		return _portrait_tex_cache[path] as Texture2D
	if ResourceLoader.exists(path):
		var tex := ResourceLoader.load(path) as Texture2D
		if tex != null:
			_portrait_tex_cache[path] = tex
			return tex
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			var itex := ImageTexture.create_from_image(img)
			_portrait_tex_cache[path] = itex
			return itex
	return null


static func get_battle_sprite_path(hint_or_id: String, persona_hint: String = "", name_hint: String = "") -> String:
	var aid := resolve_archetype_id(hint_or_id, persona_hint, name_hint)
	var arch := get_archetype(aid)
	return str(arch.get("battle_sprite", ""))


static func get_voice_blip_pitch(hint_or_id: String, persona_hint: String = "", name_hint: String = "") -> float:
	var aid := resolve_archetype_id(hint_or_id, persona_hint, name_hint)
	var arch := get_archetype(aid)
	return clampf(float(arch.get("voice_blip_pitch", 1.0)), 0.70, 1.40)


static func get_dialogue_bank_id(hint_or_id: String, persona_hint: String = "", name_hint: String = "") -> String:
	var aid := resolve_archetype_id(hint_or_id, persona_hint, name_hint)
	var arch := get_archetype(aid)
	return str(arch.get("dialogue_bank_id", aid))


static func parse_mood_tags(raw_line: String) -> Dictionary:
	## Parses inline [mood=happy|surprised|angry|neutral] tags from dialogue strings.
	## Returns clean_text (tags stripped), initial_mood, and ordered mood_cues [{char_index, mood}]
	## so DialogueBox can dynamically swap portrait expressions mid-sentence during typewriter reveal!
	if _mood_regex == null:
		_mood_regex = RegEx.new()
		_mood_regex.compile("\\[mood=([a-zA-Z_]+)\\]")

	var clean := ""
	var cues: Array[Dictionary] = []
	var last_end: int = 0
	var matches := _mood_regex.search_all(raw_line)
	for m in matches:
		var m_start: int = m.get_start()
		var m_end: int = m.get_end()
		clean += raw_line.substr(last_end, m_start - last_end)
		var mood_val := m.get_string(1).strip_edges().to_lower()
		if not VALID_MOODS.has(mood_val):
			mood_val = "neutral"
		cues.append({
			"char_index": clean.length(),
			"mood": mood_val,
		})
		last_end = m_end
	clean += raw_line.substr(last_end)
	# Trim a single accidental leading space right after a leading tag
	var trimmed_lead := 0
	while trimmed_lead < clean.length() and clean[trimmed_lead] == " " and raw_line.begins_with("[mood="):
		trimmed_lead += 1
	if trimmed_lead > 0:
		clean = clean.substr(trimmed_lead)
		for c in cues:
			c["char_index"] = maxi(0, int(c["char_index"]) - trimmed_lead)

	var initial_mood := "neutral"
	for c in cues:
		if int(c["char_index"]) == 0:
			initial_mood = str(c["mood"])

	return {
		"clean_text": clean,
		"initial_mood": initial_mood,
		"mood_cues": cues,
	}


static func get_mood_for_char_count(parsed: Dictionary, visible_chars: int) -> String:
	var mood := str(parsed.get("initial_mood", "neutral"))
	var cues: Array = parsed.get("mood_cues", []) as Array
	for raw_c in cues:
		if raw_c is Dictionary:
			var ci := int((raw_c as Dictionary).get("char_index", 0))
			if visible_chars < 0 or visible_chars >= ci:
				mood = str((raw_c as Dictionary).get("mood", mood))
	return mood

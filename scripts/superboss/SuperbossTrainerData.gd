class_name SuperbossTrainerData
extends Resource

## Superboss Trainer Narrative, Cadence, Roster & Official Theme Resource
## (res://scripts/superboss/SuperbossTrainerData.gd)
##
## Strictly classic RPG typewriter text + character-specific dialogue bleeps
## (zero voice acting). Loads canonical 7-trainer data from
## res://data/superboss_dialogues.json and supports 1-to-1 drop-in .ogg themes
## in res://assets/audio/superboss/bgm/ with automatic AudioManager fallbacks.

const DIALOGUES_JSON_PATH: String = "res://data/superboss_dialogues.json"
const SUPERBOSS_BGM_DIR: String = "res://assets/audio/superboss/bgm/"
const DEFAULT_TEXT_SPEED_CPS: float = 42.0
const CANONICAL_TRAINER_KEYS: PackedStringArray = [
	"red",
	"cynthia",
	"ash",
	"steven",
	"n",
	"blue",
	"lance",
]

@export var trainer_key: String = ""
@export var trainer_id: String = ""
@export var display_name: String = ""
@export var title_tag: String = "CHAMPION"
@export var location_id: String = ""
@export var location_name: String = ""
@export var portrait_path: String = ""
@export var overworld_sprite_path: String = ""
@export var arena_environment_id: String = "basalt_stadium"
@export var ace_species_id: String = ""

## Dialogue arrays & mid-battle Ace Toast (classic RPG typewriter text — NO voice acting)
@export var dialogue_encounter: Array[String] = []
@export var dialogue_ace_toast: String = ""
@export var dialogue_defeat: Array[String] = []
@export var dialogue_rematch: Array[String] = []
@export var dialogue_decline: Array[String] = []

## Typewriter cadence & dialogue bleep synthesis
@export var text_speed_cps: float = DEFAULT_TEXT_SPEED_CPS
@export var bleep_pitch_scale: float = 1.0
@export var bleep_sfx_id: String = "dialogue_blip"

## Special dramatic encounter triggers
@export var is_ambush_on_enter: bool = false
@export var mute_bgm_to_wind_on_interact: bool = false
@export var wind_ambient_cue: String = "amb_mountain_wind"
@export var choice_accept_label: String = "Accept Challenge"
@export var choice_decline_label: String = "Back away slowly..."

## Official .ogg BGM file paths (res://assets/audio/superboss/bgm/) + clean AudioManager fallbacks
@export var encounter_bgm_path: String = ""
@export var battle_bgm_path: String = ""
@export var fallback_encounter_bgm: String = "bgm_trainer_eyes_meet"
@export var fallback_battle_bgm: String = "battle_champion"

## Superboss First-Clear & Daily Rematch Reward Fields
@export var first_clear_relic_id: String = ""
@export var first_clear_currency: int = 18000
@export var first_clear_bonus_items: Dictionary = {}
@export var outpost_unlock_id: String = ""
@export var trophy_plaque_id: String = ""
@export var rematch_currency: int = 7000
@export var rematch_bonus_items: Dictionary = {}

## Validated 6-creature champion team
@export var team: Array[Dictionary] = []

static var _json_cache: Dictionary = {}


static func clear_cache() -> void:
	_json_cache.clear()


static func _load_json_bank() -> Dictionary:
	if not _json_cache.is_empty():
		return _json_cache
	if not FileAccess.file_exists(DIALOGUES_JSON_PATH):
		return {}
	var raw := FileAccess.get_file_as_string(DIALOGUES_JSON_PATH)
	if raw.strip_edges().is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		_json_cache = parsed as Dictionary
	return _json_cache


static func load_from_json(key_or_id: String) -> SuperbossTrainerData:
	var bank := _load_json_bank()
	var trainers_var: Variant = bank.get("trainers", {})
	if not (trainers_var is Dictionary):
		return null
	var trainers := trainers_var as Dictionary
	var norm := key_or_id.strip_edges().to_lower()
	if norm.begins_with("superboss_"):
		norm = norm.trim_prefix("superboss_")
	if not trainers.has(norm):
		for k in trainers.keys():
			var entry: Variant = trainers[k]
			if entry is Dictionary:
				var tid := str((entry as Dictionary).get("trainer_id", "")).strip_edges().to_lower()
				if tid == key_or_id.strip_edges().to_lower():
					norm = str(k)
					break
	if not trainers.has(norm):
		return null
	var row: Variant = trainers[norm]
	if not (row is Dictionary):
		return null
	return from_dict(norm, row as Dictionary)


static func load_all_from_json() -> Dictionary:
	var out: Dictionary = {}
	var bank := _load_json_bank()
	var trainers_var: Variant = bank.get("trainers", {})
	if not (trainers_var is Dictionary):
		return out
	var trainers := trainers_var as Dictionary
	for k in trainers.keys():
		var row: Variant = trainers[k]
		if row is Dictionary:
			out[str(k)] = from_dict(str(k), row as Dictionary)
	return out


static func from_dict(key: String, row: Dictionary) -> SuperbossTrainerData:
	var data := SuperbossTrainerData.new()
	data.trainer_key = key.strip_edges().to_lower()
	data.trainer_id = str(row.get("trainer_id", "superboss_%s" % data.trainer_key))
	data.display_name = str(row.get("display_name", data.trainer_key.capitalize()))
	data.title_tag = str(row.get("title_tag", "CHAMPION"))
	data.location_id = str(row.get("location_id", ""))
	data.location_name = str(row.get("location_name", ""))
	data.portrait_path = str(row.get("portrait_path", ""))
	data.overworld_sprite_path = str(row.get("overworld_sprite_path", ""))
	data.arena_environment_id = str(row.get("arena_environment_id", "basalt_stadium"))
	data.ace_species_id = str(row.get("ace_species_id", "")).strip_edges().to_lower()

	data.dialogue_encounter = _to_string_array(row.get("dialogue_encounter", []))
	data.dialogue_ace_toast = str(row.get("dialogue_ace_toast", ""))
	data.dialogue_defeat = _to_string_array(row.get("dialogue_defeat", []))
	data.dialogue_rematch = _to_string_array(row.get("dialogue_rematch", []))
	data.dialogue_decline = _to_string_array(row.get("dialogue_decline", []))

	data.text_speed_cps = maxf(6.0, float(row.get("text_speed_cps", DEFAULT_TEXT_SPEED_CPS)))
	data.bleep_pitch_scale = clampf(float(row.get("bleep_pitch_scale", 1.0)), 0.55, 1.65)
	data.bleep_sfx_id = str(row.get("bleep_sfx_id", "dialogue_blip"))

	data.is_ambush_on_enter = bool(row.get("is_ambush_on_enter", false))
	data.mute_bgm_to_wind_on_interact = bool(row.get("mute_bgm_to_wind_on_interact", false))
	data.wind_ambient_cue = str(row.get("wind_ambient_cue", "amb_mountain_wind"))
	data.choice_accept_label = str(row.get("choice_accept_label", "Accept Challenge"))
	data.choice_decline_label = str(row.get("choice_decline_label", "Back away slowly..."))

	data.encounter_bgm_path = str(row.get("encounter_bgm_path", ""))
	data.battle_bgm_path = str(row.get("battle_bgm_path", ""))
	data.fallback_encounter_bgm = str(row.get("fallback_encounter_bgm", "bgm_trainer_eyes_meet"))
	data.fallback_battle_bgm = str(row.get("fallback_battle_bgm", "battle_champion"))

	data.first_clear_relic_id = str(row.get("first_clear_relic_id", "")).strip_edges().to_lower()
	data.first_clear_currency = maxi(0, int(row.get("first_clear_currency", 18000)))
	var fc_bonus: Variant = row.get("first_clear_bonus_items", {})
	data.first_clear_bonus_items = (fc_bonus as Dictionary).duplicate(true) if fc_bonus is Dictionary else {}
	data.outpost_unlock_id = str(row.get("outpost_unlock_id", "")).strip_edges().to_lower()
	data.trophy_plaque_id = str(row.get("trophy_plaque_id", "")).strip_edges().to_lower()
	data.rematch_currency = maxi(0, int(row.get("rematch_currency", 7000)))
	var rm_bonus: Variant = row.get("rematch_bonus_items", {})
	data.rematch_bonus_items = (rm_bonus as Dictionary).duplicate(true) if rm_bonus is Dictionary else {}

	var raw_team: Variant = row.get("team", [])
	var parsed_team: Array[Dictionary] = []
	if raw_team is Array:
		for m in (raw_team as Array):
			if m is Dictionary:
				parsed_team.append((m as Dictionary).duplicate(true))
	data.team = parsed_team
	return data


static func _to_string_array(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if raw is Array:
		for item in (raw as Array):
			out.append(str(item))
	elif raw is PackedStringArray:
		for s in (raw as PackedStringArray):
			out.append(s)
	return out


func get_portrait_texture() -> Texture2D:
	if not portrait_path.is_empty():
		var tex := _load_pixel_tex(portrait_path)
		if tex != null:
			return tex
	# Clean fallback to existing champion portrait
	if ResourceLoader.exists("res://assets/portraits/aurora.png"):
		return ResourceLoader.load("res://assets/portraits/aurora.png") as Texture2D
	return null


func get_overworld_texture() -> Texture2D:
	if not overworld_sprite_path.is_empty():
		var tex := _load_pixel_tex(overworld_sprite_path)
		if tex != null:
			return tex
	if ResourceLoader.exists("res://assets/characters/leader_nerissa.png"):
		return ResourceLoader.load("res://assets/characters/leader_nerissa.png") as Texture2D
	return null


static func _load_pixel_tex(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var loaded := ResourceLoader.load(res_path)
		if loaded is Texture2D:
			return loaded as Texture2D
	var abs_p := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var img := Image.new()
		if img.load(abs_p) == OK:
			return ImageTexture.create_from_image(img)
	return null


# Arena art IDs and habitat IDs use different dictionaries. Use a real
# habitat for the encounter and keep the trainer's own court for the field.
const COURT_HABITATS := {
	"volcanic_caldera": "basalt_caldera",
	"coastal_villa_court": "tidepool_coast",
	"basalt_stadium": "basalt_caldera",
	"obsidian_cavern": "storm_caverns",
	"ancient_ruin": "sunlit_canopy",
	"sky_pillar_summit": "drakeperch_spire",
}


func build_battle_context(return_scene_path: String = "res://scenes/overworld.tscn") -> Dictionary:
	var roster: Array[Dictionary] = []
	for entry in team:
		roster.append(entry.duplicate(true))
	if roster.is_empty():
		roster.append({
			"species_id": ace_species_id if not ace_species_id.is_empty() else "garchomp",
			"level": 78,
		})
	return {
		"mode": "trainer",
		"is_superboss": true,
		"is_champion_battle": true,
		"superboss_key": trainer_key,
		"trainer_id": trainer_id,
		"trainer_name": display_name,
		"trainer_title": title_tag,
		"trainer_portrait_path": portrait_path,
		"dialogue_ace_toast": dialogue_ace_toast,
		"dialogue_defeat": dialogue_defeat.duplicate(),
		"text_speed_cps": text_speed_cps,
		"bleep_pitch_scale": bleep_pitch_scale,
		"bleep_sfx_id": bleep_sfx_id,
		"ace_species_id": ace_species_id,
		"battle_bgm_path": battle_bgm_path,
		"battle_bgm": fallback_battle_bgm if not fallback_battle_bgm.is_empty() else "battle_champion",
		"arena_environment_id": arena_environment_id,
		"habitat_id": COURT_HABITATS.get(arena_environment_id, "obsidian_peak"),
		"field_effect_id": FieldEffectManager.resolve_field_for_habitat(arena_environment_id),
		"party_roster": roster,
		"trainer_roster": roster,
		"return_scene_path": return_scene_path,
		"suppress_battle_tutorial": true,
	}

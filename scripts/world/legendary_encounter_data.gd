class_name LegendaryEncounterData
extends Resource

## Reusable data resource configuring any Static Legendary Encounter & Switch-era Overworld Cinematic
## (res://scripts/world/legendary_encounter_data.gd).
## Supports all 4 physical seal-breaking & camera styles while keeping TEXTURE_FILTER_NEAREST pixel-art
## crispness, zero DOF blur, and matching BattleArena environment/BGM handoff.

enum CinematicStyle {
	APEX_DESCENT,
	MONOLITH_AWAKENING,
	WORLD_SHIFT_PATH,
	RESONANCE_SURGE,
}

@export_group("Legendary Identity")
@export var species_id: String = "groudon"
@export var display_name: String = ""
@export_range(1, 100) var level: int = 78
@export var title_tag: String = "ANCIENT AWAKENING"
@export_multiline var roar_dialogue_line: String = ""

@export_group("Audio & Battle Arena")
@export var cry_sfx: String = ""
@export var encounter_bgm: String = "bgm_battle_legendary_primal"
@export var arena_environment_id: String = "volcanic_cavern"
@export var arena_hazard_preset: String = "caldera_vents"
@export var lighting_preset_id: String = "CAVERN_VOLCANIC"

@export_group("Cinematic Direction & VFX")
@export var cinematic_style: CinematicStyle = CinematicStyle.RESONANCE_SURGE
@export var element_color: Color = Color("#FF6A1A")
@export var secondary_color: Color = Color("#FFD24D")
@export_enum("volcanic_crimson", "abyssal_storm", "glacial_aurora", "sky_tempest", "void_eclipse") var lighting_mood: String = "volcanic_crimson"
@export var starts_sealed: bool = false

@export_group("Progression & Key Gate")
@export var required_key_item: String = ""
@export var encounter_flag: String = "shrine_worldhearth_groudon"
@export var sealed_inscription_title: String = "ANCIENT SHRINE INSCRIPTION"
@export_multiline var sealed_inscription_text: String = ""

@export_group("Shiny Encounter Settings")
## Base shiny roll denominator (authentic Pokemon 1/4096; Shiny Charm grants +2 extra rolls -> 3 rolls total, ~1/1365).
@export_range(1, 8192) var shiny_odds_denominator: int = 4096
## Optional dedicated shiny SpriteFrames or Texture2D used during Stage 1 overworld cutscene.
@export var shiny_sprite_frames: Resource = null
## Optional custom shiny palette-swap Shader fallback when no dedicated shiny PNG exists.
@export var shiny_palette_shader: Shader = null
## Optional dedicated shiny close-up portrait Texture2D used inside Stage 2 carved-bronze dialogue bezel.
@export var shiny_portrait_texture: Texture2D = null
## Debug/QA override to deterministically force a shiny trigger without touching save data.
@export var debug_force_shiny: bool = false


func has_player_shiny_charm() -> bool:
	if GameState == null:
		return false
	if GameState.has_method("has_shiny_charm") and GameState.has_shiny_charm():
		return true
	return int(GameState.bag.get("shiny_charm", 0)) > 0


func get_shiny_roll_count() -> int:
	## Base 1 roll at 1/shiny_odds_denominator; Paleodex Shiny Charm grants +2 extra rolls (3 total).
	return 3 if has_player_shiny_charm() else 1


func roll_encounter_shiny(rng: RandomNumberGenerator = null, force_override: bool = false) -> Dictionary:
	## Soft-reset friendly Legendary shiny roll:
	## - Rayquaza / Quetzalquaza: dedicated exact 50% shiny chance (1/2).
	## - All other Legendaries: authentic 1/4096 base (3/4096 w/ Shiny Charm) + Legendary Pity (1024->2048; 512->1024 w/ Charm).
	var sp_low := species_id.strip_edges().to_lower()
	var is_fifty_pct := GameState != null and GameState.FIFTY_PERCENT_SHINY_LEGENDARIES.has(sp_low)
	var denom := 2 if is_fifty_pct else maxi(1, shiny_odds_denominator)
	var charm := has_player_shiny_charm()
	var rolls := 1 if is_fifty_pct else get_shiny_roll_count()
	if debug_force_shiny or force_override:
		return {
			"is_shiny": true,
			"forced": true,
			"rolls_used": rolls,
			"odds_denominator": denom,
			"has_shiny_charm": charm,
			"winning_roll_index": 1,
		}
	var roller := rng
	if roller == null:
		roller = RandomNumberGenerator.new()
		roller.randomize()
	var is_sh := false
	var win_idx := 0
	var pity_triggered := false
	if is_fifty_pct:
		if roller.randi_range(1, 2) == 1:
			is_sh = true
			win_idx = 1
	elif GameState != null and GameState.has_method("get_legendary_shiny_probability"):
		var prev_pity: int = GameState.get_legendary_shiny_pity_count()
		var prob: float = GameState.get_legendary_shiny_probability(prev_pity, denom, 0)
		if prob >= 1.0:
			is_sh = true
			win_idx = 1
			pity_triggered = true
		elif roller.randf() < prob:
			is_sh = true
			win_idx = 1
		if is_sh:
			GameState.set_legendary_shiny_pity_count(0)
		else:
			GameState.set_legendary_shiny_pity_count(prev_pity + 1)
	else:
		for i in range(rolls):
			if roller.randi_range(1, denom) == 1:
				is_sh = true
				win_idx = i + 1
				break
	return {
		"is_shiny": is_sh,
		"forced": false,
		"pity_triggered": pity_triggered,
		"rolls_used": rolls,
		"odds_denominator": denom,
		"has_shiny_charm": charm,
		"winning_roll_index": win_idx,
	}


func resolve_shiny_cutscene_texture(rearing: bool = false) -> Texture2D:
	## Resolves the TEXTURE_FILTER_NEAREST shiny sprite texture for Stage 1 overworld cutscenes.
	var sp_key := species_id.strip_edges().to_lower()
	if rearing:
		var rear_path := "res://assets/sprites/legendaries/%s_rearing_roar_shiny.png" % sp_key
		if ResourceLoader.exists(rear_path):
			return ResourceLoader.load(rear_path) as Texture2D
	if shiny_sprite_frames is Texture2D:
		return shiny_sprite_frames as Texture2D
	if shiny_sprite_frames is SpriteFrames:
		var sf := shiny_sprite_frames as SpriteFrames
		var anims := sf.get_animation_names()
		if not anims.is_empty():
			var anim_name: StringName = anims[0]
			if sf.has_animation(&"roar") and rearing:
				anim_name = &"roar"
			elif sf.has_animation(&"idle"):
				anim_name = &"idle"
			if sf.get_frame_count(anim_name) > 0:
				return sf.get_frame_texture(anim_name, 0)
	var dedicated := ShinyVisuals.load_dedicated_shiny_texture(sp_key)
	if dedicated != null:
		return dedicated
	return null


func resolve_shiny_portrait_texture() -> Texture2D:
	## Resolves the crisp shiny portrait texture for Stage 2 carved-bronze dialogue bezel.
	if shiny_portrait_texture != null:
		return shiny_portrait_texture
	var sp_key := species_id.strip_edges().to_lower()
	var roar_port := "res://assets/sprites/legendaries/%s_portrait_roar_shiny.png" % sp_key
	if ResourceLoader.exists(roar_port):
		return ResourceLoader.load(roar_port) as Texture2D
	return ShinyVisuals.load_dedicated_shiny_texture(sp_key)


func get_resolved_display_name() -> String:
	if not display_name.strip_edges().is_empty():
		return display_name.strip_edges()
	var sp := species_id.strip_edges().to_lower()
	if GameState != null:
		var meta := GameState.get_species_data(sp)
		var dn := str(meta.get("display_name", "")).strip_edges()
		if not dn.is_empty():
			return dn
	return sp.capitalize()


func get_resolved_title_tag() -> String:
	var raw := title_tag.strip_edges()
	if raw.is_empty():
		raw = "ANCIENT AWAKENING"
	if raw.begins_with("[") and raw.ends_with("]"):
		return raw.to_upper()
	return "[%s]" % raw.to_upper()


func get_resolved_cry_id() -> String:
	var c := cry_sfx.strip_edges().to_lower()
	return c if not c.is_empty() else species_id.strip_edges().to_lower()


func get_resolved_roar_line() -> String:
	if not roar_dialogue_line.strip_edges().is_empty():
		return roar_dialogue_line.strip_edges()
	return "GROOOOAAARRR!! Ancient energy surges as %s awakens before you!" % get_resolved_display_name()


func get_resolved_sealed_inscription() -> String:
	if not sealed_inscription_text.strip_edges().is_empty():
		return sealed_inscription_text.strip_edges()
	var key_name := required_key_item.replace("_", " ").capitalize()
	if GameState != null and GameState.has_method("get_item_display_name") and not required_key_item.is_empty():
		var dn := str(GameState.call("get_item_display_name", required_key_item))
		if not dn.is_empty():
			key_name = dn
	if not key_name.is_empty():
		return "Carved bronze runes pulse faintly across the pedestal: 'Offer the %s to break the primordial seal of %s.'" % [key_name, get_resolved_display_name()]
	return "Carved bronze runes slumber quietly upon the weathered basalt shrine."


func get_resolved_arena_theme() -> String:
	var raw := arena_environment_id.strip_edges().to_lower()
	if LightingManager != null and LightingManager.VALID_ARENA_THEMES.has(raw):
		return raw
	match raw:
		"volcanic", "volcanic_magma_cavern", "caldera":
			return "volcanic_cavern"
		"glacial", "permafrost_chasm", "ice", "sky_pillar_summit", "storm_ruins":
			return "storm_glass_deck"
		"abyssal", "abyssal_sea_cave", "coastal":
			return "waterfront_shoreline"
		"ruins", "astral_rift", "ancient_columned_ruin":
			return "epoch_observatory"
		_:
			return "volcanic_cavern"


func get_cinematic_style_name() -> String:
	match cinematic_style:
		CinematicStyle.APEX_DESCENT:
			return "APEX_DESCENT"
		CinematicStyle.MONOLITH_AWAKENING:
			return "MONOLITH_AWAKENING"
		CinematicStyle.WORLD_SHIFT_PATH:
			return "WORLD_SHIFT_PATH"
		_:
			return "RESONANCE_SURGE"


func build_battle_context(rolled_shiny_override: Variant = null) -> Dictionary:
	var sp_key := species_id.strip_edges().to_lower()
	var disp_name := get_resolved_display_name()
	var is_shiny := false
	var shiny_rolls_used := get_shiny_roll_count()
	var shiny_forced := false
	if rolled_shiny_override is bool:
		is_shiny = bool(rolled_shiny_override)
		shiny_forced = debug_force_shiny
	elif rolled_shiny_override is Dictionary:
		var rdict := rolled_shiny_override as Dictionary
		is_shiny = bool(rdict.get("is_shiny", false))
		shiny_rolls_used = int(rdict.get("rolls_used", shiny_rolls_used))
		shiny_forced = bool(rdict.get("forced", debug_force_shiny))
	else:
		var fresh := roll_encounter_shiny()
		is_shiny = bool(fresh.get("is_shiny", false))
		shiny_rolls_used = int(fresh.get("rolls_used", shiny_rolls_used))
		shiny_forced = bool(fresh.get("forced", false))
	var boss_lv := clampi(level, 1, GameState.MAX_LEVEL if GameState != null else 100)
	var enemy_mon: Dictionary = GameState.create_creature(sp_key, boss_lv) if GameState != null else {
		"species_id": sp_key,
		"display_name": disp_name,
		"level": boss_lv,
	}
	enemy_mon["is_shiny"] = is_shiny
	enemy_mon["is_legendary_boss"] = true

	var clean_hazard := arena_hazard_preset.strip_edges()
	if ArenaEnvironment != null and not ArenaEnvironment.VALID_HAZARD_PRESETS.has(clean_hazard):
		clean_hazard = "tectonic_pulses"

	var resolved_theme := get_resolved_arena_theme()
	return {
		"mode": "wild",
		"is_legendary": true,
		"is_legendary_encounter": true,
		"is_trainer_battle": false,
		"can_catch": true,
		"sanctuary_id": encounter_flag.strip_edges().to_lower(),
		"encounter_flag": encounter_flag.strip_edges().to_lower(),
		"legendary_species_id": sp_key,
		"legendary_display_name": disp_name,
		"legendary_title_tag": get_resolved_title_tag(),
		"boss_level": int(enemy_mon.get("level", boss_lv)),
		"is_shiny": is_shiny,
		"shiny_odds_denominator": maxi(1, shiny_odds_denominator),
		"shiny_rolls_used": shiny_rolls_used,
		"shiny_forced": shiny_forced,
		"arena_environment_id": resolved_theme,
		"arena_theme": resolved_theme,
		"lighting_preset": lighting_preset_id.strip_edges().to_upper(),
		"hazard_preset_id": clean_hazard,
		"arena_hazard_preset": clean_hazard,
		"battle_bgm": encounter_bgm.strip_edges().to_lower(),
		"element_color": element_color,
		"transition_flash_color": Color("#FFD24D") if is_shiny else element_color,
		"cinematic_style": get_cinematic_style_name(),
		"enemy_creature": enemy_mon,
		"unlocks_crucible_legendary_fusion": true,
	}


static func from_shrine_spec(spec: Dictionary) -> Resource:
	var d = new()
	d.species_id = str(spec.get("species_id", "groudon")).strip_edges().to_lower()
	d.display_name = str(spec.get("display_name", d.species_id.capitalize()))
	d.level = int(spec.get("boss_level", 78))
	d.cry_sfx = d.species_id
	d.encounter_bgm = str(spec.get("battle_bgm", "battle_legendary"))
	d.required_key_item = str(spec.get("required_key_item", ""))
	d.encounter_flag = str(spec.get("sanctuary_id", "shrine_" + d.species_id)).strip_edges().to_lower()
	d.arena_hazard_preset = str(spec.get("hazard_preset", "tectonic_pulses"))
	d.roar_dialogue_line = str(spec.get("cry_line", ""))
	d.shiny_odds_denominator = maxi(1, int(spec.get("shiny_odds_denominator", 4096)))
	if ResourceLoader.exists("res://shaders/ShinyPaletteSwap.gdshader"):
		d.shiny_palette_shader = ResourceLoader.load("res://shaders/ShinyPaletteSwap.gdshader") as Shader
	var rear_sh := "res://assets/sprites/legendaries/%s_rearing_roar_shiny.png" % d.species_id
	if ResourceLoader.exists(rear_sh):
		d.shiny_sprite_frames = ResourceLoader.load(rear_sh)
	else:
		var ded_sh := "res://assets/sprites/shiny/%s.png" % d.species_id
		if ResourceLoader.exists(ded_sh):
			d.shiny_sprite_frames = ResourceLoader.load(ded_sh)
	var port_sh := "res://assets/sprites/legendaries/%s_portrait_roar_shiny.png" % d.species_id
	if ResourceLoader.exists(port_sh):
		d.shiny_portrait_texture = ResourceLoader.load(port_sh) as Texture2D

	var biome := str(spec.get("biome_layout", "ancient_columned_ruin")).strip_edges().to_lower()
	match biome:
		"volcanic_magma_cavern":
			d.title_tag = "ANCIENT AWAKENING"
			d.cinematic_style = CinematicStyle.RESONANCE_SURGE
			d.arena_environment_id = "volcanic_cavern"
			d.lighting_preset_id = "CAVERN_VOLCANIC"
			d.element_color = Color("#FF6A1A")
			d.secondary_color = Color("#FFD24D")
			d.lighting_mood = "volcanic_crimson"
			d.starts_sealed = false
		"permafrost_chasm":
			d.title_tag = "GLACIAL SOVEREIGN"
			d.cinematic_style = CinematicStyle.MONOLITH_AWAKENING
			d.arena_environment_id = "storm_glass_deck"
			d.lighting_preset_id = "EVENING_STORM"
			d.element_color = Color("#56E4FF")
			d.secondary_color = Color("#D8FAFF")
			d.lighting_mood = "glacial_aurora"
			d.starts_sealed = true
		"sky_pillar_summit":
			d.title_tag = "SKY APEX"
			d.cinematic_style = CinematicStyle.APEX_DESCENT
			d.arena_environment_id = "storm_glass_deck"
			d.lighting_preset_id = "EVENING_STORM"
			d.element_color = Color("#46F29C")
			d.secondary_color = Color("#FFE26A")
			d.lighting_mood = "sky_tempest"
			d.starts_sealed = true
		"abyssal_sea_cave":
			d.title_tag = "TIDAL SOVEREIGN"
			d.cinematic_style = CinematicStyle.RESONANCE_SURGE
			d.arena_environment_id = "waterfront_shoreline"
			d.lighting_preset_id = "EVENING_STORM"
			d.element_color = Color("#24B8FF")
			d.secondary_color = Color("#74FFF2")
			d.lighting_mood = "abyssal_storm"
			d.starts_sealed = false
		_:
			d.title_tag = "TEMPORAL ANOMALY"
			d.cinematic_style = CinematicStyle.WORLD_SHIFT_PATH
			d.arena_environment_id = "epoch_observatory"
			d.lighting_preset_id = "NIGHT_CITADEL"
			d.element_color = Color("#B870FF")
			d.secondary_color = Color("#F4A236")
			d.lighting_mood = "void_eclipse"
			d.starts_sealed = false
	return d

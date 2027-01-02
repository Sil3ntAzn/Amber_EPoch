extends Node

## Preservation Society Story & Encounter Director Autoload (res://autoload/syndicate_story_director.gd).
##
## Orchestrates the complete Preservation Society villain arc (Chief Engineer Briggs, Excavator Dot,
## Engineer Watts, and Society Grunts) across Acts 1–3, linking the Grand Synchronizer climax in
## WorldhearthCaldera.tscn cleanly into SideStoryManager's `fractured_sky` post-game arc.
##
## Progression Steps (GameState.syndicate_story_step: 0..6):
##   0 -> 1 : Act 1 Galvona Siphon (SparkcragSanctum.tscn, Excavator Dot + Rory -> chains event_johto_beasts)
##   1 -> 2 : Act 2 Geothermal Tap (AshcradleFoundry.tscn, Chief Engineer Briggs hologram + Excavator Dot)
##   2 -> 3 : Act 2 Wind Tap (GeyserwindHall.tscn, Engineer Watts -> chains event_kanto_birds)
##   3 -> 4 : Act 3 Descent Push (WorldhearthDescent.tscn, Engineer Watts + Rory turning point -> opens Caldera)
##   4 -> 5 : Act 3 Caldera Climax Phase 1 & 2 (WorldhearthCaldera.tscn, Chief Engineer Briggs -> Fossil Legendary)
##   5 -> 6 : Act 3 Caldera Climax Phase 3 (2.5s Sky-Breach beam -> rift_capacitor_shattered = true -> fractured_sky)
##
## STRICT GLOBAL STANDARDS:
##  - TEXTURE_FILTER_NEAREST on all portraits, sprites, props, and VFX.
##  - Carved aged-bronze & dark-basalt 9-slice UI (res://assets/ui/paleo_tech/) — ZERO StyleBoxFlat.
##  - Always locks/unlocks OverworldPlayer.set_input_locked() cleanly around every cutscene.

signal syndicate_step_changed(old_step: int, new_step: int)
signal syndicate_battle_prepared(trainer_id: String, battle_context: Dictionary)
signal rift_capacitor_sky_breached
signal postgame_radio_call_triggered(dialogue: Array)
signal _dialogue_advance_requested

const DATA_JSON_PATH := "res://data/obsidian_syndicate.json"
const RIFT_CAPACITOR_SCENE := preload("res://scenes/world/props/RiftCapacitorProp.tscn")
const WORLDHEARTH_CALDERA_SCENE_PATH := "res://scenes/landmarks/WorldhearthCaldera.tscn"

var _data: Dictionary = {}
var _loaded: bool = false
var _is_playing: bool = false

var _dialogue_layer: CanvasLayer = null
var _banner_layer: CanvasLayer = null
var _banner_tween: Tween = null
var _intro_layer: CanvasLayer = null
var _portrait_cache: Dictionary = {}
var _dialogue_waiting_manual: bool = false
var _dialogue_opened_msec: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	reload_data()


func reload_data() -> void:
	_data.clear()
	if FileAccess.file_exists(DATA_JSON_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_JSON_PATH))
		if parsed is Dictionary:
			_data = (parsed as Dictionary).duplicate(true)
	_loaded = true


func get_step() -> int:
	if GameState == null:
		return 0
	return clampi(GameState.syndicate_story_step, 0, 6)


func set_step(target_step: int, auto_save: bool = false) -> int:
	if GameState == null:
		return 0
	var old_s := clampi(GameState.syndicate_story_step, 0, 6)
	var next_s := clampi(maxi(old_s, target_step), 0, 6)
	GameState.syndicate_story_step = next_s
	if next_s != old_s:
		syndicate_step_changed.emit(old_s, next_s)
	if auto_save:
		GameState.save_game()
	return next_s


func is_playing() -> bool:
	return _is_playing


func get_trainer_def(trainer_id: String) -> Dictionary:
	if not _loaded:
		reload_data()
	var trainers: Dictionary = _data.get("trainers", {}) as Dictionary
	var key := trainer_id.strip_edges().to_lower()
	if trainers.has(key) and trainers[key] is Dictionary:
		return (trainers[key] as Dictionary).duplicate(true)
	return {}


func get_all_trainer_ids() -> Array[String]:
	if not _loaded:
		reload_data()
	var out: Array[String] = []
	var trainers: Dictionary = _data.get("trainers", {}) as Dictionary
	for k in trainers.keys():
		out.append(str(k))
	return out


func get_grunt_species_pool(act: int = 1) -> Array[String]:
	if not _loaded:
		reload_data()
	var clamped_act := clampi(act, 1, 3)
	var pools: Dictionary = _data.get("grunt_species_pools", {}) as Dictionary
	var key := "act_%d" % clamped_act
	var out: Array[String] = []
	if pools.has(key) and pools[key] is Array:
		for raw_s in (pools[key] as Array):
			var sid := str(raw_s).strip_edges().to_lower()
			if not sid.is_empty():
				out.append(sid)
	if out.is_empty():
		match clamped_act:
			1:
				out = ["velorix", "zubat", "ekans", "koffing", "houndour", "aron"]
			2:
				out = ["resinmaw", "golbat", "weezing", "houndoom", "lairon", "magneton"]
			_:
				out = ["crobat", "houndoom", "weavile", "aggron", "bisharp", "krookodile"]
	return out


func build_grunt_party(act: int = 1, base_level: int = 12, count: int = 2, seed_tag: String = "") -> Array[Dictionary]:
	## Builds a deterministic (when seed_tag provided) or random signature Society Grunt party
	## strictly drawn from the Act 1-3 villain species pool (ZERO player starters!).
	var pool := get_grunt_species_pool(act)
	var valid: Array[String] = []
	PortedDexLoader.ensure_loaded()
	for sid in pool:
		if not HabitatEncounterTables.is_starter_species(sid) and (GameState == null or GameState.has_species(sid)):
			valid.append(sid)
	if valid.is_empty():
		valid = ["velorix", "trilobug"]
	var rng := RandomNumberGenerator.new()
	if seed_tag.is_empty():
		rng.randomize()
	else:
		rng.seed = hash("syndicate_grunt_%d_%s" % [act, seed_tag])
	var used: Dictionary = {}
	var party: Array[Dictionary] = []
	var n := clampi(count, 1, mini(6, valid.size()))
	for i in range(n):
		var pick := ""
		for _try in range(16):
			var cand := valid[rng.randi() % valid.size()]
			if not used.has(cand):
				pick = cand
				break
		if pick.is_empty():
			pick = valid[i % valid.size()]
		used[pick] = true
		var lv := clampi(base_level + i, 3, GameState.MAX_LEVEL if GameState != null else 100)
		var mon := GameState.create_creature(pick, lv) if GameState != null else { "species_id": pick, "level": lv }
		if GameState != null and (not mon.has("moves") or (mon["moves"] as Array).is_empty()):
			mon["moves"] = GameState.get_default_moves_for_level(pick, lv)
		party.append(mon)
	return party


func get_raid_grunt_def(grunt_id: String) -> Dictionary:
	if not _loaded:
		reload_data()
	var grunts: Dictionary = _data.get("raid_grunts", {}) as Dictionary
	var key := grunt_id.strip_edges().to_lower()
	if grunts.has(key) and grunts[key] is Dictionary:
		return (grunts[key] as Dictionary).duplicate(true)
	return {}


func get_all_raid_grunt_ids() -> Array[String]:
	if not _loaded:
		reload_data()
	var out: Array[String] = []
	var grunts: Dictionary = _data.get("raid_grunts", {}) as Dictionary
	for k in grunts.keys():
		out.append(str(k))
	return out


func get_raid_grunts_for_landmark(landmark_id: String) -> Array[Dictionary]:
	if not _loaded:
		reload_data()
	var lk := landmark_id.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	var grunts: Dictionary = _data.get("raid_grunts", {}) as Dictionary
	for raw_k in grunts.keys():
		var g_v: Variant = grunts[raw_k]
		if g_v is Dictionary and str((g_v as Dictionary).get("landmark_id", "")).strip_edges().to_lower() == lk:
			out.append((g_v as Dictionary).duplicate(true))
	return out


func is_raid_grunt_defeated(grunt_id: String) -> bool:
	var key := grunt_id.strip_edges().to_lower()
	if key.is_empty() or GameState == null:
		return false
	return GameState.is_trainer_defeated(key) or bool(GameState.get_flag("defeated_" + key, false))


func mark_raid_grunt_defeated(grunt_id: String, auto_save: bool = false) -> void:
	var key := grunt_id.strip_edges().to_lower()
	if key.is_empty() or GameState == null:
		return
	GameState.mark_trainer_defeated(key, false)
	GameState.set_flag("defeated_" + key, true, auto_save)


func build_raid_grunt_battle_context(grunt_id: String, return_scene_path: String = "") -> Dictionary:
	var gdef := get_raid_grunt_def(grunt_id)
	if gdef.is_empty():
		return {}
	var key := str(gdef.get("grunt_id", grunt_id)).strip_edges().to_lower()
	var cast_info := get_cast_asset_info("syndicate_grunt")
	var roster: Array[Dictionary] = []
	PortedDexLoader.ensure_loaded()
	for raw_m in (gdef.get("party", []) as Array):
		if not (raw_m is Dictionary):
			continue
		var m := raw_m as Dictionary
		var sp_id := str(m.get("species_id", "velorix")).strip_edges().to_lower()
		var lv := clampi(int(m.get("level", 20)), 1, GameState.MAX_LEVEL if GameState != null else 100)
		var mon := GameState.create_creature(sp_id, lv) if GameState != null else { "species_id": sp_id, "level": lv }
		if m.has("moves") and m["moves"] is Array and not (m["moves"] as Array).is_empty():
			mon["moves"] = (m["moves"] as Array).duplicate()
		roster.append(mon)
	if roster.is_empty():
		roster = build_grunt_party(int(gdef.get("act", 1)), 20, 2, key)
	var bctx := {
		"ok": true,
		"mode": "trainer",
		"is_trainer_battle": true,
		"is_syndicate_encounter": true,
		"is_syndicate_grunt": true,
		"faction": "Preservation Society",
		"trainer_id": key,
		"boss_id": "syndicate_grunt",
		"trainer_character_id": "syndicate_grunt",
		"trainer_name": str(gdef.get("display_name", "Society Grunt")),
		"trainer_rank_title": str(gdef.get("rank_title", "PRESERVATION SOCIETY GRUNT")),
		"trainer_portrait_path": str(cast_info.get("portrait", "")),
		"trainer_sprite_path": str(cast_info.get("trainer_sprite", "")),
		"arena_theme": str(gdef.get("arena_theme", "volcanic_cavern")),
		"arena_hazard_preset": str(gdef.get("arena_hazard_preset", "")),
		"battle_bgm": "battle_syndicate_grunt",
		"prize_currency": int(gdef.get("prize_currency", 1200)),
		"prize_money": int(gdef.get("prize_currency", 1200)),
		"party_roster": roster,
		"flag_on_victory": "defeated_" + key,
		"pre_battle_quotes": [str(gdef.get("pre_battle_line", "For the Preservation Society!"))],
		"trainer_intro_shown": true,
		"in_battle_defeat_line": str(gdef.get("defeat_line", "Tch! Fall back!")),
		"defeat_quotes": [str(gdef.get("defeat_line", "Tch! Fall back!"))],
		"landmark_id": str(gdef.get("landmark_id", "")),
		"return_scene_path": return_scene_path,
		"act": int(gdef.get("act", 1)),
	}
	syndicate_battle_prepared.emit(key, bctx.duplicate(true))
	return bctx


func get_story_beat(beat_id: String) -> Dictionary:
	if not _loaded:
		reload_data()
	var beats: Dictionary = _data.get("story_beats", {}) as Dictionary
	var key := beat_id.strip_edges().to_lower()
	if beats.has(key) and beats[key] is Dictionary:
		return (beats[key] as Dictionary).duplicate(true)
	return {}


func _normalize_speaker_id(raw_speaker: String) -> String:
	var k := CharacterArchetypeRegistry.cast_key(raw_speaker).replace(" ", "_").replace(".", "")
	match k:
		"rival_vex", "vex":
			return "vex"
		"prof_ginkgo", "professor_ginkgo", "ginkgo":
			return "ginkgo"
		"prof_ginkgo_(radio)", "ginkgo_radio":
			return "ginkgo_radio"
		"director_kael", "kael":
			return "director_kael"
		"admin_petra", "petra":
			return "admin_petra"
		"admin_voss", "voss":
			return "admin_voss"
		"warden_taro", "taro":
			return "warden_taro"
		"ashcradle_warden":
			return "ashcradle_warden"
		"fernhollow_warden":
			return "fernhollow_warden"
		"archivist_orin", "orin":
			return "archivist_orin"
		"sun-chronicler_itzel", "sun_chronicler_itzel", "itzel":
			return "sun_chronicler_itzel"
		_:
			return k


func get_cast_asset_info(character_id: String) -> Dictionary:
	if not _loaded:
		reload_data()
	var cast: Dictionary = _data.get("cast_assets", {}) as Dictionary
	var key := _normalize_speaker_id(character_id)
	if cast.has(key) and cast[key] is Dictionary:
		return (cast[key] as Dictionary).duplicate(true)
	return {}


func get_character_portrait(character_id: String) -> Texture2D:
	var key := _normalize_speaker_id(character_id)
	if _portrait_cache.has(key):
		return _portrait_cache[key] as Texture2D
	var info := get_cast_asset_info(key)
	var ppath := str(info.get("portrait", "")).strip_edges()
	if not ppath.is_empty() and ResourceLoader.exists(ppath):
		var tex := ResourceLoader.load(ppath) as Texture2D
		if tex != null:
			_portrait_cache[key] = tex
			return tex
	var fb := BW2CharacterSprite.load_portrait(key)
	if fb != null:
		_portrait_cache[key] = fb
	return fb


# ==============================================================================
# PLAYER INPUT LOCKING (GUARANTEED CLEAN RESTORATION)
# ==============================================================================

func _set_all_players_locked(scene_node: Node, locked: bool) -> void:
	if scene_node != null and is_instance_valid(scene_node):
		if scene_node.has_method("set_input_locked"):
			scene_node.call("set_input_locked", locked)
		elif scene_node.has_method("set_movement_locked"):
			scene_node.call("set_movement_locked", locked)
	if get_tree() != null:
		for p in get_tree().get_nodes_in_group("player"):
			if is_instance_valid(p):
				if p.has_method("set_input_locked"):
					p.call("set_input_locked", locked)
				elif p.has_method("set_movement_locked"):
					p.call("set_movement_locked", locked)


func is_any_player_input_locked(scene_node: Node = null) -> bool:
	if scene_node != null and is_instance_valid(scene_node):
		if scene_node.has_method("is_input_locked") and bool(scene_node.call("is_input_locked")):
			return true
		if "input_locked" in scene_node and bool(scene_node.get("input_locked")):
			return true
	if get_tree() != null:
		for p in get_tree().get_nodes_in_group("player"):
			if is_instance_valid(p):
				if p.has_method("is_input_locked") and bool(p.call("is_input_locked")):
					return true
				if "input_locked" in p and bool(p.get("input_locked")):
					return true
	return false


# ==============================================================================
# BATTLE CONTEXT BUILDERS (LEADERS & ACT 3 FOSSIL LEGENDARY CLIMAX)
# ==============================================================================

func build_syndicate_battle_context(trainer_id: String) -> Dictionary:
	var tdef := get_trainer_def(trainer_id)
	if tdef.is_empty():
		return {}
	var char_id := str(tdef.get("character_id", "admin_petra"))
	var cast_info := get_cast_asset_info(char_id)
	var quotes: Dictionary = tdef.get("quotes", {}) as Dictionary
	var quips: Dictionary = tdef.get("battle_quips", {}) as Dictionary
	var ace_send_out_q := str(quips.get("ace_send_out", "")).strip_edges()
	var ace_low_hp_q := str(quips.get("ace_low_hp", quotes.get("mid_battle_low_hp", ""))).strip_edges()
	var defeat_quip := str(quips.get("defeat", "")).strip_edges()

	var roster: Array[Dictionary] = []
	var diff_lv_offset: int = DifficultyManager.get_warden_level_offset()
	var party_raw: Array = tdef.get("party", []) as Array
	for m_idx in range(party_raw.size()):
		var raw_m: Variant = party_raw[m_idx]
		if not (raw_m is Dictionary):
			continue
		var m := raw_m as Dictionary
		var sp_id := str(m.get("species_id", "ankylith")).strip_edges().to_lower()
		var lv := clampi(int(m.get("level", 25)) + diff_lv_offset, 1, 100)
		var mon := GameState.create_creature(sp_id, lv) if GameState != null else { "species_id": sp_id, "level": lv }
		if m.has("moves") and m["moves"] is Array and not (m["moves"] as Array).is_empty():
			mon["moves"] = (m["moves"] as Array).duplicate()
		if m.has("ability_id"):
			mon["ability"] = str(m["ability_id"])
			mon["ability_id"] = str(m["ability_id"])
		if m.has("held_item"):
			mon["held_item"] = str(m["held_item"])
		if bool(m.get("is_ancient_paradox", false)):
			mon["is_ancient_paradox"] = true
		if bool(m.get("is_primal_awakened", false)):
			mon["is_primal_awakened"] = true
			mon["primal_awakened_on_entry"] = true
		if DifficultyManager.is_hard_mode():
			DifficultyManager.apply_hard_mode_ev_spread(mon, "physical" if m_idx == party_raw.size() - 1 else "balanced")
		roster.append(mon)

	var boss_prize: int = int(tdef.get("prize_currency", 4000))
	var bctx := {
		"ok": true,
		"mode": "trainer",
		"is_trainer_battle": true,
		"is_syndicate_boss": true,
		"faction": "Preservation Society",
		"trainer_id": str(tdef.get("trainer_id", trainer_id)),
		"trainer_character_id": char_id,
		"trainer_name": str(tdef.get("display_name", "Society Leader")),
		"trainer_rank_title": str(tdef.get("rank_title", "PRESERVATION SOCIETY")),
		"trainer_portrait_path": str(cast_info.get("portrait", "")),
		"trainer_sprite_path": str(cast_info.get("trainer_sprite", "")),
		"arena_theme": str(tdef.get("arena_theme", "volcanic_cavern")),
		"arena_hazard_preset": str(tdef.get("arena_hazard_preset", "caldera_vents")),
		"battle_bgm": str(tdef.get("battle_bgm", "battle_syndicate")),
		"prize_currency": boss_prize,
		"prize_money": boss_prize,
		"party_roster": roster,
		"pre_battle_quotes": (quotes.get("pre_battle", []) as Array).duplicate(),
		"pre_battle_dialogue": (tdef.get("pre_battle", []) as Array).duplicate(true),
		"battle_quips": quips.duplicate(true),
		"ace_send_out_quote": ace_send_out_q,
		"mid_battle_low_hp_quote": ace_low_hp_q,
		"dialogue_ace_toast": ace_low_hp_q,
		"defeat_quip": defeat_quip,
		"trainer_intro_shown": true,
		"in_battle_defeat_line": defeat_quip,
		"defeat_quotes": (quotes.get("defeat", []) as Array).duplicate(),
		"post_battle_awakening": (tdef.get("post_battle_awakening", []) as Array).duplicate(true),
		"syndicate_step_from": int(tdef.get("step_from", 0)),
		"syndicate_step_to": int(tdef.get("step_to", 1)),
		"source_scene_path": str(tdef.get("scene_path", "")),
	}
	syndicate_battle_prepared.emit(str(bctx["trainer_id"]), bctx.duplicate(true))
	return bctx


func build_climax_fossil_battle_context() -> Dictionary:
	if not _loaded:
		reload_data()
	var cfg: Dictionary = _data.get("climax_fossil_legendary", {}) as Dictionary
	var sp := str(cfg.get("species_id", "extinction_fossil")).strip_edges().to_lower()
	var lv := int(cfg.get("level", 72))
	var mon := GameState.create_creature(sp, lv) if GameState != null else { "species_id": sp, "level": lv }
	if cfg.has("moves") and cfg["moves"] is Array:
		mon["moves"] = (cfg["moves"] as Array).duplicate()
	mon["is_primal_awakened"] = true
	return {
		"ok": true,
		"mode": "wild",
		"is_legendary": true,
		"is_syndicate_climax_legendary": true,
		"can_catch": true,
		"enemy_species_id": sp,
		"enemy_level": lv,
		"encounter": mon,
		"arena_theme": str(cfg.get("arena_theme", "basalt_caldera")),
		"arena_hazard_preset": str(cfg.get("arena_hazard_preset", "caldera_vents")),
		"battle_bgm": str(cfg.get("battle_bgm", "bgm_battle_legendary_primal")),
		"roar_line": str(cfg.get("roar_line", "")),
		"source_scene_path": WORLDHEARTH_CALDERA_SCENE_PATH,
	}


# ==============================================================================
# CARVED-BRONZE PALEO-TECH DIALOGUE, STORY BANNER & BOSS INTRO UI (0 StyleBoxFlat)
# ==============================================================================

func show_syndicate_dialogue(
	character_id: String,
	body_text: String,
	subtitle_override: String = "",
	pin_open: bool = false,
	portrait_override: String = ""
) -> PanelContainer:
	dismiss_syndicate_dialogue()
	if not is_inside_tree():
		return null

	var cast := get_cast_asset_info(character_id)
	var raw_spk_name := str(cast.get("display_name", character_id.replace("_", " ").to_upper()))
	var spk_name := GameState.format_story_text(raw_spk_name) if GameState != null else raw_spk_name
	var formatted_body := GameState.format_story_text(body_text) if GameState != null else body_text
	var sub_tag := subtitle_override if not subtitle_override.is_empty() else str(cast.get("title_tag", "CHRONICLE"))
	var accent := Color(str(cast.get("accent_color", "#F4A236")))
	var portrait_tex: Texture2D = null
	if not portrait_override.strip_edges().is_empty():
		portrait_tex = get_character_portrait(portrait_override)
	if portrait_tex == null:
		portrait_tex = get_character_portrait(character_id)

	_dialogue_opened_msec = Time.get_ticks_msec()
	_dialogue_layer = CanvasLayer.new()
	_dialogue_layer.name = "SyndicateDialogueLayer"
	_dialogue_layer.layer = 94
	add_child(_dialogue_layer)
	MesozoicUIStyle.register_active_dialogue(_dialogue_layer)

	var fnt := MesozoicUIStyle.get_pixel_font()
	var panel := PanelContainer.new()
	panel.name = "SyndicateDialoguePanel"
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 10.0
	panel.offset_right = -10.0
	panel.offset_top = -62.0
	panel.offset_bottom = -6.0
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 11.0, 8.0, 11.0, 8.0))
	_dialogue_layer.add_child(panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	panel.add_child(hb)

	if portrait_tex != null:
		var bezel := PanelContainer.new()
		bezel.name = "SyndicatePortraitBezel"
		bezel.custom_minimum_size = Vector2(38.0, 38.0)
		bezel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bezel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bezel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_bronze", 4.0, 4.0, 4.0, 4.0))
		hb.add_child(bezel)

		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(30.0, 30.0)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.texture = portrait_tex
		bezel.add_child(tr)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vb.add_theme_constant_override("separation", 3)
	hb.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	vb.add_child(hdr)

	var spark := TextureRect.new()
	spark.texture = MesozoicUIStyle.make_amber_spark4_icon(8)
	spark.modulate = accent
	spark.custom_minimum_size = Vector2(8.0, 8.0)
	spark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr.add_child(spark)

	var spk_lbl := Label.new()
	spk_lbl.name = "SyndicateSpeakerLabel"
	spk_lbl.text = spk_name.to_upper()
	spk_lbl.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	spk_lbl.add_theme_font_size_override("font_size", 7)
	spk_lbl.add_theme_color_override("font_color", Color("#FFE47C"))
	spk_lbl.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	spk_lbl.add_theme_constant_override("shadow_offset_x", 1)
	spk_lbl.add_theme_constant_override("shadow_offset_y", 1)
	hdr.add_child(spk_lbl)

	if not sub_tag.is_empty():
		var tag_pill := PanelContainer.new()
		tag_pill.name = "SyndicateTagPill"
		tag_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tag_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 4.0, 1.0, 4.0, 1.0))
		hdr.add_child(tag_pill)
		var tag_lbl := Label.new()
		tag_lbl.text = sub_tag.to_upper()
		tag_lbl.add_theme_font_override("font", fnt)
		tag_lbl.add_theme_font_size_override("font_size", 4)
		tag_lbl.add_theme_color_override("font_color", accent.lightened(0.25))
		tag_pill.add_child(tag_lbl)

	var body_lbl := Label.new()
	body_lbl.name = "SyndicateDialogueBody"
	body_lbl.text = formatted_body
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.max_lines_visible = 3
	body_lbl.add_theme_font_override("font", fnt)
	body_lbl.add_theme_font_size_override("font_size", 6)
	body_lbl.add_theme_color_override("font_color", Color("#F6F0E2"))
	body_lbl.add_theme_color_override("font_shadow_color", Color("#090A0E"))
	body_lbl.add_theme_constant_override("shadow_offset_x", 1)
	body_lbl.add_theme_constant_override("shadow_offset_y", 1)
	body_lbl.add_theme_constant_override("line_spacing", 2)
	vb.add_child(body_lbl)

	if not pin_open and DisplayServer.get_name().to_lower() != "headless":
		var cont_lbl := Label.new()
		cont_lbl.name = "SyndicateContinuePrompt"
		cont_lbl.text = "[E] NEXT v"
		cont_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cont_lbl.add_theme_font_override("font", fnt)
		cont_lbl.add_theme_font_size_override("font_size", 4)
		cont_lbl.add_theme_color_override("font_color", Color("#FFE47C"))
		vb.add_child(cont_lbl)

	if not pin_open and AudioManager != null:
		AudioManager.play_sfx("dialogue_blip", 0.0, -5.0)
	return panel


func _input(event: InputEvent) -> void:
	if not _dialogue_waiting_manual or not is_instance_valid(_dialogue_layer):
		return
	var ack := false
	if event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_Z]:
			ack = true
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			ack = true
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed and jb.button_index == JOY_BUTTON_A:
			ack = true
	if not ack and (event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact"))):
		ack = true
	var vp := get_viewport()
	if ack:
		if vp != null:
			vp.set_input_as_handled()
		if Time.get_ticks_msec() - _dialogue_opened_msec >= 130:
			_dialogue_waiting_manual = false
			if AudioManager != null:
				AudioManager.play_sfx("ui_confirm", 0.02, -5.0)
			_dialogue_advance_requested.emit()
		return
	# Swallow conflicting gameplay / menu / movement hotkeys while a live cutscene dialogue is awaiting input!
	if event is InputEventKey:
		var blk := event as InputEventKey
		if blk.pressed and blk.keycode in [
			KEY_M, KEY_J, KEY_B, KEY_P, KEY_ESCAPE, KEY_TAB,
			KEY_T, KEY_V, KEY_X, KEY_A, KEY_R, KEY_O, KEY_F, KEY_G,
			KEY_W, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT,
		]:
			if vp != null:
				vp.set_input_as_handled()


func is_dialogue_open() -> bool:
	return _dialogue_waiting_manual or is_instance_valid(_dialogue_layer)


func advance_active_dialogue() -> bool:
	if not _dialogue_waiting_manual:
		return false
	_dialogue_waiting_manual = false
	_dialogue_advance_requested.emit()
	return true


func dismiss_syndicate_dialogue() -> void:
	_dialogue_waiting_manual = false
	if is_instance_valid(_dialogue_layer):
		MesozoicUIStyle.unregister_active_dialogue(_dialogue_layer)
		_dialogue_layer.queue_free()
		_dialogue_layer = null


func show_syndicate_story_banner(
	banner_title: String,
	banner_subtitle: String,
	hold_sec: float = 3.0,
	accent_color: Color = Color("#F4A236")
) -> PanelContainer:
	dismiss_syndicate_story_banner()
	if SideStoryManager != null and SideStoryManager.has_method("dismiss_side_story_banner"):
		SideStoryManager.dismiss_side_story_banner()
	if QuestManager != null and QuestManager.has_method("dismiss_quest_toast"):
		QuestManager.dismiss_quest_toast()
	if MissionManager != null and MissionManager.has_method("dismiss_active_toast"):
		MissionManager.dismiss_active_toast()
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_toast"):
		HUDToastManager.dismiss_toast()
	EpochMedalManager.dismiss_active_toast()
	if not is_inside_tree():
		return null

	_banner_layer = CanvasLayer.new()
	_banner_layer.name = "SyndicateStoryBannerLayer"
	_banner_layer.layer = 93
	add_child(_banner_layer)

	var fnt := MesozoicUIStyle.get_pixel_font()
	var panel := PanelContainer.new()
	panel.name = "SyndicateStoryBanner"
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -168.0
	panel.offset_right = -6.0
	panel.offset_top = 6.0
	panel.offset_bottom = 36.0
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 9.0, 5.0, 9.0, 5.0))
	_banner_layer.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	panel.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 4)
	vb.add_child(hdr)

	var spark := TextureRect.new()
	spark.texture = MesozoicUIStyle.make_amber_spark4_icon(8)
	spark.modulate = accent_color
	spark.custom_minimum_size = Vector2(8.0, 8.0)
	spark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr.add_child(spark)

	var tl := Label.new()
	tl.text = banner_title.to_upper()
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.clip_text = true
	tl.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	tl.add_theme_font_size_override("font_size", 5)
	tl.add_theme_color_override("font_color", Color("#FFE47C"))
	tl.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	tl.add_theme_constant_override("shadow_offset_x", 1)
	tl.add_theme_constant_override("shadow_offset_y", 1)
	hdr.add_child(tl)

	var sub_l := Label.new()
	sub_l.text = banner_subtitle.to_upper()
	sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_l.max_lines_visible = 2
	sub_l.add_theme_font_override("font", fnt)
	sub_l.add_theme_font_size_override("font_size", 4)
	sub_l.add_theme_color_override("font_color", Color("#F0E6CE"))
	vb.add_child(sub_l)

	if hold_sec > 0.0:
		panel.offset_left = 8.0
		panel.offset_right = 170.0
		_banner_tween = create_tween()
		_banner_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_banner_tween.tween_property(panel, "offset_left", -168.0, 0.24)
		_banner_tween.parallel().tween_property(panel, "offset_right", -6.0, 0.24)
		_banner_tween.tween_interval(hold_sec)
		_banner_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_banner_tween.tween_property(panel, "modulate:a", 0.0, 0.25)
		_banner_tween.tween_callback(dismiss_syndicate_story_banner)
	return panel


func dismiss_syndicate_story_banner() -> void:
	if is_instance_valid(_banner_tween):
		_banner_tween.kill()
		_banner_tween = null
	if is_instance_valid(_banner_layer):
		_banner_layer.queue_free()
		_banner_layer = null


func show_boss_intro_plaque(trainer_id: String, hold_sec: float = 1.1) -> PanelContainer:
	dismiss_boss_intro_plaque()
	if not is_inside_tree():
		return null
	var tdef := get_trainer_def(trainer_id)
	if tdef.is_empty():
		return null
	var cid := str(tdef.get("character_id", "director_kael"))
	var cast := get_cast_asset_info(cid)
	var accent := Color(str(cast.get("accent_color", "#E63946")))
	var ptex := get_character_portrait(cid)

	_intro_layer = CanvasLayer.new()
	_intro_layer.name = "SyndicateBossIntroLayer"
	_intro_layer.layer = 96
	add_child(_intro_layer)

	var panel := PanelContainer.new()
	panel.name = "SyndicateBossIntroPlaque"
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -124.0
	panel.offset_right = 124.0
	panel.offset_top = -34.0
	panel.offset_bottom = 34.0
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 12.0, 8.0, 12.0, 8.0))
	_intro_layer.add_child(panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	panel.add_child(hb)

	if ptex != null:
		var bz := PanelContainer.new()
		bz.custom_minimum_size = Vector2(44.0, 44.0)
		bz.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bz.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bz.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_amber", 4.0, 4.0, 4.0, 4.0))
		hb.add_child(bz)
		var tr := TextureRect.new()
		tr.texture = ptex
		tr.custom_minimum_size = Vector2(36.0, 36.0)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bz.add_child(tr)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vb.add_theme_constant_override("separation", 3)
	hb.add_child(vb)

	var r_lbl := Label.new()
	r_lbl.text = str(tdef.get("rank_title", "PRESERVATION SOCIETY")).to_upper()
	r_lbl.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	r_lbl.add_theme_font_size_override("font_size", 7)
	r_lbl.add_theme_color_override("font_color", Color("#FFE87C"))
	r_lbl.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	r_lbl.add_theme_constant_override("shadow_offset_x", 1)
	r_lbl.add_theme_constant_override("shadow_offset_y", 1)
	vb.add_child(r_lbl)

	var s_lbl := Label.new()
	s_lbl.text = "SQUAD: %s" % str(tdef.get("squad_theme", "OBSIDIAN ELITE")).to_upper()
	s_lbl.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
	s_lbl.add_theme_font_size_override("font_size", 5)
	s_lbl.add_theme_color_override("font_color", accent.lightened(0.28))
	vb.add_child(s_lbl)

	if hold_sec > 0.0:
		var tw := create_tween()
		tw.tween_interval(hold_sec)
		tw.tween_property(panel, "modulate:a", 0.0, 0.22)
		tw.tween_callback(dismiss_boss_intro_plaque)
	return panel


func dismiss_boss_intro_plaque() -> void:
	if is_instance_valid(_intro_layer):
		_intro_layer.queue_free()
		_intro_layer = null


func _play_dialogue_lines(lines: Array, line_hold_sec: float = 0.08, pin_last: bool = false, force_auto_advance: bool = false) -> void:
	var is_live_manual := (not force_auto_advance) and (DisplayServer.get_name().to_lower() != "headless")
	for i in range(lines.size()):
		var entry: Variant = lines[i]
		if not (entry is Dictionary):
			continue
		var d := entry as Dictionary
		var is_last := (i == lines.size() - 1)
		var sub_txt := str(d.get("subtitle", d.get("title_tag", "")))
		var port_key := str(d.get("portrait", d.get("portrait_key", "")))
		show_syndicate_dialogue(str(d.get("speaker", "director_kael")), str(d.get("text", "")), sub_txt, pin_last and is_last, port_key)
		if is_inside_tree():
			if pin_last and is_last:
				if line_hold_sec > 0.0:
					await get_tree().create_timer(line_hold_sec).timeout
			elif is_live_manual:
				_dialogue_waiting_manual = true
				await _dialogue_advance_requested
			elif line_hold_sec > 0.0:
				await get_tree().create_timer(line_hold_sec).timeout
	if not pin_last:
		dismiss_syndicate_dialogue()


# ==============================================================================
# ACT 1–3 STORY BEAT RUNNERS (STEPS 0 -> 6)
# ==============================================================================

func play_act1_sparkcrag_siphon(scene_node: Node, options: Dictionary = {}) -> Dictionary:
	## Act 1 — SparkcragSanctum.tscn (Step 0 -> 1):
	## Excavator Dot + 2 Society Grunts drill into the basalt dais; Rival Rory arrives for 1v1 backup.
	if get_step() >= 1 and not bool(options.get("force", false)):
		return { "ok": false, "reason": "already_cleared", "step": get_step() }
	_is_playing = true
	_set_all_players_locked(scene_node, true)
	var hold := float(options.get("line_hold_sec", 0.08))
	var fast := bool(options.get("fast_mode", false))
	var beat := get_story_beat("act1_sparkcrag_siphon")
	await _play_dialogue_lines(beat.get("intro_dialogue", []) as Array, hold, false, fast)
	var bctx := build_syndicate_battle_context("admin_petra_act1")
	_set_all_players_locked(scene_node, false)
	_is_playing = false
	if bool(options.get("auto_resolve_battle", false)):
		return await complete_act1_sparkcrag_siphon(scene_node, options)
	return { "ok": true, "step": get_step(), "battle_context": bctx }


func complete_act1_sparkcrag_siphon(scene_node: Node, options: Dictionary = {}) -> Dictionary:
	## Post-victory over Excavator Dot (Act 1): drill overloads & cracks the dais -> chains event_johto_beasts!
	_is_playing = true
	_set_all_players_locked(scene_node, true)
	var hold := float(options.get("line_hold_sec", 0.08))
	var fast := bool(options.get("fast_mode", false))
	var beat := get_story_beat("act1_sparkcrag_siphon")
	await _play_dialogue_lines(beat.get("post_victory_dialogue", []) as Array, hold, false, fast)
	set_step(1, bool(options.get("auto_save", false)))
	if GameState != null:
		GameState.set_flag("syndicate_act1_sparkcrag_cleared", true)
		GameState.set_flag("act1_korr_relay_cleared", true)
	show_syndicate_story_banner(str(beat.get("banner_title", "")), str(beat.get("banner_subtitle", "")), float(options.get("banner_hold_sec", 2.4)))
	var roamer_res: Dictionary = {}
	if RoamingCutsceneDirector != null and not bool(options.get("skip_roamer_chain", false)):
		if not RoamingCutsceneDirector.has_seen_cutscene("event_johto_beasts"):
			roamer_res = await RoamingCutsceneDirector.play_cutscene("event_johto_beasts", scene_node, {
				"ignore_gates": true,
				"fast_mode": bool(options.get("fast_mode", false)),
				"auto_advance_sec": float(options.get("auto_advance_sec", 0.08)),
				"skip_toast": bool(options.get("skip_roamer_toast", false)),
			})
	_set_all_players_locked(scene_node, false)
	_is_playing = false
	return { "ok": true, "step": get_step(), "chained_roamer": "event_johto_beasts", "roamer_result": roamer_res }


func play_act2_ashcradle_foundry(scene_node: Node, options: Dictionary = {}) -> Dictionary:
	## Act 2 — AshcradleFoundry.tscn (Step 1 -> 2):
	## Chief Engineer Briggs debuts beside a Grand Synchronizer hologram, then leaves Excavator Dot to stall you.
	if get_step() >= 2 and not bool(options.get("force", false)):
		return { "ok": false, "reason": "already_cleared", "step": get_step() }
	_is_playing = true
	_set_all_players_locked(scene_node, true)
	var hold := float(options.get("line_hold_sec", 0.08))
	var fast := bool(options.get("fast_mode", false))
	var beat := get_story_beat("act2_ashcradle_hologram")
	await _play_dialogue_lines(beat.get("intro_dialogue", []) as Array, hold, false, fast)
	var bctx := build_syndicate_battle_context("admin_petra_act2")
	_set_all_players_locked(scene_node, false)
	_is_playing = false
	if bool(options.get("auto_resolve_battle", false)):
		return await complete_act2_ashcradle_foundry(scene_node, options)
	return { "ok": true, "step": get_step(), "battle_context": bctx }


func complete_act2_ashcradle_foundry(scene_node: Node, options: Dictionary = {}) -> Dictionary:
	_is_playing = true
	_set_all_players_locked(scene_node, true)
	var hold := float(options.get("line_hold_sec", 0.08))
	var fast := bool(options.get("fast_mode", false))
	var beat := get_story_beat("act2_ashcradle_hologram")
	await _play_dialogue_lines(beat.get("post_victory_dialogue", []) as Array, hold, false, fast)
	set_step(2, bool(options.get("auto_save", false)))
	if GameState != null:
		GameState.set_flag("syndicate_act2_ashcradle_cleared", true)
		GameState.set_flag("act2_admin_korr_base_defeated", true)
		GameState.set_flag("act2_hub_lockdown_cleared", true)
		GameState.set_flag("act2_vespera_reveal_seen", true)
	show_syndicate_story_banner(str(beat.get("banner_title", "")), str(beat.get("banner_subtitle", "")), float(options.get("banner_hold_sec", 2.4)))
	_set_all_players_locked(scene_node, false)
	_is_playing = false
	return { "ok": true, "step": get_step() }


func play_act2_geyserwind_tap(scene_node: Node, options: Dictionary = {}) -> Dictionary:
	## Act 2 — GeyserwindHall.tscn (Step 2 -> 3):
	## Engineer Watts siphons storm energy from the wind-wheels; victory chains event_kanto_birds!
	if get_step() >= 3 and not bool(options.get("force", false)):
		return { "ok": false, "reason": "already_cleared", "step": get_step() }
	_is_playing = true
	_set_all_players_locked(scene_node, true)
	var hold := float(options.get("line_hold_sec", 0.08))
	var fast := bool(options.get("fast_mode", false))
	var beat := get_story_beat("act2_geyserwind_tap")
	await _play_dialogue_lines(beat.get("intro_dialogue", []) as Array, hold, false, fast)
	var bctx := build_syndicate_battle_context("admin_voss_act2")
	_set_all_players_locked(scene_node, false)
	_is_playing = false
	if bool(options.get("auto_resolve_battle", false)):
		return await complete_act2_geyserwind_tap(scene_node, options)
	return { "ok": true, "step": get_step(), "battle_context": bctx }


func complete_act2_geyserwind_tap(scene_node: Node, options: Dictionary = {}) -> Dictionary:
	_is_playing = true
	_set_all_players_locked(scene_node, true)
	var hold := float(options.get("line_hold_sec", 0.08))
	var fast := bool(options.get("fast_mode", false))
	var beat := get_story_beat("act2_geyserwind_tap")
	await _play_dialogue_lines(beat.get("post_victory_dialogue", []) as Array, hold, false, fast)
	set_step(3, bool(options.get("auto_save", false)))
	if GameState != null:
		GameState.set_flag("syndicate_act2_geyserwind_cleared", true)
		GameState.set_flag("act2_fuse_crucible_cleared", true)
		GameState.set_flag("act2_conduit_fossil_freed", true)
	show_syndicate_story_banner(str(beat.get("banner_title", "")), str(beat.get("banner_subtitle", "")), float(options.get("banner_hold_sec", 2.4)))
	var roamer_res: Dictionary = {}
	if RoamingCutsceneDirector != null and not bool(options.get("skip_roamer_chain", false)):
		if not RoamingCutsceneDirector.has_seen_cutscene("event_kanto_birds"):
			roamer_res = await RoamingCutsceneDirector.play_cutscene("event_kanto_birds", scene_node, {
				"ignore_gates": true,
				"fast_mode": bool(options.get("fast_mode", false)),
				"auto_advance_sec": float(options.get("auto_advance_sec", 0.08)),
				"skip_toast": bool(options.get("skip_roamer_toast", false)),
			})
	_set_all_players_locked(scene_node, false)
	_is_playing = false
	return { "ok": true, "step": get_step(), "chained_roamer": "event_kanto_birds", "roamer_result": roamer_res }


func play_act3_descent_push(scene_node: Node, options: Dictionary = {}) -> Dictionary:
	## Act 3 — WorldhearthDescent.tscn (Step 3 -> 4):
	## Engineer Watts blocks the caldera lift with Society grunts; Rival Rory steps up with a turning-point beat.
	if get_step() >= 4 and not bool(options.get("force", false)):
		return { "ok": false, "reason": "already_cleared", "step": get_step() }
	_is_playing = true
	_set_all_players_locked(scene_node, true)
	var hold := float(options.get("line_hold_sec", 0.08))
	var fast := bool(options.get("fast_mode", false))
	var beat := get_story_beat("act3_descent_push")
	await _play_dialogue_lines(beat.get("intro_dialogue", []) as Array, hold, false, fast)
	var bctx := build_syndicate_battle_context("admin_voss_act3")
	_set_all_players_locked(scene_node, false)
	_is_playing = false
	if bool(options.get("auto_resolve_battle", false)):
		return await complete_act3_descent_push(scene_node, options)
	return { "ok": true, "step": get_step(), "battle_context": bctx }


func complete_act3_descent_push(scene_node: Node, options: Dictionary = {}) -> Dictionary:
	_is_playing = true
	_set_all_players_locked(scene_node, true)
	var hold := float(options.get("line_hold_sec", 0.08))
	var fast := bool(options.get("fast_mode", false))
	var beat := get_story_beat("act3_descent_push")
	await _play_dialogue_lines(beat.get("post_victory_dialogue", []) as Array, hold, false, fast)
	set_step(4, bool(options.get("auto_save", false)))
	if GameState != null:
		GameState.set_flag("syndicate_act3_descent_cleared", true)
		GameState.set_flag("worldhearth_caldera_lift_unlocked", true)
		GameState.set_flag("act3_spire_breached", true)
	show_syndicate_story_banner(str(beat.get("banner_title", "")), str(beat.get("banner_subtitle", "")), float(options.get("banner_hold_sec", 2.4)))
	_set_all_players_locked(scene_node, false)
	_is_playing = false
	return { "ok": true, "step": get_step(), "unlocked_scene": WORLDHEARTH_CALDERA_SCENE_PATH }


func play_act3_caldera_phase1_kael(caldera_scene: Node, options: Dictionary = {}) -> Dictionary:
	## Act 3 Climax Phase 1 — WorldhearthCaldera.tscn (Step 4 -> Briggs Battle):
	## Chief Engineer Briggs confrontation in front of the towering Grand Synchronizer!
	if RoamingCutsceneDirector != null and RoamingCutsceneDirector.has_method("dismiss_roamer_unlocked_toast"):
		RoamingCutsceneDirector.dismiss_roamer_unlocked_toast()
	dismiss_syndicate_story_banner()
	_is_playing = true
	_set_all_players_locked(caldera_scene, true)
	if is_instance_valid(caldera_scene) and caldera_scene.has_method("set_climax_visual_phase"):
		caldera_scene.call("set_climax_visual_phase", "confrontation")
	var hold := float(options.get("line_hold_sec", 0.12))
	var fast := bool(options.get("fast_mode", false))
	var pin_dlg := bool(options.get("pin_confrontation_dialogue", false))
	# Both Core Guards have fallen. No clinic or bag is available on the dais.
	if GameState != null:
		GameState.heal_full_party(false, false)
		await _play_dialogue_lines([{
			"speaker": "RIVAL RORY",
			"text": "Hold still. I brought a field kit. Your whole team's back at full strength. When we battle next, I want zero excuses."
		}], hold, false, fast)
	var beat := get_story_beat("act3_caldera_climax")
	var kdef := get_trainer_def("director_kael_climax")
	var intro_lines: Array = (kdef.get("pre_battle", []) as Array)
	if intro_lines.is_empty():
		intro_lines = beat.get("kael_intro_dialogue", []) as Array
	await _play_dialogue_lines(intro_lines, hold, pin_dlg, fast)
	var bctx := build_syndicate_battle_context("director_kael_climax")
	_set_all_players_locked(caldera_scene, false)
	_is_playing = false
	return { "ok": true, "step": get_step(), "battle_context": bctx }


func play_act3_caldera_phase2_fossil(caldera_scene: Node, options: Dictionary = {}) -> Dictionary:
	## Act 3 Climax Phase 2 — On Chief Engineer Briggs's defeat (Step 4 -> 5):
	## Grand Synchronizer destabilizes and unleashes the Act 3 Fossil Legendary (extinction_fossil Lv.72)!
	_is_playing = true
	_set_all_players_locked(caldera_scene, true)
	set_step(5, bool(options.get("auto_save", false)))
	if GameState != null:
		GameState.set_flag("director_kael_defeated", true)
	if is_instance_valid(caldera_scene) and caldera_scene.has_method("set_climax_visual_phase"):
		caldera_scene.call("set_climax_visual_phase", "destabilize")
	var hold := float(options.get("line_hold_sec", 0.10))
	var fast := bool(options.get("fast_mode", false))
	var beat := get_story_beat("act3_caldera_climax")
	var kdef := get_trainer_def("director_kael_climax")
	var post_lines: Array = (kdef.get("post_battle_awakening", []) as Array)
	if post_lines.is_empty():
		post_lines = beat.get("phase2_destabilize_dialogue", []) as Array
	if QuestManager.is_quest_completed("side_fourth_footprint"):
		post_lines.insert(1, {
			"speaker": "RIVAL RORY",
			"text": "Show him your six rubbings! See the print you crossed out, Briggs? That's the youngster. Let it set the pace."
		})
	await _play_dialogue_lines(post_lines, hold, false, fast)
	var bctx := build_climax_fossil_battle_context()
	_set_all_players_locked(caldera_scene, false)
	_is_playing = false
	return { "ok": true, "step": get_step(), "battle_context": bctx }


func play_act3_caldera_phase3_sky_breach(caldera_scene: Node, options: Dictionary = {}) -> Dictionary:
	## Act 3 Climax Phase 3 — Post-Fossil Legendary Handoff (Step 5 -> 6):
	## Plays the 2.5s jagged violet-gold Sky-Breach cutscene, sets rift_capacitor_shattered = true,
	## advances syndicate_story_step = 6, and arms SideStoryManager's post-credits fractured_sky handoff!
	dismiss_syndicate_story_banner()
	_is_playing = true
	_set_all_players_locked(caldera_scene, true)
	var fast := bool(options.get("fast_mode", false))
	var dur := float(options.get("breach_duration_sec", 0.35 if fast else 2.5))
	var keep_beam := bool(options.get("keep_beam_visible", false))
	var pin_dlg := bool(options.get("pin_breach_dialogue", false))
	var toast_delay_sec := maxf(0.0, float(options.get("toast_delay_sec", 0.05 if fast else 1.35)))
	var beat := get_story_beat("act3_caldera_climax")

	if is_instance_valid(caldera_scene) and caldera_scene.has_method("play_sky_breach_sequence"):
		await caldera_scene.call("play_sky_breach_sequence", dur, keep_beam)
	elif is_inside_tree():
		await get_tree().create_timer(maxf(0.1, dur)).timeout

	await _play_dialogue_lines(beat.get("phase3_sky_breach_dialogue", []) as Array, float(options.get("line_hold_sec", 0.10)), pin_dlg, fast)

	if GameState != null:
		GameState.rift_capacitor_shattered = true
		GameState.set_flag("act3_extinction_fossil_resolved", true)
		GameState.set_flag("act3_complete", true)
		GameState.set_flag("postgame_unlocked", true)
		GameState.set_flag("worldhearth_summit_cleared", true)
		GameState.set_flag("act3_caldera_cleared", true)
		GameState.set_flag("act3_worldhearth_stabilized", true)
	set_step(6, bool(options.get("auto_save", false)))

	var before_toast_cb: Variant = options.get("on_before_toast", Callable())
	if before_toast_cb is Callable and (before_toast_cb as Callable).is_valid():
		await (before_toast_cb as Callable).call()

	# Let the violet-gold sky breach finish playing unobstructed across the top of screen
	# before sliding in the GRAND SYNCHRONIZER SHATTERED milestone toast.
	if is_inside_tree() and toast_delay_sec > 0.0:
		await get_tree().create_timer(toast_delay_sec).timeout

	show_syndicate_story_banner(
		str(beat.get("banner_title", "GRAND SYNCHRONIZER SHATTERED")),
		str(beat.get("banner_subtitle", "CALDERA SAVED · SKY BREACH DETECTED")),
		0.0 if pin_dlg else float(options.get("banner_hold_sec", 3.2)),
		Color("#D654FF")
	)
	rift_capacitor_sky_breached.emit()
	_set_all_players_locked(caldera_scene, false)
	_is_playing = false
	return {
		"ok": true,
		"step": get_step(),
		"toast_delay_sec": toast_delay_sec,
		"rift_capacitor_shattered": GameState.rift_capacitor_shattered if GameState != null else true,
		"fractured_sky_ready": SideStoryManager.can_trigger_fractured_sky_opening() if SideStoryManager != null else true,
	}


# ==============================================================================
# BATTLE OUTCOME AUTO-HOOK (BattleArena -> SyndicateStoryDirector)
# ==============================================================================

func on_battle_concluded(battle_context: Dictionary, outcome: String) -> Dictionary:
	var out_l := outcome.strip_edges().to_lower()
	if not (out_l in ["victory", "caught", "captured", "win"]):
		return {}
	if bool(battle_context.get("is_syndicate_climax_legendary", false)):
		if GameState != null:
			GameState.set_flag("act3_extinction_fossil_resolved", true)
		return { "ok": true, "next_phase": "phase3_sky_breach", "step": get_step() }

	var tid := str(battle_context.get("trainer_id", "")).strip_edges().to_lower()
	match tid:
		"admin_petra_act1":
			set_step(1, true)
			if GameState != null:
				GameState.set_flag("syndicate_act1_sparkcrag_cleared", true)
				GameState.set_flag("act1_korr_relay_cleared", true)
			if RoamingLegendaryManager != null and RoamingLegendaryManager.has_method("unlock_roamer"):
				for b_sp in ["raikou", "entei", "suicune"]:
					RoamingLegendaryManager.call("unlock_roamer", b_sp, false)
			return { "ok": true, "trainer_id": tid, "step": get_step(), "chain_roamer_event": "event_johto_beasts" }
		"admin_petra_act2":
			set_step(2, true)
			if GameState != null:
				GameState.set_flag("syndicate_act2_ashcradle_cleared", true)
				GameState.set_flag("act2_admin_korr_base_defeated", true)
				GameState.set_flag("act2_hub_lockdown_cleared", true)
				GameState.set_flag("act2_vespera_reveal_seen", true)
			return { "ok": true, "trainer_id": tid, "step": get_step() }
		"admin_voss_act2":
			set_step(3, true)
			if GameState != null:
				GameState.set_flag("syndicate_act2_geyserwind_cleared", true)
				GameState.set_flag("act2_fuse_crucible_cleared", true)
				GameState.set_flag("act2_conduit_fossil_freed", true)
			if RoamingLegendaryManager != null and RoamingLegendaryManager.has_method("unlock_roamer"):
				for k_sp in ["articuno", "zapdos", "moltres"]:
					RoamingLegendaryManager.call("unlock_roamer", k_sp, false)
			return { "ok": true, "trainer_id": tid, "step": get_step(), "chain_roamer_event": "event_kanto_birds" }
		"admin_voss_act3":
			set_step(4, true)
			if GameState != null:
				GameState.set_flag("syndicate_act3_descent_cleared", true)
				GameState.set_flag("worldhearth_caldera_lift_unlocked", true)
				GameState.set_flag("act3_spire_breached", true)
			return { "ok": true, "trainer_id": tid, "step": get_step() }
		"director_kael_climax":
			set_step(5, true)
			if GameState != null:
				GameState.set_flag("director_kael_defeated", true)
			return { "ok": true, "trainer_id": tid, "step": get_step(), "next_phase": "phase2_fossil" }
	return {}


# ==============================================================================
# ACT 3 — WARDEN DESCENT ASSIST (GEN 5 PLASMA-CASTLE MOMENT, STEP 3 -> 4)
# Supports both 2D (Node2D / Camera2D) & HD-2D 3D (WorldhearthDescent / Camera3D)
# ==============================================================================

static var _exclamation_emote_tex: ImageTexture = null


static func _get_pixel_exclamation_texture() -> ImageTexture:
	if _exclamation_emote_tex != null:
		return _exclamation_emote_tex
	# Crisp 13x15 Gen 5 BW2 nearest-neighbor speech bubble with crimson '!'
	var img := Image.create(13, 15, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color("#16141C")
	var fill := Color("#FFF9E8")
	var shade := Color("#E8D6B2")
	var excl := Color("#E62838")
	var hi := Color("#FF8878")
	var rows: Array[String] = [
		"..111111111..",
		".12222222221.",
		"1222224222221",
		"1222254522221",
		"1222254522221",
		"1222254522221",
		"1222224222221",
		"1222222222221",
		"1222224222221",
		"1322224222231",
		".13333333331.",
		"..111131111..",
		".....131.....",
		"......1......",
		".............",
	]
	for y in range(15):
		var r: String = rows[y]
		for x in range(13):
			match r[x]:
				"1": img.set_pixel(x, y, outline)
				"2": img.set_pixel(x, y, fill)
				"3": img.set_pixel(x, y, shade)
				"4": img.set_pixel(x, y, excl)
				"5": img.set_pixel(x, y, hi)
	_exclamation_emote_tex = ImageTexture.create_from_image(img)
	return _exclamation_emote_tex


func _play_assist_sfx(cue_id: String) -> void:
	if AudioManager == null:
		return
	match cue_id.strip_edges().to_lower():
		"warden_gale_chime":
			AudioManager.play_sfx("route_fanfare", 0.0, -3.5)
			AudioManager.play_sfx("shiny_chime", 0.06, -4.5)
		"emote_alert":
			AudioManager.play_sfx("exclamation_alert", 0.0, -2.0)
		"caldera_lift_ignite":
			AudioManager.play_sfx("conduit_arrive", 0.0, -2.0)
			AudioManager.play_sfx("badge_get", 0.0, -3.5)
		"field_radio_ring":
			AudioManager.play_sfx("sfx_pokenav_radar", 0.0, -2.5)
			AudioManager.play_sfx("exclamation_alert", 0.08, -4.5)
		"field_radio_hangup":
			AudioManager.play_sfx("ui_cancel", 0.0, -3.0)
			AudioManager.play_sfx("pc_boot", 0.14, -6.5)
		"observatory_dish_seal":
			AudioManager.play_sfx("sfx_shrine_awaken", 0.0, -2.0)
			AudioManager.play_sfx("conduit_arrive", 0.04, -3.0)
		"sky_rift_sealed_chime":
			AudioManager.play_sfx("shiny_chime", 0.0, -2.0)
			AudioManager.play_sfx("badge_get", 0.0, -3.5)
		"chrono_loom_stabilize":
			AudioManager.play_sfx("sfx_shrine_awaken", 0.0, -2.0)
			AudioManager.play_sfx("conduit_arrive", 0.05, -2.5)
			AudioManager.play_sfx("shiny_chime", 0.12, -3.5)
		_:
			AudioManager.play_sfx(cue_id, 0.0, -3.0)


func _spawn_pixel_emote(target_node: Node, _emote_kind: String = "exclamation", duration_sec: float = 0.55) -> Node:
	if not is_instance_valid(target_node):
		return null
	var tex := _get_pixel_exclamation_texture()
	if target_node is Node2D:
		var sp := Sprite2D.new()
		sp.name = "Gen5ExclamationEmote"
		sp.texture = tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = Vector2(0.0, -30.0)
		sp.scale = Vector2(0.2, 0.2)
		sp.z_index = 48
		target_node.add_child(sp)
		var tw := sp.create_tween()
		tw.tween_property(sp, "scale", Vector2(0.75, 0.75), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if duration_sec > 0.0:
			tw.tween_interval(maxf(0.15, duration_sec))
			tw.tween_property(sp, "modulate:a", 0.0, 0.14)
			tw.tween_callback(func() -> void:
				if is_instance_valid(sp):
					sp.queue_free()
			)
		return sp
	elif target_node is Node3D:
		var sp3 := Sprite3D.new()
		sp3.name = "Gen5ExclamationEmote3D"
		sp3.texture = tex
		sp3.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp3.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp3.shaded = false
		sp3.pixel_size = 0.058
		sp3.position = Vector3(0.0, 1.56, 0.15)
		sp3.scale = Vector3(0.2, 0.2, 0.2)
		sp3.render_priority = 12
		target_node.add_child(sp3)
		var tw3 := sp3.create_tween()
		tw3.tween_property(sp3, "scale", Vector3(0.75, 0.75, 0.75), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if duration_sec > 0.0:
			tw3.tween_interval(maxf(0.15, duration_sec))
			tw3.tween_property(sp3, "modulate:a", 0.0, 0.14)
			tw3.tween_callback(func() -> void:
				if is_instance_valid(sp3):
					sp3.queue_free()
			)
		return sp3
	return null


func _project_node_to_vfx_screen(node: Node, camera: Node, fallback: Vector2) -> Vector2:
	if node is Node2D and is_instance_valid(node):
		return (node as Node2D).global_position
	if node is Node3D and is_instance_valid(node) and camera is Camera3D and is_instance_valid(camera):
		var vp := (camera as Camera3D).get_viewport()
		if vp != null:
			var vsz := vp.get_visible_rect().size
			var sx := 384.0 / maxf(1.0, vsz.x)
			var sy := 240.0 / maxf(1.0, vsz.y)
			var raw_p := (camera as Camera3D).unproject_position((node as Node3D).global_position + Vector3(0.0, 0.6, 0.0))
			return Vector2(raw_p.x * sx, raw_p.y * sy)
	return fallback


func play_warden_descent_assist(
	player: Node,
	_vex: Node,
	voss: Node,
	grunts: Array,
	wardens: Array, # Index 0 = Warden Taro
	lift_gate: Node,
	camera: Node,
	options: Dictionary = {}
) -> Dictionary:
	## Act 3 — Caldera Descent Warden Assist Cutscene (Step 3 -> 4):
	##   Beat 1 (Blockade): Engineer Watts + 6 Grunts lock the Caldera Lift bridge; Rival Rory flanks.
	##   Beat 2 (Wardens Arrive): Camera pans, Wardens march onto the bridge, synchronized Gen 5 "!" emotes pop on all 6 grunts!
	##   Beat 3 (Clear Path & Ignite Lift): Wind-flash aura_pillar VFX, Watts pushed aside, Caldera Lift ignites -> step = 4!
	_is_playing = true
	var scene_host: Node = options.get("scene_node", null) as Node
	if not is_instance_valid(scene_host) and is_instance_valid(player):
		scene_host = player.get_parent()
	_set_all_players_locked(scene_host, true)
	if is_instance_valid(player) and player.has_method("set_input_locked"):
		player.call("set_input_locked", true)

	var hold := float(options.get("line_hold_sec", 0.08))
	var fast := bool(options.get("fast_mode", false))
	var t_scale := 0.35 if fast else 1.0
	var is_2d_cam := camera is Camera2D and is_instance_valid(camera)
	var is_3d_cam := camera is Camera3D and is_instance_valid(camera)

	# --- BEAT 1: BLOCKADE ---
	await _play_dialogue_lines([
		{ "speaker": "ENGINEER WATTS", "text": "Persistent little fossils. Chief Engineer Briggs's Grand Synchronizer is at ninety percent—nobody steps onto that lift." },
		{ "speaker": "RIVAL RORY", "text": "Six grunts and an Admin? Fine. Take the left flank—we're not letting Briggs tear this island apart." },
		{ "speaker": "ENGINEER WATTS", "text": "Bold words. Grunts—lock the bridge!" },
	], hold, false, fast)

	# --- BEAT 2: WARDENS ARRIVE ---
	_play_assist_sfx("warden_gale_chime")
	var orig_cam_off_2d := (camera as Camera2D).offset if is_2d_cam else Vector2.ZERO
	var orig_cam_pos_3d := (camera as Camera3D).position if is_3d_cam else Vector3.ZERO
	if is_2d_cam:
		var cam_tw := create_tween()
		cam_tw.tween_property(camera, "offset", orig_cam_off_2d + Vector2(0.0, 28.0), 0.45 * t_scale).set_trans(Tween.TRANS_SINE)
		await cam_tw.finished
	elif is_3d_cam:
		var cam3_tw := create_tween()
		cam3_tw.tween_property(camera, "position", orig_cam_pos_3d + Vector3(0.0, 0.25, 1.15), 0.45 * t_scale).set_trans(Tween.TRANS_SINE)
		await cam3_tw.finished

	# Reveal & march Wardens onto the bridge (integer-snapped 2D or smooth 3D advance)
	if not wardens.is_empty():
		var march_tw := create_tween().set_parallel(true)
		var animated_any := false
		for w_raw in wardens:
			if not (w_raw is Node) or not is_instance_valid(w_raw):
				continue
			if w_raw is Node2D:
				var w2 := w_raw as Node2D
				w2.visible = true
				march_tw.tween_property(w2, "position:y", roundf(w2.position.y - 48.0), 0.65 * t_scale)
				animated_any = true
			elif w_raw is Node3D:
				var w3 := w_raw as Node3D
				w3.visible = true
				march_tw.tween_property(w3, "position:z", w3.position.z - 2.35, 0.65 * t_scale)
				animated_any = true
		if animated_any:
			await march_tw.finished
		else:
			march_tw.kill()

	# Synchronized Gen 5 "!" emotes on all Society Grunts
	var keep_emotes_for_capture := bool(options.get("pin_beat2_capture", false))
	var spawned_emotes: Array[Node] = []
	for g_raw in grunts:
		if g_raw is Node and is_instance_valid(g_raw):
			var em := _spawn_pixel_emote(g_raw as Node, "exclamation", 0.0 if keep_emotes_for_capture else 0.55)
			if is_instance_valid(em):
				spawned_emotes.append(em)
	_play_assist_sfx("emote_alert")
	if is_inside_tree():
		await get_tree().create_timer(0.45 * t_scale).timeout

	var beat2_lines: Array = [
		{ "speaker": "WARDEN MONTY", "text": "Easy there, Society. You're standing on Kindle Isles basalt—and you didn't clear your permit with the Wardens." },
		{ "speaker": "KILNWICK WARDEN", "text": "You tapped our foundry vents and rattled our shrines. We're here to collect." },
		{ "speaker": "FERNHOLLOW WARDEN", "text": "The Accord doesn't belong to Chief Engineer Briggs. It belongs to every creature living on these islands." },
		{ "speaker": "ENGINEER WATTS", "text": "Tch—the whole Apex circuit?! Grunts, hold the line!" },
	]
	if keep_emotes_for_capture:
		show_syndicate_dialogue("WARDEN MONTY", str((beat2_lines[0] as Dictionary)["text"]), "TRIAL I · BASALT WARDEN", true)
		var cb: Variant = options.get("on_beat2_ready", null)
		if cb is Callable and (cb as Callable).is_valid():
			await (cb as Callable).call()
		for em in spawned_emotes:
			if is_instance_valid(em):
				em.queue_free()
		spawned_emotes.clear()
		dismiss_syndicate_dialogue()
	else:
		await _play_dialogue_lines(beat2_lines, hold, false, fast)

	# --- BEAT 3: CLEAR THE PATH & ACTIVATE LIFT ---
	var w0: Node = (wardens[0] as Node) if (not wardens.is_empty() and wardens[0] is Node) else null
	var vfx_start := _project_node_to_vfx_screen(w0, camera, Vector2(192.0, 165.0))
	var vfx_end := _project_node_to_vfx_screen(voss, camera, Vector2(192.0, 96.0))
	var vfx_host: Node = scene_host if is_instance_valid(scene_host) else self
	if is_instance_valid(vfx_host):
		MesozoicVFXManager.play_archetype_vfx(
			"aura_pillar",
			[Color("#63E2FF"), Color("#FFF6C4"), Color("#FFBE3B")],
			vfx_start,
			vfx_end,
			vfx_host,
			0.0,
			true
		)

	var clear_tw := create_tween().set_parallel(true)
	var has_clear_tw := false
	if is_2d_cam:
		clear_tw.tween_property(camera, "offset", orig_cam_off_2d, 0.40 * t_scale)
		has_clear_tw = true
	elif is_3d_cam:
		clear_tw.tween_property(camera, "position", orig_cam_pos_3d, 0.40 * t_scale)
		has_clear_tw = true
	if is_instance_valid(voss):
		if voss is Node2D:
			clear_tw.tween_property(voss, "position:x", (voss as Node2D).position.x + 32.0, 0.35 * t_scale)
			has_clear_tw = true
		elif voss is Node3D:
			clear_tw.tween_property(voss, "position:x", (voss as Node3D).position.x + 2.2, 0.35 * t_scale)
			has_clear_tw = true
	for gi in range(grunts.size()):
		var g_item: Variant = grunts[gi]
		if g_item is Node3D and is_instance_valid(g_item):
			var side_dir := -1.0 if (gi % 2 == 0) else 1.0
			clear_tw.tween_property(g_item, "position:x", (g_item as Node3D).position.x + side_dir * 1.15, 0.35 * t_scale)
			has_clear_tw = true
	if has_clear_tw:
		await clear_tw.finished
	else:
		clear_tw.kill()

	await _play_dialogue_lines([
		{ "speaker": "WARDEN MONTY", "text": "We've got the grunts covered. You two earned every Trial seal on this archipelago—go finish this." },
		{ "speaker": "RIVAL RORY", "text": "Hear that? Watts is mine if he tries to follow. Get up to the Caldera and shut Briggs down—I'm right behind you!" },
	], hold, false, fast)

	# Ignite Caldera Lift & persist story step 4
	if is_instance_valid(lift_gate) and lift_gate.has_method("set_unlocked"):
		lift_gate.call("set_unlocked", true)
	_play_assist_sfx("caldera_lift_ignite")

	set_step(4, bool(options.get("auto_save", false)))
	if GameState != null:
		GameState.set_flag("syndicate_act3_descent_cleared", true)
		GameState.set_flag("worldhearth_caldera_lift_unlocked", true)
		GameState.set_flag("act3_spire_breached", true)

	show_syndicate_story_banner(
		"WARDEN DESCENT ASSIST",
		"CALDERA LIFT IGNITED · PATH TO BRIGGS OPEN",
		float(options.get("banner_hold_sec", 2.4)),
		Color("#63E2FF")
	)

	if is_instance_valid(player) and player.has_method("set_input_locked"):
		player.call("set_input_locked", false)
	_set_all_players_locked(scene_host, false)
	_is_playing = false
	return {
		"ok": true,
		"step": get_step(),
		"wardens_count": wardens.size(),
		"grunts_count": grunts.size(),
		"lift_unlocked": bool(GameState.get_flag("worldhearth_caldera_lift_unlocked", false)) if GameState != null else true,
	}

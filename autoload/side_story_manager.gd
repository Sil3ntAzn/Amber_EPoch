extends Node

## Post-Game Side-Story State Machine Autoload (res://autoload/side_story_manager.gd)
##
## Drives both post-game side-story arcs backed by res://data/postgame_side_stories.json
## and persisted cleanly in GameState.side_story_progress & GameState.side_story_meta:
##   1. fractured_sky (0..4) — Ultra Beasts & Caldera Observatory skylight breaches
##   2. echoes_of_the_accord (0..4) — Archivist Basil & Bone Cathedral 4-tier Chrono-Rift Archway
##
## STRICT GLOBAL STANDARDS:
##  - TEXTURE_FILTER_NEAREST on all portraits, quest banners, and badges.
##  - Carved aged-bronze & dark-basalt 9-slice UI (res://assets/ui/paleo_tech/) — ZERO StyleBoxFlat.

signal side_story_step_changed(story_id: String, old_step: int, new_step: int)
signal side_story_completed(story_id: String, rewards: Dictionary)
signal rift_tier_unlocked(tier_id: String)
signal side_story_banner_shown(story_id: String, banner_title: String, objective_text: String)

const STORIES_JSON_PATH := "res://data/postgame_side_stories.json"
const STORY_FRACTURED_SKY := "fractured_sky"
const STORY_ECHOES_ACCORD := "echoes_of_the_accord"
const STORY_SUN_PLUME := "sun_plume_covenant"

const TIER_ORDER: Array[String] = [
	"tectonic_rift",
	"sky_storm_rift",
	"sylvan_guardian_rift",
	"cosmic_crown_rift",
	"corrupted_rift",
]

var _stories: Dictionary = {}
var _loaded: bool = false
var _banner_layer: CanvasLayer = null
var _banner_panel: PanelContainer = null
var _banner_tween: Tween = null


func _ready() -> void:
	reload_data()


func reload_data() -> void:
	_stories.clear()
	if FileAccess.file_exists(STORIES_JSON_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(STORIES_JSON_PATH))
		if parsed is Dictionary:
			var raw_stories: Variant = (parsed as Dictionary).get("stories", {})
			if raw_stories is Dictionary:
				_stories = (raw_stories as Dictionary).duplicate(true)
	_loaded = true


func get_story_def(story_id: String) -> Dictionary:
	if not _loaded:
		reload_data()
	var key := story_id.strip_edges().to_lower()
	if _stories.has(key) and _stories[key] is Dictionary:
		return (_stories[key] as Dictionary).duplicate(true)
	return {}


func get_all_story_ids() -> Array[String]:
	if not _loaded:
		reload_data()
	var out: Array[String] = []
	for k in _stories.keys():
		out.append(str(k))
	return out


func get_step(story_id: String) -> int:
	if GameState == null:
		return 0
	return GameState.get_side_story_step(story_id)


func is_story_complete(story_id: String) -> bool:
	return get_step(story_id) >= 4


func get_step_info(story_id: String, step_override: int = -1) -> Dictionary:
	var def := get_story_def(story_id)
	var step := step_override if step_override >= 0 else get_step(story_id)
	var steps_map: Variant = def.get("steps", {})
	if steps_map is Dictionary and (steps_map as Dictionary).has(str(step)):
		return ((steps_map as Dictionary)[str(step)] as Dictionary).duplicate(true)
	return { "label": "STEP %d" % step, "objective": "" }


func get_portrait_texture(story_id: String, portrait_key: String) -> Texture2D:
	var def := get_story_def(story_id)
	var pmap: Variant = def.get("portraits", {})
	if pmap is Dictionary:
		var ppath := str((pmap as Dictionary).get(portrait_key, "")).strip_edges()
		if not ppath.is_empty() and ResourceLoader.exists(ppath):
			return ResourceLoader.load(ppath) as Texture2D
	return null


func advance_step(
	story_id: String,
	target_step: int,
	show_banner: bool = true,
	pin_banner: bool = false,
	auto_save: bool = false
) -> int:
	var key := story_id.strip_edges().to_lower()
	var old_step: int = get_step(key)
	var next_step: int = clampi(maxi(old_step, target_step), 0, 4)
	if GameState != null:
		GameState.set_side_story_step(key, next_step, auto_save)
		if key == "echoes_of_the_accord" and next_step >= 1:
			GameState.set_flag("orin_echoes_accord_dispatched", true, false)
	if next_step != old_step:
		side_story_step_changed.emit(key, old_step, next_step)
		if show_banner:
			var def := get_story_def(key)
			var btitle := str(def.get("banner_title", "CHRONICLE UPDATED"))
			var sinfo := get_step_info(key, next_step)
			var obj := str(sinfo.get("objective", ""))
			var badge := "COMPLETE" if next_step >= 4 else "STEP %d/4" % next_step
			show_side_story_banner(key, btitle, obj, badge, next_step >= 4, 0.0 if pin_banner else 3.4)
	return next_step


# ==============================================================================
# CARVED-BRONZE SIDE STORY UPDATED BANNER (TEXTURE_FILTER_NEAREST, 0 StyleBoxFlat)
# ==============================================================================

func show_side_story_banner(
	story_id: String,
	banner_title: String,
	objective_text: String,
	badge_text: String = "UPDATED",
	is_complete: bool = false,
	hold_sec: float = 3.4
) -> PanelContainer:
	if not is_inside_tree():
		return null
	dismiss_side_story_banner()
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_toast"):
		HUDToastManager.dismiss_toast()
	EpochMedalManager.dismiss_active_toast()

	_banner_layer = CanvasLayer.new()
	_banner_layer.name = "SideStoryBannerLayer"
	_banner_layer.layer = 92
	add_child(_banner_layer)

	var fnt := MesozoicUIStyle.get_pixel_font()
	var panel := PanelContainer.new()
	panel.name = "SideStoryUpdatedBanner"
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.custom_minimum_size = Vector2(188.0, 36.0)
	panel.offset_left = -194.0
	panel.offset_right = -6.0
	panel.offset_top = 6.0
	panel.offset_bottom = 44.0
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 11.0, 6.0, 11.0, 6.0))
	_banner_layer.add_child(panel)
	_banner_panel = panel

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	panel.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 4)
	vb.add_child(hdr)

	var spark := TextureRect.new()
	spark.name = "SideStorySparkIcon"
	spark.texture = ShinyVisuals.get_star_8pt_particle_texture() if is_complete else MesozoicUIStyle.make_amber_spark4_icon(8)
	spark.modulate = Color("#76F4A8") if is_complete else Color("#D68AFF")
	spark.custom_minimum_size = Vector2(8.0, 8.0)
	spark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr.add_child(spark)

	var title_lbl := Label.new()
	title_lbl.name = "SideStoryBannerTitle"
	title_lbl.text = banner_title.to_upper()
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.clip_text = true
	title_lbl.add_theme_font_override("font", fnt)
	title_lbl.add_theme_font_size_override("font_size", 5)
	title_lbl.add_theme_color_override("font_color", Color("#76F4A8") if is_complete else Color("#FFE278"))
	title_lbl.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	title_lbl.add_theme_constant_override("shadow_offset_x", 1)
	title_lbl.add_theme_constant_override("shadow_offset_y", 1)
	hdr.add_child(title_lbl)

	var clean_badge := QuestManager.sanitize_diegetic_badge(badge_text) if QuestManager != null else badge_text.strip_edges().to_upper()
	var pill := PanelContainer.new()
	pill.name = "SideStoryBadgePill"
	pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 4.0, 1.0, 4.0, 1.0))
	pill.visible = not clean_badge.is_empty()
	hdr.add_child(pill)

	var b_lbl := Label.new()
	b_lbl.text = clean_badge
	b_lbl.add_theme_font_override("font", fnt)
	b_lbl.add_theme_font_size_override("font_size", 4)
	b_lbl.add_theme_color_override("font_color", Color("#72F6FF") if is_complete else Color("#F4A236"))
	pill.add_child(b_lbl)

	var body_lbl := Label.new()
	body_lbl.name = "SideStoryBannerObjective"
	body_lbl.text = objective_text
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.max_lines_visible = 2
	body_lbl.add_theme_font_override("font", fnt)
	body_lbl.add_theme_font_size_override("font_size", 4)
	body_lbl.add_theme_color_override("font_color", Color("#F2EAD3"))
	body_lbl.add_theme_color_override("font_shadow_color", Color("#090A0E"))
	body_lbl.add_theme_constant_override("shadow_offset_x", 1)
	body_lbl.add_theme_constant_override("shadow_offset_y", 1)
	vb.add_child(body_lbl)

	if AudioManager != null:
		AudioManager.play_sfx("item_pickup" if not is_complete else "badge_get", 0.02, -3.5)

	side_story_banner_shown.emit(story_id, banner_title, objective_text)

	if hold_sec > 0.0:
		panel.offset_left = -10.0
		panel.offset_right = 178.0
		_banner_tween = create_tween()
		_banner_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_banner_tween.tween_property(panel, "offset_left", -194.0, 0.22)
		_banner_tween.parallel().tween_property(panel, "offset_right", -6.0, 0.22)
		_banner_tween.tween_interval(hold_sec)
		_banner_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_banner_tween.tween_property(panel, "modulate:a", 0.0, 0.26)
		_banner_tween.tween_callback(dismiss_side_story_banner)
	return panel


func dismiss_side_story_banner() -> void:
	if is_instance_valid(_banner_tween):
		_banner_tween.kill()
		_banner_tween = null
	if is_instance_valid(_banner_layer):
		_banner_layer.queue_free()
		_banner_layer = null
	_banner_panel = null


func get_active_banner_panel() -> PanelContainer:
	return _banner_panel if is_instance_valid(_banner_panel) else null


# ==============================================================================
# QUEST 1: THE FRACTURED SKY (ULTRA BEASTS — WorldhearthObservatory.tscn)
# ==============================================================================

func is_post_act3() -> bool:
	if GameState != null and GameState.rift_capacitor_shattered:
		return true
	if ChronoRiftManager != null and ChronoRiftManager.is_postgame_unlocked():
		return true
	if GameState != null and GameState.main_story_act >= 3 and bool(GameState.get_flag("act3_complete", false)):
		return true
	return false


func can_trigger_postgame_ginkgo_radio() -> bool:
	## Clean post-credits breadcrumb: fires ONLY when Grand Synchronizer shattered and fractured_sky == 0,
	## while keeping echoes_of_the_accord gated until KindleMuseum visit / 1+ Accord Seal (zero cutscene pile-up).
	if GameState == null:
		return false
	return GameState.rift_capacitor_shattered and get_step(STORY_FRACTURED_SKY) == 0 and (not GameState.ginkgo_postgame_radio_seen)


func try_trigger_fractured_sky_radio(player: Node = null, options: Dictionary = {}) -> Dictionary:
	## Post-credits Prof. Buckland Field-Radio opener:
	##   1. Guards: rift_capacitor_shattered == true AND side_story_progress["fractured_sky"] == 0
	##   2. Locks player input, pops Gen 5 "!" emote + plays field_radio_ring (0.50s)
	##   3. Plays 4-line PROF. BUCKLAND (RADIO) carved-bronze dialogue with ginkgo_radio portrait
	##   4. Plays field_radio_hangup, advances fractured_sky -> 1, shows carved-bronze banner
	##      ("NEW SIDE STORY — THE FRACTURED SKY" / "Meet Prof. Buckland at Caldera Observatory")
	##   5. Cleanly unlocks player input!
	if GameState == null or not GameState.rift_capacitor_shattered:
		return { "ok": false, "reason": "capacitor_intact" }
	if get_step(STORY_FRACTURED_SKY) != 0 and not bool(options.get("force", false)):
		return { "ok": false, "reason": "already_started" }

	var fast := bool(options.get("fast_mode", false))
	var ring_wait := 0.12 if fast else 0.50
	if is_instance_valid(player) and player.has_method("set_input_locked"):
		player.call("set_input_locked", true)
	if SyndicateStoryDirector != null:
		SyndicateStoryDirector._set_all_players_locked(player, true)

	# Gen 5 "!" emote + field-radio ring
	if is_instance_valid(player):
		if player.has_method("show_pixel_emote"):
			player.call("show_pixel_emote", "exclamation", 0.55)
		elif SyndicateStoryDirector != null:
			SyndicateStoryDirector._spawn_pixel_emote(player, "exclamation", 0.55)
	if SyndicateStoryDirector != null:
		SyndicateStoryDirector._play_assist_sfx("field_radio_ring")
	if is_inside_tree():
		await get_tree().create_timer(ring_wait).timeout

	var beat: Dictionary = SyndicateStoryDirector.get_story_beat("postgame_ginkgo_radio") if SyndicateStoryDirector != null else {}
	var lines: Array = (beat.get("dialogue", []) as Array).duplicate(true)
	if lines.is_empty():
		lines = [
			{ "speaker": "PROF. VON VALENCIUS (RADIO)", "portrait": "ginkgo_radio", "text": "Kzzht—there you are! First off, congratulations. Warden Monty already sent word—you stopped Chief Engineer Briggs and calmed the caldera." },
			{ "speaker": "PROF. VON VALENCIUS (RADIO)", "portrait": "ginkgo_radio", "text": "I wish I could let you rest, but when Briggs's Grand Synchronizer blew, it punched a jagged violet-gold tear straight into the sky." },
			{ "speaker": "PROF. VON VALENCIUS (RADIO)", "portrait": "ginkgo_radio", "text": "Our sensors at Caldera Observatory are going haywire—unknown bio-signatures are spilling out of the breach. Rory is already holding the perimeter." },
			{ "speaker": "PROF. VON VALENCIUS (RADIO)", "portrait": "ginkgo_radio", "text": "Bring your strongest squad to Caldera Observatory when you're ready. I'll have experimental Beast Orbs waiting for you." },
		]
	if SyndicateStoryDirector != null:
		await SyndicateStoryDirector._play_dialogue_lines(lines, float(options.get("line_hold_sec", 0.10)), bool(options.get("pin_dialogue", false)), fast)
		SyndicateStoryDirector._play_assist_sfx("field_radio_hangup")

	GameState.ginkgo_postgame_radio_seen = true
	GameState.set_flag("postgame_ginkgo_radio_received", true)
	advance_step(STORY_FRACTURED_SKY, 1, false, false, bool(options.get("auto_save", false)))

	# Carved-bronze quest toast banner
	show_side_story_banner(
		STORY_FRACTURED_SKY,
		str(beat.get("banner_title", "SKY ANOMALY — THE FRACTURED SKY")),
		str(beat.get("banner_subtitle", "Meet Prof. von Valencius at Caldera Observatory")),
		"ANOMALY",
		false,
		0.0 if bool(options.get("pin_banner", false)) else 3.6
	)
	if SyndicateStoryDirector != null:
		SyndicateStoryDirector.postgame_radio_call_triggered.emit(lines)
		SyndicateStoryDirector._set_all_players_locked(player, false)
	if is_instance_valid(player) and player.has_method("set_input_locked"):
		player.call("set_input_locked", false)

	return {
		"ok": true,
		"story_id": STORY_FRACTURED_SKY,
		"step": get_step(STORY_FRACTURED_SKY),
		"destination_scene": "res://scenes/pois/WorldhearthObservatory.tscn",
		"dialogue": lines,
		"echoes_gated": not can_trigger_orin_museum_dispatch(),
	}


func trigger_postgame_ginkgo_radio(scene_node: Node = null, options: Dictionary = {}) -> Dictionary:
	return await try_trigger_fractured_sky_radio(scene_node, options)


func can_trigger_fractured_sky_opening() -> bool:
	if not is_post_act3():
		return false
	var step := get_step(STORY_FRACTURED_SKY)
	if step == 0:
		return true
	# Also allow Observatory skylight opening & 5x Beast Orb handoff right after the post-credits radio set step == 1!
	return step == 1 and GameState != null and not bool(GameState.side_story_meta.get("observatory_opening_orbs_granted", false))


func trigger_fractured_sky_opening(auto_save: bool = false, pin_banner: bool = false) -> Dictionary:
	## Observatory Skylight Breach Opener: Prof. Buckland grants 5x beast_orb + prepares Nihilego battle!
	if not is_post_act3():
		return { "ok": false, "reason": "pre_postgame" }
	var cur := get_step(STORY_FRACTURED_SKY)
	var def := get_story_def(STORY_FRACTURED_SKY)
	var granted_orbs: int = 0
	var already_granted := GameState != null and bool(GameState.side_story_meta.get("observatory_opening_orbs_granted", false))
	if cur <= 1 and not already_granted:
		if GameState != null:
			var orb_block: Dictionary = def.get("opening_orb_reward", {}) as Dictionary
			var item_id := str(orb_block.get("item_id", "beast_orb"))
			var qty := maxi(1, int(orb_block.get("qty", 5)))
			# The professor hands them over in the dialogue at the bottom of the screen.
			GameState.add_item(item_id, qty, false, false)
			GameState.side_story_meta["observatory_opening_orbs_granted"] = true
			granted_orbs = qty
		if cur == 0:
			advance_step(STORY_FRACTURED_SKY, 1, true, pin_banner, auto_save)
		elif auto_save and GameState != null:
			GameState.save_game()
	var bctx: Dictionary = ChronoRiftManager.build_ultra_beast_battle_context("nihilego", 70) if ChronoRiftManager != null else {}
	bctx["side_story_id"] = STORY_FRACTURED_SKY
	bctx["side_story_beat"] = "opening_nihilego"
	var dlgs: Array = ((def.get("dialogues", {}) as Dictionary).get("opening_ginkgo", []) as Array).duplicate(true)
	return {
		"ok": true,
		"step": get_step(STORY_FRACTURED_SKY),
		"granted_beast_orbs": granted_orbs,
		"dialogue": dlgs,
		"battle_context": bctx,
	}


func get_ultra_breaches_sealed() -> int:
	if GameState == null:
		return 0
	return maxi(0, int(GameState.side_story_meta.get("ultra_rift_breaches_sealed", 0)))


func is_free_select_ultra_rift_unlocked() -> bool:
	if GameState == null:
		return false
	return get_step(STORY_FRACTURED_SKY) >= 4 or bool(GameState.side_story_meta.get("free_select_ultra_rift", false))


func get_available_ultra_rift_pool() -> Array[String]:
	var def := get_story_def(STORY_FRACTURED_SKY)
	var step := get_step(STORY_FRACTURED_SKY)
	if step >= 4 or is_free_select_ultra_rift_unlocked():
		return ChronoRiftManager.get_all_ultra_beast_ids() if ChronoRiftManager != null else []
	var waves: Dictionary = def.get("waves", {}) as Dictionary
	var out: Array[String] = []
	for raw_w1 in (waves.get("wave_1", []) as Array):
		out.append(str(raw_w1).to_lower())
	if step >= 1:
		for raw_w2 in (waves.get("wave_2", []) as Array):
			var s := str(raw_w2).to_lower()
			if not out.has(s):
				out.append(s)
	return out


func record_ultra_rift_breach_sealed(species_id: String, auto_save: bool = false, pin_banner: bool = false) -> Dictionary:
	## Records a Wave 1 / Wave 2 Ultra Rift breach clear.
	## Once 3 breaches are sealed at Step 1 -> advances to Step 2, triggers Rival Rory gifting Lv.60 Poipole,
	## and spawns the summit Guzzlord breach boss!
	var step := get_step(STORY_FRACTURED_SKY)
	if step < 1 or GameState == null:
		return { "ok": false, "reason": "story_not_started", "step": step }

	var sealed: int = get_ultra_breaches_sealed() + 1
	GameState.side_story_meta["ultra_rift_breaches_sealed"] = sealed
	var def := get_story_def(STORY_FRACTURED_SKY)
	var req_cnt: int = maxi(1, int(def.get("required_breaches_for_vex", 3)))

	var res := {
		"ok": true,
		"species_id": species_id.strip_edges().to_lower(),
		"breaches_sealed": sealed,
		"step": step,
		"vex_triggered": false,
		"poipole_gift": {},
		"dialogue": [],
		"summit_guzzlord_unlocked": step >= 2,
	}

	if step == 1 and sealed >= req_cnt:
		var gift_spec: Dictionary = def.get("vex_gift", {}) as Dictionary
		var p_lv: int = int(gift_spec.get("level", 60))
		var poipole := GameState.create_creature("poipole", p_lv)
		poipole["ability"] = str(gift_spec.get("ability_id", "beast_boost"))
		poipole["ability_id"] = str(gift_spec.get("ability_id", "beast_boost"))
		if gift_spec.get("moves") is Array and not (gift_spec["moves"] as Array).is_empty():
			poipole["moves"] = (gift_spec["moves"] as Array).duplicate()
		var gift_res := GameState.gift_creature_to_party_or_box(poipole, false)
		GameState.side_story_meta["vex_poipole_pending_dialogue"] = true
		advance_step(STORY_FRACTURED_SKY, 2, true, pin_banner, auto_save)
		res["step"] = 2
		res["vex_triggered"] = true
		res["poipole_gift"] = gift_res
		res["summit_guzzlord_unlocked"] = true
		res["dialogue"] = ((def.get("dialogues", {}) as Dictionary).get("vex_poipole_gift", []) as Array).duplicate(true)
	elif auto_save:
		GameState.save_game()
	return res


func start_guzzlord_summit_boss(auto_save: bool = false, pin_banner: bool = false) -> Dictionary:
	## Step 2 -> 3: Spawns & initiates the summit Lv. 75 Guzzlord breach boss!
	var step := get_step(STORY_FRACTURED_SKY)
	if step < 2:
		return { "ok": false, "reason": "summit_locked", "step": step }
	var def := get_story_def(STORY_FRACTURED_SKY)
	if step == 2:
		advance_step(STORY_FRACTURED_SKY, 3, true, pin_banner, auto_save)
	var boss_spec: Dictionary = def.get("summit_boss", {}) as Dictionary
	var b_lv: int = int(boss_spec.get("level", 75))
	var bctx: Dictionary = ChronoRiftManager.build_ultra_beast_battle_context("guzzlord", b_lv) if ChronoRiftManager != null else {}
	bctx["side_story_id"] = STORY_FRACTURED_SKY
	bctx["side_story_beat"] = "summit_guzzlord"
	bctx["is_summit_boss"] = true
	return {
		"ok": true,
		"step": get_step(STORY_FRACTURED_SKY),
		"dialogue": ((def.get("dialogues", {}) as Dictionary).get("guzzlord_summit", []) as Array).duplicate(true),
		"battle_context": bctx,
	}


func complete_guzzlord_summit_boss(auto_save: bool = false, pin_banner: bool = false) -> Dictionary:
	## Step 3 -> 4 (Complete): Unlocks free-select Ultra Rift hunting, awards 15 Relic Shards + Trophy Room plaque!
	var step := get_step(STORY_FRACTURED_SKY)
	if step < 2 or GameState == null:
		return { "ok": false, "reason": "guzzlord_not_active", "step": step }
	var def := get_story_def(STORY_FRACTURED_SKY)
	var rewards_cfg: Dictionary = def.get("completion_rewards", {}) as Dictionary
	var first_clear := step < 4
	var shards_awarded: int = 0
	var plaque_data: Dictionary = {}
	if first_clear:
		if not bool(GameState.side_story_meta.get("fractured_sky_rewards_granted", false)):
			shards_awarded = int(rewards_cfg.get("relic_shards", 15))
			if shards_awarded > 0:
				GameState.add_relic_shards(shards_awarded, false)
			GameState.side_story_meta["fractured_sky_rewards_granted"] = true
		GameState.side_story_meta["free_select_ultra_rift"] = true
		GameState.side_story_meta["fractured_sky_climax_pending"] = true
		var pid := str(rewards_cfg.get("trophy_plaque_id", "plaque_side_fractured_sky"))
		var ptitle := str(rewards_cfg.get("trophy_plaque_title", "THE FRACTURED SKY — ULTRA RIFT SEALER"))
		GameState.record_side_story_plaque(STORY_FRACTURED_SKY, ptitle, "guzzlord", false)
		plaque_data = GameState.anomaly_trophies.get(pid, {}) as Dictionary
		advance_step(STORY_FRACTURED_SKY, 4, true, pin_banner, auto_save)
		var out_rewards := {
			"relic_shards": shards_awarded,
			"trophy_plaque_id": pid,
			"trophy_plaque": plaque_data,
			"plaque_record": GameState.get_side_story_plaque_record(STORY_FRACTURED_SKY),
			"free_select_ultra_rift": true,
		}
		side_story_completed.emit(STORY_FRACTURED_SKY, out_rewards)
		return {
			"ok": true,
			"step": 4,
			"first_clear": true,
			"rewards": out_rewards,
			"dialogue": ((def.get("dialogues", {}) as Dictionary).get("completion_ginkgo", []) as Array).duplicate(true),
		}
	return { "ok": true, "step": 4, "first_clear": false, "rewards": {}, "dialogue": [] }


func has_pending_vex_poipole_dialogue() -> bool:
	return GameState != null and bool(GameState.side_story_meta.get("vex_poipole_pending_dialogue", false))


func consume_pending_vex_poipole_dialogue() -> Array:
	if not has_pending_vex_poipole_dialogue():
		return []
	GameState.side_story_meta["vex_poipole_pending_dialogue"] = false
	var def := get_story_def(STORY_FRACTURED_SKY)
	return ((def.get("dialogues", {}) as Dictionary).get("vex_poipole_gift", []) as Array).duplicate(true)


func has_pending_fractured_sky_climax() -> bool:
	return GameState != null and bool(GameState.side_story_meta.get("fractured_sky_climax_pending", false))


func has_pending_echoes_accord_climax() -> bool:
	return GameState != null and bool(GameState.side_story_meta.get("echoes_accord_climax_pending", false))


func play_fractured_sky_climax(
	player: Node,
	ginkgo: Node,
	vex: Node,
	sky_rift: ObservatorySkyRift,
	camera: Node,
	options: Dictionary = {}
) -> Dictionary:
	## Post-Guzzlord Caldera Observatory Climax Cutscene (fractured_sky -> Step 4):
	##   Beat 1 (Post-Battle Breather): Rory + Prof. Buckland reverse the amber-dish polarity.
	##   Beat 2 (Sealing the Sky Tear): Camera pans upward to the dome skylight, fires the
	##          golden-white-cyan aura_pillar resonance beam, snaps ObservatorySkyRift shut via
	##          seal_sky_rift(), chimes clear skies, pans camera back, and resolves with Rory's
	##          Kindle Museum Trophy Wing callout.
	##   Persistence: Sets fractured_sky = 4, awards +15 Relic Shards, snapshots finishing party
	##          & completion playtime into GameState.side_story_plaque_records["fractured_sky"],
	##          mounts the Kindle Museum Trophy Wing plaque, and shows the carved-bronze
	##          "SIDE STORY COMPLETE — THE FRACTURED SKY" banner!
	if GameState == null:
		return { "ok": false, "reason": "no_game_state" }
	var climax_pending := bool(GameState.side_story_meta.get("fractured_sky_climax_pending", false))
	if int(GameState.side_story_progress.get(STORY_FRACTURED_SKY, 0)) >= 4 and not climax_pending and not bool(options.get("force", false)):
		return { "ok": false, "reason": "already_completed", "step": 4 }
	# Keep the skylight visible until the resonance beam reaches it.
	var scene_host: Node = options.get("scene_node", null) as Node
	if not is_instance_valid(scene_host) and is_instance_valid(player):
		scene_host = player.get_parent()
	if is_instance_valid(player) and player.has_method("set_input_locked"):
		player.call("set_input_locked", true)
	if SyndicateStoryDirector != null:
		SyndicateStoryDirector._set_all_players_locked(scene_host, true)

	if is_instance_valid(ginkgo) and "visible" in ginkgo:
		ginkgo.set("visible", true)
	if is_instance_valid(vex) and "visible" in vex:
		vex.set("visible", true)

	var hold := float(options.get("line_hold_sec", 0.08))
	var fast := bool(options.get("fast_mode", false))
	var t_scale := 0.35 if fast else 1.0
	var is_2d_cam := camera is Camera2D and is_instance_valid(camera)
	var is_3d_cam := camera is Camera3D and is_instance_valid(camera)

	# --- BEAT 1: POST-BATTLE BREATHER ---
	var beat1_lines: Array = [
		{ "speaker": "RIVAL RORY", "text": "It got as far as the weather vane. You just saved the whole dome. If anyone asks, we both had it under control." },
		{ "speaker": "PROF. VON VALENCIUS", "text": "Incredible! With the apex signature contained, the rift's pull is finally dropping—but the tear won't close on its own." },
		{ "speaker": "PROF. VON VALENCIUS", "text": "I've reversed the observatory's amber-dish polarity. Rory, hold the power shunt—and you, step up to the focus plate!" },
	]
	if SyndicateStoryDirector != null:
		await SyndicateStoryDirector._play_dialogue_lines(beat1_lines, hold, false, fast)

	# --- BEAT 2: SEALING THE SKY TEAR ---
	var orig_cam_off_2d := (camera as Camera2D).offset if is_2d_cam else Vector2.ZERO
	var orig_cam_pos_3d := (camera as Camera3D).position if is_3d_cam else Vector3.ZERO
	var orig_cam_rot_3d := (camera as Camera3D).rotation_degrees if is_3d_cam else Vector3.ZERO
	if is_2d_cam:
		var cam_tw := create_tween()
		cam_tw.tween_property(camera, "offset", orig_cam_off_2d + Vector2(0.0, -36.0), 0.50 * t_scale).set_trans(Tween.TRANS_SINE)
		await cam_tw.finished
	elif is_3d_cam:
		var cam3_tw := create_tween().set_parallel(true)
		cam3_tw.tween_property(camera, "position", orig_cam_pos_3d + Vector3(0.0, 0.55, 0.35), 0.50 * t_scale).set_trans(Tween.TRANS_SINE)
		cam3_tw.tween_property(camera, "rotation_degrees:x", orig_cam_rot_3d.x + 8.5, 0.50 * t_scale).set_trans(Tween.TRANS_SINE)
		await cam3_tw.finished

	# Amber-dish resonance pulse + collapse the persistent sky tear
	if SyndicateStoryDirector != null:
		SyndicateStoryDirector._play_assist_sfx("observatory_dish_seal")

	var rift_screen_pos := Vector2(192.0, 32.0)
	if is_instance_valid(sky_rift):
		rift_screen_pos = sky_rift.global_position
	var ginkgo_screen_pos := Vector2(150.0, 152.0)
	if ginkgo is Node2D and is_instance_valid(ginkgo):
		ginkgo_screen_pos = (ginkgo as Node2D).global_position + Vector2(0.0, -16.0)
	elif SyndicateStoryDirector != null:
		ginkgo_screen_pos = SyndicateStoryDirector._project_node_to_vfx_screen(ginkgo, camera, Vector2(150.0, 152.0))

	# Anchor the upward aura_pillar right below the sky rift so the golden-cyan pillar blasts cleanly through the tear!
	var beam_anchor := Vector2(rift_screen_pos.x, maxf(rift_screen_pos.y + 84.0, 116.0))
	var vfx_host: Node = scene_host if is_instance_valid(scene_host) else self
	var hold_beam := float(options.get("hold_beam_sec", 0.12))
	if is_instance_valid(vfx_host):
		MesozoicVFXManager.play_archetype_vfx(
			"aura_pillar",
			[Color("#FFBE3B"), Color("#FFF6C4"), Color("#63E2FF")],
			ginkgo_screen_pos,
			beam_anchor,
			vfx_host,
			hold_beam,
			false
		)

	# Let the aura_pillar Stage 1 ring build and Stage 2 golden-cyan column ignite right onto the sky tear
	var pre_seal_wait := 0.56 if not fast else 0.54
	if is_inside_tree():
		await get_tree().create_timer(pre_seal_wait).timeout

	var peak_cb: Variant = options.get("on_seal_beam_peak", null)
	if peak_cb is Callable and (peak_cb as Callable).is_valid():
		await (peak_cb as Callable).call()

	# Also collapse any 3D skylight rift mesh in parallel if present on WorldhearthObservatory
	var on_collapse_3d: Variant = options.get("on_collapse_3d_rift", null)
	if on_collapse_3d is Callable and (on_collapse_3d as Callable).is_valid():
		(on_collapse_3d as Callable).call()

	GameState.side_story_meta["fractured_sky_climax_pending"] = false
	if is_instance_valid(sky_rift) and sky_rift.has_method("seal_sky_rift"):
		await sky_rift.seal_sky_rift()

	if SyndicateStoryDirector != null:
		SyndicateStoryDirector._play_assist_sfx("sky_rift_sealed_chime")
	if is_inside_tree():
		await get_tree().create_timer(0.35 * t_scale).timeout

	# Pan camera cleanly back to player
	if is_2d_cam:
		var cam_back := create_tween()
		cam_back.tween_property(camera, "offset", orig_cam_off_2d, 0.45 * t_scale).set_trans(Tween.TRANS_SINE)
		await cam_back.finished
	elif is_3d_cam:
		var cam3_back := create_tween().set_parallel(true)
		cam3_back.tween_property(camera, "position", orig_cam_pos_3d, 0.45 * t_scale).set_trans(Tween.TRANS_SINE)
		cam3_back.tween_property(camera, "rotation_degrees:x", orig_cam_rot_3d.x, 0.45 * t_scale).set_trans(Tween.TRANS_SINE)
		await cam3_back.finished

	var beat3_lines: Array = [
		{ "speaker": "RIVAL RORY", "text": "Huh. You can see the stars again. I forgot how many there were." },
		{ "speaker": "PROF. VON VALENCIUS", "text": "The receiver held on to all eleven signals. Press [R] here to choose an Ultra Beast. The little crosses mark the ones you’ve caught." },
		{ "speaker": "PROF. VON VALENCIUS", "text": "Wait. That gold streak isn’t a star. It ends at Megalo Tower. In Galvona, follow Necrozma under Legendary habitats in your Field Kit." },
		{ "speaker": "RIVAL RORY", "text": "Basil saved you a spot in the Trophy Wing at Kindle Museum. Central Station, east tower. Try to look surprised." },
	]
	if SyndicateStoryDirector != null:
		await SyndicateStoryDirector._play_dialogue_lines(beat3_lines, hold, false, fast)

	# --- PERSIST COMPLETION, TROPHY SNAPSHOT & REWARDS ---
	var old_step: int = get_step(STORY_FRACTURED_SKY)
	GameState.side_story_progress[STORY_FRACTURED_SKY] = 4
	GameState.side_story_meta["free_select_ultra_rift"] = true
	if not bool(GameState.side_story_meta.get("fractured_sky_rewards_granted", false)):
		GameState.add_relic_shards(15, false)
		GameState.side_story_meta["fractured_sky_rewards_granted"] = true

	var def := get_story_def(STORY_FRACTURED_SKY)
	var rewards_cfg: Dictionary = def.get("completion_rewards", {}) as Dictionary
	var pid := str(rewards_cfg.get("trophy_plaque_id", "plaque_side_fractured_sky"))
	var ptitle := str(rewards_cfg.get("trophy_plaque_title", "THE FRACTURED SKY — ULTRA RIFT SEALER"))
	var plaque_rec := GameState.record_side_story_plaque(STORY_FRACTURED_SKY, ptitle, "guzzlord", bool(options.get("auto_save", false)))

	if old_step != 4:
		side_story_step_changed.emit(STORY_FRACTURED_SKY, old_step, 4)

	show_side_story_banner(
		STORY_FRACTURED_SKY,
		"THE FRACTURED SKY — SEALED",
		"+15 Relic Shards & Trophy Room Plaque Unlocked",
		"COMPLETE",
		true,
		0.0 if bool(options.get("pin_banner", false)) else 3.8
	)

	var out_rewards := {
		"relic_shards": 15,
		"trophy_plaque_id": pid,
		"plaque_record": plaque_rec,
		"free_select_ultra_rift": true,
	}
	var charm_ready_fs: bool = GameState.can_unlock_shiny_charm(PaleodexDB.get_total_species_count())
	out_rewards["shiny_charm_ready"] = charm_ready_fs
	side_story_completed.emit(STORY_FRACTURED_SKY, out_rewards)

	if is_instance_valid(player) and player.has_method("set_input_locked"):
		player.call("set_input_locked", false)
	if SyndicateStoryDirector != null:
		SyndicateStoryDirector._set_all_players_locked(scene_host, false)

	return {
		"ok": true,
		"step": 4,
		"relic_shards_awarded": 15,
		"plaque_record": plaque_rec,
		"rift_sealed": (not is_instance_valid(sky_rift)) or (not sky_rift.is_rift_active()),
		"banner_title": "THE FRACTURED SKY — SEALED",
		"banner_subtitle": "+15 Relic Shards & Trophy Room Plaque Unlocked",
	}


# ==============================================================================
# QUEST 2: ECHOES OF THE ACCORD (CHRONO-RIFT — KindleMuseum & ObsidianOssuary)
# ==============================================================================

func can_trigger_orin_museum_dispatch() -> bool:
	if GameState == null:
		return false
	return get_step(STORY_ECHOES_ACCORD) == 0 and GameState.get_accord_fusion_seal_count() >= 1


func is_orin_at_ossuary() -> bool:
	if GameState == null:
		return false
	return get_step(STORY_ECHOES_ACCORD) >= 1 or bool(GameState.side_story_meta.get("orin_at_ossuary", false))


func is_chrono_rift_archway_active() -> bool:
	return get_step(STORY_ECHOES_ACCORD) >= 1


func get_calibrated_rift_tiers() -> Array[String]:
	var out: Array[String] = []
	if GameState == null:
		return out
	var raw: Variant = GameState.side_story_meta.get("calibrated_rift_tiers", [])
	if raw is Array:
		for t in (raw as Array):
			var s := str(t).strip_edges().to_lower()
			if not s.is_empty() and not out.has(s):
				out.append(s)
	return out


func is_rift_tier_unlocked(tier_id: String) -> bool:
	var tid := tier_id.strip_edges().to_lower()
	var step := get_step(STORY_ECHOES_ACCORD)
	var cals := get_calibrated_rift_tiers()
	match tid:
		"tectonic_rift":
			return step >= 1
		"sky_storm_rift":
			return step >= 2 or cals.has("tectonic_rift")
		"sylvan_guardian_rift":
			return step >= 3 or cals.has("sky_storm_rift")
		"cosmic_crown_rift":
			return step >= 3 or cals.has("sylvan_guardian_rift")
		"corrupted_rift":
			return step >= 4
		"canon_domains_rift":
			return step >= 1 or (GameState != null and (bool(GameState.get_flag("champion_defeated", false)) or bool(GameState.is_prime_sovereign)))
		_:
			return false


func get_next_calibratable_tier() -> String:
	var cals := get_calibrated_rift_tiers()
	for tid in ["tectonic_rift", "sky_storm_rift", "sylvan_guardian_rift"]:
		if is_rift_tier_unlocked(tid) and not cals.has(tid):
			return tid
	return ""


func trigger_orin_museum_dispatch(auto_save: bool = false, pin_banner: bool = false) -> Dictionary:
	## Step 0 -> 1: Speaking with Archivist Basil after earning 1+ Accord Fusion Seal
	## sends him to ObsidianOssuary.tscn, activates the Chrono-Rift Archway, and unlocks Tectonic Rift!
	if GameState == null:
		return { "ok": false, "reason": "no_game_state" }
	if GameState.get_accord_fusion_seal_count() < 1:
		return { "ok": false, "reason": "missing_accord_seal", "seals": 0 }
	var def := get_story_def(STORY_ECHOES_ACCORD)
	var first_dispatch := get_step(STORY_ECHOES_ACCORD) == 0
	if first_dispatch:
		GameState.side_story_meta["orin_at_ossuary"] = true
		advance_step(STORY_ECHOES_ACCORD, 1, true, pin_banner, auto_save)
		rift_tier_unlocked.emit("tectonic_rift")
	return {
		"ok": true,
		"first_dispatch": first_dispatch,
		"step": get_step(STORY_ECHOES_ACCORD),
		"unlocked_tier": "tectonic_rift",
		"orin_at_ossuary": true,
		"dialogue": ((def.get("dialogues", {}) as Dictionary).get("orin_museum_dispatch", []) as Array).duplicate(true),
	}


func complete_tier_calibration(tier_id: String, auto_save: bool = false, pin_banner: bool = false) -> Dictionary:
	## Completes a tier's short shrine calibration event with Archivist Basil (2-3 lore lines),
	## sequentially unlocking Sky & Storm -> Sylvan & Guardian -> Cosmic & Crown (Steps 1 -> 2 -> 3)!
	var tid := tier_id.strip_edges().to_lower()
	if GameState == null or not is_rift_tier_unlocked(tid):
		return { "ok": false, "reason": "tier_not_unlocked", "tier_id": tid }
	var def := get_story_def(STORY_ECHOES_ACCORD)
	var cal_map: Dictionary = ((def.get("dialogues", {}) as Dictionary).get("tier_calibrations", {}) as Dictionary)
	if not cal_map.has(tid):
		return { "ok": false, "reason": "no_calibration_for_tier", "tier_id": tid }

	var spec: Dictionary = cal_map[tid] as Dictionary
	var unlock_next := str(spec.get("unlocks_tier", "")).strip_edges().to_lower()
	var target_step: int = int(spec.get("target_step", 2))
	var cals := get_calibrated_rift_tiers()
	var newly_calibrated := not cals.has(tid)
	if newly_calibrated:
		cals.append(tid)
		GameState.side_story_meta["calibrated_rift_tiers"] = cals
		var old_step := get_step(STORY_ECHOES_ACCORD)
		if target_step > old_step:
			advance_step(STORY_ECHOES_ACCORD, target_step, true, pin_banner, auto_save)
		else:
			# Still fire carved-bronze Side Story Updated banner when Sylvan & Guardian unlocks mid-Step 2!
			var btitle := str(def.get("banner_title", "ECHOES OF THE ACCORD"))
			var unlocked_label := unlock_next.replace("_", " ").to_upper()
			show_side_story_banner(STORY_ECHOES_ACCORD, btitle, "%s UNLOCKED IN CHRONO-RIFT ARCHWAY!" % unlocked_label, "STEP %d/4" % old_step, false, 0.0 if pin_banner else 3.4)
			if auto_save:
				GameState.save_game()
		if not unlock_next.is_empty():
			rift_tier_unlocked.emit(unlock_next)

	return {
		"ok": true,
		"newly_calibrated": newly_calibrated,
		"calibrated_tier": tid,
		"unlocked_tier": unlock_next,
		"step": get_step(STORY_ECHOES_ACCORD),
		"dialogue": (spec.get("lines", []) as Array).duplicate(true),
	}


func is_accord_lore_tablet_unlocked() -> bool:
	if GameState == null:
		return false
	return get_step(STORY_ECHOES_ACCORD) >= 4 or bool(GameState.side_story_meta.get("accord_lore_tablet_unlocked", false))


func get_accord_lore_tablet_data() -> Dictionary:
	var def := get_story_def(STORY_ECHOES_ACCORD)
	var rcfg: Dictionary = def.get("completion_rewards", {}) as Dictionary
	return {
		"unlocked": is_accord_lore_tablet_unlocked(),
		"title": str(rcfg.get("accord_tablet_title", "THE FINAL ACCORD TABLET")),
		"text": str(rcfg.get("accord_tablet_text", "")),
	}


func complete_eternatus_encounter(auto_save: bool = false, pin_banner: bool = false) -> Dictionary:
	## Step 3 -> 4 (Complete): Defeating/catching Eternatus in Cosmic & Crown Rift completes Echoes of the Accord,
	## unlocks Basil's Final Accord Lore Tablet, and awards 20 Relic Shards!
	if GameState == null or not is_rift_tier_unlocked("cosmic_crown_rift"):
		return { "ok": false, "reason": "cosmic_crown_locked", "step": get_step(STORY_ECHOES_ACCORD) }
	var def := get_story_def(STORY_ECHOES_ACCORD)
	var rcfg: Dictionary = def.get("completion_rewards", {}) as Dictionary
	var first_clear := get_step(STORY_ECHOES_ACCORD) < 4
	if first_clear:
		var shards: int = 0
		if not bool(GameState.side_story_meta.get("echoes_accord_rewards_granted", false)):
			shards = int(rcfg.get("relic_shards", 20))
			if shards > 0:
				GameState.add_relic_shards(shards, false)
			GameState.side_story_meta["echoes_accord_rewards_granted"] = true
		GameState.side_story_meta["accord_lore_tablet_unlocked"] = true
		GameState.side_story_meta["chrono_archway_stabilized"] = true
		GameState.side_story_meta["echoes_accord_climax_pending"] = true
		GameState.record_side_story_plaque(STORY_ECHOES_ACCORD, "ECHOES OF THE ACCORD — CHRONO-LOOM KEEPER", "eternatus", false)
		advance_step(STORY_ECHOES_ACCORD, 4, true, pin_banner, auto_save)
		rift_tier_unlocked.emit("corrupted_rift")
		var out_rewards := {
			"relic_shards": shards,
			"accord_lore_tablet_unlocked": true,
			"accord_tablet": get_accord_lore_tablet_data(),
			"plaque_record": GameState.get_side_story_plaque_record(STORY_ECHOES_ACCORD),
			"corrupted_rift_unlocked": true,
		}
		side_story_completed.emit(STORY_ECHOES_ACCORD, out_rewards)
		return {
			"ok": true,
			"step": 4,
			"first_clear": true,
			"rewards": out_rewards,
			"dialogue": ((def.get("dialogues", {}) as Dictionary).get("orin_completion", []) as Array).duplicate(true),
		}
	return { "ok": true, "step": 4, "first_clear": false, "rewards": {}, "dialogue": [] }


func play_echoes_of_the_accord_climax(
	player: Node,
	orin: Node,
	chrono_archway: Node,
	camera: Node,
	options: Dictionary = {}
) -> Dictionary:
	## Post-Eternatus Bone Cathedral Climax Cutscene (echoes_of_the_accord -> Step 4):
	##   Beat 1 (The Chrono-Loom Settles): Archivist Basil reflects on the Accord, camera pans
	##          to the Chrono-Rift Archway, fires the cyan-white-gold aura_pillar stabilization
	##          pulse, shifts the archway into stabilized harmonic glow (set_stabilized_visual),
	##          and pans back.
	##   Beat 2 (Museum Plaque & Corrupted Rift Tease): Basil unveils the West Alcove Kindle
	##          Museum plaque & reveals the newly exposed deeper Corrupted Rift tier!
	##   Persistence: Sets echoes_of_the_accord = 4, awards the configured Relic Shards, unlocks Corrupted
	##          Rift + Final Accord Lore Tablet, snapshots finishing party & completion playtime
	##          into GameState.side_story_plaque_records["echoes_of_the_accord"], and displays
	##          the carved-bronze "SIDE STORY COMPLETE — ECHOES OF THE ACCORD" banner!
	if GameState == null:
		return { "ok": false, "reason": "no_game_state" }
	var climax_pending := bool(GameState.side_story_meta.get("echoes_accord_climax_pending", false))
	if int(GameState.side_story_progress.get(STORY_ECHOES_ACCORD, 0)) >= 4 and not climax_pending and not bool(options.get("force", false)):
		return { "ok": false, "reason": "already_completed", "step": 4 }
	GameState.side_story_meta["echoes_accord_climax_pending"] = false

	var scene_host: Node = options.get("scene_node", null) as Node
	if not is_instance_valid(scene_host) and is_instance_valid(player):
		scene_host = player.get_parent()
	if is_instance_valid(player) and player.has_method("set_input_locked"):
		player.call("set_input_locked", true)
	if SyndicateStoryDirector != null:
		SyndicateStoryDirector._set_all_players_locked(scene_host, true)

	if is_instance_valid(orin) and "visible" in orin:
		orin.set("visible", true)
	if is_instance_valid(chrono_archway) and "visible" in chrono_archway:
		chrono_archway.set("visible", true)

	var hold := float(options.get("line_hold_sec", 0.08))
	var fast := bool(options.get("fast_mode", false))
	var t_scale := 0.35 if fast else 1.0
	var is_2d_cam := camera is Camera2D and is_instance_valid(camera)
	var is_3d_cam := camera is Camera3D and is_instance_valid(camera)

	# --- BEAT 1: THE CHRONO-LOOM SETTLES ---
	var beat1_lines: Array = [
		{ "speaker": "ARCHIVIST BASIL", "text": "Remarkable... The Chrono-Loom is steady. Even an apex distortion like Eternatus couldn't break your stride." },
		{ "speaker": "ARCHIVIST BASIL", "text": "For centuries, we thought the Accord was a cage built to lock the old eras away from the new." },
	]
	if SyndicateStoryDirector != null:
		await SyndicateStoryDirector._play_dialogue_lines(beat1_lines, hold, false, fast)

	var orig_cam_off_2d := (camera as Camera2D).offset if is_2d_cam else Vector2.ZERO
	var orig_cam_pos_3d := (camera as Camera3D).position if is_3d_cam else Vector3.ZERO
	var orig_cam_rot_3d := (camera as Camera3D).rotation_degrees if is_3d_cam else Vector3.ZERO
	if is_2d_cam:
		var cam_tw := create_tween()
		cam_tw.tween_property(camera, "offset", orig_cam_off_2d + Vector2(0.0, -24.0), 0.45 * t_scale).set_trans(Tween.TRANS_SINE)
		await cam_tw.finished
	elif is_3d_cam:
		var cam3_tw := create_tween().set_parallel(true)
		cam3_tw.tween_property(camera, "position", orig_cam_pos_3d + Vector3(1.15, 0.35, -0.55), 0.45 * t_scale).set_trans(Tween.TRANS_SINE)
		cam3_tw.tween_property(camera, "rotation_degrees:y", orig_cam_rot_3d.y - 7.0, 0.45 * t_scale).set_trans(Tween.TRANS_SINE)
		await cam3_tw.finished

	# Cyan-gold harmonic stabilization pulse on the archway
	if SyndicateStoryDirector != null:
		SyndicateStoryDirector._play_assist_sfx("chrono_loom_stabilize")

	var orin_vfx_pos := Vector2(215.0, 134.0)
	if orin is Node2D and is_instance_valid(orin):
		orin_vfx_pos = (orin as Node2D).global_position + Vector2(0.0, -16.0)
	elif SyndicateStoryDirector != null:
		orin_vfx_pos = SyndicateStoryDirector._project_node_to_vfx_screen(orin, camera, Vector2(215.0, 134.0))

	var archway_vfx_pos := Vector2(262.0, 118.0)
	if chrono_archway is Node2D and is_instance_valid(chrono_archway):
		archway_vfx_pos = (chrono_archway as Node2D).global_position
	elif SyndicateStoryDirector != null:
		archway_vfx_pos = SyndicateStoryDirector._project_node_to_vfx_screen(chrono_archway, camera, Vector2(262.0, 118.0))

	var vfx_host: Node = scene_host if is_instance_valid(scene_host) else self
	var hold_beam := float(options.get("hold_beam_sec", 0.14))
	if is_instance_valid(vfx_host):
		MesozoicVFXManager.play_archetype_vfx(
			"aura_pillar",
			[Color("#63E2FF"), Color("#FFF6C4"), Color("#FFBE3B")],
			orin_vfx_pos,
			archway_vfx_pos,
			vfx_host,
			hold_beam,
			false
		)

	var archway_stabilized := false
	if is_instance_valid(chrono_archway) and chrono_archway.has_method("set_stabilized_visual"):
		chrono_archway.call("set_stabilized_visual", true)
		archway_stabilized = true
	var stab_cb: Variant = options.get("on_stabilize_archway", null)
	if stab_cb is Callable and (stab_cb as Callable).is_valid():
		(stab_cb as Callable).call()
		archway_stabilized = true

	var stabilize_wait := 0.56 if not fast else 0.54
	if is_inside_tree():
		await get_tree().create_timer(stabilize_wait).timeout

	var peak_cb: Variant = options.get("on_stabilize_beam_peak", null)
	if peak_cb is Callable and (peak_cb as Callable).is_valid():
		await (peak_cb as Callable).call()

	# Pan camera back to player
	if is_2d_cam:
		var cam_back := create_tween()
		cam_back.tween_property(camera, "offset", orig_cam_off_2d, 0.40 * t_scale).set_trans(Tween.TRANS_SINE)
		await cam_back.finished
	elif is_3d_cam:
		var cam3_back := create_tween().set_parallel(true)
		cam3_back.tween_property(camera, "position", orig_cam_pos_3d, 0.40 * t_scale).set_trans(Tween.TRANS_SINE)
		cam3_back.tween_property(camera, "rotation_degrees:y", orig_cam_rot_3d.y, 0.40 * t_scale).set_trans(Tween.TRANS_SINE)
		await cam3_back.finished

	# --- BEAT 2: MUSEUM PLAQUE & CORRUPTED RIFT TEASE ---
	var beat2_lines: Array = [
		{ "speaker": "ARCHIVIST BASIL", "text": "The Accord is a bridge. As long as someone strong enough holds the reins, history doesn't have to tear the Kindle Isles apart." },
		{ "speaker": "ARCHIVIST BASIL", "text": "The four Chrono-Rift tiers are stabilized. I'll have your West Alcove plaque unveiled at the Kindle Museum by the time you return." },
		{ "speaker": "ARCHIVIST BASIL", "text": "One last thing—stabilizing the Loom exposed a deeper Corrupted Rift. If you ever want the ultimate test, the archway will be waiting." },
	]
	if SyndicateStoryDirector != null:
		await SyndicateStoryDirector._play_dialogue_lines(beat2_lines, hold, false, fast)

	# --- PERSIST COMPLETION, TROPHY SNAPSHOT & CORRUPTED RIFT UNLOCK ---
	var rewards: Dictionary = get_story_def(STORY_ECHOES_ACCORD).get("completion_rewards", {})
	var shard_count := int(rewards.get("relic_shards", 20))
	var subtitle := "+%d Relic Shards, Trophy Plaque & Corrupted Rift Unlocked" % shard_count
	var old_step: int = get_step(STORY_ECHOES_ACCORD)
	GameState.side_story_progress[STORY_ECHOES_ACCORD] = 4
	GameState.side_story_meta["accord_lore_tablet_unlocked"] = true
	GameState.side_story_meta["chrono_archway_stabilized"] = true
	if not bool(GameState.side_story_meta.get("echoes_accord_rewards_granted", false)):
		GameState.add_relic_shards(shard_count, false)
		GameState.side_story_meta["echoes_accord_rewards_granted"] = true

	var plaque_rec := GameState.record_side_story_plaque(
		STORY_ECHOES_ACCORD,
		"ECHOES OF THE ACCORD — CHRONO-LOOM KEEPER",
		"eternatus",
		bool(options.get("auto_save", false))
	)

	if old_step != 4:
		side_story_step_changed.emit(STORY_ECHOES_ACCORD, old_step, 4)
	rift_tier_unlocked.emit("corrupted_rift")

	show_side_story_banner(
		STORY_ECHOES_ACCORD,
		"ECHOES OF THE ACCORD — COMPLETE",
		subtitle,
		"COMPLETE",
		true,
		0.0 if bool(options.get("pin_banner", false)) else 3.8
	)

	var out_rewards := {
		"relic_shards": shard_count,
		"trophy_plaque_id": "plaque_side_echoes_of_the_accord",
		"plaque_record": plaque_rec,
		"corrupted_rift_unlocked": true,
		"accord_lore_tablet_unlocked": true,
	}
	var charm_ready_ea: bool = GameState.can_unlock_shiny_charm(PaleodexDB.get_total_species_count())
	out_rewards["shiny_charm_ready"] = charm_ready_ea
	side_story_completed.emit(STORY_ECHOES_ACCORD, out_rewards)

	if is_instance_valid(player) and player.has_method("set_input_locked"):
		player.call("set_input_locked", false)
	if SyndicateStoryDirector != null:
		SyndicateStoryDirector._set_all_players_locked(scene_host, false)

	return {
		"ok": true,
		"step": 4,
		"relic_shards_awarded": shard_count,
		"plaque_record": plaque_rec,
		"archway_stabilized": archway_stabilized,
		"corrupted_rift_unlocked": is_rift_tier_unlocked("corrupted_rift"),
		"banner_title": "ECHOES OF THE ACCORD — COMPLETE",
		"banner_subtitle": subtitle,
	}


# ==============================================================================
# QUEST 3: THE SUN-PLUME COVENANT (QUETZALQUAZA — Cycadia & Solar-Amber Ziggurat)
# ==============================================================================

func start_sun_plume_covenant(auto_save: bool = false, pin_banner: bool = false) -> Dictionary:
	## Step 0 -> 1: Speak with Sun-Chronicler Itzel in Cycadia.
	if GameState == null:
		return { "ok": false, "reason": "no_game_state" }
	var cur := get_step(STORY_SUN_PLUME)
	var def := get_story_def(STORY_SUN_PLUME)
	if cur < 1:
		advance_step(STORY_SUN_PLUME, 1, true, pin_banner, auto_save)
	if MissionManager != null and MissionManager.has_method("ensure_sun_plume_covenant_hint"):
		MissionManager.ensure_sun_plume_covenant_hint()
	var dlgs: Array = ((def.get("dialogues", {}) as Dictionary).get("itzel_intro", []) as Array).duplicate(true)
	return {
		"ok": true,
		"story_id": STORY_SUN_PLUME,
		"step": get_step(STORY_SUN_PLUME),
		"dialogue": dlgs,
	}


func attune_sun_dial_obelisk(auto_save: bool = false, pin_banner: bool = false) -> Dictionary:
	## Step 1 -> 2: Align Cycadia's Ancient Sun-Dial Obelisk -> awards SUN-PLUME CREST Key Item!
	if GameState == null:
		return { "ok": false, "reason": "no_game_state" }
	var def := get_story_def(STORY_SUN_PLUME)
	if int(GameState.bag.get("sun_plume_crest", 0)) <= 0:
		GameState.add_item("sun_plume_crest", 1, false)
	GameState.set_flag("has_sun_plume_crest", true, false)
	GameState.set_flag("sun_plume_crest_unlocked", true, false)
	if get_step(STORY_SUN_PLUME) < 2:
		advance_step(STORY_SUN_PLUME, 2, false, false, auto_save)
		show_side_story_banner(
			STORY_SUN_PLUME,
			"SUN-PLUME CREST ATTUNED",
			"Ascend Cycadia's Golden Sun-Plume Gate to face Quetzalquaza!",
			"STEP 2/4",
			false,
			0.0 if pin_banner else 3.6
		)
	if MissionManager != null and MissionManager.has_method("sync_sun_plume_covenant_progress"):
		MissionManager.sync_sun_plume_covenant_progress()
	var dlgs: Array = ((def.get("dialogues", {}) as Dictionary).get("obelisk_attuned", []) as Array).duplicate(true)
	return {
		"ok": true,
		"story_id": STORY_SUN_PLUME,
		"step": get_step(STORY_SUN_PLUME),
		"granted_key_item": "sun_plume_crest",
		"dialogue": dlgs,
	}


func record_quetzalquaza_resolved(was_shiny: bool = false, auto_save: bool = false, pin_banner: bool = false) -> Dictionary:
	## Step 2 -> 3: Quetzalquaza defeated or captured atop the Solar-Amber Ziggurat!
	if GameState == null:
		return { "ok": false, "reason": "no_game_state" }
	GameState.side_story_meta["sun_plume_quetzalquaza_resolved"] = true
	if was_shiny:
		GameState.side_story_meta["sun_plume_quetzalquaza_shiny"] = true
	var cur := get_step(STORY_SUN_PLUME)
	if cur < 3:
		advance_step(STORY_SUN_PLUME, 3, false, false, auto_save)
		show_side_story_banner(
			STORY_SUN_PLUME,
			"THE SUN-PLUME COVENANT",
			"Quetzalquaza answered your call! Return to Sun-Chronicler Itzel in Cycadia.",
			"STEP 3/4",
			false,
			0.0 if pin_banner else 3.6
		)
	if MissionManager != null and MissionManager.has_method("sync_sun_plume_covenant_progress"):
		MissionManager.sync_sun_plume_covenant_progress()
	return {
		"ok": true,
		"story_id": STORY_SUN_PLUME,
		"step": get_step(STORY_SUN_PLUME),
		"was_shiny": was_shiny,
	}


func complete_sun_plume_covenant(auto_save: bool = false, pin_banner: bool = false) -> Dictionary:
	## Step 3 -> 4: Return to Sun-Chronicler Itzel -> +15 Relic Shards, ₽8,000, 1x Amber Heart & Trophy Plaque!
	if GameState == null:
		return { "ok": false, "reason": "no_game_state" }
	var cur := get_step(STORY_SUN_PLUME)
	var def := get_story_def(STORY_SUN_PLUME)
	var was_shiny := bool(GameState.side_story_meta.get("sun_plume_quetzalquaza_shiny", false))
	var first_clear := cur < 4
	if first_clear:
		var rew: Dictionary = def.get("completion_rewards", {}) as Dictionary
		var shards := maxi(1, int(rew.get("relic_shards", 15)))
		var credits := maxi(0, int(rew.get("credits", 8000)))
		var item_id := str(rew.get("item_id", "amber_heart"))
		var item_qty := maxi(1, int(rew.get("item_qty", 1)))
		GameState.add_relic_shards(shards, false)
		if credits > 0:
			GameState.add_currency(credits, false)
		if not item_id.is_empty():
			GameState.add_item(item_id, item_qty, false)
		var plaque_rec := GameState.record_side_story_plaque(
			STORY_SUN_PLUME,
			str(rew.get("trophy_plaque_title", "THE SUN-PLUME COVENANT — SOLAR ZIGGURAT KEEPER")),
			"quetzalquaza",
			false
		)
		GameState.set_flag("sun_plume_covenant_complete", true, false)
		advance_step(STORY_SUN_PLUME, 4, false, false, auto_save)
		if MissionManager != null and MissionManager.has_method("complete_sun_plume_covenant_mission"):
			MissionManager.complete_sun_plume_covenant_mission()
		show_side_story_banner(
			STORY_SUN_PLUME,
			"THE SUN-PLUME COVENANT — COMPLETE",
			"+%d Relic Shards, ₽%d, Amber Heart & Museum Plaque!" % [shards, credits],
			"COMPLETE",
			true,
			0.0 if pin_banner else 3.8
		)
		var out_rewards := {
			"relic_shards": shards,
			"credits": credits,
			"item_id": item_id,
			"item_qty": item_qty,
			"plaque_record": plaque_rec,
			"was_shiny": was_shiny,
		}
		side_story_completed.emit(STORY_SUN_PLUME, out_rewards)
		var dkey := "itzel_completion_shiny" if was_shiny else "itzel_completion"
		return {
			"ok": true,
			"story_id": STORY_SUN_PLUME,
			"step": 4,
			"first_clear": true,
			"rewards": out_rewards,
			"dialogue": ((def.get("dialogues", {}) as Dictionary).get(dkey, []) as Array).duplicate(true),
		}
	return { "ok": true, "story_id": STORY_SUN_PLUME, "step": 4, "first_clear": false, "rewards": {}, "dialogue": [] }


# ==============================================================================
# BATTLE OUTCOME AUTO-HOOK (BattleArena -> SideStoryManager)
# ==============================================================================

func on_battle_concluded(battle_context: Dictionary, outcome: String) -> Dictionary:
	var out_l := outcome.strip_edges().to_lower()
	if not (out_l in ["victory", "caught", "captured", "win"]):
		return {}
	var sp := str(battle_context.get("enemy_species_id", "")).strip_edges().to_lower()
	if sp.is_empty():
		sp = str(battle_context.get("legendary_species_id", "")).strip_edges().to_lower()
	if sp.is_empty():
		sp = str(battle_context.get("species_id", "")).strip_edges().to_lower()
	if sp.is_empty() and battle_context.get("enemy_creature") is Dictionary:
		sp = str((battle_context["enemy_creature"] as Dictionary).get("species_id", "")).strip_edges().to_lower()
	if sp.is_empty() and battle_context.get("encounter") is Dictionary:
		sp = str((battle_context["encounter"] as Dictionary).get("species_id", "")).strip_edges().to_lower()
	var src := str(battle_context.get("rift_source", "")).strip_edges().to_lower()
	var beat := str(battle_context.get("side_story_beat", "")).strip_edges().to_lower()

	if sp == "quetzalquaza" and get_step(STORY_SUN_PLUME) < 4:
		var q_shiny := bool(battle_context.get("is_shiny", false))
		if not q_shiny and battle_context.get("enemy_creature") is Dictionary:
			q_shiny = bool((battle_context["enemy_creature"] as Dictionary).get("is_shiny", false))
		return record_quetzalquaza_resolved(q_shiny, true, false)
	if sp == "guzzlord" and (beat == "summit_guzzlord" or src == "ultra_rift") and get_step(STORY_FRACTURED_SKY) >= 2 and get_step(STORY_FRACTURED_SKY) < 4:
		return complete_guzzlord_summit_boss(true, false)
	if src == "ultra_rift" and get_step(STORY_FRACTURED_SKY) == 1:
		return record_ultra_rift_breach_sealed(sp, true, false)
	if sp == "eternatus" and src == "chrono_rift" and is_rift_tier_unlocked("cosmic_crown_rift") and get_step(STORY_ECHOES_ACCORD) < 4:
		return complete_eternatus_encounter(true, false)
	if (bool(battle_context.get("is_corrupted_rift", false)) or str(battle_context.get("rift_tier_id", "")).to_lower() == "corrupted_rift") and ExclusiveAnomaliesDB.is_shadow_species(sp):
		if GameState != null:
			GameState.mark_corrupted_rift_boss_defeated(sp, false)
		return { "ok": true, "corrupted_rift_boss_defeated": sp }
	return {}

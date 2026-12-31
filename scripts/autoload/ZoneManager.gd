extends Node

## Seamless Overworld Zone Transition Controller Autoload (res://scripts/autoload/ZoneManager.gd).
## Orchestrates:
##  1. Player input lock (`OverworldPlayer.set_input_locked(true)`)
##  2. 0.18s 4-step pixel-stepped fade-to-black
##  3. Scene swap + integer-snapped `OverworldPlayer` & `OverworldFollowerDinosaur` placement at `target_spawn_id`
##  4. Facing direction alignment
##  5. Zone-entry hooks:
##     - `GameState.advance_roaming_fulguiraptor()` (guaranteed once per zone switch)
##     - Re-trigger `OverworldShinyCue` visibility checks on newly spawned wild creatures
##     - Crossfade habitat BGM smoothly over `0.6s` ONLY when the destination zone uses a different track
##  6. 0.18s 4-step pixel-stepped fade-in + player input unlock
##  7. Slide in compact carved-bronze top-left Location Banner (`HUDToastManager.show_zone_banner`) for `2.2s`

signal zone_transition_started(target_scene_path: String, target_spawn_id: String)
signal zone_transition_completed(zone_id: String, habitat_id: String)
signal zone_changed(zone_id: String)
signal roamer_ambush_triggered(encounter_payload: Dictionary)
signal roamer_encounter_triggered(encounter_data: Dictionary)

const PIXEL_FADE_SEC: float = 0.18
const PIXEL_FADE_STEPS: int = 4
const BGM_CROSSFADE_SEC: float = 0.60
const BANNER_HOLD_SEC: float = 2.20
const BATTLE_ARENA_SCENE_PATH: String = "res://scenes/arena_battle.tscn"

var is_transitioning: bool = false
var auto_launch_roamer_battles: bool = true
var transition_count: int = 0
var last_transition_scene_path: String = ""
var last_transition_zone_id: String = ""
var last_transition_habitat_id: String = ""
var last_transition_spawn_id: String = ""
var last_transition_bgm_track: String = ""
var last_transition_bgm_path: String = ""
var last_transition_bgm_changed: bool = false
var last_transition_shiny_cues_checked: int = 0
var last_roamer_encounter: Dictionary = {}

## True during the scene-swap window so OverworldZone2D lets ZoneManager drive
## the carved-bronze Location Banner and conditional 0.6s BGM crossfade cleanly.
var transition_owns_entry_hooks: bool = false

var _fade_layer: CanvasLayer = null
var _fade_rect: ColorRect = null


func _ready() -> void:
	_ensure_fade_layer()


func _ensure_fade_layer() -> void:
	if is_instance_valid(_fade_layer) and is_instance_valid(_fade_rect):
		return
	_fade_layer = CanvasLayer.new()
	_fade_layer.name = "ZoneManagerPixelFadeLayer"
	_fade_layer.layer = 120
	add_child(_fade_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.name = "PixelSteppedFadeRect"
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fade_rect.color = Color(0.03, 0.03, 0.04, 0.0)
	_fade_layer.add_child(_fade_rect)


func _run_pixel_stepped_fade(fade_to_black: bool, total_duration: float = PIXEL_FADE_SEC) -> void:
	_ensure_fade_layer()
	if not is_inside_tree() or get_tree() == null:
		_fade_rect.color.a = 1.0 if fade_to_black else 0.0
		return
	var step_sec: float = maxf(0.015, total_duration / float(PIXEL_FADE_STEPS))
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	for i in range(1, PIXEL_FADE_STEPS + 1):
		var frac: float = float(i) / float(PIXEL_FADE_STEPS)
		_fade_rect.color.a = frac if fade_to_black else (1.0 - frac)
		await get_tree().create_timer(step_sec, true).timeout
	_fade_rect.color.a = 1.0 if fade_to_black else 0.0
	if not fade_to_black:
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _find_spawn_marker(root: Node, spawn_id: String) -> Marker2D:
	var clean_id := spawn_id.strip_edges().to_lower()
	if clean_id.is_empty():
		return null
	if is_inside_tree() and get_tree() != null:
		for node in get_tree().get_nodes_in_group("spawn_points"):
			if node is Marker2D:
				var m := node as Marker2D
				if m.name.to_lower() == clean_id or str(m.get_meta("spawn_id", "")).strip_edges().to_lower() == clean_id:
					return m
	var found := OverworldWarp._find_spawn_marker(root, clean_id)
	if found != null:
		return found
	if root != null:
		return root.find_child(spawn_id, true, false) as Marker2D
	return null


func _find_player(root: Node) -> OverworldPlayer:
	if is_inside_tree() and get_tree() != null:
		var grouped := get_tree().get_first_node_in_group("player")
		if grouped is OverworldPlayer:
			return grouped as OverworldPlayer
	if root == null:
		return null
	if root is OverworldPlayer:
		return root as OverworldPlayer
	for child in root.get_children():
		var p := _find_player(child)
		if p != null:
			return p
	return null


func _find_follower(root: Node) -> OverworldFollowerDinosaur:
	if root == null:
		return null
	if root is OverworldFollowerDinosaur:
		return root as OverworldFollowerDinosaur
	for child in root.get_children():
		var f := _find_follower(child)
		if f != null:
			return f
	return null


func _retrigger_overworld_shiny_cues(root: Node) -> int:
	if root == null:
		return 0
	var count: int = 0
	if root is OverworldShinyCue:
		var cue := root as OverworldShinyCue
		if cue.has_method("recheck_visibility"):
			cue.call("recheck_visibility")
		elif cue.is_shiny and is_instance_valid(cue.notifier) and cue.notifier.is_on_screen():
			cue.set_shiny_active(true)
		count += 1
	for child in root.get_children():
		count += _retrigger_overworld_shiny_cues(child)
	return count


func _lock_scene_players(root: Node, locked: bool) -> void:
	var p := _find_player(root)
	if is_instance_valid(p):
		p.set_input_locked(locked)


func transition_to_zone(
	target_scene_or_payload: Variant,
	target_spawn_id: String = "",
	facing_direction: Vector2 = Vector2.ZERO,
	target_habitat_id: String = ""
) -> bool:
	## Supports BOTH:
	##  - Dictionary payload: { scene_path, zone_id, spawn_id, display_name, habitat_subtitle, facing, bgm_path, habitat_id }
	##  - Positional arguments: (target_scene_path, target_spawn_id, facing_direction, target_habitat_id)
	var clean_path: String = ""
	var override_zone_id: String = ""
	var spawn_id: String = target_spawn_id
	var override_display_name: String = ""
	var override_habitat_subtitle: String = ""
	var facing: Vector2 = facing_direction
	var bgm_path_override: String = ""
	var habitat_override: String = target_habitat_id

	if target_scene_or_payload is Dictionary:
		var pd := target_scene_or_payload as Dictionary
		clean_path = str(pd.get("scene_path", pd.get("target_scene_path", ""))).strip_edges()
		override_zone_id = str(pd.get("zone_id", pd.get("target_zone_id", ""))).strip_edges().to_lower()
		spawn_id = str(pd.get("spawn_id", pd.get("target_spawn_id", target_spawn_id))).strip_edges()
		override_display_name = str(pd.get("display_name", pd.get("zone_display_name", ""))).strip_edges()
		override_habitat_subtitle = str(pd.get("habitat_subtitle", "")).strip_edges()
		var f_raw: Variant = pd.get("facing", pd.get("facing_direction", facing_direction))
		if f_raw is Vector2:
			facing = f_raw as Vector2
		bgm_path_override = str(pd.get("bgm_path", pd.get("destination_bgm_path", ""))).strip_edges()
		habitat_override = str(pd.get("habitat_id", pd.get("target_habitat_id", target_habitat_id))).strip_edges()
	else:
		clean_path = str(target_scene_or_payload).strip_edges()

	if clean_path.is_empty():
		push_warning("[ZoneManager] transition_to_zone called with empty scene_path.")
		return false
	if not ResourceLoader.exists(clean_path):
		push_error("[ZoneManager] Target scene does not exist: %s" % clean_path)
		return false
	if is_transitioning:
		return false

	is_transitioning = true
	if GameState != null:
		GameState._is_transitioning = true
	zone_transition_started.emit(clean_path, spawn_id)

	var prev_scene: Node = get_tree().current_scene if (is_inside_tree() and get_tree() != null) else null
	var prev_bgm_track: String = ""
	var prev_bgm_path: String = last_transition_bgm_path
	var prev_bgm_playing: bool = false
	if AudioManager != null:
		prev_bgm_track = str(AudioManager.current_track_id).strip_edges().to_lower()
		var deck := AudioManager.get_active_bgm_deck()
		prev_bgm_playing = deck != null and deck.playing

	# 1. Lock player input cleanly before fade
	_lock_scene_players(prev_scene, true)

	# Dismiss any active roaming cutscene or lingering toasts/banners before fading
	if RoamingCutsceneDirector != null and RoamingCutsceneDirector.has_method("abort_active_cutscene"):
		RoamingCutsceneDirector.abort_active_cutscene()
	if HUDToastManager != null:
		if HUDToastManager.has_method("dismiss_all"):
			HUDToastManager.dismiss_all()
		else:
			HUDToastManager.dismiss_zone_banner()

	# 2. 0.18s pixel-stepped fade-to-black
	await _run_pixel_stepped_fade(true, PIXEL_FADE_SEC)

	# 3. Swap scene cleanly while owning banner & BGM hooks
	if GameState != null:
		GameState.pending_warp_spawn_id = spawn_id
		if not habitat_override.is_empty():
			GameState.set_current_habitat(habitat_override)

	transition_owns_entry_hooks = true
	var swap_err := OK
	if is_inside_tree() and get_tree() != null:
		get_tree().paused = false
		swap_err = get_tree().change_scene_to_file(clean_path)
		if swap_err == OK:
			await get_tree().process_frame
			await get_tree().process_frame
	transition_owns_entry_hooks = false

	if swap_err != OK:
		push_error("[ZoneManager] change_scene_to_file failed (%d) for %s" % [swap_err, clean_path])
		await _run_pixel_stepped_fade(false, PIXEL_FADE_SEC)
		is_transitioning = false
		if GameState != null:
			GameState._is_transitioning = false
		return false

	# 4. Place OverworldPlayer & OverworldFollowerDinosaur at matching Marker2D (integer-snapped)
	var dest_scene: Node = get_tree().current_scene if (is_inside_tree() and get_tree() != null) else null
	var dest_player: OverworldPlayer = _find_player(dest_scene)
	var dest_follower: OverworldFollowerDinosaur = _find_follower(dest_scene)

	if is_instance_valid(dest_player):
		dest_player.set_input_locked(true)
		var placed := false
		if not spawn_id.is_empty():
			var marker := _find_spawn_marker(dest_scene, spawn_id)
			if marker != null:
				dest_player.global_position = marker.global_position.round()
				if marker.has_meta("facing_dir") and marker.get_meta("facing_dir") is Vector2:
					dest_player.set_facing((marker.get_meta("facing_dir") as Vector2).normalized())
				placed = true
		if not placed and dest_scene != null and "default_spawn_id" in dest_scene:
			var fallback_spawn := str(dest_scene.get("default_spawn_id"))
			if not fallback_spawn.is_empty():
				OverworldWarp.place_player_at_spawn(dest_scene, dest_player, fallback_spawn)
		dest_player.global_position = dest_player.global_position.round()

		if facing.length_squared() > 0.01:
			dest_player.set_facing_direction(facing.normalized())

		dest_player.snap_follower_to_player()
		if is_instance_valid(dest_follower):
			dest_follower.global_position = dest_follower.global_position.round()
			if dest_follower.has_method("reset_trail"):
				dest_follower.call("reset_trail", dest_player.global_position)

	# 5. Resolve zone metadata & canonical 8-habitat identity (respecting explicit portal overrides)
	var dest_zone_id: String = override_zone_id
	var dest_display_name: String = override_display_name
	var dest_biome_palette: String = ""
	var dest_habitat_raw: String = habitat_override
	if dest_scene != null:
		if dest_zone_id.is_empty() and "zone_id" in dest_scene:
			dest_zone_id = str(dest_scene.get("zone_id")).strip_edges().to_lower()
		if dest_display_name.is_empty() and "display_name" in dest_scene:
			dest_display_name = str(dest_scene.get("display_name")).strip_edges()
		if "biome_palette" in dest_scene:
			dest_biome_palette = str(dest_scene.get("biome_palette")).strip_edges()
		if dest_habitat_raw.is_empty() and "habitat_id" in dest_scene:
			dest_habitat_raw = str(dest_scene.get("habitat_id")).strip_edges()
	if dest_zone_id.is_empty():
		dest_zone_id = clean_path.get_file().get_basename().to_lower()
	if dest_display_name.is_empty():
		dest_display_name = dest_zone_id.replace("_", " ").capitalize()

	var canonical_habitat: String = HabitatLandmarkKit.resolve_canonical_habitat(
		dest_zone_id,
		dest_biome_palette,
		dest_habitat_raw
	)
	var habitat_subtitle_final: String = override_habitat_subtitle if not override_habitat_subtitle.is_empty() else HabitatLandmarkKit.get_zone_banner_subtitle(dest_zone_id, canonical_habitat)
	var habitat_accent: Color = HabitatLandmarkKit.get_habitat_accent(canonical_habitat)

	# 6. Zone-entry hooks:
	# 6a. Roaming Fulguiraptor zone entry check (rolls 35% ambush BEFORE moving if on its route,
	#     otherwise advances Fulguiraptor to a new route once Act 2's Ash Squall has unleashed it)
	last_roamer_encounter = {}
	var roamer_encounter: Dictionary = {}
	if GameState != null and GameState.has_method("on_zone_entered"):
		roamer_encounter = GameState.on_zone_entered(dest_zone_id)
		last_roamer_encounter = roamer_encounter.duplicate(true)

	# 6b. Re-trigger OverworldShinyCue visibility checks on newly spawned wild creatures
	last_transition_shiny_cues_checked = _retrigger_overworld_shiny_cues(dest_scene)

	# 6c. Crossfade habitat BGM smoothly over 0.6s ONLY when destination zone uses a different track
	last_transition_bgm_changed = false
	last_transition_bgm_track = prev_bgm_track
	if AudioManager != null:
		if not bgm_path_override.is_empty() and (ResourceLoader.exists(bgm_path_override) or FileAccess.file_exists(bgm_path_override)):
			if bgm_path_override != prev_bgm_path or not prev_bgm_playing:
				var fb_scenario := AudioManager.resolve_scene_scenario(dest_scene, dest_zone_id, "")
				var fb_track := AudioManager.get_scenario_bgm_id(fb_scenario)
				AudioManager.play_bgm_file(bgm_path_override, fb_track, BGM_CROSSFADE_SEC)
				last_transition_bgm_changed = true
				last_transition_bgm_path = bgm_path_override
				last_transition_bgm_track = str(AudioManager.current_track_id).strip_edges().to_lower()
		else:
			var scenario := AudioManager.resolve_scene_scenario(dest_scene, dest_zone_id, "")
			var target_bgm := AudioManager.get_scenario_bgm_id(scenario).strip_edges().to_lower()
			if not target_bgm.is_empty():
				last_transition_bgm_track = target_bgm
				if target_bgm != prev_bgm_track or not prev_bgm_playing or not prev_bgm_path.is_empty():
					AudioManager.enter_scene_audio(dest_scene, dest_zone_id, "", BGM_CROSSFADE_SEC)
					last_transition_bgm_changed = true
					last_transition_bgm_path = ""
		AudioManager.play_town_biome_ambient(dest_zone_id)

	# 7. 0.18s pixel-stepped fade-in
	await _run_pixel_stepped_fade(false, PIXEL_FADE_SEC)

	# 8. Unlock player input cleanly (unless a Roaming Fulguiraptor ambush is launching immediately)
	if is_instance_valid(dest_player) and roamer_encounter.is_empty():
		dest_player.set_input_locked(false)

	# 9. Slide in compact carved-bronze top-left Location Banner for 2.2s
	# A furnished room can already be showing its own named ribbon.
	# Do not cover it with the scene filename or an outdoor habitat label.
	var local_ribbon := dest_scene.find_child("ZoneLocationRibbon", true, false) as ZoneBannerRibbon if is_instance_valid(dest_scene) else null
	if HUDToastManager != null and not (is_instance_valid(local_ribbon) and local_ribbon.is_visible_in_tree()):
		HUDToastManager.show_zone_banner(dest_display_name, habitat_subtitle_final, habitat_accent, BANNER_HOLD_SEC)

	transition_count += 1
	last_transition_scene_path = clean_path
	last_transition_zone_id = dest_zone_id
	last_transition_habitat_id = canonical_habitat
	last_transition_spawn_id = spawn_id
	is_transitioning = false
	if GameState != null:
		GameState.last_saved_scene_path = clean_path
		if is_instance_valid(dest_player):
			GameState.last_saved_position = dest_player.global_position
		GameState._is_transitioning = false
		GameState.warp_transition_finished.emit(clean_path, spawn_id)
		GameState.save_autosave("zone:" + dest_zone_id)
	zone_transition_completed.emit(dest_zone_id, canonical_habitat)
	zone_changed.emit(dest_zone_id)

	# 10. If entering the roamer's active route rolled an encounter, trigger BattleArena directly!
	if not roamer_encounter.is_empty():
		roamer_ambush_triggered.emit(roamer_encounter)
		roamer_encounter_triggered.emit(roamer_encounter)
		if auto_launch_roamer_battles:
			if dest_scene != null and dest_scene.has_method("start_battle"):
				dest_scene.call_deferred("start_battle", roamer_encounter)
			else:
				call_deferred("start_battle", roamer_encounter, dest_player)
		elif is_instance_valid(dest_player):
			dest_player.set_input_locked(false)

	return true


func start_battle(encounter_payload: Dictionary, player_node: Node = null) -> Dictionary:
	## Launches BattleArena directly with a flat encounter payload (such as Roaming Fulguiraptor
	## from GameState.on_zone_entered / check_roaming_fulguiraptor_encounter).
	if encounter_payload.is_empty() or GameState == null:
		return {}
	var ctx: Dictionary = encounter_payload.duplicate(true)
	if not ctx.has("mode"):
		ctx["mode"] = "trainer" if bool(ctx.get("is_trainer_battle", false)) else "wild"
	if bool(ctx.get("is_roamer", false)):
		ctx["is_legendary"] = true
		if not ctx.has("battle_bgm"):
			ctx["battle_bgm"] = "battle_legendary"
	if bool(ctx.get("hidden_ability", false)) or str(ctx.get("source", "")).to_lower() == "amber_hollow":
		ctx["is_hidden_grotto_encounter"] = true
		ctx["guaranteed_hidden_ability"] = true
		ctx["has_hidden_ability"] = true
	if is_instance_valid(player_node) and player_node.has_method("set_input_locked"):
		player_node.call("set_input_locked", true)
	if HUDToastManager != null:
		HUDToastManager.dismiss_zone_banner()
	GameState.launch_battle(ctx, player_node, BATTLE_ARENA_SCENE_PATH)
	return ctx

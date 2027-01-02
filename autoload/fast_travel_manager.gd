extends Node

## Pterosaur Taxi Fast Travel Autoload (res://autoload/fast_travel_manager.gd).
## Awarded mid-game around Apex Trial #3–4 as Key Item KEY_PTERO_WHISTLE
## (StoryFlags.FAST_TRAVEL_UNLOCKED = true).
## Integrates directly with WorldMapPopup ([M] Map / TownMapUI.tscn) to highlight
## every previously visited town/landmark with a glowing amber landing icon, play
## a brisk ~1.2s Pterosaur swoop-in transition, and drop the player cleanly at
## that town's Med-Bay entrance.

signal ptero_whistle_unlocked
signal fast_travel_started(zone_id: String, dest_name: String)
signal fast_travel_completed(zone_id: String, scene_path: String, spawn_id: String)

const KEY_PTERO_WHISTLE: String = "ptero_whistle"
const UNLOCK_TRIAL_THRESHOLD: int = 1
const SWOOP_TRANSITION_DURATION_SEC: float = 1.20

var last_fast_travel_zone: String = ""
var last_fast_travel_spawn: String = ""
var last_transition_duration_sec: float = SWOOP_TRANSITION_DURATION_SEC
var is_in_flight: bool = false


func is_unlocked() -> bool:
	if GameState == null:
		return false
	if GameState.ptero_taxi_unlocked:
		return true
	if bool(GameState.get_flag(StoryFlags.FAST_TRAVEL_UNLOCKED, false)):
		return true
	if int(GameState.bag.get(KEY_PTERO_WHISTLE, 0)) > 0:
		return true
	if GameState.is_trial_cleared("trial_01_taro") or GameState.get_cleared_trials_count() >= UNLOCK_TRIAL_THRESHOLD:
		return true
	return false


func unlock_ptero_whistle(auto_save: bool = false) -> bool:
	if GameState == null:
		return false
	var already := GameState.ptero_taxi_unlocked and bool(GameState.get_flag(StoryFlags.FAST_TRAVEL_UNLOCKED, false)) and int(GameState.bag.get(KEY_PTERO_WHISTLE, 0)) > 0
	GameState.ptero_taxi_unlocked = true
	GameState.set_flag(StoryFlags.FAST_TRAVEL_UNLOCKED, true, false)
	GameState.bag[KEY_PTERO_WHISTLE] = maxi(1, int(GameState.bag.get(KEY_PTERO_WHISTLE, 0)))
	if not already:
		if AudioManager != null:
			AudioManager.play_jingle("item_get")
		ptero_whistle_unlocked.emit()
	if auto_save:
		GameState.save_game()
	return true


func check_trial_milestone_unlock(cleared_count: int, auto_save: bool = false) -> bool:
	## Called whenever an Apex Trial is cleared; automatically awards KEY_PTERO_WHISTLE at Trial #3–4!
	if cleared_count >= UNLOCK_TRIAL_THRESHOLD and not bool(GameState.get_flag(StoryFlags.FAST_TRAVEL_UNLOCKED, false)):
		return unlock_ptero_whistle(auto_save)
	return false


func has_unlocked_amber_lift_to(zone_id: String) -> bool:
	if QuestManager == null:
		return false
	var target := zone_id.strip_edges().to_lower()
	for def in QuestManager.AMBER_LIFT_REGISTRY:
		var lid := str(def.get("lift_id", ""))
		if QuestManager.is_amber_lift_unlocked(lid):
			if str(def.get("to_zone", "")).to_lower() == target or str(def.get("from_zone", "")).to_lower() == target:
				return true
	return false


func can_fly_to(zone_id: String) -> bool:
	if GameState == null:
		return false
	if GameState.fast_travel_locked or bool(GameState.get_flag("fast_travel_locked", false)):
		return false
	if has_unlocked_amber_lift_to(zone_id):
		return true
	if not is_unlocked():
		return false
	var node := GameState.get_world_map_node(zone_id)
	if node.is_empty():
		return false
	if str(node.get("region_id", "mesozoic_basin")) == "fusion_region" and not GameState.is_fusion_region_unlocked():
		return false
	return bool(node.get("can_fast_travel", false)) and GameState.is_zone_visited(zone_id)


func get_medbay_landing_spawn_id(zone_id: String) -> String:
	if GameState == null:
		return ""
	var node := GameState.get_world_map_node(zone_id)
	var sp := str(node.get("fast_travel_spawn_id", "")).strip_edges()
	# A taxi is distinct from routes and coaches that use the town marker.
	return "taxi/" + (sp if not sp.is_empty() else "SpawnMedBay")


func get_visited_landing_zones(region_id: String = "") -> Array[Dictionary]:
	## Returns all previously visited towns/landmarks eligible for Pterosaur Taxi landing!
	var out: Array[Dictionary] = []
	if GameState == null:
		return out
	var nodes: Array[Dictionary] = (
		GameState.get_world_map_nodes_for_region(region_id)
		if not region_id.is_empty()
		else GameState.WORLD_MAP_NODES
	)
	for raw_n in nodes:
		if not (raw_n is Dictionary):
			continue
		var n: Dictionary = raw_n as Dictionary
		var zid := str(n.get("zone_id", ""))
		if bool(n.get("can_fast_travel", false)) and GameState.is_zone_visited(zid):
			var copy := n.duplicate(true)
			copy["medbay_spawn_id"] = get_medbay_landing_spawn_id(zid)
			out.append(copy)
	return out


func fly_to_zone(
	zone_id: String,
	host_node: Node = null,
	perform_scene_change: bool = true,
	skip_animation_wait: bool = false
) -> Dictionary:
	## Executes Pterosaur Taxi fast travel with a brisk ~1.2s swoop-in transition,
	## dropping the player cleanly at the destination town's Med-Bay entrance.
	if is_in_flight or not can_fly_to(zone_id):
		return { "ok": false, "reason": "cannot_fly" }

	is_in_flight = true
	var node := GameState.get_world_map_node(zone_id)
	var dest_name := str(node.get("display_name", zone_id)).strip_edges()
	var scene_path := str(node.get("scene_path", "res://scenes/overworld/basalt_haven.tscn"))
	var spawn_id := get_medbay_landing_spawn_id(zone_id)

	fast_travel_started.emit(zone_id, dest_name)
	if AudioManager != null:
		AudioManager.play_sfx("conduit_arrive", 0.06, -1.5)
		AudioManager.play_cry("pteravolt", 1.12)

	var anim_parent: Node = host_node if is_instance_valid(host_node) else self
	var overlay: _PteroSwoopOverlay = null
	if not skip_animation_wait and is_instance_valid(anim_parent) and anim_parent.is_inside_tree():
		overlay = _PteroSwoopOverlay.new(dest_name, SWOOP_TRANSITION_DURATION_SEC)
		anim_parent.add_child(overlay)
		await overlay.run_swoop()
		if is_instance_valid(overlay):
			overlay.queue_free()

	GameState.mark_zone_visited(zone_id, true, false)
	GameState.pending_warp_spawn_id = spawn_id
	last_fast_travel_zone = zone_id
	last_fast_travel_spawn = spawn_id
	last_transition_duration_sec = SWOOP_TRANSITION_DURATION_SEC
	is_in_flight = false

	fast_travel_completed.emit(zone_id, scene_path, spawn_id)

	if perform_scene_change and not scene_path.is_empty():
		if is_inside_tree() and get_tree() != null:
			get_tree().paused = false
		GameState.call_deferred("transition_to_scene", scene_path, spawn_id, 0.18)

	return {
		"ok": true,
		"zone_id": zone_id,
		"display_name": dest_name,
		"scene_path": scene_path,
		"spawn_id": spawn_id,
		"duration_sec": SWOOP_TRANSITION_DURATION_SEC,
	}


# ==============================================================================
# Brisk ~1.2s Pixel-Art Pterosaur Swoop-In Transition Overlay
# ==============================================================================

class _PteroSwoopOverlay extends CanvasLayer:
	var _dest_name: String = ""
	var _duration: float = 1.20
	var _t: float = 0.0
	var _canvas: _PteroDrawCanvas = null

	func _init(dest_name: String, duration: float = 1.20) -> void:
		_dest_name = dest_name
		_duration = maxf(0.4, duration)
		layer = 98
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _ready() -> void:
		_canvas = _PteroDrawCanvas.new()
		_canvas.dest_name = _dest_name
		_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
		_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(_canvas)

	func run_swoop() -> void:
		if DisplayServer.get_name() == "headless":
			if is_instance_valid(_canvas):
				_canvas.progress = 0.55
				_canvas.queue_redraw()
			await get_tree().process_frame
			return
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_method(func(p: float) -> void:
			_t = p
			if is_instance_valid(_canvas):
				_canvas.progress = p
				_canvas.queue_redraw()
		, 0.0, 1.0, _duration).set_trans(Tween.TRANS_SINE)
		await tw.finished


class _PteroDrawCanvas extends Control:
	var dest_name: String = ""
	var progress: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		var w := size.x if size.x > 10.0 else 384.0
		var h := size.y if size.y > 10.0 else 240.0
		var fade_a := sin(clampf(progress, 0.0, 1.0) * PI)
		var bg_a := clampf(fade_a * 1.15, 0.0, 0.94)
		# Golden-hour sky-obsidian swoop backdrop
		draw_rect(Rect2(0, 0, w, h), Color(0.05, 0.06, 0.11, bg_a))
		draw_rect(Rect2(0, h * 0.58, w, h * 0.42), Color(0.24, 0.14, 0.06, bg_a * 0.55))

		# Crisp diagonal speed wind streaks
		for i in range(9):
			var frac := fmod(progress * 2.4 + float(i) * 0.17, 1.0)
			var sx := lerpf(w + 40.0, -70.0, frac)
			var sy := 22.0 + float(i) * 22.0
			draw_line(Vector2(sx, sy), Vector2(sx + 54.0, sy - 6.0), Color(1.0, 0.84, 0.42, 0.45 * fade_a), 1.5)

		# Pixel-art Golden-Amber Pterosaur Silhouette Banking Across Screen!
		var px := lerpf(-48.0, w + 48.0, progress)
		var py := lerpf(h * 0.62, h * 0.34, progress) + sin(progress * PI * 3.0) * 8.0
		var wing_flap := sin(progress * PI * 7.0) * 14.0
		var p_col := Color(0.98, 0.72, 0.24, clampf(fade_a * 1.4, 0.0, 1.0))
		var p_rim := Color(1.0, 0.94, 0.68, clampf(fade_a * 1.4, 0.0, 1.0))
		# Body + head crest
		var body_pts := PackedVector2Array([
			Vector2(px + 22.0, py - 2.0),
			Vector2(px + 6.0, py - 7.0),
			Vector2(px - 14.0, py - 3.0),
			Vector2(px - 22.0, py + 2.0),
			Vector2(px - 6.0, py + 5.0),
			Vector2(px + 14.0, py + 2.0),
		])
		# Upper & lower swept wings
		var wing_top := PackedVector2Array([
			Vector2(px + 4.0, py - 4.0),
			Vector2(px - 8.0, py - 26.0 - wing_flap),
			Vector2(px - 28.0, py - 14.0 - wing_flap * 0.6),
			Vector2(px - 10.0, py - 1.0),
		])
		var wing_bot := PackedVector2Array([
			Vector2(px + 2.0, py + 3.0),
			Vector2(px - 6.0, py + 22.0 + wing_flap * 0.7),
			Vector2(px - 22.0, py + 12.0 + wing_flap * 0.4),
			Vector2(px - 10.0, py + 2.0),
		])
		draw_colored_polygon(wing_top, p_col.darkened(0.16))
		draw_colored_polygon(wing_bot, p_col.darkened(0.24))
		draw_colored_polygon(body_pts, p_col)
		draw_polyline(body_pts + PackedVector2Array([body_pts[0]]), p_rim, 1.2)

		# Sleek Destination Banner Pill
		var banner := Rect2(w * 0.5 - 120.0, h * 0.72, 240.0, 24.0)
		draw_rect(banner, Color(0.07, 0.08, 0.12, 0.94 * fade_a))
		draw_rect(banner, Color(0.95, 0.72, 0.28, 0.95 * fade_a), false, 1.5)
		var fnt := ZoneBannerRibbon.get_title_font()
		draw_string(fnt, Vector2(banner.position.x, banner.position.y + 15.0), "PTEROSAUR TAXI  ->  %s" % dest_name.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, banner.size.x, 8, Color(1.0, 0.92, 0.62, fade_a))

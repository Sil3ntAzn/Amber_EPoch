extends Node

## Roaming Legendary Cutscene Director (res://autoload/roaming_cutscene_director.gd).
##
## Stages all 7 Roaming Legendary release cutscenes across the Kindle Isles (unlocking all
## 14 roamers in RoamingLegendaryManager + updating WorldMapUI Roamer Radar):
##   1. event_johto_beasts      (SparkcragSanctum.tscn, Post-Act 1)
##   2. event_kanto_birds       (GeyserwindHall.tscn, Post-Act 2)
##   3. event_eon_duo           (DrakeperchSpire.tscn, Post-Act 2)
##   4. event_sinnoh_roamers    (ObsidianOssuary.tscn + WorldhearthObservatory.tscn, Post-Game)
##   5. event_forces_of_nature  (RimwatchSummit.tscn, Post-Game)
##   6. event_mew_clearing      (FernhollowClearing.tscn, Post-Game + 100 Paleodex entries)
##   7. event_fulguiraptor_squall (SparkcragCaverns.tscn, Act 2)
##
## STRICT GLOBAL STANDARDS:
##  - TEXTURE_FILTER_NEAREST enforced on all overworld sprites, shadows, particles, portraits, UI.
##  - Carved aged-bronze & dark-basalt 9-slice StyleBoxTexture (res://assets/ui/paleo_tech/) — ZERO StyleBoxFlat.
##  - Locks OverworldPlayer.set_input_locked(true) during every cutscene and cleanly restores false on exit.

signal cutscene_started(event_id: String)
signal cutscene_finished(event_id: String, unlocked_species: Array[String])
signal roamer_unlocked_toast_shown(names: Array[String], species_ids: Array[String])

const CUTSCENES_JSON_PATH := "res://data/roamer_cutscenes.json"
const ADVANCE_DEBOUNCE_SEC: float = 0.12
const FAST_FORWARD_MULT: float = 2.5

var _defs_by_id: Dictionary = {}
var _def_order: Array[String] = []
var _loaded: bool = false
var _is_playing: bool = false
var _play_seq: int = 0

# Active runtime scene context
var _active_scene: Node = null
var _active_stage_3d: Node3D = null
var _active_stage_2d: Node2D = null
var _active_cam_3d: Camera3D = null
var _active_cam_2d: Camera2D = null
var _cam3d_orig_pos: Vector3 = Vector3.ZERO
var _cam3d_orig_rot: Vector3 = Vector3.ZERO
var _cam3d_orig_fov: float = 36.0
var _cam2d_orig_pos: Vector2 = Vector2.ZERO
var _cam2d_orig_offset: Vector2 = Vector2.ZERO

# Managed transient VFX / UI layers
var _vfx_nodes_3d: Array[Node] = []
var _vfx_nodes_2d: Array[Node] = []
var _weather_layer: CanvasLayer = null
var _weather_tween: Tween = null
var _dialogue_layer: CanvasLayer = null
var _toast_layer: CanvasLayer = null
var _toast_tween: Tween = null

# Snappy typewriter dialogue state
var _dlg_open: bool = false
var _dlg_typing: bool = false
var _dlg_debounce: float = 0.0
var _dlg_body_lbl: Label = null
var _dlg_arrow_lbl: Label = null
var _dlg_full_text: String = ""
var _dlg_char_accum: float = 0.0
var _dlg_confirmed: bool = false
var _dlg_auto_timer: float = -1.0
var _pixel_spark_tex: ImageTexture = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	reload_data()


func reload_data() -> void:
	_defs_by_id.clear()
	_def_order.clear()
	if FileAccess.file_exists(CUTSCENES_JSON_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CUTSCENES_JSON_PATH))
		if parsed is Dictionary:
			var arr: Array = (parsed as Dictionary).get("cutscenes", []) as Array
			for raw_c in arr:
				if not (raw_c is Dictionary):
					continue
				var c := (raw_c as Dictionary).duplicate(true)
				var eid := str(c.get("event_id", "")).strip_edges().to_lower()
				if eid.is_empty():
					continue
				c["event_id"] = eid
				_defs_by_id[eid] = c
				_def_order.append(eid)
	_loaded = true


func get_all_cutscene_ids() -> Array[String]:
	if not _loaded:
		reload_data()
	return _def_order.duplicate()


func get_cutscene_def(event_id: String) -> Dictionary:
	if not _loaded:
		reload_data()
	var eid := event_id.strip_edges().to_lower()
	if _defs_by_id.has(eid):
		return (_defs_by_id[eid] as Dictionary).duplicate(true)
	return {}


func is_playing() -> bool:
	return _is_playing


func has_seen_cutscene(event_id: String, sub_key: String = "") -> bool:
	if GameState == null:
		return false
	var eid := event_id.strip_edges().to_lower()
	if not sub_key.is_empty():
		var full_sub := "%s_%s" % [eid, sub_key.strip_edges().to_lower()]
		return bool(GameState.seen_roamer_cutscenes.get(full_sub, false)) or bool(GameState.seen_roamer_cutscenes.get(eid, false))
	return bool(GameState.seen_roamer_cutscenes.get(eid, false))


func is_postgame_unlocked() -> bool:
	if GameState == null:
		return false
	return bool(GameState.get_flag("champion_defeated", false)) \
		or bool(GameState.get_flag("postgame_unlocked", false)) \
		or bool(GameState.get_flag("worldhearth_summit_cleared", false)) \
		or bool(GameState.get_flag("apex_league_cleared", false))


func get_paleodex_total_count() -> int:
	if GameState == null:
		return 0
	var counts := GameState.get_paleodex_counts()
	return maxi(int(counts.get("caught", 0)), int(counts.get("seen", 0)))


func can_trigger_cutscene(event_id: String, sub_key: String = "", ignore_gates: bool = false) -> Dictionary:
	var def := get_cutscene_def(event_id)
	if def.is_empty():
		return { "ok": false, "reason": "unknown_event" }
	if has_seen_cutscene(event_id, sub_key):
		return { "ok": false, "reason": "already_seen" }
	if ignore_gates or GameState == null:
		return { "ok": true, "reason": "ok" }

	var min_act := int(def.get("min_act", 1))
	if GameState.main_story_act < min_act:
		return { "ok": false, "reason": "act_locked", "required_act": min_act }
	if bool(def.get("requires_postgame", false)) and not is_postgame_unlocked():
		return { "ok": false, "reason": "postgame_locked" }
	var min_dex := int(def.get("min_paleodex_entries", 0))
	if min_dex > 0 and get_paleodex_total_count() < min_dex:
		return { "ok": false, "reason": "paleodex_locked", "required_dex": min_dex, "current_dex": get_paleodex_total_count() }
	return { "ok": true, "reason": "ok" }


func find_cutscene_for_scene(scene_node: Node) -> Dictionary:
	if not _loaded:
		reload_data()
	if scene_node == null:
		return {}
	var scene_file := str(scene_node.scene_file_path).strip_edges().to_lower()
	var lm_id := str(scene_node.get("landmark_id")).strip_edges().to_lower() if "landmark_id" in scene_node else ""
	var node_name := str(scene_node.name).strip_edges().to_lower()

	for eid in _def_order:
		var def: Dictionary = _defs_by_id[eid] as Dictionary
		if def.has("sub_events") and def["sub_events"] is Dictionary:
			var subs: Dictionary = def["sub_events"] as Dictionary
			for sk in subs.keys():
				var sub: Dictionary = subs[sk] as Dictionary
				var spath := str(sub.get("scene_path", "")).strip_edges().to_lower()
				var skey := str(sub.get("scene_key", "")).strip_edges().to_lower()
				if (not spath.is_empty() and scene_file == spath) or (not skey.is_empty() and (lm_id == skey or node_name.contains(skey))):
					return { "event_id": eid, "sub_key": str(sk) }
		var p := str(def.get("scene_path", "")).strip_edges().to_lower()
		var k := str(def.get("scene_key", "")).strip_edges().to_lower()
		if (not p.is_empty() and scene_file == p) or (not k.is_empty() and (lm_id == k or node_name.contains(k))):
			return { "event_id": eid, "sub_key": "" }
	return {}


func try_trigger_scene_cutscene(scene_node: Node, options: Dictionary = {}) -> Dictionary:
	var match_info := find_cutscene_for_scene(scene_node)
	if match_info.is_empty():
		return { "ok": false, "reason": "no_matching_cutscene" }
	var eid := str(match_info.get("event_id", ""))
	var sub_key := str(match_info.get("sub_key", ""))
	var merged_opts := options.duplicate(true)
	if not sub_key.is_empty() and not merged_opts.has("sub_key"):
		merged_opts["sub_key"] = sub_key
	return await play_cutscene(eid, scene_node, merged_opts)


# ==============================================================================
# PLAYER INPUT LOCKING (GUARANTEED RESTORATION)
# ==============================================================================

func _set_scene_hud_visible(scene_node: Node, vis: bool) -> void:
	if scene_node == null or not is_instance_valid(scene_node):
		return
	var hud_v: Variant = scene_node.get("_hud_layer") if "_hud_layer" in scene_node else null
	if hud_v is CanvasLayer and is_instance_valid(hud_v):
		(hud_v as CanvasLayer).visible = vis


func _set_all_players_locked(scene_node: Node, locked: bool) -> Array[Node]:
	var touched: Array[Node] = []
	if scene_node != null and is_instance_valid(scene_node):
		if scene_node.has_method("set_input_locked"):
			scene_node.call("set_input_locked", locked)
			touched.append(scene_node)
	if get_tree() != null:
		for p in get_tree().get_nodes_in_group("player"):
			if is_instance_valid(p):
				if p.has_method("set_input_locked"):
					p.call("set_input_locked", locked)
					touched.append(p)
				elif p.has_method("set_movement_locked"):
					p.call("set_movement_locked", locked)
					touched.append(p)
	return touched


# ==============================================================================
# PIXEL-SNAPPED CUTSCENE PRIMITIVES
# ==============================================================================

func _disconnect_scene_exit_watch() -> void:
	if is_instance_valid(_active_scene) and _active_scene.tree_exiting.is_connected(_on_active_scene_exiting):
		_active_scene.tree_exiting.disconnect(_on_active_scene_exiting)


func _on_active_scene_exiting() -> void:
	abort_active_cutscene()


func abort_active_cutscene() -> void:
	_play_seq += 1
	_disconnect_scene_exit_watch()
	close_cutscene_dialogue()
	_dismiss_weather_layer()
	dismiss_roamer_unlocked_toast()
	_cleanup_vfx()
	if is_instance_valid(_active_scene):
		_set_scene_hud_visible(_active_scene, true)
		_set_all_players_locked(_active_scene, false)
	_active_scene = null
	_active_stage_3d = null
	_active_stage_2d = null
	_active_cam_3d = null
	_active_cam_2d = null
	_is_playing = false


func _bind_scene_context(scene_node: Node) -> void:
	_disconnect_scene_exit_watch()
	_active_scene = scene_node
	_active_stage_3d = null
	_active_stage_2d = null
	_active_cam_3d = null
	_active_cam_2d = null
	if scene_node == null or not is_instance_valid(scene_node):
		return
	if not scene_node.tree_exiting.is_connected(_on_active_scene_exiting):
		scene_node.tree_exiting.connect(_on_active_scene_exiting, CONNECT_ONE_SHOT)
	if "stage_root" in scene_node and scene_node.get("stage_root") is Node3D:
		_active_stage_3d = scene_node.get("stage_root") as Node3D
	elif scene_node is Node3D:
		_active_stage_3d = scene_node as Node3D
	elif scene_node is Node2D:
		_active_stage_2d = scene_node as Node2D

	if "camera" in scene_node and scene_node.get("camera") is Camera3D:
		_active_cam_3d = scene_node.get("camera") as Camera3D
	elif scene_node.get_viewport() != null and scene_node.get_viewport().get_camera_3d() != null:
		_active_cam_3d = scene_node.get_viewport().get_camera_3d()
	if is_instance_valid(_active_cam_3d):
		_cam3d_orig_pos = _active_cam_3d.position
		_cam3d_orig_rot = _active_cam_3d.rotation_degrees
		_cam3d_orig_fov = _active_cam_3d.fov

	if scene_node.get_viewport() != null and scene_node.get_viewport().get_camera_2d() != null:
		_active_cam_2d = scene_node.get_viewport().get_camera_2d()
		_cam2d_orig_pos = _active_cam_2d.global_position
		_cam2d_orig_offset = _active_cam_2d.offset


func camera_pan_and_shake(target_pos: Variant, duration: float = 0.55, shake_px: float = 4.0) -> void:
	## Smoothly pans the active 3D or 2D camera toward target_pos with crisp pixel-snapped shake.
	var dur := maxf(0.06, duration)
	if is_instance_valid(_active_cam_3d):
		var t3: Vector3 = target_pos as Vector3 if target_pos is Vector3 else Vector3(float(target_pos.x) * 0.04, 1.5, float(target_pos.y) * 0.04) if target_pos is Vector2 else Vector3.ZERO
		var start_p := _active_cam_3d.position
		var goal_p := start_p.lerp(Vector3(t3.x * 0.45, start_p.y - 0.35, maxf(5.5, start_p.z - 1.15)), 0.65)
		var elapsed := 0.0
		var shake_world := clampf(shake_px, 0.0, 14.0) * 0.022
		while elapsed < dur and is_instance_valid(_active_cam_3d):
			var dt := get_process_delta_time()
			elapsed += maxf(0.008, dt)
			var u := clampf(elapsed / dur, 0.0, 1.0)
			var ease_u := 1.0 - pow(1.0 - u, 3.0)
			var base_p := start_p.lerp(goal_p, ease_u)
			var decay := (1.0 - u)
			var sx := roundf(sin(elapsed * 76.0) * shake_px * decay) * (shake_world / maxf(1.0, shake_px))
			var sy := roundf(cos(elapsed * 92.0) * shake_px * 0.7 * decay) * (shake_world / maxf(1.0, shake_px))
			_active_cam_3d.position = base_p + Vector3(sx, sy, 0.0)
			await get_tree().process_frame
		if is_instance_valid(_active_cam_3d):
			_active_cam_3d.position = goal_p
	elif is_instance_valid(_active_cam_2d):
		var t2: Vector2 = target_pos as Vector2 if target_pos is Vector2 else Vector2.ZERO
		var start_2 := _active_cam_2d.global_position
		var elapsed2 := 0.0
		while elapsed2 < dur and is_instance_valid(_active_cam_2d):
			var dt2 := get_process_delta_time()
			elapsed2 += maxf(0.008, dt2)
			var u2 := clampf(elapsed2 / dur, 0.0, 1.0)
			var ease_u2 := 1.0 - pow(1.0 - u2, 3.0)
			var decay2 := (1.0 - u2)
			_active_cam_2d.global_position = start_2.lerp(t2, ease_u2).round()
			_active_cam_2d.offset = _cam2d_orig_offset + Vector2(
				roundf(sin(elapsed2 * 74.0) * shake_px * decay2),
				roundf(cos(elapsed2 * 88.0) * shake_px * 0.7 * decay2)
			)
			await get_tree().process_frame
		if is_instance_valid(_active_cam_2d):
			_active_cam_2d.offset = _cam2d_orig_offset
	else:
		await get_tree().create_timer(minf(dur, 0.15)).timeout


func restore_camera(duration: float = 0.28) -> void:
	if is_instance_valid(_active_cam_3d):
		var tw := create_tween()
		tw.set_parallel(true)
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(_active_cam_3d, "position", _cam3d_orig_pos, duration)
		tw.tween_property(_active_cam_3d, "rotation_degrees", _cam3d_orig_rot, duration)
		tw.tween_property(_active_cam_3d, "fov", _cam3d_orig_fov, duration)
		await tw.finished
	elif is_instance_valid(_active_cam_2d):
		_active_cam_2d.offset = _cam2d_orig_offset
		var tw2 := create_tween()
		tw2.tween_property(_active_cam_2d, "global_position", _cam2d_orig_pos, duration)
		await tw2.finished


func _load_roamer_texture(species_id: String) -> Texture2D:
	var sp := species_id.strip_edges().to_lower()
	PortedDexLoader.ensure_loaded()
	var tex: Texture2D = FusionSpriteBuilder._resolve_base_texture(sp)
	if tex == null:
		tex = PortedDexLoader.get_base_sprite(sp)
	if tex == null:
		tex = SpriteRegistry.get_battle_sprite(sp)
	if tex == null:
		tex = BW2SpriteAtlas.get_species_texture(sp)
	return tex


func _get_pixel_spark_texture() -> ImageTexture:
	if _pixel_spark_tex != null:
		return _pixel_spark_tex
	var img := Image.create(7, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var pts := [
		[3, 0], [3, 1], [3, 2], [3, 3], [3, 4], [3, 5], [3, 6],
		[0, 3], [1, 3], [2, 3], [4, 3], [5, 3], [6, 3],
		[2, 2], [4, 2], [2, 4], [4, 4],
	]
	for p in pts:
		img.set_pixel(int(p[0]), int(p[1]), Color(1.0, 1.0, 1.0, 1.0))
	_pixel_spark_tex = ImageTexture.create_from_image(img)
	return _pixel_spark_tex


func spawn_overworld_roamer(species_id: String, start_pos: Variant, height_m: float = 1.95, aura_color: Color = Color("#F4A236")) -> Node:
	## Spawns a crisp TEXTURE_FILTER_NEAREST overworld legendary actor in 3D or 2D with contact shadow & aura.
	var sp_key := species_id.strip_edges().to_lower()
	var tex := _load_roamer_texture(sp_key)

	if is_instance_valid(_active_stage_3d):
		var pos3: Vector3 = start_pos as Vector3 if start_pos is Vector3 else Vector3(float(start_pos.x) * 0.04, 0.0, float(start_pos.y) * 0.04) if start_pos is Vector2 else Vector3.ZERO
		var root := Node3D.new()
		root.name = "RoamerActor3D_" + sp_key
		root.position = pos3
		root.set_meta("species_id", sp_key)
		root.set_meta("aura_color", aura_color)
		_active_stage_3d.add_child(root)
		_vfx_nodes_3d.append(root)

		var spr := Sprite3D.new()
		spr.name = "Sprite"
		spr.texture = tex
		spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		spr.shaded = false
		var light_y := height_m * 0.50
		if tex != null:
			var max_d := maxf(float(tex.get_width()), float(tex.get_height()))
			spr.pixel_size = clampf(height_m / maxf(1.0, max_d), 0.014, 0.065)
			light_y = float(tex.get_height()) * spr.pixel_size * 0.45
		# Bottom-anchor sprite via offset.y (with transparent-row trim) so position.y = 0 puts paws flush on the floor!
		var base_off_y := PixelArtEnforcer.anchor_sprite_3d_to_floor(spr) if PixelArtEnforcer != null else (float(tex.get_height()) * 0.5 if tex != null else 0.0)
		spr.position = Vector3.ZERO
		spr.set_meta("base_offset_y", base_off_y)
		root.add_child(spr)

		if PixelArtEnforcer != null:
			PixelArtEnforcer.ground_sprite_3d(spr, 2.2)

		var light := OmniLight3D.new()
		light.name = "AuraLight"
		light.position = Vector3(0.0, light_y, 0.35)
		light.light_color = aura_color
		light.light_energy = 1.9
		light.omni_range = 5.4
		root.add_child(light)
		return root

	# 2D Overworld Fallback
	var pos2: Vector2 = start_pos as Vector2 if start_pos is Vector2 else Vector2(192.0, 108.0)
	var root2 := Node2D.new()
	root2.name = "RoamerActor2D_" + sp_key
	root2.position = pos2.round()
	root2.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root2.set_meta("species_id", sp_key)
	root2.set_meta("aura_color", aura_color)
	var parent2: Node = _active_stage_2d if is_instance_valid(_active_stage_2d) else self
	parent2.add_child(root2)
	_vfx_nodes_2d.append(root2)

	var spr2 := Sprite2D.new()
	spr2.name = "Sprite"
	spr2.texture = tex
	spr2.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr2.position = Vector2(0.0, -14.0)
	if tex != null:
		var sc := clampf(32.0 / maxf(1.0, float(tex.get_height())), 0.35, 1.2)
		spr2.scale = Vector2(sc, sc)
	root2.add_child(spr2)
	return root2


func _spawn_3d_spark_burst(pos: Vector3, col: Color, count: int = 8, radius: float = 1.3) -> void:
	if not is_instance_valid(_active_stage_3d):
		return
	var spark_tex := _get_pixel_spark_texture()
	for i in range(count):
		var ang := (float(i) / float(maxi(1, count))) * TAU + randf() * 0.25
		var sp := Sprite3D.new()
		sp.texture = spark_tex
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.shaded = false
		sp.transparent = true
		sp.pixel_size = 0.048
		sp.modulate = col.lightened(0.18) if (i % 2 == 0) else Color("#FFF8DC")
		sp.position = pos
		_active_stage_3d.add_child(sp)
		_vfx_nodes_3d.append(sp)
		var dir := Vector3(cos(ang) * radius, absf(sin(ang)) * radius * 0.85 + 0.35, sin(ang) * radius * 0.45)
		var tw := sp.create_tween()
		tw.set_parallel(true)
		tw.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(sp, "position", pos + dir, 0.42)
		tw.tween_property(sp, "modulate:a", 0.0, 0.45)
		tw.chain().tween_callback(sp.queue_free)


func _spawn_3d_trail_streak(pos: Vector3, col: Color, scale_px: float = 0.06, stay_sec: float = 0.55) -> Sprite3D:
	if not is_instance_valid(_active_stage_3d):
		return null
	var sp := Sprite3D.new()
	sp.texture = _get_pixel_spark_texture()
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.shaded = false
	sp.transparent = true
	sp.pixel_size = scale_px
	sp.modulate = col
	sp.position = pos
	_active_stage_3d.add_child(sp)
	_vfx_nodes_3d.append(sp)
	if stay_sec > 0.0:
		var tw := sp.create_tween()
		tw.tween_property(sp, "modulate:a", 0.0, stay_sec)
		tw.tween_callback(sp.queue_free)
	return sp


func leap_arc_out(
	actor: Node,
	exit_offset: Variant = Vector3(5.8, 0.4, -3.4),
	arc_height: float = 2.8,
	duration: float = 0.65,
	pause_before_sec: float = 0.0,
	face_player: bool = false,
	trail_color: Color = Color("#F4A236"),
	keep_visible_at_progress: float = -1.0
) -> void:
	## Parabolic leap arc out of frame (Johto Beasts). Supports Suicune's 0.8s eye-lock pause!
	if not is_instance_valid(actor):
		return
	var sp_id := str(actor.get_meta("species_id", ""))
	var spr3 := actor.get_node_or_null("Sprite") as Sprite3D
	if pause_before_sec > 0.0:
		if face_player and spr3 != null:
			spr3.flip_h = false
		if actor is Node3D:
			_spawn_3d_spark_burst((actor as Node3D).position + Vector3(0.0, 0.9, 0.2), trail_color, 10, 1.1)
		if AudioManager != null and not sp_id.is_empty():
			AudioManager.play_cry(sp_id, -2.0)
		await get_tree().create_timer(pause_before_sec).timeout
	else:
		if AudioManager != null and not sp_id.is_empty():
			AudioManager.play_cry(sp_id, -3.5)

	if not is_instance_valid(actor):
		return

	if actor is Node3D:
		var n3 := actor as Node3D
		var start_p := n3.position
		var off3: Vector3 = exit_offset as Vector3 if exit_offset is Vector3 else Vector3(5.2, 0.3, -2.5)
		var end_p := start_p + off3
		var max_u := clampf(keep_visible_at_progress, 0.05, 1.0) if keep_visible_at_progress > 0.0 else 1.0
		var dur := maxf(0.10, duration * max_u)
		var base_off_y := float(spr3.get_meta("base_offset_y", spr3.offset.y)) if spr3 != null else 0.0
		var elapsed := 0.0
		var spark_cd := 0.0
		while elapsed < dur and is_instance_valid(n3):
			var dt := get_process_delta_time()
			elapsed += maxf(0.01, dt)
			var u := clampf((elapsed / maxf(0.10, duration)), 0.0, max_u)
			var p := start_p.lerp(end_p, u)
			var arc_y := sin(u * PI) * arc_height
			# Keep root & ContactShadow planted at floor height while animating Sprite3D.offset.y for the leap!
			if spr3 != null:
				n3.position = Vector3(p.x, start_p.y, p.z)
				spr3.offset.y = base_off_y + ((p.y - start_p.y) + arc_y) / maxf(0.001, spr3.pixel_size)
			else:
				p.y += arc_y
				n3.position = p
			spark_cd -= dt
			if spark_cd <= 0.0:
				spark_cd = 0.055
				_spawn_3d_trail_streak(Vector3(p.x, p.y + arc_y + 0.75, p.z), trail_color, 0.065, 0.45 if keep_visible_at_progress <= 0.0 else 0.0)
			await get_tree().process_frame
		if keep_visible_at_progress <= 0.0 and is_instance_valid(n3):
			n3.visible = false
	elif actor is Node2D:
		var n2 := actor as Node2D
		var s2 := n2.position
		var off2: Vector2 = exit_offset as Vector2 if exit_offset is Vector2 else Vector2(120.0, -40.0)
		var e2 := s2 + off2
		var elapsed2 := 0.0
		while elapsed2 < maxf(0.10, duration) and is_instance_valid(n2):
			elapsed2 += maxf(0.01, get_process_delta_time())
			var u2 := clampf(elapsed2 / maxf(0.10, duration), 0.0, 1.0)
			var p2 := s2.lerp(e2, u2)
			p2.y -= sin(u2 * PI) * arc_height * 16.0
			n2.position = p2.round()
			await get_tree().process_frame
		if is_instance_valid(n2):
			n2.visible = false


func sky_flyby_shadow(
	species_id: String,
	start_pos: Variant = Vector3(-9.5, 3.6, -2.5),
	end_pos: Variant = Vector3(9.5, 4.4, -2.5),
	contrail_color: Color = Color("#78EEFF"),
	duration: float = 0.78
) -> void:
	## High-speed sky shadow silhouette & elemental contrail sweep (Kanto Birds / Eon Duo).
	var sp_key := species_id.strip_edges().to_lower()
	if AudioManager != null:
		AudioManager.play_cry(sp_key, -3.0)
		AudioManager.play_sfx("combat_dodge_whoosh", 0.06, -4.0)

	if is_instance_valid(_active_stage_3d):
		var s3: Vector3 = start_pos as Vector3 if start_pos is Vector3 else Vector3(-9.0, 3.6, -2.2)
		var e3: Vector3 = end_pos as Vector3 if end_pos is Vector3 else Vector3(9.0, 4.2, -2.2)
		var flyer := spawn_overworld_roamer(sp_key, s3, 2.25, contrail_color) as Node3D
		if flyer == null:
			return
		# Dark ground shadow racing beneath the aerial flyby
		var g_shadow := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 1.25
		cm.bottom_radius = 1.25
		cm.height = 0.02
		cm.radial_segments = 16
		g_shadow.mesh = cm
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.02, 0.03, 0.08, 0.58)
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		g_shadow.material_override = sm
		g_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_active_stage_3d.add_child(g_shadow)
		_vfx_nodes_3d.append(g_shadow)

		# Glowing elemental contrail ribbon along the trajectory
		var ribbon := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(s3.distance_to(e3), 0.16, 0.12)
		ribbon.mesh = bm
		ribbon.position = (s3 + e3) * 0.5 + Vector3(0.0, 0.65, 0.0)
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = contrail_color.lightened(0.25)
		rmat.emission_enabled = true
		rmat.emission = contrail_color
		rmat.emission_energy_multiplier = 2.4
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ribbon.material_override = rmat
		ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_active_stage_3d.add_child(ribbon)
		_vfx_nodes_3d.append(ribbon)

		var elapsed := 0.0
		var dur := maxf(0.14, duration)
		while elapsed < dur and is_instance_valid(flyer):
			var dt := get_process_delta_time()
			elapsed += maxf(0.01, dt)
			var u := clampf(elapsed / dur, 0.0, 1.0)
			var cur := s3.lerp(e3, u)
			flyer.position = cur
			if is_instance_valid(g_shadow):
				g_shadow.position = Vector3(cur.x, 0.05, cur.z + 1.4)
			_spawn_3d_trail_streak(cur + Vector3(0.0, 0.65, 0.0), contrail_color, 0.055, 0.36)
			await get_tree().process_frame
		if is_instance_valid(flyer):
			flyer.visible = false
		if is_instance_valid(g_shadow):
			g_shadow.queue_free()
		if is_instance_valid(ribbon):
			var rtw := ribbon.create_tween()
			rtw.tween_property(rmat, "albedo_color:a", 0.0, 0.45)
			rtw.tween_callback(ribbon.queue_free)
	else:
		await get_tree().create_timer(minf(duration, 0.25)).timeout


func blink_teleport_out(
	actor: Node,
	ring_color: Color = Color("#FFA6E8"),
	duration: float = 0.72,
	peek_hop: bool = false
) -> void:
	## Playful optional peek-hop + crisp pixel blink-out & expanding psychic/lunar ring (Mesprit / Cresselia / Mew).
	if not is_instance_valid(actor):
		return
	var sp_id := str(actor.get_meta("species_id", ""))
	if AudioManager != null and not sp_id.is_empty():
		AudioManager.play_cry(sp_id, -2.5)

	if actor is Node3D:
		var n3 := actor as Node3D
		if peek_hop:
			var orig := n3.position
			var spr_hop := n3.get_node_or_null("Sprite") as Sprite3D
			var tw_p := n3.create_tween()
			tw_p.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if spr_hop != null:
				var base_off_h := float(spr_hop.get_meta("base_offset_y", spr_hop.offset.y))
				var hop_px := 0.45 / maxf(0.001, spr_hop.pixel_size)
				tw_p.set_parallel(true)
				tw_p.tween_property(n3, "position", orig + Vector3(-0.85, 0.0, 0.35), 0.26)
				tw_p.tween_property(spr_hop, "offset:y", base_off_h + hop_px, 0.26)
				tw_p.chain().tween_property(spr_hop, "offset:y", base_off_h, 0.16)
			else:
				tw_p.tween_property(n3, "position", orig + Vector3(-0.85, 0.45, 0.35), 0.26)
				tw_p.tween_property(n3, "position", orig + Vector3(-0.85, 0.0, 0.35), 0.16)
			await tw_p.finished

		# Rapid pixel-snapped blink flickers
		for bi in range(4):
			if not is_instance_valid(n3):
				break
			n3.visible = (bi % 2 == 1)
			await get_tree().create_timer(0.065).timeout

		# Expanding nearest-neighbor psychic/lunar torus ring + star burst
		if is_instance_valid(_active_stage_3d) and is_instance_valid(n3):
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.42
			tm.outer_radius = 0.56
			tm.rings = 24
			ring.mesh = tm
			ring.position = n3.position + Vector3(0.0, 0.85, 0.0)
			ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			var rmat := StandardMaterial3D.new()
			rmat.albedo_color = ring_color
			rmat.emission_enabled = true
			rmat.emission = ring_color
			rmat.emission_energy_multiplier = 2.6
			rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			ring.material_override = rmat
			_active_stage_3d.add_child(ring)
			_vfx_nodes_3d.append(ring)

			_spawn_3d_spark_burst(n3.position + Vector3(0.0, 0.85, 0.0), ring_color, 12, 1.65)
			if AudioManager != null:
				AudioManager.play_sfx("shiny_twinkle", 0.04, -2.5)
			n3.visible = false
			var tw_r := ring.create_tween()
			tw_r.set_parallel(true)
			tw_r.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			tw_r.tween_property(ring, "scale", Vector3(3.4, 3.4, 3.4), maxf(0.25, duration * 0.6))
			tw_r.tween_property(rmat, "albedo_color:a", 0.0, maxf(0.25, duration * 0.6))
			await tw_r.finished
			if is_instance_valid(ring):
				ring.queue_free()
	else:
		await get_tree().create_timer(minf(duration, 0.25)).timeout


func _spawn_3d_lightning_bolt(p_start: Vector3, p_end: Vector3, col: Color, stay_sec: float = 0.45) -> Node3D:
	if not is_instance_valid(_active_stage_3d):
		return null
	var root := Node3D.new()
	root.name = "PixelLightningBolt"
	_active_stage_3d.add_child(root)
	_vfx_nodes_3d.append(root)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col.lightened(0.32)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 3.2
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var segs := 5
	var prev := p_start
	for si in range(1, segs + 1):
		var u := float(si) / float(segs)
		var nxt := p_start.lerp(p_end, u)
		if si < segs:
			nxt += Vector3(0.42 if (si % 2 == 0) else -0.42, 0.14 if (si % 2 == 1) else -0.10, 0.12)
		var seg := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.11, prev.distance_to(nxt), 0.11)
		seg.mesh = bm
		seg.position = (prev + nxt) * 0.5
		seg.material_override = mat
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(seg)
		if prev.distance_to(nxt) > 0.02:
			var dir := (nxt - prev).normalized()
			var up_axis := Vector3.UP
			if absf(dir.dot(up_axis)) < 0.99:
				var axis := up_axis.cross(dir).normalized()
				var ang := acos(clampf(up_axis.dot(dir), -1.0, 1.0))
				seg.rotate(axis, ang)
		prev = nxt
	if stay_sec > 0.0:
		var tw := root.create_tween()
		tw.tween_interval(stay_sec)
		tw.tween_callback(root.queue_free)
	return root


func storm_clash_and_scatter(
	actor_a: Node,
	actor_b: Node,
	clash_center: Variant = Vector3(0.0, 2.0, -2.0),
	duration: float = 1.15,
	hold_at_clash_callback: Callable = Callable()
) -> void:
	## Spirals Tornadus (emerald gale) & Thundurus (amber-cyan storm lightning) into a mid-air clash,
	## fires shockwave lightning + shake, optionally pauses for capture callback, then scatters both!
	if not is_instance_valid(actor_a) or not is_instance_valid(actor_b):
		return
	var c3: Vector3 = clash_center as Vector3 if clash_center is Vector3 else Vector3(0.0, 2.0, -2.0)

	if AudioManager != null:
		AudioManager.play_cry("tornadus", -2.5)
		AudioManager.play_cry("thundurus", -2.5)
		AudioManager.play_sfx("beam_clash", 0.0, -2.0)

	if actor_a is Node3D and actor_b is Node3D:
		var na := actor_a as Node3D
		var nb := actor_b as Node3D
		var start_a := na.position
		var start_b := nb.position
		var clash_a := c3 + Vector3(-1.85, 0.25, 0.0)
		var clash_b := c3 + Vector3(1.85, 0.35, 0.0)

		# Phase 1: Spiral converge into clash_center
		var tw_in := create_tween()
		tw_in.set_parallel(true)
		tw_in.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw_in.tween_property(na, "position", clash_a, maxf(0.18, duration * 0.36))
		tw_in.tween_property(nb, "position", clash_b, maxf(0.18, duration * 0.36))
		await tw_in.finished

		# Phase 2: Mid-air Tempest Clash (emerald cyclone ring + jagged amber/cyan lightning bolts + storm flash!)
		var clash_vfx: Array[Node] = []
		if is_instance_valid(_active_stage_3d):
			var gale_ring := MeshInstance3D.new()
			var gtm := TorusMesh.new()
			gtm.inner_radius = 1.48
			gtm.outer_radius = 1.60
			gtm.rings = 32
			gale_ring.mesh = gtm
			gale_ring.position = clash_a + Vector3(0.0, 0.72, -0.15)
			gale_ring.rotation_degrees = Vector3(24.0, 0.0, 14.0)
			var gmat := StandardMaterial3D.new()
			gmat.albedo_color = Color("#46F098")
			gmat.emission_enabled = true
			gmat.emission = Color("#34E88A")
			gmat.emission_energy_multiplier = 2.6
			gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			gale_ring.material_override = gmat
			_active_stage_3d.add_child(gale_ring)
			clash_vfx.append(gale_ring)
			_vfx_nodes_3d.append(gale_ring)

			var bolt_stay := 0.0 if hold_at_clash_callback.is_valid() else 0.42
			var b1 := _spawn_3d_lightning_bolt(Vector3(clash_b.x, 7.6, clash_b.z), clash_b + Vector3(0.0, 0.8, 0.0), Color("#FFE24A"), bolt_stay)
			var b2 := _spawn_3d_lightning_bolt(clash_a + Vector3(0.2, 0.9, 0.0), clash_b + Vector3(-0.2, 0.9, 0.0), Color("#6CE6FF"), bolt_stay)
			var b3 := _spawn_3d_lightning_bolt(Vector3(c3.x - 3.6, 7.4, c3.z - 1.5), Vector3(c3.x - 2.4, 0.4, c3.z - 0.8), Color("#F4A236"), bolt_stay)
			for bn in [b1, b2, b3]:
				if bn != null:
					clash_vfx.append(bn)
			_spawn_3d_spark_burst(c3 + Vector3(0.0, 0.85, 0.2), Color("#66F4AA"), 10, 1.9)
			_spawn_3d_spark_burst(c3 + Vector3(0.2, 0.95, 0.2), Color("#FFE24A"), 10, 2.1)

		await camera_pan_and_shake(c3, 0.26, 7.0)
		if hold_at_clash_callback.is_valid():
			await hold_at_clash_callback.call()

		for cv in clash_vfx:
			if is_instance_valid(cv):
				cv.queue_free()

		# Phase 3: Scatter outward in opposite directions!
		var tw_out := create_tween()
		tw_out.set_parallel(true)
		tw_out.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		tw_out.tween_property(na, "position", start_a + Vector3(-8.5, 4.2, -3.0), maxf(0.22, duration * 0.36))
		tw_out.tween_property(nb, "position", start_b + Vector3(8.5, 4.2, -3.0), maxf(0.22, duration * 0.36))
		await tw_out.finished
		if is_instance_valid(na):
			na.visible = false
		if is_instance_valid(nb):
			nb.visible = false
	else:
		await get_tree().create_timer(minf(duration, 0.25)).timeout


func ash_sprint_past(
	actor: Node,
	start_pos: Variant = Vector3(-7.8, 0.0, 1.8),
	end_pos: Variant = Vector3(8.4, 0.0, 1.8),
	duration: float = 0.52
) -> void:
	## High-speed static ash-squall sprint with electric pixel afterimages (Fulguiraptor).
	if not is_instance_valid(actor):
		return
	var sp_id := str(actor.get_meta("species_id", "fulguiraptor"))
	if AudioManager != null:
		AudioManager.play_cry(sp_id, -2.0)
		AudioManager.play_sfx("combat_dodge_whoosh", 0.08, -2.5)

	if actor is Node3D:
		var n3 := actor as Node3D
		var s3: Vector3 = start_pos as Vector3 if start_pos is Vector3 else Vector3(-7.5, 0.0, 1.6)
		var e3: Vector3 = end_pos as Vector3 if end_pos is Vector3 else Vector3(8.2, 0.0, 1.6)
		n3.position = s3
		var spr := n3.get_node_or_null("Sprite") as Sprite3D
		var elapsed := 0.0
		var dur := maxf(0.14, duration)
		var ghost_cd := 0.0
		while elapsed < dur and is_instance_valid(n3):
			var dt := get_process_delta_time()
			elapsed += maxf(0.01, dt)
			var u := clampf(elapsed / dur, 0.0, 1.0)
			n3.position = s3.lerp(e3, u)
			ghost_cd -= dt
			if ghost_cd <= 0.0 and spr != null and is_instance_valid(_active_stage_3d):
				ghost_cd = 0.075
				var ghost := Sprite3D.new()
				ghost.texture = spr.texture
				ghost.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				ghost.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
				ghost.shaded = false
				ghost.transparent = true
				ghost.pixel_size = spr.pixel_size
				ghost.modulate = Color(1.0, 0.84, 0.34, 0.72)
				ghost.position = n3.position + spr.position
				_active_stage_3d.add_child(ghost)
				_vfx_nodes_3d.append(ghost)
				var gtw := ghost.create_tween()
				gtw.tween_property(ghost, "modulate:a", 0.0, 0.32)
				gtw.tween_callback(ghost.queue_free)
				_spawn_3d_trail_streak(n3.position + Vector3(0.0, 0.8, 0.0), Color("#FFE24A"), 0.055, 0.35)
			await get_tree().process_frame
		if is_instance_valid(n3):
			n3.visible = false
	else:
		await get_tree().create_timer(minf(duration, 0.2)).timeout


func trigger_weather_flash(weather_type: String, duration: float = 0.65) -> void:
	## Full-screen nearest-neighbor weather tint flash + elemental pixel particle burst.
	if is_instance_valid(_weather_tween):
		_weather_tween.kill()
		_weather_tween = null
	if is_instance_valid(_weather_layer):
		_weather_layer.queue_free()
		_weather_layer = null

	var wt := weather_type.strip_edges().to_lower()
	var flash_col := Color("#F4A236")
	var particle_col := Color("#FFE074")
	var sfx_id := "shiny_twinkle"
	var grav := Vector2(0.0, 18.0)
	var vel_dir := Vector2(0.0, 1.0)

	match wt:
		"volcanic_spark":
			flash_col = Color("#FF8C36")
			particle_col = Color("#FFD464")
			sfx_id = "combat_hit_super"
			grav = Vector2(0.0, -24.0)
		"tri_element_gale":
			flash_col = Color("#78E8FF")
			particle_col = Color("#FFE054")
			sfx_id = "combat_dodge_whoosh"
			grav = Vector2(46.0, 12.0)
		"eon_prism":
			flash_col = Color("#74B8FF")
			particle_col = Color("#FF7488")
			sfx_id = "shiny_chime"
			grav = Vector2(36.0, -10.0)
		"psychic_ripple":
			flash_col = Color("#D672FF")
			particle_col = Color("#FFA4E8")
			sfx_id = "shiny_twinkle"
			grav = Vector2(0.0, -16.0)
		"lunar_moonbeam":
			flash_col = Color("#94E8FF")
			particle_col = Color("#D8F8FF")
			sfx_id = "shiny_chime"
			grav = Vector2(0.0, 26.0)
		"amber_storm":
			flash_col = Color("#FFE45C")
			particle_col = Color("#54F09E")
			sfx_id = "beam_clash"
			grav = Vector2(-58.0, 44.0)
			if WeatherManager != null:
				WeatherManager.set_weather("amber_storm", true)
		"amber_shimmer":
			flash_col = Color("#FFB2EC")
			particle_col = Color("#FFE89C")
			sfx_id = "shiny_chime"
			grav = Vector2(0.0, -14.0)
		"ash_squall":
			flash_col = Color("#FFD84A")
			particle_col = Color("#B8A8C8")
			sfx_id = "combat_hit_super"
			grav = Vector2(72.0, 8.0)

	if AudioManager != null:
		AudioManager.play_sfx(sfx_id, 0.04, -3.5)

	_weather_layer = CanvasLayer.new()
	_weather_layer.name = "RoamerCutsceneWeatherFlashLayer"
	_weather_layer.layer = 78
	_weather_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_weather_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_weather_layer.add_child(root)

	var flash := ColorRect.new()
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.color = Color(flash_col.r, flash_col.g, flash_col.b, 0.34)
	root.add_child(flash)

	var pt := CPUParticles2D.new()
	pt.name = "WeatherFlashParticles"
	pt.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pt.texture = _get_pixel_spark_texture()
	pt.position = Vector2(192.0, 100.0)
	pt.amount = 28
	pt.lifetime = maxf(0.45, duration)
	pt.one_shot = true
	pt.explosiveness = 0.65
	pt.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	pt.emission_rect_extents = Vector2(184.0, 96.0)
	pt.direction = vel_dir
	pt.gravity = grav
	pt.initial_velocity_min = 18.0
	pt.initial_velocity_max = 52.0
	pt.scale_amount_min = 0.75
	pt.scale_amount_max = 1.25
	pt.color = particle_col
	root.add_child(pt)
	pt.emitting = true

	_weather_tween = create_tween()
	_weather_tween.tween_property(flash, "color:a", 0.0, maxf(0.18, duration * 0.72))
	_weather_tween.tween_interval(maxf(0.10, duration * 0.35))
	_weather_tween.tween_callback(_dismiss_weather_layer)


func _dismiss_weather_layer() -> void:
	if is_instance_valid(_weather_tween):
		_weather_tween.kill()
		_weather_tween = null
	if is_instance_valid(_weather_layer):
		_weather_layer.queue_free()
		_weather_layer = null


# ==============================================================================
# CARVED-BRONZE SNAPPY CUTSCENE DIALOGUE & ROAMER RADAR UNLOCK TOAST
# ==============================================================================

func _unhandled_input(event: InputEvent) -> void:
	if not _dlg_open:
		return
	var pressed := false
	if event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			pressed = true
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			pressed = true
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed and jb.button_index == JOY_BUTTON_A:
			pressed = true
	if pressed:
		_handle_dialogue_press()
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func _handle_dialogue_press() -> void:
	if not _dlg_open:
		return
	if _dlg_typing:
		# Classic instant-reveal + 0.12s debounce so rapid taps never skip lines accidentally
		_dlg_typing = false
		_dlg_debounce = ADVANCE_DEBOUNCE_SEC
		if is_instance_valid(_dlg_body_lbl):
			_dlg_body_lbl.visible_characters = -1
		if is_instance_valid(_dlg_arrow_lbl):
			_dlg_arrow_lbl.visible = true
		return
	if _dlg_debounce > 0.0:
		return
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -3.5)
	_dlg_confirmed = true


func _process(delta: float) -> void:
	if not _dlg_open:
		return
	if _dlg_debounce > 0.0:
		_dlg_debounce = maxf(0.0, _dlg_debounce - delta)
	if _dlg_typing and is_instance_valid(_dlg_body_lbl):
		var ff := FAST_FORWARD_MULT if (Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_X)) else 1.0
		var instant_mode := (TrainerSettings != null and "text_speed" in TrainerSettings and str(TrainerSettings.text_speed).to_lower() == "instant")
		if instant_mode:
			_dlg_body_lbl.visible_characters = -1
			_dlg_typing = false
			if is_instance_valid(_dlg_arrow_lbl):
				_dlg_arrow_lbl.visible = true
		else:
			_dlg_char_accum += delta * 46.0 * ff
			var shown := int(floorf(_dlg_char_accum))
			if shown >= _dlg_full_text.length():
				_dlg_body_lbl.visible_characters = -1
				_dlg_typing = false
				if is_instance_valid(_dlg_arrow_lbl):
					_dlg_arrow_lbl.visible = true
			else:
				_dlg_body_lbl.visible_characters = shown
	elif not _dlg_typing and _dlg_auto_timer >= 0.0:
		_dlg_auto_timer -= delta
		if _dlg_auto_timer <= 0.0:
			_dlg_confirmed = true


func show_cutscene_dialogue(
	speaker_name: String,
	subtitle: String,
	body_text: String,
	portrait_path: String = "",
	auto_advance_sec: float = -1.0,
	keep_open: bool = false
) -> void:
	## Displays a Carved Aged-Bronze & Dark-Basalt 9-slice snappy dialogue box (ZERO StyleBoxFlat!).
	close_cutscene_dialogue()
	_dialogue_layer = CanvasLayer.new()
	_dialogue_layer.name = "RoamerCutsceneDialogueLayer"
	_dialogue_layer.layer = 86
	_dialogue_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_dialogue_layer)
	if MesozoicUIStyle != null:
		MesozoicUIStyle.register_active_dialogue(_dialogue_layer)

	var fnt := MesozoicUIStyle.get_pixel_font()
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	margin.offset_top = -62.0
	margin.offset_bottom = -6.0
	margin.offset_left = 10.0
	margin.offset_right = -10.0
	margin.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_dialogue_layer.add_child(margin)

	var panel := PanelContainer.new()
	panel.name = "RoamerCutsceneDialoguePanel"
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 11.0, 8.0, 11.0, 8.0))
	margin.add_child(panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	panel.add_child(hb)

	if not portrait_path.is_empty() and ResourceLoader.exists(portrait_path):
		var bezel := PanelContainer.new()
		bezel.name = "PortraitBezel"
		bezel.custom_minimum_size = Vector2(36.0, 36.0)
		bezel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bezel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bezel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_amber", 3.0, 3.0, 3.0, 3.0))
		hb.add_child(bezel)

		var p_rect := TextureRect.new()
		p_rect.texture = ResourceLoader.load(portrait_path) as Texture2D
		p_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		p_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		p_rect.custom_minimum_size = Vector2(30.0, 30.0)
		bezel.add_child(p_rect)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 2)
	hb.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	vb.add_child(hdr)

	var sp_lbl := Label.new()
	sp_lbl.text = speaker_name.to_upper()
	sp_lbl.add_theme_font_override("font", fnt)
	sp_lbl.add_theme_font_size_override("font_size", 6)
	sp_lbl.add_theme_color_override("font_color", Color("#FFD872"))
	sp_lbl.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	sp_lbl.add_theme_constant_override("shadow_offset_x", 1)
	sp_lbl.add_theme_constant_override("shadow_offset_y", 1)
	hdr.add_child(sp_lbl)

	if not subtitle.is_empty():
		var sub_lbl := Label.new()
		sub_lbl.text = "· " + subtitle.to_upper()
		sub_lbl.add_theme_font_override("font", fnt)
		sub_lbl.add_theme_font_size_override("font_size", 5)
		sub_lbl.add_theme_color_override("font_color", Color("#B9A98A"))
		hdr.add_child(sub_lbl)

	var body_row := HBoxContainer.new()
	body_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_row.add_theme_constant_override("separation", 4)
	vb.add_child(body_row)

	_dlg_body_lbl = Label.new()
	_dlg_body_lbl.text = body_text
	_dlg_body_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dlg_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_body_lbl.add_theme_font_override("font", fnt)
	_dlg_body_lbl.add_theme_font_size_override("font_size", 5)
	_dlg_body_lbl.add_theme_color_override("font_color", Color("#F4EBD6"))
	body_row.add_child(_dlg_body_lbl)

	_dlg_arrow_lbl = Label.new()
	_dlg_arrow_lbl.text = "▾"
	_dlg_arrow_lbl.size_flags_vertical = Control.SIZE_SHRINK_END
	_dlg_arrow_lbl.add_theme_font_override("font", fnt)
	_dlg_arrow_lbl.add_theme_font_size_override("font_size", 6)
	_dlg_arrow_lbl.add_theme_color_override("font_color", Color("#F4A236"))
	body_row.add_child(_dlg_arrow_lbl)

	_dlg_full_text = body_text
	_dlg_confirmed = false
	_dlg_debounce = 0.0
	_dlg_auto_timer = auto_advance_sec
	if auto_advance_sec >= 0.0:
		_dlg_body_lbl.visible_characters = -1
		_dlg_typing = false
		_dlg_arrow_lbl.visible = true
	else:
		_dlg_body_lbl.visible_characters = 0
		_dlg_char_accum = 0.0
		_dlg_typing = true
		_dlg_arrow_lbl.visible = false
	_dlg_open = true

	if keep_open:
		_dlg_body_lbl.visible_characters = -1
		_dlg_typing = false
		_dlg_arrow_lbl.visible = true
		return

	var my_seq := _play_seq
	while _dlg_open and not _dlg_confirmed and is_inside_tree() and my_seq == _play_seq:
		await get_tree().process_frame
	if my_seq == _play_seq:
		close_cutscene_dialogue()


func close_cutscene_dialogue() -> void:
	var was_open := _dlg_open or is_instance_valid(_dialogue_layer)
	_dlg_open = false
	_dlg_typing = false
	_dlg_confirmed = false
	if is_instance_valid(_dialogue_layer):
		if MesozoicUIStyle != null:
			MesozoicUIStyle.unregister_active_dialogue(_dialogue_layer)
		_dialogue_layer.queue_free()
		_dialogue_layer = null
	if was_open and MesozoicUIStyle != null:
		MesozoicUIStyle.mark_dialogue_just_closed()
	_dlg_body_lbl = null
	_dlg_arrow_lbl = null


func show_roamer_unlocked_toast(names: Array[String], species_ids: Array[String] = [], hold_sec: float = 2.6, keep_open: bool = false) -> CanvasLayer:
	## Displays a Carved Aged-Bronze 9-slice banner ("ROAMER RADAR UPDATED — <NAMES> NOW ROAMING THE KINDLE ISLES")
	## and unlocks every listed species cleanly in RoamingLegendaryManager!
	var unlocked_ids: Array[String] = []
	for sp in species_ids:
		var clean_sp := sp.strip_edges().to_lower()
		if clean_sp.is_empty():
			continue
		if RoamingLegendaryManager != null:
			RoamingLegendaryManager.unlock_roamer(clean_sp, false, "", false)
		unlocked_ids.append(clean_sp)

	dismiss_roamer_unlocked_toast()

	var clean_names: Array[String] = []
	for nm in names:
		var s := nm.strip_edges().to_upper()
		if not s.is_empty():
			clean_names.append(s)
	var joined := ", ".join(PackedStringArray(clean_names)) if not clean_names.is_empty() else "LEGENDARY ANOMALY"
	var banner_text := "ROAMER RADAR UPDATED — %s NOW ROAMING THE KINDLE ISLES" % joined

	if AudioManager != null:
		AudioManager.play_sfx("sfx_pokenav_radar", 0.02, -2.0)

	_toast_layer = CanvasLayer.new()
	_toast_layer.name = "RoamerRadarUnlockedToastLayer"
	_toast_layer.layer = 90
	_toast_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_toast_layer)

	var top_box := CenterContainer.new()
	top_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_box.offset_top = 8.0
	top_box.offset_bottom = 36.0
	top_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_toast_layer.add_child(top_box)

	var card := PanelContainer.new()
	card.name = "RoamerRadarUnlockedCard"
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 11.0, 6.0, 11.0, 6.0))
	top_box.add_child(card)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(hb)

	var ico := TextureRect.new()
	ico.texture = MesozoicUIStyle.make_amber_spark4_icon(8)
	ico.custom_minimum_size = Vector2(8.0, 8.0)
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hb.add_child(ico)

	var lbl := Label.new()
	lbl.name = "RoamerRadarUnlockedLabel"
	lbl.text = banner_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
	lbl.add_theme_font_size_override("font_size", 5)
	lbl.add_theme_color_override("font_color", Color("#FFE484"))
	lbl.add_theme_color_override("font_shadow_color", Color("#0B0906"))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	hb.add_child(lbl)

	roamer_unlocked_toast_shown.emit(clean_names, unlocked_ids)

	if not keep_open and hold_sec > 0.0:
		_toast_tween = create_tween()
		_toast_tween.tween_interval(hold_sec)
		_toast_tween.tween_property(card, "modulate:a", 0.0, 0.35)
		_toast_tween.tween_callback(dismiss_roamer_unlocked_toast)
	return _toast_layer


func dismiss_roamer_unlocked_toast() -> void:
	if is_instance_valid(_toast_tween):
		_toast_tween.kill()
		_toast_tween = null
	if is_instance_valid(_toast_layer):
		_toast_layer.queue_free()
		_toast_layer = null


func _cleanup_vfx() -> void:
	for n in _vfx_nodes_3d:
		if is_instance_valid(n):
			n.queue_free()
	_vfx_nodes_3d.clear()
	for n2 in _vfx_nodes_2d:
		if is_instance_valid(n2):
			n2.queue_free()
	_vfx_nodes_2d.clear()


# ==============================================================================
# MASTER 7-CUTSCENE RUNNER
# ==============================================================================

func play_cutscene(event_id: String, scene_node: Node = null, options: Dictionary = {}) -> Dictionary:
	## Runs one of the 7 Roaming Legendary release cutscenes once, locks/unlocks player input cleanly,
	## unlocks its roamers in GameState.roaming_legendaries, and persists GameState.seen_roamer_cutscenes[event_id].
	var eid := event_id.strip_edges().to_lower()
	var sub_key := str(options.get("sub_key", "")).strip_edges().to_lower()
	var ignore_gates := bool(options.get("ignore_gates", false))
	var fast_mode := bool(options.get("fast_mode", false))
	var auto_advance := float(options.get("auto_advance_sec", 0.06 if fast_mode else -1.0))
	var on_climax_capture: Callable = options.get("on_climax_capture", Callable()) as Callable

	if _is_playing:
		if not is_instance_valid(_active_scene):
			abort_active_cutscene()
		else:
			return { "ok": false, "reason": "busy" }
	var elig := can_trigger_cutscene(eid, sub_key, ignore_gates)
	if not bool(elig.get("ok", false)):
		return elig

	var def := get_cutscene_def(eid)
	_play_seq += 1
	var my_seq := _play_seq
	_is_playing = true
	_bind_scene_context(scene_node)
	_set_all_players_locked(scene_node, true)
	_set_scene_hud_visible(scene_node, false)
	cutscene_started.emit(eid)

	var t_scale := 0.25 if fast_mode else 1.0
	var unlocked_species: Array[String] = []
	var toast_names: Array[String] = []
	var granted_key_item := ""

	# Dispatch per cutscene choreography!
	match eid:
		"event_johto_beasts":
			var res := await _run_johto_beasts(def, t_scale, auto_advance, on_climax_capture)
			unlocked_species.assign(res["species"])
			toast_names.assign(res["names"])
		"event_kanto_birds":
			var res := await _run_kanto_birds(def, t_scale, auto_advance)
			unlocked_species.assign(res["species"])
			toast_names.assign(res["names"])
		"event_eon_duo":
			var res := await _run_eon_duo(def, t_scale, auto_advance)
			unlocked_species.assign(res["species"])
			toast_names.assign(res["names"])
		"event_sinnoh_roamers":
			var res := await _run_sinnoh_roamers(def, sub_key, t_scale, auto_advance)
			unlocked_species.assign(res["species"])
			toast_names.assign(res["names"])
			granted_key_item = str(res.get("granted_key_item", ""))
		"event_forces_of_nature":
			var res := await _run_forces_of_nature(def, t_scale, auto_advance, on_climax_capture)
			unlocked_species.assign(res["species"])
			toast_names.assign(res["names"])
		"event_mew_clearing":
			var res := await _run_mew_clearing(def, t_scale, auto_advance)
			unlocked_species.assign(res["species"])
			toast_names.assign(res["names"])
			granted_key_item = str(res.get("granted_key_item", ""))
		"event_fulguiraptor_squall":
			var res := await _run_fulguiraptor_squall(def, t_scale, auto_advance)
			unlocked_species.assign(res["species"])
			toast_names.assign(res["names"])
			if GameState != null:
				GameState.set_flag("act2_ash_squall_triggered", true, false)

	if my_seq != _play_seq:
		return { "ok": false, "reason": "aborted" }

	# Grant Key Items (lunar_feather / old_amber_chart) cleanly in GameState!
	if not granted_key_item.is_empty() and GameState != null:
		GameState.add_item(granted_key_item, 1, false)
		GameState.set_flag("has_" + granted_key_item, true, false)

	# Persist one-time seen flag in GameState.seen_roamer_cutscenes!
	if GameState != null:
		if eid == "event_sinnoh_roamers" and not sub_key.is_empty():
			GameState.seen_roamer_cutscenes["event_sinnoh_roamers_" + sub_key] = true
			if bool(GameState.seen_roamer_cutscenes.get("event_sinnoh_roamers_mesprit", false)) \
					and bool(GameState.seen_roamer_cutscenes.get("event_sinnoh_roamers_cresselia", false)):
				GameState.seen_roamer_cutscenes["event_sinnoh_roamers"] = true
		else:
			GameState.seen_roamer_cutscenes[eid] = true
			if eid == "event_sinnoh_roamers":
				GameState.seen_roamer_cutscenes["event_sinnoh_roamers_mesprit"] = true
				GameState.seen_roamer_cutscenes["event_sinnoh_roamers_cresselia"] = true
		var sflag := str(def.get("story_flag", "")).strip_edges()
		if not sflag.is_empty():
			GameState.set_flag(sflag, true, false)

	# Show Carved-Bronze Radar Updated Toast & unlock all species in RoamingLegendaryManager!
	if not unlocked_species.is_empty():
		show_roamer_unlocked_toast(toast_names, unlocked_species, 0.35 if fast_mode else 2.6, false)

	await restore_camera(0.12 if fast_mode else 0.32)
	if my_seq != _play_seq:
		return { "ok": false, "reason": "aborted" }
	_disconnect_scene_exit_watch()
	_cleanup_vfx()
	close_cutscene_dialogue()
	_set_scene_hud_visible(scene_node, true)
	_set_all_players_locked(scene_node, false)
	_is_playing = false
	cutscene_finished.emit(eid, unlocked_species)

	return {
		"ok": true,
		"event_id": eid,
		"sub_key": sub_key,
		"unlocked_species": unlocked_species,
		"granted_key_item": granted_key_item,
	}


# ==============================================================================
# INDIVIDUAL CHOREOGRAPHIES FOR ALL 7 CUTSCENES
# ==============================================================================

func _run_johto_beasts(def: Dictionary, t_scale: float, auto_advance: float, on_climax_capture: Callable) -> Dictionary:
	# Seat all 3 Johto Beasts squarely atop their Elemental Floor Rings on the Sparkcrag Sanctum dais:
	#   West Yellow Ring = Raikou (-2.35, 0.46, -2.2)
	#   Center Cyan Ring = Suicune (0.0, 0.50, -1.65)
	#   East Orange Ring = Entei  (2.35, 0.46, -2.2)
	var raikou := spawn_overworld_roamer("raikou", Vector3(-2.35, 0.46, -2.2), 2.15, Color("#FFE044"))
	var entei := spawn_overworld_roamer("entei", Vector3(2.35, 0.46, -2.2), 2.25, Color("#FF6A32"))
	var suicune := spawn_overworld_roamer("suicune", Vector3(0.0, 0.50, -1.65), 2.25, Color("#56E0FF"))

	trigger_weather_flash("volcanic_spark", 0.65 * t_scale)
	await camera_pan_and_shake(Vector3(0.0, 1.3, -1.8), 0.45 * t_scale, 5.5)
	if not _is_playing:
		return { "species": [], "names": [] }

	var dlgs: Array = def.get("dialogue", []) as Array
	if dlgs.size() >= 1:
		var d0: Dictionary = dlgs[0] as Dictionary
		await show_cutscene_dialogue(str(d0.get("speaker", "")), str(d0.get("subtitle", "")), str(d0.get("text", "")), str(d0.get("portrait", "")), auto_advance)
	if not _is_playing:
		return { "species": [], "names": [] }

	# Raikou & Entei vault out in dramatic elemental arcs; Suicune pauses 0.8s facing the player!
	if on_climax_capture.is_valid():
		# Stage peak sanctum awakening frame: Raikou seated in the left yellow ring, Suicune in the center cyan ring,
		# and Entei in the right orange ring — all three paws planted firmly on the stone rings with elemental sparks!
		_spawn_3d_spark_burst(Vector3(-2.35, 1.15, -2.10), Color("#FFE044"), 10, 1.15)
		_spawn_3d_spark_burst(Vector3(0.0, 1.25, -1.55), Color("#56E0FF"), 12, 1.30)
		_spawn_3d_spark_burst(Vector3(2.35, 1.15, -2.10), Color("#FF6A32"), 10, 1.15)
		if dlgs.size() >= 2:
			var d1: Dictionary = dlgs[1] as Dictionary
			await show_cutscene_dialogue(str(d1.get("speaker", "")), str(d1.get("subtitle", "")), str(d1.get("text", "")), str(d1.get("portrait", "")), -1.0, true)
		show_roamer_unlocked_toast(["RAIKOU", "ENTEI", "SUICUNE"], ["raikou", "entei", "suicune"], 0.0, true)
		await get_tree().process_frame
		await get_tree().process_frame
		await on_climax_capture.call()
		close_cutscene_dialogue()
		dismiss_roamer_unlocked_toast()
		await leap_arc_out(raikou, Vector3(-6.2, 0.8, -2.8), 2.8, 0.40 * t_scale, 0.0, false, Color("#FFE044"))
		await leap_arc_out(entei, Vector3(6.2, 0.8, -2.8), 2.8, 0.40 * t_scale, 0.0, false, Color("#FF6A32"))
		await leap_arc_out(suicune, Vector3(0.0, 1.8, -6.5), 2.9, 0.45 * t_scale, 0.12, true, Color("#56E0FF"))
	else:
		await leap_arc_out(raikou, Vector3(-6.2, 0.8, -2.8), 2.8, 0.55 * t_scale, 0.0, false, Color("#FFE044"))
		if not _is_playing:
			return { "species": [], "names": [] }
		await leap_arc_out(entei, Vector3(6.2, 0.8, -2.8), 2.8, 0.55 * t_scale, 0.0, false, Color("#FF6A32"))
		if not _is_playing:
			return { "species": [], "names": [] }
		if dlgs.size() >= 2:
			var d1: Dictionary = dlgs[1] as Dictionary
			await show_cutscene_dialogue(str(d1.get("speaker", "")), str(d1.get("subtitle", "")), str(d1.get("text", "")), str(d1.get("portrait", "")), auto_advance)
		if not _is_playing:
			return { "species": [], "names": [] }
		var pause_s := float(def.get("suicune_pause_sec", 0.8)) * t_scale
		await leap_arc_out(suicune, Vector3(0.0, 1.4, -7.2), 3.0, 0.60 * t_scale, pause_s, true, Color("#56E0FF"))

	return { "species": ["raikou", "entei", "suicune"], "names": ["RAIKOU", "ENTEI", "SUICUNE"] }


func _run_kanto_birds(def: Dictionary, t_scale: float, auto_advance: float) -> Dictionary:
	trigger_weather_flash("tri_element_gale", 0.72 * t_scale)
	await camera_pan_and_shake(Vector3(0.0, 2.8, -2.5), 0.38 * t_scale, 4.0)

	var contrails: Array = def.get("contrails", []) as Array
	for entry in contrails:
		if not _is_playing:
			return { "species": [], "names": [] }
		var cd := entry as Dictionary
		var sp := str(cd.get("species_id", "articuno"))
		var col := Color(str(cd.get("color", "#78EEFF")))
		var y_off := float(cd.get("y_offset", 0.0))
		await sky_flyby_shadow(sp, Vector3(-8.8, 3.2 + y_off, -2.4), Vector3(8.8, 3.9 + y_off, -2.4), col, 0.45 * t_scale)

	for raw_d in (def.get("dialogue", []) as Array):
		if not _is_playing:
			return { "species": [], "names": [] }
		var d := raw_d as Dictionary
		await show_cutscene_dialogue(str(d.get("speaker", "")), str(d.get("subtitle", "")), str(d.get("text", "")), str(d.get("portrait", "")), auto_advance)

	return { "species": ["articuno", "zapdos", "moltres"], "names": ["ARTICUNO", "ZAPDOS", "MOLTRES"] }


func _run_eon_duo(def: Dictionary, t_scale: float, auto_advance: float) -> Dictionary:
	trigger_weather_flash("eon_prism", 0.65 * t_scale)
	await camera_pan_and_shake(Vector3(0.0, 2.4, -2.4), 0.36 * t_scale, 3.2)
	if not _is_playing:
		return { "species": [], "names": [] }

	var dlgs: Array = def.get("dialogue", []) as Array
	if dlgs.size() >= 1:
		var d0: Dictionary = dlgs[0] as Dictionary
		await show_cutscene_dialogue(str(d0.get("speaker", "")), str(d0.get("subtitle", "")), str(d0.get("text", "")), str(d0.get("portrait", "")), auto_advance)
	if not _is_playing:
		return { "species": [], "names": [] }

	await sky_flyby_shadow("latios", Vector3(-8.5, 3.3, -2.0), Vector3(8.5, 3.8, -2.6), Color("#4CAEFF"), 0.46 * t_scale)
	if not _is_playing:
		return { "species": [], "names": [] }
	await sky_flyby_shadow("latias", Vector3(8.5, 2.9, -2.6), Vector3(-8.5, 3.5, -2.0), Color("#FF5A6E"), 0.46 * t_scale)
	if not _is_playing:
		return { "species": [], "names": [] }

	if dlgs.size() >= 2:
		var d1: Dictionary = dlgs[1] as Dictionary
		await show_cutscene_dialogue(str(d1.get("speaker", "")), str(d1.get("subtitle", "")), str(d1.get("text", "")), str(d1.get("portrait", "")), auto_advance)

	return { "species": ["latios", "latias"], "names": ["LATIOS", "LATIAS"] }


func _run_sinnoh_roamers(def: Dictionary, sub_key: String, t_scale: float, auto_advance: float) -> Dictionary:
	var subs: Dictionary = def.get("sub_events", {}) as Dictionary
	var species_out: Array[String] = []
	var names_out: Array[String] = []
	var granted := ""

	var run_keys: Array[String] = []
	if sub_key == "mesprit" or sub_key == "cresselia":
		run_keys = [sub_key]
	else:
		run_keys = ["mesprit", "cresselia"]

	for sk in run_keys:
		var sub: Dictionary = subs.get(sk, {}) as Dictionary
		if sub.is_empty():
			continue
		var wf := str(sub.get("weather_flash", "psychic_ripple"))
		var rcol := Color(str(sub.get("ring_color", "#FF84D8")))
		trigger_weather_flash(wf, 0.65 * t_scale)
		await camera_pan_and_shake(Vector3(0.0, 1.5, -2.2), 0.34 * t_scale, 2.5)

		if sk == "cresselia" and is_instance_valid(_active_stage_3d):
			# Luminous Lunar Astrolabe Moonbeam Shaft pouring through the dome!
			var beam := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 1.45
			cm.bottom_radius = 2.05
			cm.height = 8.5
			cm.radial_segments = 24
			beam.mesh = cm
			beam.position = Vector3(0.0, 4.2, -1.6)
			var bmat := StandardMaterial3D.new()
			bmat.albedo_color = Color(0.65, 0.92, 1.0, 0.28)
			bmat.emission_enabled = true
			bmat.emission = Color("#8CE8FF")
			bmat.emission_energy_multiplier = 1.9
			bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			beam.material_override = bmat
			_active_stage_3d.add_child(beam)
			_vfx_nodes_3d.append(beam)

		var actor := spawn_overworld_roamer(sk, Vector3(0.0, 0.65, -2.1), 1.95, rcol)
		await blink_teleport_out(actor, rcol, 0.68 * t_scale, false)
		if not _is_playing:
			return { "species": [], "names": [], "granted_key_item": "" }

		for raw_d in (sub.get("dialogue", []) as Array):
			if not _is_playing:
				return { "species": [], "names": [], "granted_key_item": "" }
			var d := raw_d as Dictionary
			await show_cutscene_dialogue(str(d.get("speaker", "")), str(d.get("subtitle", "")), str(d.get("text", "")), str(d.get("portrait", "")), auto_advance)

		for sp in (sub.get("unlocks", [sk]) as Array):
			species_out.append(str(sp))
		for nm in (sub.get("toast_names", [sk.to_upper()]) as Array):
			names_out.append(str(nm))
		if not str(sub.get("grants_key_item", "")).is_empty():
			granted = str(sub.get("grants_key_item", ""))
		var sf := str(sub.get("story_flag", ""))
		if not sf.is_empty() and GameState != null:
			GameState.set_flag(sf, true, false)

	return { "species": species_out, "names": names_out, "granted_key_item": granted }


func _run_forces_of_nature(def: Dictionary, t_scale: float, auto_advance: float, on_climax_capture: Callable) -> Dictionary:
	var dlgs: Array = def.get("dialogue", []) as Array
	if dlgs.size() >= 1:
		var d0: Dictionary = dlgs[0] as Dictionary
		await show_cutscene_dialogue(str(d0.get("speaker", "")), str(d0.get("subtitle", "")), str(d0.get("text", "")), str(d0.get("portrait", "")), auto_advance)

	trigger_weather_flash("amber_storm", 0.85 * t_scale)
	var tornadus := spawn_overworld_roamer("tornadus", Vector3(-4.6, 2.2, -2.6), 2.35, Color("#46F098"))
	var thundurus := spawn_overworld_roamer("thundurus", Vector3(4.6, 2.2, -2.6), 2.35, Color("#FFE24A"))

	var clash_cb := Callable()
	if on_climax_capture.is_valid():
		clash_cb = func() -> void:
			if dlgs.size() >= 2:
				var d1: Dictionary = dlgs[1] as Dictionary
				await show_cutscene_dialogue(str(d1.get("speaker", "")), str(d1.get("subtitle", "")), str(d1.get("text", "")), str(d1.get("portrait", "")), -1.0, true)
			show_roamer_unlocked_toast(["TORNADUS", "THUNDURUS"], ["tornadus", "thundurus"], 0.0, true)
			await get_tree().process_frame
			await get_tree().process_frame
			await on_climax_capture.call()
			close_cutscene_dialogue()
			dismiss_roamer_unlocked_toast()

	await storm_clash_and_scatter(tornadus, thundurus, Vector3(0.0, 1.15, -2.0), 1.05 * t_scale, clash_cb)
	if not _is_playing:
		return { "species": [], "names": [] }

	if not on_climax_capture.is_valid() and dlgs.size() >= 2:
		var d1: Dictionary = dlgs[1] as Dictionary
		await show_cutscene_dialogue(str(d1.get("speaker", "")), str(d1.get("subtitle", "")), str(d1.get("text", "")), str(d1.get("portrait", "")), auto_advance)
	if not _is_playing:
		return { "species": [], "names": [] }

	# Activate live route-weather overrides right as Forces of Nature scatter!
	if RoamingLegendaryManager != null:
		RoamingLegendaryManager.unlock_roamer("tornadus", false, "", false)
		RoamingLegendaryManager.unlock_roamer("thundurus", false, "", false)
		var th_route := str(RoamingLegendaryManager.get_roamer_state("thundurus").get("current_route_id", "route_10"))
		RoamingLegendaryManager.apply_route_weather_override_for_route(th_route, true)

	return { "species": ["tornadus", "thundurus"], "names": ["TORNADUS", "THUNDURUS"] }


func _run_mew_clearing(def: Dictionary, t_scale: float, auto_advance: float) -> Dictionary:
	var dlgs: Array = def.get("dialogue", []) as Array
	if dlgs.size() >= 1:
		var d0: Dictionary = dlgs[0] as Dictionary
		await show_cutscene_dialogue(str(d0.get("speaker", "")), str(d0.get("subtitle", "")), str(d0.get("text", "")), str(d0.get("portrait", "")), auto_advance)

	trigger_weather_flash("amber_shimmer", 0.62 * t_scale)
	await camera_pan_and_shake(Vector3(1.8, 1.1, -2.2), 0.36 * t_scale, 2.0)

	# Mew peeks out from behind the ancient cycad frond, then blinks out in rose-gold bubbles!
	var mew := spawn_overworld_roamer("mew", Vector3(2.15, 0.55, -2.35), 1.65, Color("#FFA6E8"))
	await blink_teleport_out(mew, Color("#FFA6E8"), 0.72 * t_scale, true)
	if not _is_playing:
		return { "species": [], "names": [], "granted_key_item": "" }

	if dlgs.size() >= 2:
		var d1: Dictionary = dlgs[1] as Dictionary
		await show_cutscene_dialogue(str(d1.get("speaker", "")), str(d1.get("subtitle", "")), str(d1.get("text", "")), str(d1.get("portrait", "")), auto_advance)

	return { "species": ["mew"], "names": ["MEW"], "granted_key_item": "old_amber_chart" }


func _run_fulguiraptor_squall(def: Dictionary, t_scale: float, auto_advance: float) -> Dictionary:
	trigger_weather_flash("ash_squall", 0.65 * t_scale)
	await camera_pan_and_shake(Vector3(0.0, 1.2, 0.2), 0.34 * t_scale, 5.5)
	if not _is_playing:
		return { "species": [], "names": [] }

	var fulg := spawn_overworld_roamer("fulguiraptor", Vector3(-7.6, 0.0, 1.5), 2.05, Color("#FFE24A"))
	await ash_sprint_past(fulg, Vector3(-7.6, 0.0, 1.5), Vector3(8.2, 0.0, 1.5), 0.48 * t_scale)
	if not _is_playing:
		return { "species": [], "names": [] }

	for raw_d in (def.get("dialogue", []) as Array):
		if not _is_playing:
			return { "species": [], "names": [] }
		var d := raw_d as Dictionary
		await show_cutscene_dialogue(str(d.get("speaker", "")), str(d.get("subtitle", "")), str(d.get("text", "")), str(d.get("portrait", "")), auto_advance)

	return { "species": ["fulguiraptor"], "names": ["FULGUIRAPTOR"] }

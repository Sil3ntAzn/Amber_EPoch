class_name OverworldFollowerDinosaur
extends Node2D

## Overworld companion dinosaur synced live to GameState.party_changed & party_evolved.
## Automatically updates species sprite, shiny tint/shimmer, follows OverworldPlayer's
## recent breadcrumb trail with soft obstacle-avoidance steering around static prop
## colliders (signs, archway pillars, trees, fences), and warps cleanly behind the player
## if it ever falls > 4 tiles (> 64px) behind.

signal follower_synced(species_id: String, is_shiny: bool)
signal orb_recall_changed(is_in_orb: bool)
signal follower_warped_to_player(new_pos: Vector2)
signal follower_interacted(reaction: Dictionary)
signal idle_antic_started(antic_id: String, emote: String)
signal idle_antic_cancelled(prev_antic_id: String)

const TILE_SIZE_PX: float = 16.0
const OBSTACLE_COLLISION_MASK: int = 1 | 2 | 4
const STUCK_WARP_TIMEOUT_SEC: float = 0.40

@export var player_path: NodePath
@export var follow_distance_px: float = 20.0
@export var follow_speed: float = 110.0
@export var max_catchup_tiles: float = 4.0
@export var obstacle_avoid_radius_px: float = 5.0
@export var obstacle_lookahead_px: float = 15.0
@export var idle_antic_delay_override: float = -1.0

const TOWN_IDLE_ANTIC_ZONES: Array = [
	"fernhollow", "basalt_haven", "ochrebasin", "sparkcrag", "ashcradle",
	"bogstilt", "frosthearth", "tideglass_cove", "cycad_spire",
	"drakeperch", "rimwatch_camp", "geyserwind_hall",
	"route_rest_north", "route_rest_east"
]

var species_id: String = ""
var is_shiny: bool = false
var is_recalled_in_orb: bool = false
var is_bench_resting: bool = false
var warp_count: int = 0
var last_avoided_obstacle: bool = false
var _bench_rest_target: Vector2 = Vector2.ZERO
var _bench_rest_facing: Vector2 = Vector2.DOWN

var _player: Node2D = null
var _sprite: Sprite2D = null
var _target_sprite_scale: float = 0.42
var _bob_time: float = 0.0
var _orb_anim_t: float = 0.0
var _avoid_shape: CircleShape2D = null
var _steer_dir: Vector2 = Vector2.ZERO
var _last_steer_side: float = 1.0
var _stuck_timer: float = 0.0
var _warp_pop_tween: Tween = null
var _fire_glow_light: PointLight2D = null
var _glow_time: float = 0.0
var _fire_glow_strength: float = 0.0
static var _fire_glow_tex: ImageTexture = null

# Mystery Dungeon-style [E] follower interaction box state
var is_interacting: bool = false
var _bond_layer: CanvasLayer = null
var _bond_text_lbl: Label = null
var _bond_caret: Control = null
var _bond_lines: PackedStringArray = PackedStringArray()
var _bond_line_idx: int = 0
var _bond_visible_chars: float = 0.0
var _bond_line_complete: bool = false
var _bond_lockout: float = 0.0
var _bond_bob_t: float = 0.0
var _bond_player: OverworldPlayer = null
var _last_reaction: Dictionary = {}

# Systemic idle_partner_antics state (town-only 20-30s idle -> sit/bounce/yawn/scratch + pixel ♪ / zZ emote)
var _idle_timer: float = 0.0
var _idle_antic_threshold: float = 24.0
var _last_player_pos: Vector2 = Vector2.ZERO
var _has_last_player_pos: bool = false
var _active_antic_id: String = ""
var _active_antic_emote: String = ""
var _antic_anim_t: float = 0.0
static var _emote_tex_cache: Dictionary = {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("overworld_followers"):
		add_to_group("overworld_followers")
	if not is_in_group("interactables"):
		add_to_group("interactables")

	_avoid_shape = CircleShape2D.new()
	_avoid_shape.radius = maxf(2.5, obstacle_avoid_radius_px)

	_sprite = Sprite2D.new()
	_sprite.name = "FollowerSprite"
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2(0.42, 0.42)
	add_child(_sprite)

	_ensure_fire_glow_light()

	_resolve_player()
	if not GameState.party_changed.is_connected(_on_party_changed):
		GameState.party_changed.connect(_on_party_changed)
	if not GameState.party_evolved.is_connected(_on_party_evolved):
		GameState.party_evolved.connect(_on_party_evolved)
	if TrainerSettings != null and not TrainerSettings.settings_changed.is_connected(_on_trainer_settings_changed):
		TrainerSettings.settings_changed.connect(_on_trainer_settings_changed)

	sync_with_lead_party_member()
	teleport_to_player()
	_idle_antic_threshold = (
		idle_antic_delay_override
		if idle_antic_delay_override > 0.0
		else (GagEncounterManager.roll_idle_antic_delay() if GagEncounterManager != null else 24.0)
	)
	if is_instance_valid(_player):
		_last_player_pos = _player.global_position
		_has_last_player_pos = true


func is_in_town_zone() -> bool:
	var z := _find_parent_zone_node()
	var zid := ""
	if z != null:
		zid = z.zone_id.strip_edges().to_lower()
	elif GameState != null:
		zid = GameState.current_zone_id.strip_edges().to_lower()
	if zid.is_empty():
		return false
	return TOWN_IDLE_ANTIC_ZONES.has(zid) or LivingTownsPopulator.TOWN_BIOME_AMBIENT_MAP.has(zid)


func is_playing_idle_antic() -> bool:
	return not _active_antic_id.is_empty()


func get_active_idle_antic() -> Dictionary:
	return {
		"id": _active_antic_id,
		"emote": _active_antic_emote,
		"anim_t": _antic_anim_t,
	}


func trigger_idle_antic_now(forced_antic_id: String = "", forced_emote: String = "") -> Dictionary:
	var picked: Dictionary = {}
	if not forced_antic_id.strip_edges().is_empty():
		picked = {
			"id": forced_antic_id.strip_edges().to_lower(),
			"emote": forced_emote if not forced_emote.is_empty() else ("♪" if forced_antic_id in ["bounce", "scratch"] else "zZ"),
		}
		if GagEncounterManager != null:
			GagEncounterManager.mark_gag_flagged("idle_partner_antics", picked["id"], false)
	elif GagEncounterManager != null:
		picked = GagEncounterManager.pick_idle_partner_antic()
	else:
		picked = { "id": "bounce", "emote": "♪" }

	_active_antic_id = str(picked.get("id", "sit"))
	_active_antic_emote = str(picked.get("emote", "♪"))
	_antic_anim_t = 0.0
	idle_antic_started.emit(_active_antic_id, _active_antic_emote)
	queue_redraw()
	return picked


func cancel_idle_antic() -> void:
	var was_active := not _active_antic_id.is_empty()
	var prev_id := _active_antic_id
	_idle_timer = 0.0
	_active_antic_id = ""
	_active_antic_emote = ""
	_antic_anim_t = 0.0
	_idle_antic_threshold = (
		idle_antic_delay_override
		if idle_antic_delay_override > 0.0
		else (GagEncounterManager.roll_idle_antic_delay() if GagEncounterManager != null else 24.0)
	)
	if is_instance_valid(_sprite):
		_sprite.scale = Vector2(_target_sprite_scale, _target_sprite_scale)
		_sprite.rotation = 0.0
	if was_active:
		idle_antic_cancelled.emit(prev_id)
		queue_redraw()


static func get_pixel_antic_emote_texture(emote_kind: String) -> ImageTexture:
	var key := "music" if (emote_kind == "♪" or emote_kind.to_lower() == "music") else "sleep"
	if _emote_tex_cache.has(key):
		return _emote_tex_cache[key] as ImageTexture
	# Crisp 18x16 pixel-art speech bubble with pointer tail + ♪ or zZ (TEXTURE_FILTER_NEAREST)
	var w := 18
	var h := 16
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var col_border := Color("#2B1F16")
	var col_bronze := Color("#8C6239")
	var col_fill := Color("#FFF7E4")
	var col_hi := Color("#FFFFFF")
	# Rounded speech bubble body (y: 1..11, x: 1..16)
	for y in range(1, 12):
		for x in range(1, 17):
			var corner := (x == 1 or x == 16) and (y == 1 or y == 11)
			if corner:
				continue
			var on_edge := (x == 1 or x == 16 or y == 1 or y == 11) or ((x == 2 or x == 15) and (y == 2 or y == 10))
			if on_edge:
				img.set_pixel(x, y, col_border)
			elif y == 2:
				img.set_pixel(x, y, col_hi)
			else:
				img.set_pixel(x, y, col_fill)
	# Inner bronze rim accents on bottom
	for x in range(3, 15):
		img.set_pixel(x, 10, Color("#E7D6B6"))
	# Pointer tail (x: 7..10, y: 12..14)
	img.set_pixel(7, 11, col_fill)
	img.set_pixel(8, 11, col_fill)
	img.set_pixel(9, 11, col_fill)
	img.set_pixel(7, 12, col_border)
	img.set_pixel(8, 12, col_fill)
	img.set_pixel(9, 12, col_fill)
	img.set_pixel(10, 12, col_border)
	img.set_pixel(8, 13, col_border)
	img.set_pixel(9, 13, col_bronze)
	img.set_pixel(8, 14, col_border)

	if key == "music":
		# Warm amber-gold eighth note ♪
		var note := Color("#E27A14")
		var note_hi := Color("#F4A236")
		var pts_note := [
			Vector2i(9, 3), Vector2i(10, 3), Vector2i(11, 3), Vector2i(12, 4), Vector2i(12, 5),
			Vector2i(9, 4), Vector2i(9, 5), Vector2i(9, 6), Vector2i(9, 7), Vector2i(9, 8),
			Vector2i(6, 7), Vector2i(7, 7), Vector2i(8, 7),
			Vector2i(6, 8), Vector2i(7, 8), Vector2i(8, 8),
			Vector2i(7, 9), Vector2i(8, 9),
		]
		for p in pts_note:
			img.set_pixel(p.x, p.y, note)
		img.set_pixel(7, 7, note_hi)
		img.set_pixel(10, 3, note_hi)
	else:
		# Crisp cobalt-teal sleepy zZ
		var zc := Color("#2B6CB0")
		var zhi := Color("#4AA3E8")
		# Small 'z' on left (x: 4..6, y: 6..9)
		for p in [Vector2i(4, 6), Vector2i(5, 6), Vector2i(6, 6), Vector2i(5, 7), Vector2i(4, 8), Vector2i(4, 9), Vector2i(5, 9), Vector2i(6, 9)]:
			img.set_pixel(p.x, p.y, zhi)
		# Big 'Z' on right (x: 9..13, y: 3..8)
		for p in [
			Vector2i(9, 3), Vector2i(10, 3), Vector2i(11, 3), Vector2i(12, 3), Vector2i(13, 3),
			Vector2i(12, 4), Vector2i(11, 5), Vector2i(10, 6), Vector2i(9, 7),
			Vector2i(9, 8), Vector2i(10, 8), Vector2i(11, 8), Vector2i(12, 8), Vector2i(13, 8),
		]:
			img.set_pixel(p.x, p.y, zc)

	var tex := ImageTexture.create_from_image(img)
	_emote_tex_cache[key] = tex
	return tex


func set_orb_recall_mode(recalled: bool) -> void:
	if is_recalled_in_orb == recalled:
		return
	if recalled:
		cancel_idle_antic()
	is_recalled_in_orb = recalled
	if is_instance_valid(_sprite):
		_sprite.visible = not recalled
		if not recalled:
			_sprite.scale = Vector2(0.14, 0.14)
			var pop := create_tween()
			pop.tween_property(_sprite, "scale", Vector2(_target_sprite_scale, _target_sprite_scale), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	orb_recall_changed.emit(is_recalled_in_orb)
	queue_redraw()


func _exit_tree() -> void:
	_close_bond_box()
	if is_instance_valid(_warp_pop_tween):
		_warp_pop_tween.kill()
		_warp_pop_tween = null
	if GameState.party_changed.is_connected(_on_party_changed):
		GameState.party_changed.disconnect(_on_party_changed)
	if GameState.party_evolved.is_connected(_on_party_evolved):
		GameState.party_evolved.disconnect(_on_party_evolved)
	if TrainerSettings != null and TrainerSettings.settings_changed.is_connected(_on_trainer_settings_changed):
		TrainerSettings.settings_changed.disconnect(_on_trainer_settings_changed)


func _on_trainer_settings_changed() -> void:
	if species_id.is_empty():
		visible = false
		return
	visible = TrainerSettings == null or TrainerSettings.follow_partner_enabled


func _resolve_player() -> void:
	if not player_path.is_empty():
		var node := get_node_or_null(player_path)
		if node is Node2D:
			_player = node as Node2D
			return
	if is_inside_tree() and get_tree() != null:
		var found := get_tree().get_first_node_in_group("player")
		if found is Node2D:
			_player = found as Node2D


func _on_party_changed() -> void:
	sync_with_lead_party_member()


func _on_party_evolved(_party_index: int, _old_species_id: String, _new_species_id: String) -> void:
	sync_with_lead_party_member()


func _get_lead_member() -> Dictionary:
	if GameState.party.is_empty():
		return {}
	for member in GameState.party:
		if bool(member.get("is_egg", false)):
			continue
		if int(member.get("hp", 0)) > 0:
			return member
	for member in GameState.party:
		if not bool(member.get("is_egg", false)):
			return member
	return {}


func sync_with_lead_party_member() -> void:
	var lead := _get_lead_member()
	if lead.is_empty():
		species_id = ""
		is_shiny = false
		visible = false
		follower_synced.emit("", false)
		return

	visible = TrainerSettings == null or TrainerSettings.follow_partner_enabled
	species_id = str(lead.get("species_id", "kindlony")).strip_edges().to_lower()
	is_shiny = bool(lead.get("is_shiny", lead.get("shiny", false)))

	if is_instance_valid(_sprite):
		FusionSpriteBuilder.apply_creature_visual(_sprite, lead)
		var f_tex := _sprite.texture
		var max_dim := maxf(float(f_tex.get_width()), float(f_tex.get_height())) if f_tex != null else 64.0
		_target_sprite_scale = clampf(28.0 / maxf(1.0, max_dim), 0.20, 0.55)
		_sprite.scale = Vector2(_target_sprite_scale, _target_sprite_scale)

	follower_synced.emit(species_id, is_shiny)
	_update_fire_glow(0.0)
	queue_redraw()


static func _get_fire_glow_texture() -> ImageTexture:
	if _fire_glow_tex != null:
		return _fire_glow_tex
	var sz: int = 48
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c: float = (float(sz) - 1.0) * 0.5
	var r_max: float = float(sz) * 0.48
	for y in range(sz):
		for x in range(sz):
			var d: float = Vector2(float(x) - c, float(y) - c).length() / r_max
			if d >= 1.0:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
			else:
				var falloff: float = pow(1.0 - d, 1.85)
				img.set_pixel(x, y, Color(1.0, 0.90, 0.72, falloff))
	_fire_glow_tex = ImageTexture.create_from_image(img)
	return _fire_glow_tex


func _ensure_fire_glow_light() -> void:
	if is_instance_valid(_fire_glow_light):
		return
	_fire_glow_light = PointLight2D.new()
	_fire_glow_light.name = "FireFollowerGlowLight"
	_fire_glow_light.texture = _get_fire_glow_texture()
	_fire_glow_light.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fire_glow_light.color = Color("#FF9E38")
	_fire_glow_light.texture_scale = 1.20
	_fire_glow_light.energy = 0.0
	_fire_glow_light.position = Vector2(-5.0, -3.0)
	_fire_glow_light.visible = false
	add_child(_fire_glow_light)


func is_fire_type_follower() -> bool:
	if species_id.is_empty():
		return false
	if species_id in ["kindlony", "pyrodon", "velorix", "ashenmaw", "ignition_fossil"]:
		return true
	var lead := _get_lead_member()
	var lead_types: Variant = lead.get("types", [])
	if lead_types is Array:
		for t in (lead_types as Array):
			if str(t).strip_edges().to_lower() == "fire":
				return true
	if GameState != null and GameState.SPECIES_BASE_DATA.has(species_id):
		var db_types: Variant = (GameState.SPECIES_BASE_DATA[species_id] as Dictionary).get("types", [])
		if db_types is Array:
			for t in (db_types as Array):
				if str(t).strip_edges().to_lower() == "fire":
					return true
	return false


func get_dusk_night_factor() -> float:
	if TimeOfDayManager != null:
		var st: Dictionary = TimeOfDayManager.sample_lighting_state()
		var day_fac: float = clampf(float(st.get("daylight_factor", 1.0)), 0.0, 1.0)
		var w: float = clampf(1.0 - day_fac, 0.0, 1.0)
		if TimeOfDayManager.is_dusk_lights_on:
			w = maxf(w, 0.65)
		return w
	var cur := get_parent()
	while cur != null:
		var atmo := cur.get_node_or_null("OverworldAtmosphere")
		if atmo != null and atmo.has_method("get_current_phase"):
			var ph := str(atmo.call("get_current_phase")).to_lower()
			return 1.0 if ph == "night" else (0.72 if ph == "dusk" else 0.0)
		cur = cur.get_parent()
	return 0.0


func get_fire_glow_light() -> PointLight2D:
	return _fire_glow_light


func is_fire_glow_active() -> bool:
	return is_instance_valid(_fire_glow_light) and _fire_glow_light.visible and _fire_glow_light.energy > 0.05


func _update_fire_glow(delta: float) -> void:
	_glow_time += delta
	var dusk_w: float = get_dusk_night_factor()
	var want_glow: bool = visible and (not is_recalled_in_orb) and is_fire_type_follower() and dusk_w > 0.04
	_fire_glow_strength = dusk_w if want_glow else 0.0
	if is_instance_valid(_fire_glow_light):
		_fire_glow_light.visible = want_glow
		if want_glow:
			var tail_x: float = 5.0 if (is_instance_valid(_sprite) and _sprite.flip_h) else -5.0
			_fire_glow_light.position = Vector2(tail_x, -3.0 + (_sprite.position.y if is_instance_valid(_sprite) else 0.0))
			_fire_glow_light.energy = (0.76 + sin(_glow_time * 5.8) * 0.08) * dusk_w
		else:
			_fire_glow_light.energy = 0.0


func _process(delta: float) -> void:
	var prev_glow := _fire_glow_strength
	_update_fire_glow(delta)
	if _fire_glow_strength > 0.04 or prev_glow > 0.04:
		queue_redraw()
	if is_interacting:
		if _bond_lockout > 0.0:
			_bond_lockout = maxf(0.0, _bond_lockout - delta)
		if not _bond_line_complete and is_instance_valid(_bond_text_lbl):
			var cps: float = TrainerSettings.get_typewriter_cps() if TrainerSettings != null else 38.0
			_bond_visible_chars += cps * delta
			if int(_bond_visible_chars) >= _bond_text_lbl.text.length():
				_finish_bond_line_instantly()
			else:
				_bond_text_lbl.visible_characters = int(_bond_visible_chars)
		elif _bond_line_complete and is_instance_valid(_bond_caret) and _bond_caret.visible:
			_bond_bob_t += delta
			_bond_caret.modulate.a = 0.72 + 0.28 * sin(_bond_bob_t * 5.2)


func get_interact_prompt() -> String:
	var info := get_follower_info_snapshot()
	return "CHECK ON %s" % str(info.get("name", "PARTNER")).to_upper()


func _species_disp(sp_key: String) -> String:
	var k := sp_key.strip_edges().to_lower()
	if k.is_empty():
		return ""
	if GameState != null and GameState.SPECIES_BASE_DATA.has(k):
		return str((GameState.SPECIES_BASE_DATA[k] as Dictionary).get("name", k.capitalize()))
	return k.capitalize()


func get_follower_info_snapshot() -> Dictionary:
	var lead := _get_lead_member()
	var sp := species_id
	var disp := ""
	var types: Array = []
	var is_triple := false
	var is_fused := false
	var head_id := ""
	var body_id := ""
	var third_id := ""
	var hp := 20
	var max_hp := 20
	var status := ""
	var shiny_flag := is_shiny
	if not lead.is_empty():
		if sp.is_empty():
			sp = str(lead.get("species_id", "kindlony")).strip_edges().to_lower()
		disp = str(lead.get("nickname", lead.get("display_name", lead.get("name", "")))).strip_edges()
		if lead.get("types") is Array:
			types = (lead["types"] as Array).duplicate()
		is_triple = bool(lead.get("is_triple_fused", false))
		is_fused = bool(lead.get("is_fused", false)) or is_triple
		head_id = str(lead.get("head_species_id", lead.get("head_id", ""))).strip_edges().to_lower()
		body_id = str(lead.get("body_species_id", lead.get("body_id", ""))).strip_edges().to_lower()
		if is_triple and lead.get("triple_species_ids") is Array:
			var tids: Array = lead["triple_species_ids"] as Array
			if tids.size() >= 1 and head_id.is_empty():
				head_id = str(tids[0]).strip_edges().to_lower()
			if tids.size() >= 2 and body_id.is_empty():
				body_id = str(tids[1]).strip_edges().to_lower()
			if tids.size() >= 3:
				third_id = str(tids[2]).strip_edges().to_lower()
		hp = int(lead.get("hp", 20))
		max_hp = maxi(1, int(lead.get("max_hp", 20)))
		status = str(lead.get("status", "")).strip_edges().to_lower()
		shiny_flag = bool(lead.get("is_shiny", lead.get("shiny", is_shiny)))
	if disp.is_empty():
		disp = _species_disp(sp) if not sp.is_empty() else "Partner"
	if types.is_empty() and GameState != null and GameState.SPECIES_BASE_DATA.has(sp):
		types = ((GameState.SPECIES_BASE_DATA[sp] as Dictionary).get("types", []) as Array).duplicate()
	return {
		"species_id": sp,
		"name": disp,
		"types": types,
		"type": str(types[0]) if not types.is_empty() else "Mesozoic",
		"is_fused": is_fused,
		"is_triple_fused": is_triple,
		"head_id": head_id,
		"head_name": _species_disp(head_id) if not head_id.is_empty() else disp,
		"body_id": body_id,
		"body_name": _species_disp(body_id) if not body_id.is_empty() else "partner",
		"third_id": third_id,
		"third_name": _species_disp(third_id) if not third_id.is_empty() else "core",
		"is_shiny": shiny_flag,
		"hp": hp,
		"max_hp": max_hp,
		"status": status,
	}


func _find_parent_zone_node() -> OverworldZone2D:
	var cur := get_parent()
	while cur != null:
		if cur is OverworldZone2D:
			return cur as OverworldZone2D
		cur = cur.get_parent()
	return null


func _is_near_campfire_prop(zone: OverworldZone2D) -> bool:
	if zone == null or not is_instance_valid(zone.ysort_entities):
		return false
	if zone.zone_id.strip_edges().to_lower().begins_with("route_rest"):
		return true
	for ch in zone.ysort_entities.get_children():
		if ch is AnimatedBiomeProp and str((ch as AnimatedBiomeProp).prop_kind) == "campfire_embers":
			if global_position.distance_to((ch as Node2D).global_position) <= 104.0:
				return true
	return false


func get_mystery_dungeon_reaction(zone_id_override: String = "", weather_override: String = "", near_campfire_override: int = -1) -> Dictionary:
	var z := _find_parent_zone_node()
	var zid := zone_id_override.strip_edges().to_lower()
	if zid.is_empty():
		if z != null:
			zid = z.zone_id.strip_edges().to_lower()
		elif GameState != null:
			zid = GameState.current_zone_id.strip_edges().to_lower()
	var w_id := weather_override.strip_edges().to_lower()
	if w_id.is_empty() and GameState != null:
		match int(GameState.current_overworld_weather):
			GameState.Weather.RAIN:
				w_id = "rain"
			GameState.Weather.SANDSTORM:
				w_id = "ashfall"
			GameState.Weather.SNOW:
				w_id = "snow"
			_:
				w_id = "clear"
	var near_fire: bool = (near_campfire_override == 1) if near_campfire_override >= 0 else _is_near_campfire_prop(z)
	var dusk_night: bool = get_dusk_night_factor() > 0.35
	var info := get_follower_info_snapshot()
	return DialogueDatabase.build_follower_interaction(info, zid, w_id, dusk_night, near_fire)


func interact(player_node: OverworldPlayer = null) -> Dictionary:
	if is_recalled_in_orb or species_id.is_empty():
		return { "ok": false, "reason": "recalled_or_empty" }
	if is_interacting:
		_handle_bond_confirm()
		return _last_reaction

	var reaction := get_mystery_dungeon_reaction()
	_last_reaction = reaction
	_bond_lines = reaction.get("lines", PackedStringArray([str(reaction.get("text", ""))])) as PackedStringArray
	if _bond_lines.is_empty():
		return reaction

	# Turn to face the player, do a cheerful hop, play creature cry & spawn floating mood heart!
	if is_instance_valid(player_node) and is_instance_valid(_sprite):
		var dx := player_node.global_position.x - global_position.x
		if absf(dx) > 2.0:
			_sprite.flip_h = dx < 0.0
	_play_happy_hop_and_emote(reaction)
	if AudioManager != null:
		if AudioManager.has_method("play_cry") and not species_id.is_empty():
			AudioManager.call("play_cry", species_id)
		else:
			AudioManager.play_sfx("ui_confirm", 0.03, -2.0)

	is_interacting = true
	_bond_player = player_node
	if is_instance_valid(_bond_player):
		_bond_player.set_movement_locked(true)
	_bond_line_idx = 0
	_open_bond_box(reaction)
	_show_bond_line()
	follower_interacted.emit(reaction)
	return reaction


func _play_happy_hop_and_emote(reaction: Dictionary) -> void:
	if is_instance_valid(_sprite) and is_inside_tree():
		var hop := create_tween()
		hop.tween_property(_sprite, "position:y", -6.0, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		hop.tween_property(_sprite, "position:y", 0.0, 0.11).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	if not is_inside_tree():
		return
	var emo := Label.new()
	var mood := str(reaction.get("mood", "happy"))
	emo.text = "..." if mood in ["tired", "uneasy"] else "♥"
	emo.position = Vector2(-6.0, -24.0)
	emo.z_index = 45
	emo.add_theme_font_size_override("font_size", 8)
	emo.add_theme_color_override("font_color", reaction.get("mood_color", Color("#F4A236")) as Color)
	emo.add_theme_color_override("font_outline_color", Color("#1A1B20"))
	emo.add_theme_constant_override("outline_size", 2)
	add_child(emo)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(emo, "position:y", -36.0, 0.72).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(emo, "modulate:a", 0.0, 0.72)
	tw.chain().tween_callback(emo.queue_free)


func _open_bond_box(reaction: Dictionary) -> void:
	if is_instance_valid(_bond_layer):
		_bond_layer.queue_free()
	_bond_layer = CanvasLayer.new()
	_bond_layer.name = "FollowerBondDialogueLayer"
	_bond_layer.layer = 68
	_bond_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_bond_layer)
	if MesozoicUIStyle != null:
		MesozoicUIStyle.register_active_dialogue(_bond_layer)

	var base_f: Font = HD2DMenuIcons.get_display_font()
	var fnt: Font = ThemeDB.fallback_font
	if base_f != null:
		var fv := FontVariation.new()
		fv.base_font = base_f
		fv.variation_embolden = 0.0
		fv.spacing_space = 2
		fnt = fv

	# Nameplate + Mood badge tab above carved-basalt frame
	var name_tab := PanelContainer.new()
	name_tab.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	name_tab.position = Vector2(18.0, 151.0)
	MesozoicUIStyle.apply_carved_basalt_pill(name_tab, MesozoicUIStyle.COL_AMBER_GOLD, 6.0, 2.5)
	_bond_layer.add_child(name_tab)

	var tab_hb := HBoxContainer.new()
	tab_hb.add_theme_constant_override("separation", 6)
	name_tab.add_child(tab_hb)

	var nm_lbl := Label.new()
	nm_lbl.text = " %s " % str(reaction.get("name", "PARTNER")).to_upper()
	nm_lbl.add_theme_font_override("font", fnt)
	nm_lbl.add_theme_font_size_override("font_size", 8)
	nm_lbl.add_theme_color_override("font_color", Color("#FFE28A"))
	tab_hb.add_child(nm_lbl)

	var mood_lbl := Label.new()
	mood_lbl.text = "• %s " % str(reaction.get("mood_label", "CHEERFUL")).to_upper()
	mood_lbl.add_theme_font_override("font", fnt)
	mood_lbl.add_theme_font_size_override("font_size", 8)
	mood_lbl.add_theme_color_override("font_color", reaction.get("mood_color", Color("#F4A236")) as Color)
	tab_hb.add_child(mood_lbl)

	var panel := PanelContainer.new()
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.position = Vector2(10.0, 166.0)
	panel.size = Vector2(364.0, 64.0)
	MesozoicUIStyle.apply_carved_basalt_dialogue_frame(panel, 9.0, 7.0)
	_bond_layer.add_child(panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 7)
	panel.add_child(hb)

	var p_frame := PanelContainer.new()
	p_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p_frame.custom_minimum_size = Vector2(46.0, 46.0)
	p_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	MesozoicUIStyle.apply_carved_basalt_portrait_frame(p_frame, 3.0)
	hb.add_child(p_frame)

	var p_rect := TextureRect.new()
	p_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p_rect.custom_minimum_size = Vector2(40.0, 40.0)
	p_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if is_instance_valid(_sprite) and _sprite.texture != null:
		p_rect.texture = _sprite.texture
	p_frame.add_child(p_rect)

	_bond_text_lbl = Label.new()
	_bond_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bond_text_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bond_text_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bond_text_lbl.add_theme_font_override("font", fnt)
	_bond_text_lbl.add_theme_font_size_override("font_size", 8)
	_bond_text_lbl.add_theme_color_override("font_color", Color("#F2EAD3"))
	hb.add_child(_bond_text_lbl)

	_bond_caret = MesozoicUIStyle.attach_pulsing_continue_caret(panel, fnt, "[E]", 8, 11.0, 6.0)
	_bond_caret.visible = false


func _show_bond_line() -> void:
	if not is_instance_valid(_bond_text_lbl) or _bond_line_idx < 0 or _bond_line_idx >= _bond_lines.size():
		return
	var line_txt := _bond_lines[_bond_line_idx]
	_bond_text_lbl.text = line_txt
	_bond_lockout = 0.25
	_bond_bob_t = 0.0
	var instant: bool = TrainerSettings != null and TrainerSettings.is_instant_text_active()
	var cps: float = TrainerSettings.get_typewriter_cps() if TrainerSettings != null else 38.0
	if instant or cps <= 0.0 or cps >= 500.0 or line_txt.is_empty():
		_bond_visible_chars = float(line_txt.length())
		_bond_text_lbl.visible_characters = -1
		_bond_line_complete = true
		if is_instance_valid(_bond_caret):
			_bond_caret.visible = true
	else:
		_bond_visible_chars = 0.0
		_bond_text_lbl.visible_characters = 0
		_bond_line_complete = false
		if is_instance_valid(_bond_caret):
			_bond_caret.visible = false


func _finish_bond_line_instantly() -> void:
	if is_instance_valid(_bond_text_lbl):
		_bond_text_lbl.visible_characters = -1
	_bond_line_complete = true
	_bond_lockout = 0.25
	if is_instance_valid(_bond_caret):
		_bond_caret.visible = true


func _handle_bond_confirm() -> void:
	if not is_interacting or _bond_lockout > 0.0:
		return
	if not _bond_line_complete:
		_finish_bond_line_instantly()
		return
	_bond_line_idx += 1
	if _bond_line_idx >= _bond_lines.size():
		_close_bond_box()
		return
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -3.0)
	_show_bond_line()


func _close_bond_box() -> void:
	if not is_interacting and not is_instance_valid(_bond_layer):
		return
	is_interacting = false
	if is_instance_valid(_bond_layer):
		_bond_layer.queue_free()
		_bond_layer = null
	if is_instance_valid(_bond_player):
		_bond_player.set_movement_locked(false)
		_bond_player = null


func _unhandled_input(event: InputEvent) -> void:
	if not is_interacting:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _bond_lockout <= 0.0:
			_close_bond_box()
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
		_handle_bond_confirm()


func teleport_to_player() -> void:
	if not is_instance_valid(_player):
		_resolve_player()
	if not is_instance_valid(_player):
		return
	global_position = _find_clean_behind_player_pos(false).round()
	_stuck_timer = 0.0
	_steer_dir = Vector2.ZERO


func reset_trail(anchor_pos: Vector2) -> void:
	## Resets follower steering state & aligns player breadcrumb trail cleanly on zone entry.
	_stuck_timer = 0.0
	_steer_dir = Vector2.ZERO
	if is_instance_valid(_player) and "breadcrumb_trail" in _player:
		var trail: Variant = _player.get("breadcrumb_trail")
		if trail is Array:
			(trail as Array).clear()
			(trail as Array).append(anchor_pos.round())


func get_max_catchup_distance_px() -> float:
	return maxf(16.0, max_catchup_tiles * TILE_SIZE_PX)


func set_bench_companion_spot(world_pos: Vector2, face_dir: Vector2 = Vector2.DOWN) -> void:
	is_bench_resting = true
	_bench_rest_target = world_pos
	_bench_rest_facing = face_dir.normalized() if face_dir.length_squared() > 0.01 else Vector2.DOWN
	_stuck_timer = 0.0


func clear_bench_companion_spot() -> void:
	is_bench_resting = false
	_stuck_timer = 0.0


func _get_player_facing() -> Vector2:
	if is_instance_valid(_player) and "facing_dir" in _player:
		var f_val: Variant = _player.get("facing_dir")
		if f_val is Vector2 and (f_val as Vector2).length_squared() > 0.01:
			return (f_val as Vector2).normalized()
	return Vector2.DOWN


func _get_physics_excludes() -> Array[RID]:
	var excludes: Array[RID] = []
	if is_instance_valid(_player) and _player is CollisionObject2D:
		excludes.append((_player as CollisionObject2D).get_rid())
	if is_inside_tree() and get_tree() != null:
		for b in get_tree().get_nodes_in_group("gym_push_boulders"):
			if is_instance_valid(b) and b is CollisionObject2D:
				# Exclude locked boulders & let follower glide cleanly past gym boulders on raised bridges!
				if bool(b.get("is_locked")) or _stuck_timer > 0.08:
					excludes.append((b as CollisionObject2D).get_rid())
	return excludes


func _get_space_state() -> PhysicsDirectSpaceState2D:
	if not is_inside_tree():
		return null
	var w2d := get_world_2d()
	if w2d == null:
		return null
	return w2d.direct_space_state


func _is_pos_blocked(world_pos: Vector2, radius_scale: float = 1.0) -> bool:
	var space := _get_space_state()
	if space == null:
		return false
	if _avoid_shape == null:
		_avoid_shape = CircleShape2D.new()
	_avoid_shape.radius = maxf(2.0, obstacle_avoid_radius_px * radius_scale)
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = _avoid_shape
	q.transform = Transform2D(0.0, world_pos)
	q.collision_mask = OBSTACLE_COLLISION_MASK
	q.collide_with_bodies = true
	q.collide_with_areas = false
	q.exclude = _get_physics_excludes()
	return not space.intersect_shape(q, 1).is_empty()


func _has_clear_corridor(from_pos: Vector2, to_pos: Vector2) -> bool:
	var diff := to_pos - from_pos
	var dist := diff.length()
	if dist <= 1.5:
		return true
	var space := _get_space_state()
	if space == null:
		return true
	var dir := diff / dist
	var perp := Vector2(-dir.y, dir.x) * (obstacle_avoid_radius_px * 0.72)
	var excludes := _get_physics_excludes()
	var offsets: Array[Vector2] = [Vector2.ZERO]
	if dist > 6.0:
		offsets.append(perp)
		offsets.append(-perp)
	for off in offsets:
		var ray := PhysicsRayQueryParameters2D.create(from_pos + off, to_pos + off, OBSTACLE_COLLISION_MASK, excludes)
		ray.collide_with_bodies = true
		ray.collide_with_areas = false
		if not space.intersect_ray(ray).is_empty():
			return false
	return true


func _find_clean_behind_player_pos(prefer_trail: bool = true) -> Vector2:
	if not is_instance_valid(_player):
		return global_position
	var ppos: Vector2 = _player.global_position
	var facing: Vector2 = _get_player_facing()
	var back_dir: Vector2 = -facing
	var candidates: Array[Vector2] = []

	if prefer_trail and _player is OverworldPlayer:
		var trail: Array[Vector2] = (_player as OverworldPlayer).breadcrumb_trail
		for i in range(1, trail.size()):
			var d := ppos.distance_to(trail[i])
			if d >= 14.0 and d <= 28.0:
				candidates.append(trail[i])

	candidates.append(ppos + back_dir * follow_distance_px)
	candidates.append(ppos + back_dir * 14.0)
	for deg in [35.0, -35.0, 70.0, -70.0, 110.0, -110.0]:
		var ang := deg_to_rad(deg)
		var dir_rot := back_dir.rotated(ang)
		candidates.append(ppos + dir_rot * follow_distance_px)
		candidates.append(ppos + dir_rot * 13.0)
	candidates.append(ppos + back_dir * 8.0)

	for cand in candidates:
		if not _is_pos_blocked(cand, 0.85):
			return cand
	return ppos + back_dir * 10.0


func _warp_cleanly_behind_player(play_pop: bool = true) -> void:
	if not is_instance_valid(_player):
		return
	global_position = _find_clean_behind_player_pos(true)
	_stuck_timer = 0.0
	_steer_dir = Vector2.ZERO
	last_avoided_obstacle = false
	warp_count += 1
	if play_pop and is_instance_valid(_sprite) and not is_recalled_in_orb and is_inside_tree():
		if is_instance_valid(_warp_pop_tween):
			_warp_pop_tween.kill()
		_sprite.scale = Vector2(_target_sprite_scale * 0.78, _target_sprite_scale * 0.78)
		_warp_pop_tween = create_tween()
		_warp_pop_tween.tween_property(_sprite, "scale", Vector2(_target_sprite_scale, _target_sprite_scale), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	follower_warped_to_player.emit(global_position)


func _compute_steered_direction(desired_dir: Vector2, lookahead: float) -> Vector2:
	last_avoided_obstacle = false
	if is_recalled_in_orb:
		return desired_dir
	var space := _get_space_state()
	if space == null:
		return desired_dir

	var probe_near := maxf(6.0, lookahead * 0.55)
	var center_clear: bool = (
		not _is_pos_blocked(global_position + desired_dir * probe_near, 0.90)
		and _has_clear_corridor(global_position, global_position + desired_dir * lookahead)
	)
	if center_clear:
		# Soft flank whiskers nudge smoothly around sign corners & archway pillar edges before touching them!
		var whisker_dist := lookahead * 0.72
		var left_dir := desired_dir.rotated(-0.56)
		var right_dir := desired_dir.rotated(0.56)
		var left_hit := _is_pos_blocked(global_position + left_dir * whisker_dist, 0.78)
		var right_hit := _is_pos_blocked(global_position + right_dir * whisker_dist, 0.78)
		if left_hit and not right_hit:
			last_avoided_obstacle = true
			_last_steer_side = 1.0
			return desired_dir.rotated(0.32).normalized()
		if right_hit and not left_hit:
			last_avoided_obstacle = true
			_last_steer_side = -1.0
			return desired_dir.rotated(-0.32).normalized()
		return desired_dir

	last_avoided_obstacle = true
	var fan_angles_deg: Array[float] = [28.0, -28.0, 54.0, -54.0, 80.0, -80.0, 108.0, -108.0]
	for dist_scale in [1.0, 0.52]:
		var test_dist := maxf(6.5, lookahead * dist_scale)
		var best_dir := Vector2.ZERO
		var best_score := -999.0
		var best_side := _last_steer_side
		for deg in fan_angles_deg:
			var rad := deg_to_rad(deg)
			var cand := desired_dir.rotated(rad).normalized()
			var cand_pos := global_position + cand * test_dist
			if _is_pos_blocked(cand_pos, 0.85):
				continue
			if not _has_clear_corridor(global_position, cand_pos):
				continue
			var side := 1.0 if deg > 0.0 else -1.0
			var score := cand.dot(desired_dir) + (0.14 if side == _last_steer_side else 0.0)
			if score > best_score:
				best_score = score
				best_dir = cand
				best_side = side
		if best_dir.length_squared() > 0.01:
			_last_steer_side = best_side
			return best_dir

	return desired_dir


func _physics_process(delta: float) -> void:
	if not visible:
		return
	if not is_instance_valid(_player):
		_resolve_player()
	if not is_instance_valid(_player):
		return

	var dist_to_player: float = global_position.distance_to(_player.global_position)
	var max_catchup_px: float = get_max_catchup_distance_px()
	# Cleanly warp right behind the player if the follower ever falls > 4 tiles (> 64px) behind!
	if not is_bench_resting and dist_to_player > max_catchup_px:
		_warp_cleanly_behind_player(true)
		return

	var player_speed: float = (_player as OverworldPlayer).get_effective_move_speed() if (_player is OverworldPlayer) else follow_speed
	var eff_speed: float = maxf(follow_speed, player_speed * 1.12)
	if is_recalled_in_orb:
		eff_speed = maxf(eff_speed, follow_speed * 1.30)
	elif not is_bench_resting and dist_to_player > follow_distance_px + 14.0:
		eff_speed *= 1.18

	var target_pos: Vector2 = _bench_rest_target if is_bench_resting else _pick_breadcrumb_target()
	var to_target: Vector2 = target_pos - global_position
	var dist: float = to_target.length()

	if dist > 1.5:
		var desired_dir: Vector2 = to_target / dist
		var step: float = minf(dist, eff_speed * delta)
		var lookahead: float = minf(maxf(obstacle_lookahead_px, step + 6.0), maxf(10.0, dist + 4.0))
		var target_steer: Vector2 = _compute_steered_direction(desired_dir, lookahead)
		if _steer_dir.length_squared() < 0.01:
			_steer_dir = target_steer
		else:
			_steer_dir = _steer_dir.lerp(target_steer, clampf(delta * 14.0, 0.0, 1.0)).normalized()

		var move_dir: Vector2 = _steer_dir if _steer_dir.length_squared() > 0.01 else desired_dir
		var prev_pos := global_position
		var next_pos := global_position + move_dir * step

		if is_recalled_in_orb or not _is_pos_blocked(next_pos, 0.85):
			global_position = next_pos
		else:
			# Soft tangent slide along X or Y around prop corners (signs / archway pillars)
			var slide_x := Vector2(global_position.x + move_dir.x * step, global_position.y)
			var slide_y := Vector2(global_position.x, global_position.y + move_dir.y * step)
			var x_ok := absf(move_dir.x) > 0.05 and not _is_pos_blocked(slide_x, 0.82)
			var y_ok := absf(move_dir.y) > 0.05 and not _is_pos_blocked(slide_y, 0.82)
			if x_ok and y_ok:
				global_position = slide_x if slide_x.distance_to(target_pos) <= slide_y.distance_to(target_pos) else slide_y
			elif x_ok:
				global_position = slide_x
			elif y_ok:
				global_position = slide_y
			elif not _is_pos_blocked(global_position + target_steer * step, 0.82):
				global_position += target_steer * step

		var moved_px: float = prev_pos.distance_to(global_position)
		var eff_stuck_timeout: float = 0.22 if (is_inside_tree() and get_tree() != null and not get_tree().get_nodes_in_group("gym_push_boulders").is_empty()) else STUCK_WARP_TIMEOUT_SEC
		if not is_bench_resting and dist_to_player > follow_distance_px + 6.0 and moved_px < step * 0.25:
			_stuck_timer += delta
			if _stuck_timer >= eff_stuck_timeout:
				_warp_cleanly_behind_player(true)
				return
		else:
			_stuck_timer = 0.0

		if moved_px > 0.15:
			_bob_time += delta * 9.0
			if is_instance_valid(_sprite) and not is_recalled_in_orb:
				_sprite.position.y = -absf(sin(_bob_time)) * 3.0
				var disp_x := global_position.x - prev_pos.x
				if absf(disp_x) > 0.15:
					_sprite.flip_h = disp_x < 0.0
	elif is_instance_valid(_sprite) and not is_recalled_in_orb:
		_stuck_timer = 0.0
		_steer_dir = Vector2.ZERO
		if is_bench_resting:
			# Cozy happy idle breathing/bobbing right beside the seated player!
			_bob_time += delta * 3.6
			_sprite.position.y = -absf(sin(_bob_time)) * 1.4
		else:
			_sprite.position.y = move_toward(_sprite.position.y, 0.0, delta * 24.0)

	# Systemic idle_partner_antics update (standing idle in town for 20-30s -> subtle antic + pixel emote,
	# canceling immediately the instant the player moves, rides, sits, or interacts!)
	var p_pos := _player.global_position
	var p_moved := _has_last_player_pos and p_pos.distance_to(_last_player_pos) > 0.45
	_last_player_pos = p_pos
	_has_last_player_pos = true
	var p_busy := is_interacting or is_recalled_in_orb or is_bench_resting
	if _player is OverworldPlayer:
		var owp := _player as OverworldPlayer
		if owp.velocity.length_squared() > 2.0 or owp.is_riding_bike or owp.is_sitting or owp.is_sleeping or owp.movement_locked:
			p_busy = true

	if p_moved or p_busy or dist > 3.0 or not is_in_town_zone():
		if is_playing_idle_antic() or _idle_timer > 0.0:
			cancel_idle_antic()
	else:
		_idle_timer += delta
		var eff_delay := idle_antic_delay_override if idle_antic_delay_override > 0.0 else _idle_antic_threshold
		if not is_playing_idle_antic() and _idle_timer >= eff_delay:
			trigger_idle_antic_now()
		if is_playing_idle_antic() and is_instance_valid(_sprite):
			_antic_anim_t += delta
			match _active_antic_id:
				"sit":
					_sprite.scale = Vector2(_target_sprite_scale * 1.07, _target_sprite_scale * 0.86)
					_sprite.position.y = 2.0 + sin(_antic_anim_t * 2.4) * 0.5
					_sprite.rotation = 0.0
				"bounce":
					_sprite.scale = Vector2(_target_sprite_scale, _target_sprite_scale)
					_sprite.position.y = -absf(sin(_antic_anim_t * 5.8)) * 4.5
					_sprite.rotation = 0.0
				"yawn":
					var stretch := 1.0 + sin(_antic_anim_t * 2.2) * 0.09
					_sprite.scale = Vector2(_target_sprite_scale * (2.0 - stretch), _target_sprite_scale * stretch)
					_sprite.position.y = -sin(_antic_anim_t * 2.2) * 1.0
					_sprite.rotation = 0.0
				"scratch":
					_sprite.scale = Vector2(_target_sprite_scale, _target_sprite_scale)
					_sprite.position.y = -absf(sin(_antic_anim_t * 8.0)) * 1.2
					_sprite.rotation = sin(_antic_anim_t * 14.0) * 0.09
			queue_redraw()

	if is_recalled_in_orb:
		_orb_anim_t += delta
		queue_redraw()


func _draw() -> void:
	if not visible:
		return
	if not is_recalled_in_orb:
		# Crisp Gen 5 grounded contact shadow beneath the follower dinosaur
		var pts := PackedVector2Array()
		for i in range(16):
			var ang := float(i) * TAU / 16.0
			pts.append(Vector2(cos(ang) * 9.0, 9.0 + sin(ang) * 3.2))
		draw_colored_polygon(pts, Color(0.02, 0.04, 0.08, 0.42))
		# Lightweight warm amber pixel glow halo around Fire-type followers during dusk/night!
		if _fire_glow_strength > 0.04:
			var tail_x: float = 5.0 if (is_instance_valid(_sprite) and _sprite.flip_h) else -5.0
			var tail_y: float = -3.0 + (_sprite.position.y if is_instance_valid(_sprite) else 0.0)
			var pulse_r: float = 1.0 + sin(_glow_time * 5.8) * 0.08
			var g_pos := Vector2(tail_x, tail_y)
			draw_circle(g_pos, 15.0 * pulse_r, Color(1.0, 0.56, 0.14, 0.14 * _fire_glow_strength))
			draw_circle(g_pos, 9.5 * pulse_r, Color(1.0, 0.72, 0.24, 0.22 * _fire_glow_strength))
			draw_circle(g_pos, 4.5 * pulse_r, Color(1.0, 0.90, 0.56, 0.28 * _fire_glow_strength))
		# Floating pixel-art ♪ / zZ emote bubble during town idle_partner_antics!
		if is_playing_idle_antic():
			var etex := get_pixel_antic_emote_texture(_active_antic_emote)
			if etex != null:
				var bob := sin(_antic_anim_t * 3.8) * 2.0
				var sy := _sprite.position.y if is_instance_valid(_sprite) else 0.0
				draw_texture(etex, Vector2(-9.0, -34.0 + sy + bob))
		return
	var bob_y: float = -6.0 + sin(_orb_anim_t * 5.2) * 2.5
	var center := Vector2(0.0, bob_y)
	# Floating translucent Amber-Tech Orb trailing behind the hovering player
	draw_circle(Vector2(0.0, 4.0), 5.0, Color(0.02, 0.04, 0.07, 0.35))
	draw_circle(center, 6.0, Color(1.0, 0.72, 0.22, 0.72))
	draw_circle(center, 3.2, Color(1.0, 0.94, 0.64, 0.92))
	draw_arc(center, 7.8, _orb_anim_t * 2.8, _orb_anim_t * 2.8 + PI * 1.4, 20, Color(0.22, 0.94, 1.0, 0.88), 1.4)


func _pick_breadcrumb_target() -> Vector2:
	if _player is OverworldPlayer:
		var trail: Array[Vector2] = (_player as OverworldPlayer).breadcrumb_trail
		if trail.size() >= 2:
			var stop_idx: int = trail.size() - 1
			var accum: float = 0.0
			var found_stop: bool = false
			for i in range(trail.size() - 1):
				accum += trail[i].distance_to(trail[i + 1])
				if accum >= follow_distance_px:
					stop_idx = i + 1
					found_stop = true
					break
			if not found_stop:
				# Trail is still shorter than follow_distance_px (e.g., first 1–2 steps after spawn):
				# project remaining distance behind the tail of the breadcrumb trail so follower never overlaps player.
				var tail_pos := trail[trail.size() - 1]
				var back_dir := (tail_pos - trail[trail.size() - 2])
				if back_dir.length_squared() <= 0.01:
					back_dir = -_get_player_facing()
				else:
					back_dir = back_dir.normalized()
				var remain := maxf(0.0, follow_distance_px - accum)
				var proj := tail_pos + back_dir * remain
				if not _is_pos_blocked(proj, 0.85):
					return proj
				return tail_pos

			# Locate the nearest breadcrumb at or behind stop_idx, then advance along the player's
			# actual walked breadcrumbs rather than cutting diagonally through signs or archway pillars!
			var near_idx: int = stop_idx
			var near_dist: float = global_position.distance_to(trail[stop_idx])
			for j in range(stop_idx + 1, trail.size()):
				var d := global_position.distance_to(trail[j])
				if d < near_dist:
					near_dist = d
					near_idx = j

			for k in range(stop_idx, near_idx + 1):
				if _has_clear_corridor(global_position, trail[k]):
					return trail[k]
			return trail[maxi(stop_idx, near_idx - 1)]
		elif trail.size() == 1:
			var behind := trail[0] - _get_player_facing() * follow_distance_px
			if not _is_pos_blocked(behind, 0.85):
				return behind
			return _find_clean_behind_player_pos(false)
	return _player.global_position - _get_player_facing() * follow_distance_px

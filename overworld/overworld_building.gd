class_name OverworldBuilding
extends StaticBody2D

## Modular Gen 5 (Black 2 & White 2) Paleo-Tech 2.5D exterior building.
## Combines carved volcanic basalt & fossil archways with brushed titanium trim,
## tinted storm-glass panels, pulsing cyan/amber energy conduits, rooftop vents,
## automatic sliding doors, roof occlusion fade, and automatic GameState exit bookmarking.

signal door_opened
signal door_closed
signal building_entered(building_id: String, interior_scene_path: String)
signal roof_occlusion_changed(is_occluded: bool)

const PRESET_CONFIGS: Dictionary = {
	"paleo_lab": {
		"building_id": "prof_valencia_lab",
		"building_title": "VON VALENCIUS PALEO-LAB",
		"interior_scene_path": "res://overworld/valencius_lab_interior.tscn",
		"footprint_size": Vector2(96.0, 68.0),
		"facade_height": 54.0,
		"roof_height": 36.0,
		"door_width": 28.0,
		"door_height": 26.0,
		"accent_color": Color(0.16, 0.92, 0.98),
		"secondary_accent": Color(0.98, 0.72, 0.24),
		"hologram_icon": "dna",
		"show_rooftop_vents": true,
	},
	"med_bay": {
		"building_id": "amber_core_med_bay",
		"building_title": "AMBER-CORE MED-BAY",
		"interior_scene_path": "res://overworld/interiors/med_bay_interior.tscn",
		"footprint_size": Vector2(84.0, 62.0),
		"facade_height": 50.0,
		"roof_height": 34.0,
		"door_width": 26.0,
		"door_height": 24.0,
		"accent_color": Color(0.98, 0.64, 0.20),
		"secondary_accent": Color(0.24, 0.94, 0.88),
		"hologram_icon": "med",
		"show_rooftop_vents": true,
	},
	"tech_mart": {
		"building_id": "sparkcrag_tech_mart",
		"building_title": "KINDLE ISLES TECH-MART",
		"interior_scene_path": "res://overworld/interiors/tech_mart_interior.tscn",
		"footprint_size": Vector2(76.0, 58.0),
		"facade_height": 48.0,
		"roof_height": 30.0,
		"door_width": 24.0,
		"door_height": 24.0,
		"accent_color": Color(0.22, 0.72, 1.0),
		"secondary_accent": Color(1.0, 0.82, 0.26),
		"hologram_icon": "mart",
		"show_rooftop_vents": true,
	},
	"trial_arena": {
		"building_id": "apex_trial_arena",
		"building_title": "WARDEN TRIAL ARENA",
		"interior_scene_path": "res://overworld/interiors/trial_arena_interior.tscn",
		"footprint_size": Vector2(116.0, 68.0),
		"facade_height": 62.0,
		"roof_height": 44.0,
		"door_width": 32.0,
		"door_height": 28.0,
		"accent_color": Color(1.0, 0.36, 0.28),
		"secondary_accent": Color(1.0, 0.78, 0.22),
		"hologram_icon": "arena",
		"show_rooftop_vents": true,
	},
	"player_house": {
		"building_id": "basalt_player_house",
		"building_title": "PLAYER'S HOUSE",
		"interior_scene_path": "res://scenes/interiors/player_house_f1_interior.tscn",
		"footprint_size": Vector2(76.0, 56.0),
		"facade_height": 48.0,
		"roof_height": 34.0,
		"door_width": 22.0,
		"door_height": 22.0,
		"accent_color": Color(1.0, 0.72, 0.22),
		"secondary_accent": Color(0.24, 0.92, 0.98),
		"hologram_icon": "none",
		"show_rooftop_vents": false,
	},
	"rival_house": {
		"building_id": "basalt_rival_house",
		"building_title": "RORY'S HOUSE",
		"interior_scene_path": "res://overworld/interiors/residence_workshop_interior.tscn",
		"footprint_size": Vector2(76.0, 56.0),
		"facade_height": 48.0,
		"roof_height": 34.0,
		"door_width": 22.0,
		"door_height": 22.0,
		"accent_color": Color(0.36, 0.54, 0.92),
		"secondary_accent": Color(1.0, 0.64, 0.24),
		"hologram_icon": "none",
		"show_rooftop_vents": false,
	},
	"residence_workshop": {
		"building_id": "specialist_workshop",
		"building_title": "PALEO WORKSHOP",
		"interior_scene_path": "res://overworld/interiors/residence_workshop_interior.tscn",
		"footprint_size": Vector2(76.0, 56.0),
		"facade_height": 44.0,
		"roof_height": 28.0,
		"door_width": 22.0,
		"door_height": 22.0,
		"accent_color": Color(0.42, 0.94, 0.64),
		"secondary_accent": Color(0.95, 0.74, 0.32),
		"hologram_icon": "wrench",
		"show_rooftop_vents": false,
	},
}

@export_group("Building Identity & Transition")
@export_enum("custom", "paleo_lab", "med_bay", "tech_mart", "trial_arena", "residence_workshop", "player_house", "rival_house") var building_preset: String = "custom"
@export var building_id: String = ""
@export var building_title: String = "PALEO-TECH FACILITY"
@export_file("*.tscn") var interior_scene_path: String = "res://overworld/building_interior.tscn"
@export var target_trial_id: String = ""
@export var exit_tile_offset: Vector2 = Vector2(0.0, 18.0)
@export var fade_duration: float = 0.22
@export var auto_enter_on_step: bool = true
@export var delegate_door_to_portal: bool = false

@export_group("Dimensions & Collision")
@export var footprint_size: Vector2 = Vector2(96.0, 42.0)
@export var facade_height: float = 50.0
@export var roof_height: float = 34.0
@export var door_width: float = 24.0
@export var door_height: float = 24.0

@export_group("Paleo-Tech Visuals")
@export var accent_color: Color = Color(0.18, 0.90, 0.96)
@export var secondary_accent: Color = Color(0.98, 0.68, 0.22)
@export_enum("dna", "med", "mart", "arena", "wrench", "none") var hologram_icon: String = "dna"
@export var show_rooftop_vents: bool = true
@export var occlusion_alpha: float = 0.45
@export var occlusion_fade_duration: float = 0.20

const BUILDING_ART_PATHS: Dictionary = {
	"paleo_lab": "res://assets/buildings/bw2_paleo_lab.png",
	"med_bay": "res://assets/buildings/bw2_pokecenter.png",
	"tech_mart": "res://assets/buildings/bw2_town_house.png",
	"trial_arena": "res://assets/buildings/bw2_caldera_gym.png",
	"residence_workshop": "res://assets/buildings/bw2_town_house.png",
	"player_house": "res://assets/buildings/bw2_player_house.png",
	"rival_house": "res://assets/buildings/bw2_player_house.png",
}

const BUILDING_ART_TINTS: Dictionary = {
	"paleo_lab": Color.WHITE,
	"med_bay": Color.WHITE,
	"tech_mart": Color(0.84, 0.96, 1.08, 1.0),
	"trial_arena": Color.WHITE,
	"residence_workshop": Color.WHITE,
	"player_house": Color.WHITE,
	"rival_house": Color(0.86, 0.90, 1.06, 1.0),
	"arcade": Color(1.08, 0.94, 0.78, 1.0),
	"preserve": Color(0.84, 1.06, 0.88, 1.0),
}

static var _building_tex_cache: Dictionary = {}

@export_group("Final Pixel Art Overrides")
@export var full_building_texture: Texture2D
@export var base_facade_texture: Texture2D
@export var roof_overlay_texture: Texture2D
@export var left_door_texture: Texture2D
@export var right_door_texture: Texture2D
@export var building_sprite_tint: Color = Color.WHITE
@export var use_custom_building_art: bool = true

var _resolved_full_texture: Texture2D = null
var _resolved_art_tint: Color = Color.WHITE
var _resolved_split_ratio: float = 0.54
var _resolved_sprite_scale: float = 1.0
var _resolved_bottom_y: float = 4.0

var _footprint_col: CollisionShape2D = null
var _base_facade: _BaseFacadeVisual = null
var _sliding_door: _SlidingDoorVisual = null
var _roof_canopy: _RoofCanopyVisual = null
var _roof_occlusion_zone: Area2D = null
var _door_approach_zone: Area2D = null
var _door_trigger_zone: Area2D = null
var _exit_marker: Marker2D = null

var _is_occluded: bool = false
var _is_door_open: bool = false
var _is_entering: bool = false
var _occlusion_tween: Tween = null
var _door_tween: Tween = null
var _anim_time: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	y_sort_enabled = true
	# Layer 2: Solid Buildings / Fences / Props
	collision_layer = 2
	collision_mask = 0
	if not is_in_group("overworld_buildings"):
		add_to_group("overworld_buildings")

	_apply_preset_if_configured()
	if GameState != null:
		building_title = GameState.format_story_text(building_title)
	_resolve_building_art()
	_ensure_structure()
	_sync_geometry()


func get_active_building_texture() -> Texture2D:
	if full_building_texture != null:
		return full_building_texture
	if _resolved_full_texture != null:
		return _resolved_full_texture
	return base_facade_texture


func is_using_custom_building_art() -> bool:
	return get_active_building_texture() != null


func _load_cached_building_tex(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _building_tex_cache.has(path):
		return _building_tex_cache[path] as Texture2D
	if ResourceLoader.exists(path):
		var tex := ResourceLoader.load(path) as Texture2D
		if tex != null:
			_building_tex_cache[path] = tex
			return tex
	return null


func _resolve_building_art() -> void:
	_resolved_full_texture = null
	_resolved_art_tint = building_sprite_tint
	if not use_custom_building_art:
		return
	if base_facade_texture != null or roof_overlay_texture != null:
		return
	if full_building_texture != null:
		_resolved_full_texture = full_building_texture
		return

	var preset_key := building_preset.strip_edges().to_lower()
	var id_low := ("%s %s" % [building_id, building_title]).to_lower()
	var tex_path := ""
	var tint_key := preset_key

	if BUILDING_ART_PATHS.has(preset_key):
		tex_path = str(BUILDING_ART_PATHS[preset_key])
	else:
		if id_low.contains("arcade"):
			tex_path = str(BUILDING_ART_PATHS["paleo_lab"])
			tint_key = "arcade"
		elif id_low.contains("preserve"):
			tex_path = str(BUILDING_ART_PATHS["paleo_lab"])
			tint_key = "preserve"
		elif id_low.contains("lab"):
			tex_path = str(BUILDING_ART_PATHS["paleo_lab"])
			tint_key = "paleo_lab"
		elif id_low.contains("trial") or id_low.contains("gym") or id_low.contains("arena") or id_low.contains("citadel"):
			tex_path = str(BUILDING_ART_PATHS["trial_arena"])
			tint_key = "trial_arena"
		elif id_low.contains("med") or id_low.contains("center") or id_low.contains("clinic"):
			tex_path = str(BUILDING_ART_PATHS["med_bay"])
			tint_key = "med_bay"
		elif id_low.contains("mart") or id_low.contains("shop") or id_low.contains("provisioner"):
			tex_path = str(BUILDING_ART_PATHS["tech_mart"])
			tint_key = "tech_mart"
		else:
			tex_path = str(BUILDING_ART_PATHS["residence_workshop"])
			tint_key = "residence_workshop"

	_resolved_full_texture = _load_cached_building_tex(tex_path)
	if building_sprite_tint == Color.WHITE and BUILDING_ART_TINTS.has(tint_key):
		_resolved_art_tint = BUILDING_ART_TINTS[tint_key] as Color


func _apply_preset_if_configured() -> void:
	var key := building_preset.strip_edges().to_lower()
	if key == "custom" or not PRESET_CONFIGS.has(key):
		if building_id.is_empty():
			building_id = name.to_snake_case()
		return
	var cfg: Dictionary = PRESET_CONFIGS[key] as Dictionary
	if building_id.is_empty():
		building_id = str(cfg["building_id"])
	if building_title == "PALEO-TECH FACILITY":
		building_title = str(cfg["building_title"])
	if interior_scene_path == "res://overworld/building_interior.tscn" or interior_scene_path.is_empty():
		interior_scene_path = str(cfg["interior_scene_path"])
	if footprint_size == Vector2(96.0, 42.0):
		footprint_size = cfg["footprint_size"] as Vector2
	if is_equal_approx(facade_height, 50.0):
		facade_height = float(cfg["facade_height"])
	if is_equal_approx(roof_height, 34.0):
		roof_height = float(cfg["roof_height"])
	if is_equal_approx(door_width, 24.0):
		door_width = float(cfg["door_width"])
	if is_equal_approx(door_height, 24.0):
		door_height = float(cfg["door_height"])
	if accent_color == Color(0.18, 0.90, 0.96):
		accent_color = cfg["accent_color"] as Color
	if secondary_accent == Color(0.98, 0.68, 0.22):
		secondary_accent = cfg["secondary_accent"] as Color
	if hologram_icon == "dna" and key != "paleo_lab":
		hologram_icon = str(cfg["hologram_icon"])
	show_rooftop_vents = bool(cfg["show_rooftop_vents"])


func _ensure_structure() -> void:
	# 1. Lower-wall-only CollisionShape2D (upper roof/antennas stay non-colliding)
	_footprint_col = get_node_or_null("FootprintCollision") as CollisionShape2D
	if _footprint_col == null:
		_footprint_col = CollisionShape2D.new()
		_footprint_col.name = "FootprintCollision"
		add_child(_footprint_col)
	if _footprint_col.shape == null:
		_footprint_col.shape = RectangleShape2D.new()

	# 2. Procedural or textured Base Facade
	var existing_base := get_node_or_null("BaseFacade")
	if existing_base is _BaseFacadeVisual:
		_base_facade = existing_base as _BaseFacadeVisual
	else:
		if existing_base != null:
			existing_base.queue_free()
		_base_facade = _BaseFacadeVisual.new()
		_base_facade.name = "BaseFacade"
		add_child(_base_facade)
	_base_facade.owner_building = self
	_base_facade.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_base_facade.z_index = 0

	# 3. Animated Automatic Sliding Door Rig
	var existing_door := get_node_or_null("SlidingDoorRig")
	if existing_door is _SlidingDoorVisual:
		_sliding_door = existing_door as _SlidingDoorVisual
	else:
		if existing_door != null:
			existing_door.queue_free()
		_sliding_door = _SlidingDoorVisual.new()
		_sliding_door.name = "SlidingDoorRig"
		add_child(_sliding_door)
	_sliding_door.owner_building = self
	_sliding_door.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sliding_door.z_index = 1

	# 4. Upper Roof Canopy, Vents, Beacons & Hovering Hologram (fades on occlusion)
	var existing_roof := get_node_or_null("RoofCanopy")
	if existing_roof is _RoofCanopyVisual:
		_roof_canopy = existing_roof as _RoofCanopyVisual
	else:
		if existing_roof != null:
			existing_roof.queue_free()
		_roof_canopy = _RoofCanopyVisual.new()
		_roof_canopy.name = "RoofCanopy"
		add_child(_roof_canopy)
	_roof_canopy.owner_building = self
	_roof_canopy.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_roof_canopy.z_index = 6

	# 5. Roof Occlusion Area2D behind lower footprint
	_roof_occlusion_zone = _ensure_area("RoofOcclusionZone")
	if not _roof_occlusion_zone.body_entered.is_connected(_on_roof_occlusion_entered):
		_roof_occlusion_zone.body_entered.connect(_on_roof_occlusion_entered)
	if not _roof_occlusion_zone.body_exited.is_connected(_on_roof_occlusion_exited):
		_roof_occlusion_zone.body_exited.connect(_on_roof_occlusion_exited)

	# 6. Door Approach Area2D (proactive automatic sliding doors)
	_door_approach_zone = _ensure_area("DoorApproachZone")
	if not _door_approach_zone.body_entered.is_connected(_on_door_approach_entered):
		_door_approach_zone.body_entered.connect(_on_door_approach_entered)
	if not _door_approach_zone.body_exited.is_connected(_on_door_approach_exited):
		_door_approach_zone.body_exited.connect(_on_door_approach_exited)

	# 7. Door Threshold Entry Trigger Area2D
	_door_trigger_zone = _ensure_area("DoorTriggerZone")
	if not _door_trigger_zone.body_entered.is_connected(_on_door_trigger_entered):
		_door_trigger_zone.body_entered.connect(_on_door_trigger_entered)

	# 8. Exact Exterior Return Marker (one tile outside threshold)
	_exit_marker = get_node_or_null("ExitMarker") as Marker2D
	if _exit_marker == null:
		_exit_marker = Marker2D.new()
		_exit_marker.name = "ExitMarker"
		add_child(_exit_marker)


func _ensure_area(area_name: String) -> Area2D:
	var area := get_node_or_null(area_name) as Area2D
	if area == null:
		area = Area2D.new()
		area.name = area_name
		add_child(area)
	area.monitoring = true
	area.monitorable = true
	var col := area.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col == null:
		col = CollisionShape2D.new()
		col.name = "CollisionShape2D"
		area.add_child(col)
	if col.shape == null:
		col.shape = RectangleShape2D.new()
	return area


func _sync_geometry() -> void:
	# Lower wall collision footprint only (y from -footprint_size.y to 0)
	if is_instance_valid(_footprint_col) and _footprint_col.shape is RectangleShape2D:
		var rect := _footprint_col.shape as RectangleShape2D
		rect.size = footprint_size
		_footprint_col.position = Vector2(0.0, -footprint_size.y * 0.5)

	# Roof occlusion zone strictly behind the lower footprint under roof overhang
	var occ_height := maxf(24.0, (facade_height + roof_height) - footprint_size.y + 8.0)
	var occ_col := _roof_occlusion_zone.get_node("CollisionShape2D") as CollisionShape2D
	(occ_col.shape as RectangleShape2D).size = Vector2(footprint_size.x + 12.0, occ_height)
	_roof_occlusion_zone.position = Vector2(0.0, -footprint_size.y - occ_height * 0.5)

	# Door approach sensor in front of the entrance
	var app_col := _door_approach_zone.get_node("CollisionShape2D") as CollisionShape2D
	(app_col.shape as RectangleShape2D).size = Vector2(door_width + 26.0, 28.0)
	_door_approach_zone.position = Vector2(0.0, 14.0)

	# Door threshold trigger cleanly outside front wall mat (y = +4px)
	var trig_col := _door_trigger_zone.get_node("CollisionShape2D") as CollisionShape2D
	(trig_col.shape as RectangleShape2D).size = Vector2(maxf(14.0, door_width - 2.0), 10.0)
	_door_trigger_zone.position = Vector2(0.0, 4.0)

	# Exit marker placed cleanly one tile outside threshold (safe distance past trigger zone!)
	if building_preset in ["med_bay", "paleo_lab"] and exit_tile_offset.y < 22.0:
		exit_tile_offset = Vector2(0.0, 22.0)
	_exit_marker.position = exit_tile_offset

	# Compute uniform bottom-aligned scaling for custom full-building PNGs (split into base + roof)
	if _resolved_full_texture != null:
		var tex_sz := _resolved_full_texture.get_size()
		if tex_sz.x > 0.0 and tex_sz.y > 0.0:
			var target_w := footprint_size.x * 1.16
			var target_h := (facade_height + roof_height) * 1.06
			_resolved_sprite_scale = minf(target_w / tex_sz.x, target_h / tex_sz.y)
			_resolved_bottom_y = 4.0

	_base_facade.sync_optional_sprite()
	_sliding_door.sync_optional_sprites()
	_roof_canopy.sync_optional_sprite()


func _process(delta: float) -> void:
	_anim_time += delta
	if is_instance_valid(_base_facade):
		_base_facade.queue_redraw()
	if is_instance_valid(_sliding_door):
		_sliding_door.queue_redraw()
	if is_instance_valid(_roof_canopy):
		_roof_canopy.queue_redraw()


func is_roof_occluded() -> bool:
	return _is_occluded


func is_door_open() -> bool:
	return _is_door_open


func get_roof_and_footprint_exclusion_rect(extra_margin_px: float = 6.0) -> Rect2:
	## Authoritative 2D exclusion Rect2 covering BOTH the lower wall footprint AND the upper roof overhang/canopy,
	## so ambient/wild creature spawners and patrol waypoints never land on building roofs or walls.
	var eff_w: float = maxf(footprint_size.x, 72.0) + extra_margin_px * 2.0
	var occ_h: float = maxf(24.0, (facade_height + roof_height) - footprint_size.y + 8.0)
	var top_y: float = position.y - footprint_size.y - occ_h - extra_margin_px
	var bottom_y: float = position.y + 4.0
	return Rect2(position.x - eff_w * 0.5, top_y, eff_w, maxf(16.0, bottom_y - top_y))


func get_exit_world_position() -> Vector2:
	if is_instance_valid(_exit_marker):
		return _exit_marker.global_position
	return global_position + exit_tile_offset


func set_roof_occluded(occluded: bool) -> void:
	if _is_occluded == occluded:
		return
	_is_occluded = occluded
	if is_instance_valid(_occlusion_tween):
		_occlusion_tween.kill()
	if is_instance_valid(_roof_canopy):
		var target_alpha := clampf(occlusion_alpha, 0.15, 1.0) if occluded else 1.0
		_occlusion_tween = create_tween()
		_occlusion_tween.tween_property(
			_roof_canopy,
			"modulate:a",
			target_alpha,
			maxf(0.05, occlusion_fade_duration)
		).set_trans(Tween.TRANS_SINE)
	roof_occlusion_changed.emit(occluded)


func set_door_open(open: bool, play_chime: bool = true) -> void:
	if _is_door_open == open:
		return
	_is_door_open = open
	if is_instance_valid(_door_tween):
		_door_tween.kill()
	if is_instance_valid(_sliding_door):
		var target := 1.0 if open else 0.0
		if open:
			_sliding_door.flash_intensity = 1.0
		_door_tween = create_tween().set_parallel(true)
		_door_tween.tween_property(_sliding_door, "open_ratio", target, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if open:
			_door_tween.tween_property(_sliding_door, "flash_intensity", 0.0, 0.34).set_trans(Tween.TRANS_SINE)
	if open:
		if play_chime:
			if AudioManager != null:
				AudioManager.play_world_sfx("door_open")
			else:
				BattleSFX.play_cue("door_slide", self)
		door_opened.emit()
	else:
		if play_chime and AudioManager != null:
			AudioManager.play_world_sfx("door_close")
		door_closed.emit()


func interact(player: OverworldPlayer = null) -> void:
	if _is_entering or delegate_door_to_portal or interior_scene_path.strip_edges().is_empty():
		return
	if is_instance_valid(player):
		var dist_to_door := player.global_position.distance_to(global_position + Vector2(0.0, 6.0))
		if dist_to_door <= maxf(32.0, door_width + 12.0):
			enter_building(player)


func enter_building(player: Node2D = null, perform_scene_change: bool = true) -> void:
	if _is_entering or delegate_door_to_portal or interior_scene_path.strip_edges().is_empty():
		return

	# Prevent bypassing the scripted Prof. Birch-style rescue on Route 1 by ducking straight into the Fossil Nursery!
	var norm_bid := building_id.strip_edges().to_lower()
	if GameState != null and norm_bid == "route1_fossil_nursery":
		var has_starter_r1: bool = bool(GameState.get_flag(StoryFlags.HAS_STARTER, false))
		var birch_done_r1: bool = bool(GameState.get_flag(StoryFlags.ACT1_PROF_BIRCH_RESCUE_DONE, false))
		if has_starter_r1 and not birch_done_r1 and is_inside_tree() and get_tree() != null:
			for rn in get_tree().get_nodes_in_group("route1_birch_rescue"):
				if is_instance_valid(rn) and rn.has_method("is_rescue_active") and bool(rn.call("is_rescue_active")):
					if rn.has_method("interact"):
						rn.call("interact", player as OverworldPlayer)
					return

	# Keep the opening Basalt Haven beat tight: before claiming your starter + Paleodex, politely direct players to von Valencius's Lab!
	if GameState != null and not bool(GameState.get_flag(StoryFlags.HAS_STARTER, false)):
		if norm_bid in ["basalt_cottage_nw", "basalt_cottage_ne", "basalt_cottage_cove", "basalt_cottage_east", "basalt_cottage_green", "basalt_rival_house"]:
			if is_instance_valid(player):
				player.global_position = get_exit_world_position() + Vector2(0.0, 6.0)
				if player.has_method("set_facing"):
					player.call("set_facing", Vector2.DOWN)
			HD2DDialogueBox.show_quick_dialogue(
				self,
				"BASALT HAVEN",
				"Prof. von Valencius is waiting for you at his Paleo-Lab north of the plaza! Head there first to claim your partner and Paleodex.",
				"",
				player as OverworldPlayer
			)
			return

	_is_entering = true

	if is_instance_valid(player) and player.has_method("set_movement_locked"):
		player.call("set_movement_locked", true)

	set_door_open(true, true)

	# Step player and follower smoothly across the illuminated doorway threshold
	var threshold_pos := global_position + Vector2(0.0, -4.0)
	if is_instance_valid(player):
		if player.has_method("set_facing"):
			player.call("set_facing", Vector2.UP)
		var step_tween := create_tween()
		step_tween.tween_property(player, "global_position", threshold_pos, 0.22).set_trans(Tween.TRANS_SINE)

		if is_inside_tree() and get_tree() != null:
			for node in get_tree().get_nodes_in_group("overworld_followers"):
				if node is Node2D and (node as Node2D).visible:
					var f_tween := create_tween()
					f_tween.tween_property(node, "global_position", global_position + Vector2(0.0, 6.0), 0.22).set_trans(Tween.TRANS_SINE)

		await step_tween.finished

	# Bookmark exact exterior exit point one tile outside this door
	var current_scene_path := ""
	if is_inside_tree() and get_tree() != null and get_tree().current_scene != null:
		current_scene_path = get_tree().current_scene.scene_file_path
	GameState.set_last_building_exit(
		current_scene_path,
		get_exit_world_position(),
		Vector2.DOWN,
		building_id,
		false
	)

	if not target_trial_id.strip_edges().is_empty():
		var entered_tid := target_trial_id.strip_edges().to_lower()
		var canon_tid := GameState._resolve_canonical_trial_id(entered_tid)
		GameState.current_gym_trial_id = canon_tid if not canon_tid.is_empty() else entered_tid
		# Never pre-arm active_trial_id on door entry (only the Warden boss battle sets active_trial_id!).
		GameState.active_trial_id = ""
		# Keep COMPLETED gym puzzles permanently solved when stepping out to heal and re-entering,
		# while resetting unfinished/partial puzzles cleanly so players never hit stale partial states!
		var tid_now: String = GameState.current_gym_trial_id
		var puzzle_already_solved: bool = (
			GameState.is_trial_cleared(tid_now)
			or bool(GameState.get_flag(StoryFlags.get_gym_puzzle_solved_flag(tid_now), false))
			or (tid_now == "trial_01_taro" and bool(GameState.get_flag("apex_trial_1_puzzle_solved", false)))
		)
		if not puzzle_already_solved:
			GameState.set_flag(StoryFlags.get_gym_puzzle_flag(tid_now), {}, false)
			if tid_now == "trial_01_taro":
				GameState.set_flag("apex_trial_1_puzzle_solved", false, false)

	building_entered.emit(building_id, interior_scene_path)

	if perform_scene_change and not interior_scene_path.is_empty():
		await GameState.transition_to_scene(interior_scene_path, "", fade_duration)

	_is_entering = false


func _on_roof_occlusion_entered(body: Node) -> void:
	if body is Node2D and body.is_in_group("player"):
		set_roof_occluded(true)


func _on_roof_occlusion_exited(body: Node) -> void:
	if body is Node2D and body.is_in_group("player"):
		set_roof_occluded(false)


func _on_door_approach_entered(body: Node) -> void:
	if body is Node2D and body.is_in_group("player"):
		set_door_open(true, true)


func _on_door_approach_exited(body: Node) -> void:
	if not _is_entering and body is Node2D and body.is_in_group("player"):
		set_door_open(false, building_preset == "med_bay")


func _on_door_trigger_entered(body: Node) -> void:
	if not auto_enter_on_step or _is_entering:
		return
	if body is Node2D and body.is_in_group("player"):
		enter_building(body as Node2D, true)


# ==============================================================================
# Procedural Gen 5 Paleo-Tech Visual Sub-Nodes (Zero Placeholder Stubs)
# ==============================================================================

class _BaseFacadeVisual extends Node2D:
	var owner_building: OverworldBuilding = null
	var _override_sprite: Sprite2D = null

	func sync_optional_sprite() -> void:
		if owner_building == null:
			return
		var full_tex := owner_building._resolved_full_texture
		if full_tex != null and owner_building.base_facade_texture == null:
			if not is_instance_valid(_override_sprite):
				_override_sprite = Sprite2D.new()
				_override_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				add_child(_override_sprite)
			var tex_sz := full_tex.get_size()
			var split_y := floorf(tex_sz.y * owner_building._resolved_split_ratio)
			var lower_h := maxf(1.0, tex_sz.y - split_y)
			var atlas := AtlasTexture.new()
			atlas.atlas = full_tex
			atlas.region = Rect2(0.0, split_y, tex_sz.x, lower_h)
			_override_sprite.texture = atlas
			_override_sprite.centered = true
			var sc := owner_building._resolved_sprite_scale
			_override_sprite.scale = Vector2(sc, sc)
			_override_sprite.position = Vector2(0.0, owner_building._resolved_bottom_y - lower_h * sc * 0.5)
			_override_sprite.modulate = owner_building._resolved_art_tint
			_override_sprite.visible = true
		elif owner_building.base_facade_texture != null:
			if not is_instance_valid(_override_sprite):
				_override_sprite = Sprite2D.new()
				_override_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				add_child(_override_sprite)
			_override_sprite.texture = owner_building.base_facade_texture
			_override_sprite.scale = Vector2.ONE
			_override_sprite.position = Vector2(0.0, -owner_building.facade_height * 0.5)
			_override_sprite.modulate = Color.WHITE
			_override_sprite.visible = true
		elif is_instance_valid(_override_sprite):
			_override_sprite.visible = false

	func _draw() -> void:
		if owner_building == null or (is_instance_valid(_override_sprite) and _override_sprite.visible):
			return

		var w := owner_building.footprint_size.x
		var half_w := w * 0.5
		var fh := owner_building.facade_height
		var dw := owner_building.door_width
		var dh := owner_building.door_height
		var accent := owner_building.accent_color
		var amber := owner_building.secondary_accent
		var pulse := 0.72 + 0.28 * sin(owner_building._anim_time * 3.2)

		# Ground drop shadow
		draw_rect(Rect2(-half_w - 4.0, -4.0, w + 8.0, 9.0), Color(0.02, 0.03, 0.05, 0.36))

		# Carved volcanic basalt masonry wall body
		draw_rect(Rect2(-half_w, -fh, w, fh), Color(0.15, 0.16, 0.21))
		# Lower stone plinth
		draw_rect(Rect2(-half_w - 1.0, -9.0, w + 2.0, 9.0), Color(0.22, 0.23, 0.28))
		draw_line(Vector2(-half_w - 1.0, -9.0), Vector2(half_w + 1.0, -9.0), Color(0.42, 0.46, 0.54), 1.0)

		# Horizontal basalt masonry seams
		for row_y: float in [-18.0, -28.0, -38.0]:
			if absf(row_y) < fh - 4.0:
				draw_line(Vector2(-half_w + 5.0, row_y), Vector2(half_w - 5.0, row_y), Color(0.10, 0.11, 0.15), 1.0)

		# Brushed titanium structural corner pilasters
		for side: float in [-1.0, 1.0]:
			var px := (-half_w) if side < 0.0 else (half_w - 6.0)
			draw_rect(Rect2(px, -fh, 6.0, fh), Color(0.46, 0.52, 0.60))
			draw_rect(Rect2(px + 1.0, -fh + 2.0, 2.0, fh - 4.0), Color(0.68, 0.74, 0.82))
			# Vertical glowing amber/cyan conduit channel
			var conduit_x := px + (4.0 if side < 0.0 else 1.0)
			draw_rect(Rect2(conduit_x, -fh + 6.0, 1.5, fh - 16.0), Color(amber.r, amber.g, amber.b, pulse))

		# Horizontal pulsing LED trim strip under roof fascia
		draw_rect(Rect2(-half_w + 2.0, -fh + 2.0, w - 4.0, 2.5), Color(accent.r, accent.g, accent.b, pulse))

		# Tinted storm-glass side windows flanking doorway
		var side_span := half_w - dw * 0.5 - 12.0
		if side_span >= 12.0:
			var win_w := minf(24.0, side_span - 2.0)
			var win_h := minf(16.0, fh - 20.0)
			var win_y := -dh - 4.0
			for side: float in [-1.0, 1.0]:
				var wx := (-half_w + 9.0) if side < 0.0 else (half_w - 9.0 - win_w)
				draw_rect(Rect2(wx - 1.0, win_y - 1.0, win_w + 2.0, win_h + 2.0), Color(0.50, 0.56, 0.66))
				draw_rect(Rect2(wx, win_y, win_w, win_h), Color(0.08, 0.20, 0.30).lerp(accent, 0.24 * pulse))
				# Crisp pixel glass specular glint
				draw_line(Vector2(wx + 2.0, win_y + win_h - 3.0), Vector2(wx + win_w * 0.45, win_y + 2.0), Color(0.84, 0.96, 1.0, 0.42), 1.5)
				draw_rect(Rect2(wx, win_y + win_h - 2.0, win_w, 1.5), Color(accent.r, accent.g, accent.b, 0.65 * pulse))

		# Carved fossil & titanium doorway archway frame
		var arch_rect := Rect2(-dw * 0.5 - 4.0, -dh - 5.0, dw + 8.0, dh + 5.0)
		draw_rect(arch_rect, Color(0.32, 0.35, 0.42))
		draw_rect(Rect2(-dw * 0.5 - 2.0, -dh - 3.0, dw + 4.0, dh + 3.0), Color(0.58, 0.64, 0.72))
		# Illuminated doorstep threshold pad
		draw_rect(Rect2(-dw * 0.5 - 2.0, -1.0, dw + 4.0, 5.0), Color(0.14, 0.18, 0.25))
		draw_rect(Rect2(-dw * 0.5 + 1.0, 0.5, dw - 2.0, 2.0), Color(accent.r, accent.g, accent.b, 0.55 + 0.35 * pulse))


class _SlidingDoorVisual extends Node2D:
	var owner_building: OverworldBuilding = null
	var open_ratio: float = 0.0
	var flash_intensity: float = 0.0
	var _left_sprite: Sprite2D = null
	var _right_sprite: Sprite2D = null

	func sync_optional_sprites() -> void:
		if owner_building == null:
			return
		if owner_building.left_door_texture != null and owner_building.right_door_texture != null:
			if not is_instance_valid(_left_sprite):
				_left_sprite = Sprite2D.new()
				_left_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				add_child(_left_sprite)
			if not is_instance_valid(_right_sprite):
				_right_sprite = Sprite2D.new()
				_right_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				add_child(_right_sprite)
			_left_sprite.texture = owner_building.left_door_texture
			_right_sprite.texture = owner_building.right_door_texture
			_left_sprite.visible = true
			_right_sprite.visible = true
		else:
			if is_instance_valid(_left_sprite):
				_left_sprite.visible = false
			if is_instance_valid(_right_sprite):
				_right_sprite.visible = false

	func _draw() -> void:
		if owner_building == null:
			return
		var dw := owner_building.door_width
		var dh := owner_building.door_height
		var half_dw := dw * 0.5
		var accent := owner_building.accent_color
		var amber := owner_building.secondary_accent

		# When a full custom pixel-art building PNG is active, keep the painted doorway unobstructed
		# and draw only a sleek illuminated Paleo-Tech doorstep sensor pad that glows on approach.
		if owner_building._resolved_full_texture != null and not (is_instance_valid(_left_sprite) and _left_sprite.visible):
			var pulse := 0.45 + 0.30 * sin(owner_building._anim_time * 3.2)
			var glow_a := clampf(pulse * 0.35 + open_ratio * 0.45 + flash_intensity * 0.40, 0.0, 0.95)
			var pad_col := accent.lerp(amber, 0.25).lerp(Color.WHITE, flash_intensity * 0.65)
			draw_rect(Rect2(-half_dw * 0.75, 0.0, dw * 0.75, 4.0), Color(0.08, 0.12, 0.18, 0.55))
			draw_rect(Rect2(-half_dw * 0.62, 1.0, dw * 0.62, 2.0), Color(pad_col.r, pad_col.g, pad_col.b, glow_a))
			return

		# Dark interior entrance recess visible as doors slide apart
		draw_rect(Rect2(-half_dw, -dh, dw, dh), Color(0.03, 0.05, 0.09))
		if open_ratio > 0.05:
			# Subtle welcoming interior floor glow
			draw_rect(Rect2(-half_dw + 2.0, -5.0, dw - 4.0, 5.0), Color(accent.r, accent.g, accent.b, 0.32 * open_ratio))

		var slide_px := half_dw * 0.88 * clampf(open_ratio, 0.0, 1.0)
		var panel_w := maxf(2.0, half_dw - slide_px)

		if is_instance_valid(_left_sprite) and _left_sprite.visible:
			_left_sprite.position = Vector2(-half_dw + panel_w * 0.5, -dh * 0.5)
			_right_sprite.position = Vector2(half_dw - panel_w * 0.5, -dh * 0.5)
		else:
			var glass_col := Color(0.14, 0.34, 0.46, 0.92).lerp(accent, 0.25 + flash_intensity * 0.45)
			var frame_col := Color(0.62, 0.68, 0.78)
			var seam_col := accent.lerp(Color.WHITE, flash_intensity * 0.7)

			# Left sliding glass/energy panel
			draw_rect(Rect2(-half_dw, -dh, panel_w, dh), frame_col)
			if panel_w > 2.0:
				draw_rect(Rect2(-half_dw + 1.0, -dh + 2.0, panel_w - 2.0, dh - 4.0), glass_col)
				draw_rect(Rect2(-half_dw + panel_w - 1.5, -dh + 1.0, 1.5, dh - 2.0), seam_col)

			# Right sliding glass/energy panel
			var rx := half_dw - panel_w
			draw_rect(Rect2(rx, -dh, panel_w, dh), frame_col)
			if panel_w > 2.0:
				draw_rect(Rect2(rx + 1.0, -dh + 2.0, panel_w - 2.0, dh - 4.0), glass_col)
				draw_rect(Rect2(rx, -dh + 1.0, 1.5, dh - 2.0), seam_col)

		# Door header light-strip sensor (flashes cyan/amber on open)
		var strip_col := accent.lerp(amber, 0.35).lerp(Color.WHITE, flash_intensity * 0.75)
		var strip_alpha := 0.55 + flash_intensity * 0.45
		draw_rect(Rect2(-half_dw - 1.0, -dh - 3.0, dw + 2.0, 2.0), Color(strip_col.r, strip_col.g, strip_col.b, strip_alpha))


class _RoofCanopyVisual extends Node2D:
	var owner_building: OverworldBuilding = null
	var _override_sprite: Sprite2D = null

	func sync_optional_sprite() -> void:
		if owner_building == null:
			return
		var full_tex := owner_building._resolved_full_texture
		if full_tex != null and owner_building.roof_overlay_texture == null:
			if not is_instance_valid(_override_sprite):
				_override_sprite = Sprite2D.new()
				_override_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				add_child(_override_sprite)
			var tex_sz := full_tex.get_size()
			var split_y := floorf(tex_sz.y * owner_building._resolved_split_ratio)
			var lower_h := maxf(1.0, tex_sz.y - split_y)
			var upper_h := maxf(1.0, split_y)
			var atlas := AtlasTexture.new()
			atlas.atlas = full_tex
			atlas.region = Rect2(0.0, 0.0, tex_sz.x, upper_h)
			_override_sprite.texture = atlas
			_override_sprite.centered = true
			var sc := owner_building._resolved_sprite_scale
			_override_sprite.scale = Vector2(sc, sc)
			_override_sprite.position = Vector2(0.0, owner_building._resolved_bottom_y - lower_h * sc - upper_h * sc * 0.5)
			_override_sprite.modulate = owner_building._resolved_art_tint
			_override_sprite.visible = true
		elif owner_building.roof_overlay_texture != null:
			if not is_instance_valid(_override_sprite):
				_override_sprite = Sprite2D.new()
				_override_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				add_child(_override_sprite)
			_override_sprite.texture = owner_building.roof_overlay_texture
			_override_sprite.scale = Vector2.ONE
			_override_sprite.position = Vector2(0.0, -owner_building.facade_height - owner_building.roof_height * 0.5)
			_override_sprite.modulate = Color.WHITE
			_override_sprite.visible = true
		elif is_instance_valid(_override_sprite):
			_override_sprite.visible = false

	func _draw() -> void:
		if owner_building == null or (is_instance_valid(_override_sprite) and _override_sprite.visible):
			return

		var w := owner_building.footprint_size.x
		var half_w := w * 0.5
		var fh := owner_building.facade_height
		var rh := owner_building.roof_height
		var roof_bottom := -fh + 2.0
		var roof_top := -fh - rh
		var accent := owner_building.accent_color
		var amber := owner_building.secondary_accent
		var t := owner_building._anim_time
		var pulse := 0.65 + 0.35 * sin(t * 3.6)

		# Sloped obsidian-basalt & brushed-titanium roof deck (2.5D trapezoid)
		var roof_poly := PackedVector2Array([
			Vector2(-half_w - 5.0, roof_bottom),
			Vector2(half_w + 5.0, roof_bottom),
			Vector2(half_w - 6.0, roof_top + 6.0),
			Vector2(-half_w + 6.0, roof_top + 6.0),
		])
		draw_colored_polygon(roof_poly, Color(0.20, 0.23, 0.30))

		# Upper titanium crown cap
		var crown_poly := PackedVector2Array([
			Vector2(-half_w + 4.0, roof_top + 11.0),
			Vector2(half_w - 4.0, roof_top + 11.0),
			Vector2(half_w - 11.0, roof_top),
			Vector2(-half_w + 11.0, roof_top),
		])
		draw_colored_polygon(crown_poly, Color(0.36, 0.42, 0.52))

		# Roof fascia overhang rim & glowing energy seam
		draw_rect(Rect2(-half_w - 5.0, roof_bottom - 3.0, w + 10.0, 3.0), Color(0.54, 0.60, 0.70))
		draw_line(Vector2(-half_w + 6.0, roof_top + 6.0), Vector2(half_w - 6.0, roof_top + 6.0), Color(accent.r, accent.g, accent.b, pulse), 2.0)

		# Carved fossil tooth-crest ridge along center gable
		var crest_w := minf(36.0, w * 0.38)
		draw_rect(Rect2(-crest_w * 0.5, roof_bottom - 8.0, crest_w, 8.0), Color(0.28, 0.31, 0.38))
		draw_rect(Rect2(-crest_w * 0.5 + 2.0, roof_bottom - 6.0, crest_w - 4.0, 2.0), Color(amber.r, amber.g, amber.b, 0.9))

		# Rooftop geothermal vents / wind-turbine fans & pulsing beacons
		if owner_building.show_rooftop_vents:
			for side: float in [-1.0, 1.0]:
				var vx := side * (half_w * 0.54)
				var vy := roof_top + 11.0
				draw_rect(Rect2(vx - 6.0, vy - 5.0, 12.0, 8.0), Color(0.14, 0.17, 0.22))
				draw_rect(Rect2(vx - 5.0, vy - 4.0, 10.0, 2.0), Color(0.56, 0.62, 0.72))
				# Animated spinning turbine crossbar
				var blade_len := 4.0
				var ang := t * 4.5 * side
				var b_dir := Vector2(cos(ang), sin(ang) * 0.45) * blade_len
				draw_line(Vector2(vx, vy) - b_dir, Vector2(vx, vy) + b_dir, Color(accent.r, accent.g, accent.b, 0.85), 1.5)
				# Pulsing rooftop beacon mast
				draw_line(Vector2(vx, vy - 5.0), Vector2(vx, vy - 12.0), Color(0.62, 0.68, 0.76), 1.0)
				draw_circle(Vector2(vx, vy - 12.0), 2.0, Color(amber.r, amber.g, amber.b, pulse))

		# Floating animated pixel hologram icon above entrance
		if owner_building.hologram_icon != "none":
			var bob := sin(t * 4.0) * 2.2
			var holo_center := Vector2(0.0, roof_bottom - 14.0 + bob)
			_draw_hologram(holo_center, owner_building.hologram_icon, accent, amber, pulse)

	func _draw_hologram(center: Vector2, icon_kind: String, accent: Color, amber: Color, pulse: float) -> void:
		var glow := Color(accent.r, accent.g, accent.b, 0.22 * pulse)
		var fg := Color(accent.r, accent.g, accent.b, 0.92).lerp(Color.WHITE, 0.25)
		var hi := Color(amber.r, amber.g, amber.b, 0.92)
		# Hologram emitter cone & backdrop circle
		draw_colored_polygon(PackedVector2Array([
			Vector2(center.x - 3.0, center.y + 10.0),
			Vector2(center.x + 3.0, center.y + 10.0),
			Vector2(center.x + 10.0, center.y + 2.0),
			Vector2(center.x - 10.0, center.y + 2.0),
		]), glow)
		draw_circle(center, 9.0, glow)
		draw_arc(center, 9.0, 0.0, TAU, 24, Color(fg.r, fg.g, fg.b, 0.65), 1.0)

		match icon_kind:
			"dna":
				# Double-helix paleo DNA strand
				for i in range(-5, 6, 2):
					var wave := sin(float(i) * 0.7 + owner_building._anim_time * 4.0) * 3.5
					draw_line(center + Vector2(-wave, i), center + Vector2(wave, i), hi, 1.0)
					draw_rect(Rect2(center.x - wave - 1.0, center.y + i - 1.0, 2.0, 2.0), fg)
					draw_rect(Rect2(center.x + wave - 1.0, center.y + i - 1.0, 2.0, 2.0), fg)
			"med":
				# Glowing cryo-med cross
				draw_rect(Rect2(center.x - 2.0, center.y - 5.5, 4.0, 11.0), hi)
				draw_rect(Rect2(center.x - 5.5, center.y - 2.0, 11.0, 4.0), hi)
				draw_rect(Rect2(center.x - 1.0, center.y - 4.5, 2.0, 9.0), Color.WHITE)
				draw_rect(Rect2(center.x - 4.5, center.y - 1.0, 9.0, 2.0), Color.WHITE)
			"mart":
				# Catch-orb + crystal credit icon
				draw_circle(center, 5.0, fg)
				draw_rect(Rect2(center.x - 5.0, center.y - 0.5, 10.0, 1.5), Color(0.06, 0.10, 0.16))
				draw_circle(center, 2.0, hi)
			"arena":
				# Warden Trial crossed fangs / crest
				draw_line(center + Vector2(-5.0, -5.0), center + Vector2(5.0, 5.0), hi, 2.0)
				draw_line(center + Vector2(5.0, -5.0), center + Vector2(-5.0, 5.0), hi, 2.0)
				draw_circle(center, 2.5, fg)
			"wrench":
				# Specialist workshop gear/wrench
				draw_arc(center, 4.5, 0.0, TAU, 12, hi, 2.0)
				draw_circle(center, 1.8, fg)

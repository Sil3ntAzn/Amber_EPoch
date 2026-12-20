class_name AmbientTownCreature
extends StaticBody2D

## Non-combat Ambient Town / House Partner Creature (Octopath × Pokémon Scarlet & Violet).
## Adds cozy living-world charm around walkable town yards, porches, flowerboxes, and home living rooms.
## Behaviors:
##   - "nap":    curled up napping in a sunbeam with gentle breathing pulse
##   - "sniff":  curious little bob & head-tilt sniffing nearby flowerboxes/grass
##   - "perch":  legacy value automatically grounded to "sniff" so creatures NEVER spawn on building roofs
##   - "lounge": happy house partner lounging beside the living-room rug

signal creature_interacted(species_id: String, flavor_line: String)

@export var species_id: String = "trilobug"
@export var display_name: String = "Trilobug"
@export_enum("nap", "sniff", "perch", "lounge") var behavior: String = "nap"
@export var elevation_m: float = 0.0
@export var sprite_height_m: float = 0.88
@export var facing_flip_h: bool = false
@export var flavor_lines: PackedStringArray = PackedStringArray()
@export var pixel_font: Font

const STARTER_EVOLUTION_FAMILIES: Dictionary = {
	"kindlony": "fire_starter", "pyrodon": "fire_starter",
	"finnyx": "water_starter",  "tidalyx": "water_starter",
	"cycylo": "grass_starter",  "verdalo": "grass_starter",
}
const NON_STARTER_TRIASSIC_FALLBACKS: Array[String] = [
	"ankylith", "tricerock", "sapshell", "trilobug", "microrapt", "velorix",
]

var was_relocated_from_blocked_spawn: bool = false
var was_swapped_for_follower_uniqueness: bool = false
var original_spawn_position: Vector2 = Vector2.ZERO
var _has_recorded_origin: bool = false
var _line_idx: int = 0
var _banner_layer: CanvasLayer = null
var _sprite_2d: Sprite2D = null
var _shadow_2d: Node2D = null
var _base_scale_2d: Vector2 = Vector2.ONE
var _base_y_2d: float = -10.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 0
	if not is_in_group("ambient_town_creatures"):
		add_to_group("ambient_town_creatures")
	if not _has_recorded_origin:
		original_spawn_position = position
		_has_recorded_origin = true

	# Never allow rooftop / elevated spawns — ground cleanly onto walkable tiles!
	if elevation_m > 0.05 or behavior == "perch":
		elevation_m = 0.0
		if behavior == "perch":
			behavior = "sniff"
		was_relocated_from_blocked_spawn = true

	_ensure_ground_collider()
	var owner_zone := _find_owner_zone()
	enforce_follower_uniqueness(owner_zone)
	_ensure_2d_visual()

	if GameState != null and not GameState.party_changed.is_connected(_on_party_changed_uniqueness):
		GameState.party_changed.connect(_on_party_changed_uniqueness)

	if owner_zone != null and owner_zone.is_node_ready():
		validate_and_relocate_spawn(owner_zone)


func _exit_tree() -> void:
	if GameState != null and GameState.party_changed.is_connected(_on_party_changed_uniqueness):
		GameState.party_changed.disconnect(_on_party_changed_uniqueness)


func _on_party_changed_uniqueness() -> void:
	if enforce_follower_uniqueness(_find_owner_zone()):
		_refresh_2d_visual_texture()


static func get_active_follower_species(zone: OverworldZone2D = null) -> String:
	if is_instance_valid(zone) and is_instance_valid(zone.follower):
		var fsp := str(zone.follower.species_id).strip_edges().to_lower()
		if not fsp.is_empty():
			return fsp
	if GameState != null and not GameState.party.is_empty():
		for m in GameState.party:
			if m is Dictionary and not bool(m.get("is_egg", false)) and int(m.get("hp", 0)) > 0:
				var msp := str(m.get("species_id", "")).strip_edges().to_lower()
				if not msp.is_empty():
					return msp
		for m in GameState.party:
			if m is Dictionary and not bool(m.get("is_egg", false)):
				var msp := str(m.get("species_id", "")).strip_edges().to_lower()
				if not msp.is_empty():
					return msp
	return ""


static func _conflicts_with_follower(candidate_id: String, follower_id: String) -> bool:
	var c := candidate_id.strip_edges().to_lower()
	var f := follower_id.strip_edges().to_lower()
	if c.is_empty() or f.is_empty():
		return false
	if c == f:
		return true
	if STARTER_EVOLUTION_FAMILIES.has(c) and STARTER_EVOLUTION_FAMILIES.has(f):
		return STARTER_EVOLUTION_FAMILIES[c] == STARTER_EVOLUTION_FAMILIES[f]
	return false


static func resolve_non_duplicate_species(requested_id: String, zone: OverworldZone2D = null) -> String:
	## Safeguard preventing ambient/roaming town creatures from duplicating the player's active
	## OverworldFollowerDinosaur (especially starter families: Kindlony/Finnyx/Cycylo).
	var req := requested_id.strip_edges().to_lower()
	var active_fol := get_active_follower_species(zone)
	if not _conflicts_with_follower(req, active_fol):
		return req
	for fb in NON_STARTER_TRIASSIC_FALLBACKS:
		if not _conflicts_with_follower(fb, active_fol):
			return fb
	return "ankylith"


func enforce_follower_uniqueness(zone: OverworldZone2D = null) -> bool:
	var resolved := resolve_non_duplicate_species(species_id, zone)
	if resolved != species_id.strip_edges().to_lower():
		species_id = resolved
		if display_name.to_lower().contains("kindlony") or display_name.to_lower().contains("finnyx") or display_name.to_lower().contains("cycylo") or display_name.to_lower().contains("hatchling"):
			display_name = resolved.capitalize()
		was_swapped_for_follower_uniqueness = true
		return true
	return false


func _refresh_2d_visual_texture() -> void:
	if not is_instance_valid(_sprite_2d):
		return
	var tex := BW2SpriteAtlas.get_species_texture(species_id)
	if tex == null:
		return
	_sprite_2d.texture = tex
	var target_h: float = clampf(sprite_height_m * 28.0, 18.0, 32.0)
	var sc: float = clampf(target_h / maxf(1.0, tex.get_size().y), 0.14, 1.0)
	_base_scale_2d = Vector2(sc, sc)
	_sprite_2d.scale = _base_scale_2d
	_base_y_2d = -target_h * 0.44
	_sprite_2d.position = Vector2(0.0, _base_y_2d)


func _ensure_2d_visual() -> void:
	if is_instance_valid(_sprite_2d):
		return
	var tex := BW2SpriteAtlas.get_species_texture(species_id)
	if tex == null:
		return
	_shadow_2d = _AmbientDinoShadow2D.new()
	_shadow_2d.name = "ContactShadow2D"
	_shadow_2d.z_index = -1
	add_child(_shadow_2d)

	_sprite_2d = Sprite2D.new()
	_sprite_2d.name = "DinoSprite2D"
	_sprite_2d.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite_2d.texture = tex
	var target_h: float = clampf(sprite_height_m * 28.0, 18.0, 32.0)
	var sc: float = clampf(target_h / maxf(1.0, tex.get_size().y), 0.14, 1.0)
	_base_scale_2d = Vector2(sc, sc)
	_sprite_2d.scale = _base_scale_2d
	_base_y_2d = -target_h * 0.44
	_sprite_2d.position = Vector2(0.0, _base_y_2d)
	_sprite_2d.flip_h = facing_flip_h
	add_child(_sprite_2d)


class _AmbientDinoShadow2D extends Node2D:
	func _draw() -> void:
		var pts := PackedVector2Array()
		for i in range(14):
			var a := float(i) * TAU / 14.0
			pts.append(Vector2(cos(a) * 9.0, 2.5 + sin(a) * 3.2))
		draw_colored_polygon(pts, Color(0.02, 0.03, 0.06, 0.36))


func _ensure_ground_collider() -> void:
	collision_layer = 2
	collision_mask = 0
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var sh := RectangleShape2D.new()
		sh.size = Vector2(12.0, 10.0)
		col.shape = sh
		add_child(col)


func _find_owner_zone() -> OverworldZone2D:
	var cur := get_parent()
	while cur != null:
		if cur is OverworldZone2D:
			return cur as OverworldZone2D
		cur = cur.get_parent()
	return null


func validate_and_relocate_spawn(zone: OverworldZone2D = null) -> bool:
	## Ensures this ambient creature NEVER initializes on a building roof, inside a building footprint,
	## or overlapping a solid obstacle/non-walkable tile; relocates to the nearest valid walkable ground tile.
	if not _has_recorded_origin:
		original_spawn_position = position
		_has_recorded_origin = true
	var relocated := false
	if elevation_m > 0.05 or behavior == "perch":
		elevation_m = 0.0
		if behavior == "perch":
			behavior = "sniff"
		relocated = true
	_ensure_ground_collider()

	var z: OverworldZone2D = zone if is_instance_valid(zone) else _find_owner_zone()
	if z != null and z.is_point_blocked_for_creature_spawn(position, self):
		var safe_pos := z.find_nearest_walkable_ground_pos(position, self)
		if safe_pos.distance_squared_to(position) > 0.25:
			position = safe_pos
			relocated = true
	if relocated:
		was_relocated_from_blocked_spawn = true
	return relocated


func get_next_flavor_line() -> String:
	if not flavor_lines.is_empty():
		var ln := flavor_lines[_line_idx % flavor_lines.size()]
		_line_idx += 1
		return ln
	match behavior:
		"nap":
			return "A cozy %s is snoozing in the warm sunbeam... Its breathing rises and falls peacefully!" % display_name
		"sniff":
			return "A curious %s pokes its snout into the window flowerbox, sneezing out a tiny puff of golden pollen!" % display_name
		"lounge":
			return "Your family's friendly %s curls up warmly beside the living-room rug and lets out a happy chirrup!" % display_name
		_:
			return "A bright %s chirps cheerfully from its sunny perch!" % display_name


func interact(_player: OverworldPlayer = null) -> Dictionary:
	var line := get_next_flavor_line()
	if AudioManager != null:
		AudioManager.play_cry(species_id, 1.04)
	_show_flavor_toast(display_name.to_upper(), line)
	creature_interacted.emit(species_id, line)
	return { "ok": true, "species_id": species_id, "line": line }


func _show_flavor_toast(title_txt: String, body_txt: String) -> void:
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	if is_instance_valid(_banner_layer):
		_banner_layer.queue_free()
	_banner_layer = CanvasLayer.new()
	_banner_layer.name = "AmbientCreatureToastLayer"
	_banner_layer.layer = 78
	add_child(_banner_layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(16.0, 174.0)
	panel.size = Vector2(352.0, 54.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.075, 0.086, 0.118, 0.96)
	sb.border_color = Color("#C89B4B")
	sb.anti_aliasing = false
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	_banner_layer.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	panel.add_child(vb)

	var title_f: Font = ZoneBannerRibbon.get_title_font()
	var body_f: Font = ZoneBannerRibbon.get_subtitle_font()

	var t_lbl := Label.new()
	t_lbl.text = title_txt
	t_lbl.add_theme_font_override("font", title_f)
	t_lbl.add_theme_font_size_override("font_size", 10)
	t_lbl.add_theme_color_override("font_color", Color("#FFB84D"))
	vb.add_child(t_lbl)

	var b_lbl := Label.new()
	b_lbl.text = body_txt
	b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b_lbl.add_theme_font_override("font", body_f)
	b_lbl.add_theme_font_size_override("font_size", 10)
	b_lbl.add_theme_color_override("font_color", Color("#F5EFE6"))
	vb.add_child(b_lbl)

	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(panel, "modulate:a", 0.0, 0.25)
	tw.tween_callback(func() -> void:
		if is_instance_valid(_banner_layer):
			_banner_layer.queue_free()
	)

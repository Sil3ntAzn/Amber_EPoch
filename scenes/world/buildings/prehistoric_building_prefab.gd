class_name PrehistoricBuildingPrefab
extends OverworldBuilding

## Reusable Modular Prehistoric Building Prefab Base (res://scenes/world/buildings/prehistoric_building_prefab.gd).
## Extends OverworldBuilding (StaticBody2D) so every modular prefab automatically integrates with
## OverworldZone2D, YSortEntities (y_sort_enabled = true, z_index = 0), BootValidator,
## roof occlusion fade, automatic Area2D door warps, and GameState exterior return bookmarks.
##
## Visual Standards:
##  - Strict TEXTURE_FILTER_NEAREST pixel-art rendering.
##  - Bottom-aligned origin (y = 0 at doorway threshold) for clean Y-sorting so characters walk
##    naturally behind roofs (y < -footprint_size.y) and in front of doors (y > 0).
##  - Subtle grounded elliptical contact shadow drawn at z_index = -1 under the building base.
##  - Optional carved-basalt & aged-bronze exterior nameplate plaque on the building facade.

const PREFAB_ART_CATALOG: Dictionary = {
	# Core Buildings
	"player_house":           "res://assets/buildings/bw2_player_house.png",
	"rival_house":            "res://assets/buildings/bw2_player_house.png",
	"ginkgo_lab":             "res://assets/buildings/bw2_paleo_lab.png",
	"med_bay":                "res://assets/buildings/bw2_pokecenter.png",
	"mart":                   "res://assets/buildings/modular/mart.png",
	"medbay_mart_combo":      "res://assets/buildings/modular/medbay_mart_combo.png",
	"cottage_small":          "res://assets/buildings/bw2_town_house.png",
	"route_campfire_cabin":   "res://assets/buildings/modular/route_campfire_cabin.png",
	# Biome Residential Variants
	"stilt_house":            "res://assets/buildings/modular/stilt_house.png",
	"thermal_longhouse":      "res://assets/buildings/modular/thermal_longhouse.png",
	"canopy_treehouse":       "res://assets/buildings/modular/canopy_treehouse.png",
	"citadel_house":          "res://assets/buildings/modular/citadel_house.png",
	# Signature Facilities
	"apricorn_smithy":        "res://assets/buildings/modular/apricorn_smithy.png",
	"excavation_guildhouse":  "res://assets/buildings/modular/excavation_guildhouse.png",
	"battle_dojo":            "res://assets/buildings/modular/battle_dojo.png",
	"maritime_museum":        "res://assets/buildings/modular/maritime_museum.png",
	"fuse_crucible_lab":      "res://assets/buildings/modular/fuse_crucible_lab.png",
	"battle_tower":           "res://assets/buildings/modular/battle_tower.png",
	"tournament_tent":        "res://assets/buildings/modular/tournament_tent.png",
	"supply_tent":            "res://assets/buildings/modular/supply_tent.png",
	"ferry_dock":             "res://assets/buildings/modular/ferry_dock.png",
	# Biome Trial Arenas & League Summit
	"arena_basalt":           "res://assets/buildings/bw2_caldera_gym.png",
	"arena_storm_glass":      "res://assets/buildings/modular/arena_storm_glass.png",
	"arena_caldera":          "res://assets/buildings/bw2_caldera_gym.png",
	"arena_mire":             "res://assets/buildings/modular/arena_mire.png",
	"arena_reef":             "res://assets/buildings/modular/arena_reef.png",
	"arena_glacier":          "res://assets/buildings/modular/arena_glacier.png",
	"arena_canopy":           "res://assets/buildings/modular/arena_canopy.png",
	"arena_apex":             "res://assets/buildings/modular/arena_apex.png",
	"geyserwind_hall":        "res://assets/buildings/modular/geyserwind_hall.png",
	# Metropolis Skyscrapers & Villain HQ Mega-Tower
	"syndicate_hq_tower":     "res://assets/buildings/modular/battle_tower.png",
	"skyscraper_amber":       "res://assets/buildings/modular/citadel_house.png",
	"skyscraper_slate":       "res://assets/buildings/modular/citadel_house.png",
	"skyscraper_glass":       "res://assets/buildings/modular/fuse_crucible_lab.png",
	"arcade_tower":           "res://assets/buildings/modular/battle_dojo.png",
}

@export_group("Modular Prehistoric Prefab")
@export var prefab_kind: String = "cottage_small"
@export var prefab_sprite_path: String = ""
@export var show_contact_shadow: bool = true
@export var shadow_scale: Vector2 = Vector2(1.06, 0.34)
@export var show_bronze_plaque: bool = false
@export var plaque_short_label: String = ""

var _contact_shadow: _GroundContactShadow = null
var _bronze_plaque: _BronzeFacadePlaque = null


func _ready() -> void:
	z_index = 0
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_preload_prefab_texture()
	super._ready()
	_ensure_contact_shadow_and_plaque()


func _preload_prefab_texture() -> void:
	if full_building_texture != null:
		return
	var p := prefab_sprite_path.strip_edges()
	if p.is_empty():
		var k := prefab_kind.strip_edges().to_lower()
		p = str(PREFAB_ART_CATALOG.get(k, ""))
	if not p.is_empty() and ResourceLoader.exists(p):
		var tex := ResourceLoader.load(p) as Texture2D
		if tex != null:
			full_building_texture = tex


func _ensure_contact_shadow_and_plaque() -> void:
	if show_contact_shadow:
		var existing_sh := get_node_or_null("GroundContactShadow")
		if existing_sh is _GroundContactShadow:
			_contact_shadow = existing_sh as _GroundContactShadow
		else:
			_contact_shadow = _GroundContactShadow.new()
			_contact_shadow.name = "GroundContactShadow"
			add_child(_contact_shadow)
		_contact_shadow.owner_prefab = self
		_contact_shadow.z_index = -1
		_contact_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_contact_shadow.queue_redraw()

	if show_bronze_plaque:
		var existing_pq := get_node_or_null("BronzeFacadePlaque")
		if existing_pq is _BronzeFacadePlaque:
			_bronze_plaque = existing_pq as _BronzeFacadePlaque
		else:
			_bronze_plaque = _BronzeFacadePlaque.new()
			_bronze_plaque.name = "BronzeFacadePlaque"
			add_child(_bronze_plaque)
		_bronze_plaque.owner_prefab = self
		_bronze_plaque.z_index = 8
		_bronze_plaque.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_bronze_plaque.queue_redraw()


func get_plaque_text() -> String:
	var s := plaque_short_label.strip_edges()
	var raw := s if not s.is_empty() else building_title.strip_edges()
	if GameState != null:
		raw = GameState.format_story_text(raw)
	return raw.to_upper()


class _GroundContactShadow extends Node2D:
	var owner_prefab: PrehistoricBuildingPrefab = null

	func _draw() -> void:
		if owner_prefab == null:
			return
		var rx := owner_prefab.footprint_size.x * 0.56 * owner_prefab.shadow_scale.x
		var ry := maxf(8.0, owner_prefab.footprint_size.y * 0.42 * owner_prefab.shadow_scale.y)
		var cy := -owner_prefab.footprint_size.y * 0.14 + 3.0
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		for i in range(20):
			var ang := float(i) * (TAU / 20.0)
			outer.append(Vector2(cos(ang) * rx, cy + sin(ang) * ry))
			inner.append(Vector2(cos(ang) * rx * 0.82, cy + sin(ang) * ry * 0.78))
		draw_colored_polygon(outer, Color(0.03, 0.04, 0.07, 0.24))
		draw_colored_polygon(inner, Color(0.02, 0.03, 0.06, 0.22))


class _BronzeFacadePlaque extends Node2D:
	var owner_prefab: PrehistoricBuildingPrefab = null
	var _font: Font = null

	func _ready() -> void:
		var base_f := HD2DMenuIcons.get_display_font()
		if base_f != null:
			var fv := FontVariation.new()
			fv.base_font = base_f
			fv.variation_embolden = 0.0
			fv.spacing_space = 2
			_font = fv
		else:
			_font = ThemeDB.fallback_font

	func _draw() -> void:
		if owner_prefab == null or _font == null:
			return
		var txt := owner_prefab.get_plaque_text()
		if txt.is_empty():
			return
		var fsz: int = 8
		var tsz := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz)
		var pw := ceilf(tsz.x) + 10.0
		var ph := 12.0
		var py := roundf(-(owner_prefab.facade_height + owner_prefab.roof_height) - 12.0)
		if owner_prefab._resolved_full_texture != null:
			var tex_h := owner_prefab._resolved_full_texture.get_size().y * owner_prefab._resolved_sprite_scale
			py = roundf(owner_prefab._resolved_bottom_y - tex_h - 13.0)
		var px := roundf(-pw * 0.5)
		var rect := Rect2(px, py, pw, ph)
		# Carved-basalt (#1A1B20), aged-bronze (#8C6239), amber rivets (#F4A236)
		draw_rect(Rect2(px + 1.0, py + 1.0, pw, ph), Color(0.02, 0.02, 0.04, 0.72))
		draw_rect(rect, Color(0.102, 0.106, 0.125, 0.94))
		draw_rect(rect, Color("#8C6239"), false, 1.0)
		draw_line(Vector2(px + 1.0, py + 1.0), Vector2(px + pw - 1.0, py + 1.0), Color(0.96, 0.64, 0.21, 0.45), 1.0)
		for rp in [Vector2(px + 1.0, py + 1.0), Vector2(px + pw - 2.0, py + 1.0), Vector2(px + 1.0, py + ph - 2.0), Vector2(px + pw - 2.0, py + ph - 2.0)]:
			draw_rect(Rect2(rp, Vector2(1.0, 1.0)), Color("#F4A236"))
		draw_string(_font, Vector2(px + 5.0, py + 9.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color("#F6E9CE"))

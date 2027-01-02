class_name WorldMapPopup
extends CanvasLayer

## Carved-Basalt & Amber-Gold Expedition Kindle Map & Pterosaur Taxi Fast-Travel UI.
## Renders the illustrated Mesozoic Basin island map (and post-game Fusion Archipelago),
## glowing hexagonal hubs, amber route networks, animated corner-bracket selection reticle
## with floating zone tag, bottom-left expedition legend, era filter tabs, icon-backed
## facility pills, Warden Trial status cards, and Pterosaur Taxi Med-Bay fast-travel.

signal zone_selected(zone_id: String)
signal era_filter_changed(era_name: String)
signal region_changed(region_id: String)
signal fast_travel_initiated(zone_id: String, scene_path: String, spawn_id: String)
signal roamer_radar_toggled(enabled: bool)
signal roamer_filter_changed(mode: String, pinned_species_id: String)
signal roamer_marker_selected(species_id: String, route_id: String)
signal closed

const ERA_FILTERS: Array[String] = ["ALL", "TRIASSIC", "JURASSIC", "CRETACEOUS"]
const REGION_IDS: Array[String] = ["mesozoic_basin", "fusion_region"]
const IslandTrips := preload("res://scripts/expedition/journey.gd")
const DEFAULT_BASIN_MAP_PATH: String = "res://assets/ui/mesozoic_basin_map_bg.png"
const DEFAULT_FUSION_MAP_PATH: String = "res://assets/ui/fusion_archipelago_map_bg.png"

const ZONE_SUPERBOSS_LABELS: Dictionary = {
	"ochrebasin": "CHAMPION STEVEN STONE",
	"ashcradle": "WORLD MONARCH ASH",
	"amberlink_hub": "WIELDER VOLO (MUSEUM)",
	"tideglass_cove": "CHAMPION CYNTHIA (VILLA) & ALDER",
	"cycad_spire": "NATURAL HARMONIA N",
	"drakeperch": "CHAMPION BLUE",
	"drakeperch_summit": "DRAGON MASTER LANCE",
	"geyserwind_hall": "PKMN TRAINER RED",
}

const ZONE_SUPERBOSS_KEYS: Dictionary = {
	"ochrebasin": "steven",
	"ashcradle": "ash",
	"amberlink_hub": "volo",
	"tideglass_cove": "cynthia",
	"cycad_spire": "n",
	"drakeperch": "blue",
	"drakeperch_summit": "lance",
	"geyserwind_hall": "red",
}

const ERA_COLORS: Dictionary = {
	"Triassic":   Color("#E87434"),
	"Jurassic":   Color("#42C46C"),
	"Cretaceous": Color("#48B8E0"),
	"Endgame":    Color("#F2C24C"),
	"Post-Game":  Color("#B274EC"),
}

const TRIAL_NUMBERS: Dictionary = {
	"trial_01_taro": 1,
	"trial_02_mirei": 2,
	"trial_02_moss": 2,
	"trial_03_garrick": 3,
	"trial_04_soren": 4,
	"trial_04_volt": 4,
	"trial_05_yara": 5,
	"trial_06_cael": 6,
	"trial_07_orin": 7,
	"trial_07_kane": 7,
	"trial_08_draka": 8,
}

const TRIAL_ROMAN: Dictionary = {
	1: "I", 2: "II", 3: "III", 4: "IV", 5: "V", 6: "VI", 7: "VII", 8: "VIII",
}

const NODE_KIND_META: Dictionary = {
	"starter_town":  { "label": "STARTER TOWN", "color": Color("#6AD884") },
	"trial_town":    { "label": "TRIAL TOWN",   "color": Color("#F4A236") },
	"major_city":    { "label": "MAJOR CITY",   "color": Color("#FFE07A") },
	"endgame_hub":   { "label": "LEAGUE HUB",   "color": Color("#F07848") },
	"league_finale": { "label": "LEAGUE HUB",   "color": Color("#FF5E48") },
	"rest_house":    { "label": "REST HOUSE",   "color": Color("#7AE092") },
}

const COL_BASALT_DEEP: Color = Color("#111216")
const COL_BASALT_CARD: Color = Color("#1A1B20")
const COL_BASALT_RAISED: Color = Color("#22242B")
const COL_BRONZE_DIM: Color = Color("#6B4B2B")
const COL_BRONZE_MID: Color = Color("#8C6239")
const COL_BRONZE_LIGHT: Color = Color("#B8894F")
const COL_AMBER_GOLD: Color = Color("#F4A236")
const COL_AMBER_BRIGHT: Color = Color("#FFE28A")
const COL_IVORY: Color = Color("#F2EAD3")
const COL_SAND_MUTED: Color = Color("#C4B08A")

const WARDEN_PORTRAIT_PATHS: Dictionary = {
	"trial_01_taro": "res://assets/characters/bw2/portraits/taro_portrait.png",
	"taro": "res://assets/characters/bw2/portraits/taro_portrait.png",
	"korr": "res://assets/characters/bw2/portraits/korr_portrait.png",
	"sera": "res://assets/characters/bw2/portraits/sera_portrait.png",
	"vespera": "res://assets/characters/bw2/portraits/vespera_portrait.png",
	"aurelius": "res://assets/characters/bw2/portraits/aurelius_portrait.png",
	"vex": "res://assets/characters/bw2/portraits/vex_portrait.png",
}

@export var map_backdrop_texture: Texture2D
@export var fusion_backdrop_texture: Texture2D
@export var perform_scene_change: bool = true
@export var pixel_font: Font

var _active_region_id: String = "mesozoic_basin"
var _selected_zone_id: String = "basalt_haven"
var _selected_rest_id: String = ""
var _era_filter_idx: int = 0
var _confirm_open: bool = false
var _is_warping: bool = false
var _roamer_radar_enabled: bool = true
var _roamer_filter_mode: String = "ALL" # "ALL" or "TRACKED"
var _selected_roamer_id: String = ""
var _selected_roamer_route_id: String = ""
var _roamer_beacon_cache: Dictionary = {}

var _title_font: Font = null
var _body_font: Font = null
var _icon_cache: Dictionary = {}
var _portrait_cache: Dictionary = {}
var _biome_thumb_cache: Dictionary = {}

var _region_btns: Dictionary = {}
var _era_btns: Array[Button] = []
var _progress_pill: PanelContainer = null
var _progress_lbl: Label = null
var _radar_toggle_btn: Button = null
var _radar_filter_btn: Button = null
var _map_stage_ref: Control = null
var _roamer_tooltip_card: PanelContainer = null
var _roamer_tt_single_box: HBoxContainer = null
var _roamer_tt_multi_box: VBoxContainer = null
var _roamer_tt_portrait: TextureRect = null
var _roamer_tt_name_lbl: Label = null
var _roamer_tt_status_pill: PanelContainer = null
var _roamer_tt_status_lbl: Label = null
var _roamer_tt_hp_lbl: Label = null
var _roamer_tt_hp_fill: ColorRect = null
var _roamer_tt_route_lbl: Label = null
var _map_bg_rect: TextureRect = null
var _atlas_canvas: _HoloAtlasCanvas = null
var _legend_panel: PanelContainer = null
var _zone_name_lbl: Label = null
var _zone_subtitle_lbl: Label = null
var _era_pill: PanelContainer = null
var _era_pill_icon: TextureRect = null
var _era_pill_lbl: Label = null
var _tier_pill: PanelContainer = null
var _tier_pill_lbl: Label = null
var _biome_preview_frame: PanelContainer = null
var _biome_preview_rect: TextureRect = null
var _desc_lbl: Label = null
var _facilities_hdr: Label = null
var _facilities_row: VBoxContainer = null
var _routes_pill: PanelContainer = null
var _routes_lbl: Label = null
var _trial_card: PanelContainer = null
var _trial_portrait_frame: PanelContainer = null
var _trial_portrait_rect: TextureRect = null
var _trial_lbl: Label = null
var _trial_status_icon: TextureRect = null
var _trial_status_lbl: Label = null
var _trial_spec_lbl: Label = null
var _trial_badge_lbl: Label = null
var _trial_badge_panel: PanelContainer = null
var _outbreak_card: PanelContainer = null
var _outbreak_lbl: Label = null
var _objective_card: PanelContainer = null
var _objective_lbl: Label = null
var _warp_btn: Button = null
var _warp_btn_icon: TextureRect = null
var _warp_btn_lbl: Label = null
var _close_btn: Button = null
var _ptero_status_pill: PanelContainer = null
var _ptero_status_icon: TextureRect = null
var _ptero_status_lbl: Label = null

var _confirm_panel: PanelContainer = null
var _confirm_title_lbl: Label = null
var _confirm_yes_btn: Button = null
var _confirm_no_btn: Button = null
var _warp_flash_rect: ColorRect = null


func _init(font: Font = null) -> void:
	pixel_font = font
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	MesozoicUIStyle.push_modal_overlay(self)
	EpochMedalManager.dismiss_active_toast()
	if HUDToastManager != null:
		HUDToastManager.dismiss_all()
	if pixel_font != null:
		_title_font = pixel_font
		_body_font = pixel_font
	else:
		var base_f := HD2DMenuIcons.get_display_font()
		if base_f != null:
			var tf := FontVariation.new()
			tf.base_font = base_f
			tf.variation_embolden = 0.0
			tf.spacing_glyph = 0
			tf.spacing_space = 2
			_title_font = tf

			var bf := FontVariation.new()
			bf.base_font = base_f
			bf.variation_embolden = 0.0
			bf.spacing_glyph = 0
			bf.spacing_space = 2
			_body_font = bf
		else:
			_title_font = MesozoicUIStyle.get_title_font()
			_body_font = MesozoicUIStyle.get_pixel_font()
	if map_backdrop_texture == null and ResourceLoader.exists(DEFAULT_BASIN_MAP_PATH):
		map_backdrop_texture = ResourceLoader.load(DEFAULT_BASIN_MAP_PATH) as Texture2D
	if fusion_backdrop_texture == null and ResourceLoader.exists(DEFAULT_FUSION_MAP_PATH):
		fusion_backdrop_texture = ResourceLoader.load(DEFAULT_FUSION_MAP_PATH) as Texture2D

	var cur_node := GameState.get_world_map_node(GameState.current_zone_id)
	var candidate_id := str(cur_node.get("zone_id", "basalt_haven")) if not cur_node.is_empty() else "basalt_haven"
	if not GameState.is_zone_visited(candidate_id):
		candidate_id = "basalt_haven"
	_selected_zone_id = candidate_id
	_active_region_id = GameState.get_zone_region_id(_selected_zone_id)
	if _active_region_id == "fusion_region" and not GameState.is_fusion_region_unlocked():
		_active_region_id = "mesozoic_basin"
		_selected_zone_id = "basalt_haven"
	_build_ui()
	_refresh_map_backdrop()
	if RoamingLegendaryManager != null and RoamingLegendaryManager.has_signal("roamers_updated"):
		if not RoamingLegendaryManager.roamers_updated.is_connected(_on_roamers_updated):
			RoamingLegendaryManager.roamers_updated.connect(_on_roamers_updated)
	_refresh_region_pills()
	_refresh_progress_pill()
	_refresh_roamer_radar_ui()
	_refresh_sidebar()
	_refresh_era_pills()
	if is_instance_valid(_warp_btn) and not _warp_btn.disabled:
		_warp_btn.grab_focus()
	elif is_instance_valid(_close_btn):
		_close_btn.grab_focus()


func _exit_tree() -> void:
	if RoamingLegendaryManager != null and RoamingLegendaryManager.has_signal("roamers_updated"):
		if RoamingLegendaryManager.roamers_updated.is_connected(_on_roamers_updated):
			RoamingLegendaryManager.roamers_updated.disconnect(_on_roamers_updated)


func _on_roamers_updated() -> void:
	if not _selected_roamer_id.is_empty():
		var still_active := false
		for r in get_active_radar_roamers():
			if str(r.get("species_id", "")) == _selected_roamer_id:
				still_active = true
				_selected_roamer_route_id = str(r.get("current_route_id", ""))
				break
		if not still_active:
			_selected_roamer_id = ""
			_selected_roamer_route_id = ""
	_refresh_roamer_radar_ui()
	if is_instance_valid(_atlas_canvas):
		_atlas_canvas.queue_redraw()


func is_roamer_radar_enabled() -> bool:
	return _roamer_radar_enabled


func get_roamer_filter_mode() -> String:
	return _roamer_filter_mode


func get_selected_roamer_id() -> String:
	return _selected_roamer_id


func get_selected_roamer_route_id() -> String:
	return _selected_roamer_route_id


func get_active_radar_roamers() -> Array[Dictionary]:
	if not _roamer_radar_enabled or _active_region_id != "mesozoic_basin" or RoamingLegendaryManager == null:
		return []
	var all_active := RoamingLegendaryManager.get_active_roamers()
	if _roamer_filter_mode == "TRACKED":
		var pinned := RoamingLegendaryManager.get_pinned_roamer()
		if pinned.is_empty():
			return []
		var filtered: Array[Dictionary] = []
		for r in all_active:
			if str(r.get("species_id", "")) == pinned:
				filtered.append(r)
				break
		return filtered
	return all_active


func set_roamer_radar_enabled(enabled: bool, play_sfx: bool = false) -> void:
	_roamer_radar_enabled = enabled
	if not _roamer_radar_enabled:
		_selected_roamer_id = ""
		_selected_roamer_route_id = ""
	if play_sfx:
		if AudioManager != null:
			AudioManager.play_sfx("ui_tab_switch", 0.0, 0.0, "SFX_UI")
		else:
			BattleSFX.play_cue("confirm", self)
	_refresh_roamer_radar_ui()
	if is_instance_valid(_atlas_canvas):
		_atlas_canvas.queue_redraw()
	roamer_radar_toggled.emit(_roamer_radar_enabled)


func toggle_roamer_radar() -> bool:
	set_roamer_radar_enabled(not _roamer_radar_enabled, true)
	return _roamer_radar_enabled


func pin_roamer(species_id: String, switch_to_tracked: bool = false, play_sfx: bool = true) -> String:
	if RoamingLegendaryManager == null:
		return ""
	var pinned := RoamingLegendaryManager.set_pinned_roamer(species_id)
	if not pinned.is_empty():
		var pin_st := RoamingLegendaryManager.get_roamer_state(pinned)
		_selected_roamer_id = pinned
		_selected_roamer_route_id = str(pin_st.get("current_route_id", ""))
	if switch_to_tracked and not pinned.is_empty():
		_roamer_filter_mode = "TRACKED"
	if play_sfx:
		if AudioManager != null:
			AudioManager.play_sfx("sfx_pokenav_radar", 0.02, -3.0)
		else:
			BattleSFX.play_cue("confirm", self)
	_refresh_roamer_radar_ui()
	if is_instance_valid(_atlas_canvas):
		_atlas_canvas.queue_redraw()
	roamer_filter_changed.emit(_roamer_filter_mode, pinned)
	return pinned


func set_roamer_filter_mode(mode: String, play_sfx: bool = false) -> String:
	var m := mode.strip_edges().to_upper()
	if m != "ALL" and m != "TRACKED":
		m = "ALL"
	_roamer_filter_mode = m
	if _roamer_filter_mode == "TRACKED" and RoamingLegendaryManager != null:
		if RoamingLegendaryManager.get_pinned_roamer().is_empty():
			var fallback_sp := _selected_roamer_id
			if fallback_sp.is_empty():
				var act := RoamingLegendaryManager.get_active_roamers()
				if not act.is_empty():
					fallback_sp = str(act[0].get("species_id", ""))
			if not fallback_sp.is_empty():
				RoamingLegendaryManager.set_pinned_roamer(fallback_sp)
		var cur_pin := RoamingLegendaryManager.get_pinned_roamer()
		if not cur_pin.is_empty():
			var pin_st := RoamingLegendaryManager.get_roamer_state(cur_pin)
			_selected_roamer_id = cur_pin
			_selected_roamer_route_id = str(pin_st.get("current_route_id", ""))
	if play_sfx:
		if AudioManager != null:
			AudioManager.play_sfx("ui_tab_switch", 0.0, 0.0, "SFX_UI")
		else:
			BattleSFX.play_cue("confirm", self)
	_refresh_roamer_radar_ui()
	if is_instance_valid(_atlas_canvas):
		_atlas_canvas.queue_redraw()
	roamer_filter_changed.emit(_roamer_filter_mode, RoamingLegendaryManager.get_pinned_roamer() if RoamingLegendaryManager != null else "")
	return _roamer_filter_mode


func toggle_roamer_filter_mode() -> String:
	return set_roamer_filter_mode("TRACKED" if _roamer_filter_mode == "ALL" else "ALL", true)


func select_roamer_route(route_id: String, play_sfx: bool = true) -> void:
	var rid := route_id.strip_edges().to_lower()
	if rid.is_empty():
		_selected_roamer_id = ""
		_selected_roamer_route_id = ""
		_refresh_roamer_radar_ui()
		if is_instance_valid(_atlas_canvas):
			_atlas_canvas.queue_redraw()
		return
	var matched: Array[Dictionary] = []
	for r in get_active_radar_roamers():
		if str(r.get("current_route_id", "")).strip_edges().to_lower() == rid:
			matched.append(r)
	if matched.is_empty():
		return
	var lead_sp := str(matched[0].get("species_id", ""))
	var changed := (_selected_roamer_route_id != rid or _selected_roamer_id != lead_sp)
	_selected_roamer_route_id = rid
	_selected_roamer_id = lead_sp
	if play_sfx and changed:
		if AudioManager != null:
			AudioManager.play_sfx("sfx_pokenav_radar", 0.02, -3.5)
		else:
			BattleSFX.play_cue("confirm", self)
	_refresh_roamer_radar_ui()
	if is_instance_valid(_atlas_canvas):
		_atlas_canvas.queue_redraw()
	if changed:
		roamer_marker_selected.emit(lead_sp, rid)


func select_roamer_marker(species_id: String, play_sfx: bool = true) -> void:
	var sp := species_id.strip_edges().to_lower()
	if sp.is_empty():
		select_roamer_route("", false)
		return
	var found: Dictionary = {}
	for r in get_active_radar_roamers():
		if str(r.get("species_id", "")) == sp:
			found = r
			break
	if found.is_empty():
		return
	var rid := str(found.get("current_route_id", "")).strip_edges().to_lower()
	var changed := (_selected_roamer_id != sp or _selected_roamer_route_id != rid)
	_selected_roamer_id = sp
	_selected_roamer_route_id = rid
	if play_sfx and changed:
		if AudioManager != null:
			AudioManager.play_sfx("sfx_pokenav_radar", 0.02, -3.5)
		else:
			BattleSFX.play_cue("confirm", self)
	_refresh_roamer_radar_ui()
	if is_instance_valid(_atlas_canvas):
		_atlas_canvas.queue_redraw()
	if changed:
		roamer_marker_selected.emit(sp, rid)


func get_active_region_id() -> String:
	return _active_region_id


func get_visible_region_nodes() -> Array[Dictionary]:
	var reg_zones := ZoneRegistry.get_zones_for_region(_active_region_id)
	if not reg_zones.is_empty():
		return reg_zones
	return GameState.get_world_map_nodes_for_region(_active_region_id)


func get_visible_rest_houses() -> Array[Dictionary]:
	return GameState.get_world_map_rest_houses_for_region(_active_region_id)


func get_selected_rest_id() -> String:
	return _selected_rest_id


func set_active_region(region_id: String, play_sfx: bool = true) -> bool:
	if _confirm_open or _is_warping:
		return false
	var clean_reg := region_id.strip_edges().to_lower()
	if not REGION_IDS.has(clean_reg):
		return false
	if clean_reg == "fusion_region" and not GameState.is_fusion_region_unlocked():
		if play_sfx:
			BattleSFX.play_cue("cancel", self)
		return false
	if clean_reg == _active_region_id:
		return true

	_active_region_id = clean_reg
	if _active_region_id == "fusion_region":
		_era_filter_idx = 0
	var reg_nodes := get_visible_region_nodes()
	if _selected_zone_id.is_empty() or GameState.get_zone_region_id(_selected_zone_id) != _active_region_id or not _is_zone_revealed(_selected_zone_id):
		_selected_zone_id = ""
		for rn in reg_nodes:
			var rn_id := str(rn.get("zone_id", ""))
			if _is_zone_revealed(rn_id):
				_selected_zone_id = rn_id
				break

	if play_sfx:
		if AudioManager != null:
			AudioManager.play_sfx("ui_tab_switch", 0.0, 0.0, "SFX_UI")
		else:
			BattleSFX.play_cue("confirm", self)
	_refresh_map_backdrop()
	_refresh_region_pills()
	_refresh_progress_pill()
	_refresh_era_pills()
	_refresh_sidebar()
	if is_instance_valid(_atlas_canvas):
		_atlas_canvas.queue_redraw()
	region_changed.emit(_active_region_id)
	zone_selected.emit(_selected_zone_id)
	return true


func _refresh_map_backdrop() -> void:
	if not is_instance_valid(_map_bg_rect):
		return
	if _active_region_id == "fusion_region":
		_map_bg_rect.texture = fusion_backdrop_texture
		_map_bg_rect.visible = (fusion_backdrop_texture != null)
	else:
		_map_bg_rect.texture = map_backdrop_texture
		_map_bg_rect.visible = (map_backdrop_texture != null)


func toggle_region() -> bool:
	var next_reg := "fusion_region" if _active_region_id == "mesozoic_basin" else "mesozoic_basin"
	return set_active_region(next_reg, true)


func get_selected_zone_id() -> String:
	return _selected_zone_id


func get_active_era_filter() -> String:
	return ERA_FILTERS[clampi(_era_filter_idx, 0, ERA_FILTERS.size() - 1)]


func is_warp_confirm_open() -> bool:
	return _confirm_open


func select_zone(zone_id: String, play_sfx: bool = true) -> void:
	if _confirm_open or _is_warping:
		return
	var node := GameState.get_world_map_node(zone_id)
	if node.is_empty():
		return
	var target_reg := str(node.get("region_id", "mesozoic_basin"))
	if target_reg != _active_region_id:
		if target_reg == "fusion_region" and not GameState.is_fusion_region_unlocked():
			return
		_active_region_id = target_reg
		_refresh_map_backdrop()
		_refresh_region_pills()
		_refresh_progress_pill()
		region_changed.emit(_active_region_id)
	var clean_id := str(node["zone_id"])
	if not _is_zone_revealed(clean_id):
		return
	if clean_id == _selected_zone_id and _selected_rest_id.is_empty():
		return
	_selected_rest_id = ""
	_selected_roamer_id = ""
	_selected_roamer_route_id = ""
	_selected_zone_id = clean_id
	if play_sfx:
		BattleSFX.play_cue("confirm", self)
	_refresh_roamer_radar_ui()
	_refresh_sidebar()
	if is_instance_valid(_atlas_canvas):
		_atlas_canvas.queue_redraw()
	zone_selected.emit(_selected_zone_id)


func select_rest_house(rest_id: String, play_sfx: bool = true) -> void:
	if _confirm_open or _is_warping:
		return
	var rh := GameState.get_world_map_rest_house(rest_id)
	if rh.is_empty() or not _is_rest_house_revealed(rh):
		return
	var clean_id := str(rh.get("rest_id", ""))
	if clean_id == _selected_rest_id:
		return
	_selected_rest_id = clean_id
	if play_sfx:
		BattleSFX.play_cue("confirm", self)
	_refresh_sidebar()
	if is_instance_valid(_atlas_canvas):
		_atlas_canvas.queue_redraw()


func select_nearest_in_direction(dir: Vector2) -> String:
	if _confirm_open or _is_warping or dir.length_squared() <= 0.01:
		return _selected_zone_id
	var cur_pos := Vector2.ZERO
	var connected_set: Dictionary = {}
	if not _selected_rest_id.is_empty():
		var rh := GameState.get_world_map_rest_house(_selected_rest_id)
		if rh.is_empty():
			return _selected_zone_id
		cur_pos = rh["map_pos"] as Vector2
		connected_set[str(rh.get("from_id", ""))] = true
		connected_set[str(rh.get("to_id", ""))] = true
	else:
		var cur := GameState.get_world_map_node(_selected_zone_id)
		if cur.is_empty():
			return _selected_zone_id
		cur_pos = cur["map_pos"] as Vector2
		for cid in cur.get("connected_ids", []):
			connected_set[GameState._canonical_map_zone_id(str(cid))] = true
		for fid in cur.get("ferry_ids", []):
			connected_set[GameState._canonical_map_zone_id(str(fid))] = true
		for sid in cur.get("shortcut_ids", []):
			connected_set[GameState._canonical_map_zone_id(str(sid))] = true
		for rh in get_visible_rest_houses():
			if str(rh.get("from_id", "")) == _selected_zone_id or str(rh.get("to_id", "")) == _selected_zone_id:
				connected_set["rest:" + str(rh.get("rest_id", ""))] = true

	var norm_dir := dir.normalized()
	var best_key := ""
	var best_is_rest := false
	var best_score := INF

	for node in get_visible_region_nodes():
		var nid := str(node["zone_id"])
		if not _is_zone_revealed(nid):
			continue
		if _selected_rest_id.is_empty() and nid == _selected_zone_id:
			continue
		var delta_vec: Vector2 = (node["map_pos"] as Vector2) - cur_pos
		var dist := delta_vec.length()
		if dist <= 0.001:
			continue
		var dot := delta_vec.normalized().dot(norm_dir)
		if dot < 0.25:
			continue
		var score := dist / pow(dot, 1.8)
		if connected_set.has(nid) and dot >= 0.35:
			score *= 0.62
		if score < best_score:
			best_score = score
			best_key = nid
			best_is_rest = false

	for rh in get_visible_rest_houses():
		if not _is_rest_house_revealed(rh):
			continue
		var rid := str(rh.get("rest_id", ""))
		if rid == _selected_rest_id:
			continue
		var delta_vec: Vector2 = (rh["map_pos"] as Vector2) - cur_pos
		var dist := delta_vec.length()
		if dist <= 0.001:
			continue
		var dot := delta_vec.normalized().dot(norm_dir)
		if dot < 0.32:
			continue
		var score := dist / pow(dot, 1.8)
		if connected_set.has("rest:" + rid):
			score *= 0.68
		if score < best_score:
			best_score = score
			best_key = rid
			best_is_rest = true

	if not best_key.is_empty():
		if best_is_rest:
			select_rest_house(best_key, true)
		else:
			select_zone(best_key, true)
	return _selected_zone_id


func cycle_era_filter(delta_idx: int) -> void:
	if _confirm_open or _is_warping:
		return
	set_era_filter_index(posmod(_era_filter_idx + delta_idx, ERA_FILTERS.size()))


func set_era_filter_index(idx: int) -> void:
	_era_filter_idx = clampi(idx, 0, ERA_FILTERS.size() - 1)
	_refresh_era_pills()
	if is_instance_valid(_atlas_canvas):
		_atlas_canvas.queue_redraw()
	if AudioManager != null:
		AudioManager.play_sfx("ui_tab_switch", 0.0, 0.0, "SFX_UI")
	else:
		BattleSFX.play_cue("confirm", self)
	era_filter_changed.emit(get_active_era_filter())


func open_warp_confirmation() -> void:
	if not _selected_rest_id.is_empty():
		return
	if _confirm_open or _is_warping or not GameState.can_fast_travel_to(_selected_zone_id):
		return
	_confirm_open = true
	var node := GameState.get_world_map_node(_selected_zone_id)
	_confirm_title_lbl.text = "CALL PTEROSAUR TAXI TO %s?" % str(node.get("display_name", _selected_zone_id)).to_upper()
	_confirm_panel.visible = true
	BattleSFX.play_cue("parry", self)
	if is_instance_valid(_confirm_yes_btn):
		_confirm_yes_btn.grab_focus()


func cancel_warp_confirmation() -> void:
	if not _confirm_open:
		return
	_confirm_open = false
	_confirm_panel.visible = false
	BattleSFX.play_cue("cancel", self)
	if is_instance_valid(_warp_btn):
		_warp_btn.grab_focus()


func execute_fast_travel() -> void:
	if _is_warping or not GameState.can_fast_travel_to(_selected_zone_id):
		return
	_is_warping = true
	_confirm_open = false
	_confirm_panel.visible = false

	var node := GameState.get_world_map_node(_selected_zone_id)
	var scene_path := str(node.get("scene_path", "res://scenes/overworld/basalt_haven.tscn"))
	var spawn_id := FastTravelManager.get_medbay_landing_spawn_id(_selected_zone_id) if FastTravelManager != null else str(node.get("fast_travel_spawn_id", ""))

	if FastTravelManager != null:
		await FastTravelManager.fly_to_zone(_selected_zone_id, self, false, false)
	else:
		GameState.mark_zone_visited(_selected_zone_id, true, false)
		BattleSFX.play_cue("door_slide", self)
		BattleSFX.play_cue("evolve", self)
		_warp_flash_rect.color = Color(1.0, 0.78, 0.28, 0.0)
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(_warp_flash_rect, "color:a", 0.88, 0.16).set_trans(Tween.TRANS_SINE)
		tw.tween_property(_warp_flash_rect, "color", Color(1.0, 0.88, 0.45, 0.95), 0.12)
		await tw.finished

	fast_travel_initiated.emit(_selected_zone_id, scene_path, spawn_id)

	if is_inside_tree() and get_tree() != null:
		get_tree().paused = false

	if perform_scene_change and not scene_path.is_empty():
		closed.emit()
		GameState.call_deferred("transition_to_scene", scene_path, spawn_id, 0.20)
		queue_free()
	else:
		GameState.pending_warp_spawn_id = spawn_id
		_is_warping = false


func close() -> void:
	if _is_warping:
		return
	BattleSFX.play_cue("cancel", self)
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if _is_warping:
		return
	if _confirm_open:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			cancel_warp_confirmation()
		elif event.is_action_pressed("ui_accept"):
			get_viewport().set_input_as_handled()
			execute_fast_travel()
		elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			var ck := (event as InputEventKey).keycode
			if ck in [KEY_ENTER, KEY_KP_ENTER]:
				get_viewport().set_input_as_handled()
				execute_fast_travel()
			elif ck == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				cancel_warp_confirmation()
		elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
			var cjb := event as InputEventJoypadButton
			if cjb.button_index == JOY_BUTTON_B:
				get_viewport().set_input_as_handled()
				cancel_warp_confirmation()
			elif cjb.button_index == JOY_BUTTON_A:
				get_viewport().set_input_as_handled()
				execute_fast_travel()
		return

	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
		var jb := event as InputEventJoypadButton
		match jb.button_index:
			JOY_BUTTON_B, JOY_BUTTON_BACK:
				get_viewport().set_input_as_handled()
				close()
			JOY_BUTTON_LEFT_SHOULDER:
				get_viewport().set_input_as_handled()
				cycle_era_filter(-1)
			JOY_BUTTON_RIGHT_SHOULDER:
				get_viewport().set_input_as_handled()
				cycle_era_filter(1)
			JOY_BUTTON_Y:
				get_viewport().set_input_as_handled()
				toggle_region()
			JOY_BUTTON_DPAD_LEFT:
				get_viewport().set_input_as_handled()
				select_nearest_in_direction(Vector2.LEFT)
			JOY_BUTTON_DPAD_RIGHT:
				get_viewport().set_input_as_handled()
				select_nearest_in_direction(Vector2.RIGHT)
			JOY_BUTTON_DPAD_UP:
				get_viewport().set_input_as_handled()
				select_nearest_in_direction(Vector2.UP)
			JOY_BUTTON_DPAD_DOWN:
				get_viewport().set_input_as_handled()
				select_nearest_in_direction(Vector2.DOWN)
			JOY_BUTTON_A:
				if GameState.can_fast_travel_to(_selected_zone_id):
					get_viewport().set_input_as_handled()
					open_warp_confirmation()
	elif event.is_action_pressed("ui_left"):
		get_viewport().set_input_as_handled()
		select_nearest_in_direction(Vector2.LEFT)
	elif event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		select_nearest_in_direction(Vector2.RIGHT)
	elif event.is_action_pressed("ui_up"):
		get_viewport().set_input_as_handled()
		select_nearest_in_direction(Vector2.UP)
	elif event.is_action_pressed("ui_down"):
		get_viewport().set_input_as_handled()
		select_nearest_in_direction(Vector2.DOWN)
	elif event.is_action_pressed("ui_accept"):
		if GameState.can_fast_travel_to(_selected_zone_id):
			get_viewport().set_input_as_handled()
			open_warp_confirmation()
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			match k.keycode:
				KEY_Q:
					get_viewport().set_input_as_handled()
					cycle_era_filter(-1)
				KEY_R:
					get_viewport().set_input_as_handled()
					cycle_era_filter(1)
				KEY_W:
					get_viewport().set_input_as_handled()
					select_nearest_in_direction(Vector2.UP)
				KEY_S:
					get_viewport().set_input_as_handled()
					select_nearest_in_direction(Vector2.DOWN)
				KEY_A:
					get_viewport().set_input_as_handled()
					select_nearest_in_direction(Vector2.LEFT)
				KEY_D:
					get_viewport().set_input_as_handled()
					select_nearest_in_direction(Vector2.RIGHT)
				KEY_E, KEY_ENTER, KEY_KP_ENTER:
					if GameState.can_fast_travel_to(_selected_zone_id):
						get_viewport().set_input_as_handled()
						open_warp_confirmation()
				KEY_G:
					get_viewport().set_input_as_handled()
					toggle_roamer_radar()
				KEY_T:
					get_viewport().set_input_as_handled()
					toggle_roamer_filter_mode()
				KEY_P:
					if not _selected_roamer_id.is_empty():
						get_viewport().set_input_as_handled()
						pin_roamer(_selected_roamer_id, false, true)
				KEY_TAB:
					get_viewport().set_input_as_handled()
					toggle_region()
				KEY_M, KEY_ESCAPE:
					get_viewport().set_input_as_handled()
					close()


func _is_zone_revealed(zone_id: String) -> bool:
	## Classic Pokémon Town Map discovery: locations stay hidden until actually visited!
	return GameState.is_zone_visited(zone_id)


func _is_rest_house_revealed(rh: Dictionary) -> bool:
	var rid := str(rh.get("rest_id", "")).strip_edges().to_lower()
	return not rid.is_empty() and GameState.is_zone_visited(rid)


func _is_zone_superboss_revealed(zone_id: String) -> bool:
	if not ZONE_SUPERBOSS_KEYS.has(zone_id) or GameState == null:
		return false
	var sk := str(ZONE_SUPERBOSS_KEYS[zone_id])
	if sk == "volo":
		return GameState.volo_sanctum_defeated or bool(GameState.get_flag("volo_met", false)) or GameState.is_zone_visited("kindle_museum")
	if sk == "cynthia":
		return GameState.defeated_superbosses.has("cynthia") or bool(GameState.get_flag("superboss_met_%s" % sk, false)) or GameState.is_zone_visited("cynthia_villa") or GameState.alder_cottage_defeated
	return GameState.defeated_superbosses.has(sk) or bool(GameState.get_flag("superboss_met_%s" % sk, false)) or GameState.is_trainer_defeated("superboss_" + sk)


func _build_facility_chips(facs: Array, facility_list: Array = []) -> void:
	_facilities_hdr.text = "FACILITIES"
	for child in _facilities_row.get_children():
		child.queue_free()
	var rows: Array = facility_list if not facility_list.is_empty() else facs
	for raw_item in rows:
		var f_txt := str(raw_item).strip_edges()
		if f_txt.is_empty():
			continue
		var row_hb := HBoxContainer.new()
		row_hb.add_theme_constant_override("separation", 4)
		row_hb.alignment = BoxContainer.ALIGNMENT_BEGIN
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(3.0, 3.0)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.color = COL_AMBER_GOLD
		row_hb.add_child(dot)

		var lbl := Label.new()
		lbl.text = f_txt
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.clip_text = true
		_style_body_label(lbl, 6, COL_IVORY)
		row_hb.add_child(lbl)
		_facilities_row.add_child(row_hb)


func _refresh_progress_pill() -> void:
	if not is_instance_valid(_progress_lbl):
		return
	var active_nodes := GameState.get_world_map_nodes_for_region(_active_region_id)
	var total_locs: int = maxi(1, active_nodes.size())
	var vis_locs: int = 0
	for n in active_nodes:
		if GameState.is_zone_visited(str(n.get("zone_id", ""))):
			vis_locs += 1
	var cleared_trials: int = 0
	for i in range(1, 9):
		if bool(GameState.get_flag("apex_trial_%d_cleared" % i, false)):
			cleared_trials += 1
	if "cleared_apex_trials" in GameState and GameState.cleared_apex_trials is Array:
		cleared_trials = maxi(cleared_trials, (GameState.cleared_apex_trials as Array).size())
	cleared_trials = clampi(cleared_trials, 0, 8)
	var ft_on: bool = FastTravelManager != null and FastTravelManager.is_unlocked()
	var reg_tag := "FUSION" if _active_region_id == "fusion_region" else "BASIN"
	_progress_lbl.text = "%s: %d/%d · TRIALS: %d/8 · TAXI [%s]" % [
		reg_tag, vis_locs, total_locs, cleared_trials, "ON" if ft_on else "LOCKED"
	]
	_progress_lbl.add_theme_color_override("font_color", COL_AMBER_BRIGHT if ft_on else COL_SAND_MUTED)


func _refresh_region_pills() -> void:
	var fusion_unlocked := GameState.is_fusion_region_unlocked()
	for reg_id in _region_btns.keys():
		var btn: Button = _region_btns[reg_id] as Button
		if not is_instance_valid(btn):
			continue
		var is_active := (str(reg_id) == _active_region_id)
		var is_locked := (str(reg_id) == "fusion_region" and not fusion_unlocked)
		btn.disabled = is_locked
		var label_txt := ""
		var ico_tex: Texture2D = null
		var txt_col := COL_IVORY
		if str(reg_id) == "fusion_region":
			label_txt = "FUSION [TAB]" if fusion_unlocked else "FUSION"
			ico_tex = _get_mini_icon("fusion" if fusion_unlocked else "lock", Color("#E4BAFF") if is_active else (Color("#C996FF") if fusion_unlocked else Color("#9C8B74")))
		else:
			label_txt = "BASIN"
			ico_tex = _get_mini_icon("basin", COL_AMBER_BRIGHT if is_active else COL_SAND_MUTED)
		if is_locked:
			var lock_sb := MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 4.0, 1.0, 4.0, 1.0)
			btn.add_theme_stylebox_override("normal", lock_sb)
			btn.add_theme_stylebox_override("disabled", lock_sb)
			txt_col = Color("#8D857A")
		else:
			MesozoicUIStyle.style_bronze_button(btn, _title_font, 5, is_active, false)
			txt_col = COL_AMBER_BRIGHT if is_active else COL_IVORY
		_update_grouped_button(btn, label_txt, ico_tex, txt_col)
		btn.text = ""


func _refresh_era_pills() -> void:
	var icon_keys: Array[String] = ["all", "triassic", "jurassic", "cretaceous"]
	var accent_cols: Array[Color] = [COL_AMBER_GOLD, ERA_COLORS["Triassic"] as Color, ERA_COLORS["Jurassic"] as Color, ERA_COLORS["Cretaceous"] as Color]
	for i in range(_era_btns.size()):
		var btn := _era_btns[i]
		var active := (i == _era_filter_idx)
		var accent := accent_cols[mini(i, accent_cols.size() - 1)]
		var ico := _get_mini_icon(icon_keys[mini(i, icon_keys.size() - 1)], accent.lightened(0.24) if active else accent)
		MesozoicUIStyle.style_bronze_button(btn, _title_font, 6, active, false)
		_update_grouped_button(btn, ERA_FILTERS[i], ico, COL_AMBER_BRIGHT if active else COL_IVORY)
		btn.text = ""


func _refresh_sidebar() -> void:
	# Handle mid-route Rest House inspection cleanly
	if not _selected_rest_id.is_empty():
		var rh := GameState.get_world_map_rest_house(_selected_rest_id)
		if not rh.is_empty():
			var rh_era := str(rh.get("era", "Jurassic"))
			var rh_col: Color = ERA_COLORS.get(rh_era, COL_AMBER_GOLD) as Color
			var rh_key := rh_era.strip_edges().to_lower()
			if not ["triassic", "jurassic", "cretaceous"].has(rh_key):
				rh_key = "all"
			_zone_name_lbl.text = str(rh.get("display_name", "REST HOUSE")).to_upper()
			_zone_name_lbl.add_theme_color_override("font_color", Color("#98F0AA"))
			_zone_subtitle_lbl.visible = true
			_zone_subtitle_lbl.text = str(rh.get("subtitle", "MID-ROUTE REST STOP")).to_upper()
			_era_pill_lbl.text = "%s ERA" % rh_era.to_upper()
			_era_pill_lbl.add_theme_color_override("font_color", rh_col.lightened(0.36))
			if is_instance_valid(_era_pill_icon):
				_era_pill_icon.texture = _get_mini_icon(rh_key, rh_col.lightened(0.14))
			_era_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 3.0, 1.0, 4.0, 1.0))
			if is_instance_valid(_tier_pill) and is_instance_valid(_tier_pill_lbl):
				_tier_pill.visible = true
				_tier_pill_lbl.text = "REST HOUSE · %s" % rh_era.to_upper()
				_tier_pill_lbl.add_theme_color_override("font_color", Color("#98F0AA"))
				_tier_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 3.0, 1.0, 3.0, 1.0))
			if is_instance_valid(_biome_preview_rect):
				_biome_preview_rect.texture = _get_biome_preview_texture("rest_house", rh_era)
			_desc_lbl.text = str(rh.get("description", ""))
			_build_facility_chips(rh.get("facilities", []) as Array, rh.get("facility_list", []) as Array)
			if is_instance_valid(_routes_pill) and is_instance_valid(_routes_lbl):
				var rtags: Array = rh.get("route_tags", []) as Array
				_routes_pill.visible = not rtags.is_empty()
				_routes_lbl.text = " · ".join(PackedStringArray(rtags)).to_upper()
			_trial_card.visible = false
			_outbreak_card.visible = false
			_objective_card.visible = false
			_refresh_progress_pill()
			_warp_btn.disabled = true
			_warp_btn.text = "MID-ROUTE CAMP & HEAL STOP"
			_warp_btn.add_theme_stylebox_override("disabled", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 2.0, 5.0, 2.0))
			if is_instance_valid(_warp_btn_lbl):
				_warp_btn_lbl.text = "MID-ROUTE REST HOUSE"
				_warp_btn_lbl.add_theme_color_override("font_color", Color("#98E0A6"))
			if is_instance_valid(_warp_btn_icon):
				_warp_btn_icon.texture = _get_mini_icon("fac_camp", Color("#7EE08E"))
				_warp_btn_icon.visible = true
			return

	var node := GameState.get_world_map_node(_selected_zone_id) if not _selected_zone_id.is_empty() else {}
	if node.is_empty() or not _is_zone_revealed(_selected_zone_id):
		_zone_name_lbl.text = "UNCHARTED REGION"
		_zone_name_lbl.add_theme_color_override("font_color", COL_SAND_MUTED)
		_zone_subtitle_lbl.visible = true
		_zone_subtitle_lbl.text = "EXPLORE ON FOOT OR BY FERRY"
		_era_pill_lbl.text = "FUSION REGION" if _active_region_id == "fusion_region" else "MESOZOIC BASIN"
		_era_pill_lbl.add_theme_color_override("font_color", COL_SAND_MUTED)
		_era_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 3.0, 1.0, 4.0, 1.0))
		if is_instance_valid(_tier_pill) and is_instance_valid(_tier_pill_lbl):
			_tier_pill.visible = true
			_tier_pill_lbl.text = "UNEXPLORED"
			_tier_pill_lbl.add_theme_color_override("font_color", Color("#9B958C"))
			_tier_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 3.0, 1.0, 3.0, 1.0))
		if is_instance_valid(_biome_preview_rect):
			_biome_preview_rect.texture = _get_biome_preview_texture("splice_port" if _active_region_id == "fusion_region" else "basalt_haven", "Post-Game")
		_build_facility_chips([], ["Visit locations to chart them on your Kindle Map"])
		if is_instance_valid(_routes_pill):
			_routes_pill.visible = false
		_trial_card.visible = false
		_outbreak_card.visible = false
		_objective_card.visible = false
		_refresh_progress_pill()
		_warp_btn.disabled = true
		_warp_btn.text = "NO LANDING PADS DISCOVERED YET"
		_warp_btn.custom_minimum_size = Vector2(0.0, 18.0)
		_warp_btn.add_theme_stylebox_override("disabled", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 2.0, 5.0, 2.0))
		if is_instance_valid(_warp_btn_lbl):
			_warp_btn_lbl.text = "VISIT ON FOOT OR FERRY FIRST"
			_warp_btn_lbl.add_theme_color_override("font_color", Color("#9B958C"))
		if is_instance_valid(_warp_btn_icon):
			_warp_btn_icon.texture = _get_mini_icon("lock", Color("#8A8074"))
			_warp_btn_icon.visible = true
		return

	var revealed := _is_zone_revealed(_selected_zone_id)
	var era_str := str(node.get("era", "Triassic"))
	var era_col: Color = ERA_COLORS.get(era_str, COL_AMBER_GOLD) as Color
	var era_key := era_str.strip_edges().to_lower()
	if not ["triassic", "jurassic", "cretaceous"].has(era_key):
		era_key = "all"
	var sub_txt := str(node.get("subtitle", "")).strip_edges()
	var n_kind := str(node.get("node_kind", "trial_town" if not str(node.get("linked_trial_id", "")).is_empty() else "major_city"))
	var kind_meta: Dictionary = NODE_KIND_META.get(n_kind, { "label": "SETTLEMENT", "color": COL_AMBER_GOLD }) as Dictionary

	# Keep all 12 Volcanic Ring settlements inspectable on the Expedition Atlas
	_zone_name_lbl.text = str(node["display_name"]).to_upper()
	_zone_name_lbl.add_theme_color_override("font_color", COL_AMBER_BRIGHT if revealed else Color("#D6C6A4"))

	if not sub_txt.is_empty():
		_zone_subtitle_lbl.visible = true
		_zone_subtitle_lbl.text = sub_txt.to_upper()
	else:
		_zone_subtitle_lbl.visible = false

	var trial_id_hdr := str(node.get("linked_trial_id", ""))
	if str(node.get("region_id", "mesozoic_basin")) == "mesozoic_basin":
		_era_pill_lbl.text = era_str.to_upper() if not trial_id_hdr.is_empty() else ("%s ERA" % era_str.to_upper())
	else:
		_era_pill_lbl.text = "%s REGION" % era_str.to_upper()
	_era_pill_lbl.add_theme_color_override("font_color", era_col.lightened(0.36))
	if is_instance_valid(_era_pill_icon):
		_era_pill_icon.texture = _get_mini_icon(era_key, era_col.lightened(0.14))
	_era_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 3.0, 1.0, 4.0, 1.0))

	if is_instance_valid(_tier_pill) and is_instance_valid(_tier_pill_lbl):
		var k_col: Color = kind_meta.get("color", COL_AMBER_GOLD) as Color
		_tier_pill.visible = true
		if not trial_id_hdr.is_empty():
			var tn: int = int(TRIAL_NUMBERS.get(trial_id_hdr, 1))
			var rom: String = str(TRIAL_ROMAN.get(tn, str(tn)))
			var arena_nm := str(node.get("arena_name", "")).strip_edges().to_upper()
			_tier_pill_lbl.text = ("TRIAL %s · %s" % [rom, arena_nm]) if not arena_nm.is_empty() else ("TRIAL %s" % rom)
			k_col = COL_AMBER_GOLD
		else:
			_tier_pill_lbl.text = str(kind_meta.get("label", "SETTLEMENT"))
		_tier_pill_lbl.add_theme_color_override("font_color", k_col.lightened(0.24))
		_tier_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 3.0, 1.0, 3.0, 1.0))

	if is_instance_valid(_biome_preview_rect):
		_biome_preview_rect.texture = _get_biome_preview_texture(_selected_zone_id, era_str)

	_desc_lbl.text = str(node.get("description", ""))

	# Bulleted FACILITIES list (include integrated Superboss Champion ONLY once met/encountered!)
	var display_facs: Array = (node.get("facility_list", []) as Array).duplicate()
	if display_facs.is_empty():
		display_facs = (node.get("facilities", []) as Array).duplicate()
	var trip_count := 0
	var trip_done := 0
	for id in IslandTrips.SITES:
		if IslandTrips.SITES[id][1] == _selected_zone_id:
			trip_count += 1
			if IslandTrips.done(id): trip_done += 1
	var header := "FACILITIES"
	if trip_count > 0:
		header += "   /   ISLAND STORIES %d/%d" % [trip_done,trip_count]
	if _selected_zone_id == "basalt_haven" and OperationSynapseManager.is_swarmlord_resolved():
		header = "BASALT LAB   /   HIVE SHIP %d/5" % OperationSynapseManager.get_resolved_rift_echoes().size()
	if ZONE_SUPERBOSS_LABELS.has(_selected_zone_id) and _is_zone_superboss_revealed(_selected_zone_id):
		var sb_txt := "★ %s" % str(ZONE_SUPERBOSS_LABELS[_selected_zone_id])
		var already_has := false
		for df in display_facs:
			if str(df).to_upper().contains(str(ZONE_SUPERBOSS_LABELS[_selected_zone_id]).split(" ")[-1]):
				already_has = true
				break
		if not already_has:
			display_facs.push_front(sb_txt)
	_build_facility_chips(node.get("facilities", []) as Array, display_facs)
	_facilities_hdr.text = header
	_refresh_progress_pill()

	# Connected Routes & Backtracking Shortcuts strip (shown for non-trial towns so Trial cards stay spacious)
	var trial_id := str(node.get("linked_trial_id", ""))
	if is_instance_valid(_routes_pill) and is_instance_valid(_routes_lbl):
		var rtags: Array = node.get("route_tags", []) as Array
		if not rtags.is_empty() and trial_id.is_empty():
			_routes_pill.visible = true
			_routes_lbl.text = "LINKS: " + " · ".join(PackedStringArray(rtags)).to_upper()
		else:
			_routes_pill.visible = false

	# Dedicated Warden / Warden Trial Status Card with Framed Warden Portrait (or Bespoke Elemental Crest) + Trial # badge!
	if not trial_id.is_empty():
		var t_meta := GameState.get_trial_data(trial_id)
		var cleared := GameState.is_trial_cleared(trial_id)
		var w_name := str(t_meta.get("warden_name", "Warden")).to_upper()
		var spec_txt := str(t_meta.get("specialty", "")).to_upper()
		var t_num: int = int(TRIAL_NUMBERS.get(trial_id, 1))
		var t_col: Color = t_meta.get("emblem_color", COL_AMBER_GOLD) as Color
		_trial_card.visible = true
		_trial_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_trial_card.add_theme_stylebox_override(
			"panel",
			MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected" if cleared else "plaque_slate_row", 4.0, 2.0, 4.0, 2.0)
		)

		if is_instance_valid(_trial_portrait_rect) and is_instance_valid(_trial_portrait_frame):
			var p_tex := _get_warden_portrait_texture(trial_id, w_name)
			_trial_portrait_rect.texture = p_tex if p_tex != null else _get_trial_crest_badge_texture(t_num, t_col)
			_trial_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_trial_portrait_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_trial_portrait_frame.add_theme_stylebox_override(
				"panel",
				MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_amber" if cleared else "portrait_bezel_bronze", 1.5, 1.5, 1.5, 1.5)
			)

		_trial_lbl.text = w_name
		_trial_lbl.add_theme_color_override("font_color", COL_AMBER_BRIGHT if cleared else COL_IVORY)
		if is_instance_valid(_trial_status_icon) and is_instance_valid(_trial_status_lbl):
			_trial_status_icon.texture = _get_mini_icon("star" if cleared else ("trial_crest" if revealed else "lock"), Color("#FFE066") if cleared else (t_col if revealed else Color("#9C907E")))
			var base_st := "CLEARED" if cleared else ("READY" if revealed else "UNVISITED")
			_trial_status_lbl.text = base_st
			_trial_status_lbl.add_theme_color_override("font_color", Color("#90EC9E") if cleared else (Color("#F4C886") if revealed else Color("#A69B8C")))
		if is_instance_valid(_trial_spec_lbl):
			_trial_spec_lbl.visible = false
		if is_instance_valid(_trial_badge_lbl) and is_instance_valid(_trial_badge_panel):
			_trial_badge_lbl.text = "TRIAL #%d" % t_num
			_trial_badge_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_trial_badge_panel.add_theme_stylebox_override(
				"panel",
				MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 4.0, 1.0, 4.0, 1.0)
			)
	else:
		_trial_card.visible = false

	# Active Mass Outbreak Banner (priority) OR Temporal Rift Outbreak Banner
	var mass_ob := MassOutbreakManager.get_active_outbreak_for_zone(_selected_zone_id)
	var outbreak := GameState.get_outbreak_for_zone(_selected_zone_id)
	if not mass_ob.is_empty():
		var msp := str(mass_ob.get("display_name", str(mass_ob.get("species_id", "???")).capitalize())).to_upper()
		var mrem := int(mass_ob.get("remaining", 6))
		_outbreak_card.visible = true
		_outbreak_lbl.text = "MASS OUTBREAK!\n%s (%d sighted · Rare Glow)" % [msp, mrem]
	elif not outbreak.is_empty():
		var sp_name := str(outbreak.get("display_name", str(outbreak.get("species_id", "???")).capitalize())).to_upper()
		var lo := int(outbreak.get("min_lvl", 65))
		var hi := int(outbreak.get("max_lvl", 75))
		_outbreak_card.visible = true
		_outbreak_lbl.text = "RIFT OUTBREAK\n%s (Lv.%d-%d)" % [sp_name, lo, hi]
	else:
		_outbreak_card.visible = false

	# Active Triggered Quest / Mission Banner (or zone expedition summary when no trial/outbreak/quest fills the slot!)
	var zone_quests := GameState.get_triggered_map_quests_for_zone(_selected_zone_id)
	if not zone_quests.is_empty():
		var q_top: Dictionary = zone_quests[0] as Dictionary
		var q_det := str(q_top.get("detail", "")).replace("HINT: ", "").strip_edges()
		if q_det.length() > 46:
			q_det = q_det.left(45) + "…"
		_objective_card.visible = true
		_objective_card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 7.0, 2.0, 7.0, 2.0))
		_objective_lbl.max_lines_visible = 2
		_objective_lbl.add_theme_color_override("font_color", COL_AMBER_BRIGHT)
		_objective_lbl.text = "★ %s\n%s" % [str(q_top.get("title", "ACTIVE MISSION")), q_det]
	elif GameState.get_flag(StoryFlags.HAS_STARTER, false) and not _trial_card.visible and not _outbreak_card.visible:
		var z_desc := str(node.get("description", "")).strip_edges()
		if not z_desc.is_empty():
			_objective_card.visible = true
			_objective_card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 8.0, 2.0, 8.0, 2.0))
			_objective_lbl.max_lines_visible = 2
			_objective_lbl.add_theme_color_override("font_color", Color("#DDD2BC"))
			_objective_lbl.text = z_desc
		else:
			_objective_card.visible = false
	else:
		_objective_card.visible = false

	# Beveled Carved-Basalt & Aged-Bronze Pterosaur Taxi Status & Action Button (3-state Fly/Taxi progression rules!)
	var taxi_unlocked := GameState.is_ptero_taxi_unlocked() and (FastTravelManager == null or FastTravelManager.is_unlocked())
	if is_instance_valid(_ptero_status_lbl) and is_instance_valid(_ptero_status_pill):
		if taxi_unlocked:
			var landing_cnt := FastTravelManager.get_visited_landing_zones(_active_region_id).size() if FastTravelManager != null else 0
			_ptero_status_lbl.text = "PTERO TAXI READY (%d LANDING PADS)" % landing_cnt
			_ptero_status_lbl.add_theme_color_override("font_color", COL_AMBER_BRIGHT)
			if is_instance_valid(_ptero_status_icon):
				_ptero_status_icon.texture = _get_mini_icon("ptero", COL_AMBER_GOLD)
			_ptero_status_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 1.5, 5.0, 1.5))
		else:
			_ptero_status_lbl.text = "PTERO TAXI LOCKED — EARN BASALT EMBLEM (TRIAL I)"
			_ptero_status_lbl.add_theme_color_override("font_color", Color("#A49A8E"))
			if is_instance_valid(_ptero_status_icon):
				_ptero_status_icon.texture = _get_mini_icon("lock", Color("#8C8276"))
			_ptero_status_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 1.5, 5.0, 1.5))

	var can_warp := GameState.can_fast_travel_to(_selected_zone_id)
	var is_pad := bool(node.get("can_fast_travel", false))
	var is_visited_pad := GameState.is_zone_visited(_selected_zone_id)
	_warp_btn.disabled = not can_warp
	var btn_txt := ""
	var visible_cta := ""
	var btn_ico: Texture2D = null
	var btn_col := Color("#9A9082")
	var btn_font_sz := 6
	if can_warp:
		# State 3 — Unlocked & Visited Node: crimson-bronze Ptero Taxi button matching WorldMapUI!
		btn_txt = "PTERO TAXI  [E]"
		visible_cta = btn_txt
		btn_ico = _get_mini_icon("ptero", COL_AMBER_BRIGHT)
		btn_col = COL_AMBER_BRIGHT
		btn_font_sz = 6
		_warp_btn.custom_minimum_size = Vector2(0.0, 18.0)
		_warp_btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", 6.0, 2.0, 6.0, 2.0))
		_warp_btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 6.0, 2.0, 6.0, 2.0))
		_warp_btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 6.0, 2.0, 6.0, 2.0))
	elif not taxi_unlocked:
		# State 1 — Locked (Pre-Milestone): dimmed bronze bar citing Basalt Emblem (Trial I)
		btn_txt = "PTERO TAXI LOCKED — EARN BASALT EMBLEM (TRIAL I)"
		visible_cta = "PTERO TAXI LOCKED — EARN BASALT EMBLEM (TRIAL I)"
		btn_ico = _get_mini_icon("lock", Color("#8C7A64"))
		btn_col = Color("#A89A84")
		btn_font_sz = 5
		_warp_btn.custom_minimum_size = Vector2(0.0, 21.0)
		_warp_btn.add_theme_stylebox_override("disabled", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 2.0, 5.0, 2.0))
	elif not is_pad:
		btn_txt = "WILD SECTOR — NO LANDING PAD"
		visible_cta = btn_txt
		btn_ico = _get_mini_icon("lock", Color("#8A8074"))
		btn_font_sz = 5
		_warp_btn.custom_minimum_size = Vector2(0.0, 17.0)
		_warp_btn.add_theme_stylebox_override("disabled", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 2.0, 5.0, 2.0))
	elif not is_visited_pad:
		# State 2 — Unlocked, Unvisited Node: muted badge prompting on-foot discovery
		btn_txt = "LANDING PAD UNDISCOVERED — VISIT ON FOOT FIRST"
		visible_cta = "LANDING PAD UNDISCOVERED — VISIT ON FOOT FIRST"
		btn_ico = _get_mini_icon("lock", Color("#8A8074"))
		btn_col = Color("#9B958C")
		btn_font_sz = 5
		_warp_btn.custom_minimum_size = Vector2(0.0, 21.0)
		_warp_btn.add_theme_stylebox_override("disabled", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 2.0, 5.0, 2.0))
	else:
		btn_txt = "PTERO TAXI UNAVAILABLE"
		visible_cta = btn_txt
		btn_ico = _get_mini_icon("lock", Color("#8A8074"))
		btn_font_sz = 5
		_warp_btn.custom_minimum_size = Vector2(0.0, 17.0)
		_warp_btn.add_theme_stylebox_override("disabled", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 2.0, 5.0, 2.0))
	_warp_btn.text = btn_txt
	_warp_btn.icon = null
	if is_instance_valid(_warp_btn_lbl):
		_warp_btn_lbl.text = visible_cta
		_warp_btn_lbl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if can_warp else Control.SIZE_EXPAND_FILL
		_warp_btn_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF if can_warp else TextServer.AUTOWRAP_WORD_SMART
		_warp_btn_lbl.add_theme_font_size_override("font_size", btn_font_sz)
		_warp_btn_lbl.add_theme_color_override("font_color", btn_col)
	if is_instance_valid(_warp_btn_icon):
		_warp_btn_icon.texture = btn_ico
		_warp_btn_icon.visible = (btn_ico != null)


func _build_ui() -> void:
	var root := Control.new()
	root.name = "MapRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.024, 0.038, 0.84)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 4)
	margin.add_theme_constant_override("margin_right", 4)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 4)
	root.add_child(margin)

	var frame := PanelContainer.new()
	frame.name = "HoloAtlasFrame"
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 6.0, 5.0, 6.0, 5.0))
	margin.add_child(frame)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	frame.add_child(vbox)

	# 1. Top Header Bar: Carved Aged-Bronze Title Plate + Era Filter Tabs + CLOSE [ESC]
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 3)
	vbox.add_child(header)

	var title_plate := PanelContainer.new()
	title_plate.name = "KindleMapTitlePlate"
	title_plate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	title_plate.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 5.0, 2.0, 5.0, 2.0))
	header.add_child(title_plate)

	var title_hb := HBoxContainer.new()
	title_hb.add_theme_constant_override("separation", 3)
	title_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	title_plate.add_child(title_hb)

	var ammo_l := TextureRect.new()
	ammo_l.texture = _get_mini_icon("ammonite", COL_AMBER_BRIGHT)
	ammo_l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ammo_l.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ammo_l.custom_minimum_size = Vector2(7.0, 7.0)
	title_hb.add_child(ammo_l)

	var title := Label.new()
	title.text = "KINDLE MAP"
	_style_title_label(title, 8, COL_AMBER_BRIGHT)
	title_hb.add_child(title)

	var ammo_r := TextureRect.new()
	ammo_r.texture = _get_mini_icon("ammonite", COL_BRONZE_LIGHT)
	ammo_r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ammo_r.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ammo_r.custom_minimum_size = Vector2(7.0, 7.0)
	title_hb.add_child(ammo_r)

	_era_btns.clear()
	var era_ratios: Array[float] = [0.78, 1.0, 1.0, 1.22]
	for i in range(ERA_FILTERS.size()):
		var eb := _make_grouped_button(ERA_FILTERS[i], null, 6, COL_IVORY, true)
		eb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		eb.size_flags_stretch_ratio = era_ratios[mini(i, era_ratios.size() - 1)]
		eb.custom_minimum_size = Vector2(0.0, 16.0)
		eb.pressed.connect(set_era_filter_index.bind(i))
		header.add_child(eb)
		_era_btns.append(eb)

	_close_btn = _make_grouped_button("CLOSE [ESC]", _get_mini_icon("close", Color("#F4A48C")), 6, Color("#FFE8DF"), true)
	_close_btn.custom_minimum_size = Vector2(60.0, 16.0)
	MesozoicUIStyle.style_bronze_button(_close_btn, _title_font, 6, false, true)
	_close_btn.text = ""
	_close_btn.pressed.connect(close)
	header.add_child(_close_btn)

	# 2. Sub-Banner Bar: Compact Region Switcher + Carved Progress Pill + Roamer Radar
	var region_bar := HBoxContainer.new()
	region_bar.name = "RegionSwitcherBar"
	region_bar.add_theme_constant_override("separation", 3)
	vbox.add_child(region_bar)

	_region_btns.clear()
	for reg_id in REGION_IDS:
		var rb := _make_grouped_button(reg_id.to_upper(), null, 5, COL_IVORY, true)
		rb.custom_minimum_size = Vector2(44.0 if reg_id == "mesozoic_basin" else 56.0, 14.0)
		rb.pressed.connect(set_active_region.bind(reg_id, true))
		region_bar.add_child(rb)
		_region_btns[reg_id] = rb

	_progress_pill = PanelContainer.new()
	_progress_pill.name = "ProgressStatusPill"
	_progress_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_progress_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 1.0, 5.0, 1.0))
	region_bar.add_child(_progress_pill)

	_progress_lbl = Label.new()
	_progress_lbl.name = "ProgressStatusLabel"
	_progress_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_progress_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_progress_lbl.text = "LOC: 12/12 · TRIALS: 8/8 · TAXI [ON]"
	_style_title_label(_progress_lbl, 5, COL_AMBER_BRIGHT)
	_progress_pill.add_child(_progress_lbl)

	# Toggleable Roamer Radar Button + ALL/TRACKED Filter Toggle (Carved Aged-Bronze Paleo-Tech)
	_radar_toggle_btn = _make_grouped_button("RADAR [G]", _get_mini_icon("radar", COL_AMBER_BRIGHT), 5, COL_AMBER_BRIGHT, true)
	_radar_toggle_btn.name = "RoamerRadarToggleButton"
	_radar_toggle_btn.custom_minimum_size = Vector2(64.0, 14.0)
	_radar_toggle_btn.pressed.connect(toggle_roamer_radar)
	region_bar.add_child(_radar_toggle_btn)

	_radar_filter_btn = _make_grouped_button("ALL [T]", null, 5, COL_IVORY, true)
	_radar_filter_btn.name = "RoamerFilterToggleButton"
	_radar_filter_btn.custom_minimum_size = Vector2(50.0, 14.0)
	_radar_filter_btn.pressed.connect(toggle_roamer_filter_mode)
	region_bar.add_child(_radar_filter_btn)

	# 3. Main Split: Illustrated Island Map (left) & Carved-Basalt Inspector (right)
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 4)
	vbox.add_child(split)

	var map_panel := PanelContainer.new()
	map_panel.name = "IllustratedMapFrame"
	map_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	map_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_bronze", 3.0, 3.0, 3.0, 3.0))
	split.add_child(map_panel)

	var map_stage := Control.new()
	map_stage.name = "CartographicMapStage"
	map_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_stage.clip_contents = true
	map_panel.add_child(map_stage)
	_map_stage_ref = map_stage

	# Smooth HD-2D Cartographic Map TextureRect (swaps seamlessly between Basin & Fusion Archipelago!)
	_map_bg_rect = TextureRect.new()
	_map_bg_rect.name = "CartographicMapBackdrop"
	_map_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_bg_rect.texture = fusion_backdrop_texture if _active_region_id == "fusion_region" else map_backdrop_texture
	_map_bg_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_map_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_bg_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_map_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_bg_rect.visible = (_map_bg_rect.texture != null)
	map_stage.add_child(_map_bg_rect)

	_atlas_canvas = _HoloAtlasCanvas.new()
	_atlas_canvas.name = "HoloAtlasCanvas"
	_atlas_canvas.owner_popup = self
	_atlas_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_stage.add_child(_atlas_canvas)

	_build_roamer_tooltip_card(map_stage)

	# Right-Hand Carved-Bronze Location Inspector Sidebar
	var side_panel := PanelContainer.new()
	side_panel.name = "ZoneSidebar"
	side_panel.custom_minimum_size = Vector2(154.0, 0.0)
	side_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	side_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 6.0, 5.0, 6.0, 5.0))
	split.add_child(side_panel)

	var side_v := VBoxContainer.new()
	side_v.add_theme_constant_override("separation", 2)
	side_panel.add_child(side_v)

	_zone_name_lbl = Label.new()
	_zone_name_lbl.name = "ZoneNameLabel"
	_zone_name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_title_label(_zone_name_lbl, 8, COL_AMBER_BRIGHT)
	side_v.add_child(_zone_name_lbl)

	_zone_subtitle_lbl = Label.new()
	_zone_subtitle_lbl.name = "ZoneSubtitleLabel"
	_zone_subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_body_label(_zone_subtitle_lbl, 6, COL_SAND_MUTED)
	side_v.add_child(_zone_subtitle_lbl)

	var badge_row := HBoxContainer.new()
	badge_row.name = "EraAndTierRow"
	badge_row.add_theme_constant_override("separation", 2)
	side_v.add_child(badge_row)

	_era_pill = PanelContainer.new()
	_era_pill.name = "EraBadgePill"
	_era_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var era_hb := HBoxContainer.new()
	era_hb.add_theme_constant_override("separation", 2)
	era_hb.alignment = BoxContainer.ALIGNMENT_BEGIN
	_era_pill.add_child(era_hb)
	_era_pill_icon = TextureRect.new()
	_era_pill_icon.texture = _get_mini_icon("triassic", ERA_COLORS["Triassic"] as Color)
	_era_pill_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_era_pill_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_era_pill_icon.custom_minimum_size = Vector2(7.0, 7.0)
	era_hb.add_child(_era_pill_icon)
	_era_pill_lbl = Label.new()
	_style_title_label(_era_pill_lbl, 5, Color.WHITE)
	era_hb.add_child(_era_pill_lbl)
	badge_row.add_child(_era_pill)

	_tier_pill = PanelContainer.new()
	_tier_pill.name = "TierBadgePill"
	_tier_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tier_pill_lbl = Label.new()
	_tier_pill_lbl.clip_text = true
	_style_title_label(_tier_pill_lbl, 5, COL_AMBER_BRIGHT)
	_tier_pill.add_child(_tier_pill_lbl)
	badge_row.add_child(_tier_pill)

	# Framed Pixel-Art Biome Preview Thumbnail (Carved-Bronze Bezel)
	_biome_preview_frame = PanelContainer.new()
	_biome_preview_frame.name = "BiomePreviewFrame"
	_biome_preview_frame.custom_minimum_size = Vector2(0.0, 32.0)
	_biome_preview_frame.clip_contents = true
	_biome_preview_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_biome_preview_frame.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_amber", 2.0, 2.0, 2.0, 2.0))
	side_v.add_child(_biome_preview_frame)

	_biome_preview_rect = TextureRect.new()
	_biome_preview_rect.name = "BiomePreviewThumbnail"
	_biome_preview_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_biome_preview_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_biome_preview_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_biome_preview_rect.custom_minimum_size = Vector2(134.0, 28.0)
	_biome_preview_frame.add_child(_biome_preview_rect)

	_desc_lbl = Label.new()
	_desc_lbl.name = "ZoneDescLabel"
	_desc_lbl.visible = false
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_body_label(_desc_lbl, 6, COL_IVORY)
	side_v.add_child(_desc_lbl)

	# Bulleted FACILITIES list inside a carved recessed stone card
	var fac_card := PanelContainer.new()
	fac_card.name = "FacilitiesCard"
	fac_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fac_card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 3.0, 5.0, 3.0))
	side_v.add_child(fac_card)

	var fac_v := VBoxContainer.new()
	fac_v.add_theme_constant_override("separation", 0)
	fac_card.add_child(fac_v)

	_facilities_hdr = Label.new()
	_facilities_hdr.text = "FACILITIES"
	_style_title_label(_facilities_hdr, 6, COL_AMBER_GOLD)
	fac_v.add_child(_facilities_hdr)

	_facilities_row = VBoxContainer.new()
	_facilities_row.name = "FacilityPillsRow"
	_facilities_row.add_theme_constant_override("separation", 0)
	fac_v.add_child(_facilities_row)

	_routes_pill = PanelContainer.new()
	_routes_pill.name = "RoutesStripPanel"
	_routes_pill.visible = false
	_routes_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_routes_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 4.0, 1.5, 4.0, 1.5))
	_routes_lbl = Label.new()
	_routes_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_body_label(_routes_lbl, 5, Color("#D6C39A"))
	_routes_pill.add_child(_routes_lbl)
	side_v.add_child(_routes_pill)

	# Dedicated Warden / Warden Trial Status Card with Framed Warden Portrait!
	_trial_card = PanelContainer.new()
	_trial_card.name = "WardenTrialCard"
	_trial_card.visible = false
	var t_hb := HBoxContainer.new()
	t_hb.add_theme_constant_override("separation", 4)
	t_hb.alignment = BoxContainer.ALIGNMENT_BEGIN
	_trial_card.add_child(t_hb)

	_trial_portrait_frame = PanelContainer.new()
	_trial_portrait_frame.name = "WardenPortraitFrame"
	_trial_portrait_frame.custom_minimum_size = Vector2(20.0, 20.0)
	_trial_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_trial_portrait_frame.clip_contents = true
	t_hb.add_child(_trial_portrait_frame)

	_trial_portrait_rect = TextureRect.new()
	_trial_portrait_rect.name = "WardenPortraitIcon"
	_trial_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_trial_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_trial_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_trial_portrait_rect.custom_minimum_size = Vector2(18.0, 18.0)
	_trial_portrait_frame.add_child(_trial_portrait_rect)

	var t_info := VBoxContainer.new()
	t_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t_info.add_theme_constant_override("separation", 0)
	t_hb.add_child(t_info)

	_trial_lbl = Label.new()
	_trial_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trial_lbl.clip_text = true
	_style_title_label(_trial_lbl, 6, COL_AMBER_BRIGHT)
	t_info.add_child(_trial_lbl)

	var t_status_row := HBoxContainer.new()
	t_status_row.add_theme_constant_override("separation", 2)
	t_info.add_child(t_status_row)

	_trial_status_icon = TextureRect.new()
	_trial_status_icon.texture = _get_mini_icon("star", Color("#FFE066"))
	_trial_status_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_trial_status_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_trial_status_icon.custom_minimum_size = Vector2(7.0, 7.0)
	t_status_row.add_child(_trial_status_icon)

	_trial_status_lbl = Label.new()
	_trial_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trial_status_lbl.clip_text = true
	_style_body_label(_trial_status_lbl, 6, Color("#90EC9E"))
	t_status_row.add_child(_trial_status_lbl)

	_trial_spec_lbl = Label.new()
	_trial_spec_lbl.visible = false
	_style_body_label(_trial_spec_lbl, 6, COL_SAND_MUTED)
	t_info.add_child(_trial_spec_lbl)

	_trial_badge_panel = PanelContainer.new()
	_trial_badge_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_trial_badge_lbl = Label.new()
	_style_title_label(_trial_badge_lbl, 6, COL_AMBER_BRIGHT)
	_trial_badge_panel.add_child(_trial_badge_lbl)
	t_hb.add_child(_trial_badge_panel)
	side_v.add_child(_trial_card)

	_outbreak_card = PanelContainer.new()
	_outbreak_card.name = "OutbreakCard"
	_outbreak_card.visible = false
	_outbreak_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_outbreak_card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 7.0, 2.0, 7.0, 2.0))
	_outbreak_lbl = Label.new()
	_outbreak_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_body_label(_outbreak_lbl, 6, Color("#FFD8A8"))
	_outbreak_card.add_child(_outbreak_lbl)
	side_v.add_child(_outbreak_card)

	_objective_card = PanelContainer.new()
	_objective_card.name = "StoryObjectiveCard"
	_objective_card.visible = false
	_objective_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_objective_card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 7.0, 1.5, 7.0, 1.5))
	_objective_lbl = Label.new()
	_objective_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective_lbl.max_lines_visible = 2
	_objective_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_body_label(_objective_lbl, 5, COL_AMBER_BRIGHT)
	_objective_card.add_child(_objective_lbl)
	side_v.add_child(_objective_card)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_v.add_child(spacer)

	_ptero_status_pill = PanelContainer.new()
	_ptero_status_pill.name = "PteroTaxiStatusPill"
	_ptero_status_pill.visible = false
	_ptero_status_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ptero_status_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 1.5, 5.0, 1.5))
	var p_hb := HBoxContainer.new()
	p_hb.alignment = BoxContainer.ALIGNMENT_BEGIN
	p_hb.add_theme_constant_override("separation", 4)
	_ptero_status_pill.add_child(p_hb)

	_ptero_status_icon = TextureRect.new()
	_ptero_status_icon.texture = _get_mini_icon("ptero", COL_AMBER_GOLD)
	_ptero_status_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ptero_status_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_ptero_status_icon.custom_minimum_size = Vector2(7.0, 7.0)
	p_hb.add_child(_ptero_status_icon)

	_ptero_status_lbl = Label.new()
	_ptero_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ptero_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_style_body_label(_ptero_status_lbl, 6, COL_AMBER_BRIGHT)
	p_hb.add_child(_ptero_status_lbl)
	side_v.add_child(_ptero_status_pill)

	_warp_btn = _make_button("PTERO TAXI  [E]")
	_warp_btn.name = "PteroTaxiActionButton"
	_warp_btn.custom_minimum_size = Vector2(0.0, 17.0)
	# Hide native text drawing so our aligned HBoxContainer pairs the Pterosaur icon cleanly with the CTA label!
	_warp_btn.add_theme_color_override("font_color", Color(0.0, 0.0, 0.0, 0.0))
	_warp_btn.add_theme_color_override("font_hover_color", Color(0.0, 0.0, 0.0, 0.0))
	_warp_btn.add_theme_color_override("font_focus_color", Color(0.0, 0.0, 0.0, 0.0))
	_warp_btn.add_theme_color_override("font_pressed_color", Color(0.0, 0.0, 0.0, 0.0))
	_warp_btn.add_theme_color_override("font_disabled_color", Color(0.0, 0.0, 0.0, 0.0))
	_warp_btn.pressed.connect(open_warp_confirmation)
	side_v.add_child(_warp_btn)

	var warp_margin := MarginContainer.new()
	warp_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	warp_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	warp_margin.add_theme_constant_override("margin_left", 6)
	warp_margin.add_theme_constant_override("margin_right", 6)
	_warp_btn.add_child(warp_margin)

	var warp_hb := HBoxContainer.new()
	warp_hb.name = "PteroTaxiGroupedContent"
	warp_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	warp_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	warp_hb.add_theme_constant_override("separation", 5)
	warp_margin.add_child(warp_hb)

	_warp_btn_icon = TextureRect.new()
	_warp_btn_icon.name = "PteroTaxiIcon"
	_warp_btn_icon.texture = _get_mini_icon("ptero", COL_AMBER_BRIGHT)
	_warp_btn_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_warp_btn_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_warp_btn_icon.custom_minimum_size = Vector2(8.0, 8.0)
	_warp_btn_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	warp_hb.add_child(_warp_btn_icon)

	_warp_btn_lbl = Label.new()
	_warp_btn_lbl.name = "PteroTaxiLabel"
	_warp_btn_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_warp_btn_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_warp_btn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warp_btn_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_warp_btn_lbl.text = "PTERO TAXI  [E]"
	_warp_btn_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_title_label(_warp_btn_lbl, 6, COL_AMBER_BRIGHT)
	warp_hb.add_child(_warp_btn_lbl)

	# 3B. Dedicated Full-Width Carved-Bronze Bottom Legend & Controls Footer Bar (zero rivet overlap!)
	_legend_panel = PanelContainer.new()
	_legend_panel.name = "MapLegendPanel"
	_legend_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_legend_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_legend_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("header_bronze_bar", 10.0, 3.0, 10.0, 4.0))
	vbox.add_child(_legend_panel)

	var leg_row := HBoxContainer.new()
	leg_row.name = "MapLegendRow"
	leg_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	leg_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	leg_row.add_theme_constant_override("separation", 3)
	_legend_panel.add_child(leg_row)

	for item_spec in [
		{ "kind": "leg_starter", "col": Color("#6AD884"), "txt": "Starter" },
		{ "kind": "leg_hub",     "col": Color("#F4A236"), "txt": "Trial" },
		{ "kind": "leg_city",    "col": Color("#FFE07A"), "txt": "City" },
		{ "kind": "leg_league",  "col": Color("#FF6A48"), "txt": "League" },
		{ "kind": "leg_camp",    "col": Color("#6AD87A"), "txt": "Rest" },
		{ "kind": "star",        "col": Color("#FFE474"), "txt": "Champ" },
	]:
		var pair := HBoxContainer.new()
		pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pair.add_theme_constant_override("separation", 2)
		pair.alignment = BoxContainer.ALIGNMENT_BEGIN
		var ic_rect := TextureRect.new()
		ic_rect.texture = _get_mini_icon(str(item_spec["kind"]), item_spec["col"] as Color)
		ic_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic_rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic_rect.custom_minimum_size = Vector2(7.0, 7.0)
		ic_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pair.add_child(ic_rect)
		var l_lbl := Label.new()
		l_lbl.text = str(item_spec["txt"])
		l_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_body_label(l_lbl, 5, Color("#EFE6D2"))
		pair.add_child(l_lbl)
		leg_row.add_child(pair)

	var leg_sp := Control.new()
	leg_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	leg_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	leg_row.add_child(leg_sp)

	var ctrl_lbl := Label.new()
	ctrl_lbl.name = "MapControlsHintLabel"
	ctrl_lbl.text = "[Q/R] ERA · [TAB] MAP · [G] RADAR · [E] TAXI"
	ctrl_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_title_label(ctrl_lbl, 5, COL_AMBER_BRIGHT)
	leg_row.add_child(ctrl_lbl)

	# 4. Inline Pterosaur Taxi Confirmation Modal (Carved Aged-Bronze 9-Slice!)
	_confirm_panel = PanelContainer.new()
	_confirm_panel.name = "WarpConfirmPanel"
	_confirm_panel.visible = false
	_confirm_panel.z_index = 25
	_confirm_panel.position = Vector2(72.0, 82.0)
	_confirm_panel.size = Vector2(240.0, 72.0)
	_confirm_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_confirm_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 8.0, 7.0, 8.0, 7.0))
	root.add_child(_confirm_panel)

	var c_v := VBoxContainer.new()
	c_v.add_theme_constant_override("separation", 6)
	_confirm_panel.add_child(c_v)

	_confirm_title_lbl = Label.new()
	_confirm_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_title_label(_confirm_title_lbl, 8, COL_AMBER_BRIGHT)
	c_v.add_child(_confirm_title_lbl)

	var c_row := HBoxContainer.new()
	c_row.add_theme_constant_override("separation", 8)
	c_v.add_child(c_row)

	_confirm_yes_btn = _make_button("YES — FLY!")
	_confirm_yes_btn.icon = _get_mini_icon("ptero", COL_AMBER_BRIGHT)
	_confirm_yes_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_yes_btn.custom_minimum_size = Vector2(0.0, 18.0)
	_confirm_yes_btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", 6.0, 2.0, 6.0, 2.0))
	_confirm_yes_btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 6.0, 2.0, 6.0, 2.0))
	_confirm_yes_btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 6.0, 2.0, 6.0, 2.0))
	_confirm_yes_btn.add_theme_color_override("font_color", COL_AMBER_BRIGHT)
	_confirm_yes_btn.pressed.connect(execute_fast_travel)
	c_row.add_child(_confirm_yes_btn)

	_confirm_no_btn = _make_button("CANCEL")
	_confirm_no_btn.custom_minimum_size = Vector2(62.0, 18.0)
	MesozoicUIStyle.style_bronze_button(_confirm_no_btn, _title_font, 6, false, false)
	_confirm_no_btn.pressed.connect(cancel_warp_confirmation)
	c_row.add_child(_confirm_no_btn)

	# 5. Fullscreen Warp Flash Overlay
	_warp_flash_rect = ColorRect.new()
	_warp_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_warp_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_warp_flash_rect.color = Color(1.0, 0.80, 0.34, 0.0)
	_warp_flash_rect.z_index = 40
	root.add_child(_warp_flash_rect)


func _make_button(text: String) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(btn, _title_font, 6, false, false)
	return btn


func _make_grouped_button(
	text: String,
	icon_tex: Texture2D,
	font_size: int = 6,
	text_col: Color = COL_IVORY,
	use_title_font: bool = true
) -> Button:
	## Button with centered icon + label tightly grouped together (zero awkward far-left stranded icons).
	var btn := _make_button(text)
	btn.add_theme_color_override("font_color", Color(0.0, 0.0, 0.0, 0.0))
	btn.add_theme_color_override("font_hover_color", Color(0.0, 0.0, 0.0, 0.0))
	btn.add_theme_color_override("font_focus_color", Color(0.0, 0.0, 0.0, 0.0))
	btn.add_theme_color_override("font_pressed_color", Color(0.0, 0.0, 0.0, 0.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.0, 0.0, 0.0, 0.0))

	var hb := HBoxContainer.new()
	hb.name = "GroupedRow"
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 3)
	btn.add_child(hb)

	var ic := TextureRect.new()
	ic.name = "GroupedIcon"
	ic.texture = icon_tex
	ic.visible = (icon_tex != null)
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic.custom_minimum_size = Vector2(7.0, 7.0)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(ic)

	var lbl := Label.new()
	lbl.name = "GroupedLabel"
	lbl.text = text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if use_title_font:
		_style_title_label(lbl, font_size, text_col)
	else:
		_style_body_label(lbl, font_size, text_col)
	hb.add_child(lbl)
	return btn


func _update_grouped_button(btn: Button, text: String, icon_tex: Texture2D, text_col: Color) -> void:
	if not is_instance_valid(btn):
		return
	btn.text = text
	var ic := btn.get_node_or_null("GroupedRow/GroupedIcon") as TextureRect
	if is_instance_valid(ic):
		ic.texture = icon_tex
		ic.visible = (icon_tex != null)
	var lbl := btn.get_node_or_null("GroupedRow/GroupedLabel") as Label
	if is_instance_valid(lbl):
		lbl.text = text
		lbl.add_theme_color_override("font_color", text_col)


func _get_warden_portrait_texture(trial_id: String, warden_name: String) -> Texture2D:
	## Loads a framed portrait cropped tightly on the Warden's face & shoulders (TEXTURE_FILTER_NEAREST).
	var key := trial_id.strip_edges().to_lower()
	if _portrait_cache.has(key):
		return _portrait_cache[key] as Texture2D

	var res_path := ""
	if WARDEN_PORTRAIT_PATHS.has(key):
		res_path = str(WARDEN_PORTRAIT_PATHS[key])
	else:
		var clean_name := warden_name.strip_edges().to_lower()
		for k in WARDEN_PORTRAIT_PATHS.keys():
			if clean_name.contains(str(k)):
				res_path = str(WARDEN_PORTRAIT_PATHS[k])
				break

	if not res_path.is_empty() and ResourceLoader.exists(res_path):
		var raw_tex := ResourceLoader.load(res_path) as Texture2D
		if raw_tex != null:
			var sz := raw_tex.get_size()
			# Crop tightly to head & upper chest (heroic RPG bust framing inside the 24x24 bronze frame!)
			if sz.x >= 80.0 and sz.y >= 80.0:
				var atlas := AtlasTexture.new()
				atlas.atlas = raw_tex
				atlas.region = Rect2(14.0, 2.0, sz.x - 28.0, sz.y - 28.0)
				_portrait_cache[key] = atlas
				return atlas
			_portrait_cache[key] = raw_tex
			return raw_tex
	_portrait_cache[key] = null
	return null


func _get_trial_crest_badge_texture(trial_num: int, tint: Color) -> ImageTexture:
	var cache_key := "trial_emblem_%d_%s" % [trial_num, tint.to_html(false)]
	if _icon_cache.has(cache_key):
		return _icon_cache[cache_key] as ImageTexture
	# Reuse authentic 24x24 pixel-art Apex Crest from TrophyCrestArt when available!
	var art_script: GDScript = load("res://ui/trophy_crest_art.gd") as GDScript
	if art_script != null and art_script.has_method("get_crest_texture"):
		var tex: Variant = art_script.call("get_crest_texture", clampi(trial_num - 1, 0, 7), true)
		if tex is ImageTexture:
			_icon_cache[cache_key] = tex
			return tex as ImageTexture
	return _get_mini_icon("trial_crest", tint)


func _get_biome_preview_texture(zone_id: String, era_str: String) -> ImageTexture:
	## Renders a crisp 134x28 TEXTURE_FILTER_NEAREST miniature biome diorama composited with actual modular town landmarks!
	var key := "%s_%s" % [zone_id.strip_edges().to_lower(), era_str.strip_edges().to_lower()]
	if _biome_thumb_cache.has(key):
		return _biome_thumb_cache[key] as ImageTexture

	var w: int = 134
	var h: int = 28
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)

	# Per-settlement biome palette & signature modular building miniatures
	var spec: Dictionary = {
		"sky_top": Color("#20344C"), "sky_mid": Color("#466E84"), "sky_low": Color("#8AA89C"),
		"hill": Color("#2A4A38"), "ground": Color("#466D3E"), "path": Color("#8F7350"),
		"water": Color(0, 0, 0, 0), "accent": Color("#F4A236"),
		"buildings": ["res://assets/buildings/bw2_paleo_lab.png", "res://assets/buildings/modular/route_campfire_cabin.png"],
	}
	match zone_id:
		"fernhollow":
			spec = {
				"sky_top": Color("#245278"), "sky_mid": Color("#4D8EA8"), "sky_low": Color("#9AD0C2"),
				"hill": Color("#2D663E"), "ground": Color("#4A8A44"), "path": Color("#B8986A"),
				"water": Color("#2E84A4"), "accent": Color("#FFBA48"),
				"buildings": ["res://assets/buildings/bw2_paleo_lab.png", "res://assets/buildings/bw2_player_house.png"],
			}
		"basalt_haven":
			spec = {
				"sky_top": Color("#283E62"), "sky_mid": Color("#646E8A"), "sky_low": Color("#D89E68"),
				"hill": Color("#3A3844"), "ground": Color("#665B4C"), "path": Color("#9A8466"),
				"water": Color("#286B8C"), "accent": Color("#FF983A"),
				"buildings": ["res://assets/buildings/modular/apricorn_smithy.png", "res://assets/buildings/modular/ferry_dock.png"],
			}
		"ochrebasin":
			spec = {
				"sky_top": Color("#3B3452"), "sky_mid": Color("#8C5D44"), "sky_low": Color("#DDA05C"),
				"hill": Color("#6E442A"), "ground": Color("#A06E42"), "path": Color("#C99E68"),
				"water": Color(0, 0, 0, 0), "accent": Color("#F4A236"),
				"buildings": ["res://assets/buildings/bw2_caldera_gym.png", "res://assets/buildings/modular/excavation_guildhouse.png"],
			}
		"sparkcrag", "sparkcrag_city":
			spec = {
				"sky_top": Color("#191D38"), "sky_mid": Color("#2E3864"), "sky_low": Color("#5C6A96"),
				"hill": Color("#2A2F44"), "ground": Color("#494E5C"), "path": Color("#767D8A"),
				"water": Color(0, 0, 0, 0), "accent": Color("#66E2FF"),
				"buildings": ["res://assets/buildings/modular/arena_storm_glass.png", "res://assets/buildings/modular/battle_dojo.png"],
			}
		"ashcradle":
			spec = {
				"sky_top": Color("#2C1B26"), "sky_mid": Color("#6A322B"), "sky_low": Color("#C66A38"),
				"hill": Color("#422826"), "ground": Color("#5D423A"), "path": Color("#8A6B58"),
				"water": Color("#58B4C6"), "accent": Color("#FF7A28"),
				"buildings": ["res://assets/buildings/bw2_caldera_gym.png", "res://assets/buildings/modular/medbay_mart_combo.png"],
			}
		"bogstilt":
			spec = {
				"sky_top": Color("#1E383C"), "sky_mid": Color("#38645C"), "sky_low": Color("#76A488"),
				"hill": Color("#224634"), "ground": Color("#385A3A"), "path": Color("#786246"),
				"water": Color("#2C645E"), "accent": Color("#7EE892"),
				"buildings": ["res://assets/buildings/modular/arena_mire.png", "res://assets/buildings/modular/stilt_house.png"],
			}
		"tideglass_cove":
			spec = {
				"sky_top": Color("#1D527C"), "sky_mid": Color("#3A8CB0"), "sky_low": Color("#8AD6DE"),
				"hill": Color("#2B6A64"), "ground": Color("#C9B080"), "path": Color("#E0CA9C"),
				"water": Color("#2488AA"), "accent": Color("#6AE8FF"),
				"buildings": ["res://assets/buildings/modular/arena_reef.png", "res://assets/buildings/modular/maritime_museum.png"],
			}
		"frosthearth":
			spec = {
				"sky_top": Color("#1B2B4A"), "sky_mid": Color("#44648C"), "sky_low": Color("#9EC2D8"),
				"hill": Color("#5A7894"), "ground": Color("#C4D8E4"), "path": Color("#8A9EB0"),
				"water": Color("#529AC0"), "accent": Color("#A8F0FF"),
				"buildings": ["res://assets/buildings/modular/arena_glacier.png", "res://assets/buildings/modular/thermal_longhouse.png"],
			}
		"cycad_spire":
			spec = {
				"sky_top": Color("#1C4442"), "sky_mid": Color("#387A5C"), "sky_low": Color("#84BE7E"),
				"hill": Color("#1D4E2E"), "ground": Color("#326E38"), "path": Color("#8E7248"),
				"water": Color(0, 0, 0, 0), "accent": Color("#9CF066"),
				"buildings": ["res://assets/buildings/modular/arena_canopy.png", "res://assets/buildings/modular/fuse_crucible_lab.png"],
			}
		"drakeperch":
			spec = {
				"sky_top": Color("#2E1924"), "sky_mid": Color("#743234"), "sky_low": Color("#CE7648"),
				"hill": Color("#4E2626"), "ground": Color("#784434"), "path": Color("#A66C50"),
				"water": Color(0, 0, 0, 0), "accent": Color("#FF8C38"),
				"buildings": ["res://assets/buildings/modular/arena_apex.png", "res://assets/buildings/modular/citadel_house.png"],
			}
		"rimwatch_camp":
			spec = {
				"sky_top": Color("#1C1828"), "sky_mid": Color("#4A2B36"), "sky_low": Color("#A45234"),
				"hill": Color("#2E2228"), "ground": Color("#463838"), "path": Color("#786054"),
				"water": Color(0, 0, 0, 0), "accent": Color("#FFB844"),
				"buildings": ["res://assets/buildings/modular/battle_tower.png", "res://assets/buildings/modular/tournament_tent.png"],
			}
		"geyserwind_hall":
			spec = {
				"sky_top": Color("#24121C"), "sky_mid": Color("#682422"), "sky_low": Color("#E06A28"),
				"hill": Color("#361C1E"), "ground": Color("#4A2D2A"), "path": Color("#9E6B40"),
				"water": Color("#E85820"), "accent": Color("#FFE066"),
				"buildings": ["res://assets/buildings/modular/geyserwind_hall.png"],
			}
		"amberlink_hub":
			spec = {
				"sky_top": Color("#14223C"), "sky_mid": Color("#28466E"), "sky_low": Color("#5C8AB0"),
				"hill": Color("#24344C"), "ground": Color("#464C5A"), "path": Color("#8A8472"),
				"water": Color("#3294BE"), "accent": Color("#6CE6FF"),
				"buildings": ["res://assets/buildings/modular/arena_storm_glass.png", "res://assets/buildings/modular/maritime_museum.png"],
			}
		"drakeperch_summit":
			spec = {
				"sky_top": Color("#1A1328"), "sky_mid": Color("#4A263C"), "sky_low": Color("#B86246"),
				"hill": Color("#341E2A"), "ground": Color("#543A3A"), "path": Color("#967458"),
				"water": Color(0, 0, 0, 0), "accent": Color("#FFD664"),
				"buildings": ["res://assets/buildings/modular/battle_tower.png", "res://assets/buildings/modular/battle_dojo.png"],
			}
		"splice_port":
			spec = {
				"sky_top": Color("#18365C"), "sky_mid": Color("#3A6E94"), "sky_low": Color("#DF9E64"),
				"hill": Color("#32584A"), "ground": Color("#B89868"), "path": Color("#D4BA88"),
				"water": Color("#2688AE"), "accent": Color("#FFCC56"),
				"buildings": ["res://assets/buildings/modular/fuse_crucible_lab.png", "res://assets/buildings/modular/ferry_dock.png"],
			}
		"prism_shoreline":
			spec = {
				"sky_top": Color("#144668"), "sky_mid": Color("#2C86A4"), "sky_low": Color("#86E2DC"),
				"hill": Color("#22686A"), "ground": Color("#D2BE8A"), "path": Color("#E6D6A8"),
				"water": Color("#28B0C4"), "accent": Color("#78F8FF"),
				"buildings": ["res://assets/buildings/modular/arena_reef.png", "res://assets/buildings/modular/ferry_dock.png"],
			}
		"caldera_arch":
			spec = {
				"sky_top": Color("#221118"), "sky_mid": Color("#5C201C"), "sky_low": Color("#C85624"),
				"hill": Color("#321A18"), "ground": Color("#422824"), "path": Color("#7A4E3C"),
				"water": Color("#F0621E"), "accent": Color("#FFA838"),
				"buildings": ["res://assets/buildings/bw2_caldera_gym.png", "res://assets/buildings/modular/excavation_guildhouse.png"],
			}
		"helix_atoll":
			spec = {
				"sky_top": Color("#143638"), "sky_mid": Color("#2B6A56"), "sky_low": Color("#78C480"),
				"hill": Color("#184830"), "ground": Color("#2B683A"), "path": Color("#8A744C"),
				"water": Color("#2E9084"), "accent": Color("#A4F872"),
				"buildings": ["res://assets/buildings/modular/canopy_treehouse.png", "res://assets/buildings/modular/fuse_crucible_lab.png"],
			}
		"umbra_crypt":
			spec = {
				"sky_top": Color("#10142A"), "sky_mid": Color("#242C56"), "sky_low": Color("#4E669E"),
				"hill": Color("#1E243C"), "ground": Color("#32384C"), "path": Color("#626C86"),
				"water": Color("#26426C"), "accent": Color("#72F0FF"),
				"buildings": ["res://assets/buildings/modular/arena_storm_glass.png", "res://assets/buildings/modular/citadel_house.png"],
			}
		"glacier_vault":
			spec = {
				"sky_top": Color("#0D1834"), "sky_mid": Color("#1F3A68"), "sky_low": Color("#548AB4"),
				"hill": Color("#22385C"), "ground": Color("#2E4A6C"), "path": Color("#5C7C9E"),
				"water": Color("#1C6A96"), "accent": Color("#88E8FF"),
				"buildings": ["res://assets/buildings/modular/arena_glacier.png", "res://assets/buildings/modular/maritime_museum.png"],
			}
		"apex_distortion_spire":
			spec = {
				"sky_top": Color("#160B28"), "sky_mid": Color("#3B1C5C"), "sky_low": Color("#8C489E"),
				"hill": Color("#261438"), "ground": Color("#38244A"), "path": Color("#7A588C"),
				"water": Color("#5C328A"), "accent": Color("#FFD868"),
				"buildings": ["res://assets/buildings/modular/geyserwind_hall.png", "res://assets/buildings/modular/arena_apex.png"],
			}
		"rest_house":
			spec = {
				"sky_top": Color("#1D2E42"), "sky_mid": Color("#3B5C6E"), "sky_low": Color("#8EA892"),
				"hill": Color("#244430"), "ground": Color("#3E623A"), "path": Color("#8E724C"),
				"water": Color(0, 0, 0, 0), "accent": Color("#FF9C38"),
				"buildings": ["res://assets/buildings/modular/route_campfire_cabin.png", "res://assets/buildings/modular/supply_tent.png"],
			}

	var sky_top: Color = spec["sky_top"] as Color
	var sky_mid: Color = spec["sky_mid"] as Color
	var sky_low: Color = spec["sky_low"] as Color
	var hill_c: Color = spec["hill"] as Color
	var ground_c: Color = spec["ground"] as Color
	var path_c: Color = spec["path"] as Color
	var water_c: Color = spec["water"] as Color
	var accent_c: Color = spec["accent"] as Color

	# 1. Crisp 3-band pixel sky
	for y in range(18):
		var c := sky_top if y < 6 else (sky_mid if y < 12 else sky_low)
		for x in range(w):
			img.set_pixel(x, y, c)

	# 2. Distant caldera volcano silhouette + rolling ridges
	for x in range(w):
		var ridge_h := int(roundf(6.0 + sin(float(x) * 0.075) * 2.5 + cos(float(x) * 0.16) * 1.4))
		# Subtle central volcano peak in background
		var vx := absf(float(x) - 66.0)
		if vx < 22.0:
			var peak := int(roundf(12.0 - vx * 0.42))
			if vx < 3.5:
				peak -= 1
			ridge_h = maxi(ridge_h, peak)
		var top_y := clampi(18 - ridge_h, 3, 17)
		for y in range(top_y, 18):
			img.set_pixel(x, y, hill_c if y > top_y else hill_c.lightened(0.12))
		if vx < 3.0 and (zone_id == "geyserwind_hall" or zone_id == "ashcradle" or zone_id == "rimwatch_camp"):
			img.set_pixel(x, top_y, accent_c)

	# 3. Foreground biome terrain, optional coastal water strip, and cobblestone road
	for y in range(18, h):
		for x in range(w):
			var c := ground_c if y < 25 else ground_c.darkened(0.14)
			if water_c.a > 0.1 and (y >= 24 or (zone_id == "tideglass_cove" and x > 92 and y >= 20)):
				c = water_c if ((x + y * 3) % 11 != 0) else water_c.lightened(0.28)
			elif y >= 22 and y <= 24:
				c = path_c if ((x + y) % 5 != 0) else path_c.darkened(0.10)
			img.set_pixel(x, y, c)

	# 4. Composite 1-2 crisp nearest-neighbor miniatures of actual modular town buildings!
	var b_paths: Array = spec.get("buildings", []) as Array
	var anchors_x: Array = [44, 92] if b_paths.size() >= 2 else [67]
	for bi in range(mini(b_paths.size(), 2)):
		var bpath := str(b_paths[bi])
		if not ResourceLoader.exists(bpath):
			continue
		var btex := ResourceLoader.load(bpath) as Texture2D
		if btex == null:
			continue
		var bimg := btex.get_image()
		if bimg == null or bimg.is_empty():
			continue
		if bimg.get_format() != Image.FORMAT_RGBA8:
			bimg.convert(Image.FORMAT_RGBA8)
		var target_h := 22 if b_paths.size() == 1 else 20
		var scale_f := float(target_h) / maxf(1.0, float(bimg.get_height()))
		var target_w := clampi(int(roundf(float(bimg.get_width()) * scale_f)), 14, 46)
		bimg.resize(target_w, target_h, Image.INTERPOLATE_NEAREST)
		var dst_x := clampi(int(anchors_x[bi]) - target_w / 2, 4, w - target_w - 4)
		var dst_y := clampi(24 - target_h, 1, h - target_h)
		# Soft ground contact shadow strip
		for sx in range(dst_x + 2, mini(w - 1, dst_x + target_w - 2)):
			var sc := img.get_pixel(sx, mini(h - 1, dst_y + target_h))
			img.set_pixel(sx, mini(h - 1, dst_y + target_h), sc.darkened(0.38))
		img.blend_rect(bimg, Rect2i(0, 0, target_w, target_h), Vector2i(dst_x, dst_y))

	# 5. Subtle pixel atmospheric glints (embers / snow / sparkles)
	for si in range(5):
		var sx := (17 + si * 26) % (w - 4)
		var sy := 3 + (si * 3) % 7
		img.set_pixel(sx, sy, accent_c.lightened(0.25))

	var out_tex := ImageTexture.create_from_image(img)
	_biome_thumb_cache[key] = out_tex
	return out_tex


func _draw_panel_rivets(panel: Control, rivet_col: Color) -> void:
	if not is_instance_valid(panel):
		return
	var w := panel.size.x
	var h := panel.size.y
	if w < 16.0 or h < 16.0:
		return
	# Subtle hammered-bronze top highlight along outer bevel + 4 crisp amber corner rivets
	panel.draw_line(Vector2(3.0, 1.5), Vector2(w - 3.0, 1.5), Color(1.0, 0.90, 0.64, 0.36), 1.0)
	var rc := Color(rivet_col.r, rivet_col.g, rivet_col.b, 0.85)
	for pt in [
		Vector2(2.0, 2.0),
		Vector2(w - 4.0, 2.0),
		Vector2(2.0, h - 4.0),
		Vector2(w - 4.0, h - 4.0),
	]:
		panel.draw_rect(Rect2(pt, Vector2(2.0, 2.0)), rc)
		panel.draw_rect(Rect2(pt, Vector2(1.0, 1.0)), COL_AMBER_BRIGHT)


func _make_bevel_style(bg: Color, border: Color, border_w: int, radius: int, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.anti_aliasing = false
	s.border_width_left = border_w
	s.border_width_top = border_w
	s.border_width_right = border_w
	s.border_width_bottom = border_w + (1 if border_w == 1 else 0)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	s.shadow_color = Color(0.0, 0.0, 0.0, 0.36)
	s.shadow_size = 1
	s.shadow_offset = Vector2(0.0, 1.0)
	return s


func _style_title_label(lbl: Label, size: int, color: Color) -> void:
	if _title_font != null:
		lbl.add_theme_font_override("font", _title_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_shadow_color", Color(0.03, 0.03, 0.05, 0.85))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)


func _style_body_label(lbl: Label, size: int, color: Color) -> void:
	if _body_font != null:
		lbl.add_theme_font_override("font", _body_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)


func _facility_accent_color(tag: String) -> Color:
	match tag:
		"MED", "SPRINGS", "SHRINE":
			return Color("#F06256")
		"MART", "RELICS":
			return Color("#4CB8F0")
		"BOX", "FERRY":
			return Color("#58D8E8")
		"TRIAL", "LEAGUE", "ACCORD":
			return Color("#FFB84D")
		"BOARD", "MUSEUM", "COUNCIL", "FOSSILS":
			return Color("#E8C068")
		"LAB", "HERBS":
			return Color("#7CE080")
		"DOJO", "TOWER", "TOURNEY", "LODGE":
			return Color("#F08844")
		"CRUCIBLE":
			return Color("#C67AF4")
		"EXCAVATION", "SMITHY", "TUTOR", "WHEELWORKS", "GENERATOR":
			return Color("#E89E3C")
		"CAMP", "WILD", "GROTTO", "CHEF", "HOUSES", "LONGHOUSE":
			return Color("#62CC72")
		_:
			return COL_AMBER_GOLD


func _get_mini_icon(kind: String, tint: Color) -> ImageTexture:
	var cache_key := "%s_%s" % [kind, tint.to_html(false)]
	if _icon_cache.has(cache_key):
		return _icon_cache[cache_key] as ImageTexture

	var w: int = 7
	var h: int = 7
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hi := tint.lightened(0.28)
	var dk := tint.darkened(0.45)

	var plot := func(pts: Array, c: Color) -> void:
		for p in pts:
			var px := int(p[0])
			var py := int(p[1])
			if px >= 0 and px < w and py >= 0 and py < h:
				img.set_pixel(px, py, c)

	match kind:
		"ammonite":
			plot.call([[2,0],[3,0],[4,0],[1,1],[5,1],[0,2],[0,3],[0,4],[1,5],[2,6],[3,6],[4,6],[5,5],[6,4],[6,3],[5,2],[4,2],[3,2],[2,3],[2,4],[3,4],[4,4]], tint)
			plot.call([[3,3]], hi)
		"all":
			plot.call([[3,0],[2,1],[3,1],[4,1],[1,2],[3,2],[5,2],[0,3],[1,3],[2,3],[3,3],[4,3],[5,3],[6,3],[1,4],[3,4],[5,4],[2,5],[3,5],[4,5],[3,6]], tint)
			plot.call([[3,3]], hi)
		"triassic":
			plot.call([[3,0],[2,1],[3,1],[4,2],[2,2],[1,3],[2,3],[3,3],[4,3],[5,3],[1,4],[2,4],[4,4],[5,4],[2,5],[3,5],[4,5],[3,6]], tint)
			plot.call([[3,4],[3,5]], hi)
		"jurassic":
			plot.call([[5,0],[4,1],[5,1],[3,2],[4,2],[5,2],[2,3],[3,3],[4,3],[1,4],[2,4],[3,4],[1,5],[2,5],[0,6]], tint)
			plot.call([[4,1],[3,2],[2,3]], hi)
		"cretaceous":
			plot.call([[4,0],[3,1],[4,1],[2,2],[3,2],[1,3],[2,3],[3,3],[4,3],[5,3],[3,4],[4,4],[2,5],[3,5],[2,6]], tint)
			plot.call([[3,3]], hi)
		"close":
			plot.call([[1,1],[5,1],[2,2],[4,2],[3,3],[2,4],[4,4],[1,5],[5,5]], tint)
		"basin":
			plot.call([[3,0],[2,1],[4,1],[1,2],[2,2],[3,2],[4,2],[5,2],[0,3],[3,3],[6,3],[1,4],[2,4],[3,4],[4,4],[5,4],[2,5],[4,5],[3,6]], tint)
			plot.call([[3,2],[3,3]], hi)
		"lock":
			plot.call([[2,0],[3,0],[4,0],[1,1],[5,1],[1,2],[5,2]], hi)
			plot.call([[1,3],[2,3],[3,3],[4,3],[5,3],[1,4],[2,4],[3,4],[4,4],[5,4],[1,5],[2,5],[3,5],[4,5],[5,5],[1,6],[2,6],[3,6],[4,6],[5,6]], tint)
			plot.call([[3,4],[3,5]], dk)
		"fusion":
			plot.call([[2,0],[2,1],[0,2],[1,2],[2,2],[3,2],[4,2],[2,3],[2,4],[5,2],[5,3],[4,4],[5,4],[6,4],[5,5],[5,6]], tint)
			plot.call([[2,2],[5,4]], hi)
		"ptero":
			# Crisp winged Pterosaur silhouette!
			plot.call([[0,2],[1,2],[1,3],[2,3],[3,3],[4,3],[5,3],[5,2],[6,2],[2,4],[3,4],[4,4],[3,2],[3,1],[3,5]], tint)
			plot.call([[0,2],[6,2],[3,1],[3,3]], hi)
		"trial_crest":
			plot.call([[1,0],[2,0],[3,0],[4,0],[5,0],[1,1],[5,1],[1,2],[2,2],[3,2],[4,2],[5,2],[1,3],[2,3],[3,3],[4,3],[5,3],[2,4],[3,4],[4,4],[2,5],[3,5],[4,5],[3,6]], tint)
			plot.call([[3,1],[2,2],[3,2],[4,2],[3,3]], hi)
		"fac_med":
			# Classic mini red-white Poké Ball / Healing Cross icon
			plot.call([[2,0],[3,0],[4,0],[1,1],[2,1],[3,1],[4,1],[5,1],[1,2],[2,2],[3,2],[4,2],[5,2]], Color("#EA4236"))
			plot.call([[1,3],[2,3],[4,3],[5,3]], Color("#1A1C24"))
			plot.call([[3,3]], Color("#FFF8E0"))
			plot.call([[1,4],[2,4],[3,4],[4,4],[5,4],[2,5],[3,5],[4,5]], Color("#F4F0E8"))
		"fac_mart":
			plot.call([[2,0],[3,0],[4,0],[1,1],[5,1],[1,2],[2,2],[3,2],[4,2],[5,2],[1,3],[2,3],[3,3],[4,3],[5,3],[1,4],[2,4],[3,4],[4,4],[5,4],[1,5],[2,5],[3,5],[4,5],[5,5]], tint)
			plot.call([[3,3],[3,4]], hi)
		"fac_box":
			plot.call([[1,1],[2,1],[3,1],[4,1],[5,1],[1,2],[5,2],[1,3],[5,3],[1,4],[2,4],[3,4],[4,4],[5,4],[2,5],[3,5],[4,5]], tint)
			plot.call([[2,2],[3,2],[4,2],[2,3],[3,3],[4,3]], hi)
		"fac_trial":
			plot.call([[3,0],[2,1],[3,1],[4,1],[1,2],[2,2],[3,2],[4,2],[5,2],[1,3],[2,3],[3,3],[4,3],[5,3],[2,4],[3,4],[4,4],[1,5],[2,5],[3,5],[4,5],[5,5]], tint)
			plot.call([[3,1],[3,2]], hi)
		"fac_board":
			plot.call([[1,0],[2,0],[3,0],[4,0],[5,0],[1,1],[1,2],[1,3],[1,4],[1,5],[5,1],[5,2],[5,3],[5,4],[5,5],[1,6],[2,6],[3,6],[4,6],[5,6]], tint)
			plot.call([[2,2],[3,2],[4,2],[2,4],[3,4]], hi)
		"fac_camp":
			plot.call([[3,1],[2,2],[3,2],[4,2],[1,3],[2,3],[4,3],[5,3],[0,4],[1,4],[5,4],[6,4],[0,5],[1,5],[5,5],[6,5]], tint)
			plot.call([[3,4],[3,5]], Color("#FFA838"))
		"fac_ferry":
			plot.call([[3,0],[3,1],[4,1],[3,2],[4,2],[5,2],[3,3],[1,4],[2,4],[3,4],[4,4],[5,4],[2,5],[3,5],[4,5]], tint)
			plot.call([[3,1],[4,2]], hi)
		"fac_dojo", "fac_tourney", "fac_lodge":
			plot.call([[1,1],[5,1],[2,2],[4,2],[3,3],[2,4],[4,4],[1,5],[5,5],[3,1],[3,2]], tint)
			plot.call([[3,3]], hi)
		"fac_crucible":
			plot.call([[2,0],[4,0],[1,1],[5,1],[2,2],[3,2],[4,2],[1,3],[3,3],[5,3],[2,4],[3,4],[4,4],[1,5],[5,5],[2,6],[4,6]], tint)
			plot.call([[3,2],[3,3],[3,4]], hi)
		"fac_excavation", "fac_fossils":
			plot.call([[1,1],[2,1],[3,1],[4,1],[5,1],[2,2],[4,2],[3,3],[3,4],[3,5],[2,6],[3,6]], tint)
			plot.call([[2,1],[3,1],[4,1]], hi)
		"fac_tower", "fac_league":
			plot.call([[1,0],[3,0],[5,0],[1,1],[2,1],[3,1],[4,1],[5,1],[2,2],[3,2],[4,2],[2,3],[3,3],[4,3],[2,4],[3,4],[4,4],[1,5],[2,5],[3,5],[4,5],[5,5]], tint)
			plot.call([[3,1],[3,3]], hi)
		"fac_museum", "fac_council", "fac_accord":
			plot.call([[3,0],[2,1],[3,1],[4,1],[1,2],[2,2],[3,2],[4,2],[5,2],[1,3],[3,3],[5,3],[1,4],[3,4],[5,4],[1,5],[2,5],[3,5],[4,5],[5,5]], tint)
			plot.call([[3,1],[3,2]], hi)
		"fac_smithy", "fac_tutor", "fac_relics":
			plot.call([[1,2],[2,2],[3,2],[4,2],[5,2],[2,3],[3,3],[4,3],[3,4],[2,5],[3,5],[4,5],[1,6],[2,6],[3,6],[4,6],[5,6]], tint)
			plot.call([[2,2],[3,2],[4,2]], hi)
		"fac_lab", "fac_herbs":
			plot.call([[2,0],[3,0],[4,0],[3,1],[2,2],[3,2],[4,2],[1,3],[2,3],[3,3],[4,3],[5,3],[1,4],[2,4],[3,4],[4,4],[5,4],[2,5],[3,5],[4,5]], tint)
			plot.call([[2,3],[3,4]], hi)
		"fac_chef", "fac_houses", "fac_springs", "fac_shrine", "fac_longhouse", "fac_generator":
			plot.call([[3,0],[2,1],[3,1],[4,1],[1,2],[2,2],[3,2],[4,2],[5,2],[1,3],[1,4],[1,5],[5,3],[5,4],[5,5],[2,5],[3,5],[4,5]], tint)
			plot.call([[3,3],[3,4]], hi)
		"star":
			plot.call([[3,0],[3,1],[2,2],[3,2],[4,2],[0,2],[1,2],[5,2],[6,2],[1,3],[2,3],[3,3],[4,3],[5,3],[2,4],[3,4],[4,4],[1,5],[2,5],[4,5],[5,5],[1,6],[5,6]], tint)
			plot.call([[3,2],[3,3]], hi)
		"leg_starter":
			# Warm emerald-gold hearth-home medallion matching Fernhollow!
			plot.call([[3,0],[2,1],[3,1],[4,1],[1,2],[2,2],[3,2],[4,2],[5,2]], Color("#FFE484"))
			plot.call([[1,3],[2,3],[3,3],[4,3],[5,3],[1,4],[2,4],[3,4],[4,4],[5,4],[2,5],[3,5],[4,5]], tint)
			plot.call([[3,4]], Color("#FFF8D2"))
		"leg_hub":
			# Crisp golden hex matching standard Trial Town nodes!
			plot.call([[2,0],[3,0],[4,0],[1,1],[5,1],[0,2],[6,2],[0,3],[6,3],[0,4],[6,4],[1,5],[5,5],[2,6],[3,6],[4,6]], hi)
			plot.call([[2,1],[3,1],[4,1],[1,2],[2,2],[3,2],[4,2],[5,2],[1,3],[2,3],[3,3],[4,3],[5,3],[1,4],[2,4],[3,4],[4,4],[5,4],[2,5],[3,5],[4,5]], tint)
			plot.call([[3,3]], Color("#FFF8D2"))
		"leg_city":
			# Double-rimmed gilded octagon citadel matching Major Cities!
			plot.call([[1,0],[2,0],[3,0],[4,0],[5,0],[0,1],[6,1],[0,2],[6,2],[0,3],[6,3],[0,4],[6,4],[0,5],[6,5],[1,6],[2,6],[3,6],[4,6],[5,6]], hi)
			plot.call([[1,1],[2,1],[3,1],[4,1],[5,1],[1,2],[5,2],[1,3],[5,3],[1,4],[5,4],[1,5],[2,5],[3,5],[4,5],[5,5]], tint)
			plot.call([[2,2],[3,2],[4,2],[2,3],[3,3],[4,3],[2,4],[3,4],[4,4]], Color("#FFF6CC"))
		"leg_league":
			# Crowned caldera star-diamond matching Endgame / Caldera!
			plot.call([[3,0],[2,1],[3,1],[4,1],[1,2],[2,2],[3,2],[4,2],[5,2],[0,3],[1,3],[2,3],[3,3],[4,3],[5,3],[6,3],[1,4],[2,4],[3,4],[4,4],[5,4],[2,5],[3,5],[4,5],[3,6]], tint)
			plot.call([[3,2],[2,3],[3,3],[4,3],[3,4]], Color("#FFE882"))
		"leg_ferry":
			# Aqua sea-ferry wave & sail icon!
			plot.call([[3,0],[3,1],[4,1],[3,2],[4,2],[5,2],[1,4],[2,4],[3,4],[4,4],[5,4]], Color("#E8FAFF"))
			plot.call([[0,5],[1,5],[2,5],[3,5],[4,5],[5,5],[6,5],[1,6],[3,6],[5,6]], tint)
		"leg_route":
			plot.call([[2,1],[3,1],[4,1],[1,2],[2,2],[3,2],[4,2],[5,2],[1,3],[2,3],[3,3],[4,3],[5,3],[1,4],[2,4],[3,4],[4,4],[5,4],[2,5],[3,5],[4,5]], tint)
			plot.call([[2,2]], hi)
		"leg_trial":
			plot.call([[3,1],[2,2],[3,2],[4,2],[2,3],[3,3],[4,3],[1,4],[2,4],[3,4],[4,4],[5,4],[1,5],[2,5],[3,5],[4,5],[5,5]], tint)
			plot.call([[3,2]], hi)
		"leg_camp":
			plot.call([[3,1],[2,2],[3,2],[4,2],[1,3],[2,3],[4,3],[5,3],[1,4],[2,4],[4,4],[5,4],[0,5],[1,5],[5,5],[6,5]], tint)
			plot.call([[3,4],[3,5]], Color("#FFA838"))
		"leg_ptero":
			plot.call([[2,0],[3,0],[4,0],[1,1],[5,1],[0,2],[6,2],[0,3],[3,3],[6,3],[0,4],[6,4],[1,5],[5,5],[2,6],[3,6],[4,6]], tint)
			plot.call([[3,3]], hi)
		"radar":
			plot.call([[3,0],[2,1],[4,1],[1,2],[5,2],[0,3],[6,3],[1,4],[5,4],[2,5],[4,5],[3,6]], tint)
			plot.call([[3,2],[2,3],[3,3],[4,3],[3,4]], hi)
			plot.call([[3,3]], Color("#FFF8DC"))
		_:
			plot.call([[3,1],[2,2],[3,2],[4,2],[1,3],[2,3],[3,3],[4,3],[5,3],[2,4],[3,4],[4,4],[3,5]], tint)
			plot.call([[3,3]], hi)

	var tex := ImageTexture.create_from_image(img)
	_icon_cache[cache_key] = tex
	return tex


func _build_roamer_tooltip_card(parent_stage: Control) -> void:
	## Carved Aged-Bronze & Dark-Basalt 9-slice Roamer Radar Tooltip Card (0 StyleBoxFlat, TEXTURE_FILTER_NEAREST)
	## Automatically displays either a crisp single-roamer card OR a stacked multi-roamer route roster
	## ("<N> ACTIVE ROAMERS DETECTED") when 2+ roamers occupy the same route!
	_roamer_tooltip_card = PanelContainer.new()
	_roamer_tooltip_card.name = "RoamerRadarTooltipCard"
	_roamer_tooltip_card.visible = false
	_roamer_tooltip_card.z_index = 18
	_roamer_tooltip_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roamer_tooltip_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_roamer_tooltip_card.custom_minimum_size = Vector2(132.0, 42.0)
	_roamer_tooltip_card.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0)
	)
	parent_stage.add_child(_roamer_tooltip_card)

	var card_root := VBoxContainer.new()
	card_root.add_theme_constant_override("separation", 2)
	card_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roamer_tooltip_card.add_child(card_root)

	# Mode A: Single-Roamer Layout
	var hb := HBoxContainer.new()
	hb.name = "RoamerSingleBox"
	hb.add_theme_constant_override("separation", 5)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_root.add_child(hb)
	_roamer_tt_single_box = hb

	var bezel := PanelContainer.new()
	bezel.name = "RoamerTooltipPortraitBezel"
	bezel.custom_minimum_size = Vector2(28.0, 28.0)
	bezel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bezel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bezel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bezel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_amber", 2.0, 2.0, 2.0, 2.0)
	)
	hb.add_child(bezel)

	_roamer_tt_portrait = TextureRect.new()
	_roamer_tt_portrait.name = "RoamerTooltipPortrait"
	_roamer_tt_portrait.custom_minimum_size = Vector2(24.0, 24.0)
	_roamer_tt_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_roamer_tt_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_roamer_tt_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_roamer_tt_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bezel.add_child(_roamer_tt_portrait)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation", 2)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(info)

	var top_r := HBoxContainer.new()
	top_r.add_theme_constant_override("separation", 3)
	top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(top_r)

	_roamer_tt_name_lbl = Label.new()
	_roamer_tt_name_lbl.name = "RoamerTooltipNameLabel"
	_roamer_tt_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_title_label(_roamer_tt_name_lbl, 6, COL_AMBER_BRIGHT)
	top_r.add_child(_roamer_tt_name_lbl)

	_roamer_tt_status_pill = PanelContainer.new()
	_roamer_tt_status_pill.name = "RoamerTooltipStatusPill"
	_roamer_tt_status_pill.visible = false
	_roamer_tt_status_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_roamer_tt_status_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_roamer_tt_status_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roamer_tt_status_pill.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 4.0, 1.5, 4.0, 1.5)
	)
	top_r.add_child(_roamer_tt_status_pill)

	_roamer_tt_status_lbl = Label.new()
	_roamer_tt_status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_title_label(_roamer_tt_status_lbl, 4, Color("#FFE266"))
	_roamer_tt_status_pill.add_child(_roamer_tt_status_lbl)

	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 3)
	hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(hp_row)

	var hp_bg := ColorRect.new()
	hp_bg.custom_minimum_size = Vector2(44.0, 4.0)
	hp_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_bg.color = Color("#121318")
	hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_row.add_child(hp_bg)

	_roamer_tt_hp_fill = ColorRect.new()
	_roamer_tt_hp_fill.position = Vector2(1.0, 1.0)
	_roamer_tt_hp_fill.size = Vector2(42.0, 2.0)
	_roamer_tt_hp_fill.color = Color("#58DC78")
	_roamer_tt_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bg.add_child(_roamer_tt_hp_fill)

	_roamer_tt_hp_lbl = Label.new()
	_roamer_tt_hp_lbl.name = "RoamerTooltipHPLabel"
	_roamer_tt_hp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_body_label(_roamer_tt_hp_lbl, 4, COL_IVORY)
	hp_row.add_child(_roamer_tt_hp_lbl)

	_roamer_tt_route_lbl = Label.new()
	_roamer_tt_route_lbl.name = "RoamerTooltipRouteLabel"
	_roamer_tt_route_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_body_label(_roamer_tt_route_lbl, 4, COL_SAND_MUTED)
	info.add_child(_roamer_tt_route_lbl)

	# Mode B: Stacked Multi-Roamer Route Roster Layout ("<N> ACTIVE ROAMERS DETECTED")
	_roamer_tt_multi_box = VBoxContainer.new()
	_roamer_tt_multi_box.name = "RoamerMultiStackBox"
	_roamer_tt_multi_box.visible = false
	_roamer_tt_multi_box.add_theme_constant_override("separation", 2)
	_roamer_tt_multi_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_root.add_child(_roamer_tt_multi_box)


func _format_short_status(status_s: String) -> Array:
	match status_s.strip_edges().to_lower():
		"paralysis", "par":
			return ["PAR", Color("#FFD84A")]
		"sleep", "slp":
			return ["SLP", Color("#A8B4DC")]
		"burn", "brn":
			return ["BRN", Color("#FF7442")]
		"poison", "psn", "badly_poisoned", "tox":
			return ["PSN", Color("#C86CE8")]
		"freeze", "frz":
			return ["FRZ", Color("#7CE8FF")]
	return ["", Color("#FFE266")]


func _refresh_roamer_radar_ui() -> void:
	var visible_list := get_active_radar_roamers()
	var total_active := RoamingLegendaryManager.get_active_roamers().size() if RoamingLegendaryManager != null else 0
	if is_instance_valid(_radar_toggle_btn):
		var lbl_txt := ("RADAR: %d [G]" % (visible_list.size() if _roamer_filter_mode == "TRACKED" else total_active)) if _roamer_radar_enabled else "RADAR: OFF"
		MesozoicUIStyle.style_bronze_button(_radar_toggle_btn, _title_font, 5, _roamer_radar_enabled, false)
		_radar_toggle_btn.text = ""
		var gl := _radar_toggle_btn.find_child("GroupedLabel", true, false) as Label
		if is_instance_valid(gl):
			gl.text = lbl_txt
			gl.add_theme_color_override("font_color", COL_AMBER_BRIGHT if _roamer_radar_enabled else Color("#8C867C"))
		var gi := _radar_toggle_btn.find_child("GroupedIcon", true, false) as TextureRect
		if is_instance_valid(gi):
			gi.texture = _get_mini_icon("radar", COL_AMBER_BRIGHT if _roamer_radar_enabled else Color("#7A746A"))

	if is_instance_valid(_radar_filter_btn):
		var is_tracked := (_roamer_filter_mode == "TRACKED")
		var f_txt := "TRACKED [T]" if is_tracked else "ALL [T]"
		MesozoicUIStyle.style_bronze_button(_radar_filter_btn, _title_font, 5, is_tracked and _roamer_radar_enabled, false)
		_radar_filter_btn.text = ""
		_radar_filter_btn.disabled = not _roamer_radar_enabled
		var fgl := _radar_filter_btn.find_child("GroupedLabel", true, false) as Label
		if is_instance_valid(fgl):
			fgl.text = f_txt
			fgl.add_theme_color_override("font_color", COL_AMBER_BRIGHT if (is_tracked and _roamer_radar_enabled) else (COL_IVORY if _roamer_radar_enabled else Color("#7A746A")))

	if not is_instance_valid(_roamer_tooltip_card):
		return
	if not _roamer_radar_enabled or _selected_roamer_route_id.is_empty() or _active_region_id != "mesozoic_basin" or RoamingLegendaryManager == null:
		_roamer_tooltip_card.visible = false
		return

	var route_roamers: Array[Dictionary] = []
	for r in visible_list:
		if str(r.get("current_route_id", "")).strip_edges().to_lower() == _selected_roamer_route_id:
			route_roamers.append(r)
	if route_roamers.is_empty():
		_roamer_tooltip_card.visible = false
		return

	var pinned_id := RoamingLegendaryManager.get_pinned_roamer()
	var route_name := RoamingLegendaryManager.get_route_display_name(_selected_roamer_route_id).to_upper()
	var compact_route := route_name.replace(" — ", " · ")
	if compact_route.length() > 30:
		compact_route = compact_route.left(29) + "…"

	if route_roamers.size() == 1:
		# Single Roamer Tooltip Card
		_roamer_tt_single_box.visible = true
		_roamer_tt_multi_box.visible = false
		var found: Dictionary = route_roamers[0]
		var sp_id := str(found.get("species_id", ""))
		var seen: bool = bool(found.get("has_been_seen", false)) or (GameState != null and (GameState.is_species_seen(sp_id) or GameState.is_species_caught(sp_id)))
		var dname := str(found.get("display_name", sp_id.capitalize())).to_upper() if seen else "???"
		var lv := int(found.get("level", 50))
		var is_sh := bool(found.get("is_shiny", false))
		var cur_hp := int(found.get("current_hp", 100))
		var max_hp_v := maxi(1, int(found.get("max_hp", 100)))
		var hp_ratio := clampf(float(cur_hp) / float(max_hp_v), 0.0, 1.0)
		var st_pair := _format_short_status(str(found.get("status_id", "")))
		var pin_tag := " ★" if sp_id == pinned_id else ""

		if is_instance_valid(_roamer_tt_portrait):
			_roamer_tt_portrait.texture = _load_roamer_sprite_texture(sp_id)
			_roamer_tt_portrait.modulate = Color.WHITE if seen else Color(0.05, 0.05, 0.08, 1.0)
		if is_instance_valid(_roamer_tt_name_lbl):
			_roamer_tt_name_lbl.text = "%s Lv.%d%s%s" % [dname, lv, " ✦" if (seen and is_sh) else "", pin_tag]
			_roamer_tt_name_lbl.add_theme_color_override("font_color", COL_AMBER_BRIGHT if seen else Color("#D8C298"))
		if is_instance_valid(_roamer_tt_status_pill) and is_instance_valid(_roamer_tt_status_lbl):
			_roamer_tt_status_pill.visible = not str(st_pair[0]).is_empty()
			_roamer_tt_status_lbl.text = str(st_pair[0])
			_roamer_tt_status_lbl.add_theme_color_override("font_color", st_pair[1] as Color)
		if is_instance_valid(_roamer_tt_hp_fill):
			_roamer_tt_hp_fill.size.x = maxf(1.0, roundf(42.0 * hp_ratio))
			_roamer_tt_hp_fill.color = Color("#58DC78") if hp_ratio > 0.50 else (Color("#F4B636") if hp_ratio > 0.22 else Color("#F04E46"))
		if is_instance_valid(_roamer_tt_hp_lbl):
			_roamer_tt_hp_lbl.text = "HP %d/%d" % [cur_hp, max_hp_v]
		if is_instance_valid(_roamer_tt_route_lbl):
			_roamer_tt_route_lbl.text = compact_route
	else:
		# Stacked Multi-Roamer Route Tooltip ("<N> ACTIVE ROAMERS DETECTED")
		_roamer_tt_single_box.visible = false
		_roamer_tt_multi_box.visible = true
		for ch in _roamer_tt_multi_box.get_children():
			_roamer_tt_multi_box.remove_child(ch)
			ch.queue_free()

		var hdr_lbl := Label.new()
		hdr_lbl.name = "MultiRoamerHeaderLabel"
		hdr_lbl.text = "%d ACTIVE ROAMERS DETECTED" % route_roamers.size()
		hdr_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_title_label(hdr_lbl, 6, COL_AMBER_BRIGHT)
		_roamer_tt_multi_box.add_child(hdr_lbl)

		var rt_lbl := Label.new()
		rt_lbl.text = compact_route
		rt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_body_label(rt_lbl, 4, COL_SAND_MUTED)
		_roamer_tt_multi_box.add_child(rt_lbl)

		for ri in range(mini(route_roamers.size(), 4)):
			var rm: Dictionary = route_roamers[ri]
			var sp_id := str(rm.get("species_id", ""))
			var seen: bool = bool(rm.get("has_been_seen", false)) or (GameState != null and (GameState.is_species_seen(sp_id) or GameState.is_species_caught(sp_id)))
			var dname := str(rm.get("display_name", sp_id.capitalize())).to_upper() if seen else "???"
			var lv := int(rm.get("level", 50))
			var is_sh := bool(rm.get("is_shiny", false))
			var cur_hp := int(rm.get("current_hp", 100))
			var max_hp_v := maxi(1, int(rm.get("max_hp", 100)))
			var hp_ratio := clampf(float(cur_hp) / float(max_hp_v), 0.0, 1.0)
			var st_pair := _format_short_status(str(rm.get("status_id", "")))
			var pin_tag := " ★" if sp_id == pinned_id else ""

			var r_row := HBoxContainer.new()
			r_row.add_theme_constant_override("separation", 4)
			r_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_roamer_tt_multi_box.add_child(r_row)

			var mbz := PanelContainer.new()
			mbz.custom_minimum_size = Vector2(18.0, 18.0)
			mbz.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			mbz.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			mbz.mouse_filter = Control.MOUSE_FILTER_IGNORE
			mbz.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_amber", 1.5, 1.5, 1.5, 1.5))
			r_row.add_child(mbz)

			var m_ico := TextureRect.new()
			m_ico.texture = _load_roamer_sprite_texture(sp_id)
			m_ico.modulate = Color.WHITE if seen else Color(0.05, 0.05, 0.08, 1.0)
			m_ico.custom_minimum_size = Vector2(15.0, 15.0)
			m_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			m_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			m_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			m_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
			mbz.add_child(m_ico)

			var r_info := VBoxContainer.new()
			r_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			r_info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			r_info.add_theme_constant_override("separation", 1)
			r_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
			r_row.add_child(r_info)

			var nm_hb := HBoxContainer.new()
			nm_hb.add_theme_constant_override("separation", 3)
			nm_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			r_info.add_child(nm_hb)

			var nm_l := Label.new()
			nm_l.text = "%s Lv.%d%s%s" % [dname, lv, " ✦" if (seen and is_sh) else "", pin_tag]
			nm_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_style_title_label(nm_l, 5, COL_IVORY if seen else Color("#D4BE92"))
			nm_hb.add_child(nm_l)

			if not str(st_pair[0]).is_empty():
				var st_l := Label.new()
				st_l.text = str(st_pair[0])
				st_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_style_title_label(st_l, 4, st_pair[1] as Color)
				nm_hb.add_child(st_l)

			var m_hp_hb := HBoxContainer.new()
			m_hp_hb.add_theme_constant_override("separation", 3)
			m_hp_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			r_info.add_child(m_hp_hb)

			var m_bg := ColorRect.new()
			m_bg.custom_minimum_size = Vector2(38.0, 3.0)
			m_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			m_bg.color = Color("#121318")
			m_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			m_hp_hb.add_child(m_bg)

			var m_fill := ColorRect.new()
			m_fill.position = Vector2(1.0, 1.0)
			m_fill.size = Vector2(maxf(1.0, roundf(36.0 * hp_ratio)), 1.0)
			m_fill.color = Color("#58DC78") if hp_ratio > 0.50 else (Color("#F4B636") if hp_ratio > 0.22 else Color("#F04E46"))
			m_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			m_bg.add_child(m_fill)

			var m_hp_l := Label.new()
			m_hp_l.text = "%d/%d" % [cur_hp, max_hp_v]
			m_hp_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_style_body_label(m_hp_l, 4, COL_SAND_MUTED)
			m_hp_hb.add_child(m_hp_l)

	_roamer_tooltip_card.visible = true
	_roamer_tooltip_card.reset_size()


func _position_roamer_tooltip_near(marker_pos: Vector2) -> void:
	if not is_instance_valid(_roamer_tooltip_card) or not _roamer_tooltip_card.visible or not is_instance_valid(_map_stage_ref):
		return
	var stage_sz := _map_stage_ref.size
	var tt_sz := _roamer_tooltip_card.size
	if tt_sz.x < 40.0:
		tt_sz = _roamer_tooltip_card.get_combined_minimum_size()
	# Anchor cleanly right of the marker when room permits, or above/below so the pulsing beacon stays 100% uncovered!
	var tx := marker_pos.x + 12.0
	var ty := marker_pos.y - tt_sz.y * 0.5
	if tx + tt_sz.x > stage_sz.x - 4.0:
		tx = marker_pos.x - tt_sz.x - 12.0
	if tx < 4.0:
		tx = clampf(marker_pos.x - tt_sz.x * 0.5, 4.0, maxf(4.0, stage_sz.x - tt_sz.x - 4.0))
		ty = marker_pos.y - tt_sz.y - 12.0
		if ty < 4.0:
			ty = marker_pos.y + 12.0
	tx = roundf(clampf(tx, 4.0, maxf(4.0, stage_sz.x - tt_sz.x - 4.0)))
	ty = roundf(clampf(ty, 4.0, maxf(4.0, stage_sz.y - tt_sz.y - 4.0)))
	_roamer_tooltip_card.position = Vector2(tx, ty)


func _load_roamer_sprite_texture(species_id: String) -> Texture2D:
	var sp := species_id.strip_edges().to_lower()
	var tex: Texture2D = SpriteRegistry.get_battle_sprite(sp)
	if tex != null:
		return tex
	for cand in [
		"res://assets/sprites/infinite_fusion/base/%s.png" % sp,
		"res://assets/ported_dex/sprites/base/%s.png" % sp,
		"res://assets/sprites/original_legendaries/%s.png" % sp,
	]:
		if ResourceLoader.exists(cand):
			var loaded := ResourceLoader.load(cand)
			if loaded is Texture2D:
				return loaded as Texture2D
		var abs_p := ProjectSettings.globalize_path(cand)
		if FileAccess.file_exists(abs_p):
			var img := Image.new()
			if img.load(abs_p) == OK:
				return ImageTexture.create_from_image(img)
	return _get_mini_icon("radar", COL_AMBER_BRIGHT)


func _get_roamer_beacon_texture(is_selected: bool, is_shiny: bool, accent_col: Color) -> ImageTexture:
	var key := "%s_%s_%s" % [str(is_selected), str(is_shiny), accent_col.to_html(false)]
	if _roamer_beacon_cache.has(key):
		return _roamer_beacon_cache[key] as ImageTexture

	var img := Image.create(11, 11, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color("#121016")
	var bronze_dk := Color("#6E4B28")
	var bronze_lt := Color("#D8A662") if is_selected else Color("#B48248")
	var core_mid := Color("#FFF07C") if is_shiny else accent_col.lerp(Color("#F4A236"), 0.45)
	var core_hi := Color("#FFFCE0")

	for y in range(11):
		for x in range(11):
			var dist := absi(x - 5) + absi(y - 5)
			if dist == 5:
				img.set_pixel(x, y, outline)
			elif dist == 4:
				img.set_pixel(x, y, bronze_lt if (x + y <= 10) else bronze_dk)
			elif dist == 3:
				img.set_pixel(x, y, outline)
			elif dist == 2:
				img.set_pixel(x, y, core_mid)
			elif dist <= 1:
				img.set_pixel(x, y, core_hi)

	var out_tex := ImageTexture.create_from_image(img)
	_roamer_beacon_cache[key] = out_tex
	return out_tex


# ==============================================================================
# Subtle Carved-Basalt Bronze Corner Relief Ornament Overlay
# ==============================================================================

class _CarvedCornerRelief extends Control:
	var compact: bool = false

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var gold := Color(0.88, 0.70, 0.34, 0.82)
		var dim := Color(0.46, 0.35, 0.18, 0.72)
		var arm: float = 5.0 if compact else 8.0
		var inset: float = 2.0
		var corners: Array[Array] = [
			[Vector2(inset, inset), Vector2(1.0, 0.0), Vector2(0.0, 1.0)],
			[Vector2(w - inset, inset), Vector2(-1.0, 0.0), Vector2(0.0, 1.0)],
			[Vector2(inset, h - inset), Vector2(1.0, 0.0), Vector2(0.0, -1.0)],
			[Vector2(w - inset, h - inset), Vector2(-1.0, 0.0), Vector2(0.0, -1.0)],
		]
		for c in corners:
			var p: Vector2 = c[0] as Vector2
			var dx: Vector2 = c[1] as Vector2
			var dy: Vector2 = c[2] as Vector2
			draw_line(p, p + dx * arm, gold, 1.0)
			draw_line(p, p + dy * arm, gold, 1.0)
			draw_rect(Rect2(p + dx * 2.0 + dy * 2.0 - Vector2(0.8, 0.8), Vector2(1.6, 1.6)), dim)


# ==============================================================================
# Illustrated Mesozoic Basin Map Canvas, Glowing Nodes & Bottom-Left Legend
# ==============================================================================

class _HoloAtlasCanvas extends Control:
	var town_labels := {}
	var owner_popup: WorldMapPopup = null
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if owner_popup == null or owner_popup.is_warp_confirm_open():
			return
		if event is InputEventMouseMotion:
			var hit := _find_hit_at_pos((event as InputEventMouseMotion).position)
			if not hit.is_empty():
				var hk := str(hit["kind"])
				if hk == "roamer":
					owner_popup.select_roamer_route(str(hit["id"]), false)
				elif hk == "rest":
					owner_popup.select_rest_house(str(hit["id"]), false)
				else:
					owner_popup.select_zone(str(hit["id"]), false)
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				var hit := _find_hit_at_pos(mb.position)
				if not hit.is_empty():
					var hk := str(hit["kind"])
					if hk == "roamer":
						owner_popup.select_roamer_route(str(hit["id"]), true)
					elif hk == "rest":
						owner_popup.select_rest_house(str(hit["id"]), true)
					else:
						var zid := str(hit["id"])
						if zid == owner_popup.get_selected_zone_id() and owner_popup.get_selected_rest_id().is_empty() and GameState.can_fast_travel_to(zid):
							owner_popup.open_warp_confirmation()
						else:
							owner_popup.select_zone(zid, true)

	func _node_screen_pos(norm_pos: Vector2) -> Vector2:
		# Legend sits in its own dedicated bottom strip below the map, giving full breathing room to all 12 ring pins!
		return Vector2(
			lerpf(14.0, maxf(24.0, size.x - 14.0), norm_pos.x),
			lerpf(14.0, maxf(24.0, size.y - 14.0), norm_pos.y)
		)

	func _compute_roamer_screen_entries() -> Array[Dictionary]:
		## Collapses 2+ active roamers on the SAME route into a single clean route beacon with
		## a count badge instead of overlapping icons!
		var out: Array[Dictionary] = []
		if owner_popup == null or RoamingLegendaryManager == null:
			return out
		var roamers := owner_popup.get_active_radar_roamers()
		if roamers.is_empty():
			return out
		var by_route: Dictionary = {}
		for r in roamers:
			var rid := str(r.get("current_route_id", "")).strip_edges().to_lower()
			if not by_route.has(rid):
				by_route[rid] = []
			(by_route[rid] as Array).append(r)
		for rid in by_route.keys():
			var grp: Array = by_route[rid] as Array
			var pos := _node_screen_pos(RoamingLegendaryManager.get_route_map_norm_pos(str(rid))).round()
			out.append({ "route_id": str(rid), "roamers": grp, "pos": pos })
		return out

	func _find_hit_at_pos(local_pos: Vector2) -> Dictionary:
		if owner_popup == null:
			return {}
		# Hit-test active Roamer Radar route beacons first!
		var best_roamer_d := 12.0
		var best_route_id := ""
		for re in _compute_roamer_screen_entries():
			var rp: Vector2 = re["pos"] as Vector2
			var rd := rp.distance_to(local_pos)
			if rd < best_roamer_d:
				best_roamer_d = rd
				best_route_id = str(re["route_id"])
		if not best_route_id.is_empty():
			return { "kind": "roamer", "id": best_route_id }

		for id in town_labels:
			if town_labels[id].has_point(local_pos):
				return {"kind":"zone","id":id}
		var best: Dictionary = {}
		var best_d := 14.0
		for node in owner_popup.get_visible_region_nodes():
			var nid := str(node["zone_id"])
			if not owner_popup._is_zone_revealed(nid):
				continue
			var p := _node_screen_pos(node["map_pos"] as Vector2)
			var d := p.distance_to(local_pos)
			if d < best_d:
				best_d = d
				best = { "kind": "zone", "id": nid }
		for rh in owner_popup.get_visible_rest_houses():
			if not owner_popup._is_rest_house_revealed(rh):
				continue
			var p := _node_screen_pos(rh["map_pos"] as Vector2)
			var d := p.distance_to(local_pos)
			if d < minf(best_d, 10.0):
				best_d = d
				best = { "kind": "rest", "id": str(rh["rest_id"]) }
		return best

	func _draw_dashed_polyline(pts: PackedVector2Array, col: Color, width: float, dash_len: float) -> void:
		for i in range(pts.size() - 1):
			draw_dashed_line(pts[i], pts[i + 1], col, width, dash_len)

	func _draw_regular_polygon(center: Vector2, sides: int, rad: float, rot_offset: float, fill_col: Color, rim_col: Color, rim_w: float) -> void:
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		for i in range(sides):
			var ang := float(i) * (TAU / float(sides)) + rot_offset
			outer.append(center + Vector2(cos(ang), sin(ang)) * (rad + 1.3))
			inner.append(center + Vector2(cos(ang), sin(ang)) * rad)
		draw_colored_polygon(outer, Color(0.05, 0.06, 0.09, 0.92 * fill_col.a))
		draw_colored_polygon(inner, fill_col)
		draw_polyline(inner + PackedVector2Array([inner[0]]), rim_col, rim_w)

	func _draw() -> void:
		if owner_popup == null:
			return
		var w := size.x
		var h := size.y
		var pulse := 0.62 + 0.38 * sin(_t * 4.2)
		var era_filter := owner_popup.get_active_era_filter()
		var region_id := owner_popup.get_active_region_id()
		var region_nodes := owner_popup.get_visible_region_nodes()
		var rest_houses := owner_popup.get_visible_rest_houses()

		# 0. Illustrated Cartographic Map Backdrop is rendered cleanly by CartographicMapBackdrop TextureRect underneath
		#    for BOTH Mesozoic Basin (mesozoic_basin_map_bg.png) AND Fusion Archipelago (fusion_archipelago_map_bg.png)!
		if region_id == "mesozoic_basin":
			if era_filter != "ALL":
				draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.04, 0.07, 0.28))
		elif region_id == "fusion_region":
			if owner_popup.fusion_backdrop_texture == null:
				draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.08, 0.16, 0.96))
			else:
				# Subtle animated temporal rift aura pulsing gently over Abyssal Trench & Apex Sanctum
				draw_arc(Vector2(w * 0.50, h * 0.18), minf(w, h) * 0.09, 0.0, TAU, 24, Color(0.92, 0.72, 1.0, 0.26 * pulse), 1.4)
				draw_arc(Vector2(w * 0.50, h * 0.50), minf(w, h) * 0.10, 0.0, TAU, 24, Color(0.46, 0.88, 1.0, 0.22 * pulse), 1.2)
		else:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.16, 0.22, 1.0))

		# 1A. Backtracking Sea Ferry Maritime Arc (Basalt Haven <-> Port Nautilus) — only once BOTH ports visited!
		if region_id == "mesozoic_basin" and GameState.is_zone_visited("basalt_haven") and GameState.is_zone_visited("tideglass_cove"):
			var bh_n := GameState.get_world_map_node("basalt_haven")
			var tc_n := GameState.get_world_map_node("tideglass_cove")
			if not bh_n.is_empty() and not tc_n.is_empty():
				var p_bh := _node_screen_pos(bh_n["map_pos"] as Vector2)
				var p_tc := _node_screen_pos(tc_n["map_pos"] as Vector2)
				var ferry_pts := PackedVector2Array([
					p_bh,
					Vector2(7.0, lerpf(p_bh.y, h * 0.46, 0.45)),
					Vector2(6.0, h * 0.22),
					Vector2(w * 0.14, 7.0),
					Vector2(w * 0.64, 6.0),
					Vector2(w - 12.0, 10.0),
					Vector2(w - 8.0, p_tc.y - 2.0),
					p_tc,
				])
				var f_col := Color(0.36, 0.88, 0.98, 0.90)
				_draw_dashed_polyline(ferry_pts, Color(0.24, 0.78, 0.96, 0.24 * pulse), 3.6, 5.0)
				_draw_dashed_polyline(ferry_pts, f_col, 1.2, 3.6)
				# Crisp mini pixel ferry sail icon gliding along the northern sea lane
				var ship_pt := Vector2(w * 0.30, 6.5)
				draw_circle(ship_pt, 4.2, Color(0.06, 0.12, 0.18, 0.88))
				draw_arc(ship_pt, 4.2, 0.0, TAU, 14, f_col, 0.9)
				var sail := PackedVector2Array([ship_pt + Vector2(0.0, -2.5), ship_pt + Vector2(2.4, 1.0), ship_pt + Vector2(-1.6, 1.0)])
				draw_colored_polygon(sail, Color("#EBFBFF"))
				draw_line(ship_pt + Vector2(-2.2, 1.6), ship_pt + Vector2(2.2, 1.6), f_col, 1.2)

		# 1B. Glowing Route Paths (strictly between VISITED settlements so unvisited areas stay hidden!)
		var drawn_edges: Dictionary = {}
		for node in region_nodes:
			var a_id := str(node["zone_id"])
			var a_vis := GameState.is_zone_visited(a_id)
			if not a_vis:
				continue
			var a_pos := _node_screen_pos(node["map_pos"] as Vector2)
			var skybridges: Array = node.get("skybridge_ids", []) as Array
			var shortcuts: Array = node.get("shortcut_ids", []) as Array

			# Main ring connections (Routes 1-11) — only draw once both endpoints are visited!
			for raw_b in node.get("connected_ids", []):
				var b_id := str(raw_b)
				var b_node := GameState.get_world_map_node(b_id)
				if b_node.is_empty():
					continue
				var canon_b := str(b_node["zone_id"])
				if str(b_node.get("region_id", "mesozoic_basin")) != region_id:
					continue
				var b_vis := GameState.is_zone_visited(canon_b)
				if not b_vis:
					continue
				var edge_key := (a_id + ":" + canon_b) if a_id < canon_b else (canon_b + ":" + a_id)
				if drawn_edges.has(edge_key):
					continue
				drawn_edges[edge_key] = true
				var b_pos := _node_screen_pos(b_node["map_pos"] as Vector2)

				if skybridges.has(b_id) or skybridges.has(canon_b):
					var glow_c := Color(0.76, 0.44, 1.0, 0.36 * pulse) if region_id == "fusion_region" else Color(1.0, 0.56, 0.22, 0.34 * pulse)
					var core_c := Color(0.60, 0.96, 1.0, 0.90) if region_id == "fusion_region" else Color("#FFBA52")
					draw_line(a_pos, b_pos, glow_c, 3.8)
					draw_line(a_pos, b_pos, core_c, 1.6)
				else:
					draw_line(a_pos, b_pos, Color(1.0, 0.64, 0.16, 0.32), 3.6)
					draw_line(a_pos, b_pos, Color("#F8B844"), 1.6)

			# Caldera Ridge Pass Backtracking Shortcut (only once both endpoints visited!)
			for raw_s in shortcuts:
				var s_node := GameState.get_world_map_node(str(raw_s))
				if s_node.is_empty():
					continue
				var canon_s := str(s_node["zone_id"])
				if not GameState.is_zone_visited(canon_s):
					continue
				var skey := "sc:" + ((a_id + ":" + canon_s) if a_id < canon_s else (canon_s + ":" + a_id))
				if drawn_edges.has(skey):
					continue
				drawn_edges[skey] = true
				var s_pos := _node_screen_pos(s_node["map_pos"] as Vector2)
				draw_dashed_line(a_pos, s_pos, Color(0.96, 0.62, 0.30, 0.58), 1.1, 2.4)

		# 2. Mid-Route Rest House Markers (Campfire Cabin / Ranger Tent waypoints!)
		var sel_zone := owner_popup.get_selected_zone_id()
		var sel_rest := owner_popup.get_selected_rest_id()
		var sel_screen_pos := Vector2.ZERO
		var sel_display_name := ""
		var sel_pad := 9.0
		var node_obstacles: Array[Rect2] = []

		for rh in rest_houses:
			if not owner_popup._is_rest_house_revealed(rh):
				continue
			var rid := str(rh.get("rest_id", ""))
			var rpos := _node_screen_pos(rh["map_pos"] as Vector2)
			var r_era := str(rh.get("era", "Jurassic"))
			var r_match := (era_filter == "ALL" or r_era.to_upper() == era_filter)
			var r_alpha := 1.0 if r_match else 0.26
			var is_cabin := str(rh.get("rest_style", "tent")) == "cabin"
			node_obstacles.append(Rect2(rpos - Vector2(6.0, 6.0), Vector2(12.0, 12.0)))

			# Dark circular backing + cozy Rest House campfire flames & amber glow!
			draw_circle(rpos, 6.2, Color(1.0, 0.56, 0.14, 0.20 * pulse * r_alpha))
			draw_circle(rpos, 4.8, Color(0.06, 0.08, 0.10, 0.92 * r_alpha))
			draw_arc(rpos, 4.8, 0.0, TAU, 16, Color(0.46, 0.88, 0.54, 0.92 * r_alpha), 1.0)
			# Crossed campfire logs + layered pixel flame
			draw_line(rpos + Vector2(-2.6, 2.2), rpos + Vector2(2.6, 1.0), Color(0.56, 0.34, 0.18, r_alpha), 1.1)
			draw_line(rpos + Vector2(-2.6, 1.0), rpos + Vector2(2.6, 2.2), Color(0.68, 0.42, 0.22, r_alpha), 1.1)
			var flame_out := PackedVector2Array([
				rpos + Vector2(0.0, -3.4), rpos + Vector2(2.4, 0.8), rpos + Vector2(-2.4, 0.8),
			])
			var flame_in := PackedVector2Array([
				rpos + Vector2(0.0, -1.8), rpos + Vector2(1.2, 0.8), rpos + Vector2(-1.2, 0.8),
			])
			draw_colored_polygon(flame_out, Color(0.95, 0.44, 0.14, r_alpha))
			draw_colored_polygon(flame_in, Color(1.0, 0.88, 0.40, r_alpha))

			if rid == sel_rest:
				sel_screen_pos = rpos
				sel_display_name = str(rh.get("short_label", "REST HOUSE")).to_upper()
				sel_pad = 7.5

		# 3. Differentiated Regional Nodes (strictly VISITED settlements, like Pokémon Town Map!)
		var cur_node := GameState.get_world_map_node(GameState.current_zone_id)
		var cur_zone := str(cur_node.get("zone_id", GameState.current_zone_id))
		var label_requests: Array[Dictionary] = []

		for node in region_nodes:
			var nid := str(node["zone_id"])
			var visited := owner_popup._is_zone_revealed(nid)
			if not visited:
				continue
			var pos := _node_screen_pos(node["map_pos"] as Vector2)
			var era_str := str(node.get("era", "Triassic"))
			var era_col: Color = WorldMapPopup.ERA_COLORS.get(era_str, WorldMapPopup.COL_AMBER_GOLD) as Color
			var matches_filter := (region_id == "fusion_region" or era_filter == "ALL" or era_str.to_upper() == era_filter)
			var alpha := 1.0 if matches_filter else 0.26

			var is_hub := bool(node.get("can_fast_travel", false))
			var n_kind := str(node.get("node_kind", "trial_town" if is_hub else "route"))
			var can_ptero_land := is_hub and visited and FastTravelManager != null and FastTravelManager.is_unlocked()
			var radius := 5.2
			match n_kind:
				"starter_town":  radius = 6.0
				"major_city":    radius = 6.6
				"endgame_hub":   radius = 6.2
				"league_finale": radius = 7.0
				"trial_town":    radius = 5.2
				_:               radius = 4.0

			node_obstacles.append(Rect2(pos - Vector2(radius + 2.0, radius + 2.0), Vector2((radius + 2.0) * 2.0, (radius + 2.0) * 2.0)))

			if can_ptero_land:
				var land_r := radius + 2.4 + sin(_t * 4.6) * 0.7
				draw_circle(pos, radius + 2.0, Color(1.0, 0.70, 0.18, 0.18 * pulse * alpha))
				draw_arc(pos, land_r, 0.0, TAU, 24, Color(1.0, 0.84, 0.34, 0.78 * pulse * alpha), 1.0)

			match n_kind:
				"starter_town":
					# Warm Emerald-Gold Hearth Medallion (rounded circle with golden hearth roof crest!)
					if visited:
						draw_circle(pos, radius + 2.8, Color(0.42, 0.88, 0.56, 0.24 * pulse * alpha))
					draw_circle(pos, radius + 1.3, Color(0.05, 0.07, 0.09, 0.94 * alpha))
					draw_circle(pos, radius, Color(0.18, 0.56, 0.34, alpha) if visited else Color(0.20, 0.34, 0.28, alpha))
					draw_arc(pos, radius, 0.0, TAU, 24, Color(1.0, 0.86, 0.44, alpha), 1.5)
					var roof := PackedVector2Array([pos + Vector2(0.0, -3.4), pos + Vector2(3.4, -0.2), pos + Vector2(-3.4, -0.2)])
					draw_colored_polygon(roof, Color(1.0, 0.90, 0.50, alpha))
					draw_rect(Rect2(pos + Vector2(-2.2, -0.2), Vector2(4.4, 3.0)), Color(0.95, 0.90, 0.76, alpha))
					draw_rect(Rect2(pos + Vector2(-0.7, 0.8), Vector2(1.4, 2.0)), Color(0.22, 0.16, 0.10, alpha))
				"major_city":
					# Larger Double-Rimmed Gilded Octagon Citadel!
					if visited:
						draw_circle(pos, radius + 3.0, Color(1.0, 0.76, 0.24, 0.24 * pulse * alpha))
					var fill_c := Color("#DF9222") if visited else Color(0.25, 0.28, 0.34)
					fill_c.a = alpha
					var rim_c := Color("#FFE88A") if visited else Color(era_col.r, era_col.g, era_col.b, 0.88)
					rim_c.a = alpha
					_draw_regular_polygon(pos, 8, radius, PI / 8.0, fill_c, rim_c, 1.5)
					# Inner gilded citadel square + crown glint
					var inner_c := Color(0.14, 0.12, 0.10, 0.82 * alpha)
					draw_rect(Rect2(pos - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), inner_c)
					draw_rect(Rect2(pos - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color(1.0, 0.90, 0.56, alpha), false, 1.0)
					draw_rect(Rect2(pos - Vector2(1.2, 1.2), Vector2(2.4, 2.4)), Color(1.0, 0.96, 0.76, alpha) if visited else Color(0.68, 0.72, 0.78, alpha))
				"endgame_hub", "league_finale":
					# Crowned Molten-Gold / Crimson Caldera Star Crest!
					var is_peak := (n_kind == "league_finale")
					draw_circle(pos, radius + (3.6 if is_peak else 2.6), Color(1.0, 0.36, 0.18, (0.30 if is_peak else 0.22) * pulse * alpha))
					var star_outer := PackedVector2Array()
					var star_inner := PackedVector2Array()
					var pts_n := 8
					for i in range(pts_n * 2):
						var ang := float(i) * (PI / float(pts_n)) - PI * 0.5
						var r_v := (radius + 1.4) if (i % 2 == 0) else (radius * 0.62)
						star_outer.append(pos + Vector2(cos(ang), sin(ang)) * (r_v + 1.0))
						star_inner.append(pos + Vector2(cos(ang), sin(ang)) * r_v)
					draw_colored_polygon(star_outer, Color(0.06, 0.05, 0.08, 0.94 * alpha))
					var s_fill := Color("#E84E2C") if is_peak else Color("#D87228")
					if not visited:
						s_fill = s_fill.darkened(0.32)
					s_fill.a = alpha
					draw_colored_polygon(star_inner, s_fill)
					draw_polyline(star_inner + PackedVector2Array([star_inner[0]]), Color(1.0, 0.88, 0.44, alpha), 1.3)
					draw_circle(pos, 2.2 if is_peak else 1.8, Color(1.0, 0.94, 0.66, alpha))
				_:
					if is_hub:
						# Standard Trial Town: Carved-Amber Hexagon
						if visited:
							draw_circle(pos, radius + 2.6, Color(1.0, 0.70, 0.18, 0.18 * pulse * alpha))
						var fill_c := Color("#D88C24") if visited else Color(0.24, 0.26, 0.32)
						fill_c.a = alpha
						var rim_c := Color("#FFE07A") if visited else Color(era_col.r, era_col.g, era_col.b, 0.85)
						rim_c.a = alpha
						_draw_regular_polygon(pos, 6, radius, -PI * 0.5, fill_c, rim_c, 1.3)
						if can_ptero_land:
							var wc := Color(1.0, 0.96, 0.72, alpha)
							var wing_l := PackedVector2Array([pos + Vector2(-3.2, -0.2), pos + Vector2(-0.8, -2.2), pos + Vector2(0.0, 1.0)])
							var wing_r := PackedVector2Array([pos + Vector2(3.2, -0.2), pos + Vector2(0.8, -2.2), pos + Vector2(0.0, 1.0)])
							draw_colored_polygon(wing_l, wc)
							draw_colored_polygon(wing_r, wc)
						else:
							draw_circle(pos, 1.6, Color(1.0, 0.94, 0.72, alpha) if visited else Color(0.58, 0.62, 0.70, alpha))
					else:
						draw_circle(pos, radius + 1.1, Color(0.06, 0.07, 0.10, 0.92 * alpha))
						var dot_c := Color("#FF8228") if visited else Color(0.58, 0.44, 0.32)
						dot_c.a = alpha
						draw_circle(pos, radius, dot_c)

			# Warden Trial Crest Triangle (top-right offset ▲) OR Superboss Champion Gold Star!
			var trial_id := str(node.get("linked_trial_id", ""))
			if not trial_id.is_empty():
				var cleared := GameState.is_trial_cleared(trial_id)
				var tp := pos + Vector2(radius + 1.4, -(radius + 0.4))
				var tri := PackedVector2Array([tp + Vector2(0.0, -2.8), tp + Vector2(2.6, 2.0), tp + Vector2(-2.6, 2.0)])
				draw_colored_polygon(tri, Color("#FFE05A", alpha) if cleared else Color("#B87A38", alpha * 0.92))
				draw_polyline(tri + PackedVector2Array([tri[0]]), Color(0.08, 0.06, 0.04, alpha), 0.8)
			if owner_popup._is_zone_superboss_revealed(nid):
				var sp_pt := pos + Vector2(-(radius + 1.8), radius + 0.6)
				var sb_star := PackedVector2Array([
					sp_pt + Vector2(0.0, -3.2), sp_pt + Vector2(1.0, -1.0),
					sp_pt + Vector2(3.2, 0.0), sp_pt + Vector2(1.0, 1.0),
					sp_pt + Vector2(0.0, 3.2), sp_pt + Vector2(-1.0, 1.0),
					sp_pt + Vector2(-3.2, 0.0), sp_pt + Vector2(-1.0, -1.0),
				])
				draw_colored_polygon(sb_star, Color("#FFE868", alpha))
				draw_polyline(sb_star + PackedVector2Array([sb_star[0]]), Color(0.10, 0.06, 0.02, alpha), 0.7)

			# Active Mass Outbreak / Temporal Rift Outbreak Indicator (top-left offset)
			if not MassOutbreakManager.get_active_outbreak_for_zone(nid).is_empty():
				var mo_pos := pos + Vector2(-(radius + 2.0), -(radius + 0.6))
				draw_arc(mo_pos, 3.8 + sin(_t * 6.5) * 0.9, 0.0, TAU, 14, Color(1.0, 0.38, 0.16, 0.90 * pulse), 1.2)
				draw_circle(mo_pos, 2.2, Color(1.0, 0.72, 0.20, alpha))
				draw_circle(mo_pos, 1.0, Color(1.0, 0.22, 0.14, alpha))
			elif not GameState.get_outbreak_for_zone(nid).is_empty():
				var o_pos := pos + Vector2(-(radius + 2.0), -(radius + 0.6))
				draw_arc(o_pos, 3.4 + sin(_t * 5.0) * 0.7, 0.0, TAU, 12, Color(0.24, 0.96, 1.0, 0.75 * pulse), 1.0)
				draw_colored_polygon(PackedVector2Array([
					o_pos + Vector2(0.0, -2.4), o_pos + Vector2(2.4, 0.0),
					o_pos + Vector2(0.0, 2.4), o_pos + Vector2(-2.4, 0.0),
				]), Color(0.32, 0.98, 1.0, alpha))

			# Player Current Location Beacon
			if nid == cur_zone:
				var beacon_r := lerpf(radius + 1.0, radius + 7.0, fmod(_t * 1.1, 1.0))
				var beacon_a := 1.0 - fmod(_t * 1.1, 1.0)
				draw_arc(pos, beacon_r, 0.0, TAU, 24, Color(0.34, 0.96, 1.0, beacon_a), 1.2)

			# Triggered Active Quest bouncing amber diamond (ONLY if player accepted/triggered a mission here!)
			var has_triggered_q := not GameState.get_triggered_map_quests_for_zone(nid).is_empty()
			if has_triggered_q and (nid != sel_zone or not sel_rest.is_empty()):
				var bob := sin(_t * 5.6) * 1.6
				var m_pos := pos + Vector2(0.0, -(radius + 5.5) + bob)
				draw_colored_polygon(PackedVector2Array([
					m_pos + Vector2(0.0, -3.4), m_pos + Vector2(3.0, 0.0),
					m_pos + Vector2(0.0, 3.4), m_pos + Vector2(-3.0, 0.0),
				]), Color("#FFB838"))
				draw_rect(Rect2(m_pos.x - 0.6, m_pos.y - 1.8, 1.2, 2.2), Color(0.08, 0.06, 0.04))
				draw_rect(Rect2(m_pos.x - 0.6, m_pos.y + 0.9, 1.2, 1.0), Color(0.08, 0.06, 0.04))

			var is_sel_this := (sel_rest.is_empty() and nid == sel_zone)
			if is_sel_this:
				sel_screen_pos = pos
				sel_display_name = str(node.get("short_label", node.get("display_name", nid))).to_upper()
				sel_pad = radius + 3.0

			label_requests.append({
				"id": nid,
				"pos": pos,
				"radius": radius,
				"text": str(node.get("short_label", node.get("display_name", nid))).to_upper(),
				"anchor": str(node.get("label_anchor", "S")),
				"selected": is_sel_this,
				"visited": visited,
				"alpha": alpha,
				"era_col": era_col,
			})

		# Keep names clear of pins. Full names stay available in the town
		# panel even when there is only room for the selected label.
		town_labels.clear()
		var lbl_font: Font = owner_popup._title_font if owner_popup._title_font != null else ThemeDB.fallback_font
		if lbl_font != null:
			# Reserve compass rose (bottom-right) so NO town name ever overlaps it!
			var placed_rects: Array[Rect2] = [
				Rect2(w - 30.0, h - 30.0, 30.0, 30.0),
			]
			var deferred_selected_draw: Dictionary = {}

			for rest in rest_houses:
				if owner_popup._is_rest_house_revealed(rest):
					var rp := _node_screen_pos(rest.map_pos)
					node_obstacles.append(Rect2(rp-Vector2(5,5), Vector2(10,10)))
			for roamer in _compute_roamer_screen_entries():
				node_obstacles.append(Rect2(Vector2(roamer.pos)-Vector2(6,6),Vector2(12,12)))
			var ordered_reqs: Array[Dictionary] = []
			for rq in label_requests:
				if rq.selected:
					ordered_reqs.append(rq)
			for rq in label_requests:
				if not rq.selected:
					ordered_reqs.append(rq)

			for rq in ordered_reqs:
				var txt := str(rq["text"])
				var pos: Vector2 = rq["pos"] as Vector2
				var rad: float = float(rq["radius"])
				var is_sel: bool = bool(rq["selected"])
				if not is_sel and float(rq.alpha) < 0.5: continue
				var fsz: int = 6
				var tsize := lbl_font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz)
				var pw := ceilf(tsize.x) + 6.0
				var ph := 9.0
				var rq_id := str(rq["id"])
				var pref := str(rq["anchor"])
				if rq_id == "rimwatch_camp":
					pref = "N"
				var candidates: Array[String] = [pref]
				for alt in ["S", "N", "E", "W", "SE", "SW", "NE", "NW"]:
					if not candidates.has(alt):
						candidates.append(alt)

				var chosen_rect := Rect2()
				var best_overlap := INF
				for cand in candidates:
					var lx := pos.x - pw * 0.5
					var ly := pos.y + rad + 2.0
					match cand:
						"N":
							var n_clear := 5.0 if rq_id == "tideglass_cove" else 3.0
							ly = pos.y - rad - ph - n_clear
						"S":
							var s_clear := 3.0
							ly = pos.y + rad + s_clear
						"E":
							lx = pos.x + rad + 3.0
							ly = pos.y - ph * 0.5
						"W":
							lx = pos.x - rad - pw - 3.0
							ly = pos.y - ph * 0.5
						"NE":
							lx = pos.x + rad * 0.4
							ly = pos.y - rad - ph - 2.5
						"NW":
							lx = pos.x - pw - rad * 0.4
							ly = pos.y - rad - ph - 2.5
						"SE":
							lx = pos.x + rad * 0.4
							ly = pos.y + rad + 2.5
						"SW":
							lx = pos.x - pw - rad * 0.4
							ly = pos.y + rad + 2.5
					# Separate FERNHOLLOW and CAMP CRETACEA cleanly so the green starter town vs caldera camp are unmistakable!
					if rq_id == "fernhollow":
						lx += 2.5
						ly += 2.0
					elif rq_id == "rimwatch_camp":
						lx += 5.0
						ly -= 1.0
					lx = roundf(clampf(lx, 3.0, maxf(3.0, w - pw - 3.0)))
					ly = roundf(clampf(ly, 3.0, maxf(3.0, h - ph - 3.0)))
					var r := Rect2(lx, ly, pw, ph)
					var ov := 0.0
					for pr in placed_rects:
						var inter := r.intersection(pr.grow(1.5))
						if inter.size.x > 0.0 and inter.size.y > 0.0:
							ov += inter.size.x * inter.size.y * 4.0
					for obs in node_obstacles:
						var inter_n := r.intersection(obs)
						if inter_n.size.x > 0.0 and inter_n.size.y > 0.0:
							ov += inter_n.size.x * inter_n.size.y
					if ov < best_overlap:
						best_overlap = ov
						chosen_rect = r
					if ov <= 0.01:
						break

				if best_overlap > 0.01:
					if not is_sel: continue
					# A dense junction gets a caption in the margin instead.
					chosen_rect = Rect2(4,h-ph-4,pw,ph)
				placed_rects.append(chosen_rect)
				town_labels[rq_id] = chosen_rect
				if is_sel:
					deferred_selected_draw = { "rect": chosen_rect, "text": txt, "id": rq_id, "pos": pos, "radius": rad }
				else:
					var la: float = float(rq["alpha"])
					var vis: bool = bool(rq["visited"])
					var bg_c := Color(0.08, 0.09, 0.12, 0.88 * la)
					var bd_c := Color(0.55, 0.38, 0.22, 0.85 * la) if vis else Color(0.34, 0.30, 0.26, 0.72 * la)
					var tx_c := Color(0.95, 0.91, 0.80, la) if vis else Color(0.76, 0.72, 0.66, la)
					# Subtle 1px connector tick linking FERNHOLLOW and CAMP CRETACEA plaques unambiguously to their exact nodes!
					if rq_id == "fernhollow" or rq_id == "rimwatch_camp":
						var tick_col := Color(0.46, 0.88, 0.56, 0.85 * la) if rq_id == "fernhollow" else Color(0.96, 0.68, 0.28, 0.85 * la)
						var anchor_pt := Vector2(
							clampf(pos.x, chosen_rect.position.x + 3.0, chosen_rect.end.x - 3.0),
							chosen_rect.position.y if chosen_rect.position.y > pos.y else chosen_rect.end.y
						)
						var rim_dir := (anchor_pt - pos).normalized()
						var rim_pt := pos + rim_dir * (rad + 1.2)
						draw_line(rim_pt, anchor_pt, tick_col, 1.0)
					draw_rect(Rect2(chosen_rect.position + Vector2(1.0, 1.0), chosen_rect.size), Color(0.02, 0.02, 0.04, 0.60 * la))
					draw_rect(chosen_rect, bg_c)
					draw_rect(chosen_rect, bd_c, false, 1.0)
					draw_string(lbl_font, Vector2(chosen_rect.position.x + 3.0, chosen_rect.position.y + 7.2), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, tx_c)

			# 5. Animated 4-Corner Golden Bracket Reticle + Elevated Selected Plaque on Top!
			if sel_screen_pos != Vector2.ZERO:
				var pad: float = sel_pad + sin(_t * 5.8) * 0.9
				var arm: float = 3.8
				var brk_col := Color("#FFE684")
				var brk_sh := Color(0.04, 0.05, 0.08, 0.90)
				for sx in [-1.0, 1.0]:
					for sy in [-1.0, 1.0]:
						var corner := sel_screen_pos + Vector2(sx * pad, sy * pad)
						var hx := corner + Vector2(-sx * arm, 0.0)
						var hy := corner + Vector2(0.0, -sy * arm)
						draw_line(corner + Vector2(0.6, 0.8), hx + Vector2(0.6, 0.8), brk_sh, 2.0)
						draw_line(corner + Vector2(0.6, 0.8), hy + Vector2(0.6, 0.8), brk_sh, 2.0)
						draw_line(corner, hx, brk_col, 1.5)
						draw_line(corner, hy, brk_col, 1.5)

				if not deferred_selected_draw.is_empty():
					var sr: Rect2 = deferred_selected_draw["rect"] as Rect2
					var stxt: String = str(deferred_selected_draw["text"])
					draw_rect(Rect2(sr.position + Vector2(1.0, 1.0), sr.size), Color(0.02, 0.03, 0.05, 0.82))
					draw_rect(sr, Color(0.102, 0.106, 0.125, 0.96))
					draw_rect(sr, Color("#F4A236"), false, 1.0)
					draw_line(sr.position + Vector2(1.0, 1.0), sr.position + Vector2(sr.size.x - 1.0, 1.0), Color(1.0, 0.92, 0.66, 0.35), 1.0)
					draw_string(lbl_font, Vector2(sr.position.x + 3.0, sr.position.y + 7.2), stxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 6, Color("#FFE48C"))
				elif not sel_display_name.is_empty():
					# Selected Rest House floating plaque
					var fsz_r: int = 6
					var rsz := lbl_font.get_string_size(sel_display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz_r)
					var rpw := ceilf(rsz.x) + 8.0
					var rph := 10.0
					var rlx := roundf(clampf(sel_screen_pos.x - rpw * 0.5, 4.0, maxf(4.0, w - rpw - 4.0)))
					var rly := roundf(sel_screen_pos.y - pad - rph - 3.0)
					if rly < 4.0:
						rly = roundf(sel_screen_pos.y + pad + 3.0)
					var rr := Rect2(rlx, rly, rpw, rph)
					draw_rect(Rect2(rlx + 1.0, rly + 1.0, rpw, rph), Color(0.02, 0.03, 0.05, 0.82))
					draw_rect(rr, Color(0.09, 0.14, 0.10, 0.96))
					draw_rect(rr, Color("#6AD884"), false, 1.0)
					draw_string(lbl_font, Vector2(rlx + 4.0, rly + 7.6), sel_display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz_r, Color("#A8F4B8"))

		# 6. Roaming Legendary Radar Overlay: Pulsing Nearest-Neighbor Bronze-and-Amber Route Beacons!
		var roamer_entries := _compute_roamer_screen_entries()
		if not roamer_entries.is_empty():
			var sel_r_route := owner_popup.get_selected_roamer_route_id()
			var selected_r_pos := Vector2.ZERO
			var pulse_step := floorf((_t * 6.0)) / 6.0
			var ring_wave := fmod(pulse_step, 1.0)
			for re in roamer_entries:
				var route_id := str(re["route_id"])
				var grp: Array = re["roamers"] as Array
				if grp.is_empty():
					continue
				var lead_r: Dictionary = grp[0] as Dictionary
				var rpos: Vector2 = re["pos"] as Vector2
				var is_sel_r := (route_id == sel_r_route)
				var any_shiny := false
				for g in grp:
					if bool((g as Dictionary).get("is_shiny", false)):
						any_shiny = true
						break
				var acc_col := Color("#FFE055") if grp.size() >= 2 else Color(str(lead_r.get("accent_color", "#F4A236")))

				# Expanding stepped pixel radar ping ring (nearest-neighbor crisp!)
				var ping_r := roundf(5.0 + ring_wave * 8.0)
				var ping_a := clampf(1.0 - ring_wave, 0.0, 1.0) * 0.88
				draw_arc(rpos, ping_r, 0.0, TAU, 16, Color(acc_col.r, acc_col.g, acc_col.b, ping_a), 1.0, false)
				if is_sel_r:
					draw_arc(rpos, 8.0, 0.0, TAU, 16, Color("#FFF2A8"), 1.0, false)
					selected_r_pos = rpos

				# 11x11 Nearest-Neighbor Carved Bronze-and-Amber Radar Beacon Texture
				var b_tex := owner_popup._get_roamer_beacon_texture(is_sel_r, any_shiny, acc_col)
				if b_tex != null:
					draw_texture(b_tex, (rpos - Vector2(5.5, 5.5)).round())

				# Stacked count badge when 2+ active roamers share the exact same route (zero overlapping icons!)
				if grp.size() >= 2 and lbl_font != null:
					var cnt_txt := "x%d" % grp.size()
					var br := Rect2((rpos + Vector2(3.0, -9.0)).round(), Vector2(12.0, 8.0))
					draw_rect(br, Color("#151418"))
					draw_rect(br, Color("#F4A236"), false, 1.0)
					draw_string(lbl_font, br.position + Vector2(2.0, 6.2), cnt_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, Color("#FFE882"))

				# Corner selection brackets when hovered/selected
				if is_sel_r:
					var bpad := roundf(7.0 + sin(_t * 7.0) * 1.0)
					var barm := 3.0
					for sx in [-1.0, 1.0]:
						for sy in [-1.0, 1.0]:
							var c_pt := rpos + Vector2(sx * bpad, sy * bpad)
							draw_line(c_pt, c_pt + Vector2(-sx * barm, 0.0), Color("#FFF4B8"), 1.0, false)
							draw_line(c_pt, c_pt + Vector2(0.0, -sy * barm), Color("#FFF4B8"), 1.0, false)
			if selected_r_pos != Vector2.ZERO:
				owner_popup._position_roamer_tooltip_near(selected_r_pos)

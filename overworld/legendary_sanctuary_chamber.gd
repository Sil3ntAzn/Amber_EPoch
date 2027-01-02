class_name LegendarySanctuaryChamber
extends BuildingInterior

## True HD-2D 3D Legendary & Mythical Sanctuary Chamber (res://overworld/legendary_sanctuary_chamber.gd).
## - Renders iconic mainline Pokémon Legendary biomes blended organically into Amber Epoch's
##   prehistoric HD-2D 3D architecture (carved basalt, glowing amber seams, ammonite/fossil reliefs,
##   prehistoric ferns/cycads, and aged-bronze relic pedestals via HD2DLegendaryShrineStage).
## - Plays dedicated looping Location Ambience + Shrine Pre-Encounter BGM from assets/audio/legendaries/.
## - Smoothly tilts/pans the HD-2D camera on inner-walkway approach to frame the looming Legendary.
## - Runs a 4-beat mainline static-encounter cutscene on [E] interaction / Key Relic placement:
##     1. Cut/duck shrine BGM + relic socket chime + tension pause
##     2. Signature 3D entrance animation + camera shake + dynamic light pulse
##     3. Carved-basalt Cry Dialogue Box synced to the Legendary's official species cry
##     4. Classic Pokémon-style pre-battle strobe flash + transition into signature Legendary Battle BGM
## - Tracks per-Legendary state in GameState (UNVISITED / DEFEATED -> respawns after League clear / CAUGHT).

signal sanctuary_access_denied(sanctuary_id: String, details: Dictionary)
signal sanctuary_battle_requested(sanctuary_id: String, battle_context: Dictionary)
signal sanctuary_already_captured(sanctuary_id: String)
signal cry_dialogue_advanced

const CAVE_THEMES: Dictionary = {
	"volcanic": {
		"title": "VOLCANIC CALDERA SANCTUARY",
		"biome_layout": "volcanic_magma_cavern",
		"accent": Color(1.0, 0.42, 0.16),
		"secondary": Color(1.0, 0.80, 0.28),
		"floor_base": Color(0.16, 0.10, 0.10),
		"floor_alt": Color(0.21, 0.12, 0.11),
		"wall_base": Color(0.24, 0.14, 0.13),
		"particle_color": Color(1.0, 0.54, 0.18, 0.85),
		"particle_gravity": Vector2(0.0, -24.0),
		"arena_theme": "volcanic",
	},
	"glacial": {
		"title": "GLACIAL VAULT SANCTUARY",
		"biome_layout": "permafrost_chasm",
		"accent": Color(0.36, 0.90, 1.0),
		"secondary": Color(0.76, 0.96, 1.0),
		"floor_base": Color(0.10, 0.16, 0.22),
		"floor_alt": Color(0.13, 0.21, 0.29),
		"wall_base": Color(0.16, 0.25, 0.34),
		"particle_color": Color(0.75, 0.96, 1.0, 0.80),
		"particle_gravity": Vector2(0.0, 18.0),
		"arena_theme": "coastal",
	},
	"abyssal": {
		"title": "ABYSSAL TRENCH SANCTUARY",
		"biome_layout": "abyssal_sea_cave",
		"accent": Color(0.16, 0.78, 0.94),
		"secondary": Color(0.32, 0.98, 0.76),
		"floor_base": Color(0.06, 0.11, 0.18),
		"floor_alt": Color(0.08, 0.15, 0.24),
		"wall_base": Color(0.10, 0.17, 0.28),
		"particle_color": Color(0.24, 0.92, 0.98, 0.72),
		"particle_gravity": Vector2(0.0, -14.0),
		"arena_theme": "coastal",
	},
	"storm_ruins": {
		"title": "SKY-SPINE PILLAR SANCTUARY",
		"biome_layout": "sky_pillar_summit",
		"accent": Color(0.38, 0.94, 0.64),
		"secondary": Color(0.96, 0.76, 0.28),
		"floor_base": Color(0.12, 0.13, 0.19),
		"floor_alt": Color(0.16, 0.18, 0.25),
		"wall_base": Color(0.20, 0.22, 0.30),
		"particle_color": Color(0.54, 0.98, 0.72, 0.85),
		"particle_gravity": Vector2(12.0, -10.0),
		"arena_theme": "ruins",
	},
	"astral_rift": {
		"title": "ANCIENT TEMPORAL COLONNADE",
		"biome_layout": "ancient_columned_ruin",
		"accent": Color(0.78, 0.44, 1.0),
		"secondary": Color(0.96, 0.68, 0.24),
		"floor_base": Color(0.11, 0.08, 0.18),
		"floor_alt": Color(0.15, 0.11, 0.24),
		"wall_base": Color(0.19, 0.13, 0.29),
		"particle_color": Color(0.84, 0.56, 1.0, 0.85),
		"particle_gravity": Vector2(0.0, -8.0),
		"arena_theme": "ruins",
	},
	"overgrown_shrine": {
		"title": "OVERGROWN SHRINE SANCTUARY",
		"biome_layout": "ancient_columned_ruin",
		"accent": Color(0.30, 0.94, 0.54),
		"secondary": Color(1.0, 0.82, 0.34),
		"floor_base": Color(0.10, 0.17, 0.13),
		"floor_alt": Color(0.13, 0.22, 0.16),
		"wall_base": Color(0.16, 0.25, 0.18),
		"particle_color": Color(0.46, 0.98, 0.62, 0.78),
		"particle_gravity": Vector2(6.0, -12.0),
		"arena_theme": "forest",
	},
	"solar_ziggurat": {
		"title": "SOLAR-AMBER ZIGGURAT",
		"biome_layout": "solar_amber_ziggurat",
		"accent": Color(1.0, 0.74, 0.22),
		"secondary": Color(0.24, 0.92, 0.74),
		"floor_base": Color(0.17, 0.12, 0.14),
		"floor_alt": Color(0.22, 0.15, 0.16),
		"wall_base": Color(0.24, 0.16, 0.18),
		"particle_color": Color(1.0, 0.84, 0.36, 0.86),
		"particle_gravity": Vector2(6.0, -16.0),
		"arena_theme": "ruins",
	},
}

@export_group("Sanctuary Boss Configuration")
@export var sanctuary_id: String = "sanctuary_distortion_spire"
@export var legendary_species_id: String = "mewtwo"
@export var boss_level: int = 75
@export_enum("volcanic", "glacial", "abyssal", "storm_ruins", "astral_rift", "overgrown_shrine", "solar_ziggurat") var cave_theme: String = "astral_rift"
@export var biome_layout_override: String = ""
@export var shrine_title_override: String = ""
@export var entrance_style_override: String = ""
@export var cry_line_override: String = ""
@export var ambient_cue_override: String = ""
@export var shrine_bgm_override: String = ""
@export var battle_bgm_override: String = ""
@export var arena_hazard_preset: String = "tectonic_pulses"
@export var required_field_gear: PackedStringArray = PackedStringArray()
@export var required_key_item: String = ""
@export var encounter_data: Resource = null # LegendaryEncounterData (.tres preset or auto-built)
@export_file("*.tscn") var battle_scene_path: String = "res://scenes/arena_battle.tscn"
@export var perform_scene_change: bool = true

const EncounterDataScript = preload("res://scripts/world/legendary_encounter_data.gd")
const StaticInteractableScene = preload("res://overworld/StaticLegendaryInteractable.tscn")
const DirectorScript = preload("res://scripts/world/legendary_encounter_director.gd")

var pedestal_node: _SanctuaryPedestal = null
var static_interactable: Node = null
var encounter_director: LegendaryEncounterDirector = null
var deja_vu_stele_node: _SanctuaryDejaVuStele = null
var boss_sprite_node: Sprite2D = null
var ambient_particles: CPUParticles2D = null
var hd2d_shrine_stage: HD2DLegendaryShrineStage = null

var _shrine_spec: Dictionary = {}
var _encounter_launching: bool = false
var _last_battle_context: Dictionary = {}
var _cry_dialogue_layer: CanvasLayer = null
var _cry_dialogue_waiting: bool = false
var _vs_flash_layer: CanvasLayer = null
var _notice_layer: CanvasLayer = null
var _encounter_banner_layer: CanvasLayer = null
var _hidden_cry_hud_layers: Array[CanvasLayer] = []
var _hidden_cry_controls: Array[CanvasItem] = []


func _ready() -> void:
	interior_preset = "custom"
	override_follower_policy = true
	allow_follower = true
	_shrine_spec = LegendaryShrineRegistry.get_shrine_spec(sanctuary_id, legendary_species_id)
	_ensure_encounter_data()
	super._ready()
	var clean_sid := sanctuary_id.strip_edges().to_lower()
	if GameState != null and not clean_sid.is_empty():
		GameState.mark_zone_visited(clean_sid, false, false)
		GameState.set_flag("map_discovered_%s" % clean_sid, true, false)
	if not is_in_group("legendary_sanctuaries"):
		add_to_group("legendary_sanctuaries")
	if not GameState.legendary_state_changed.is_connected(_on_legendary_state_changed):
		GameState.legendary_state_changed.connect(_on_legendary_state_changed)
	_mount_hd2d_shrine_stage()
	_shape_approach()
	_mount_encounter_director_and_interactable()
	refresh_sanctuary_state()
	evaluate_soft_reset_deja_vu()
	_start_shrine_audio()
	if OriginalLegendariesDB.is_original_legendary(legendary_species_id):
		var oe := OriginalLegendariesDB.get_entry(legendary_species_id)
		show_carved_bronze_encounter_banner(
			str(oe.get("encounter_banner_title", "LEGENDARY SANCTUARY")),
			str(oe.get("encounter_banner_subtitle", str(oe.get("display_name", legendary_species_id)).to_upper())),
			Color(str(oe.get("accent_color", "#F4A236")))
		)


func _exit_tree() -> void:
	if GameState.legendary_state_changed.is_connected(_on_legendary_state_changed):
		GameState.legendary_state_changed.disconnect(_on_legendary_state_changed)
	if AudioManager != null:
		AudioManager.stop_ambient_loop(0.35)
	if is_instance_valid(_cry_dialogue_layer):
		_cry_dialogue_layer.queue_free()
	if is_instance_valid(_vs_flash_layer):
		_vs_flash_layer.queue_free()
	if is_instance_valid(_notice_layer):
		_notice_layer.queue_free()
	if is_instance_valid(_encounter_banner_layer):
		_encounter_banner_layer.queue_free()
	_restore_cry_background_huds()


func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(_cry_dialogue_layer):
		return
	var should_advance := false
	if event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			should_advance = true
	elif event is InputEventJoypadButton:
		var jev := event as InputEventJoypadButton
		if jev.pressed and jev.button_index == JOY_BUTTON_A:
			should_advance = true
	if not should_advance and (event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")):
		should_advance = true
	if should_advance:
		advance_cry_dialogue()
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func is_blocking_pause_menu() -> bool:
	if is_instance_valid(_cry_dialogue_layer) or is_instance_valid(_vs_flash_layer) or is_instance_valid(_notice_layer):
		return true
	return super.is_blocking_pause_menu()


func is_cry_dialogue_open() -> bool:
	return is_instance_valid(_cry_dialogue_layer)


func advance_cry_dialogue() -> bool:
	if not is_instance_valid(_cry_dialogue_layer):
		return false
	_cry_dialogue_waiting = false
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -4.0)
	_cry_dialogue_layer.queue_free()
	_cry_dialogue_layer = null
	_restore_cry_background_huds()
	cry_dialogue_advanced.emit()
	return true


func get_resolved_biome_layout() -> String:
	if not biome_layout_override.strip_edges().is_empty():
		return biome_layout_override.strip_edges().to_lower()
	if _shrine_spec.has("biome_layout") and not str(_shrine_spec["biome_layout"]).is_empty():
		return str(_shrine_spec["biome_layout"]).to_lower()
	var cfg := get_theme_config()
	return str(cfg.get("biome_layout", "ancient_columned_ruin"))


func get_resolved_audio_profile() -> Dictionary:
	var bdef := LegendaryShrineRegistry.get_biome_audio_defaults(get_resolved_biome_layout())
	var amb := ambient_cue_override.strip_edges().to_lower()
	if amb.is_empty():
		amb = str(_shrine_spec.get("ambient_cue", bdef.get("ambient_cue", "amb_ancient_ruin")))
	var sbgm := shrine_bgm_override.strip_edges().to_lower()
	if sbgm.is_empty():
		sbgm = str(_shrine_spec.get("shrine_bgm", bdef.get("shrine_bgm", "bgm_shrine_ancient_ruin")))
	var bbgm := battle_bgm_override.strip_edges().to_lower()
	if bbgm.is_empty():
		bbgm = str(_shrine_spec.get("battle_bgm", bdef.get("battle_bgm", "battle_legendary")))
	return {
		"ambient_cue": amb,
		"shrine_bgm": sbgm,
		"battle_bgm": bbgm,
	}


func get_resolved_entrance_style() -> String:
	if not entrance_style_override.strip_edges().is_empty():
		return entrance_style_override.strip_edges().to_lower()
	return str(_shrine_spec.get("entrance_style", "flare_primal"))


func get_resolved_cry_line(disp_name: String) -> String:
	if not cry_line_override.strip_edges().is_empty():
		return cry_line_override.strip_edges()
	var sp_line := str(_shrine_spec.get("cry_line", "")).strip_edges()
	if not sp_line.is_empty():
		return sp_line
	return "%s lets out a resonant prehistoric roar!" % disp_name


func _resolve_preset_defaults() -> void:
	var cfg: Dictionary = get_theme_config()
	if room_size.x <= 16.0 or room_size.y <= 16.0:
		room_size = Vector2(304.0, 224.0)
	accent_color = cfg["accent"] as Color
	secondary_accent = cfg["secondary"] as Color
	_floor_base = cfg["floor_base"] as Color
	_floor_alt = cfg["floor_alt"] as Color
	_wall_base = cfg["wall_base"] as Color
	if not shrine_title_override.strip_edges().is_empty():
		_title_text = shrine_title_override.strip_edges().to_upper()
	elif _shrine_spec.has("shrine_title") and not str(_shrine_spec["shrine_title"]).is_empty():
		_title_text = str(_shrine_spec["shrine_title"]).to_upper()
	else:
		_title_text = str(cfg["title"])


func get_theme_config() -> Dictionary:
	var key := cave_theme.strip_edges().to_lower()
	if CAVE_THEMES.has(key):
		return CAVE_THEMES[key] as Dictionary
	return CAVE_THEMES["astral_rift"] as Dictionary


func _mount_hd2d_shrine_stage() -> void:
	## Hides legacy flat 2D interior visuals while keeping authoritative 2D collision/player logic,
	## and mounts our true HD-2D 3D Legendary Shrine Diorama!
	if is_instance_valid(_void_backdrop):
		_void_backdrop.visible = false
	if is_instance_valid(_room_visual):
		_room_visual.visible = false
	if is_instance_valid(_exit_pad_visual):
		_exit_pad_visual.visible = false
	if is_instance_valid(ambient_particles):
		ambient_particles.visible = false
	if is_instance_valid(entities_layer):
		entities_layer.modulate.a = 0.0
	if is_instance_valid(player):
		player.use_3d_interact_prompt = true
		var p_pill := player.get_interact_prompt_pill()
		if is_instance_valid(p_pill):
			p_pill.visible = false
	if is_instance_valid(active_camera):
		active_camera.enabled = false

	var cfg := get_theme_config()
	hd2d_shrine_stage = HD2DLegendaryShrineStage.new()
	hd2d_shrine_stage.name = "HD2DLegendaryShrineStage"
	add_child(hd2d_shrine_stage)
	hd2d_shrine_stage.setup_from_chamber(
		self,
		get_resolved_biome_layout(),
		legendary_species_id,
		cfg["accent"] as Color,
		cfg["secondary"] as Color
	)


# Each side of the walk is a chain of convex rock faces. Both simulation and
# rendering use the surveyed banks, including the return to the south exit.
func _shape_approach() -> void:
	var form := hd2d_shrine_stage.terrain
	var ledges := StaticBody2D.new()
	ledges.name = "ApproachBanks"
	ledges.collision_layer = 2
	ledges.collision_mask = 0
	entities_layer.add_child(ledges)
	var rows: Array[Vector3] = [form.road[0]]
	for i in range(1,form.road.size()):
		for sample in range(1,6):
			var z := lerpf(form.road[i-1].z,form.road[i].z,sample*.2)
			var edge := form.banks(z)
			rows.append(Vector3(edge.x,edge.y,z))
	rows.push_front(Vector3(-2,2,8))
	rows.append(Vector3(-2.6,2.6,-0.3))
	rows.append(Vector3(-2.6,2.6,-1.3))
	for i in range(1,rows.size()):
		var a := rows[i-1]
		var b := rows[i]
		for side in 2:
			var outside := -10.0 if side == 0 else 10.0
			var wall := CollisionPolygon2D.new()
			wall.polygon = PackedVector2Array([Vector2(a[side],a.z),Vector2(b[side],b.z),
				Vector2(outside,b.z),Vector2(outside,a.z)])
			wall.scale = Vector2(24,24)
			wall.position.y = -31.2
			ledges.add_child(wall)
	_add_wall_segment(ledges, Rect2(-190,-165,380,105))
	var tablet := Vector3(-1.75,0.66,0.0)
	var sprite := Sprite3D.new()
	sprite.name = "WatcherStele"
	sprite.texture = preload("res://assets/tiles/legendary_domains/prop_faraway_moss_tablet.png")
	sprite.position = tablet + Vector3.UP*0.55
	sprite.pixel_size = 1.1/sprite.texture.get_height()
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	hd2d_shrine_stage.add_child(sprite)
	deja_vu_stele_node.position = Vector2(-42,-31)
	var twin := entities_layer.get_node_or_null("GagNPC_MirrorDoppelganger") as Node2D
	if twin != null:
		var reflection := HD2DSpriteBillboard.new()
		reflection.set_character_role(OverworldPlayer.resolve_active_player_role(false), 1.16)
		reflection.position = Vector3(twin.position.x/24.0,0.68,twin.position.y/24.0+1.3)
		reflection.set_facing_dir(Vector2.DOWN)
		hd2d_shrine_stage.add_child(reflection)
	if is_instance_valid(player):
		var edges := form.banks(player.position.y/24.0 + 1.3)
		if player.position.x < edges.x*24 or player.position.x > edges.y*24 or player.position.y < -54:
			player.position = entry_spawn.position


func _start_shrine_audio() -> void:
	if AudioManager == null:
		return
	var prof := get_resolved_audio_profile()
	var amb := str(prof.get("ambient_cue", ""))
	var sbgm := str(prof.get("shrine_bgm", ""))
	if not amb.is_empty():
		AudioManager.play_ambient_loop(amb, 0.55, -13.0)
	if not sbgm.is_empty():
		AudioManager.play_bgm(sbgm, 0.65)


func _populate_preset_contents() -> void:
	var cfg := get_theme_config()
	var rect := get_room_rect()

	# 1. Fallback 2D particles (hidden when HD-2D 3D stage is active)
	ambient_particles = CPUParticles2D.new()
	ambient_particles.name = "SanctuaryParticles"
	ambient_particles.position = Vector2(0.0, rect.position.y + rect.size.y * 0.45)
	ambient_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	ambient_particles.emission_rect_extents = Vector2(rect.size.x * 0.42, rect.size.y * 0.36)
	ambient_particles.amount = 22
	ambient_particles.lifetime = 2.6
	ambient_particles.gravity = cfg["particle_gravity"] as Vector2
	ambient_particles.initial_velocity_min = 4.0
	ambient_particles.initial_velocity_max = 12.0
	ambient_particles.scale_amount_min = 1.5
	ambient_particles.scale_amount_max = 3.0
	ambient_particles.color = cfg["particle_color"] as Color
	ambient_particles.z_index = 4
	add_child(ambient_particles)

	# The fallback artwork shares its origin with the single encounter collider.
	pedestal_node = _SanctuaryPedestal.new()
	pedestal_node.name = "SanctuaryPedestal"
	pedestal_node.owner_chamber = self
	pedestal_node.position = Vector2(0.0, -34.0)
	pedestal_node.accent_color = cfg["accent"] as Color
	pedestal_node.secondary_color = cfg["secondary"] as Color
	entities_layer.add_child(pedestal_node)

	boss_sprite_node = Sprite2D.new()
	boss_sprite_node.name = "LegendaryIdleSprite"
	boss_sprite_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	boss_sprite_node.position = Vector2(0.0, -24.0)
	boss_sprite_node.z_index = 3
	pedestal_node.add_child(boss_sprite_node)

	# 3. Carved Ruin Watcher Stele (reacts with soft_reset_deja_vu on 3rd+ consecutive reload!)
	deja_vu_stele_node = _SanctuaryDejaVuStele.new()
	deja_vu_stele_node.name = "SanctuaryWatcherStele"
	deja_vu_stele_node.owner_chamber = self
	deja_vu_stele_node.position = Vector2(-42.0, -4.0)
	entities_layer.add_child(deja_vu_stele_node)

	_apply_boss_sprite_texture()


func _apply_boss_sprite_texture() -> void:
	if not is_instance_valid(boss_sprite_node):
		return
	PortedDexLoader.ensure_loaded()
	var sp_key := legendary_species_id.strip_edges().to_lower()
	var tex: Texture2D = FusionSpriteBuilder._resolve_base_texture(sp_key)
	if tex == null:
		tex = PortedDexLoader.get_base_sprite(sp_key)
	if tex == null:
		tex = BW2SpriteAtlas.get_species_texture(sp_key)
	boss_sprite_node.texture = tex
	boss_sprite_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if tex != null:
		var max_dim := maxf(float(tex.get_width()), float(tex.get_height()))
		var sc := clampf(62.0 / maxf(1.0, max_dim), 0.40, 1.40)
		boss_sprite_node.scale = Vector2(sc, sc)


func is_boss_captured() -> bool:
	if GameState == null:
		return false
	if GameState.is_legendary_captured(sanctuary_id):
		return true
	var sp_clean := legendary_species_id.strip_edges().to_lower()
	return not sp_clean.is_empty() and GameState.is_species_caught(sp_clean)


func is_boss_present() -> bool:
	return get_canonical_legendary_status() == "UNVISITED"


func get_canonical_legendary_status() -> String:
	if is_boss_captured():
		return "CAUGHT"
	return GameState.get_legendary_canonical_status(sanctuary_id)


func _has_required_key_relic(req_item: String) -> bool:
	if req_item.is_empty() or GameState == null:
		return true
	if int(GameState.bag.get(req_item, 0)) > 0:
		return true
	if bool(GameState.get_flag("has_" + req_item, false)) or bool(GameState.get_flag(req_item + "_unlocked", false)):
		return true
	return false


func can_access_sanctuary() -> Dictionary:
	var missing_gear: Array[String] = []
	for raw_g in required_field_gear:
		var g_id := str(raw_g).strip_edges().to_lower()
		if not g_id.is_empty() and not GameState.has_field_gear(g_id):
			missing_gear.append(g_id)

	var missing_key := ""
	var req_item := required_key_item.strip_edges().to_lower()
	if not req_item.is_empty() and not _has_required_key_relic(req_item):
		missing_key = req_item

	var allowed := missing_gear.is_empty() and missing_key.is_empty()
	var reason := ""
	if not missing_gear.is_empty():
		var gear_names: PackedStringArray = PackedStringArray()
		for g in missing_gear:
			var g_meta: Dictionary = GameState.get_field_gear_data(g)
			gear_names.append(str(g_meta.get("display_name", g.replace("_", " "))).to_upper())
		reason = "REQUIRES FIELD GEAR: %s" % ", ".join(gear_names)
	elif not missing_key.is_empty():
		var key_disp := missing_key.replace("_", " ").to_upper()
		if GameState.KEY_ITEMS_CATALOG.has(missing_key):
			key_disp = str((GameState.KEY_ITEMS_CATALOG[missing_key] as Dictionary).get("display_name", key_disp)).to_upper()
		reason = "THE AGED-BRONZE PEDESTAL AWAITS THE %s (KEY POCKET)." % key_disp

	return {
		"allowed": allowed,
		"missing_gear": missing_gear,
		"missing_key_item": missing_key,
		"reason": reason,
	}


func refresh_sanctuary_state() -> void:
	var present := is_boss_present()
	var access := can_access_sanctuary()
	var unlocked := bool(access["allowed"])
	if is_instance_valid(boss_sprite_node):
		boss_sprite_node.visible = present
	if is_instance_valid(pedestal_node):
		pedestal_node.boss_present = present
		pedestal_node.access_locked = not unlocked
		pedestal_node.queue_redraw()
	if is_instance_valid(hd2d_shrine_stage):
		hd2d_shrine_stage.set_boss_visible(present)
		hd2d_shrine_stage.set_relic_inserted(unlocked and (not required_key_item.strip_edges().is_empty()))
		if present and encounter_data != null and bool(encounter_data.get("starts_sealed")):
			hd2d_shrine_stage.setup_sealed_state_for_style(
				str(encounter_data.call("get_cinematic_style_name")),
				encounter_data.get("element_color") as Color,
				encounter_data.get("secondary_color") as Color
			)
	if is_instance_valid(static_interactable) and static_interactable.has_method("refresh_from_save_flag"):
		static_interactable.call("refresh_from_save_flag")


func _ensure_encounter_data() -> void:
	if encounter_data != null:
		return
	var auto_d: Resource = EncounterDataScript.from_shrine_spec(_shrine_spec)
	if not legendary_species_id.strip_edges().is_empty():
		auto_d.set("species_id", legendary_species_id.strip_edges().to_lower())
	auto_d.set("level", boss_level)
	if not sanctuary_id.strip_edges().is_empty():
		auto_d.set("encounter_flag", sanctuary_id.strip_edges().to_lower())
	if not required_key_item.strip_edges().is_empty():
		auto_d.set("required_key_item", required_key_item.strip_edges().to_lower())
	if not cry_line_override.strip_edges().is_empty():
		auto_d.set("roar_dialogue_line", cry_line_override.strip_edges())
	if not battle_bgm_override.strip_edges().is_empty():
		auto_d.set("encounter_bgm", battle_bgm_override.strip_edges().to_lower())
	encounter_data = auto_d


func get_or_create_encounter_director() -> LegendaryEncounterDirector:
	if is_instance_valid(encounter_director):
		return encounter_director
	encounter_director = DirectorScript.new()
	encounter_director.name = "LegendaryEncounterDirector"
	encounter_director.battle_scene_path = battle_scene_path
	add_child(encounter_director)
	return encounter_director


func _mount_encounter_director_and_interactable() -> void:
	get_or_create_encounter_director()
	if StaticInteractableScene != null and is_instance_valid(entities_layer):
		static_interactable = StaticInteractableScene.instantiate()
		static_interactable.name = "StaticLegendaryInteractable"
		static_interactable.position = pedestal_node.position
		entities_layer.add_child(static_interactable)
		if static_interactable.has_method("configure"):
			static_interactable.call("configure", encounter_data, self, hd2d_shrine_stage, is_instance_valid(hd2d_shrine_stage))
		static_interactable.set("perform_scene_change", perform_scene_change)


func _on_legendary_state_changed(entity_id: String, _new_state: String) -> void:
	if entity_id == sanctuary_id.strip_edges().to_lower():
		refresh_sanctuary_state()
		if not is_boss_present() and GagEncounterManager != null:
			GagEncounterManager.clear_soft_reset_counter(sanctuary_id)


func evaluate_soft_reset_deja_vu(distance_tiles_override: float = -1.0) -> int:
	## Systemic soft_reset_deja_vu hook: tracks consecutive loads within 3 tiles of an unresolved
	## static Legendary sanctuary boss. On 3rd+ consecutive reload, the Watcher Stele swaps text!
	if GagEncounterManager == null:
		return 0
	var present := is_boss_present()
	var dist_tiles := distance_tiles_override
	if dist_tiles < 0.0:
		if is_instance_valid(player) and is_instance_valid(pedestal_node):
			dist_tiles = player.global_position.distance_to(pedestal_node.global_position) / 16.0
		else:
			dist_tiles = 99.0
	return GagEncounterManager.record_load_near_static_encounter(sanctuary_id, dist_tiles, present, sanctuary_id)


func get_watcher_stele_line() -> String:
	var fallback := "Ancient amber runes warn: 'Those who face the slumbering anomaly must stand firm.'"
	if GagEncounterManager != null:
		return GagEncounterManager.get_soft_reset_deja_vu_line(sanctuary_id, fallback)
	return fallback


func get_last_battle_context() -> Dictionary:
	return _last_battle_context.duplicate(true)


func show_awakened_cry_showcase() -> void:
	## Deterministic showcase framing for HD-2D visual inspection:
	## inner walkway camera tilt + glowing Key Relic + awakening aura + carved-basalt Cry Dialogue Box!
	if is_instance_valid(player):
		player.position = Vector2(0.0, 12.0)
		player.set_facing(Vector2.UP)
	if is_instance_valid(hd2d_shrine_stage):
		hd2d_shrine_stage.set_showcase_awakened_pose()
	PortedDexLoader.ensure_loaded()
	var sp_key := legendary_species_id.strip_edges().to_lower()
	var sp_meta := GameState.get_species_data(sp_key)
	var disp_name := str(sp_meta.get("display_name", sp_key.capitalize()))
	_show_cry_dialogue_box(disp_name, sp_key, get_resolved_cry_line(disp_name))


func trigger_sanctuary_encounter(interactor: OverworldPlayer = null, wait_for_dialogue_in_preview: bool = false) -> Dictionary:
	if _encounter_launching:
		return { "ok": false, "reason": "launching" }

	if is_boss_captured():
		var msg := "The ancient amber pedestal rests silent — this Legendary has already been captured and registered in your Paleodex."
		_show_notice("SANCTUARY CLEARED", msg, Color("#56E394"))
		sanctuary_already_captured.emit(sanctuary_id)
		return { "ok": false, "reason": "already_captured" }

	var access := can_access_sanctuary()
	if not bool(access["allowed"]):
		if sanctuary_id.strip_edges().to_lower() == "shrine_quetzalquaza" and MissionManager != null and MissionManager.has_method("ensure_sun_plume_covenant_hint"):
			MissionManager.ensure_sun_plume_covenant_hint()
		if is_instance_valid(static_interactable) and static_interactable.has_method("_show_carved_bronze_inscription"):
			var ins_t := str(encounter_data.get("sealed_inscription_title")) if encounter_data != null else "RELIC PEDESTAL SEALED"
			var ins_b := str(encounter_data.call("get_resolved_sealed_inscription")) if encounter_data != null else str(access["reason"])
			static_interactable.call("_show_carved_bronze_inscription", ins_t, ins_b, Color("#F4A236"))
		else:
			_show_notice("RELIC PEDESTAL SEALED", str(access["reason"]), Color("#F4A236"))
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, -2.0)
		sanctuary_access_denied.emit(sanctuary_id, access)
		return { "ok": false, "reason": "access_denied", "details": access }

	_encounter_launching = true
	_ensure_encounter_data()
	var dir := get_or_create_encounter_director()
	dir.battle_scene_path = battle_scene_path
	var acting_player := interactor if is_instance_valid(interactor) else player
	var preview_fast := (not perform_scene_change) and (not wait_for_dialogue_in_preview)

	var dir_res: Dictionary = await dir.play_static_encounter(encounter_data, {
		"chamber": self,
		"stage_3d": hd2d_shrine_stage,
		"interactable": static_interactable,
		"player": acting_player,
		"perform_scene_change": perform_scene_change,
		"auto_confirm_dialogue": preview_fast,
		"fast_mode": preview_fast,
	})
	var ctx: Dictionary = dir_res.get("battle_context", {}) as Dictionary
	if not ctx.is_empty():
		ctx["cave_theme"] = cave_theme
		ctx["biome_layout"] = get_resolved_biome_layout()
		_last_battle_context = ctx.duplicate(true)
		sanctuary_battle_requested.emit(sanctuary_id, ctx.duplicate(true))

	if not perform_scene_change:
		_encounter_launching = false
		if is_instance_valid(acting_player):
			acting_player.set_movement_locked(false)

	return { "ok": bool(dir_res.get("ok", false)), "battle_context": ctx }


func _show_cry_dialogue_box(disp_name: String, sp_key: String, line_text: String) -> void:
	## Carved aged-bronze (#8C6239) & dark-basalt (#1A1B20) 9-slice Legendary Cry Dialogue Box
	## with riveted corner brackets, engraved scrollwork, glowing amber corner diamonds,
	## opaque matte dark-slate interior (#14161E), and recessed riveted bronze portrait bezel!
	if is_instance_valid(_cry_dialogue_layer):
		_cry_dialogue_layer.queue_free()
	_suppress_cry_background_huds()
	_cry_dialogue_waiting = true
	_cry_dialogue_layer = CanvasLayer.new()
	_cry_dialogue_layer.name = "LegendaryCryDialogueLayer"
	_cry_dialogue_layer.layer = 82
	add_child(_cry_dialogue_layer)
	if MesozoicUIStyle != null:
		MesozoicUIStyle.register_active_dialogue(_cry_dialogue_layer)

	var fnt := MesozoicUIStyle.get_pixel_font()
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	margin.offset_top = -70.0
	margin.offset_bottom = -6.0
	margin.offset_left = 10.0
	margin.offset_right = -10.0
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cry_dialogue_layer.add_child(margin)

	var panel := PanelContainer.new()
	panel.name = "LegendaryCryPanel"
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 13.0, 10.0, 13.0, 10.0))
	margin.add_child(panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 9)
	panel.add_child(hb)

	# Recessed, riveted aged-bronze square bezel for Boss Roaring Portrait on left!
	var p_frame := PanelContainer.new()
	p_frame.name = "BossPortraitBezel"
	p_frame.custom_minimum_size = Vector2(42.0, 42.0)
	p_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p_frame.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_bronze", 4.0, 4.0, 4.0, 4.0))
	hb.add_child(p_frame)

	var ptr := TextureRect.new()
	ptr.name = "BossPortraitSprite"
	var sp_tex: Texture2D = null
	var roar_port_path := "res://assets/sprites/legendaries/%s_portrait_roar.png" % sp_key.strip_edges().to_lower()
	if ResourceLoader.exists(roar_port_path):
		sp_tex = ResourceLoader.load(roar_port_path) as Texture2D
	if sp_tex == null:
		sp_tex = FusionSpriteBuilder._resolve_base_texture(sp_key)
	if sp_tex == null:
		sp_tex = PortedDexLoader.get_base_sprite(sp_key)
	if sp_tex == null:
		sp_tex = BW2SpriteAtlas.get_species_texture(sp_key)
	ptr.texture = sp_tex
	ptr.custom_minimum_size = Vector2(34.0, 34.0)
	ptr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ptr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	ptr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p_frame.add_child(ptr)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vb.add_theme_constant_override("separation", 3)
	hb.add_child(vb)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 5)
	vb.add_child(top_row)

	# Crisp glowing 4-point pixel amber spark icon
	var spark_icon := TextureRect.new()
	spark_icon.name = "BossSparkIcon"
	spark_icon.texture = MesozoicUIStyle.make_amber_spark4_icon(9)
	spark_icon.custom_minimum_size = Vector2(9.0, 9.0)
	spark_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spark_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spark_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top_row.add_child(spark_icon)

	var spk := Label.new()
	spk.name = "BossSpeakerLabel"
	spk.text = "%s  LV.%d" % [disp_name.to_upper(), boss_level]
	spk.add_theme_font_override("font", fnt)
	spk.add_theme_font_size_override("font_size", 8)
	spk.add_theme_color_override("font_color", Color("#FFD872"))
	spk.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	spk.add_theme_constant_override("shadow_offset_x", 1)
	spk.add_theme_constant_override("shadow_offset_y", 1)
	top_row.add_child(spk)

	var tag := Label.new()
	tag.name = "BossSubtitleTag"
	var custom_tag := str(_shrine_spec.get("encounter_banner_title", "")).strip_edges()
	if custom_tag.is_empty() and encounter_data != null and "title_tag" in encounter_data:
		custom_tag = str(encounter_data.get("title_tag")).strip_edges()
	tag.text = "[%s]" % (custom_tag.to_upper() if not custom_tag.is_empty() else "ANCIENT AWAKENING")
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tag.add_theme_font_override("font", fnt)
	tag.add_theme_font_size_override("font_size", 6)
	tag.add_theme_color_override("font_color", Color("#E6C68C"))
	tag.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	tag.add_theme_constant_override("shadow_offset_x", 1)
	tag.add_theme_constant_override("shadow_offset_y", 1)
	top_row.add_child(tag)

	var body_pad := MarginContainer.new()
	body_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_pad.add_theme_constant_override("margin_right", 14)
	vb.add_child(body_pad)

	var body := Label.new()
	body.name = "BossCryBodyLabel"
	body.text = line_text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_override("font", fnt)
	body.add_theme_font_size_override("font_size", 6)
	body.add_theme_color_override("font_color", Color("#F6F0E4"))
	body.add_theme_color_override("font_shadow_color", Color("#090A0E"))
	body.add_theme_constant_override("shadow_offset_x", 1)
	body.add_theme_constant_override("shadow_offset_y", 1)
	body.add_theme_constant_override("line_spacing", 2)
	body_pad.add_child(body)

	# Dedicated Crisp Animated Blinking Amber ▼ Chevron anchored cleanly at bottom-right!
	var chev_holder := Control.new()
	chev_holder.name = "AmberChevronHolder"
	chev_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	chev_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(chev_holder)

	var chev := _BossAmberChevron.new()
	chev.name = "BossDialogChevron"
	chev.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	chev.offset_left = -20.0
	chev.offset_top = -17.0
	chev.offset_right = -10.0
	chev.offset_bottom = -9.0
	chev_holder.add_child(chev)


func _suppress_cry_background_huds() -> void:
	if not is_inside_tree() or get_tree() == null or get_tree().root == null:
		return
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is CanvasLayer:
			var cl := cur as CanvasLayer
			if cl.visible and cl != _cry_dialogue_layer and cl != _vs_flash_layer:
				var nm := cl.name.to_lower()
				var is_cutscene_layer := (
					nm.contains("shimmer")
					or nm.contains("cinematic")
					or nm.contains("powerflex")
					or nm.contains("director")
					or nm.contains("legendarycrydialogue")
					or nm.contains("legendaryvsflash")
					or nm.contains("flashwipe")
					or nm.contains("pixelfade")
				)
				if not is_cutscene_layer:
					cl.visible = false
					if not _hidden_cry_hud_layers.has(cl):
						_hidden_cry_hud_layers.append(cl)
		for ch in cur.get_children():
			stack.append(ch)
	if is_instance_valid(player):
		var pill := player.get_interact_prompt_pill()
		if is_instance_valid(pill) and pill.visible:
			pill.visible = false
			if not _hidden_cry_controls.has(pill):
				_hidden_cry_controls.append(pill)


func _restore_cry_background_huds() -> void:
	for cl in _hidden_cry_hud_layers:
		if is_instance_valid(cl):
			cl.visible = true
	_hidden_cry_hud_layers.clear()
	for ctrl in _hidden_cry_controls:
		if is_instance_valid(ctrl):
			ctrl.visible = false
	_hidden_cry_controls.clear()


func show_carved_bronze_encounter_banner(title_text: String, subtitle_text: String, accent_col: Color = Color("#F4A236")) -> CanvasLayer:
	## Displays a unique carved aged-bronze & dark-basalt 9-slice encounter banner (0 StyleBoxFlat!)
	## at the top of any Original Amber Epoch Legendary Shrine!
	if is_instance_valid(_encounter_banner_layer):
		_encounter_banner_layer.queue_free()
		_encounter_banner_layer = null
	_encounter_banner_layer = CanvasLayer.new()
	_encounter_banner_layer.name = "CarvedBronzeEncounterBannerLayer"
	_encounter_banner_layer.layer = 66
	add_child(_encounter_banner_layer)

	var top_wrap := MarginContainer.new()
	top_wrap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_wrap.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top_wrap.offset_top = 6.0
	top_wrap.offset_right = -6.0
	top_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_encounter_banner_layer.add_child(top_wrap)

	var panel := PanelContainer.new()
	panel.name = "CarvedBronzeEncounterBanner"
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 4.0, 10.0, 4.0))
	top_wrap.add_child(panel)

	var fnt := MesozoicUIStyle.get_pixel_font()
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(hb)

	var spk_l := TextureRect.new()
	spk_l.texture = MesozoicUIStyle.make_amber_spark4_icon(9)
	spk_l.custom_minimum_size = Vector2(9.0, 9.0)
	spk_l.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spk_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spk_l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hb.add_child(spk_l)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(vb)

	var t_lbl := Label.new()
	t_lbl.name = "EncounterBannerTitle"
	t_lbl.text = title_text.to_upper()
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t_lbl.add_theme_font_override("font", fnt)
	t_lbl.add_theme_font_size_override("font_size", 7)
	t_lbl.add_theme_color_override("font_color", accent_col.lerp(Color("#FFF6D8"), 0.55))
	t_lbl.add_theme_color_override("font_shadow_color", Color("#09080C"))
	t_lbl.add_theme_constant_override("shadow_offset_x", 1)
	t_lbl.add_theme_constant_override("shadow_offset_y", 1)
	vb.add_child(t_lbl)

	var s_lbl := Label.new()
	s_lbl.name = "EncounterBannerSubtitle"
	s_lbl.text = subtitle_text.to_upper()
	s_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_lbl.add_theme_font_override("font", fnt)
	s_lbl.add_theme_font_size_override("font_size", 5)
	s_lbl.add_theme_color_override("font_color", Color("#E8D6B4"))
	s_lbl.add_theme_color_override("font_shadow_color", Color("#09080C"))
	s_lbl.add_theme_constant_override("shadow_offset_x", 1)
	s_lbl.add_theme_constant_override("shadow_offset_y", 1)
	vb.add_child(s_lbl)

	var spk_r := TextureRect.new()
	spk_r.texture = MesozoicUIStyle.make_amber_spark4_icon(9)
	spk_r.custom_minimum_size = Vector2(9.0, 9.0)
	spk_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spk_r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spk_r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hb.add_child(spk_r)

	return _encounter_banner_layer


func get_encounter_banner_node() -> Control:
	if is_instance_valid(_encounter_banner_layer):
		return _encounter_banner_layer.find_child("CarvedBronzeEncounterBanner", true, false) as Control
	return null


func _play_camera_shake(duration: float, magnitude: float) -> void:
	if TrainerSettings != null and not TrainerSettings.screen_shake_enabled:
		return
	if is_instance_valid(hd2d_shrine_stage):
		hd2d_shrine_stage.add_camera_shake(0.75)
		return
	if not is_instance_valid(active_camera) or not is_inside_tree():
		return
	var orig_offset := active_camera.offset
	var tw := create_tween()
	var steps := 6
	var dt := duration / float(steps)
	for i in range(steps):
		var decay := 1.0 - float(i) / float(steps)
		var jitter := Vector2(randf_range(-magnitude, magnitude), randf_range(-magnitude, magnitude)) * decay
		tw.tween_property(active_camera, "offset", orig_offset + jitter, dt)
	tw.tween_property(active_camera, "offset", orig_offset, 0.04)


func _build_vs_flash_instant(disp_name: String) -> void:
	if is_instance_valid(_vs_flash_layer):
		_vs_flash_layer.queue_free()
	_vs_flash_layer = CanvasLayer.new()
	_vs_flash_layer.name = "LegendaryVSFlash"
	_vs_flash_layer.layer = 92
	add_child(_vs_flash_layer)

	var cfg := get_theme_config()
	var accent: Color = cfg["accent"] as Color

	var flash := ColorRect.new()
	flash.name = "StrobeFlashRect"
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.color = Color(1.0, 0.96, 0.88, 0.35)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vs_flash_layer.add_child(flash)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vs_flash_layer.add_child(center)

	var banner := PanelContainer.new()
	banner.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	banner.custom_minimum_size = Vector2(316.0, 48.0)
	banner.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_basalt_9slice(10, 8, true))
	center.add_child(banner)

	var lbl := Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.text = "✦ LEGENDARY ENCOUNTER ✦\nVS %s  [LV.%d]" % [disp_name.to_upper(), boss_level]
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", Color("#FFE596"))
	lbl.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
	banner.add_child(lbl)


func _play_legendary_vs_flash(disp_name: String) -> void:
	_build_vs_flash_instant(disp_name)
	var flash := _vs_flash_layer.get_node_or_null("StrobeFlashRect") as ColorRect
	var tw := create_tween()
	if is_instance_valid(flash):
		# Classic Pokémon pre-battle triple strobe flash!
		for _i in range(3):
			tw.tween_property(flash, "color:a", 0.88, 0.06)
			tw.tween_property(flash, "color:a", 0.14, 0.08)
		tw.tween_property(flash, "color:a", 0.96, 0.16)
	else:
		tw.tween_interval(0.55)
	await tw.finished
	if is_instance_valid(_vs_flash_layer):
		_vs_flash_layer.queue_free()
		_vs_flash_layer = null


func _show_notice(title: String, body: String, border: Color) -> void:
	if is_instance_valid(_notice_layer):
		_notice_layer.queue_free()
	if is_instance_valid(_encounter_banner_layer):
		_encounter_banner_layer.queue_free()
	_notice_layer = CanvasLayer.new()
	_notice_layer.layer = 80
	add_child(_notice_layer)

	var panel := PanelContainer.new()
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.position = Vector2(18.0, 174.0)
	panel.size = Vector2(348.0, 52.0)
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_basalt_9slice(8, 6, border == Color("#F4A236")))
	_notice_layer.add_child(panel)

	var fnt := MesozoicUIStyle.get_pixel_font()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	panel.add_child(v)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 8)
	t.add_theme_color_override("font_color", border)
	t.add_theme_font_override("font", fnt)
	v.add_child(t)

	var b := Label.new()
	b.text = body
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size", 6)
	b.add_theme_color_override("font_color", Color("#F5EFE6"))
	b.add_theme_font_override("font", fnt)
	v.add_child(b)

	if is_inside_tree() and is_instance_valid(_notice_layer):
		var notice_ref := _notice_layer
		var close_notice := func() -> void:
			if is_instance_valid(notice_ref):
				notice_ref.queue_free()
			if _notice_layer == notice_ref:
				_notice_layer = null
		var n_tw := _notice_layer.create_tween()
		n_tw.tween_interval(2.6)
		n_tw.tween_callback(close_notice)
		HD2DDialogueBox.attach_dismiss_on_confirm(notice_ref, n_tw, close_notice)


# ==============================================================================
# Authoritative 2D Pedestal Interactable (synced 1:1 to 3D Aged-Bronze Pedestal)
# ==============================================================================

class _SanctuaryPedestal extends Node2D:
	var owner_chamber: LegendarySanctuaryChamber = null
	var accent_color: Color = Color(0.78, 0.44, 1.0)
	var secondary_color: Color = Color(0.24, 0.96, 1.0)
	var boss_present: bool = true
	var access_locked: bool = false
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _process(delta: float) -> void:
		_t += delta
		if owner_chamber != null and is_instance_valid(owner_chamber.boss_sprite_node) and boss_present:
			owner_chamber.boss_sprite_node.position.y = -24.0 + sin(_t * 3.2) * 3.0
		queue_redraw()

	func _draw() -> void:
		if owner_chamber != null and is_instance_valid(owner_chamber.hd2d_shrine_stage):
			return
		var pulse := 0.55 + 0.45 * sin(_t * 4.0)
		draw_rect(Rect2(-22.0, -10.0, 44.0, 20.0), Color(0.11, 0.13, 0.20))
		draw_rect(Rect2(-22.0, -10.0, 44.0, 20.0), accent_color if boss_present else Color(0.36, 0.42, 0.52), false, 1.5)
		draw_rect(Rect2(-14.0, -6.0, 28.0, 12.0), Color(0.05, 0.08, 0.14))
		if boss_present:
			var ring_col := Color(1.0, 0.36, 0.36, 0.75 * pulse) if access_locked else Color(accent_color.r, accent_color.g, accent_color.b, 0.80 * pulse)
			draw_arc(Vector2(0.0, -2.0), 18.0 + sin(_t * 3.0) * 1.5, 0.0, TAU, 24, ring_col, 1.5)
			draw_circle(Vector2(0.0, -2.0), 5.0, Color(secondary_color.r, secondary_color.g, secondary_color.b, 0.45 * pulse))
		else:
			draw_line(Vector2(-10.0, 0.0), Vector2(10.0, 0.0), Color(0.34, 0.88, 0.70, 0.45), 1.0)


class _SanctuaryDejaVuStele extends StaticBody2D:
	var owner_chamber: LegendarySanctuaryChamber = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		collision_layer = 2
		collision_mask = 0
		add_to_group("interactables")
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(14.0, 10.0)
		col.shape = sh
		add_child(col)

	func get_interact_prompt() -> String:
		return "READ WATCHER STELE"

	func interact(player_node: OverworldPlayer = null) -> void:
		if owner_chamber == null or GagEncounterManager == null:
			return
		var line := owner_chamber.get_watcher_stele_line()
		var is_dv := GagEncounterManager.is_soft_reset_deja_vu_active(owner_chamber.sanctuary_id)
		var spk := "RUIN WATCHER" if is_dv else "ANCIENT STELE"
		var pid := "campfire_lorekeeper" if is_dv else ""
		GagEncounterManager.show_gag_dialogue(spk, PackedStringArray([line]), pid, player_node)

	func _draw() -> void:
		if owner_chamber != null and is_instance_valid(owner_chamber.hd2d_shrine_stage):
			return
		draw_rect(Rect2(-6.0, -14.0, 12.0, 16.0), Color("#1A1B20"))
		draw_rect(Rect2(-6.0, -14.0, 12.0, 16.0), Color("#8C6239"), false, 1.0)
		draw_rect(Rect2(-3.0, -10.0, 6.0, 2.0), Color("#F4A236"))
		draw_rect(Rect2(-3.0, -6.0, 6.0, 1.5), Color("#F4A236"))


class _BossAmberChevron extends Control:
	## Crisp pixel-art animated blinking amber ▼ prompt chevron for Boss Awakening Dialogue!
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var bob := roundf(sin(_t * 5.4) * 1.2)
		var alpha := 0.72 + 0.28 * sin(_t * 6.8)
		var ox := 1.0
		var oy := 1.0 + bob
		# Crisp 1px dark basalt shadow backing
		var sh_pts := PackedVector2Array([
			Vector2(ox + 0.0, oy + 1.0),
			Vector2(ox + 8.0, oy + 1.0),
			Vector2(ox + 4.0, oy + 6.0),
		])
		draw_colored_polygon(sh_pts, Color(0.05, 0.04, 0.04, 0.9 * alpha))
		# Bright molten-amber downward ▼ triangle
		var pts := PackedVector2Array([
			Vector2(ox + 0.0, oy + 0.0),
			Vector2(ox + 8.0, oy + 0.0),
			Vector2(ox + 4.0, oy + 5.0),
		])
		draw_colored_polygon(pts, Color(0.96, 0.64, 0.21, alpha))
		# Warm gold top highlight bar
		draw_line(Vector2(ox + 1.0, oy + 0.5), Vector2(ox + 7.0, oy + 0.5), Color(1.0, 0.92, 0.58, alpha), 1.0)

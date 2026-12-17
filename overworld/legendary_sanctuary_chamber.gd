class_name LegendarySanctuaryChamber
extends BuildingInterior

## Reusable Endgame Legendary & Mythical Sanctuary Chamber (res://overworld/legendary_sanctuary_chamber.gd).
## Extends BuildingInterior so every scattered hidden cave/shrine across the Mesozoic Basin &
## Fusion Archipelago shares procedural cave lighting, theme particles, Field Gear + Key Item
## gating, a storm-glass pedestal with idling Legendary sprite, Gen 5 VS Flash + Cry launch,
## and full GameState.legendary_states persistence ("captured" permanent / "defeated" respawns
## cleanly whenever the player re-clears the Epoch Citadel).

signal sanctuary_access_denied(sanctuary_id: String, details: Dictionary)
signal sanctuary_battle_requested(sanctuary_id: String, battle_context: Dictionary)
signal sanctuary_already_captured(sanctuary_id: String)

const CAVE_THEMES: Dictionary = {
	"volcanic": {
		"title": "VOLCANIC CALDERA SANCTUARY",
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
		"title": "STORM RUINS SANCTUARY",
		"accent": Color(1.0, 0.86, 0.24),
		"secondary": Color(0.36, 0.82, 1.0),
		"floor_base": Color(0.12, 0.13, 0.19),
		"floor_alt": Color(0.16, 0.18, 0.25),
		"wall_base": Color(0.20, 0.22, 0.30),
		"particle_color": Color(1.0, 0.92, 0.38, 0.85),
		"particle_gravity": Vector2(12.0, -10.0),
		"arena_theme": "ruins",
	},
	"astral_rift": {
		"title": "ASTRAL RIFT SANCTUARY",
		"accent": Color(0.78, 0.44, 1.0),
		"secondary": Color(0.24, 0.96, 1.0),
		"floor_base": Color(0.11, 0.08, 0.18),
		"floor_alt": Color(0.15, 0.11, 0.24),
		"wall_base": Color(0.19, 0.13, 0.29),
		"particle_color": Color(0.84, 0.56, 1.0, 0.85),
		"particle_gravity": Vector2(0.0, -8.0),
		"arena_theme": "ruins",
	},
	"overgrown_shrine": {
		"title": "OVERGROWN SHRINE SANCTUARY",
		"accent": Color(0.30, 0.94, 0.54),
		"secondary": Color(1.0, 0.82, 0.34),
		"floor_base": Color(0.10, 0.17, 0.13),
		"floor_alt": Color(0.13, 0.22, 0.16),
		"wall_base": Color(0.16, 0.25, 0.18),
		"particle_color": Color(0.46, 0.98, 0.62, 0.78),
		"particle_gravity": Vector2(6.0, -12.0),
		"arena_theme": "forest",
	},
}

@export_group("Sanctuary Boss Configuration")
@export var sanctuary_id: String = "sanctuary_distortion_spire"
@export var legendary_species_id: String = "mewtwo"
@export var boss_level: int = 75
@export_enum("volcanic", "glacial", "abyssal", "storm_ruins", "astral_rift", "overgrown_shrine") var cave_theme: String = "astral_rift"
@export var arena_hazard_preset: String = "tectonic_pulses"
@export var required_field_gear: PackedStringArray = PackedStringArray()
@export var required_key_item: String = ""
@export_file("*.tscn") var battle_scene_path: String = "res://scenes/arena_battle.tscn"
@export var perform_scene_change: bool = true

var pedestal_node: _SanctuaryPedestal = null
var boss_sprite_node: Sprite2D = null
var ambient_particles: CPUParticles2D = null

var _encounter_launching: bool = false
var _last_battle_context: Dictionary = {}
var _vs_flash_layer: CanvasLayer = null
var _notice_layer: CanvasLayer = null


func _ready() -> void:
	interior_preset = "custom"
	override_follower_policy = true
	allow_follower = true
	super._ready()
	if not is_in_group("legendary_sanctuaries"):
		add_to_group("legendary_sanctuaries")
	if not GameState.legendary_state_changed.is_connected(_on_legendary_state_changed):
		GameState.legendary_state_changed.connect(_on_legendary_state_changed)
	refresh_sanctuary_state()


func _exit_tree() -> void:
	if GameState.legendary_state_changed.is_connected(_on_legendary_state_changed):
		GameState.legendary_state_changed.disconnect(_on_legendary_state_changed)
	if is_instance_valid(_vs_flash_layer):
		_vs_flash_layer.queue_free()
	if is_instance_valid(_notice_layer):
		_notice_layer.queue_free()


func _resolve_preset_defaults() -> void:
	var cfg: Dictionary = get_theme_config()
	if room_size.x <= 16.0 or room_size.y <= 16.0:
		room_size = Vector2(304.0, 224.0)
	accent_color = cfg["accent"] as Color
	secondary_accent = cfg["secondary"] as Color
	_floor_base = cfg["floor_base"] as Color
	_floor_alt = cfg["floor_alt"] as Color
	_wall_base = cfg["wall_base"] as Color
	_title_text = str(cfg["title"])


func get_theme_config() -> Dictionary:
	var key := cave_theme.strip_edges().to_lower()
	if CAVE_THEMES.has(key):
		return CAVE_THEMES[key] as Dictionary
	return CAVE_THEMES["astral_rift"] as Dictionary


func _populate_preset_contents() -> void:
	var cfg := get_theme_config()
	var rect := get_room_rect()

	# 1. Procedural Ambient Cave Particles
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

	# 2. Ancient Storm-Glass Pedestal & Idling Legendary/Mythical Sprite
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

	_apply_boss_sprite_texture()


func _apply_boss_sprite_texture() -> void:
	if not is_instance_valid(boss_sprite_node):
		return
	PortedDexLoader.ensure_loaded()
	var sp_key := legendary_species_id.strip_edges().to_lower()
	var tex: Texture2D = PortedDexLoader.get_base_sprite(sp_key)
	if tex == null:
		tex = BW2SpriteAtlas.get_species_texture(sp_key)
	boss_sprite_node.texture = tex
	boss_sprite_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if tex != null:
		var max_dim := maxf(float(tex.get_width()), float(tex.get_height()))
		var sc := clampf(62.0 / maxf(1.0, max_dim), 0.40, 1.40)
		boss_sprite_node.scale = Vector2(sc, sc)


func is_boss_captured() -> bool:
	return GameState.is_legendary_captured(sanctuary_id)


func is_boss_present() -> bool:
	return not is_boss_captured()


func can_access_sanctuary() -> Dictionary:
	var missing_gear: Array[String] = []
	for raw_g in required_field_gear:
		var g_id := str(raw_g).strip_edges().to_lower()
		if not g_id.is_empty() and not GameState.has_field_gear(g_id):
			missing_gear.append(g_id)

	var missing_key := ""
	var req_item := required_key_item.strip_edges().to_lower()
	if not req_item.is_empty() and int(GameState.bag.get(req_item, 0)) <= 0:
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
		reason = "REQUIRES KEY RELIC: %s" % missing_key.replace("_", " ").to_upper()

	return {
		"allowed": allowed,
		"missing_gear": missing_gear,
		"missing_key_item": missing_key,
		"reason": reason,
	}


func refresh_sanctuary_state() -> void:
	var present := is_boss_present()
	var access := can_access_sanctuary()
	if is_instance_valid(boss_sprite_node):
		boss_sprite_node.visible = present
	if is_instance_valid(pedestal_node):
		pedestal_node.boss_present = present
		pedestal_node.access_locked = not bool(access["allowed"])
		pedestal_node.queue_redraw()


func _on_legendary_state_changed(entity_id: String, _new_state: String) -> void:
	if entity_id == sanctuary_id.strip_edges().to_lower():
		refresh_sanctuary_state()


func get_last_battle_context() -> Dictionary:
	return _last_battle_context.duplicate(true)


func trigger_sanctuary_encounter(interactor: OverworldPlayer = null) -> Dictionary:
	if _encounter_launching:
		return { "ok": false, "reason": "launching" }

	if is_boss_captured():
		var msg := "The ancient pedestal rests silent — this Legendary anomaly has already been captured and unlocked for the Fuse Crucible."
		_show_notice("SANCTUARY CLEARED", msg, Color(0.36, 0.94, 0.72))
		sanctuary_already_captured.emit(sanctuary_id)
		return { "ok": false, "reason": "already_captured" }

	var access := can_access_sanctuary()
	if not bool(access["allowed"]):
		_show_notice("SANCTUARY SEALED", str(access["reason"]), Color(1.0, 0.42, 0.36))
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, -2.0)
		sanctuary_access_denied.emit(sanctuary_id, access)
		return { "ok": false, "reason": "access_denied", "details": access }

	_encounter_launching = true
	PortedDexLoader.ensure_loaded()
	var sp_key := legendary_species_id.strip_edges().to_lower()
	var sp_meta := GameState.get_species_data(sp_key)
	var disp_name := str(sp_meta.get("display_name", sp_key.capitalize()))

	var acting_player := interactor if is_instance_valid(interactor) else player
	if is_instance_valid(acting_player):
		acting_player.set_movement_locked(true)

	# 1. Play species cry & dramatic alert chime
	if AudioManager != null:
		AudioManager.play_cry(sp_key, 0.90)
		AudioManager.play_sfx("exclamation_alert", 0.02, -1.0)

	# 2. Camera Shake + Gen 5 Legendary VS Flash Banner
	_play_camera_shake(0.28, 3.5)
	if perform_scene_change and is_inside_tree():
		await _play_legendary_vs_flash(disp_name)
	else:
		_build_vs_flash_instant(disp_name)

	# 3. Build BattleArena launch context
	var cfg := get_theme_config()
	var is_shiny := GameState.roll_is_shiny()
	var enemy_mon := GameState.create_creature(sp_key, clampi(boss_level, 1, GameState.MAX_LEVEL))
	enemy_mon["is_shiny"] = is_shiny
	enemy_mon["is_legendary_boss"] = true

	var clean_hazard := arena_hazard_preset.strip_edges()
	if not ArenaEnvironment.VALID_HAZARD_PRESETS.has(clean_hazard):
		clean_hazard = "tectonic_pulses"

	var ctx: Dictionary = {
		"mode": "wild",
		"is_legendary": true,
		"is_legendary_encounter": true,
		"is_trainer_battle": false,
		"can_catch": true,
		"sanctuary_id": sanctuary_id.strip_edges().to_lower(),
		"legendary_species_id": sp_key,
		"legendary_display_name": disp_name,
		"boss_level": int(enemy_mon.get("level", boss_level)),
		"is_shiny": is_shiny,
		"cave_theme": cave_theme,
		"arena_theme": str(cfg.get("arena_theme", "ruins")),
		"hazard_preset_id": clean_hazard,
		"arena_hazard_preset": clean_hazard,
		"enemy_creature": enemy_mon,
		"unlocks_crucible_legendary_fusion": true,
	}
	_last_battle_context = ctx.duplicate(true)
	GameState.pending_battle_context = ctx.duplicate(true)

	if is_instance_valid(acting_player):
		var cur_scene := get_tree().current_scene.scene_file_path if (is_inside_tree() and get_tree() != null and get_tree().current_scene != null) else ""
		GameState.snapshot_overworld_return_state(cur_scene, acting_player.global_position, acting_player.facing_dir)

	sanctuary_battle_requested.emit(sanctuary_id, ctx.duplicate(true))

	if perform_scene_change and not battle_scene_path.is_empty():
		await GameState.transition_to_scene(battle_scene_path, "", 0.25)
	else:
		_encounter_launching = false
		if is_instance_valid(acting_player):
			acting_player.set_movement_locked(false)

	return { "ok": true, "battle_context": ctx }


func _play_camera_shake(duration: float, magnitude: float) -> void:
	if TrainerSettings != null and not TrainerSettings.screen_shake_enabled:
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
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.color = Color(accent.r, accent.g, accent.b, 0.28)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vs_flash_layer.add_child(flash)

	var banner := PanelContainer.new()
	banner.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	banner.position = Vector2(24.0, 92.0)
	banner.size = Vector2(336.0, 48.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.13, 0.96)
	sb.border_color = accent
	sb.anti_aliasing = false
	sb.set_border_width_all(2)
	sb.set_content_margin_all(6)
	banner.add_theme_stylebox_override("panel", sb)
	_vs_flash_layer.add_child(banner)

	var lbl := Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.text = "✦ LEGENDARY SANCTUARY ✦\nVS %s  [LV.%d]" % [disp_name.to_upper(), boss_level]
	lbl.add_theme_font_size_override("font_size", 9)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.44))
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	banner.add_child(lbl)


func _play_legendary_vs_flash(disp_name: String) -> void:
	_build_vs_flash_instant(disp_name)
	var tw := create_tween()
	tw.tween_interval(0.55)
	await tw.finished
	if is_instance_valid(_vs_flash_layer):
		_vs_flash_layer.queue_free()
		_vs_flash_layer = null


func _show_notice(title: String, body: String, border: Color) -> void:
	if is_instance_valid(_notice_layer):
		_notice_layer.queue_free()
	_notice_layer = CanvasLayer.new()
	_notice_layer.layer = 68
	add_child(_notice_layer)

	var panel := PanelContainer.new()
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.position = Vector2(18.0, 178.0)
	panel.size = Vector2(348.0, 50.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.14, 0.97)
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(2)
	sb.set_content_margin_all(5)
	panel.add_theme_stylebox_override("panel", sb)
	_notice_layer.add_child(panel)

	var v := VBoxContainer.new()
	panel.add_child(v)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 7)
	t.add_theme_color_override("font_color", border)
	if pixel_font != null:
		t.add_theme_font_override("font", pixel_font)
	v.add_child(t)

	var b := Label.new()
	b.text = body
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size", 7)
	b.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	if pixel_font != null:
		b.add_theme_font_override("font", pixel_font)
	v.add_child(b)

	if is_inside_tree():
		var ref: WeakRef = weakref(_notice_layer)
		get_tree().create_timer(2.4).timeout.connect(func() -> void:
			var n: Variant = ref.get_ref()
			if n is CanvasLayer and is_instance_valid(n):
				(n as CanvasLayer).queue_free()
		, CONNECT_ONE_SHOT)


# ==============================================================================
# Procedural Storm-Glass Pedestal & Idling Legendary Interactable
# ==============================================================================

class _SanctuaryPedestal extends StaticBody2D:
	var owner_chamber: LegendarySanctuaryChamber = null
	var accent_color: Color = Color(0.78, 0.44, 1.0)
	var secondary_color: Color = Color(0.24, 0.96, 1.0)
	var boss_present: bool = true
	var access_locked: bool = false
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_to_group("interactables")
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(36.0, 20.0)
		col.shape = shape
		add_child(col)

	func _process(delta: float) -> void:
		_t += delta
		if owner_chamber != null and is_instance_valid(owner_chamber.boss_sprite_node) and boss_present:
			owner_chamber.boss_sprite_node.position.y = -24.0 + sin(_t * 3.2) * 3.0
		queue_redraw()

	func interact(player_node: OverworldPlayer = null) -> void:
		if owner_chamber != null:
			owner_chamber.trigger_sanctuary_encounter(player_node)

	func _draw() -> void:
		var pulse := 0.55 + 0.45 * sin(_t * 4.0)
		# Basalt altar dais
		draw_rect(Rect2(-22.0, -10.0, 44.0, 20.0), Color(0.11, 0.13, 0.20))
		draw_rect(Rect2(-22.0, -10.0, 44.0, 20.0), accent_color if boss_present else Color(0.36, 0.42, 0.52), false, 1.5)
		# Storm-glass conduit core
		draw_rect(Rect2(-14.0, -6.0, 28.0, 12.0), Color(0.05, 0.08, 0.14))
		if boss_present:
			var ring_col := Color(1.0, 0.36, 0.36, 0.75 * pulse) if access_locked else Color(accent_color.r, accent_color.g, accent_color.b, 0.80 * pulse)
			draw_arc(Vector2(0.0, -2.0), 18.0 + sin(_t * 3.0) * 1.5, 0.0, TAU, 24, ring_col, 1.5)
			draw_circle(Vector2(0.0, -2.0), 5.0, Color(secondary_color.r, secondary_color.g, secondary_color.b, 0.45 * pulse))
			# Subtle procedural crystalline silhouette fallback behind Sprite2D
			draw_colored_polygon(PackedVector2Array([
				Vector2(0.0, -34.0), Vector2(8.0, -22.0),
				Vector2(0.0, -12.0), Vector2(-8.0, -22.0),
			]), Color(accent_color.r, accent_color.g, accent_color.b, 0.30 * pulse))
		else:
			draw_line(Vector2(-10.0, 0.0), Vector2(10.0, 0.0), Color(0.34, 0.88, 0.70, 0.45), 1.0)

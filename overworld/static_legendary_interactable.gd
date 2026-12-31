class_name StaticLegendaryInteractable
extends StaticBody2D

## Reusable Static Legendary Overworld Interactable (res://overworld/static_legendary_interactable.gd).
## - Renders crisp TEXTURE_FILTER_NEAREST Legendary sprite (idle breathing/hover, soft elliptical
##   ground shadow, ambient elemental motes) OR its sealed prop state (cracked obsidian monolith,
##   chained bronze altar, dormant keystone) until awakened.
## - When interacted with ([E]):
##     * If already captured -> shows quiet cleared-shrine inscription.
##     * If required_key_item is missing -> displays a carved aged-bronze shrine inscription
##       modal/dialogue WITHOUT triggering the cutscene.
##     * Otherwise -> launches LegendaryEncounterDirector's 5-beat Switch-era cinematic sequence!

signal sealed_inscription_shown(data: Resource)
signal encounter_triggered(data: Resource, director: Node)
signal inscription_closed

const EncounterDataScript = preload("res://scripts/world/legendary_encounter_data.gd")
const DirectorScript = preload("res://scripts/world/legendary_encounter_director.gd")

@export var encounter_data: Resource = null # LegendaryEncounterData
@export var auto_hide_when_captured: bool = true
@export var sync_visuals_to_3d_stage: bool = false
@export var perform_scene_change: bool = true

var owner_chamber: Node = null
var hd2d_stage_ref: Node3D = null
var sprite_node: Sprite2D = null
var shadow_node: Node2D = null
var seal_prop_node: Node2D = null
var ambient_motes: CPUParticles2D = null

var _t: float = 0.0
var _is_sealed: bool = false
var _is_captured: bool = false
var _is_busy: bool = false
var _inscription_layer: CanvasLayer = null
var _asking_challenge := false
var _accept_challenge := false
var _active_director: Node = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = 2
	collision_mask = 0
	if not is_in_group("interactables"):
		add_to_group("interactables")

	if find_child("CollisionShape2D", false, false) == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var sh := RectangleShape2D.new()
		sh.size = Vector2(36.0, 20.0)
		col.shape = sh
		add_child(col)

	_build_visual_nodes()
	refresh_from_save_flag()


func _exit_tree() -> void:
	close_inscription()


func configure(data: Resource, chamber: Node = null, stage_3d: Node3D = null, hide_2d_for_3d: bool = false) -> void:
	encounter_data = data
	owner_chamber = chamber
	hd2d_stage_ref = stage_3d
	sync_visuals_to_3d_stage = hide_2d_for_3d
	if is_inside_tree():
		_refresh_textures_and_colors()
		refresh_from_save_flag()


func _get_data() -> Resource:
	return encounter_data


func is_boss_captured() -> bool:
	if encounter_data == null or GameState == null:
		return false
	var flag := str(encounter_data.get("encounter_flag")).strip_edges().to_lower()
	if flag.is_empty():
		return false
	if GameState.is_legendary_captured(flag):
		return true
	return bool(GameState.get_flag(flag + "_captured", false))


func has_required_key_item() -> bool:
	if encounter_data == null:
		return true
	var req := str(encounter_data.get("required_key_item")).strip_edges().to_lower()
	if req.is_empty():
		return true
	if GameState == null:
		return false
	return int(GameState.bag.get(req, 0)) > 0 or bool(GameState.get_flag("has_" + req, false)) or bool(GameState.get_flag(req + "_unlocked", false))


func refresh_from_save_flag() -> void:
	_is_captured = is_boss_captured()
	var starts_s := bool(encounter_data.get("starts_sealed")) if encounter_data != null else false
	_is_sealed = starts_s and not _is_captured
	_apply_visual_visibility()


func set_sealed_state(sealed: bool) -> void:
	_is_sealed = sealed
	_apply_visual_visibility()


func get_interact_prompt() -> String:
	if _is_captured:
		return "EXAMINE ANCIENT ALTAR"
	if not has_required_key_item():
		return "READ SHRINE INSCRIPTION"
	if _is_sealed:
		return "INSPECT ANCIENT SEAL"
	return "AWAKEN ANCIENT LEGENDARY"


func is_inscription_open() -> bool:
	return is_instance_valid(_inscription_layer)


var _inscription_opened_msec: int = 0


func close_inscription() -> void:
	if is_instance_valid(_inscription_layer):
		if MesozoicUIStyle != null:
			MesozoicUIStyle.unregister_active_dialogue(_inscription_layer)
		_inscription_layer.queue_free()
		_inscription_layer = null
		inscription_closed.emit()


func _input(event: InputEvent) -> void:
	if not _asking_challenge or not is_inscription_open():
		return
	var accept := false
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode not in [KEY_ENTER, KEY_KP_ENTER, KEY_E, KEY_SPACE, KEY_ESCAPE]:
			return
		accept = event.keycode in [KEY_ENTER, KEY_KP_ENTER]
	elif event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_A, JOY_BUTTON_B]:
		accept = event.button_index == JOY_BUTTON_A
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		accept = event.button_index == MOUSE_BUTTON_LEFT
	else:
		return
	get_viewport().set_input_as_handled()
	if Time.get_ticks_msec() - _inscription_opened_msec < 180:
		return
	_accept_challenge = accept
	close_inscription()


func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(_inscription_layer):
		return
	var dismiss := false
	if event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]:
			dismiss = true
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			dismiss = true
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed and jb.button_index in [JOY_BUTTON_A, JOY_BUTTON_B]:
			dismiss = true
	if dismiss:
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()
		if Time.get_ticks_msec() - _inscription_opened_msec < 140:
			return
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.02, -4.0)
		close_inscription()


func interact(player_node: Node = null) -> Dictionary:
	if _is_busy:
		return { "ok": false, "reason": "busy" }
	if encounter_data == null:
		return { "ok": false, "reason": "missing_data" }

	refresh_from_save_flag()

	# 1. Already captured -> carved bronze lore inscription, no cutscene
	if _is_captured:
		var dn := str(encounter_data.call("get_resolved_display_name"))
		_show_carved_bronze_inscription(
			"SANCTUARY CLEARED",
			"The ancient altar rests silent — %s has already been captured and recorded in your Paleodex." % dn,
			Color("#56E394")
		)
		return { "ok": false, "reason": "already_captured" }

	# 2. Missing required_key_item -> carved bronze shrine inscription, NO cutscene!
	if not has_required_key_item():
		var ins_title := str(encounter_data.get("sealed_inscription_title")).strip_edges()
		if ins_title.is_empty():
			ins_title = "ANCIENT SHRINE INSCRIPTION"
		var ins_body := str(encounter_data.call("get_resolved_sealed_inscription"))
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
		_show_carved_bronze_inscription(ins_title, ins_body, Color("#F4A236"))
		sealed_inscription_shown.emit(encounter_data)
		return { "ok": false, "reason": "missing_key_item", "required_key_item": str(encounter_data.get("required_key_item")) }

	# This is also the sole interaction target when mounted on a sanctuary pedestal.
	if is_instance_valid(owner_chamber) and owner_chamber.has_method("can_access_sanctuary"):
		var access: Dictionary = owner_chamber.call("can_access_sanctuary")
		if not access.get("allowed",false):
			_show_carved_bronze_inscription("SEALED PASSAGE", str(access.reason), Color("#F4A236"))
			sealed_inscription_shown.emit(encounter_data)
			return {"ok":false, "reason":"locked", "access":access}

	# Ask before rolling the encounter. Declining must not cost a roll or a save.
	if perform_scene_change and player_node is OverworldPlayer:
		var highest := 0
		for member in GameState.party:
			if not member.get("is_egg", false) and int(member.get("hp", 0)) > 0:
				highest = maxi(highest, int(member.get("level", 1)))
		var boss_level := int(encounter_data.get("level"))
		if boss_level >= highest + 10:
			_is_busy = true
			var was_locked: bool = player_node.is_input_locked()
			player_node.set_movement_locked(true)
			_accept_challenge = false
			_asking_challenge = true
			_show_carved_bronze_inscription(
				"%s   LV. %d" % [str(encounter_data.call("get_resolved_display_name")).to_upper(), boss_level],
				"Your strongest ready partner is Lv. %d. Wake the guardian?\n[Enter / A / Click] Battle    [Esc / B / E] Leave it resting" % highest, Color("#FFD477"))
			await inscription_closed
			_asking_challenge = false
			_is_busy = false
			if is_instance_valid(player_node):
				player_node.set_movement_locked(was_locked)
			if not _accept_challenge or not is_instance_valid(player_node):
				return { "ok": false, "reason": "declined" }

	# 3. Trigger full 5-beat Switch-era Legendary Encounter Cinematic via LegendaryEncounterDirector!
	_is_busy = true
	var director: Node = null
	if owner_chamber != null and owner_chamber.has_method("get_or_create_encounter_director"):
		director = owner_chamber.call("get_or_create_encounter_director") as Node
	else:
		director = DirectorScript.new()
		director.name = "LegendaryEncounterDirector"
		add_child(director)
	_active_director = director
	encounter_triggered.emit(encounter_data, director)

	var result: Dictionary = await director.call(
		"play_static_encounter",
		encounter_data,
		{
			"chamber": owner_chamber,
			"stage_3d": hd2d_stage_ref,
			"interactable": self,
			"player": player_node,
			"perform_scene_change": perform_scene_change,
		}
	)
	_is_busy = false
	return result


func _process(delta: float) -> void:
	_t += delta
	if is_instance_valid(sprite_node) and sprite_node.visible:
		var bob := sin(_t * 2.6) * 2.2
		var breathe := 1.0 + sin(_t * 2.6 + 0.5) * 0.025
		sprite_node.position.y = -22.0 + bob
		sprite_node.scale = Vector2(1.0 / breathe, breathe)
	if is_instance_valid(seal_prop_node) and seal_prop_node.visible:
		seal_prop_node.queue_redraw()
	if is_instance_valid(shadow_node) and shadow_node.visible:
		shadow_node.queue_redraw()


func _build_visual_nodes() -> void:
	shadow_node = _LegendaryShadow2D.new()
	shadow_node.name = "GroundShadow2D"
	shadow_node.position = Vector2(0.0, 2.0)
	add_child(shadow_node)

	ambient_motes = CPUParticles2D.new()
	ambient_motes.name = "AmbientElementalMotes"
	ambient_motes.position = Vector2(0.0, -14.0)
	ambient_motes.amount = 14
	ambient_motes.lifetime = 1.8
	ambient_motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	ambient_motes.emission_rect_extents = Vector2(18.0, 12.0)
	ambient_motes.gravity = Vector2(0.0, -18.0)
	ambient_motes.initial_velocity_min = 4.0
	ambient_motes.initial_velocity_max = 12.0
	ambient_motes.scale_amount_min = 1.0
	ambient_motes.scale_amount_max = 2.0
	add_child(ambient_motes)

	sprite_node = Sprite2D.new()
	sprite_node.name = "LegendarySprite2D"
	sprite_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite_node.centered = true
	sprite_node.position = Vector2(0.0, -22.0)
	add_child(sprite_node)

	seal_prop_node = _SealedMonolithProp2D.new()
	seal_prop_node.name = "SealedProp2D"
	seal_prop_node.owner_interactable = self
	add_child(seal_prop_node)

	_refresh_textures_and_colors()


func _refresh_textures_and_colors() -> void:
	if encounter_data == null:
		return
	var sp_key := str(encounter_data.get("species_id")).strip_edges().to_lower()
	if is_instance_valid(sprite_node):
		PortedDexLoader.ensure_loaded()
		var tex: Texture2D = FusionSpriteBuilder._resolve_base_texture(sp_key)
		if tex == null:
			tex = PortedDexLoader.get_base_sprite(sp_key)
		if tex == null:
			tex = BW2SpriteAtlas.get_species_texture(sp_key)
		sprite_node.texture = tex
	var ecol := Color("#F4A236")
	if encounter_data.get("element_color") is Color:
		ecol = encounter_data.get("element_color") as Color
	if is_instance_valid(ambient_motes):
		ambient_motes.color = Color(ecol.r, ecol.g, ecol.b, 0.85)


func _apply_visual_visibility() -> void:
	var show_2d := not sync_visuals_to_3d_stage
	var alive := not (_is_captured and auto_hide_when_captured)
	if is_instance_valid(shadow_node):
		shadow_node.visible = show_2d and alive
	if is_instance_valid(ambient_motes):
		ambient_motes.visible = show_2d and alive
		ambient_motes.emitting = show_2d and alive
	if is_instance_valid(sprite_node):
		sprite_node.visible = show_2d and alive and (not _is_sealed)
	if is_instance_valid(seal_prop_node):
		seal_prop_node.visible = show_2d and alive and _is_sealed


func _show_carved_bronze_inscription(title_text: String, body_text: String, title_col: Color) -> void:
	close_inscription()
	_inscription_layer = CanvasLayer.new()
	_inscription_layer.name = "ShrineInscriptionLayer"
	_inscription_layer.layer = 84
	add_child(_inscription_layer)

	var fnt := MesozoicUIStyle.get_pixel_font()
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	margin.offset_top = -64.0
	margin.offset_bottom = -6.0
	margin.offset_left = 14.0
	margin.offset_right = -14.0
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inscription_layer.add_child(margin)

	var panel := PanelContainer.new()
	panel.name = "ShrineInscriptionPanel"
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 13.0, 10.0, 13.0, 10.0))
	margin.add_child(panel)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vb.add_theme_constant_override("separation", 3)
	panel.add_child(vb)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 5)
	vb.add_child(header)

	var spark := TextureRect.new()
	spark.texture = MesozoicUIStyle.make_amber_spark4_icon(9)
	spark.custom_minimum_size = Vector2(9.0, 9.0)
	spark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	header.add_child(spark)

	var tl := Label.new()
	tl.text = title_text.to_upper()
	tl.add_theme_font_override("font", fnt)
	tl.add_theme_font_size_override("font_size", 8)
	tl.add_theme_color_override("font_color", title_col)
	tl.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	tl.add_theme_constant_override("shadow_offset_x", 1)
	tl.add_theme_constant_override("shadow_offset_y", 1)
	header.add_child(tl)

	var bl := Label.new()
	bl.text = body_text
	bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bl.add_theme_font_override("font", fnt)
	bl.add_theme_font_size_override("font_size", 6)
	bl.add_theme_color_override("font_color", Color("#F5EFE6"))
	bl.add_theme_color_override("font_shadow_color", Color("#090A0E"))
	bl.add_theme_constant_override("shadow_offset_x", 1)
	bl.add_theme_constant_override("shadow_offset_y", 1)
	bl.add_theme_constant_override("line_spacing", 2)
	vb.add_child(bl)

	if not _asking_challenge:
		MesozoicUIStyle.attach_pulsing_continue_caret(panel, fnt, "[E]", 6, 10.0, 8.0)
	_inscription_opened_msec = Time.get_ticks_msec()
	if MesozoicUIStyle != null and is_instance_valid(_inscription_layer):
		MesozoicUIStyle.register_active_dialogue(_inscription_layer)


class _LegendaryShadow2D extends Node2D:
	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, 16.0, Color(0.03, 0.03, 0.05, 0.56))


class _SealedMonolithProp2D extends Node2D:
	var owner_interactable: StaticLegendaryInteractable = null

	func _draw() -> void:
		var ecol := Color("#F4A236")
		var pulse := 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.004)
		if owner_interactable != null and owner_interactable.encounter_data != null:
			var c_val: Variant = owner_interactable.encounter_data.get("element_color")
			if c_val is Color:
				ecol = c_val as Color
		# Cracked paleo-tech obsidian prism monolith with glowing elemental seams
		var poly := PackedVector2Array([
			Vector2(0.0, -34.0),
			Vector2(12.0, -20.0),
			Vector2(10.0, 2.0),
			Vector2(-10.0, 2.0),
			Vector2(-12.0, -20.0),
		])
		draw_colored_polygon(poly, Color("#1A1C24"))
		draw_polyline(poly + PackedVector2Array([poly[0]]), Color("#8C6239"), 1.0)
		var glow := Color(ecol.r, ecol.g, ecol.b, 0.45 + 0.50 * pulse)
		draw_line(Vector2(0.0, -30.0), Vector2(-4.0, -14.0), glow, 1.5)
		draw_line(Vector2(-4.0, -14.0), Vector2(4.0, -6.0), glow, 1.5)
		draw_line(Vector2(4.0, -6.0), Vector2(-1.0, 0.0), glow, 1.5)

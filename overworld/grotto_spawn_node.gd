class_name GrottoSpawnNode
extends Area2D

## Unified interactable clearing node for Hidden Grottos ("Amber Hollows").
## Supports all 3 spawn states:
##  1. "creature": Animated overworld creature ringed by a procedural Hidden Ability Aura;
##     interacting plays cry SFX + Gen 5 flash and launches BattleArena with
##     guaranteed Hidden Ability, bonus Egg/Tutor move, 2x shiny odds, and high-IV floor.
##  2. "visible_item": Glowing amber supply pod or crystalline fossil shard.
##  3. "hidden_item": Invisible until OverworldPlayer steps within 2 tiles, triggering
##     a Paleo-Scanner expanding cyan sonar ring + soft blip SFX.

signal creature_encounter_started(grotto_id: String, battle_context: Dictionary)
signal item_collected(grotto_id: String, item_id: String, was_hidden: bool)
signal scanner_pinged(grotto_id: String, item_id: String)

@export_group("Grotto Payload")
@export var grotto_id: String = ""
@export var scanner_detect_radius_px: float = 36.0 # ~2 tiles (16px/tile)
@export var scanner_ping_interval_sec: float = 1.45
@export_file("*.tscn") var battle_scene_path: String = "res://scenes/arena_battle.tscn"
@export var auto_launch_battle: bool = true

@export_group("Visual Overrides")
@export var creature_texture_override: Texture2D
@export var pod_texture_override: Texture2D
@export var pixel_font: Font

var spawn_status: String = "empty"
var payload_id: String = ""
var bonus_move: String = ""
var hidden_ability: String = ""
var creature_level: int = 18
var is_shiny: bool = false

var _interact_col: CollisionShape2D = null
var _solid_body: StaticBody2D = null
var _solid_col: CollisionShape2D = null
var _sprite: Sprite2D = null
var _aura_particles: CPUParticles2D = null

var _anim_t: float = 0.0
var _scanner_in_range: bool = false
var _scanner_ping_timer: float = 0.0
var _scanner_ring_t: float = 0.0
var _is_triggering: bool = false
var _collected_or_cleared: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	monitoring = true
	monitorable = true
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("grotto_spawns"):
		add_to_group("grotto_spawns")

	_ensure_structure()
	if not GameState.grotto_cleared.is_connected(_on_grotto_cleared):
		GameState.grotto_cleared.connect(_on_grotto_cleared)
	_apply_visuals()


func _exit_tree() -> void:
	if GameState.grotto_cleared.is_connected(_on_grotto_cleared):
		GameState.grotto_cleared.disconnect(_on_grotto_cleared)


func configure_from_state(p_grotto_id: String, state: Dictionary) -> void:
	grotto_id = p_grotto_id.strip_edges().to_lower()
	spawn_status = str(state.get("status", "empty")).strip_edges().to_lower()
	payload_id = str(state.get("payload_id", "")).strip_edges().to_lower()
	bonus_move = str(state.get("bonus_move", "")).strip_edges().to_lower()
	hidden_ability = str(state.get("hidden_ability", "")).strip_edges().to_lower()
	creature_level = clampi(int(state.get("level", 18)), 1, GameState.MAX_LEVEL)
	is_shiny = bool(state.get("is_shiny", false))
	_collected_or_cleared = (spawn_status == "empty" or payload_id.is_empty())
	if is_inside_tree():
		_ensure_structure()
		_apply_visuals()


func _ensure_structure() -> void:
	_interact_col = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if _interact_col == null:
		_interact_col = CollisionShape2D.new()
		_interact_col.name = "CollisionShape2D"
		var shape := CircleShape2D.new()
		shape.radius = 15.0
		_interact_col.shape = shape
		add_child(_interact_col)

	# Solid blocker for visible creatures/pods (disabled for invisible hidden items so player never bumps invisible walls)
	_solid_body = get_node_or_null("SolidBlocker") as StaticBody2D
	if _solid_body == null:
		_solid_body = _InteractForwardBody.new()
		_solid_body.name = "SolidBlocker"
		(_solid_body as _InteractForwardBody).owner_spawn = self
		add_child(_solid_body)
	_solid_col = _solid_body.get_node_or_null("SolidCol") as CollisionShape2D
	if _solid_col == null:
		_solid_col = CollisionShape2D.new()
		_solid_col.name = "SolidCol"
		var s_shape := CircleShape2D.new()
		s_shape.radius = 11.0
		_solid_col.shape = s_shape
		_solid_body.add_child(_solid_col)

	_sprite = get_node_or_null("PayloadSprite") as Sprite2D
	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.name = "PayloadSprite"
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_sprite)

	_aura_particles = get_node_or_null("AuraMotes") as CPUParticles2D
	if _aura_particles == null:
		_aura_particles = CPUParticles2D.new()
		_aura_particles.name = "AuraMotes"
		_aura_particles.position = Vector2(0.0, -4.0)
		_aura_particles.z_index = 2
		_aura_particles.amount = 10
		_aura_particles.lifetime = 1.2
		_aura_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
		_aura_particles.emission_sphere_radius = 12.0
		_aura_particles.direction = Vector2(0.0, -1.0)
		_aura_particles.spread = 35.0
		_aura_particles.gravity = Vector2(0.0, -8.0)
		_aura_particles.initial_velocity_min = 6.0
		_aura_particles.initial_velocity_max = 16.0
		_aura_particles.scale_amount_min = 1.2
		_aura_particles.scale_amount_max = 2.2
		add_child(_aura_particles)


func _apply_visuals() -> void:
	if _collected_or_cleared or spawn_status == "empty":
		visible = false
		if is_instance_valid(_interact_col):
			_interact_col.set_deferred("disabled", true)
			_interact_col.disabled = true
		if is_instance_valid(_solid_col):
			_solid_col.set_deferred("disabled", true)
			_solid_col.disabled = true
		if is_instance_valid(_aura_particles):
			_aura_particles.emitting = false
		return

	visible = true
	if is_instance_valid(_interact_col):
		_interact_col.set_deferred("disabled", false)
		_interact_col.disabled = false

	match spawn_status:
		"creature":
			if is_instance_valid(_solid_col):
				_solid_col.set_deferred("disabled", false)
				_solid_col.disabled = false
			var ded_sh: Texture2D = ShinyVisuals.load_dedicated_shiny_texture(payload_id) if (is_shiny and creature_texture_override == null) else null
			var tex: Texture2D = creature_texture_override if creature_texture_override != null else ded_sh
			if tex == null:
				tex = FusionSpriteBuilder._resolve_base_texture(payload_id)
			if tex == null:
				tex = BW2SpriteAtlas.get_species_texture(payload_id)
			_sprite.texture = tex
			_sprite.visible = tex != null
			if tex != null:
				var sc := clampf(34.0 / maxf(1.0, tex.get_size().y), 0.35, 1.15)
				_sprite.scale = Vector2(sc, sc)
				_sprite.position = Vector2(0.0, -12.0)
				ShinyVisuals.apply_to_canvas_item(_sprite, payload_id, is_shiny and ded_sh == null)
			if is_instance_valid(_aura_particles):
				_aura_particles.color = Color(1.0, 0.86, 0.30, 0.85) if is_shiny else Color(0.24, 0.94, 1.0, 0.78)
				_aura_particles.emitting = true

		"visible_item":
			if is_instance_valid(_solid_col):
				_solid_col.set_deferred("disabled", false)
				_solid_col.disabled = false
			_sprite.texture = pod_texture_override
			_sprite.visible = pod_texture_override != null
			_sprite.scale = Vector2.ONE
			_sprite.position = Vector2(0.0, -4.0)
			if is_instance_valid(_aura_particles):
				var is_fossil := GameState.FOSSIL_CATALOG.has(payload_id)
				_aura_particles.color = Color(1.0, 0.72, 0.22, 0.80) if is_fossil else Color(0.28, 0.92, 1.0, 0.78)
				_aura_particles.emitting = true

		"hidden_item":
			# Invisible item: keep solid blocker disabled so player can step right up to it
			if is_instance_valid(_solid_col):
				_solid_col.set_deferred("disabled", true)
				_solid_col.disabled = true
			_sprite.texture = null
			_sprite.visible = false
			if is_instance_valid(_aura_particles):
				_aura_particles.emitting = false

	queue_redraw()


func _on_grotto_cleared(cleared_id: String) -> void:
	if cleared_id == grotto_id:
		_collected_or_cleared = true
		spawn_status = "empty"
		_apply_visuals()


func is_scanner_detecting_player() -> bool:
	return _scanner_in_range


func trigger_scanner_ping() -> void:
	if spawn_status != "hidden_item" or _collected_or_cleared:
		return
	_scanner_ring_t = 1.0
	BattleSFX.play_cue("focus", self)
	scanner_pinged.emit(grotto_id, payload_id)
	queue_redraw()


func _process(delta: float) -> void:
	if _collected_or_cleared or not visible:
		return

	_anim_t += delta

	if spawn_status == "creature" and is_instance_valid(_sprite) and _sprite.visible:
		_sprite.position.y = -12.0 + sin(_anim_t * 3.8) * 2.2
	elif spawn_status == "hidden_item":
		if _scanner_ring_t > 0.0:
			_scanner_ring_t = maxf(0.0, _scanner_ring_t - delta * 1.65)
		_update_hidden_item_scanner(delta)

	queue_redraw()


func _update_hidden_item_scanner(delta: float) -> void:
	var near := false
	if is_inside_tree() and get_tree() != null:
		var pl := get_tree().get_first_node_in_group("player")
		if pl is Node2D:
			near = global_position.distance_to((pl as Node2D).global_position) <= maxf(16.0, scanner_detect_radius_px)

	if near:
		if not _scanner_in_range:
			_scanner_in_range = true
			_scanner_ping_timer = scanner_ping_interval_sec
			trigger_scanner_ping()
		else:
			_scanner_ping_timer -= delta
			if _scanner_ping_timer <= 0.0:
				_scanner_ping_timer = scanner_ping_interval_sec
				trigger_scanner_ping()
	else:
		_scanner_in_range = false
		_scanner_ping_timer = 0.0


func interact(player: OverworldPlayer = null) -> void:
	if _is_triggering or _collected_or_cleared or spawn_status == "empty":
		return

	match spawn_status:
		"creature":
			await _trigger_creature_encounter(player)
		"visible_item":
			_collect_item(false)
		"hidden_item":
			_collect_item(true)


func _trigger_creature_encounter(player: OverworldPlayer) -> void:
	_is_triggering = true
	if is_instance_valid(player):
		player.set_movement_locked(true)

	# 1. Creature cry SFX + Gen 5 encounter flash
	BattleSFX.play_cue("creature_cry", self)
	await _play_encounter_flash()

	# 2. Build Hidden Grotto encounter context (guaranteed HA, bonus move, 2x shiny, high-IV floor)
	var ctx := GameState.build_grotto_creature_encounter(grotto_id)
	creature_encounter_started.emit(grotto_id, ctx)

	if auto_launch_battle and not battle_scene_path.is_empty():
		await GameState.launch_battle(ctx, player, battle_scene_path)
	else:
		if is_instance_valid(player):
			player.set_movement_locked(false)
	_is_triggering = false


func _collect_item(was_hidden: bool) -> void:
	_is_triggering = true
	var item_key := payload_id.strip_edges().to_lower()
	if item_key.is_empty():
		_is_triggering = false
		return

	GameState.bag[item_key] = int(GameState.bag.get(item_key, 0)) + 1
	GameState.clear_grotto(grotto_id, true)

	BattleSFX.play_cue("buy", self)
	if was_hidden:
		BattleSFX.play_cue("focus", self)
	_spawn_collect_burst(was_hidden)

	var pretty_name := _format_item_name(item_key)
	var banner_msg := (
		"PALEO-SCANNER DETECTED HIDDEN %s!\nAdded to your Bag." % pretty_name
		if was_hidden
		else "FOUND %s!\nStored safely in your Bag." % pretty_name
	)
	_show_item_banner(banner_msg, Color(0.24, 0.94, 1.0) if was_hidden else Color(1.0, 0.78, 0.26))

	item_collected.emit(grotto_id, item_key, was_hidden)
	_collected_or_cleared = true
	spawn_status = "empty"
	_apply_visuals()
	_is_triggering = false


func _format_item_name(item_key: String) -> String:
	if GameState.FOSSIL_CATALOG.has(item_key):
		return str((GameState.FOSSIL_CATALOG[item_key] as Dictionary).get("display_name", item_key)).to_upper()
	if GameState.REVIVAL_RELIC_OPTIONS.has(item_key):
		return str((GameState.REVIVAL_RELIC_OPTIONS[item_key] as Dictionary).get("display_name", item_key)).to_upper()
	if GameState.VITAMINS.has(item_key):
		return str((GameState.VITAMINS[item_key] as Dictionary).get("label", item_key)).to_upper()
	if GameState.EV_BERRIES.has(item_key):
		return str((GameState.EV_BERRIES[item_key] as Dictionary).get("label", item_key)).to_upper()
	return item_key.replace("_", " ").to_upper()


func _play_encounter_flash() -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	var flash_layer := CanvasLayer.new()
	flash_layer.layer = 92
	add_child(flash_layer)

	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.color = Color(0.88, 0.98, 1.0, 0.0)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_layer.add_child(rect)

	var tw := create_tween()
	tw.tween_property(rect, "color:a", 0.85, 0.07)
	tw.tween_property(rect, "color:a", 0.08, 0.07)
	tw.tween_property(rect, "color:a", 0.95, 0.08)
	tw.tween_property(rect, "color:a", 0.0, 0.12)
	await tw.finished
	if is_instance_valid(flash_layer):
		flash_layer.queue_free()


func _spawn_collect_burst(was_hidden: bool) -> void:
	if not is_inside_tree() or get_parent() == null:
		return
	var burst := CPUParticles2D.new()
	burst.global_position = global_position
	burst.z_index = 12
	burst.one_shot = true
	burst.explosiveness = 0.92
	burst.amount = 18
	burst.lifetime = 0.55
	burst.direction = Vector2(0.0, -1.0)
	burst.spread = 110.0
	burst.gravity = Vector2(0.0, 70.0)
	burst.initial_velocity_min = 24.0
	burst.initial_velocity_max = 58.0
	burst.scale_amount_min = 1.5
	burst.scale_amount_max = 2.8
	burst.color = Color(0.24, 0.94, 1.0) if was_hidden else Color(1.0, 0.78, 0.26)
	get_parent().add_child(burst)
	burst.emitting = true
	var b_tw := burst.create_tween()
	b_tw.tween_interval(0.7)
	b_tw.tween_callback(burst.queue_free)


func _show_item_banner(text_msg: String, border_col: Color) -> void:
	if not is_inside_tree() or get_parent() == null:
		return
	# Attach banner to parent so it survives if this spawn node is freed
	var host := get_parent()
	var layer := CanvasLayer.new()
	layer.name = "GrottoItemBanner"
	layer.layer = 88
	host.add_child(layer)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 30.0
	panel.offset_right = -30.0
	panel.offset_top = -62.0
	panel.offset_bottom = -14.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.13, 0.97)
	sb.border_color = border_col
	sb.anti_aliasing = false
	sb.set_border_width_all(2)
	sb.set_content_margin_all(7)
	panel.add_theme_stylebox_override("panel", sb)
	layer.add_child(panel)

	var lbl := Label.new()
	lbl.text = text_msg
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.88))
	panel.add_child(lbl)

	var l_tw := layer.create_tween()
	l_tw.tween_interval(2.4)
	l_tw.tween_callback(layer.queue_free)
	HD2DDialogueBox.attach_dismiss_on_confirm(layer, l_tw)


func _draw() -> void:
	if _collected_or_cleared or spawn_status == "empty":
		return

	match spawn_status:
		"creature":
			_draw_creature_aura()
		"visible_item":
			_draw_visible_item_pod()
		"hidden_item":
			_draw_hidden_scanner_ping()


func _draw_creature_aura() -> void:
	var pulse := 0.65 + 0.35 * sin(_anim_t * 4.2)
	# Ground shadow
	draw_circle(Vector2(0.0, 4.0), 13.0, Color(0.02, 0.03, 0.06, 0.45))

	# Dual rotating Hidden Ability Aura (cyan + amber rings)
	var outer_col := Color(1.0, 0.84, 0.26, 0.82 * pulse) if is_shiny else Color(0.20, 0.94, 1.0, 0.78 * pulse)
	var inner_col := Color(0.98, 0.68, 0.22, 0.78)
	draw_arc(Vector2(0.0, 2.0), 19.0 + pulse * 1.5, _anim_t * 1.4, _anim_t * 1.4 + PI * 1.35, 28, outer_col, 2.0)
	draw_arc(Vector2(0.0, 2.0), 14.0, -_anim_t * 2.0, -_anim_t * 2.0 + PI * 1.15, 24, inner_col, 1.3)

	# Fallback procedural silhouette if species sprite texture is missing
	if _sprite == null or not _sprite.visible:
		var bob := sin(_anim_t * 3.8) * 2.0
		var body_col := Color(1.0, 0.82, 0.28) if is_shiny else Color(0.32, 0.88, 0.74)
		draw_circle(Vector2(0.0, -10.0 + bob), 9.0, body_col)
		draw_circle(Vector2(0.0, -10.0 + bob), 9.0, Color(0.98, 0.98, 1.0, 0.7), false, 1.2)

	# Shiny orbiting gold stars
	if is_shiny:
		for i in range(3):
			var ang := _anim_t * 2.8 + float(i) * (TAU / 3.0)
			var sp := Vector2(cos(ang) * 16.0, -8.0 + sin(ang) * 9.0)
			draw_line(sp + Vector2(-3, 0), sp + Vector2(3, 0), Color(1.0, 0.95, 0.48), 1.2)
			draw_line(sp + Vector2(0, -3), sp + Vector2(0, 3), Color(1.0, 0.95, 0.48), 1.2)


func _draw_visible_item_pod() -> void:
	if pod_texture_override != null:
		return
	var bob := sin(_anim_t * 3.2) * 1.6
	var pulse := 0.65 + 0.35 * sin(_anim_t * 4.5)
	var is_fossil := GameState.FOSSIL_CATALOG.has(payload_id)

	# Base shadow + amber glow ring
	draw_circle(Vector2(0.0, 5.0), 10.0, Color(0.02, 0.03, 0.06, 0.45))
	var glow := Color(1.0, 0.72, 0.22, 0.55 * pulse) if is_fossil else Color(0.24, 0.92, 1.0, 0.55 * pulse)
	draw_arc(Vector2(0.0, 3.0), 12.0, 0.0, TAU, 24, glow, 1.5)

	if is_fossil:
		# Glowing crystalline amber fossil prism
		var crystal := PackedVector2Array([
			Vector2(0.0, -12.0 + bob),
			Vector2(7.0, -4.0 + bob),
			Vector2(5.0, 4.0 + bob),
			Vector2(-5.0, 4.0 + bob),
			Vector2(-7.0, -4.0 + bob),
		])
		draw_colored_polygon(crystal, Color(0.96, 0.64, 0.16))
		draw_polyline(crystal, Color(1.0, 0.92, 0.58), 1.2, true)
		draw_circle(Vector2(-1.5, -5.0 + bob), 2.0, Color(1.0, 0.96, 0.80, 0.85))
	else:
		# Sleek Gen 5 Amber-Tech supply pod capsule
		draw_rect(Rect2(-7.0, -8.0 + bob, 14.0, 12.0), Color(0.16, 0.20, 0.28))
		draw_rect(Rect2(-7.0, -8.0 + bob, 14.0, 5.0), Color(0.96, 0.68, 0.20))
		draw_rect(Rect2(-7.0, -8.0 + bob, 14.0, 12.0), Color(0.28, 0.92, 1.0), false, 1.2)
		draw_circle(Vector2(0.0, -2.5 + bob), 2.2, Color(0.28, 0.96, 1.0, 0.95))


func _draw_hidden_scanner_ping() -> void:
	# Completely invisible until OverworldPlayer steps within 2 tiles
	if not _scanner_in_range and _scanner_ring_t <= 0.0:
		return

	if _scanner_ring_t > 0.0:
		var prog := 1.0 - _scanner_ring_t
		var rad := lerpf(4.0, 26.0, prog)
		var alpha := _scanner_ring_t * 0.88
		draw_arc(Vector2.ZERO, rad, 0.0, TAU, 32, Color(0.22, 0.94, 1.0, alpha), 1.8)
		draw_arc(Vector2.ZERO, maxf(2.0, rad * 0.55), 0.0, TAU, 24, Color(1.0, 0.84, 0.30, alpha * 0.7), 1.0)

	if _scanner_in_range:
		var glint := 0.45 + 0.45 * sin(_anim_t * 6.5)
		draw_line(Vector2(-4.0, 0.0), Vector2(4.0, 0.0), Color(0.32, 0.98, 1.0, glint), 1.1)
		draw_line(Vector2(0.0, -4.0), Vector2(0.0, 4.0), Color(0.32, 0.98, 1.0, glint), 1.1)


class _InteractForwardBody extends StaticBody2D:
	var owner_spawn: GrottoSpawnNode = null

	func interact(player: OverworldPlayer = null) -> void:
		if is_instance_valid(owner_spawn):
			owner_spawn.interact(player)
